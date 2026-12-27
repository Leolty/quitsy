import AppKit
import WebKit

final class LoftPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    var onEscape: (() -> Void)?
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

@MainActor
final class Attic: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private let inventory = Inventory()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var panel: LoftPanel!
    private var web: WKWebView!
    private var loaded = false
    private var showing = false
    private var outside: Any?
    private var refresh: Timer?
    private var pending: DispatchWorkItem?
    private var order = "Recent first"
    private var cached: Snapshot?
    private var retries = 0
    #if ATTIC_TEST
    private let testing = CommandLine.arguments.contains("--verify")
    private let example = CommandLine.arguments.contains("--example")
    private let visibleTest = CommandLine.arguments.contains("--panel-test")
    private var baseline: NSRunningApplication?
    #else
    private let testing = false
    private let example = false
    #endif
    private var firstLoad = true
    private let sampling = DispatchQueue(label: "com.leolty.Attic.samples", qos:.utility)
    private let usage = UsageSampler()
    private var meterTimer: Timer?
    private var sampleID = 0
    private var measuring = false
    private var busy = false
    private var walking: Operation?
    private var location = [URL]()
    private var diskEntries: [Int:DiskEntry] = [:]
    private var choosing = false
    private var coat = 0
    // Keep local preview settings in this checkout. A standalone copy uses session preferences.
    private var styleFile: URL? {
        let build=Bundle.main.bundleURL.deletingLastPathComponent()
        guard build.lastPathComponent == "build",
              FileManager.default.fileExists(atPath:build.deletingLastPathComponent().appendingPathComponent("Sources/Visits.swift").path) else { return nil }
        return build.appendingPathComponent("Pip.coat")
    }

    private func publish<T:Encodable>(_ name:String,_ obj:T) {
        guard showing && loaded, let data = try? JSONEncoder().encode(obj),
              let json = String(data:data,encoding:.utf8) else { return }
        web.evaluateJavaScript(name+"("+json+")") { _,err in if let err=err as NSError? {print("Bridge",name,err.userInfo["WKJavaScriptExceptionMessage"] ?? "error")} }
    }
    private func meter(_ enabled:Bool) {
        if enabled==measuring { return }
        sampleID += 1
        measuring=enabled
        busy=false
        meterTimer?.invalidate()
        meterTimer=nil
        sampling.async { [usage] in usage.reset() }
        guard enabled else { return }
        takeSample()
        let current=sampleID
        DispatchQueue.main.asyncAfter(deadline:.now()+0.85) { [weak self] in
            guard let self,self.sampleID==current else {return}
            self.takeSample()
        }
        meterTimer=Timer.scheduledTimer(withTimeInterval:2.5,repeats:true){ [weak self] _ in
            Task { @MainActor in self?.takeSample() }
        }
        meterTimer?.tolerance=0.15
    }
    private func takeSample() {
        guard showing,measuring,!busy,let cached else { return }
        var roots: [Int:pid_t]=[:]
        for app in cached.apps {
            if let pid=inventory.app(for:app.id)?.processIdentifier,pid>0 { roots[app.id]=pid }
        }
        let group=roots, current=sampleID
        let missing=cached.apps.filter{roots[$0.id]==nil}.map(\.id)
        busy=true
        sampling.async { [usage,weak self] in
            let result=usage.collect(group)
            let absent=missing.map{ AppUse(id:$0,ram:nil,cpu:nil,processes:0,incomplete:true) }
            let stats=Readings(readings:result.readings+absent,memory:result.memory,cores:result.cores)
            DispatchQueue.main.async { [weak self] in
                guard let self,self.sampleID==current else {return}
                self.busy=false
                #if ATTIC_TEST
                print("Processes sampled",stats.readings.count,stats.readings.filter{$0.ram != nil}.count,stats.readings.filter{$0.cpu != nil}.count)
                #endif
                self.publish("readings",stats)
            }
        }
    }

    private func selectFolder(){
        guard !choosing else {return}
        choosing=true
        defer{ choosing=false }
        let picker=NSOpenPanel()
        picker.canChooseFiles=false
        picker.canChooseDirectories=true
        picker.canCreateDirectories=false
        picker.allowsMultipleSelection=false
        picker.prompt="Measure"
        picker.message="Compare allocated sizes in this folder. The Attic reads metadata only."
        picker.level = .popUpMenu
        if picker.runModal() == .OK, let url=picker.url {
            location=[url]; scan()
        }
    }
    private func cancelWalk() {
        walking?.cancel()
        walking=nil
    }
    private func scan() {
        guard let url=location.last else {return}
        cancelWalk()
        diskEntries.removeAll()
        publish("scanning",0)
        let job = BlockOperation()
        walking=job
        let back=location.count>1
        job.addExecutionBlock { [weak job, weak self] in
            let scan=FolderWalk(stopped:{ job?.isCancelled != false },progress:{ count in
                DispatchQueue.main.async { [weak job, weak self] in
                    guard let job,job === self?.walking else {return}
                    self?.publish("scanning",count)
                }
            })
            let summary=scan.measure(url,canGoBack:back)
            DispatchQueue.main.async { [weak self,weak job] in
                guard let self,let job,job === self.walking else {return}
                self.walking=nil
                if let summary {
                    self.diskEntries=Dictionary(uniqueKeysWithValues:summary.entries.map{($0.id,$0)})
                    self.publish("diskResult",summary)
                } else {
                    self.publish("diskError","Couldn’t read this location. Choose an accessible local folder.")
                }
            }
        }
        DispatchQueue.global(qos:.utility).async { job.start() }
    }
    private func diskAction(_ action:String,_ id:Int){
        switch action {
        case "folder": selectFolder()
        case "applications": location=[URL(fileURLWithPath:"/Applications",isDirectory:true)];scan()
        case "parent": if location.count>1 {location.removeLast();scan()}
        case "rescan": scan()
        case "stop": cancelWalk()
        case "inside","reveal":
            guard let entry=diskEntries[id],let folder=location.last else { return }
            let destination=folder.appendingPathComponent(entry.name)
            if action=="inside" && entry.folder { location.append(destination);scan() }
            else { hide();NSWorkspace.shared.activateFileViewerSelecting([destination]) }
        default: break
        }
    }


    func applicationDidFinishLaunching(_ note: Notification) {
        if !testing && !example,
           let bundle = Bundle.main.bundleIdentifier,
           let earlier = NSRunningApplication.runningApplications(withBundleIdentifier: bundle)
             .first(where: { $0 != NSRunningApplication.current && !$0.isTerminated }) {
            NSWorkspace.shared.openApplication(at: earlier.bundleURL ?? Bundle.main.bundleURL,
                                              configuration: NSWorkspace.OpenConfiguration())
            NSApp.terminate(nil)
            return
        }
        if let button = status.button {
            button.image = icon()
            button.toolTip = "The Attic"
            button.setAccessibilityLabel("The Attic")
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.target = self
            button.action = #selector(toggle)
        }
        if testing { status.isVisible = false }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self, name: "attic")
        let rect = NSRect(x: 0, y: 0, width: 580, height: 680)
        panel = LoftPanel(contentRect: rect, styleMask: [.nonactivatingPanel, .borderless],
                           backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.onEscape = { [weak self] in self?.hide() }
        panel.isOpaque = false
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isFloatingPanel = true
        let base = NSView(frame: rect)
        base.wantsLayer = true
        base.layer?.cornerRadius = 16
        base.layer?.masksToBounds = true
        base.layer?.backgroundColor = NSColor(calibratedRed:0.15,green:0.1,blue:0.14,alpha:1).cgColor
        web = WKWebView(frame: rect, configuration: config)
        web.autoresizingMask = [.width,.height]
        web.navigationDelegate = self
        web.underPageBackgroundColor = .clear
        base.addSubview(web)
        panel.contentView = base
        if !example {
            inventory.begin()
            inventory.changed = { [weak self] in self?.queueRefresh() }
        }
        if let file=styleFile,let style=try? String(contentsOf:file,encoding:.utf8),let i=Int(style),(0...2).contains(i) { coat=i }
        loadScene()
        if testing {
            DispatchQueue.main.asyncAfter(deadline:.now()+25) { print("Attic verification timed out"); exit(1) }
        }
    }

    private func loadScene() {
        guard let page = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Assets") else {
            fatalError("The Attic is missing its bundled artwork.")
        }
        loaded = false
        inventory.resetIcons()
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        decisionHandler(url?.isFileURL == true && url?.lastPathComponent == "index.html" ? .allow : .cancel)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if retries < 3 { retries += 1; loadScene() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if loaded { show() }
        return true
    }
    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            menu()
        } else if showing { hide() } else if loaded { show() }
    }

    private func position() {
        let item = status.button?.window
        guard let screen = item?.screen ?? NSScreen.main else { return }
        let safe = screen.visibleFrame
        let w: CGFloat = 580
        let h = min(safe.height-16, 680)
        let x = min(max((item?.frame.midX ?? safe.midX)-w/2,safe.minX+8),safe.maxX-w-8)
        panel.setFrame(NSRect(x:floor(x),y:safe.maxY-h-6,width:w,height:h),display:true)
    }
    private func show() {
        let wasOpen = showing
        showing = true
        position()
        update()
        #if ATTIC_TEST
        if testing && CommandLine.arguments.contains("--resource-test") { checkResources(); return }
        if testing && CommandLine.arguments.contains("--switch-test") { checkSwitch(); return }
        if testing && !visibleTest { if example { snapshotExample() } else { verify() }; return }
        baseline = NSWorkspace.shared.frontmostApplication
        #endif
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(web)
        #if ATTIC_TEST
        if testing && visibleTest { testInteraction(); return }
        #endif
        if wasOpen { return }
        outside = NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown]) { [weak self] _ in
            if self?.choosing == false { self?.hide() }
        }
        refresh = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
        refresh?.tolerance = 2
    }
    private func hide() {
        guard showing else { return }
        showing = false
        meter(false)
        cancelWalk()
        if let monitor = outside { NSEvent.removeMonitor(monitor); outside = nil }
        refresh?.invalidate()
        refresh = nil
        panel.orderOut(nil)
        web.evaluateJavaScript("sleep()")
    }
    private func queueRefresh() {
        guard showing && !testing else { return }
        pending?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.update() }
        pending = task
        DispatchQueue.main.asyncAfter(deadline: .now()+0.18, execute: task)
    }
    private func update() {
        guard showing && loaded else { return }
        #if ATTIC_TEST
        let snapshot = example ? examples() : inventory.snapshot()
        #else
        let snapshot = inventory.snapshot()
        #endif
        cached = snapshot
        guard let data = try? JSONEncoder().encode(snapshot),let json = String(data:data,encoding:.utf8) else { return }
        web.evaluateJavaScript("receive(" + json + ", " + String(coat) + ")") { [weak self] _,error in
            if let error {
                print("Scene error",error.localizedDescription, (error as NSError).userInfo["WKJavaScriptExceptionMessage"] ?? "")
                self?.inventory.resetIcons()
            }
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let request = message.body as? [String:Any],
              let action = request["action"] as? String else { return }
        if action == "ready" && !loaded {
            loaded = true
            defer { firstLoad = false }
            if firstLoad && CommandLine.arguments.contains("--quiet") { return }
            if showing { update() } else { show() }
            return
        }
        #if ATTIC_TEST
        if testing,action=="meter",CommandLine.arguments.contains("--resource-test") {
            meter(request["id"] as? Int == 1)
            return
        }
        #endif
        guard showing && !testing else { return }
        let value=request["id"] as? Int ?? 0
        switch action {
        case "meter": meter(value == 1)
        case "coat":
            if (0...2).contains(value) {
                coat=value
                if let file=styleFile { try? String(coat).write(to:file,atomically:true,encoding:.utf8) }
            }
        case "folder","applications","parent","rescan","stop","inside","reveal": diskAction(action,value)
        case "findApp":
            if let url=inventory.app(for:value)?.bundleURL { hide();NSWorkspace.shared.activateFileViewerSelecting([url]) }
        case "quitApp": requestQuit(value)
        case "menu": menu()
        case "sort": sortMenu()
        case "hide": hide()
        case "actions","visit":
            guard !example,let id=request["id"] as? Int,let app=inventory.app(for:id) else { return }
            if action == "visit" { bringForward(app) } else { appMenu(id,app) }
        default: break
        }
    }
    private func bringForward(_ app: NSRunningApplication) {
        hide()
        if app.isHidden { _ = app.unhide() }
        if !app.activate(options: [.activateAllWindows]), let url = app.bundleURL, !app.isTerminated {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at:url,configuration:config)
        }
    }
    @discardableResult private func add(_ menu:NSMenu,_ title:String,_ action:Selector,tag:Int=0) -> NSMenuItem {
        let item=menu.addItem(withTitle:title, action:action,keyEquivalent:"")
        item.target=self
        item.tag=tag
        return item
    }
    private func menu() {
        let m=NSMenu()
        add(m,showing ? "Poke Pip":"Show The Attic",#selector(poke))
        add(m,"Pip’s look",#selector(looks))
        add(m,"How it works",#selector(help))
        m.addItem(.separator())
        add(m,"Quit The Attic",#selector(quit))
        m.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
    }
    @objc private func poke() {
        if !showing { show() } else { web.evaluateJavaScript("poke()") }
    }
    @objc private func looks() {
        if !showing { show() }
        web.evaluateJavaScript("dress()")
    }
    @objc private func help() {
        if !showing { show() }
        web.evaluateJavaScript("document.getElementById('guide').showModal()")
    }
    @objc private func quit() { NSApp.terminate(nil) }
    private func sortMenu() {
        let menu=NSMenu()
        for name in ["Recent first","Away longest","Longest open","Name"] {
            add(menu,name,#selector(sort(_:))).state = name == order ? .on : .off
        }
        menu.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
    }
    @objc private func sort(_ sender:NSMenuItem) {
        order=sender.title
        web.callAsyncJavaScript("reorder(name)",arguments:["name":order],in:nil,in:.page) { _ in }
    }
    private func appMenu(_ id:Int,_ app:NSRunningApplication) {
        let m=NSMenu()
        let name=app.localizedName ?? "App"
        add(m,"Switch to "+name,#selector(visit(_:)),tag:id)
        if app.bundleURL != nil { add(m,"Show in Finder",#selector(findApp(_:)),tag:id) }
        if !["com.apple.finder","com.apple.loginwindow"].contains(app.bundleIdentifier ?? "") {
            m.addItem(.separator())
            add(m,"Quit "+name+"…",#selector(endApp(_:)),tag:id)
        }
        m.popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
    }
    @objc private func visit(_ item:NSMenuItem) {
        if let app=inventory.app(for:item.tag) { bringForward(app) }
    }
    @objc private func findApp(_ item:NSMenuItem) {
        if let url=inventory.app(for:item.tag)?.bundleURL { hide();NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
    @objc private func endApp(_ item:NSMenuItem) { requestQuit(item.tag) }
    private func requestQuit(_ id:Int) {
        guard let app=inventory.app(for:id), !["com.apple.finder","com.apple.loginwindow"].contains(app.bundleIdentifier ?? "") else { return }
        choosing=true
        defer {choosing=false}
        let alert=NSAlert()
        alert.messageText="Quit "+(app.localizedName ?? "this app")+"?"
        alert.informativeText="This asks the app to quit normally, including all of its windows."
        alert.addButton(withTitle:"Cancel")
        alert.addButton(withTitle:"Quit")
        alert.window.level = .popUpMenu
        if alert.runModal() == .alertSecondButtonReturn,
           let live=inventory.app(for:id) {
            if live.terminate() { hide() }
            else { web.evaluateJavaScript("notice('That app couldn’t be asked to quit.')") }
        }
    }

    private func icon() -> NSImage {
        let im = NSImage(size:NSSize(width:20,height:19),flipped:false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()
            let strand = NSBezierPath()
            strand.lineWidth=1.1
            strand.move(to:NSPoint(x:10,y:19));strand.line(to:NSPoint(x:10,y:13));strand.stroke()
            for s: CGFloat in [-1,1] {
                for i in 0..<3 {
                    let p=NSBezierPath(),y=CGFloat(i)*2.6
                    p.move(to:NSPoint(x:10+s*4,y:5+y))
                    p.curve(to:NSPoint(x:10+s*9,y:2+y),controlPoint1:NSPoint(x:10+s*7,y:8+y),controlPoint2:NSPoint(x:10+s*9,y:6+y))
                    p.lineCapStyle = .round;p.lineWidth=1.25;p.stroke()
                }
            }
            NSBezierPath(ovalIn:NSRect(x:3.8,y:2.2,width:12.4,height:12)).fill()
            for x in [6.0,10.4] {
                NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
                NSBezierPath(ovalIn:NSRect(x:x,y:5.3,width:3.6,height:4.5)).fill()
                NSGraphicsContext.current?.cgContext.setBlendMode(.normal)
            }
            return true
        }
        im.isTemplate = true
        return im
    }

    #if ATTIC_TEST
    // The verification run never selects, quits or prints the names of other applications.
    private func verify() {
        DispatchQueue.main.asyncAfter(deadline:.now()+1.6) {
            self.web.evaluateJavaScript("""
              (() => {
                const els=Array.from(document.querySelectorAll('.app'))
                if(els.length !== items.length || els.some(el => !el.querySelector('img').naturalWidth))return -1
                poke()
                reorder('Longest open')
                if(!stage.getImageData(300,252,1,1).data[3])return -2
                return els.length
              })()
              """) { value, error in
                if let error=error as NSError? { print("verification exception", error.userInfo["WKJavaScriptExceptionMessage"] ?? "unknown",error.userInfo["WKJavaScriptExceptionLineNumber"] ?? -1) }
                let n=value as? Int ?? -3
                let count=self.cached?.apps.count ?? -4
                let ages=self.cached?.apps.filter { $0.age != nil }.count ?? 0
                print("Native panel verification. Apps", count, "launch times", ages, "rendered", n, error?.localizedDescription ?? "")
                exit(n == count ? 0 : 1)
            }
        }
    }

    private func testInteraction() {
        DispatchQueue.main.asyncAfter(deadline:.now()+2) {
            let check = """
              (() => {
                window.framesChecked = 0
                const start=performance.now()
                const original = paint
                paint = x => { framesChecked++;original(x) }
                document.getElementById("pip").click()
              })()
              """
            self.web.evaluateJavaScript(check) { _,err in
                if let err { print(err);exit(1) }
                DispatchQueue.main.asyncAfter(deadline:.now()+2) {
                    self.web.evaluateJavaScript("JSON.stringify([framesChecked,chosen,!!document.querySelector('.picked')])") { value,error in
                        let first = NSWorkspace.shared.frontmostApplication
                        print("Front app preserved:",self.baseline == first, "Panel visible:",self.panel.isVisible,
                              "Frames in two seconds, chosen ID, tug:",value ?? "No response",error?.localizedDescription ?? "")
                        self.hide()
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.2) {
                            self.web.evaluateJavaScript("shown") { result,error in
                                let sleeping = result as? Bool == false && !self.panel.isVisible
                                print("Animation paused with panel:",sleeping)
                                exit(sleeping && value != nil ? 0 : 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func snapshotExample() {
        DispatchQueue.main.asyncAfter(deadline:.now()+2) {
            let prepare = """
              paint({days:32.15, t:2.2, lookX:-0.55,lookY:0.3})
              """
            self.web.evaluateJavaScript(prepare) { _, err in
                if let err { print(err); exit(1) }
                let config = WKSnapshotConfiguration()
                config.snapshotWidth = 1160
                self.web.takeSnapshot(with: config) { image,error in
                    guard let tiff = image?.tiffRepresentation,
                          let png = NSBitmapImageRep(data:tiff)?.representation(using:.png,properties:[:])
                    else { print(error?.localizedDescription ?? "No snapshot"); exit(1) }
                    let target=URL(fileURLWithPath:"work/Native.png")
                    do { try png.write(to:target);print("Rendered the ten-app WebKit fixture");exit(0) }
                    catch { print(error);exit(1) }
                }
            }
        }
    }

    private func examples() -> Snapshot {
        let names = ["Safari","Terminal","Notes","Slack","Music","Mail","Messages","Photos","Preview","Calculator"]
        let hours=[769,769,195,768,52,768,767,123,765,323]
        let minutes=[0,3,18,42,86,216,580,1640,5170,16402]
        let apps=names.enumerated().map { i,name in
            let url=URL(fileURLWithPath:"work/icons/").appendingPathComponent(name+".png")
            let icon=(try? Data(contentsOf:url)).map { "data:image/png;base64,"+$0.base64EncodedString() }
            return Tile(id:i+1,name:name,age:Double(hours[i]*3600-i*64),front:i==0,
                        away:Double(minutes[i]*60),min:0,icon:icon)
        }
        return Snapshot(days:32.15,apps:apps,reduce:false)
    }
    #endif
}

#if ATTIC_TEST
extension Attic {
    private func probeApp(_ name:String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier:"com.leolty.AtticFixture"+name).first
    }
    func checkResources() {
        web.evaluateJavaScript("switchView('ram')")
        DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {
            self.web.evaluateJavaScript("""
              (() => {
                const memory=resourceList().filter(row=>row.ram!=null).length
                const cpu=resourceList().filter(row=>row.cpu!=null).length
                const helpers=resourceList().reduce((n,row)=>n+Math.max(0,(row.processes??0)-1),0)
                switchView("cpu")
                const rows=document.querySelectorAll('#rank .heavy').length
                switchView("disk")
                return [memory,cpu,helpers,rows]
              })()
              """) { result,error in
                guard let values=result as? [Int], values.count==4,values[0]>0,values[1]>0 else {
                    print("No readings",result ?? "nil",error?.localizedDescription ?? "");exit(1)
                }
                print("Real panel: memory, CPU, helpers and total apps", values)
                self.location=[Bundle.main.resourceURL!.appendingPathComponent("Assets")]
                self.scan()
                DispatchQueue.main.asyncAfter(deadline:.now()+1.3) {
                    self.web.evaluateJavaScript("folder?.entries?.length ?? -1") { count,_ in
                        print("Storage rows from app resources:",count ?? "unavailable","sampling stopped:",!self.measuring)
                        exit((count as? Int ?? 0)>0 && !self.measuring ? 0:1)
                    }
                }
            }
        }
    }
    func checkSwitch() {
        guard let alpha=probeApp("Alpha"), let beta=probeApp("Beta"),
              let alphaID=cached?.apps.first(where:{ inventory.app(for:$0.id) == alpha })?.id else {
            print("Fixtures missing")
            exit(1)
        }
        let before = NSWorkspace.shared.frontmostApplication == beta
        bringForward(alpha)
        DispatchQueue.main.asyncAfter(deadline:.now()+1.25) {
            let foreground = NSWorkspace.shared.frontmostApplication == alpha
            let snap=self.inventory.snapshot()
            let observed=snap.apps.contains { self.inventory.app(for:$0.id)==beta && ($0.away ?? -1) >= 0 }
            let focused=snap.apps.first { $0.id==alphaID }?.front == true
            let sent = alpha.terminate()
            DispatchQueue.main.asyncAfter(deadline:.now()+1.25) {
                let removed = !self.inventory.snapshot().apps.contains { $0.id == alphaID }
                print("Started on Beta", before, "activated Alpha",foreground,"tracked switch",focused && observed,"normal quit",sent && removed)
                _ = beta.terminate()
                exit(foreground && focused && observed && sent && removed ? 0 : 1)
            }
        }
    }
}
#endif

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let delegate = Attic()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
