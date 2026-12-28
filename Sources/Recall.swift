import Foundation
import CoreServices

// When was an app last used, if we weren't there to see it? macOS keeps no
// public record, but it leaves two traces: the order in which the open apps
// were last in front, and the day each was last opened. Together they give a
// good estimate. What Pipsqueaks has seen for itself always comes first.
enum Recall {
    struct Trace {var opened:Date?,launched:Date?}

    // `front` lists the open apps, the most recently used first.
    static func estimate(_ front:[pid_t],_ traces:[pid_t:Trace])->[pid_t:Date]{
        // Opening it counts as using it.
        var own=[pid_t:Date]()
        for (id,t) in traces {if let d=[t.opened,t.launched].compactMap({$0}).max() {own[id]=d}}
        let line=front.filter{own[$0] != nil}
        // The dates should get older along the line. An app that opened behind
        // the others, or was reached without being opened, breaks the run.
        // The longest run that holds is what the rest is measured against.
        var best=[Int](repeating:1,count:line.count),next=[Int?](repeating:nil,count:line.count)
        for i in line.indices.reversed() {
            for j in line.indices.dropFirst(i+1) where own[line[i]]!.addingTimeInterval(2)>=own[line[j]]! {
                // Between two equally long runs, the newer date says more.
                let more=best[j]+1-best[i]
                if more>0 || (more==0 && next[i].map{own[line[j]]!>own[line[$0]]!} ?? false) {best[i]=best[j]+1;next[i]=j}
            }
        }
        var run=Set<Int>(),at=line.indices.max{best[$0]<best[$1] || (best[$0]==best[$1] && own[line[$0]]!<own[line[$1]]!)}
        while let i=at {run.insert(i);at=next[i]}
        // It was in front after everything behind it in the line.
        var result=own,since:Date?
        for i in line.indices.reversed() {
            if run.contains(i) {since=own[line[i]]}
            if let since {result[line[i]]=max(own[line[i]]!,since)}
        }
        return result
    }

    // Reads the traces. Takes a tenth of a second, so not on the main thread.
    static func look(_ apps:[(pid:pid_t,url:URL?,launched:Date?)])->[pid_t:Date]{
        var traces=[pid_t:Trace]()
        for a in apps {
            let used=a.url.flatMap{NSMetadataItem(url:$0)}?.value(forAttribute:kMDItemLastUsedDate as String) as? Date
            traces[a.pid]=Trace(opened:used,launched:a.launched)
        }
        return estimate(order(ask(["visibleProcessList"]),ask(["list"])),traces)
    }
    static func order(_ front:String,_ list:String)->[pid_t]{
        var pids=[Substring:pid_t](),asn:Substring?
        for row in list.split(separator:"\n") {
            if let m=row.firstMatch(of:#/^\s*\d+\) .*(ASN:0x[0-9a-f]+-0x[0-9a-f]+)/#) {asn=m.1}
            else if let a=asn,let m=row.firstMatch(of:#/\bpid ?= ?(\d+)/#) {pids[a]=pid_t(m.1);asn=nil}
        }
        return front.matches(of:#/ASN:0x[0-9a-f]+-0x[0-9a-f]+/#).compactMap{pids[$0.output]}
    }
    private static func ask(_ words:[String])->String{
        let p=Process(),out=Pipe()
        p.executableURL=URL(fileURLWithPath:"/usr/bin/lsappinfo");p.arguments=words
        p.standardOutput=out;p.standardError=FileHandle.nullDevice;p.standardInput=FileHandle.nullDevice
        guard (try? p.run()) != nil else{return ""}
        let stuck=DispatchWorkItem{p.terminate()}
        DispatchQueue.global().asyncAfter(deadline:.now()+3,execute:stuck)
        let d=out.fileHandleForReading.readDataToEndOfFile()
        stuck.cancel()
        return String(decoding:d,as:UTF8.self)
    }
}
