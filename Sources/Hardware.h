#import <Foundation/Foundation.h>
NSDictionary<NSString *, NSNumber *> * _Nonnull measureHardware(BOOL sensors, BOOL power, BOOL frequency, BOOL disks);
NSDictionary<NSString *, NSArray<NSNumber *> *> * _Nonnull linkCounters(void);
NSDictionary<NSString *, NSNumber *> * _Nonnull systemCounters(void);
double footprintMB(void);
