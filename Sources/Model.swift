import SwiftUI

enum Metric: String, Codable, CaseIterable, Identifiable {
    case cpu = "CPU", gpu = "GPU", memory = "内存", network = "网络"
    case temperature = "温度", fan = "风扇", power = "功耗", disk = "磁盘"
    var id: Self { self }
    var compute: Bool { self == .cpu || self == .gpu }
    var modes: [String] {
        switch self {
        case .cpu: return ["曲线图","进度条","数字","分核类型"]
        case .gpu: return ["曲线图","进度条","数字","工作频率"]
        case .memory: return ["进度条","曲线图","数字","内存压力"]
        case .network: return ["实时网速","双向曲线","累计流量"]
        case .temperature: return ["数字","曲线图"]
        case .fan: return ["数字","曲线图"]
        case .power: return ["数字","曲线图"]
        case .disk: return ["进度条","读写速度","数字"]
        }
    }
    var key: String { ["cpu","gpu","memory","down","cpuT","fan0","systemW","disk"][index] }
    var index: Int { Self.allCases.firstIndex(of: self)! }
    var icon: String { ["cpu","display","memorychip","network","thermometer.medium","fan","bolt","internaldrive"][index] }
    var tint: Color {
        [Color(red:0.35,green:0.82,blue:1),Color(red:0.79,green:0.67,blue:1),
         Color(red:0.46,green:0.98,blue:0.76),Color(red:0.40,green:0.86,blue:1),
         Color(red:1,green:0.64,blue:0.32),Color(red:0.38,green:0.84,blue:1),
         Color(red:1,green:0.84,blue:0.32),Color(red:0.46,green:0.98,blue:0.76)][index]
    }
}
struct Preferences: Codable {
    var order = Metric.allCases
    var enabled: Set<Metric> = [.cpu,.gpu,.memory,.network]
    var modes: [Metric:String] = [:]
    var interval = 1
    var width = 340.0
    var opacity = 0.52
    var textScale = 1.0
    var theme = "深海蓝"
    var glass = true
    var locked = false
    var interface = "自动"
    func mode(_ m: Metric) -> String { modes[m] ?? m.modes[0] }
    var visible: [Metric] { order.filter(enabled.contains) }
    var rows: [[Metric]] {
        var result = [[Metric]]()
        for m in visible {
            if m.compute, let last = result.last, last.count == 1, last[0].compute {
                result[result.count-1].append(m)
            } else { result.append([m]) }
        }
        return result
    }
    var compact: Bool { width < 310 }
    var scale: Double { min(1.5,max(0.85,width/340)) }
    var radius: Double { 26 * scale }
    var tint: Color {
        switch theme {
        case "石墨灰": return Color(red:0.065,green:0.07,blue:0.095)
        case "松石绿": return Color(red:0.015,green:0.17,blue:0.17)
        case "暮光紫": return Color(red:0.15,green:0.095,blue:0.26)
        default: return Color(red:0.018,green:0.095,blue:0.215)
        }
    }
    func rowHeight(_ row: [Metric]) -> Double {
        let h = row.map { m -> Double in
            let style = mode(m)
            if m.compute { return ["曲线图","分核类型","工作频率"].contains(style) ? 88 : (style == "进度条" ? 76 : 62) }
            if ["曲线图","双向曲线"].contains(style) { return 62 }
            if ["进度条","内存压力"].contains(style) { return 46 }
            return 31
        }.max() ?? 0
        return (h + max(0,textScale-1)*36)*scale
    }
    var height: Double { (rows.map(rowHeight).reduce(0,+) + (35+Double(max(0,rows.count-1))*17)*scale).rounded(.up) }
}
struct Frame {
    var values = [String:Double]()
    var history = [String:[Double]]()
    var interfaces = [String]()
    func fmt(_ key: String, _ suffix: String="", _ digits: Int=0) -> String {
        guard let n=values[key], n.isFinite else { return "—" }
        return String(format:"%.*f",digits,n)+suffix
    }
    func bytes(_ key:String, rate:Bool=true) -> String {
        guard var n=values[key] else { return "—" }
        let units=["B","KB","MB","GB","TB"]
        var i=0
        while n>=1000 && i<4 { n/=1000; i+=1 }
        return String(format:n>=100 || i==0 ? "%.0f" : "%.1f",n)+" "+units[i]+(rate ? "/s":"")
    }
    var pressure:String {
        switch values["pressure"] { case 1: return "正常"; case 2: return "偏高"; case 4: return "紧张"; default:return "—" }
    }
}

