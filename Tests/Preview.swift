import AppKit
import SwiftUI

// Render the actual card with fixed example readings. No device sampling or desktop capture.
@main
enum Preview {
    @MainActor
    static func main() throws {
        _ = NSApplication.shared
        let model = Dashboard()
        var prefs = Preferences()
        model.frame = Frame(values: [
            "cpu":23, "gpu":12, "memory":58, "total":24, "used":13.9,
            "down":12800000, "up":1200000, "cpuT":56, "gpuT":44,
            "fan0":1640, "fan1":1590, "systemW":18.4, "gpuW":1.9,
            "disk":36, "diskUsed":180, "diskTotal":500
        ], history: [
            "cpu":[12,19,16,24,42,27,30,19,15,22,16,32,48,38,59,42,33,35,28,15,24,21,28,68,42,37,23],
            "gpu":[5,13,7,10,8,12,18,12,8,11,7,5,13,21,18,31,22,14,16,13,8,12]
        ])
        for name in ["card", "compact", "extended"] {
            prefs.width = name == "compact" ? 260 : 340
            if name == "extended" { prefs.enabled = Set(Metric.allCases) }
            prefs.opacity = 0.94
            model.prefs = prefs
            let view = NSHostingView(rootView: Card(model:model))
            view.appearance = NSAppearance(named:.darkAqua)
            let window = NSWindow(contentRect:NSRect(x:0,y:0,width:prefs.width,height:prefs.height),
                                  styleMask:.borderless,backing:.buffered,defer:false)
            window.contentView = view
            view.layoutSubtreeIfNeeded()
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds) else { fatalError("No bitmap") }
            view.cacheDisplay(in:view.bounds,to:bitmap)
            let url = URL(fileURLWithPath:"docs/images/\(name).png")
            try bitmap.representation(using:.png,properties:[:])!.write(to:url)
            print("Rendered",url.lastPathComponent)
        }
    }
}
