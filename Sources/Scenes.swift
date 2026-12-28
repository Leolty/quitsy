import AppKit

// Only in test builds: scripted visits to the real window, for checks,
// measurements and pictures. It can't quit anything but two fixtures.
#if QUITSY_TEST
extension Quitsy {
    func measure() async {
        func wait(_ ms:UInt64)async{try? await Task.sleep(nanoseconds:ms*1_000_000)}
        // Wait for the thing itself, so a busy Mac can't fail this.
        func until(_ what:()->Bool)async{for _ in 0..<600 where !what(){await wait(50)}}
        func check(_ ok:Bool,_ what:String="",line:Int=#line){if !ok {print("FAILED at line",line,what);exit(1)}}
        typealias Shoot=@convention(c)(CGRect,UInt32,UInt32,UInt32)->Unmanaged<CGImage>?
        let shoot=unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern:-2),"CGWindowListCreateImage"),to:Shoot.self)
        let folder=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("work/measure")
        // What the window server really shows of our own window.
        func snap(_ name:String){
            guard let w=window,let cg=shoot(.null,8,UInt32(w.windowNumber),1)?.takeRetainedValue() else{print("no image",name);return}
            try? NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent("home-"+name+".png"))
        }
        let scene=CommandLine.arguments.last ?? ""
        setvbuf(stdout,nil,_IONBF,0)
        while !Kit.ready {await wait(20)}
        let start=Measurement()
        switch scene {
        case "idle","following","sorting","memory","still":
            show(sample:scene=="memory" ? nil:Example.picture(),hour:.window)
            guard let home else{exit(1)}
            if scene=="still" {home.stage?.reduce=true}
            if scene=="memory" {sortBy(.memory)}
            await wait(scene=="idle" || scene=="still" ? 12000:3500)
            let from=Measurement(),t=CACurrentMediaTime(),f=home.stage!.frames
            while CACurrentMediaTime()-t<20 {
                if scene=="following" {
                    let u=CACurrentMediaTime()-t
                    home.point(Point(x:380+330*sin(u*1.3),y:150+90*sin(u*0.9)));await wait(16)
                }else if scene=="sorting" {sortBy(Order.asked[Int(CACurrentMediaTime()-t)%4]);await wait(1000)}
                else {await wait(500)}
            }
            Measurement().report(scene,from:from)
            print("frames a second",String(format:"%.1f",Double(home.stage!.frames-f)/(CACurrentMediaTime()-t)))
            hide()
        case "navigate":
            func same(_ step:String,line:Int=#line){check(window?.frame.size==size,"\(step): the window changed size",line:line);print("ok",step)}
            var size=NSSize.zero
            show();await until{prepared && home?.stage != nil};size=window!.frame.size
            check(abs(size.width/size.height-760/560)<0.01)
            check(!home!.rows.contains{!$0.canQuit},"Finder hangs on the wall")
            let top=Order.open.sorted(home!.snapshot.apps.filter(\.canQuit))[0]
            check(home!.subject?.id==top.id && home!.rows[0].id==top.id && home!.reading.2.hasPrefix("Open the longest"),home!.reading.2);same("opens on whoever is open longest")
            await wait(2600)
            for o in Order.asked {
                sortBy(o);if o.metered {await until{home!.rows.contains{o.score($0)>0}}}
                await wait(1500)
                check(home!.order==o && home!.subject?.id==home!.rows[0].id,o.label)
                let c=home!.rows.prefix(Stage.most-8).compactMap{home!.stage!.cord($0.id)}
                check(c.count==home!.rows.count,"something isn't hanging")
                check(zip(c,c.dropFirst()).allSatisfy{$0.place<$1.place && $0.reach>=$1.reach-0.01},"not sorted by \(o.label)")
                check(c.allSatisfy{$0.center.x>0 && $0.center.x<760 && $0.center.y<410},"outside the wall")
                same(o.label)
            }
            sortBy(.open);check(meter==nil);await wait(1500)
            let third=home!.rows[min(2,home!.rows.count-1)].id
            home!.select(third);update();check(home!.subject?.id==third);same("a choice stays chosen")
            let c=home!.stage!.cord(home!.rows[0].id)!,spot=Point(x:CGFloat(c.center.x),y:CGFloat(c.center.y))
            home!.point(spot);check(home!.stage!.hot==home!.rows[0].id && home!.subject?.id==third);same("pointing doesn't choose")
            weak let old=home;hide();await until{old==nil};check(old==nil,"the window stayed in memory")
            print("ok closing frees the window")
            show(sample:Example.picture());await until{home?.stage != nil};await wait(1800)
            let a=home!.rows[3].id,b=home!.rows[4].id
            home!.select(a);home!.askQuit();check(home!.subject?.id==b && home!.leaving[a] != nil);same("the next one is chosen after Quit")
            let after=home!.stage!.cord(b)!.place
            await until{home!.stage!.resident.act == .cling};await until{!home!.rows.contains{$0.id==a}}
            check(home!.stage!.cord(a) != nil && home!.stage!.cord(b)!.place==after && !home!.reading.2.contains("has quit"),home!.reading.2);same("nobody moves up while it hangs there")
            await until{home!.stage!.cord(a)==nil};await until{home!.reading.2.hasSuffix("has quit.")};await until{home!.stage!.cord(b)!.place<after};same("bitten through, said, and the gap closes")
            await until{home!.stage!.resident.act == .still};check(home!.stage!.expected.isEmpty);same("and comes home")
            // Three at once, then two that leave by themselves.
            for _ in 0..<3 {home!.select(home!.rows.first{home!.leaving[$0.id]==nil}!.id);home!.askQuit();await wait(120)}
            await until{home!.stage!.expected.isEmpty && home!.stage!.resident.act == .still};check(home!.rows.count==18);same("three in a row")
            sampleData.removeLast(2);update();await wait(300);check(home!.rows.count==16 && !home!.stage!.resident.busy);same("apps that quit by themselves just drop")
            home!.quit={_ in true};let stay=home!.rows[1].id
            home!.select(stay);home!.askQuit();await until{home!.stage!.resident.act == .cling};await until{home!.leaving.isEmpty};await until{home!.stage!.resident.act == .still}
            check(home!.stage!.cord(stay) != nil && home!.rows.contains{$0.id==stay});same("an app that stays keeps its thread")
            show(sample:Example.picture(fresh:true));await until{home?.stage != nil};check(home!.stage!.resident.act == .descend);await until{home!.stage!.resident.act == .still};same("a new one comes down after a restart")
            show(sample:Example.picture(count:55));await until{home?.stage != nil};await wait(1500);check(home!.stage!.cords.count==55);same("55 apps fit")
            // What hangs still can be clicked: sweep along the wall and stop on each.
            show(sample:Example.picture());await until{home?.stage != nil};await wait(7000)
            for a in home!.rows {
                let c=home!.stage!.cord(a.id)!,to=Point(x:CGFloat(c.place),y:CGFloat(Cord.top+c.reach+8+c.wide/2))
                for i in 0..<6 {home!.point(Point(x:to.x-40+CGFloat(i)*8,y:to.y));await wait(8)}
                for _ in 0..<10 {home!.point(to);await wait(12);check(home!.stage!.hot==a.id,"slipped away from \(a.name)")}
                check(abs(c.center.x-c.place)<c.wide/2,"\(a.name) swung \(c.center.x-c.place)")
            }
            same("every icon stays under the pointer")
            // A window of its own.
            show(sample:Example.picture(),standing:true);await until{home?.stage != nil};await wait(600)
            check(standing && window!.styleMask.contains(.titled) && window!.contentView===home && home!.frame.size==Home.size);same("a window of its own")
            window!.close();await wait(100);check(window==nil && !standing && NSApp.activationPolicy() == .accessory);print("ok closed, it goes back to the menu bar")
            // Settings apply at once.
            Prefs.reset();show();await until{home?.stage != nil};let all=home!.rows.count,out=home!.rows[0]
            Prefs.leftOut[out.key]=out.name;update();check(home!.rows.count<all && !home!.rows.contains{$0.key==out.key},"still hanging")
            Prefs.reset();update();check(home!.rows.count==all,"not back");print("ok left out and hung up again")
            Prefs.coat=5;Prefs.age = .baby;home!.setResident(tenant());await wait(300)
            check(home!.stage!.resident.growth.stage==0 && home!.stage!.resident.act == .still);Prefs.reset();home!.setResident(tenant());await wait(300);print("ok another coat and age")
            // Last used tells them apart, even from before we were running.
            recall();await until{!recalled.isEmpty};update();sortBy(.last)
            let known=home!.rows.filter{$0.idle != nil}.count,different=Set(home!.rows.compactMap{$0.idle.map{Int($0/3600)}}).count
            check(known>=home!.rows.count-1,"only \(known) known");print("ok last used:",known,"of",home!.rows.count,"known,",different,"different hours")
            hide();print("PASS")
        case "look":
            for h in Hour.allCases {show(sample:Example.picture(),hour:h);await wait(3200);snap("day-\(h.rawValue)")}
            show(sample:Example.picture(),hour:.sun);await wait(2800)
            if let c=home!.stage!.cord(home!.rows[3].id) {for i in 0..<14 {home!.point(Point(x:CGFloat(c.center.x)-14+CGFloat(i),y:CGFloat(c.center.y)));await wait(16)}}
            await wait(350);snap("point")
            home!.stage!.pointer(nil,over:nil)
            for o in [Order.last,.memory,.cpu] {sortBy(o);await wait(4200);snap(o.label)}
            show(sample:Example.picture(fresh:true),hour:.window);await wait(1700);snap("arrive");await wait(2600);snap("fresh")
            show(sample:Example.picture(count:40),hour:.window);await wait(3000);snap("forty");hide()
        case "settings":
            // The settings, and a window of its own.
            Prefs.reset()
            SettingsWindow.resident={[weak self] in let t=self?.tenant();return (t!.growth,t!.coat)}
            settings.open();await wait(1500)
            for w in NSApp.windows where w.isVisible && w.frame.width==460 {
                if let cg=shoot(.null,8,UInt32(w.windowNumber),1)?.takeRetainedValue() {try? NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent("home-settings.png"))}
                w.close()
            }
            show(sample:Example.picture(),hour:.window,standing:true);window!.ignoresMouseEvents=false;window!.makeKey();await wait(9000);snap("window")
            let c=home!.stage!.cord(home!.rows[7].id)!
            home!.point(Point(x:CGFloat(c.place),y:CGFloat(c.center.y)));await wait(500);home!.select(home!.rows[7].id)
            for i in 0..<8 {await wait(60);snap("pick-\(i)")}
            hide()
        case "film":
            // Everything as it happens in the real window, 25 pictures a second.
            show(sample:Example.picture(),hour:.window);await wait(9000)
            let from=CACurrentMediaTime()
            final class Reel {var shots=[(Double,CGImage)](),rolling=true}
            let reel=Reel()
            let camera=Task {@MainActor in
                var n=0.0
                while reel.rolling {
                    if let cg=shoot(.null,8,UInt32(window!.windowNumber),1|16)?.takeRetainedValue() {reel.shots.append((CACurrentMediaTime()-from,cg))}
                    n+=1;let left=from+n/25-CACurrentMediaTime();if left>0 {await wait(UInt64(left*1000))}else{await Task.yield()}
                }
            }
            func glide(_ a:Point,_ b:Point,_ s:Double)async{
                let t=CACurrentMediaTime()
                while CACurrentMediaTime()-t<s {let u=CGFloat((CACurrentMediaTime()-t)/s),k=u*u*(3-2*u);home!.point(Point(x:a.x+(b.x-a.x)*k,y:a.y+(b.y-a.y)*k));await wait(8)}
            }
            func at(_ i:Int)->Point{let c=home!.stage!.cord(home!.rows[i].id)!;return Point(x:CGFloat(c.center.x),y:CGFloat(c.center.y))}
            await wait(500);await glide(Point(x:560,y:330),at(12),0.9);await glide(at(12),at(5),0.8);await glide(at(5),at(3),0.8);await wait(450)
            home!.select(home!.rows[3].id);await glide(at(3),Point(x:250,y:497),0.6);await wait(200)
            home!.askQuit();await until{home!.stage!.resident.act == .cling};await until{home!.stage!.resident.act == .still};await wait(1300)
            reel.rolling=false;await camera.value;let end=CACurrentMediaTime()-from;hide()
            print("pictures",reel.shots.count,"in",end,"longest gap",zip(reel.shots,reel.shots.dropFirst()).map{$1.0-$0.0}.max() ?? 0)
            for (i,f) in reel.shots.enumerated() {try? NSBitmapImageRep(cgImage:f.1).representation(using:.png,properties:[:])?.write(to:folder.appendingPathComponent(String(format:"film-%03d.png",i)))}
        case "mine":
            recall();await until{!recalled.isEmpty};show();await wait(4500);snap("mine");sortBy(.last);await wait(5000);snap("mine-last");hide()
        case "real":
            // The user's own apps, counted and never named.
            for _ in 0..<3 {
                let t=CACurrentMediaTime();show();let shown=CACurrentMediaTime()
                while home!.stage!.frames==0 {await wait(2)}
                print(String(format:"open in %.0f ms, first picture after %.0f ms",(shown-t)*1000,(CACurrentMediaTime()-t)*1000));await wait(700)
            }
            print("apps",home!.snapshot.apps.count,"visible",window!.isVisible)
            var from=Measurement();await wait(20000);Measurement().report("open",from:from)
            hide();await wait(3000)
            from=Measurement();await wait(28000);Measurement().report("closed after use",from:from)
        case "untouched":
            await wait(3000)
            let from=Measurement();await wait(50000);Measurement().report("never opened",from:from)
        default:
            for i in 1...30{
                show(sample:i%2==0 ? nil:Example.picture(fresh:i%3==0))
                await wait(300)
                if i%5==0 {sortBy(.last);await wait(60)}
                weak let page=home
                hide();await wait(100)
                if page != nil {print("Page retained",i)}
                if i%10==0{Measurement().report("after \(i) opens",from:start)}
            }
            await wait(3000);Measurement().report("settled",from:start)
        }
        NSApp.terminate(nil)
    }
    func fixtureTest() async {
        let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath+"/work/native/fixtures")
        let report=root.appendingPathComponent(UUID().uuidString)
        func open(_ name:String) async throws -> NSRunningApplication {
            let config=NSWorkspace.OpenConfiguration()
            config.activates=false;config.addsToRecentItems=false
            config.createsNewApplicationInstance=true
            config.arguments=[report.path]
            config.environment=["HOME":NSHomeDirectory(),"CFFIXED_USER_HOME":NSHomeDirectory(),"TMPDIR":NSTemporaryDirectory()]
            return try await NSWorkspace.shared.openApplication(at:root.appendingPathComponent(name+".app"),configuration:config)
        }
        func until(_ what:()->Bool)async{for _ in 0..<150 where !what(){try? await Task.sleep(nanoseconds:100_000_000)}}
        do {
            let alpha=try await open("Alpha")
            let beta=try await open("Beta")
            inventory.begin()
            inventory.changed={ [weak self] active in
                guard let self else{return}
                _=self.realData(activity:active,sync:false)
                self.queueUpdate()
            }
            await until{let real=Set(inventory.snapshot().apps.map(\.process));return real.contains(alpha.processIdentifier) && real.contains(beta.processIdentifier)}
            show();home?.lower()
            guard let first=home?.snapshot.apps.first(where:{$0.process==alpha.processIdentifier}),
                  let second=home?.snapshot.apps.first(where:{$0.process==beta.processIdentifier}) else{
                print("Fixture registration failed");exit(1)
            }
            home?.select(second.id);home?.askQuit()
            await until{FileManager.default.fileExists(atPath:report.path)}
            try await Task.sleep(nanoseconds:850_000_000)
            guard FileManager.default.fileExists(atPath:report.path),!beta.isTerminated,home?.leaving[second.id] != nil,
                  home?.snapshot.apps.contains(where:{$0.id==second.id})==true else {
                print("Cancel check failed","asked",FileManager.default.fileExists(atPath:report.path),"gone",beta.isTerminated,"card",home?.subject?.id==second.id);exit(1)
            }
            print("Beta declined its first normal quit. Its thread stayed in place.")
            try FileManager.default.removeItem(at:report)
            home?.select(first.id);home?.askQuit()
            await until{alpha.isTerminated && home?.subject?.id != first.id && home?.snapshot.apps.contains{$0.id==first.id}==false}
            guard alpha.isTerminated,home?.subject != nil,home?.subject?.id != first.id,home?.snapshot.apps.contains(where:{$0.id==first.id})==false,!requestQuit(first) else{
                print("Alpha normal exit check failed");exit(1)
            }
            let next=try await open("Alpha")
            await until{home?.snapshot.apps.contains{$0.process==next.processIdentifier}==true}
            guard let a=home?.snapshot.apps.first(where:{$0.process==next.processIdentifier}),a.id != first.id,
                  first.born==a.born,first.coat==a.coat,!requestQuit(first) else {
                print("Session identity check failed");exit(1)
            }
            print("Alpha exited and relaunched. Stale request rejected.")
            _=requestQuit(a);_=requestQuit(second)
            await until{next.isTerminated && beta.isTerminated}
            guard next.isTerminated,beta.isTerminated else{print("Fixture cleanup failed");exit(1)}
            print("Both fixtures exited normally.")
            hide();NSApp.terminate(nil)
        } catch {print("Fixture error",error);exit(1)}
    }
}
#endif
