import Foundation

@main enum KinTests {
    static func main() throws {
        let url=URL(fileURLWithPath:FileManager.default.currentDirectoryPath+"/work/native/data/\(UUID().uuidString).json")
        defer {try? FileManager.default.removeItem(at:url);try? FileManager.default.removeItem(at:url.appendingPathExtension("backup"))}
        let origin=Date(timeIntervalSince1970:1777000000),day=86400.0
        func now(_ d:Double)->Date{origin.addingTimeInterval(d*day)}
        var family=Kin(file:url)
        // An app opened on a given day. Its age follows from the clock.
        func row(_ id:Int,_ key:String,opened:Double,at d:Double,front:Bool=false,away:Double?=nil)->Tile {
            Tile(id:id,name:key,age:(d-opened)*day,front:front,away:away.map{$0*day},min:0,key:key,process:pid_t(id),launch:now(opened))
        }
        @discardableResult func show(_ d:Double,_ apps:[Tile],active:Bool=true,boot:Double = -40)->[Tile]{
            family.observe(Snapshot(days:d-boot,apps:apps,reduce:false),at:now(d),activity:active,palette:{_ in [10,20,30]}).apps
        }
        // A young pet comes back after a quit.
        let first=show(0,[row(1,"A",opened:0,at:0,front:true),row(2,"B",opened:-32,at:0)])
        precondition(first.allSatisfy{!$0.asleep} && first[0].coat != first[1].coat && family.firstDay)
        show(2,[row(2,"B",opened:-32,at:2)])
        precondition(family.waiting(now(2)).isEmpty && family.album.isEmpty)
        let again=show(3,[row(3,"A",opened:3,at:3,front:true),row(2,"B",opened:-32,at:3)])
        precondition(again[0].born==now(0) && again[0].coat==first[0].coat)
        // Sleep counts days in use, and Keep holds it off until the app quits.
        let sleeping=show(4,[row(3,"A",opened:3,at:4,front:true),row(2,"B",opened:-32,at:4)])[1]
        precondition(sleeping.asleep)
        family.keep(sleeping)
        family=Kin(file:url)
        let kept=show(4,[row(3,"A",opened:3,at:4,front:true),row(2,"B",opened:-32,at:4)])
        precondition(kept[1].kept && !kept[1].asleep && kept[0].born==now(0))
        family.keep(kept[1])
        precondition(show(4,[row(3,"A",opened:3,at:4),row(2,"B",opened:-32,at:4)])[1].asleep)
        // Nine days old when it quits: a farewell, then the album, then a new baby.
        let a=show(12,[row(3,"A",opened:3,at:12,front:true),row(2,"B",opened:-32,at:12)])[0]
        precondition(a.born==now(0))
        show(12.1,[row(2,"B",opened:-32,at:12.1)])
        let bye=family.waiting(now(12.1))
        precondition(bye.count==1 && bye[0].pet.birth==now(0) && bye[0].pet.colors==[10,20,30] && abs(bye[0].age!-9.1*day)<1)
        precondition(family.waiting(now(13.2)).isEmpty && family.album.count==1,"old farewells are not replayed")
        family=Kin(file:url)
        precondition(family.waiting(now(12.1)).count==1)
        family.viewed();family=Kin(file:url)
        precondition(family.waiting(now(12.1)).isEmpty && family.album.count==1)
        precondition(show(13,[row(5,"A",opened:13,at:13),row(2,"B",opened:-32,at:13)])[0].born==now(13))
        // The Mac restarts while we are closed. Everyone who was here goes
        // together, whatever their age, and is seen off once.
        family=Kin(file:url)
        let restart=show(14,[row(1,"B",opened:13.95,at:14),row(2,"A",opened:13.95,at:14)],boot:13.9)
        precondition(family.waiting(now(14)).isEmpty && family.album.count==3 && family.released().map(\.pet.key)==["A","B"])
        precondition(family.released().allSatisfy{$0.crew==now(-40)} && restart.allSatisfy{$0.born==now(14) && !$0.asleep})
        family=Kin(file:url);precondition(family.released().count==2)
        family.viewed();precondition(family.released().isEmpty)
        // A restart while we run, and the residents who stay through it.
        family=Kin()
        let many=show(0,(1...22).map{row($0,"App\($0)",opened:-22,at:0)})
        family.keep(many[4])
        family.closing=true;show(1,[])
        precondition(family.waiting(now(1)).isEmpty && family.released().count==21);family.closing=false
        let back=show(1.2,(1...22).map{row($0,"App\($0)",opened:1.15,at:1.2)},boot:1.1)
        precondition(family.album.count==21 && back[4].kept && back[4].born==now(0) && back[3].born==now(1.2))
        // A clock nudged by the network is not a restart.
        show(1.3,(1...22).map{row($0,"App\($0)",opened:1.15,at:1.3)},boot:1.102)
        precondition(family.album.count==21)
        // Finder can't leave, so it lives here without being asked.
        family=Kin()
        precondition(show(0,[row(1,"com.apple.finder",opened:-9,at:0)])[0].kept)
        // The same Pipsqueaks restart, but the apps stayed open.
        family=Kin(file:url)
        let count=family.album.count
        show(15,[row(9,"B",opened:13.95,at:15),row(8,"A",opened:13.95,at:15)],boot:13.9)
        precondition(family.album.count==count)
        // Two copies of one app: one pet, and it stays while either is open.
        family=Kin()
        show(0,[row(1,"A",opened:-19,at:0),row(2,"A",opened:-23,at:0)])
        for d in [0.5,0.8,1] {show(d,[row(1,"A",opened:-19,at:d),row(2,"A",opened:-23,at:d)])}
        show(1.2,[row(2,"A",opened:-23,at:1.2)])
        precondition(family.album.isEmpty)
        show(1.3,[]);show(1.4,[])
        precondition(family.waiting(now(1.4)).count==1)
        // The older copy quits first. The pet keeps the age of the whole session.
        family=Kin()
        show(0,[row(1,"A",opened:-20,at:0)])
        show(0.5,[row(1,"A",opened:-20,at:0.5),row(2,"A",opened:0.4,at:0.5)])
        show(1,[row(2,"A",opened:0.4,at:1)]);show(2,[])
        precondition(family.album.count==1 && abs(family.album[0].age!-22*day)<1)
        // The same, but while we are closed. It is still open, so it stays.
        let twin=url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString+".json")
        defer {try? FileManager.default.removeItem(at:twin);try? FileManager.default.removeItem(at:twin.appendingPathExtension("backup"))}
        family=Kin(file:twin)
        let pair=show(0,[row(1,"A",opened:-20,at:0),row(2,"A",opened:-0.4,at:0)])
        family=Kin(file:twin)
        precondition(show(1,[row(7,"A",opened:-0.4,at:1)])[0].born==pair[0].born && family.album.isEmpty)
        // A clock set a year ahead and back again does not stop the days.
        family=Kin()
        func two(_ d:Double)->[Tile]{[row(1,"A",opened:0,at:d,front:true),row(2,"B",opened:0,at:d)]}
        show(1,two(1));show(400,two(400));show(1.1,two(1.1))
        show(2,two(2));show(3,two(3))
        precondition(show(5,two(5))[1].asleep)
        // The knot outlives us: last use is remembered over our own restart.
        family=Kin(file:url)
        show(20,[row(1,"C",opened:19,at:20,front:true)],boot:13.9)
        show(20.5,[row(1,"C",opened:19,at:20.5,away:0.25)],boot:13.9);family.finish(at:now(20.5))
        family=Kin(file:url)
        let c=show(23,[row(4,"C",opened:19,at:23)],boot:13.9)[0]
        precondition(abs((c.away ?? 0)-2.75*day)<1,"\(c.away ?? -1)")
        // What was never seen in use says for how long we have been looking.
        show(23,[row(4,"C",opened:19,at:23),row(5,"D",opened:1,at:23)],boot:13.9);family.finish(at:now(23))
        family=Kin(file:url)
        let d=show(26,[row(4,"C",opened:19,at:26),row(5,"D",opened:1,at:26)],boot:13.9)[1]
        precondition(d.away==nil && abs(d.min-3*day)<1)
        // Journals from 0.3 still open, spots and all.
        let old=#"{"started":true,"activeIndex":5,"day":20261226,"next":3,"seen":1,"family":{"X":{"key":"X","birth":0,"app":"X","name":"Fig","coat":2,"colors":[1],"spots":4,"arrived":5,"lastDay":3,"activeIndex":5}},"album":[{"pet":{"key":"Y","birth":0,"app":"Y","name":"Oat","coat":1,"colors":[2],"spots":7,"lastDay":3,"activeIndex":4},"left":100}]}"#
        try Data(old.utf8).write(to:url)
        family=Kin(file:url)
        precondition(!family.recovered && family.album.map(\.pet.app)==["Y"] && family.album[0].age==nil)
        precondition(show(30,[row(1,"X",opened:29,at:30)])[0].coat==2)
        print("Sleep, residents, farewells, restarts, duplicate processes, remembered last use and 0.3 journals passed.")
    }
}
