import AppKit
final class Legacy:NSObject,NSApplicationDelegate {
    let root=Bundle.main.bundleURL.deletingLastPathComponent()
    func applicationDidFinishLaunching(_ n:Notification){
        try? Data("running".utf8).write(to:root.appendingPathComponent("old.txt"))
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{
        try? Data("routed to old app".utf8).write(to:root.appendingPathComponent("reopen.txt"))
        return false
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        try? Data("normal quit".utf8).write(to:root.appendingPathComponent("exit.txt"))
        return .terminateNow
    }
}
let legacy=Legacy()
NSApplication.shared.delegate=legacy
DispatchQueue.main.asyncAfter(deadline:.now()+18){exit(1)}
NSApplication.shared.run()
