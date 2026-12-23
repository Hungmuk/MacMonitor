#import "Hardware.h"
#import <IOKit/IOKitLib.h>
#import <net/if.h>
#import <net/route.h>
#import <sys/sysctl.h>
#import <mach/mach_time.h>

// Read-only AppleSMC requests. Do not change fan or thermal controls.
typedef struct {
    uint32_t key;
    uint8_t version[6];
    struct { uint16_t version, length; uint32_t cpu, gpu, memory; } limits;
    struct { uint32_t size, type; uint8_t flags; } info;
    uint8_t result, status, operation;
    uint32_t index;
    uint8_t bytes[32];
} KeyRequest;
_Static_assert(sizeof(KeyRequest)==80,"SMC layout");
static BOOL readKey(io_connect_t port, KeyRequest *req, int op, KeyRequest *reply) {
    req->operation=op;
    size_t size=sizeof(*reply);
    return IOConnectCallStructMethod(port,2,req,sizeof(*req),reply,&size)==KERN_SUCCESS && !reply->result;
}
static double sensor(io_connect_t port, uint32_t key) {
    KeyRequest req={.key=key}, reply={0};
    if(!readKey(port,&req,9,&reply)) return NAN;
    req.info=reply.info;
    if(!readKey(port,&req,5,&reply)) return NAN;
    if(req.info.type=='flt ' && req.info.size==4) {
        float v; memcpy(&v,reply.bytes,4); return v;
    }
    if(req.info.type=='sp78') return (int8_t)reply.bytes[0]+reply.bytes[1]/256.0;
    if(req.info.type=='fpe2') return (reply.bytes[0]*256+reply.bytes[1])/4.0;
    if(req.info.type=='ui8 ') return reply.bytes[0];
    if(req.info.type=='ui32') {uint32_t n; memcpy(&n,reply.bytes,4); return ntohl(n);}
    return NAN;
}
static io_connect_t openSMC(void) {
    io_service_t dev=IOServiceGetMatchingService(0,IOServiceMatching("AppleSMC"));
    io_connect_t port=0;
    if(dev){ IOServiceOpen(dev,mach_task_self(),0,&port); IOObjectRelease(dev); }
    return port;
}
extern CFDictionaryRef IOReportCopyChannelsInGroup(CFStringRef, CFStringRef, uint64_t, uint64_t, uint64_t);
extern CFTypeRef IOReportCreateSubscription(void *, CFMutableDictionaryRef, CFMutableDictionaryRef *, uint64_t, CFTypeRef);
extern CFDictionaryRef IOReportCreateSamples(CFTypeRef,CFMutableDictionaryRef,CFTypeRef);
extern CFDictionaryRef IOReportCreateSamplesDelta(CFDictionaryRef,CFDictionaryRef,CFTypeRef);
extern NSString *IOReportChannelGetChannelName(id);
extern NSString *IOReportChannelGetUnitLabel(id);
extern int64_t IOReportSimpleGetIntegerValue(id,int);
extern int IOReportStateGetCount(id);
extern int64_t IOReportStateGetResidency(id,int);
extern NSString *IOReportStateGetNameForIndex(id,int);

// Serial sampler only. Release subscriptions when their module is hidden.
@interface Reporter : NSObject
@property(nonatomic, strong) NSMutableDictionary *channels;
@property(nonatomic, strong) id subscription;
@property(nonatomic, strong) NSDictionary *previous;
@property(nonatomic) double time;
@end
@implementation Reporter
- (instancetype)initWithGroup:(NSString *)group {
    if ((self=[super init])) {
        _channels=[CFBridgingRelease(IOReportCopyChannelsInGroup((__bridge CFStringRef)group,NULL,0,0,0)) mutableCopy];
        if(!_channels) return nil;
        CFMutableDictionaryRef actual=NULL;
        _subscription=CFBridgingRelease(IOReportCreateSubscription(NULL,(__bridge CFMutableDictionaryRef)_channels,&actual,0,NULL));
        if(actual) CFRelease(actual);
        if(!_subscription) return nil;
    }
    return self;
}
- (NSArray *)sample:(double *)dt {
    NSDictionary *next=CFBridgingRelease(IOReportCreateSamples((__bridge CFTypeRef)_subscription,(__bridge CFMutableDictionaryRef)_channels,NULL));
    double now=NSProcessInfo.processInfo.systemUptime;
    *dt=now-_time; _time=now;
    NSDictionary *diff=nil;
    if(next && _previous && *dt>0.05 && *dt<30)
        diff=CFBridgingRelease(IOReportCreateSamplesDelta((__bridge CFDictionaryRef)_previous,(__bridge CFDictionaryRef)next,NULL));
    _previous=next;
    return diff[@"IOReportChannels"];
}
@end

