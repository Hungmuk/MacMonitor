import AppKit
let application=NSApplication.shared
application.setActivationPolicy(.accessory)
let delegate=MainActor.assumeIsolated { Controller() }
application.delegate=delegate
application.run()
