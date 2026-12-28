import AppKit
@main enum ContinuityTests {
    static func main()throws{
        let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath+"/work/native/data/\(UUID().uuidString)")
        let url=root.appendingPathComponent("Family.json"),backup=url.appendingPathExtension("backup")
        defer{try? FileManager.default.removeItem(at:root)}
        let before=ISO8601DateFormatter().date(from:"2026-12-26T07:59:59Z")!
        let after=before.addingTimeInterval(2)
        let zone=TimeZone(identifier:"America/Los_Angeles")!,tokyo=TimeZone(identifier:"Asia/Tokyo")!
        var book=Kin(file:url)
        var tiles=[Tile]()
        for i in 1...24{
            tiles.append(Tile(id:i,name:"App",age:0,front:i==1,away:nil,min:0,key:"app\(i)",process:pid_t(i),launch:before))
        }
        func observe(_ date:Date,_ tz:TimeZone,_ active:Bool=true)->[Tile]{
            let data=Snapshot(days:date.timeIntervalSince(before)/86400+1,apps:tiles,reduce:false)
            return book.observe(data,at:date,activity:active,zone:tz,palette:{_ in []}).apps
        }
        let first=observe(before,zone)
        for i in 0..<Kin.coats{precondition((2...3).contains(first.filter{$0.coat==i}.count))}
        _=observe(after,zone)
        precondition(!book.firstDay)
        // Neither a time zone nor a clock set back adds or removes a day.
        _=observe(after,tokyo);_=observe(before,zone)
        let later=after.addingTimeInterval(86400*17)
        precondition(!observe(later,zone,false)[1].asleep,"waking the Mac is not a day of use")
        precondition(!observe(later,zone)[1].asleep)
        book.keep(observe(later,zone)[1])
        let good=try Data(contentsOf:backup)
        try Data("{broken".utf8).write(to:url)
        book=Kin(file:url)
        precondition(book.recovered && !book.problem && observe(later,zone)[1].kept)
        let afterRecovery=try Data(contentsOf:backup)
        precondition(good==afterRecovery)
        try FileManager.default.removeItem(at:url)
        book=Kin(file:url)
        precondition(book.recovered && observe(later,zone)[1].kept)
        let damaged=Data("damaged".utf8)
        try damaged.write(to:url);try damaged.write(to:backup)
        book=Kin(file:url)
        _=observe(later,zone)
        let archived=try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.contains(".damaged-")}
        let copies=try archived.map{try Data(contentsOf:$0)}
        precondition(!book.problem && book.restarted && copies==[damaged,damaged])
        precondition(!observe(later,zone)[1].kept);book.keep(tiles[1])
        book=Kin(file:url)
        precondition(observe(later,zone)[1].kept)
        // A directory where the backup is due produces a genuine write error.
        try FileManager.default.removeItem(at:backup)
        try FileManager.default.createDirectory(at:backup,withIntermediateDirectories:false)
        book.keep(tiles[2])
        precondition(book.problem)
        try FileManager.default.removeItem(at:backup)
        _=observe(later,zone)
        let retried=try Data(contentsOf:backup)
        let primary=try Data(contentsOf:url)
        precondition(!book.problem && retried==primary)
        precondition(Tile.protected("com.apple.finder") && Tile.protected("com.apple.dock") && !Tile.protected("com.apple.Safari"))
        let login=NSAppleEventDescriptor(eventClass:AEEventClass(kCoreEventClass),eventID:AEEventID(kAEOpenApplication),targetDescriptor:nil,returnID:AEReturnID(kAutoGenerateReturnID),transactionID:AETransactionID(kAnyTransactionID))
        precondition(!Launch.background(login))
        login.setParam(NSAppleEventDescriptor(boolean:true),forKeyword:AEKeyword(keyAELaunchedAsLogInItem))
        precondition(Launch.background(login))
        let left=CGRect(x:-1440,y:160,width:1440,height:850)
        let right=CGRect(x:0,y:0,width:1024,height:574)
        let fallback=Launch.frame(anchor:.zero,screens:[left,right],preferred:right)
        precondition(fallback.maxX==right.maxX-8)
        let provisional=CGRect(x:0,y:-33,width:38,height:33)
        precondition(Launch.frame(anchor:provisional,screens:[right],preferred:right)==fallback)
        for display in [left,right] {
            for x in [display.minX+1,display.midX,display.maxX-1]{
                let anchor=CGRect(x:x-10,y:display.maxY,width:20,height:24)
                let frame=Launch.frame(anchor:anchor,screens:[left,right],preferred:display==left ? right:left)
                precondition(display.contains(frame) && frame.height<=700)
                let room=Launch.frame(anchor:anchor,screens:[left,right],preferred:display,size:CGSize(width:760,height:600))
                precondition(display.contains(room) && abs(room.width/room.height-760/600)<0.01,"the room keeps its shape")
            }
        }
        print("Balanced coats, midnight, simulated sleep/wake, time zone changes, missing and damaged journals, retry after write error, Finder guard, login and anchor fallback, and simulated small and offset displays passed.")
    }
}
