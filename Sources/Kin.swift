import Foundation

struct Pet: Codable, Equatable {
    let key:String
    let birth:Date
    var app:String
    var coat:Int
    var colors:[Int]
    var activeIndex:Int
    var keptSince:Date?
    var sessionStart:Date?
    // Both belong to this session of the app.
    var lastUsed:Date?
    var noticed:Date?
    // Every open copy. The session began with the oldest there has been.
    var copies:[Date]?
    // Two varieties of every coat: other markings on the back, longer fur.
    var kind:Int {(key.utf8.reduce(5){($0*33+Int($1))%1009}+Int(birth.timeIntervalSince1970/60))%2}
}

struct Dancer: Codable, Equatable {
    var pet:Pet
    let left:Date
    var age:Double?
    // Left while nobody was looking: goes to the album without a farewell.
    var quiet:Bool?
    // Left with everyone else when the Mac restarted. The start of that session.
    var crew:Date?
}

// A pet belongs to an app and, while it is young, survives a quit. A session
// belongs to one launch. A session that lasted a week ends in the album, and
// the next launch brings somebody new. A restart lets everyone go together,
// except those who live here.
final class Kin {
    static let grown=7*86400.0
    static let coats=9
    private struct Journal: Codable {
        var started=false
        var activeIndex=0
        var day=0
        var next=0
        var family=[String:Pet]()
        var album=[Dancer]()
        var seen=0
        var watched:Date?
        var boot:Date?
    }
    private let url:URL?
    private var state=Journal()
    private var running=[Int:String]()
    private(set) var problem=false
    // Set when the Mac is about to shut down, restart or log out.
    var closing=false
    var firstDay:Bool {state.activeIndex<=1}
    var album:[Dancer] {state.album}
    // Farewells are for today. Older ones have simply moved to the album.
    func waiting(_ now:Date=Date())->[Dancer] {
        state.album.dropFirst(state.seen).filter{$0.quiet != true && now.timeIntervalSince($0.left)<86400}
    }
    // Everyone the last restart let go, until you have seen them off.
    func released()->[Dancer] {
        let new=state.album.dropFirst(state.seen).filter{$0.crew != nil}
        return new.filter{$0.crew==new.last?.crew}
    }
    func viewed(){
        guard state.seen != state.album.count else{return}
        state.seen=state.album.count;save()
    }
    private(set) var recovered=false
    private(set) var restarted=false
    private var quarantine=[URL]()
    private let stamp=ISO8601DateFormatter().string(from:Date()).replacingOccurrences(of:":",with:"-")+"-"+UUID().uuidString.prefix(6)
    private func preserveDamage() throws {
        while let file=quarantine.first {
            // Only quarantine readable, invalid journals. Permission errors
            // should never turn a valid family into an empty one.
            _=try Data(contentsOf:file)
            guard Self.read(file)==nil else{throw CocoaError(.fileReadUnknown)}
            try FileManager.default.moveItem(at:file,to:file.appendingPathExtension("damaged-"+stamp))
            quarantine.removeFirst()
        }
        restarted=true
    }
    private static func read(_ url:URL)->Journal? {
        guard let data=try? Data(contentsOf:url),
              let book=try? JSONDecoder().decode(Journal.self,from:data),
              (0...book.album.count).contains(book.seen),book.next>=0,book.next<Int.max/2,
              (0..<Int.max/2).contains(book.activeIndex) else{return nil}
        for pet in Array(book.family.values)+book.album.map(\.pet) {
            guard (0..<coats).contains(pet.coat),
                  pet.colors.allSatisfy({(0...0xffffff).contains($0)}),
                  (0...book.activeIndex).contains(pet.activeIndex) else{return nil}
        }
        return book
    }
    init(file:URL?=nil){
        url=file
        guard let file else{return}
        let backup=file.appendingPathExtension("backup")
        if let current=Self.read(file) {state=current;return}
        if let good=Self.read(backup) {
            state=good;recovered=true
            // Repair only the primary. Never roll a damaged file into backup.
            do {try Data(contentsOf:backup).write(to:file,options:.atomic)}
            catch {problem=true}
        }else{
            quarantine=[file,backup].filter{FileManager.default.fileExists(atPath:$0.path)}
            if !quarantine.isEmpty {
                do {try preserveDamage()}catch{problem=true}
            }
        }
    }
    func save(){
        guard let url else{return}
        do{
            if !quarantine.isEmpty {try preserveDamage()}
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            let data=try JSONEncoder().encode(state)
            try data.write(to:url,options:.atomic)
            try data.write(to:url.appendingPathExtension("backup"),options:.atomic)
            problem=false
        } catch {problem=true}
    }
    private func nextCoat(_ live:Set<String>,seed:Int)->Int{
        let counts=live.compactMap{state.family[$0]?.coat}.reduce(into:[Int](repeating:0,count:Self.coats)){$0[$1]+=1}
        let start=(seed+(state.next%Self.coats)*5)%Self.coats
        return (0..<Self.coats).map{(start+$0)%Self.coats}.first{counts[$0]==counts.min()} ?? 0
    }
    func keep(_ a:Tile){
        guard running[a.id]==a.key else{return}
        state.family[a.key]?.keptSince=a.kept ? nil:(a.launch ?? Date())
        save()
    }
    private func day(_ date:Date,_ zone:TimeZone)->Int {
        let d=Calendar(identifier:.gregorian).dateComponents(in:zone,from:date)
        return (d.year ?? 0)*10000+(d.month ?? 0)*100+(d.day ?? 0)
    }
    private func end(_ key:String,at date:Date,quiet:Bool,crew:Date?=nil){
        guard var p=state.family[key] else{return}
        let age=p.sessionStart.map{date.timeIntervalSince($0)}
        p.sessionStart=nil;p.lastUsed=nil;p.noticed=nil;p.copies=nil
        if p.keptSince==nil,let age,age>=Self.grown || crew != nil {
            state.album.append(Dancer(pet:p,left:date,age:age,quiet:quiet ? true:nil,crew:crew))
            state.family[key]=nil
        }else{state.family[key]=p}
    }
    func observe(_ data:Snapshot, at now:Date=Date(), activity:Bool, zone:TimeZone = .autoupdatingCurrent, palette:(Tile)->[Int]) -> Snapshot {
        let today=day(now,zone)
        var changed = !state.started
        // The clock was ahead and has been set right. Start again from today,
        // or no day would count until that future date.
        if let last=state.watched,last.timeIntervalSince(now)>2*86400 {
            state.day=min(state.day,today);state.watched=now;changed=true
        }
        if activity && today>state.day {
            state.day=today;state.activeIndex+=1;changed=true
        }
        let boot=data.days.map{now.addingTimeInterval(-$0*86400)}
        if let boot,let last=state.boot,boot.timeIntervalSince(last)>300 {
            // The Mac has restarted since. Whoever was here has moved on.
            let when=max(last,min(now,state.watched ?? now))
            for (key,p) in state.family.sorted(by:{$0.key<$1.key}) where p.keptSince==nil {
                if p.sessionStart != nil {end(key,at:when,quiet:true,crew:last)}
                state.family[key]=nil
            }
            changed=true
        }
        if let boot,state.boot==nil || abs(boot.timeIntervalSince(state.boot!))>300 {state.boot=boot;changed=true}
        let live=Dictionary(uniqueKeysWithValues:data.apps.map{($0.id,$0.key)})
        let continuing=Set(live.filter{running[$0.key]==$0.value}.values)
        let tiles=Dictionary(grouping:data.apps,by:\.key)
        // One pet per bundle, even if duplicate processes overlap.
        for key in Set(running.values).subtracting(continuing).sorted() {
            end(key,at:now,quiet:closing,crew:closing ? state.boot ?? now:nil);changed=true
        }
        // Sessions that ended while Pipsqueaks itself wasn't running.
        for (key,p) in state.family.sorted(by:{$0.key<$1.key}) where !continuing.contains(key) {
            guard let start=p.sessionStart else{continue}
            let known=(p.copies ?? [])+[start]
            let same=tiles[key]?.contains{a in a.launch==nil || known.contains{abs(a.launch!.timeIntervalSince($0))<2}} ?? false
            if !same {end(key,at:max(start,min(now,state.watched ?? now)),quiet:true);changed=true}
        }
        for (key,group) in tiles.sorted(by:{$0.value[0].id<$1.value[0].id}) {
            let a=group.min{($0.launch ?? now)<($1.launch ?? now)}!
            if state.family[key]==nil {
                state.next+=1
                state.family[key]=Pet(key:key,birth:now,app:a.name,coat:nextCoat(Set(tiles.keys),seed:Tile.color(key)),colors:palette(a),activeIndex:state.activeIndex)
                changed=true
            }
            guard var p=state.family[key] else{continue}
            if p.sessionStart==nil {
                p.activeIndex=state.activeIndex
                p.lastUsed=nil;p.noticed=now
            }
            p.sessionStart=[p.sessionStart,a.launch].compactMap{$0}.min() ?? now
            p.copies=group.compactMap(\.launch).sorted()
            p.app=a.name
            // Finder can’t leave, so it lives here.
            if !a.canQuit && p.keptSince==nil {p.keptSince=now}
            if group.contains(where:\.front) {
                if activity {p.activeIndex=state.activeIndex}
                // Written with the next save. Losing a few minutes is harmless.
                p.lastUsed=now
            }else if let away=group.compactMap(\.away).min() {
                p.lastUsed=max(p.lastUsed ?? .distantPast,now.addingTimeInterval(-away))
            }
            if p != state.family[key] {
                var before=state.family[key]!;before.lastUsed=p.lastUsed
                if before != p {changed=true}
                state.family[key]=p
            }
        }
        state.started=true
        if live != running {running=live}
        if now.timeIntervalSince(state.watched ?? .distantPast)>=600 {changed=true}
        if changed || problem {state.watched=now;save()}
        let apps=data.apps.map{ a -> Tile in
            var tile=a
            if let p=state.family[a.key] {
                tile.born=p.birth;tile.kind=p.kind;tile.coat=p.coat;tile.colors=p.colors
                tile.kept=p.keptSince != nil
                if tiles[a.key]!.count==1,!a.front {
                    if a.away==nil,let last=p.lastUsed {tile.away=max(0,now.timeIntervalSince(last))}
                    else if a.away==nil,let since=p.noticed {tile.min=max(a.min,now.timeIntervalSince(since))}
                }
                tile.asleep = !tile.kept && !tile.front && state.activeIndex-p.activeIndex>=3
            }
            return tile
        }
        return Snapshot(days:data.days,apps:apps,reduce:data.reduce)
    }
    func finish(at now:Date=Date()){
        guard state.started else{return}
        state.watched=now;save()
    }
}