static id property(io_object_t entry, CFStringRef name) {
    return CFBridgingRelease(IORegistryEntryCreateCFProperty(entry,name,NULL,0));
}
static NSData *frequencyTable(void) {
    io_registry_entry_t pmgr=IORegistryEntryFromPath(0,"IODeviceTree:/arm-io/pmgr");
    if(!pmgr) return nil;
    NSData *table=property(pmgr,CFSTR("voltage-states9"));
    IOObjectRelease(pmgr);
    return [table isKindOfClass:NSData.class] ? table : nil;
}
static void energy(NSMutableDictionary *result, BOOL power, BOOL frequency) {
    static Reporter *watts,*states;
    static NSData *table;
    double dt=0;
    if(!power) watts=nil;
    else {
        if(!watts) watts=[[Reporter alloc] initWithGroup:@"Energy Model"];
        for(id channel in [watts sample:&dt]) {
            NSString *name=IOReportChannelGetChannelName(channel);
            if(![name isEqual:@"CPU Energy"] && ![name isEqual:@"GPU Energy"]) continue;
            NSString *unit=IOReportChannelGetUnitLabel(channel);
            double scale=[@{@"mJ":@1e-3,@"uJ":@1e-6,@"µJ":@1e-6,@"nJ":@1e-9,@"J":@1}[unit ?: @""] doubleValue];
            double value=IOReportSimpleGetIntegerValue(channel,0)*scale/dt;
            if(value>0 && value<200) result[[name hasPrefix:@"GPU"]?@"gpuW":@"cpuW"]=@(value);
        }
    }
    if(!frequency) states=nil;
    else {
        if(!states) states=[[Reporter alloc] initWithGroup:@"GPU Stats"];
        if(!table) table=frequencyTable();
        for(id channel in [states sample:&dt]) {
            if(![IOReportChannelGetChannelName(channel) isEqual:@"GPUPH"]) continue;
            int count=IOReportStateGetCount(channel);
            if(count<2 || count*8>table.length) continue;
            double weighted=0, ticks=0;
            for(int i=1;i<count;i++) {
                uint32_t hz; [table getBytes:&hz range:NSMakeRange(i*8,4)];
                double t=IOReportStateGetResidency(channel,i);
                if(t>0 && hz>=100000000 && hz<3000000000U) {weighted+=hz*t; ticks+=t;}
            }
            if(ticks>0) result[@"mhz"]=@(weighted/ticks/1e6);
        }
    }
}
static void thermals(NSMutableDictionary *result,BOOL sensors,BOOL power) {
    static io_connect_t port;
    if(!sensors && !power) { if(port) IOServiceClose(port); port=0; return; }
    if(!port) port=openSMC();
    if(!port) return;
    if(power) {
        double w=sensor(port,'PSTR');
        if(w>0 && w<500) result[@"systemW"]=@(w);
    }
    if(!sensors) return;
    double fans=sensor(port,'FNum');
    for(int i=0;i<2 && i<fans;i++) {
        double rpm=sensor(port,i?'F1Ac':'F0Ac');
        if(rpm>=0 && rpm<20000) result[i?@"fan1":@"fan0"]=@(rpm);
    }
    // Peak of sampled M4 Pro CPU and GPU temperature probes.
    uint32_t cpu[]={'Tpx1','Tpx3','Tpx5','Tpx9','TpxB','TpxD','Tex1','Tex3'};
    uint32_t gpu[]={'Tg05','Tg0S','Tg0Y','Tg0k','Tg0z','Tg1V','Tg1l'};
    for(int j=0;j<2;j++) {
        double peak=0;
        for(int i=0;i<(j?7:8);i++){
            double v=sensor(port,j?gpu[i]:cpu[i]);
            if(v>peak && v<125) peak=v;
        }
        if(peak>0) result[j?@"gpuT":@"cpuT"]=@(peak);
    }
}
NSDictionary *measureHardware(BOOL sensors, BOOL power, BOOL frequency, BOOL disks) {
    NSMutableDictionary *result=[NSMutableDictionary dictionary];
    io_iterator_t iter=0;
    if(IOServiceGetMatchingServices(0,IOServiceMatching("IOAccelerator"),&iter)==0){
        io_object_t entry;
        while((entry=IOIteratorNext(iter))){
            NSDictionary *stats=property(entry,CFSTR("PerformanceStatistics"));
            NSNumber *gpu=stats[@"Device Utilization %"];
            if(gpu && gpu.doubleValue>=0 && gpu.doubleValue<=100) result[@"gpu"]=gpu;
            IOObjectRelease(entry);
        }
        IOObjectRelease(iter);
    }
    if(disks && IOServiceGetMatchingServices(0,IOServiceMatching("IOBlockStorageDriver"),&iter)==0) {
        io_object_t entry; uint64_t read=0,write=0; BOOL found=NO;
        while((entry=IOIteratorNext(iter))) {
            NSDictionary *stats=property(entry,CFSTR("Statistics"));
            if(stats[@"Bytes (Read)"]) {
                read+=[stats[@"Bytes (Read)"] unsignedLongLongValue];
                write+=[stats[@"Bytes (Write)"] unsignedLongLongValue]; found=YES;
            }
            IOObjectRelease(entry);
        }
        IOObjectRelease(iter);
        if(found) {result[@"read"]=@(read); result[@"write"]=@(write);}
    }
    thermals(result,sensors,power);
    energy(result,power,frequency);
    return result;
}

