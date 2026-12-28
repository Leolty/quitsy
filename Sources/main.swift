import AppKit

let application=NSApplication.shared
let delegate=MainActor.assumeIsolated { Pipsqueaks() }
application.delegate=delegate
application.setActivationPolicy(.accessory)
application.run()
