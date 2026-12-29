import Foundation
import simd

// What hangs where, how silk behaves, how it ages, and every word it says.
@main enum WallTests {
    static let day=86400.0
    static func app(_ id:Int,_ age:Double?,_ away:Double?,front:Bool=false,min:Double=0)->Tile{
        Tile(id:id,name:"App \(id)",age:age,front:front,away:away,min:min,key:"\(id)",process:0)
    }
    static func main() {
        order();rack();silk();winding();age();words();recall();prefs()
        print("Order, thread lengths, silk, ageing, wording, likely last use and settings passed.")
    }
    static func order(){
        for picture in [Example.picture(),Example.picture(fresh:true),Example.picture(count:55)] {
            for order in Order.allCases{
                let sorted=order.sorted(picture.apps)
                precondition(zip(sorted,sorted.dropFirst()).allSatisfy{order.score($0.0)>=order.score($0.1)})
                precondition(order.sorted(picture.apps.reversed()).map(\.id)==sorted.map(\.id),"order depends on input")
            }
        }
        // Whole days, because that is what is shown, then the longest unused.
        let tied=[app(1,103*day+5,2*day),app(2,103*day+900,nil),app(3,103*day+100,85*day),app(4,103*day,0,front:true),app(5,nil,nil),app(6,240,40),app(7,104*day,day)]
        precondition(Order.open.sorted(tied).map(\.id)==[7,3,1,4,2,6,5])
        precondition(Order.last.sorted(tied).first?.id==3)
        // Never seen in use for six days beats used yesterday.
        precondition(Order.last.sorted([app(1,9*day,day),app(2,9*day,nil,min:6*day)]).first?.id==2)
        var heavy=app(8,day,nil);heavy.use=AppUse(id:8,ram:2_400_000_000,cpu:1,processes:1,incomplete:false)
        precondition(Order.memory.score(heavy)==2_400_000_000 && Words.big(heavy,.memory)=="2.4 GB")
        // Dust is for two weeks and more, and never on what is in use.
        precondition(app(1,60*day,13.9*day).dust==0 && app(1,60*day,14*day).dust>0.2 && app(1,60*day,60*day,front:true).dust==0)
        precondition(app(1,400*day,300*day).dust==1)
        for (order,spans) in [(Order.open,[30.0,45,104,400,900].map{$0*day}),(.memory,[1e9,3.8e9,40e9]),(.cpu,[5,37,100])] {
            for s in spans {
                let m=order.marks(s)
                precondition((1...3).contains(m.count) && m.allSatisfy{$0.share>0 && $0.share<=1} && Set(m.map(\.label)).count==m.count,"\(order) \(s) \(m)")
            }
        }
    }
    static func rack(){
        for order in Order.allCases {for count in [1,2,6,22,40,55] {
            let rows=order.sorted(Example.picture(count:count).apps),top=order.span(rows)
            let s=Rack.spots(rows.map{Rack.share(order.score($0),top)})
            precondition(s.count==count)
            // The answer is far left, biggest and lowest, and nobody overlaps.
            precondition(zip(s,s.dropFirst()).allSatisfy{$0.length>=$1.length && $0.size>=$1.size && $1.x-$1.size/2 >= $0.x+$0.size/2})
            precondition(s[0].x-s[0].size/2>=Rack.left-0.1 && s[count-1].x+s[count-1].size/2<=Rack.left+Rack.width+0.1)
            precondition(s.allSatisfy{Cord.top+$0.length+8+$0.size<Cord.floor-50},"an icon hangs into the board")
        }}
        // An hour is not drawn like a month.
        let fresh=Example.picture(fresh:true).apps
        precondition(Rack.share(Order.open.score(Order.open.sorted(fresh)[0]),Order.open.span(fresh))<0.01)
    }
    // Silk winds around what is quitting, and comes off what stays.
    static func winding(){
        func cord()->Cord{Cord(id:3,x:200,length:180,size:40,dropping:false)}
        func run(_ c:Cord,_ s:Double){for _ in 0..<Int((s*60).rounded()) {_=c.turn(1/60);c.step(1/60)}}
        let c=cord();precondition(!c.turn(1/60) && c.wound==0)
        c.wind(.done);c.wind(.off);precondition(c.winding == .none,"nothing was asked")
        c.wind(.on);run(c,0.2);precondition(c.wound>0.04,"it doesn't show at once")
        var last=c.wound,far:Float=0
        for _ in 0..<Int(4.5*60) {run(c,1/60);precondition(c.wound>=last && c.wound<1);last=c.wound;far=max(far,abs(c.twist))}
        precondition(last>0.9 && far>0.03 && far<0.5,"turned \(far)")
        run(c,0.5);precondition(c.wound==1)
        run(c,8);precondition(c.resting && !c.turn(1/60),"it never comes to rest")
        c.wind(.off);run(c,0.4);precondition(c.slack>0.3 && c.wound==1);run(c,0.5);precondition(c.winding == .none && c.wound==0 && !c.turn(1/60))
        c.wind(.on);run(c,0.3);c.wind(.done);run(c,0.5);precondition(c.wound==1,"the rest goes on quickly")
        // Asked again while the silk comes off, it starts anew.
        let d=cord();d.wind(.on);run(d,2);d.wind(.off);run(d,0.2);d.wind(.on);precondition(d.wound==0 && d.slack==0)
        // Still open: it loosens little by little, stays like that, and can be
        // wound again or finished from there.
        let l=cord();l.wind(.on);run(l,5.2);var held=l.wound;precondition(held==1);l.wind(.loose)
        for _ in 0..<180 {run(l,1/60);precondition(l.wound<=held && held-l.wound<0.04,"it falls off at once");held=l.wound}
        precondition(abs(l.wound-Cord.loosely)<0.01 && !l.turn(1/60))
        l.wind(.on);precondition(l.wound>0.5);run(l,5.2);precondition(l.wound==1);l.wind(.loose);l.wind(.done);run(l,0.5);precondition(l.wound==1)
        // With less motion it is simply there, and simply gone.
        let e=cord();e.wind(.on,atOnce:true);precondition(e.wound==1 && !e.turn(1/60));e.wind(.off,atOnce:true);precondition(e.wound==0 && e.winding == .none)
    }
    static func silk(){
        func run(_ c:Cord,_ s:Float,_ each:()->Void={}){for _ in 0..<Int(s*60) {c.step(1/60);each()}}
        func sound(_ c:Cord){precondition(c.pts.allSatisfy{$0.x.isFinite && $0.y.isFinite} && c.angle.isFinite && c.twist.isFinite)}
        let c=Cord(id:4,x:200,length:180,size:48,dropping:true)
        run(c,12){sound(c)}
        precondition(c.resting && abs(c.end.x-200)<1 && abs(c.end.y-(Cord.top+180))<2,"\(c.end) \(c.resting)")
        c.push(P(500,0));var far:Float=0
        run(c,1){far=max(far,abs(c.end.x-200));precondition(simd_length(c.end-P(200,Cord.top))<184,"silk stretched")}
        precondition(far>8 && far<120,"\(far)");run(c,14);precondition(c.resting)
        // Nothing hangs in a frame that took too long.
        c.push(P(900,-200));c.step(0.25);sound(c);run(c,14)
        c.place=500;c.reach=60;run(c,14)
        precondition(c.resting && abs(c.end.x-500)<1 && abs(c.end.y-(Cord.top+60))<2)
        // Bitten through: the icon goes down behind the board, the rest stays up.
        c.held=true;c.snap(at:c.index(30));precondition(c.cut != nil && !c.gone)
        run(c,2){sound(c)};precondition(c.fallen && !c.gone)
        precondition(c.pts[1...c.cut!].allSatisfy{$0.y<Cord.top+50})
        c.held=false;run(c,2);precondition(c.gone)
    }
    // What we work out when nobody was watching.
    static func recall(){
        let now=Date(timeIntervalSince1970:1_798_000_000)
        func ago(_ h:Double)->Date {now.addingTimeInterval(-h*3600)}
        func hours(_ d:Date?)->Double {d.map{(now.timeIntervalSince($0)/3600).rounded()} ?? -1}
        let t:[pid_t:Recall.Trace]=[
            1:.init(opened:ago(1),launched:ago(900)),
            2:.init(opened:ago(96),launched:ago(96)),   // reached by switching, never opened again
            3:.init(opened:ago(30),launched:ago(900)),
            4:.init(opened:ago(200),launched:ago(900)),
            5:.init(opened:nil,launched:ago(500)),
            6:.init(opened:ago(2000),launched:ago(700)), // opened long before this launch
            7:.init(opened:ago(12),launched:ago(12))]    // opened behind the others
        let r=Recall.estimate([1,2,3,4,5,6,7,99],t)
        precondition([1,2,3,4,5,6,7].map{hours(r[$0])}==[1,30,30,200,500,700,12],"\([1,2,3,4,5,6,7].map{hours(r[$0])})")
        precondition(r[99]==nil && Recall.estimate([],t).count==7 && Recall.estimate([1,2],[:]).isEmpty)
        // As macOS prints it.
        let list=" 9) \"Maps\" ASN:0x0-0x9fa9fa: \n    bundleID=\"com.apple.Maps\"\n    pid = 24118 token=[sess=1 pid=24118 uid:501]\n10) \"Text (2) Edit\" ASN:0x0-0x974a741: (in front) \n token=[sess=1 pid=9708 uid:501]\n11) \"Gone\" ASN:0x0-0x1: \n"
        precondition(Recall.order("ASN:0x0-0x974a741-\"Text_Edit\": ASN:0x0-0x1-\"Gone\": ASN:0x0-0x9fa9fa-\"Maps\": ",list)==[9708,24118])
        // What was seen comes before what was worked out, and a guess can't
        // fall in a time when we were watching.
        var a=app(1,90*day,nil,min:6*day);a.guess=2*day;precondition(a.idle==6*day && a.guessed)
        a.guess=20*day;precondition(a.idle==20*day && Words.tag(a,.last)=="About 20 days ago" && Words.since(a)=="Last used about 20 days ago." && a.dust>0)
        a.away=day;precondition(a.idle==day && !a.guessed && Words.big(a,.last)=="1 day")
    }
    static func prefs(){
        Prefs.reset();defer{Prefs.reset()}
        precondition(Prefs.coat==nil && Prefs.age == .grows && Prefs.opens == .open && Prefs.motion==1 && Prefs.light==nil && Prefs.dust==14 && !Prefs.shortcut && Prefs.leftOut.isEmpty)
        Prefs.coat=5;Prefs.opens=nil;Prefs.light = .lamp;Prefs.dust=0;Prefs.motion=0;Prefs.leftOut["a.b"]="A"
        precondition(Prefs.coat==5 && Prefs.opens==nil && Prefs.hour == .lamp && Prefs.leftOut==["a.b":"A"] && Cord.give==0)
        precondition(app(1,900*day,800*day).dust==0)
        Prefs.coat=99;Prefs.motion=7;precondition(Prefs.coat==nil && Prefs.motion==2)
        precondition(Markings.names.count==Markings.coats && Set(Markings.names).count==Markings.coats)
        // Silk behaves whatever the setting.
        for m in 0...2 {
            Prefs.motion=m;let c=Cord(id:3,x:300,length:150,size:40,dropping:true)
            for i in 0..<900 {c.step(1/60);if i==300 {c.tug()};if i==400 {c.shiver(26)}}
            precondition(c.resting && abs(c.center.x-300)<1 && c.pluck<0,"motion \(m)")
        }
    }
    static func age(){
        let days:[Double]=[0,0.1,1,3,7,14,30,45,60,120,200,900],s=days.map{Growth(days:$0).stage}
        precondition(s[0]==0 && s.last==4 && zip(s,s.dropFirst()).allSatisfy{$0<=$1})
        // A newborn is still a baby after three days, and three months is not old.
        precondition(Growth(days:3).stage<0.2 && Growth(days:90).stage<3)
    }
    static func words(){
        let front=app(4,103*day,0,front:true),unknown=app(2,103*day,nil)
        precondition(Words.interval(59)=="1 minute" && Words.interval(86400*2)=="2 days" && Words.interval(3600)=="1 hour")
        precondition(Words.tag(front,.last)=="In use" && Words.tag(unknown,.last)=="Not known yet" && Words.since(unknown)=="Last use not known yet.")
        precondition(Words.tag(app(1,9*day,nil,min:6*day),.last)=="Over 6 days ago" && Words.big(app(1,nil,nil),.open)=="Open")
        precondition(Words.big(front,.memory)==Words.measuring)
        precondition(Words.first(.open,with:["Safari"])=="Open the longest, with Safari." && Words.first(.open,with:["A","B","C"])=="Open the longest, with 3 others.")
        precondition(Words.span(30)=="1 month" && Words.span(14)=="2 weeks" && Words.span(365)=="1 year")
        let noon=Calendar.current.date(bySettingHour:12,minute:0,second:0,of:Date())!
        precondition(Words.uptime(0.2,now:noon)=="Mac restarted today" && Words.uptime(0.7,now:noon)=="Mac restarted yesterday")
        precondition(Words.uptime(104.2,now:noon)=="Mac on for 104 days" && Words.uptime(nil).isEmpty)
        // Everything a person can read, checked for the promises we don't make.
        var all=[Words.hasQuit("Maps"),Words.requested,Words.stayed,Words.choose,Words.refused("Preview"),Words.noApps,Words.detail(front),Words.detail(unknown)]
        for o in Order.allCases {all += [Words.first(o,with:[]),Words.fact(front,o),Words.fact(unknown,o)]}
        let said=all.joined(separator:" ").lowercased()
        for banned in ["faster","speed","clean","boost","should","warning","recommend","goodbye","sorry"] {precondition(!said.contains(banned),banned)}
    }
}
