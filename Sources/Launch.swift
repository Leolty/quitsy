import AppKit

enum Launch {
    static func usable(_ rect:CGRect?)->CGRect?{
        // AppKit's temporary 38 by 33 window at (0, -33) has a size
        // even though Control Center has yet to put it in a menu bar.
        guard let r=rect,r.width>1,r.height>1,r.midX.isFinite,r.midY.isFinite,
              !(r.minX==0 && r.maxY==0) else{return nil}
        return r
    }
    static func placed(_ rect:CGRect?,screens:[CGRect])->CGRect? {
        guard let r=usable(rect),screens.contains(where:{r.midX >= $0.minX && r.midX < $0.maxX && abs(r.minY-$0.maxY)<80}) else{return nil}
        return r
    }
    static func frame(anchor:CGRect?,screens:[CGRect],preferred:CGRect?,size:CGSize=CGSize(width:760,height:560))->CGRect{
        let valid=placed(anchor,screens:screens)
        let safe=valid.flatMap{r in screens.first{r.midX >= $0.minX && r.midX < $0.maxX && abs(r.minY-$0.maxY)<80}} ?? preferred ?? screens.first ?? CGRect(x:0,y:0,width:1000,height:900)
        // Smaller on a small screen, never another shape.
        let k=min(1,(safe.width-16)/size.width,(safe.height-16)/size.height),width=floor(size.width*k),h=floor(size.height*k)
        let x=min(max((valid?.midX ?? safe.maxX-20)-width/2,safe.minX+8),safe.maxX-width-8)
        return CGRect(x:floor(x),y:safe.maxY-h-6,width:width,height:h)
    }
    static func background(_ event:NSAppleEventDescriptor?)->Bool{
        guard let event else{return false}
        let source=event.paramDescriptor(forKeyword:AEKeyword(keyAEPropData))
        return [AEKeyword(keyAELaunchedAsLogInItem),AEKeyword(keyAELaunchedAsServiceItem)].contains{ key in
            event.paramDescriptor(forKeyword:key) != nil || source?.enumCodeValue==key
        }
    }
    @MainActor static func takeOver() async ->Bool {
        let me=NSRunningApplication.current
        guard let id=me.bundleIdentifier else{return false}
        #if QUITSY_TEST
        guard id=="com.leolty.Quitsy.Takeover" else{return true}
        #endif
        let others=NSRunningApplication.runningApplications(withBundleIdentifier:id).filter{
            $0.processIdentifier != me.processIdentifier && !$0.isTerminated
        }
        // Resolve simultaneous launches in start order, never by version.
        for app in others {
            #if QUITSY_TEST
            guard app.bundleURL?.standardizedFileURL.path.hasSuffix("/work/native/takeover/Old.app")==true else{return false}
            #endif
            if let a=app.launchDate,let b=me.launchDate,a>b || (a==b && app.processIdentifier>me.processIdentifier){return false}
        }
        for app in others {_=app.terminate()}
        for _ in 0..<120 {
            // On a busy Mac, isTerminated can lag seconds behind the process itself.
            if others.allSatisfy({$0.isTerminated || (kill($0.processIdentifier,0) != 0 && errno==ESRCH)}) {return true}
            try? await Task.sleep(nanoseconds:50_000_000)
        }
        return false
    }

    // Observation only. Runs after startup in a renamed release copy,
    // never for the shipped identifier. No inventory or journal contents.
    @MainActor static func reportIfRequested(_ inspect:@escaping @MainActor ()->(NSStatusItem?,NSWindow?,Bool)) {
        guard Bundle.main.bundleIdentifier?.hasPrefix("com.leolty.Quitsy.ReleaseCheck.")==true,
              let home=ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"],
              home.hasSuffix("/home") else{return}
        for ms in [300,1100,2700] {
            DispatchQueue.main.asyncAfter(deadline:.now()+Double(ms)/1000) {
                let (icon,panel,quiet)=inspect()
                let a=icon?.button?.window?.frame ?? .zero,b=panel?.frame ?? .zero
                let defaults=UserDefaults.standard
                let data:[String:Any]=["icon":NSStringFromRect(a),"visible":icon?.isVisible==true,"panel":NSStringFromRect(b),
                    "panelVisible":panel?.isVisible==true,"quiet":quiet,"legacyHidden":defaults.object(forKey:"NSStatusItem VisibleCC Item-0") != nil && !defaults.bool(forKey:"NSStatusItem VisibleCC Item-0"),
                    "placed":placed(a,screens:NSScreen.screens.map(\.visibleFrame)) != nil && NSScreen.screens.contains{$0.visibleFrame.contains(b)},"dock":NSApp.activationPolicy() == .regular]
                let file=URL(fileURLWithPath:home).appendingPathComponent("geometry-\(getpid())-\(ms).json")
                try? JSONSerialization.data(withJSONObject:data,options:.sortedKeys).write(to:file,options:.atomic)
            }
        }
    }
}
