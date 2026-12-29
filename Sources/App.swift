import AppKit
import ServiceManagement

@MainActor
final class Quitsy:NSObject,NSApplicationDelegate,NSWindowDelegate,NSMenuItemValidation {
    var status:NSStatusItem?
    var ready=false
    var quiet=false
    var familyLock:Int32 = -1
    var familyDirectory:URL {
        if let home=ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"],home.hasPrefix("/") {
            return URL(fileURLWithPath:home).appendingPathComponent("Library/Application Support/Quitsy")
        }
        return FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Quitsy")
    }
    var window:NSWindow?
    var standing=false              // a window of its own, with a place in the Dock
    lazy var settings=SettingsWindow()
    var shortcut:Shortcut?
    var recalled=[pid_t:Date]()     // likely last uses, from before we were running
    let inventory=Inventory()
    // One window, one size. It exists only while it is on screen.
    var home:Home?
    var outside:Any?
    var refresh:Timer?
    var pending:DispatchWorkItem?
    lazy var kin:Kin = {
        #if QUITSY_TEST
        let dir=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("work/native/data")
        #else
        let dir=familyDirectory
        #endif
        return Kin(file:testRun || measuring ? nil:dir.appendingPathComponent("Family.json"))
    }()
    var dialog=false
    var sampleData=[Tile](),sampleDays:Double?
    private var homes=[Int:URL]()
    lazy var requests=Requests(defaults:testRun || measuring ? nil:.standard)
    var sampleRequests=Requests()
    private var sampleSerial=100_000
    var prepared=false
    var use=[Int:AppUse]()
    let worker=DispatchQueue(label:"com.leolty.Quitsy.usage",qos:.utility)
    let sampler=UsageSampler()
    var meter:Timer?
    var generation=0
    var inFlight=false
    var demo=false
    let cores=Double(max(1,ProcessInfo.processInfo.activeProcessorCount))
    var testRun=false
    var measuring=false

    func applicationWillFinishLaunching(_ notification:Notification) {
        quiet=Launch.background(NSAppleEventManager.shared().currentAppleEvent)
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        quiet=quiet || Launch.background(NSAppleEventManager.shared().currentAppleEvent) || CommandLine.arguments.contains("--quiet")
        Task { [weak self] in
            guard let self else{return}
            guard await Launch.takeOver() else{self.notice(Words.busy);NSApp.terminate(nil);return}
            self.start()
        }
    }
    func start() {
        #if QUITSY_TEST
        if Bundle.main.bundleIdentifier=="com.leolty.Quitsy.Takeover" {
            testRun=true
            let base=Bundle.main.bundleURL.deletingLastPathComponent()
            show()
            window?.ignoresMouseEvents=true
            window?.orderFront(nil)
            try? Data("panel=\(window?.isVisible==true)".utf8).write(to:base.appendingPathComponent("new.txt"))
            DispatchQueue.main.asyncAfter(deadline:.now()+0.8){NSApp.terminate(nil)}
            return
        }
        if CommandLine.arguments.contains("--fixtures") {
            testRun=true
            Task {await fixtureTest()}
            return
        }
        #endif
        #if QUITSY_TEST
        measuring=CommandLine.arguments.contains("--measure")
        #endif
        #if !QUITSY_TEST
        // A second guard for launches racing Launch Services registration.
        // Hold the descriptor until process exit, including the final save.
        try? FileManager.default.createDirectory(at:familyDirectory,withIntermediateDirectories:true)
        familyLock=open(familyDirectory.appendingPathComponent(".owner").path,O_CREAT|O_RDWR|O_CLOEXEC,0o600)
        if familyLock>=0 && flock(familyLock,LOCK_EX|LOCK_NB) != 0 {
            notice(Words.busy);NSApp.terminate(nil);return
        }
        #endif
        Kit.warm()
        Prefs.apply()
        MainMenu.install(self)
        inventory.begin()
        _=realData(activity:!quiet)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(shuttingDown),name:NSWorkspace.willPowerOffNotification,object:nil)
        inventory.changed={ [weak self] active in
            guard let self else{return}
            _=self.realData(activity:active,sync:false)
            self.queueUpdate()
        }
        let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status=item
        item.autosaveName="Quitsy"
        let defaults=UserDefaults.standard
        if !defaults.bool(forKey:"QuitsyStatusCreated") {
            item.isVisible=true
            defaults.set(true,forKey:"QuitsyStatusCreated")
        }
        if let button=item.button{
            button.image=Self.statusArt()
            button.toolTip=Words.title;button.setAccessibilityLabel(Words.title)
            button.sendAction(on:[.leftMouseUp,.rightMouseUp])
            button.target=self;button.action=#selector(toggle)
        }
        #if QUITSY_TEST
        if measuring {Task {await measure()};return}
        #endif
        if let owner=item.button?.window {
            NotificationCenter.default.addObserver(self,selector:#selector(anchorMoved),name:NSWindow.didMoveNotification,object:owner)
        }
        ready=true
        SettingsWindow.resident={[weak self] in let t=self?.tenant();return (t?.growth ?? Growth(2),t?.coat ?? Markings.bitsy)}
        recall()
        NotificationCenter.default.addObserver(self,selector:#selector(prefsChanged),name:Prefs.changed,object:nil)
        shortcut=Shortcut{[weak self] in self?.toggle()}
        shortcut?.on=Prefs.shortcut
        // Opened by hand, it is an app like any other. Opened at login, it
        // waits in the menu bar.
        if !quiet {show(standing:true)}
        Launch.reportIfRequested { [weak self] in
            (self?.status,self?.window,self?.quiet ?? false)
        }
    }
    @objc private func shuttingDown(){
        kin.closing=true
        // An unsaved document can call the restart off.
        DispatchQueue.main.asyncAfter(deadline:.now()+180){[weak self] in self?.kin.closing=false}
    }
    func applicationWillTerminate(_ notification:Notification){
        if ready && !testRun && !measuring {kin.finish()}
    }
    @objc private func anchorMoved(){
        guard let panel=window,!standing,!dialog,let owner=status?.button?.window else{return}
        let screens=NSScreen.screens.map(\.visibleFrame)
        guard let r=Launch.placed(owner.frame,screens:screens) else{return}
        let box=Launch.frame(anchor:r,screens:screens,preferred:owner.screen?.visibleFrame,size:Home.size)
        if box.size==panel.frame.size && box.origin != panel.frame.origin {panel.setFrameOrigin(box.origin)}
    }
    static func statusArt()->NSImage {
        let image=NSImage(size:NSSize(width:18,height:18),flipped:false){_ in
            ellipse(Box(x:2.05,y:4.5,width:13.9,height:9.7),.black)
            for x in [CGFloat(2.35),15.65]{
                ellipse(Box(x:x-1.87,y:4.1,width:3.74,height:5.4),.black)
            }
            NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
            for x in [CGFloat(6.55),11.45]{
                ellipse(Box(x:x-2,y:6.56,width:4,height:4.06),.black)
            }
            NSGraphicsContext.current?.cgContext.setBlendMode(.normal)
            return true
        }
        image.isTemplate=true
        return image
    }
    func realData(activity:Bool=false,sync:Bool=true)->Snapshot {
        let snapshot=kin.observe(inventory.snapshot(sync:sync),activity:activity){_ in []}
        if home==nil || demo {requests.observe(snapshot.apps)}
        if !homes.isEmpty {
            let keep=Set(requests.pending.keys).union(requests.background.keys).union(requests.recent.map(\.id))
            homes=homes.filter{keep.contains($0.key)}
        }
        return snapshot
    }
    func data(activity:Bool=false) -> Snapshot {
        if demo {
            return Snapshot(days:sampleDays,apps:sampleData,reduce:!testRun && !measuring && NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        }
        let snapshot=realData(activity:activity)
        let rows=snapshot.apps.map{ item ->Tile in
            var a=item
            a.use=use[a.id]
            a.guess=recalled[a.process].map{max(0,Date().timeIntervalSince($0))}
            return a
        }
        return Snapshot(days:snapshot.days,apps:rows,reduce:snapshot.reduce)
    }

    func recall(){
        let apps=inventory.running.map{($0.processIdentifier,$0.bundleURL,$0.launchDate)}
        DispatchQueue.global(qos:.utility).async{[weak self] in
            let found=Recall.look(apps)
            DispatchQueue.main.async{
                guard let self,!found.isEmpty else{return}
                self.recalled=found;self.queueUpdate()
            }
        }
    }
    func icon(_ a:Tile)->NSImage? {
        demo ? Example.icon(a.name):inventory.app(for:a.id)?.icon
    }
    func place()->Box {
        if testRun {return Box(origin:.zero,size:Home.size)}
        let anchor=status?.button?.window
        return Launch.frame(anchor:anchor?.frame,screens:NSScreen.screens.map(\.visibleFrame),preferred:(Launch.usable(anchor?.frame)==nil ? NSScreen.main:anchor?.screen)?.visibleFrame,size:Home.size)
    }
    func requestQuit(_ a:Tile)->Bool{
        guard a.canQuit,!(demo ? sampleRequests:requests).locked(a) else{return false}
        if demo {
            let book=sampleRequests
            guard sampleData.contains(where:{$0.id==a.id}) else{return false}
            DispatchQueue.main.asyncAfter(deadline:.now()+0.25){[weak self] in
                guard let self,self.demo,self.sampleRequests===book else{return}
                self.sampleData.removeAll{$0.id==a.id};self.update()
            }
            return true
        }
        guard (testRun || Prefs.leftOut[a.key]==nil),let app=inventory.app(for:a.id),app.processIdentifier==a.process,
              (app.bundleIdentifier ?? app.bundleURL?.path ?? app.localizedName ?? Words.application)==a.key,
              app.activationPolicy == .regular,!Tile.protected(app.bundleIdentifier ?? ""),
              !app.isTerminated,app != NSRunningApplication.current else{return false}
        #if QUITSY_TEST
        // The study build cannot send a quit request to a real application.
        guard CommandLine.arguments.contains("--fixtures"),let bid=app.bundleIdentifier,let name=["Alpha","Beta","Gamma","Delta"].first(where:{bid=="com.leolty.AtticFixture"+$0}),
              let path=app.bundleURL?.standardizedFileURL.path,path==FileManager.default.currentDirectoryPath+"/work/native/fixtures/"+name+".app" else{return false}
        #endif
        // Where it is, in case it is wanted again.
        homes[a.id]=app.bundleURL
        if app.terminate() {inventory.watchExit(a.id);return true}
        homes[a.id]=nil;return false
    }
    // Opens what has just quit, without bringing it forward.
    func openAgain(_ a:Tile)->Bool{
        if demo {
            sampleSerial+=1
            sampleData.append(Tile(id:sampleSerial,name:a.name,age:0,front:false,away:0,min:0,key:a.key,process:0,use:a.use))
            update();return true
        }
        guard let url=homes[a.id],FileManager.default.fileExists(atPath:url.path) else{return false}
        let how=NSWorkspace.OpenConfiguration();how.activates=false;how.addsToRecentItems=false
        #if QUITSY_TEST
        how.arguments=ProcessInfo.processInfo.environment["AGAIN"].map{[$0]} ?? []
        #endif
        NSWorkspace.shared.openApplication(at:url,configuration:how){[weak self] _,error in
            if error != nil {DispatchQueue.main.async{self?.home?.say(Words.lost(a.name))}}
        }
        return true
    }
    @objc private func toggle(){
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control)==true {
            if let button=status?.button {presentMenu(button)}
        }else if standing,let window {
            // It is already open somewhere. Bring it here.
            NSApp.activate(ignoringOtherApps:true);window.deminiaturize(nil);window.makeKeyAndOrderFront(nil)
        }else if window != nil {hide()}else{show()}
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{
        guard ready else{return true}
        if standing,let window {window.deminiaturize(nil);window.makeKeyAndOrderFront(nil)}else{show(standing:true)}
        return false
    }
    // Who lives here: as old as the last restart, and somebody else after each.
    func tenant()->(growth:Growth,coat:Int,new:Bool) {
        if demo {return (Growth(days:sampleDays ?? 0),(sampleDays ?? 0)<1 ? 1:Markings.bitsy,(sampleDays ?? 0)<1)}
        let (g,c,new)=natural()
        let growth=[Prefs.Age.baby:Growth(0),.grown:Growth(2),.old:Growth(4)][Prefs.age] ?? g
        return (growth,Prefs.coat ?? c,new && Prefs.age != .grown && Prefs.age != .old)
    }
    func natural()->(Growth,Int,Bool) {
        let boot=Inventory.bootTime() ?? Date(),growth=Growth(days:max(0,Date().timeIntervalSince(boot)/86400))
        if testRun || measuring {return (growth,Markings.bitsy,false)}
        let store=UserDefaults.standard
        guard let last=store.object(forKey:"ResidentBoot") as? Date else{
            store.set(boot,forKey:"ResidentBoot");store.set(Markings.bitsy,forKey:"ResidentCoat")
            return (growth,Markings.bitsy,growth.stage<1)
        }
        var coat=min(Markings.coats-1,max(0,store.integer(forKey:"ResidentCoat")))
        let new=boot.timeIntervalSince(last)>300
        if new {
            coat=(coat+1+Int(boot.timeIntervalSince1970/60)%(Markings.coats-1))%Markings.coats
            store.set(boot,forKey:"ResidentBoot");store.set(coat,forKey:"ResidentCoat")
        }
        return (growth,coat,new && growth.stage<1)
    }
    func show(sample example:Snapshot?=nil,hour:Hour?=nil,standing own:Bool=false){
        hide()
        standing=own;let hour=hour ?? Prefs.hour
        if ready {recall()}
        demo=example != nil
        if demo && !testRun {sampleRequests=Requests()}
        sampleData=example?.apps ?? [];sampleDays=example?.days
        let box=place()
        let panel=own ? NSWindow(contentRect:box,styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
            :FamilyPanel(contentRect:box,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        panel.isReleasedWhenClosed=false;panel.hasShadow=true
        panel.acceptsMouseMovedEvents=true
        if let panel=panel as? FamilyPanel {
            panel.backgroundColor = .clear;panel.isOpaque=false;panel.level = .popUpMenu
            panel.hidesOnDeactivate=false;panel.isFloatingPanel=true
            panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
            panel.dismiss={ [weak self] in self?.hide() }
        }else{
            panel.title=Words.title;panel.titleVisibility = .hidden;panel.titlebarAppearsTransparent=true
            panel.appearance=NSAppearance(named:.darkAqua)
            panel.collectionBehavior=[.fullScreenNone]
            panel.standardWindowButton(.zoomButton)?.isEnabled=false
            panel.delegate=self
        }
        let page=Home(snapshot:data(activity:true),hour:hour,sample:demo,order:testRun || measuring || demo ? .open:Prefs.opens ?? Prefs.lastAsked,standing:own,requests:demo ? sampleRequests:requests,resident:tenant()){[weak self] in self?.icon($0)}
        page.quit={ [weak self] in self?.requestQuit($0) ?? false }
        page.look={ [weak self] in self?.update() }
        page.bring={ [weak self] in self?.bring($0) }
        page.again={ [weak self] in self?.openAgain($0) ?? false }
        page.asked={ [weak self] in self?.sortBy($0) }
        page.openMenu={ [weak self] in self?.presentMenu($0) }
        page.leaveOut={ a in Prefs.leftOut[a.key]=a.name }
        // On a small screen everything shrinks together.
        page.frame=Box(origin:.zero,size:box.size);page.bounds=Box(origin:.zero,size:Home.size)
        home=page;window=panel;panel.contentView=page
        if testRun {page.raise();return}
        if measuring {
            panel.level = .normal;panel.ignoresMouseEvents=true;panel.orderBack(nil)
        }else{
            if own {
                panel.center()
                if UserDefaults.standard.object(forKey:"WindowAt") != nil {panel.setFrameTopLeftPoint(NSPointFromString(UserDefaults.standard.string(forKey:"WindowAt") ?? ""))}
                if !NSScreen.screens.contains(where:{$0.visibleFrame.insetBy(dx:-20,dy:-20).contains(panel.frame)}) {panel.center()}
                NSApp.setActivationPolicy(.regular);NSApp.activate(ignoringOtherApps:true)
            }
            panel.makeKeyAndOrderFront(nil);panel.makeFirstResponder(page)
        }
        if !Kit.ready {
            // Only right after an update: the picture is compiled once.
            Task { [weak self,weak page] in
                while !Kit.ready && !Kit.failed {try? await Task.sleep(nanoseconds:30_000_000)}
                guard let self,let page,self.home===page else{return}
                Kit.failed ? self.notice(Words.noGraphics):page.raise()
            }
        }else{page.raise()}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.5){[weak self,weak panel] in
            guard let self,let panel,self.window===panel else{return}
            self.prepared=true;self.sample()
        }
        if page.order.metered && !demo {startMeter()}
        if !measuring && !own {outside=NSEvent.addGlobalMonitorForEvents(matching:[.leftMouseDown,.rightMouseDown,.otherMouseDown]){[weak self] _ in if self?.dialog==false {self?.hide()}}}
        if !demo {
            refresh=Timer.scheduledTimer(withTimeInterval:25,repeats:true){ [weak self] _ in
                MainActor.assumeIsolated {self?.update();if self?.meter==nil {self?.sample()}}
            }
            refresh?.tolerance=2
        }
    }
    // Its own window. Closed, it goes back to the menu bar.
    func windowWillClose(_ n:Notification){hide()}
    func windowDidMove(_ n:Notification){
        if standing,let window {UserDefaults.standard.set(NSStringFromPoint(Point(x:window.frame.minX,y:window.frame.maxY)),forKey:"WindowAt")}
    }
    func windowDidChangeOcclusionState(_ n:Notification){
        if standing,let window {home?.stage?.covered = !window.occlusionState.contains(.visible)}
    }
    func bring(_ a:Tile){
        guard !demo,!testRun,!measuring,let app=inventory.app(for:a.id) else{return}
        if !standing {hide()}
        app.unhide()
        NSApp.yieldActivation(to:app)
        if !app.activate(from:.current,options:[.activateAllWindows]) {app.activate(options:[.activateAllWindows])}
    }
    func hide(){
        if let outside {NSEvent.removeMonitor(outside);self.outside=nil}
        prepared=false
        sampleData=[]
        pending?.cancel();pending=nil;refresh?.invalidate();refresh=nil
        stopMeter()
        window?.animationBehavior = .none
        window?.orderOut(nil)
        home?.lower();home=nil
        window?.delegate=nil
        window?.contentView=nil;window=nil
        demo=false
        if standing {standing=false;NSApp.setActivationPolicy(.accessory)}
    }
    func queueUpdate(){
        guard window != nil,!demo else{return}
        pending?.cancel()
        let task=DispatchWorkItem{[weak self] in self?.update()}
        pending=task
        DispatchQueue.main.asyncAfter(deadline:.now()+0.12,execute:task)
    }
    func update(){
        guard let home else{return}
        let next=Prefs.hour
        if !testRun && !measuring && !demo && home.hour != next {home.setHour(next)}
        home.refresh(data())
    }
    func stopMeter(){
        generation+=1
        meter?.invalidate();meter=nil;inFlight=false;use.removeAll()
        worker.async{[sampler] in sampler.reset()}
    }
    // Memory is read once when the window opens and now and then after that.
    // Only a list of readings needs them every few seconds.
    func startMeter(){
        guard !demo,meter==nil else{return}
        sample()
        let token=generation
        DispatchQueue.main.asyncAfter(deadline:.now()+0.47){ [weak self] in
            if self?.generation==token {self?.sample()}
        }
        meter=Timer.scheduledTimer(withTimeInterval:2.5,repeats:true){[weak self] _ in
            MainActor.assumeIsolated{self?.sample()}
        }
    }
    func sample(){
        guard !inFlight,!demo,let apps=home?.snapshot.apps else{return}
        let roots=Dictionary(uniqueKeysWithValues:apps.filter(\.docked).map{($0.id,$0.process)})
        let token=generation
        inFlight=true
        worker.async{[weak self,sampler] in
            let read=sampler.collect(roots)
            DispatchQueue.main.async{
                guard let self,self.generation==token else{return}
                // CPU is a share of the whole Mac, and it settles slowly, so
                // that nothing jumps about because of one busy second.
                for r in read.readings {
                    let was=self.use[r.id]?.cpu,now=r.cpu.map{$0/self.cores}
                    self.use[r.id]=AppUse(id:r.id,ram:r.ram,cpu:now.map{n in was.map{$0+(n-$0)*0.35} ?? n} ?? was,processes:r.processes,incomplete:r.incomplete)
                }
                self.inFlight=false;self.update()
            }
        }
    }
    func presentMenu(_ sender:NSView){
        let menu=NSMenu()
        menu.autoenablesItems=false
        func add(_ title:String,_ action:Selector)->NSMenuItem{
            let item=menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            item.target=self
            return item
        }
        if !standing {_=add(Words.standing,#selector(stand))}
        _=add(demo ? Words.back:Words.sample,#selector(sampleMode))
        menu.addItem(.separator())
        let s=add(Words.settings,#selector(openSettings));s.keyEquivalent=",";s.keyEquivalentModifierMask = .command
        menu.addItem(.separator())
        _=add(Words.quit,#selector(quitApp))
        menu.popUp(positioning:nil,at:Point(x:0,y:sender.bounds.maxY+2),in:sender)
    }
    func sortBy(_ selected:Order){
        home?.sort(selected)
        if !demo && !measuring && !testRun {Prefs.lastAsked=selected}
        if selected.metered && !demo {startMeter()}else{stopMeter()}
    }
    func notice(_ text:String){
        let before=dialog
        dialog=true;defer{dialog=before}
        NSApp.activate(ignoringOtherApps:true)
        let alert=NSAlert()
        alert.messageText=text
        alert.window.level = .modalPanel
        alert.runModal()
    }
    @objc func sampleMode(){demo ? show(standing:standing):show(sample:Example.picture(),standing:standing)}
    @objc func stand(){show(sample:demo ? Example.picture():nil,standing:true)}
    @objc func openSettings(){settings.open()}
    @objc func askFromMenu(_ sender:NSMenuItem){if home != nil {sortBy(Order.asked[sender.tag])}}
    @objc func validateMenuItem(_ item:NSMenuItem)->Bool {
        guard item.action==#selector(askFromMenu) else{return true}
        item.state=home?.order==Order.asked[item.tag] ? .on:.off
        return home != nil
    }
    @objc private func prefsChanged(){
        shortcut?.on=Prefs.shortcut
        guard let home else{return}
        if !demo {home.setResident(tenant())}
        update()
    }
    @objc func quitApp(){NSApp.terminate(nil)}
}