final class Sampler {
    private var links=[String:[NSNumber]](), lastDisk=[String:Double]()
    private var last=0.0, lastInterface="", down=0.0, up=0.0
    private var samples=[(Double,[String:Double])]()
    func next(_ p:Preferences, details:Bool) -> Frame {
        let now=ProcessInfo.processInfo.systemUptime, dt=now-last
        let hw=measureHardware(!p.enabled.isDisjoint(with:[.temperature,.fan]),p.enabled.contains(.power),
                               p.enabled.contains(.gpu) && (details || p.mode(.gpu)=="工作频率"),p.enabled.contains(.disk))
        var v=systemCounters().merging(hw) { _,new in new }.mapValues(\.doubleValue)
        let net=linkCounters()
        if p.interface != lastInterface { down=0; up=0; links=[:]; lastInterface=p.interface }
        if dt>0 && dt<30 {
            var rx=0.0,tx=0.0,valid=false
            for (name,pair) in net where p.interface=="自动" || name==p.interface {
                guard let before=links[name] else { continue }
                valid=true
                rx+=max(0,pair[0].doubleValue-before[0].doubleValue)
                tx+=max(0,pair[1].doubleValue-before[1].doubleValue)
            }
            if valid { v["down"]=rx/dt; v["up"]=tx/dt; down+=rx; up+=tx }
            for key in ["read","write"] {
                if let curr=v[key],let prev=lastDisk[key] { v[key+"Rate"]=max(0,curr-prev)/dt }
            }
        } else { samples.removeAll() }
        links=net; last=now; lastDisk=v
        v["received"]=down; v["sent"]=up
        if p.enabled.contains(.disk), let fs=try? FileManager.default.attributesOfFileSystem(forPath:NSHomeDirectory()),
           let total=(fs[.systemSize] as? NSNumber)?.doubleValue, let free=(fs[.systemFreeSize] as? NSNumber)?.doubleValue, total>0 {
            v["diskTotal"]=total/1e9; v["diskUsed"]=(total-free)/1e9; v["disk"]=100*(1-free/total)
        }
        samples.append((now,v)); samples.removeAll { now-$0.0>60 }
        var histories=[String:[Double]]()
        for key in ["cpu","gpu","memory","down","up","cpuT","gpuT","fan0","fan1","systemW","gpuW"] {
            histories[key]=samples.compactMap { $0.1[key] }
        }
        return Frame(values:v,history:histories,interfaces:net.keys.sorted())
    }
}

final class Dashboard: ObservableObject {
    @Published var prefs: Preferences {
        didSet {
            if !CommandLine.arguments.contains("--verify"), let data=try? JSONEncoder().encode(prefs) { UserDefaults.standard.set(data,forKey:"prefs") }
            changed?(oldValue)
        }
    }
    @Published var frame=Frame()
    var changed: ((Preferences)->Void)?
    private var timer:Timer?
    private let sampler=Sampler()
    private let queue=DispatchQueue(label:"local.MacMonitor.sampling",qos:.utility)
    private var inFlight=false
    var details=false
    init() {
        prefs=CommandLine.arguments.contains("--verify") ? Preferences() :
            UserDefaults.standard.data(forKey:"prefs").flatMap { try? JSONDecoder().decode(Preferences.self,from:$0) } ?? Preferences()
    }
    func start() {
        timer?.invalidate()
        sample()
        let t=Timer(timeInterval:Double(prefs.interval),repeats:true){ [weak self] _ in self?.sample() }
        t.tolerance=0.08
        RunLoop.main.add(t,forMode:.common); timer=t
    }
    func sample() {
        guard !inFlight else { return }
        inFlight=true
        let p=prefs, details=details
        queue.async { [self] in
            let f=autoreleasepool { sampler.next(p,details:details) }
            DispatchQueue.main.async { [self] in frame=f; inFlight=false }
        }
    }
}
