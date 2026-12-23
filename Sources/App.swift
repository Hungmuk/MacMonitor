import AppKit
import SwiftUI

final class Surface:NSView {
    weak var owner:Controller?
    private var start=NSPoint.zero, origin=NSRect.zero
    private var resizing=false
    private var hover:NSTrackingArea?
    var grip:NSRect { NSRect(x:bounds.width-31,y:2,width:29,height:28) }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hover { removeTrackingArea(hover) }
        let area=NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.activeAlways,.inVisibleRect],owner:self)
        addTrackingArea(area); hover=area
    }
    private var showing=false
    override func mouseEntered(with event:NSEvent){ showing=true;needsDisplay=true }
    override func mouseExited(with event:NSEvent){ showing=false;needsDisplay=true }
    override func draw(_ dirtyRect:NSRect) {
        if showing && owner?.model.prefs.locked==false {
            NSColor.white.withAlphaComponent(0.55).setStroke()
            for distance in [27.0,32.0] {
                let path=NSBezierPath()
                path.move(to:NSPoint(x:bounds.width-distance+12,y:12))
                path.line(to:NSPoint(x:bounds.width-12,y:distance-12))
                path.lineWidth=1.5;path.lineCapStyle = .round;path.stroke()
            }
        }
    }
    override func resetCursorRects() {
        if owner?.model.prefs.locked==false {
            addCursorRect(bounds,cursor:.openHand)
            addCursorRect(grip,cursor:.crosshair)
        }
    }
    override func mouseDown(with event:NSEvent) {
        if event.modifierFlags.contains(.control) { rightMouseDown(with:event);return }
        if event.clickCount==2 { owner?.showDetails();return }
        guard let window,owner?.model.prefs.locked==false else {return}
        start=NSEvent.mouseLocation;origin=window.frame
        resizing=grip.contains(convert(event.locationInWindow,from:nil))
    }
    override func mouseDragged(with event:NSEvent) {
        guard let owner,!owner.model.prefs.locked, origin.width>0 else {return}
        let now=NSEvent.mouseLocation, dx=now.x-start.x,dy=now.y-start.y
        if resizing {
            let shift=abs(dx)>abs(dy) ? dx : -dy*origin.width/origin.height
            owner.model.prefs.width=min(560,max(240,origin.width+shift)).rounded()
        } else { window?.setFrameOrigin(NSPoint(x:origin.minX+dx,y:origin.minY+dy)) }
    }
    override func mouseUp(with event:NSEvent){ origin = .zero;owner?.layout() }
    override func rightMouseDown(with event:NSEvent) {
        guard let owner else {return}
        let menu=NSMenu()
        func add(_ name:String,_ symbol:String,_ action:Selector) {
            let item=menu.addItem(withTitle:name,action:action,keyEquivalent:"")
            item.image=NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
            item.target=owner
        }
        add("组件设置…","gearshape",#selector(Controller.settings))
        add("实时详情…","chart.xyaxis.line",#selector(Controller.showDetails))
        let locked=owner.model.prefs.locked
        add(locked ? "解锁位置":"锁定位置",locked ? "lock.open":"lock",#selector(Controller.lock))
        menu.addItem(.separator())
        add("退出桌面监控","power",#selector(Controller.quit))
        NSMenu.popUpContextMenu(menu,with:event,for:self)
    }
}

@MainActor
final class Controller:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let model=Dashboard()
    let panel=NSPanel(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    private var config:NSWindow?,detail:NSWindow?
    private var material:NSView?
    private var card:NSHostingView<Card>!
    private let surface=Surface()
    private let root=NSView()
    private var testing:Bool { CommandLine.arguments.contains("--verify") }
    func applicationDidFinishLaunching(_ notification:Notification) {
        let menu=NSMenu()
        let item=menu.addItem(withTitle:"桌面监控",action:nil,keyEquivalent:"")
        let appMenu=NSMenu()
        appMenu.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        appMenu.addItem(withTitle:"退出桌面监控",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.submenu=appMenu
        NSApp.mainMenu=menu
        panel.isReleasedWhenClosed=false
        panel.title="桌面监控"
        panel.isOpaque=false;panel.backgroundColor = .clear
        panel.hasShadow=true;panel.hidesOnDeactivate=false;panel.isFloatingPanel=false
        panel.level=NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+1)
        panel.collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle]
        panel.animationBehavior = .none
        panel.appearance=NSAppearance(named:.darkAqua)
        panel.contentView=root
        card=NSHostingView(rootView:Card(model:model));card.sizingOptions=[]
        surface.owner=self
        root.addSubview(surface)
        model.changed={ [weak self] old in
            guard let self else {return}
            let p=self.model.prefs
            if old.glass != p.glass { self.mount() }
            self.layout()
            if old.interval != p.interval { self.model.start() }
            else if old.enabled != p.enabled || old.interface != p.interface || old.modes != p.modes { self.model.sample() }
        }
        mount(); layout(initial:true)
        panel.orderFrontRegardless()
        model.start()
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
        if CommandLine.arguments.contains("--benchmark") {
            let start=clock()
            DispatchQueue.main.asyncAfter(deadline:.now()+12) { [self] in
                print("Footprint MiB",footprintMB(),"CPU %",Double(clock()-start)/Double(CLOCKS_PER_SEC)/12*100)
                snapshot(card,"benchmark");quit()
            }
        }
        if testing { verify() }
    }
    @objc func wake(){ model.start();layout() }
    func applicationDidChangeScreenParameters(_ notification:Notification) { if card != nil { layout() } }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        layout();panel.orderFrontRegardless();settings();return true
    }
    func mount() {
        card.removeFromSuperview();material?.removeFromSuperview();material=nil
        let p=model.prefs
        if p.glass {
            // The installed SDK predates NSGlassEffectView. Use the system class when available.
            if let type=NSClassFromString("NSGlassEffectView") as? NSView.Type,
               type.instancesRespond(to:NSSelectorFromString("setContentView:")) {
                let glass=type.init(frame:root.bounds)
                glass.setValue(card,forKey:"contentView")
                material=glass
            } else {
                let blur=NSVisualEffectView(frame:root.bounds)
                blur.blendingMode = .behindWindow;blur.material = .hudWindow;blur.state = .active
                blur.wantsLayer=true;blur.layer?.masksToBounds=true
                blur.addSubview(card);material=blur
            }
        }
        root.addSubview(material ?? card,positioned:.below,relativeTo:surface)
    }
    func layout(initial:Bool=false) {
        guard let main=NSScreen.main else {return}
        let p=model.prefs
        var top=NSPoint(x:panel.frame.minX,y:panel.frame.maxY)
        if initial {
            if !testing,let saved=UserDefaults.standard.string(forKey:"topLeft") {top=NSPointFromString(saved)}
            else {top=NSPoint(x:main.visibleFrame.maxX-p.width-24,y:main.visibleFrame.maxY-24)}
        }
        let proposed=NSRect(x:top.x,y:top.y-p.height,width:p.width,height:p.height)
        let screen=NSScreen.screens.max { a,b in
            func overlap(_ s:NSScreen)->CGFloat { let r=s.visibleFrame.intersection(proposed);return r.isNull ? 0:r.width*r.height }
            return overlap(a)<overlap(b)
        } ?? main
        let bounds=screen.visibleFrame.insetBy(dx:4,dy:4)
        if p.height>bounds.height && p.width>240 {
            let smaller=max(240,min(p.width-1,(p.width*bounds.height/p.height).rounded(.down)))
            DispatchQueue.main.async { [weak self] in
                if self?.model.prefs.width == p.width { self?.model.prefs.width=smaller }
            }
            return
        }
        top.x=min(max(top.x,bounds.minX),bounds.maxX-p.width)
        top.y=max(min(top.y,bounds.maxY),bounds.minY+p.height)
        panel.setFrame(NSRect(x:top.x,y:top.y-p.height,width:p.width,height:p.height),display:true)
        material?.frame=root.bounds
        if let material {
            if material.responds(to:NSSelectorFromString("setCornerRadius:")) { material.setValue(p.radius,forKey:"cornerRadius") }
            else {material.layer?.cornerRadius=p.radius}
        }
        card.frame=root.bounds;surface.frame=root.bounds
        surface.needsDisplay=true;panel.invalidateCursorRects(for:surface)
        if !testing && !CommandLine.arguments.contains("--benchmark") { UserDefaults.standard.set(NSStringFromPoint(top),forKey:"topLeft") }
    }
    @objc func lock(){model.prefs.locked.toggle()}
    @objc func quit(){NSApp.terminate(nil)}
    private func show<V:View>(_ view:V,_ title:String,_ existing:NSWindow?)->NSWindow {
        let w=existing ?? NSWindow(contentRect:.zero,styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        if existing==nil {
            w.isReleasedWhenClosed=false;w.title=title;w.delegate=self
            w.appearance=NSAppearance(named:.darkAqua)
            let host=NSHostingController(rootView:view)
            w.contentViewController=host;w.setContentSize(host.view.fittingSize);w.center()
            w.collectionBehavior = [.moveToActiveSpace]
        }
        NSApp.activate(ignoringOtherApps:true);w.makeKeyAndOrderFront(nil)
        return w
    }
    @objc func settings(){config=show(SettingsView(model:model),"组件设置",config)}
    @objc func showDetails(){model.details=true; model.sample();detail=show(DetailView(model:model),"实时详情",detail)}
    func windowWillClose(_ notification:Notification) {
        if notification.object as? NSWindow === detail { model.details=false;detail=nil }
        if notification.object as? NSWindow === config { config=nil }
    }
    func verify() {
        DispatchQueue.main.asyncAfter(deadline:.now()+3.3) { [self] in
            print("material",String(describing:material),"frame",panel.frame,"data",model.frame.values)
            print("samples",model.frame.history["cpu"]?.count ?? 0)
            precondition(panel.level.rawValue < NSWindow.Level.normal.rawValue && panel.isVisible)
            precondition(root.hitTest(NSPoint(x:80,y:80)) === surface)
            precondition(model.frame.values["cpu"] != nil && model.frame.values["gpu"] != nil && model.frame.values["down"] != nil)
            snapshot(card,"default")
            lock();precondition(model.prefs.locked);lock();precondition(!model.prefs.locked)
            model.prefs.glass=false
            precondition(card.superview === root)
            model.prefs.glass=true
            precondition(material != nil)
            var prefs=model.prefs
            prefs.width=260;model.prefs=prefs
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { [self] in
                snapshot(card,"compact")
                precondition(panel.frame.width==260)
                model.prefs.order.move(fromOffsets:IndexSet(integer:2),toOffset:0)
                precondition(model.prefs.rows.first == [.memory])
                var full=Preferences();full.enabled=Set(Metric.allCases)
                full.modes=[.cpu:"分核类型",.gpu:"工作频率",.network:"双向曲线",.memory:"内存压力"]
                model.prefs=full
                DispatchQueue.main.asyncAfter(deadline:.now()+2.3) { [self] in
                    snapshot(card,"expanded")
                    print("all",model.frame.values)
                    showDetails();settings()
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.55) { [self] in
                        if let view=config?.contentView {snapshot(view,"settings")}
                        if let view=detail?.contentView {snapshot(view,"details")}
                        print("windows",config?.frame as Any,detail?.frame as Any)
                        config?.close();detail?.close()
                        precondition(config==nil && detail==nil && !model.details)
                        print("PASS")
                        quit()
                    }
                }
            }
        }
    }
    func snapshot(_ view:NSView,_ name:String) {
        view.layoutSubtreeIfNeeded()
        guard let buffer=view.bitmapImageRepForCachingDisplay(in:view.bounds) else {return}
        view.cacheDisplay(in:view.bounds,to:buffer)
        let path=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(name+".png")
        try? buffer.representation(using:.png,properties:[:])?.write(to:path)
    }
}
