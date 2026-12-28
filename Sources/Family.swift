import AppKit

// The four questions. One rule for all of them: whoever hangs lowest, at the
// far left, is the answer.
enum Order:Int,CaseIterable {
    case last,open,memory,cpu
    static let asked:[Order]=[.open,.last,.memory,.cpu]
    var label:String {Words.order[rawValue]}
    var metered:Bool {self == .memory || self == .cpu}
    func score(_ a:Tile)->Double {
        switch self {
        case .last:return a.idle ?? (a.min>=3600 ? a.min:0)
        // Whole days, because that is what the page shows.
        case .open:return a.age.map{$0<86400 ? $0:floor($0/86400)*86400} ?? 0
        case .memory:return a.use?.ram.map{Double($0)} ?? 0
        case .cpu:return ((a.use?.cpu ?? 0)*10).rounded()/10
        }
    }
    func sorted(_ apps:[Tile])->[Tile] {
        apps.sorted {
            let a=score($0),b=score($1)
            if a != b {return a>b}
            // Apps as old as the Mac tie. The longest unused comes first.
            if self == .open {
                let x=$0.idle ?? -1,y=$1.idle ?? -1
                if x != y {return x>y}
            }
            return $0.name==$1.name ? $0.id<$1.id:$0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
    // What the longest possible thread stands for. Short sessions are not
    // blown up to fill the wall.
    func span(_ apps:[Tile])->Double {
        let most=apps.map(score).max() ?? 0
        switch self {
        case .open:return max(most,30*86400)
        case .last:return max(most,14*86400)
        case .memory:return max(most,1e9)
        case .cpu:return max(most,5)
        }
    }
    // Pencil marks at round numbers, three at most.
    func marks(_ span:Double)->[Mark] {
        let steps:[Double],name:(Double)->String,unit:Double
        switch self {
        case .open,.last:steps=[7,14,30,60,90,180,365,730];unit=86400;name=Words.span
        case .memory:steps=[0.25,0.5,1,2,4,8,16,32];unit=1e9;name={$0<1 ? "\(Int($0*1000)) MB":"\(Int($0)) GB"}
        case .cpu:steps=[1,2,5,10,20,25,50];unit=1;name={"\(Int($0))%"}
        }
        let top=span/unit,step=steps.first{top/$0<3.7} ?? steps.last!
        return stride(from:step,through:top,by:step).prefix(3).map{Mark(share:Float($0/top),label:name($0))}
    }
}

extension Tile {
    static func color(_ key:String)->Int {key.utf8.reduce(7){($0*31+Int($1))%997}%6}
    // From two weeks on, or as chosen in Settings, silk and dust gather on it.
    var dust:Float {
        let days=(idle ?? min)/86400,from=Prefs.dust
        return from<=0 || days<from ? 0:Float(Swift.min(1,0.25+(days-from)/60))
    }
}

// IDs are local to this scenario. They never resolve to a running application.
enum Example {
    static func picture(fresh:Bool=false,count:Int=22)->Snapshot {
        let rows:[(String,Double,Double,Double,Double)]=[("Messages",104,0,900,6),("Safari",104,0,3800,74),("Preview",96,60,600,0),("Maps",94,71,700,0),("Reminders",41,12,180,0),("Home",32,20,220,0),("Notes",30,2,400,1.6),("Photos",30,24,2100,0),("Books",30,28,300,0),("Music",28,1,800,25),("Calendar",27,0,350,2.4),("Podcasts",24,19,330,0),("Stocks",24,22,200,0),("Freeform",24,9,500,0),("Mail",10,0,650,11),("TextEdit",7,3,140,0),("Dictionary",6,5,120,0),("Weather",3,2,250,0),("Contacts",3,1,110,0),("News",1,0,450,4),("Calculator",0.3,0,80,0),("App Store",0.1,0,280,0)]
        let more=["Terminal","FaceTime","Shortcuts","Voice Memos","Chess","Stickies","Find My","Font Book","Preview","Notes","Safari","Mail","Music","Maps","Books","Photos","Home","Stocks"]
        var apps=[Tile]()
        for i in 0..<count {
            let r=i<rows.count ? rows[i]:(more[(i-rows.count)%more.count],Double((i*7)%90)+0.2,Double((i*5)%40)/2,Double((i*131)%900)+60,0)
            if fresh && i>5 {break}
            let age=fresh ? 3.1/24-Double(i)*0.012:r.1,away=fresh ? 0:min(r.2,age)
            var a=Tile(id:1000+i,name:r.0,age:age*86400,front:i==1,away:i==1 ? 0:away==0 ? 1800+Double(i)*700:away*86400,min:0,key:r.0+"\(i)",process:0)
            a.use=AppUse(id:a.id,ram:UInt64(r.3*1e6),cpu:r.4,processes:1,incomplete:false)
            apps.append(a)
        }
        return Snapshot(days:fresh ? 3.2/24:104.2,apps:apps,reduce:false)
    }
    static func icon(_ name:String)->NSImage {
        for root in ["/System/Applications/","/System/Applications/Utilities/","/Applications/"] {
            let path=root+name+".app"
            if FileManager.default.fileExists(atPath:path) {return NSWorkspace.shared.icon(forFile:URL(fileURLWithPath:path).resolvingSymlinksInPath().path)}
        }
        return NSWorkspace.shared.icon(for:.applicationBundle)
    }
}
