import AppKit
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect:NSRect(x:80,y:80,width:170,height:42),styleMask:.titled,backing:.buffered,defer:false)
window.title = Bundle.main.bundleIdentifier ?? "Attic fixture"
window.isReleasedWhenClosed = false
DispatchQueue.main.asyncAfter(deadline:.now()+0.1) {
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps:true)
}
DispatchQueue.main.asyncAfter(deadline:.now()+23) { NSApp.terminate(nil) }
app.run()
