import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var model:Dashboard
    @State private var tab=0
    @State private var login=SMAppService.mainApp.status == .enabled
    @State private var message=""
    var p: Preferences { model.prefs }
    var body: some View {
        VStack(spacing:14) {
            HStack(spacing:2) {
                ForEach(0..<3,id:\.self) { i in
                    Button { tab=i } label: {
                        Text(["监测项目","外观","通用"][i])
                            .font(.system(size:13,weight:.medium)).foregroundStyle(.white)
                            .frame(width:98,height:26)
                            .background(.white.opacity(tab==i ? 0.2:0),in:Capsule())
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(.black.opacity(0.22),in:Capsule())
            switch tab {
            case 0: modules
            case 1: appearance
            default: general
            }
        }.padding(20).frame(width:490,height:515,alignment:.top)
            .background(LinearGradient(colors:[p.tint.opacity(0.65),p.tint.opacity(0.22)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
    var modules:some View {
        VStack(spacing:10) {
            List {
                ForEach(p.order) { item in
                    HStack(spacing:11) {
                        Image(systemName:"line.3.horizontal").foregroundStyle(.secondary)
                        Image(systemName:item.icon).foregroundStyle(item.tint).frame(width:21)
                        Text(item.rawValue).font(.system(size:14,weight:.medium))
                        Spacer()
                        Picker("",selection:Binding(get:{p.mode(item)},set:{ model.prefs.modes[item]=$0 })) {
                            ForEach(item.modes,id:\.self) { Text($0).tag($0) }
                        }.labelsHidden().frame(width:122).disabled(!p.enabled.contains(item))
                        Toggle(item.rawValue,isOn:Binding(get:{p.enabled.contains(item)},set:{ enabled in
                            if enabled { model.prefs.enabled.insert(item) }
                            else if p.enabled.count>1 { model.prefs.enabled.remove(item) }
                        })).labelsHidden().toggleStyle(.switch).disabled(p.enabled==[item])
                    }.frame(height:37)
                }.onMove { from,to in model.prefs.order.move(fromOffsets:from,toOffset:to) }
            }.listStyle(.inset).scrollContentBackground(.hidden)
             .background(.thinMaterial,in:RoundedRectangle(cornerRadius:14))
            HStack {
                Text("拖动行可排序，至少保留一项。").foregroundStyle(.secondary)
                Spacer()
                Button("恢复默认布局") {
                    var v=p; v.enabled=Preferences().enabled; v.order=Metric.allCases; v.modes=[:]; model.prefs=v
                }.buttonStyle(.plain).foregroundStyle(Color(red:0.47,green:0.81,blue:1))
            }
        }
    }
    var appearance:some View {
        Form {
            Section("卡片") {
                Picker("主题颜色",selection:$model.prefs.theme) {
                    ForEach(["深海蓝","石墨灰","松石绿","暮光紫"],id:\.self) { Text($0) }
                }
                Toggle("液态玻璃",isOn:$model.prefs.glass)
                Slider(value:$model.prefs.opacity,in:0.15...0.95) { Text("底色浓度") }.disabled(!p.glass)
            }
            Section("尺寸") {
                Slider(value:$model.prefs.width,in:240...560,step:1) { Text("宽度   \(Int(p.width)) pt") }.disabled(p.locked)
                Slider(value:$model.prefs.textScale,in:0.85...1.18,step:0.01) { Text("字号   \(Int((p.textScale*100).rounded()))%") }
                Text("拖动卡片右下角可连续缩放。缩小后会自动收起部分标签。").foregroundStyle(.secondary)
            }
            Button("恢复默认外观") {
                var v=p; v.width=340; v.opacity=0.52; v.textScale=1; v.theme="深海蓝"; v.glass=true; model.prefs=v
            }
        }.formStyle(.grouped)
    }
    var general:some View {
        Form {
            Section("桌面") {
                Toggle("锁定位置和尺寸",isOn:$model.prefs.locked)
                Toggle("登录后自动启动",isOn:Binding(get:{login},set:{ value in
                    do {
                        if value { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        message=SMAppService.mainApp.status == .requiresApproval ? "请在系统设置的登录项中允许启动。" : ""
                    } catch { message=error.localizedDescription }
                    login=SMAppService.mainApp.status == .enabled
                }))
                if !message.isEmpty { Text(message).foregroundStyle(.orange) }
                Button("打开系统登录项设置") { SMAppService.openSystemSettingsLoginItems() }
            }
            Section("采样") {
                Picker("刷新间隔",selection:$model.prefs.interval) {
                    ForEach([1,2,5],id:\.self) { Text("\($0) 秒").tag($0) }
                }
                Picker("网络接口",selection:$model.prefs.interface) {
                    Text("自动汇总物理网卡").tag("自动")
                    ForEach(Array(Set(model.frame.interfaces+[p.interface]).subtracting(["自动"])).sorted(),id:\.self) { Text($0).tag($0) }
                }
                Text("累计流量从本次启动或切换网卡时开始统计。所有数据仅在本机处理。").foregroundStyle(.secondary)
            }
            Section {
                Text("双击卡片查看详情。右键可打开设置或退出。重新打开应用可找回卡片和设置。").foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}

struct DetailView:View {
    @ObservedObject var model:Dashboard
    var f:Frame {model.frame}
    func line(_ title:String,_ value:String) -> some View {
        HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(value).monospacedDigit() }
    }
    var body:some View {
        Form {
            Section("处理器与图形") {
                line("CPU 使用率",f.fmt("cpu","%",1))
                line("性能核 / 能效核",f.fmt("pcpu","%",1)+"  /  "+f.fmt("ecpu","%",1))
                line("GPU 使用率",f.fmt("gpu","%"))
                if model.prefs.enabled.contains(.gpu) { line("GPU 活跃时平均频率",f.fmt("mhz"," MHz")) }
            }
            Section("内存") {
                line("已用 / 总量",f.fmt("used"," GB",1)+"  /  "+f.fmt("total"," GB"))
                line("内存压力",f.pressure)
                line("已压缩 / 交换",f.fmt("compressed"," GB",2)+"  /  "+f.fmt("swap"," GB",2))
            }
            Section("网络 · "+model.prefs.interface) {
                line("下载 / 上传",f.bytes("down")+"  /  "+f.bytes("up"))
                line("本次接收 / 发送",f.bytes("received",rate:false)+"  /  "+f.bytes("sent",rate:false))
            }
            if !model.prefs.enabled.isDisjoint(with:[.fan,.temperature,.power,.disk]) {
                Section("扩展指标") {
                    if model.prefs.enabled.contains(.temperature) {line("CPU / GPU 温度峰值",f.fmt("cpuT"," °C",1)+"  /  "+f.fmt("gpuT"," °C",1))}
                    if model.prefs.enabled.contains(.fan) {line("风扇 1 / 2",f.fmt("fan0"," rpm")+"  /  "+f.fmt("fan1"," rpm"))}
                    if model.prefs.enabled.contains(.power) {
                        line("整机功耗",f.fmt("systemW"," W",2))
                        line("CPU / GPU 功耗",f.fmt("cpuW"," W",2)+"  /  "+f.fmt("gpuW"," W",2))
                    }
                    if model.prefs.enabled.contains(.disk) {
                        line("系统卷已用 / 总量",f.fmt("diskUsed"," GB",1)+"  /  "+f.fmt("diskTotal"," GB",1))
                        line("磁盘读取 / 写入",f.bytes("readRate")+"  /  "+f.bytes("writeRate"))
                    }
                }
            }
            Text("“—” 表示正在采样或当前硬件未提供有效数据。").foregroundStyle(.secondary)
        }.formStyle(.grouped).frame(width:425,height:540)
    }
}
