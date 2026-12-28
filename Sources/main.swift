import AppKit

let application=NSApplication.shared
let delegate=MainActor.assumeIsolated { Quitsy() }
application.delegate=delegate
application.setActivationPolicy(.accessory)
application.run()
