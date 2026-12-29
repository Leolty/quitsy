import Foundation

// Every word the app says. It states facts, never scolds, and never promises
// that quitting an app makes a Mac faster.
enum Words {
    static let title="Quitsy"
    static let application="Application"
    static let order=["Last used","Time open","Memory","CPU"]
    static let unavailable="–"
    static let menu="Quitsy menu"
    static let quitApp="Quit"
    static let noApps="Nothing is open."
    static let allLeftOut="Everything open is left out in Settings."
    static let measuring="Measuring…"

    // MARK: Numbers
    static func interval(_ value:Double)->String{
        let units:[(Double,String)]=[(86400,"day"),(3600,"hour"),(60,"minute")]
        for (n,label) in units where value>=n {
            let count=Int(value/n)
            return String(count)+" "+label+(count==1 ? "":"s")
        }
        return "1 minute"
    }
    // For the pencil marks.
    static func span(_ days:Double)->String {
        let d=Int(days)
        func n(_ k:Int,_ w:String)->String{"\(k) \(w)\(k==1 ? "":"s")"}
        return d%365==0 ? n(d/365,"year"):d%30==0 ? n(d/30,"month"):n(d/7,"week")
    }
    static func ram(_ a:Tile)->String {
        guard let bytes=a.use?.ram else{return unavailable}
        let mb=Double(bytes)/1e6
        return mb<1000 ? String(format:"%.0f MB",mb):String(format:"%.1f GB",mb/1000)
    }
    // A share of the whole Mac, so ten busy cores can't read 1000%.
    static func cpu(_ a:Tile)->String {
        guard let v=a.use?.cpu else{return unavailable}
        return v<0.05 ? "0%":String(format:v<10 ? "%.1f%%":"%.0f%%",v)
    }

    // MARK: The answer
    static func big(_ a:Tile,_ order:Order)->String {
        switch order {
        case .open:return a.age.map(interval) ?? "Open"
        case .last:
            if a.front {return "In use"}
            if let t=a.idle {return t<60 ? "Just now":(a.guessed ? "About ":"")+interval(t)}
            return a.min>=3600 ? interval(a.min)+"+":unavailable
        case .memory:return a.use==nil ? measuring:ram(a)
        case .cpu:return a.use?.cpu==nil ? measuring:cpu(a)
        }
    }
    static func tag(_ a:Tile,_ order:Order)->String {
        guard order == .last else{return big(a,order)}
        if a.front {return "In use"}
        if let t=a.idle {return t<60 ? "Just now":(a.guessed ? "About ":"")+interval(t)+" ago"}
        return a.min>=3600 ? "Over "+interval(a.min)+" ago":"Not known yet"
    }
    static func first(_ order:Order,with others:[String])->String {
        let lead=["Unused the longest","Open the longest","Using the most memory","Using the most CPU"][order.rawValue]
        return others.isEmpty ? lead+".":lead+", with "+(others.count==1 ? others[0]:"\(others.count) others")+"."
    }
    static func since(_ a:Tile)->String {
        if a.front {return "In use now."}
        if let t=a.idle {return t<60 ? "Just used.":"Last used "+(a.guessed ? "about ":"")+interval(t)+" ago."}
        if a.min>=3600 {return "Not used for over "+interval(a.min)+"."}
        return "Last use not known yet."
    }
    static func fact(_ a:Tile,_ order:Order)->String {
        order == .open ? since(a):a.age.map{"Open for "+interval($0)+"."} ?? "Open."
    }
    static func hasQuit(_ name:String)->String {name+" has quit."}
    static let quitting="Quitting…"
    static let requested="Asked it to quit. Waiting for it to finish…"
    static let retry="Try again"
    static let choose="Choose an app to quit"
    static let protectedName="Protected in Quitsy"
    static let activity="Recent activity"
    static let stayed="Still open"
    static func refused(_ name:String)->String {"\(name) is still open."}
    static func failed(_ name:String)->String {"Couldn’t send a quit request to \(name)."}
    static func background(_ name:String)->String {"\(name) is still running in the background."}
    static func waiting(_ count:Int,recent:Bool)->String {"\(count) waiting"+(recent ? " · Recent":"")}
    static func protection(_ a:Tile,_ locked:Bool)->String {locked ? "Remove protection from "+a.name:"Protect "+a.name+" from Quit"}
    static func again(_ name:String)->String {"Open "+name+" again"}
    static func opening(_ name:String)->String {"Opening "+name+" again…"}
    static func lost(_ name:String)->String {"Couldn’t open "+name+"."}
    static let show="Show"
    static func quitLabel(_ a:Tile)->String {"Quit "+a.name}
    static func detail(_ a:Tile)->String {
        var parts=[a.name,a.age.map{"open for "+interval($0)} ?? "open",since(a)]
        if a.use != nil {parts += [ram(a)+" of memory",cpu(a)+" CPU"]}
        return parts.joined(separator:", ")
    }
    static func uptime(_ days:Double?,now:Date=Date())->String {
        guard let days else{return ""}
        let boot=now.addingTimeInterval(-days*86400)
        if Calendar.current.isDate(boot,inSameDayAs:now) {return "Mac restarted today"}
        return days<1 ? "Mac restarted yesterday":"Mac on for "+interval(days*86400)
    }

    // MARK: Menu
    static let sample="Show an Example"
    static let back="Back to My Apps"
    static let sampleNote="Example"
    static let quit="Quit Quitsy"
    static func bring(_ name:String)->String {"Show "+name}
    static let settings="Settings…"
    static let standing="Open in a Window"
    static func leaveOut(_ name:String)->String {"Leave Out "+name}
    static let loginPrompt="Allow Quitsy in Login Items in System Settings."
    static let loginFailed="Couldn’t change the login setting."
    static let busy="The other copy of Quitsy is still running. Please quit it before opening this copy."
    static let noGraphics="Quitsy needs a Mac with Metal graphics."
}