// 64-bit physical interface counters. Do not double count VPN tunnels or loopback.
NSDictionary *linkCounters(void) {
    int mib[]={CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0};
    size_t size=0;
    if(sysctl(mib,6,NULL,&size,NULL,0)!=0 || !size) return @{};
    NSMutableData *storage=[NSMutableData dataWithLength:size];
    if(sysctl(mib,6,storage.mutableBytes,&size,NULL,0)!=0) return @{};
    NSMutableDictionary *result=[NSMutableDictionary dictionary];
    for(size_t off=0;off+4<=size;) {
        struct if_msghdr2 *m=storage.mutableBytes+off;
        if(m->ifm_msglen<4 || off+m->ifm_msglen>size) break;
        if(m->ifm_type==RTM_IFINFO2 && m->ifm_msglen>=sizeof(*m) && (m->ifm_flags & IFF_UP)) {
            char name[IF_NAMESIZE];
            if(if_indextoname(m->ifm_index,name) && (!strncmp(name,"en",2) || !strncmp(name,"pdp_ip",6))) {
                result[@(name)]=@[@(m->ifm_data.ifi_ibytes),@(m->ifm_data.ifi_obytes)];
            }
        }
        off+=m->ifm_msglen;
    }
    return result;
}

NSDictionary *systemCounters(void) {
    static uint32_t previous[256][CPU_STATE_MAX];
    static uint32_t lastCount=0;
    NSMutableDictionary *data=[NSMutableDictionary dictionary];
    natural_t count=0; processor_info_array_t info=NULL; mach_msg_type_number_t size=0;
    mach_port_t host=mach_host_self();
    if(host_processor_info(host,PROCESSOR_CPU_LOAD_INFO,&count,&info,&size)==KERN_SUCCESS) {
        int e=0; size_t length=sizeof(e);
        sysctlbyname("hw.perflevel1.logicalcpu",&e,&length,NULL,0);
        uint64_t busy[2]={0},total[2]={0};
        for(int i=0;i<MIN(count,256);i++){
            int group=i<e?0:1;
            for(int j=0;j<CPU_STATE_MAX;j++){
                uint32_t v=info[i*CPU_STATE_MAX+j],diff=v-previous[i][j];
                previous[i][j]=v;
                total[group]+=diff;
                if(j!=CPU_STATE_IDLE) busy[group]+=diff;
            }
        }
        if(count==lastCount && total[0]+total[1]) {
            data[@"cpu"]=@(100.0*(busy[0]+busy[1])/(total[0]+total[1]));
            if(total[0]) data[@"ecpu"]=@(100.0*busy[0]/total[0]);
            if(total[1]) data[@"pcpu"]=@(100.0*busy[1]/total[1]);
        }
        lastCount=count;
        vm_deallocate(mach_task_self(),(vm_address_t)info,size*sizeof(integer_t));
    }
    vm_statistics64_data_t vm={0}; size=HOST_VM_INFO64_COUNT;
    if(host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&size)==KERN_SUCCESS){
        double page=vm_kernel_page_size/1073741824.0, total=NSProcessInfo.processInfo.physicalMemory/1073741824.0;
        double used=(MAX(0,(int64_t)vm.internal_page_count-vm.purgeable_count)+vm.wire_count+vm.compressor_page_count)*page;
        data[@"used"]=@(MIN(total,used)); data[@"total"]=@(total); data[@"memory"]=@(MIN(100,used/total*100));
        data[@"compressed"]=@(vm.compressor_page_count*page);
    }
    mach_port_deallocate(mach_task_self(),host);
    struct xsw_usage swap; size_t n=sizeof(swap);
    if(sysctlbyname("vm.swapusage",&swap,&n,NULL,0)==0) data[@"swap"]=@(swap.xsu_used/1073741824.);
    int level=0; n=sizeof(level);
    if(sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&n,NULL,0)==0) data[@"pressure"]=@(level);
    return data;
}
double footprintMB(void) {
    task_vm_info_data_t vm={0};mach_msg_type_number_t count=TASK_VM_INFO_COUNT;
    if(task_info(mach_task_self(),TASK_VM_INFO,(task_info_t)&vm,&count)!=KERN_SUCCESS) return -1;
    return (double)vm.phys_footprint/1048576.;
}
