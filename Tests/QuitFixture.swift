import AppKit

// Windowless fixtures. Beta refuses the first request like a cancelled Save dialog.
final class Fixture:NSObject,NSApplicationDelegate {
    var refuse=Bundle.main.bundleIdentifier=="com.leolty.AtticFixtureBeta"
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        if refuse {
            refuse=false
            let path=URL(fileURLWithPath:CommandLine.arguments[1])
            try? Data("cancelled".utf8).write(to:path)
            return .terminateCancel
        }
        return .terminateNow
    }
}
let fixture=Fixture()
let app=NSApplication.shared
app.delegate=fixture
DispatchQueue.main.asyncAfter(deadline:.now()+60) {
    fixture.refuse=false
    app.terminate(nil)
}
app.run()
