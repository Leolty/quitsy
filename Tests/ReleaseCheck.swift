import AppKit
import Darwin

struct Stats {
    var r=rusage_info_v6()
    let t=mach_absolute_time()
    init(_ pid:pid_t) {
        let v=withUnsafeMutablePointer(to:&r){p in
            p.withMemoryRebound(to:rusage_info_t?.self,capacity:1){proc_pid_rusage(pid,RUSAGE_INFO_V6,$0)}
        }
        precondition(v==0)
    }
    func report(_ start:Stats){
        var tb=mach_timebase_info_data_t()
        mach_timebase_info(&tb)
        let seconds=Double(t-start.t)*Double(tb.numer)/Double(tb.denom)*1e-9
        let core=Double(r.ri_system_time+r.ri_user_time-start.r.ri_user_time-start.r.ri_system_time)*100/Double(t-start.t)
        let energy=Double(r.ri_energy_nj-start.r.ri_energy_nj)*1e-9
        print(String(format:"Closed %.2f s, footprint %.2f MB, %.4f%% of one core, %.5f J, %.3f mW",seconds,Double(r.ri_phys_footprint)/1e6,core,energy,energy*1000/seconds))
    }
}

@main struct ReleaseCheck {
    static let base=URL(fileURLWithPath:FileManager.default.currentDirectoryPath+"/work/native/startup")
    static func wait(_ ms:UInt64) async {try? await Task.sleep(nanoseconds:ms*1000000)}
    static func windows(_ pid:pid_t)->[CGRect] {
        let list=CGWindowListCopyWindowInfo([.optionAll],kCGNullWindowID) as? [[String:Any]] ?? []
        return list.compactMap{ info in
            guard info["kCGWindowOwnerPID"] as? Int==Int(pid),let b=info["kCGWindowBounds"] as? [String:Double] else{return nil}
            return CGRect(x:b["X"]!,y:b["Y"]!,width:b["Width"]!,height:b["Height"]!)
        }
    }
    @MainActor static func main()async throws {
        let test=CommandLine.arguments[1]
        let login=test=="Login" || test=="Closed"
        let dir=base.appendingPathComponent(test)
        let home=dir.appendingPathComponent("home")
        let file=home.appendingPathComponent("Library/Application Support/Quitsy/Family.json")
        let id="com.leolty.Quitsy.ReleaseCheck."+test+"."+CommandLine.arguments[2]
        let fm=FileManager.default
        let prefs=home.appendingPathComponent("Library/Preferences/"+id+".plist")
        try fm.createDirectory(at:prefs.deletingLastPathComponent(),withIntermediateDirectories:true)
        try fm.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try (["NSStatusItem VisibleCC Item-0":false] as NSDictionary).write(to:prefs)
        if test=="Startup" {
            for item in [file,file.appendingPathExtension("backup")] {try Data("damaged".utf8).write(to:item)}
        }
        func launch(_ name:String)async throws->NSRunningApplication{
            let u=dir.appendingPathComponent(name+".app")
            guard Bundle(url:u)?.bundleIdentifier==id else{throw CocoaError(.fileReadUnknown)}
            let config=NSWorkspace.OpenConfiguration()
            config.activates=false
            config.createsNewApplicationInstance=(name=="Two")
            config.arguments=["-NSStatusItem VisibleCC Item-0","0"]
            config.addsToRecentItems=false
            config.environment=["CFFIXED_USER_HOME":home.path,"HOME":home.path,"TMPDIR":base.path]
            if test=="Login" {
                let event=NSAppleEventDescriptor(eventClass:AEEventClass(kCoreEventClass),eventID:AEEventID(kAEOpenApplication),targetDescriptor:nil,returnID:AEReturnID(kAutoGenerateReturnID),transactionID:AETransactionID(kAnyTransactionID))
                event.setParam(NSAppleEventDescriptor(boolean:true),forKeyword:AEKeyword(keyAELaunchedAsLogInItem))
                config.appleEvent=event
            }
            if test=="Closed" {config.arguments.append("--quiet")}
            let a=try await NSWorkspace.shared.openApplication(at:u,configuration:config)
            print("requested",name,"received",a.bundleURL?.lastPathComponent ?? "-",a.processIdentifier)
            fflush(stdout)
            guard a.bundleIdentifier==id,a.bundleURL?.standardizedFileURL.path==u.path else{throw CocoaError(.executableLoad)}
            return a
        }
        var launched=[NSRunningApplication]()
        defer {for a in launched where !a.isTerminated && a.bundleIdentifier==id && a.bundleURL?.path.hasPrefix(dir.path+"/")==true {_=a.terminate()}}
        let first=try await launch("One")
        launched.append(first)
        func geometry(_ app:NSRunningApplication)async throws->[String:Any]{
            let record=home.appendingPathComponent("geometry-\(app.processIdentifier)-2700.json")
            for _ in 0..<270 {
                if fm.fileExists(atPath:record.path) {break}
                await wait(75)
            }
            guard let d=try? Data(contentsOf:record) else{return [:]}
            print(String(decoding:d,as:UTF8.self))
            return try JSONSerialization.jsonObject(with:d) as! [String:Any]
        }
        let measured=try await geometry(first)
        let frames=windows(first.processIdentifier)
        print(test,first.processIdentifier,"own windows",frames)
        fflush(stdout)
        print("isolated data",fm.fileExists(atPath:file.path))
        var ok=fm.fileExists(atPath:file.path) && (measured["panelVisible"] as? Bool == !login)
        ok=ok && measured["quiet"] as? Bool==login && measured["visible"] as? Bool==true
        if test=="Startup" {
            let lost=try fm.contentsOfDirectory(atPath:file.deletingLastPathComponent().path).filter{$0.contains(".damaged-")}
            let journal=try Data(contentsOf:file)
            let copy=try Data(contentsOf:file.appendingPathExtension("backup"))
            print("archived",lost.count,"new journal and backup",journal==copy && journal.count>100)
            ok=ok && lost.count==2 && journal==copy && journal.count>100
            ok=ok && measured["placed"] as? Bool==true && measured["legacyHidden"] as? Bool==true
            fflush(stdout)
            let asked=Date()
            let second=try await launch("Two")
            launched.append(second)
            let started=Date().timeIntervalSince(asked)
            for _ in 0..<270 where kill(first.processIdentifier,0)==0 {await wait(75)}
            print(String(format:"started after %.1f s, old one gone after %.1f s",started,Date().timeIntervalSince(asked)))
            let nextMeasured=try await geometry(second)
            let next=windows(second.processIdentifier)
            print("old quit",kill(first.processIdentifier,0) != 0,"new windows",next)
            ok=ok && kill(first.processIdentifier,0) != 0 && nextMeasured["panelVisible"] as? Bool==true
        }
        if test=="Closed" && !first.isTerminated {
            let before=Stats(first.processIdentifier)
            await wait(60000)
            Stats(first.processIdentifier).report(before)
        }
        print(ok ? "PASS":"FAILED")
        fflush(stdout)
    }
}
