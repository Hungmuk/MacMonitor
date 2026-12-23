import SwiftUI

// Use a Core Animation-backed AppKit view for changing pixels only.
private final class LinePlot: NSView {
    var points=[Double]()
    var ink=NSColor.white
    var ceiling=100.0
    override var isFlipped:Bool { true }
    override func draw(_ dirtyRect:NSRect) {
        guard !points.isEmpty, let cg=NSGraphicsContext.current?.cgContext else {return}
        let dx=bounds.width/CGFloat(max(1,points.count-1))
        let path=CGMutablePath()
        var previous=CGPoint.zero
        for (i,n) in points.enumerated() {
            let pt=CGPoint(x:CGFloat(i)*dx,y:2+(bounds.height-4)*(1-min(1,max(0,n/max(1,ceiling)))))
            if i==0 {path.move(to:pt)}
            else {path.addCurve(to:pt,control1:CGPoint(x:previous.x+dx*0.4,y:previous.y),control2:CGPoint(x:pt.x-dx*0.4,y:pt.y))}
            previous=pt
        }
        if points.count==1 {path.addLine(to:CGPoint(x:bounds.width,y:previous.y))}
        cg.saveGState()
        cg.addPath(path)
        cg.addLine(to:CGPoint(x:bounds.width,y:bounds.height))
        cg.addLine(to:CGPoint(x:0,y:bounds.height));cg.closePath();cg.clip()
        let colors=[ink.withAlphaComponent(0.52).cgColor,ink.withAlphaComponent(0.035).cgColor]
        if let gradient=CGGradient(colorsSpace:nil,colors:colors as CFArray,locations:nil) {
            cg.drawLinearGradient(gradient,start:.zero,end:CGPoint(x:0,y:bounds.height),options:[])
        }
        cg.restoreGState()
        cg.addPath(path);cg.setStrokeColor(ink.cgColor);cg.setLineWidth(1.7);cg.setLineCap(.round);cg.setLineJoin(.round);cg.strokePath()
    }
}
struct Spark:NSViewRepresentable {
    let points:[Double]
    let color:Color
    var ceiling:Double=100
    func makeNSView(context:Context)->NSView {LinePlot()}
    func updateNSView(_ view:NSView,context:Context) {
        guard let plot=view as? LinePlot else {return}
        plot.points=points;plot.ink=NSColor(color);plot.ceiling=ceiling;plot.needsDisplay=true
    }
}
struct MeterBar: View {
    var percent: Double
    var color: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment:.leading) {
                Capsule().fill(.white.opacity(0.17))
                Capsule().fill(color.gradient).frame(width:g.size.width*min(1,max(0,percent/100)))
            }
        }
    }
}
struct Card: View {
    @ObservedObject var model: Dashboard
    var p: Preferences { model.prefs }
    var f: Frame { model.frame }
    var s: Double { p.scale }
    var accent: Color { Color(red:0.41,green:0.89,blue:1) }
    var coral: Color { Color(red:1,green:0.70,blue:0.45) }
    func font(_ size:Double,_ weight:Font.Weight = .medium) -> Font {
        .system(size:size*s*p.textScale,weight:weight,design:.rounded).monospacedDigit()
    }
    var body: some View {
        VStack(spacing:0) {
            ForEach(Array(p.rows.enumerated()),id:\.offset) { idx,row in
                if idx>0 { Rectangle().fill(.white.opacity(0.19)).frame(height:0.7).frame(height:17*s) }
                HStack(spacing:0) {
                    ForEach(row) { m in
                        if m != row[0] { Rectangle().fill(.white.opacity(0.19)).frame(width:0.7).frame(width:28*s) }
                        metric(m).frame(maxWidth:.infinity)
                    }
                }.frame(height:p.rowHeight(row))
            }
        }
        .padding(.horizontal,18*s)
        .frame(width:p.width,height:p.height)
        .lineLimit(1).minimumScaleFactor(0.6)
        .foregroundStyle(.white)
        .background {
            ZStack {
                p.tint.opacity(p.glass ? p.opacity : 1)
                LinearGradient(colors:[.white.opacity(0.08),.clear,.black.opacity(0.06)],startPoint:.topLeading,endPoint:.bottomTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:p.radius,style:.continuous))
        .overlay {
            RoundedRectangle(cornerRadius:p.radius,style:.continuous)
                .strokeBorder(LinearGradient(colors:[.white.opacity(0.62),.white.opacity(0.12),.white.opacity(0.32)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:0.95)
        }
    }
    func label(_ m:Metric) -> some View {
        HStack(spacing:6*s) {
            Image(systemName:m.icon).foregroundStyle(m.tint).font(font(16))
            Text(m.rawValue).font(font(14,.semibold))
        }
    }
    @ViewBuilder func metric(_ m:Metric) -> some View {
        let mode=p.mode(m)
        if m.compute {
            VStack(alignment:.leading,spacing:3*s) {
                label(m)
                Text(f.fmt(m.key,"%")).font(font(31,.semibold))
                switch mode {
                case "曲线图": Spark(points:f.history[m.key] ?? [],color:m.tint).frame(height:24*s)
                case "进度条": MeterBar(percent:f.values[m.key] ?? 0,color:m.tint).frame(height:6*s)
                case "分核类型": Text("性能 \(f.fmt("pcpu","%"))  能效 \(f.fmt("ecpu","%"))").font(font(11))
                case "工作频率": Text(f.fmt("mhz"," MHz")).font(font(13)).foregroundStyle(m.tint)
                default: EmptyView()
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        } else if m == .network || mode == "读写速度" {
            let disk=m == .disk, total=mode == "累计流量"
            let first=disk ? "readRate" : total ? "received":"down"
            let second=disk ? "writeRate" : total ? "sent":"up"
            let limit=max(1, f.history["up"]?.max() ?? 0, f.history["down"]?.max() ?? 0)*1.1
            HStack(spacing:0) {
                flow(disk ? "读取" : total ? "已收":"下载",first,accent,true,total,mode,limit)
                Rectangle().fill(.white.opacity(0.19)).frame(width:0.7,height:20*s).frame(width:24*s)
                flow(disk ? "写入" : total ? "已发":"上传",second,coral,false,total,mode,limit)
            }
        } else {
            VStack(spacing:8*s) {
                HStack(spacing:8*s) {
                    label(m)
                    Spacer(minLength:2)
                    if m == .memory || m == .disk {
                        if !p.compact {
                            Text(m == .memory ? "\(f.fmt("used","",1)) / \(f.fmt("total")) GB" : "\(f.fmt("diskUsed")) / \(f.fmt("diskTotal")) GB")
                                .font(font(13)).opacity(0.9)
                        }
                        Text(f.fmt(m.key,"%")).font(font(15,.semibold))
                    } else { Text(reading(m)).font(font(13,.semibold)) }
                }
                if mode=="进度条" { MeterBar(percent:f.values[m.key] ?? 0,color:m.tint).frame(height:6*s) }
                if mode=="内存压力" {
                    HStack {
                        Text("压力 "+f.pressure).foregroundStyle(f.pressure=="正常" ? Metric.memory.tint:coral)
                        Spacer()
                        Text("交换 "+f.fmt("swap"," GB",1))
                    }.font(font(12))
                }
                if mode=="曲线图" {
                    Spark(points:f.history[m.key] ?? [],color:m.tint,ceiling:m == .fan ? 6000 : m == .power ? max(20,(f.history[m.key]?.max() ?? 0)*1.2) : 100).frame(height:26*s)
                }
            }
        }
    }
    func reading(_ m:Metric) -> String {
        switch m {
        case .temperature: return "CPU "+f.fmt("cpuT","°")+"    GPU "+f.fmt("gpuT","°")
        case .fan: return f.fmt("fan0")+"  /  "+f.fmt("fan1")+" rpm"
        case .power: return "整机 "+f.fmt("systemW"," W",1)+"    GPU "+f.fmt("gpuW"," W",1)
        default: return ""
        }
    }
    func flow(_ title:String,_ key:String,_ color:Color,_ incoming:Bool,_ total:Bool,_ mode:String,_ limit:Double) -> some View {
        VStack(spacing:6*s) {
            HStack(spacing:4*s) {
                if key.hasSuffix("Rate") {
                    Image(systemName:"internaldrive").font(font(13)).foregroundStyle(color)
                } else {
                    Image(systemName:incoming ? "arrow.down" : "arrow.up").font(font(17,.bold)).foregroundStyle(color)
                }
                if !p.compact || total || key.hasSuffix("Rate") { Text(title).font(font(12)) }
                Spacer(minLength:1)
                let parts=f.bytes(key,rate:!total).split(separator:" ")
                (Text(String(parts[0])).font(font(16,.semibold)) + Text(parts.count>1 ? " "+parts[1] : "").font(font(10.5))).layoutPriority(1)
            }
            if mode=="双向曲线" { Spark(points:f.history[key] ?? [],color:color,ceiling:limit).frame(height:25*s) }
        }.frame(maxWidth:.infinity)
    }
}
