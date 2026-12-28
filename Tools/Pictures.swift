import AppKit
import simd

// Draws the pictures in the README and the background of the disk image, with
// the same wall, silk and spider as the app. scripts/pictures.sh runs it.
@main @MainActor struct Pictures {
    static var out=URL(fileURLWithPath:".")
    static func main(){
        Stage.folder=URL(fileURLWithPath:"App/Wall")
        let what=CommandLine.arguments[1]
        out=URL(fileURLWithPath:CommandLine.arguments[2])
        try? FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        switch what {
        case "banner":banner(.window)
        case "banner-dark":banner(.lamp)
        case "point":point()
        case "choose":choose()
        case "quit":quit()
        case "sort":sort()
        case "dust":dust()
        case "restart":restart()
        case "coats":coats()
        case "ages":ages()
        case "disk":disk()
        case "download":download()
        default:fatalError(what)
        }
    }
    static func save(_ i:CGImage,_ name:String){
        try! NSBitmapImageRep(cgImage:i).representation(using:.png,properties:[:])!.write(to:out.appendingPathComponent(name+".png"))
    }

    // A camera on part of the wall, 25 pictures a second.
    @MainActor final class Film {
        let stage:Stage,box:CGRect,scale:Int
        var n=0,time=0.0
        init(_ s:Stage,_ box:CGRect,scale:Int=2){stage=s;self.box=box;self.scale=scale}
        func shot()->CGImage{
            let k=CGFloat(scale)
            return stage.still(scale:scale)!.cropping(to:CGRect(x:box.minX*k,y:box.minY*k,width:box.width*k,height:box.height*k))!
        }
        // Runs for a while. `each` is told how far along it is, from 0 to 1.
        @MainActor func roll(_ seconds:Double,_ each:(Double)->Void={_ in}){
            let frames=Int((seconds*25).rounded())
            for i in 0..<frames {
                each(Double(i)/Double(max(1,frames-1)))
                stage.advance(0.02);stage.advance(0.02)
                autoreleasepool{Pictures.save(shot(),String(format:"%04d",n))}
                n+=1
            }
        }
        @MainActor func until(_ limit:Double=6,_ done:()->Bool){var t=0.0;while !done() && t<limit {roll(0.04);t+=0.04}}
    }

    // The example wall, as the app hangs it.
    static func wall(_ hour:Hour = .window,days:Double=104.2,coat:Int=Markings.bitsy,opening:Bool=true)->(Stage,[Tile]){
        let s=Stage(hour:hour,growth:Growth(days:days),coat:coat)!
        let rows=hang(s,.open)
        if opening {for _ in 0..<900 {s.advance(1/60)}}
        return (s,rows)
    }
    @discardableResult static func hang(_ s:Stage,_ order:Order,without:Set<Int>=[],fresh:Bool=false)->[Tile]{
        let rows=order.sorted(Example.picture(fresh:fresh).apps.filter{!without.contains($0.id)}),span=order.span(rows)
        let shares=rows.map{Rack.share(order.score($0),span)}
        s.mark(order.marks(span),beside:Rack.spots(shares))
        s.hang(zip(rows,shares).map{a,k in Hang(id:a.id,key:a.key,share:k,dust:a.dust,image:{Home.trimmed(Example.icon(a.name))})})
        return rows
    }
    static func middle(_ s:Stage,_ id:Int)->NSPoint{let c=s.cord(id)!;return NSPoint(x:Double(c.place),y:Double(Cord.top+c.reach+8+c.wide/2))}
    static func glide(_ a:NSPoint,_ b:NSPoint,_ t:Double)->NSPoint{let k=ease(t);return NSPoint(x:a.x+(b.x-a.x)*k,y:a.y+(b.y-a.y)*k)}

    // MARK: The name
    static let tints:[(Int,Int)]=[(0x6fcf86,0x3da35c),(0x78b9ec,0x3f85c9),(0xf6c667,0xe39a34),(0xf08a6e,0xd3553f),(0x9c8fe0,0x6b5cc0),(0x67c7bd,0x35968d),(0xc9936b,0x8a5a3c)]
    static func letter(_ c:Character,_ n:Int)->CGImage{
        let side=256
        let i=NSImage(size:NSSize(width:side,height:side),flipped:false){r in
            let shape=NSBezierPath(roundedRect:r.insetBy(dx:2,dy:2),xRadius:58,yRadius:58)
            NSGradient(starting:NSColor(hex:tints[n].0),ending:NSColor(hex:tints[n].1))!.draw(in:shape,angle:-90)
            let soft=NSShadow();soft.shadowColor=NSColor(white:0,alpha:0.22);soft.shadowBlurRadius=8;soft.shadowOffset=NSSize(width:0,height:-5)
            let text=NSAttributedString(string:String(c),attributes:[.font:NSFont.rounded(188,.heavy),.foregroundColor:NSColor.white,.shadow:soft])
            let z=text.size();text.draw(at:NSPoint(x:128-z.width/2,y:128-z.height/2+3))
            return true
        }
        return i.cgImage(forProposedRect:nil,context:nil,hints:nil)!
    }
    // Quitsy, then Bitsy, then Quitsy again. It ends as it begins.
    static func banner(_ hour:Hour){
        let name=Array("QUITSYB"),s=Stage(hour:hour,growth:Growth(days:104),coat:Markings.bitsy)!
        s.mark([])
        var up=(0..<6).map{(letter:$0,spot:$0,id:$0)}
        func spell(){
            s.hang(up.map{u in Hang(id:u.id,key:"letter\(u.letter)",share:0.5,dust:0,image:{letter(name[u.letter],u.letter)})})
            for u in up {
                guard let c=s.cord(u.id) else{continue}
                c.place=58+Float(u.spot)*83;c.wide=71;c.reach=Float([190,176,155,140,119,105][u.spot])
                if c.x.x != c.place && c.length.x<8 {c.x=Spring(c.place)}
            }
        }
        spell();for _ in 0..<1060 {s.advance(1/60)}
        let f=Film(s,CGRect(x:0,y:0,width:760,height:486))
        func bite(_ ids:[Int]){
            for id in ids {s.pick(id);f.roll(0.12)}
            f.roll(0.4);s.pointer(nil,over:nil);for id in ids {s.send(id)};f.roll(0.2);for id in ids {s.release(id)}
            f.until(9){ids.allSatisfy{s.cord($0)==nil}};up.removeAll{ids.contains($0.id)};s.chosen=nil
        }
        f.roll(0.9);bite([0,1]);f.until{s.resident.act == .still};f.roll(0.4)
        up.append((6,1,10));spell();f.roll(2.5)
        bite([10]);f.until{s.resident.act == .still};f.roll(0.3)
        up.append((0,0,20));spell();f.roll(0.2);up.append((1,1,21));spell();f.roll(2.0)
    }

    // MARK: What it does
    static let whole=CGRect(x:0,y:0,width:760,height:476)
    static func point(){
        let (s,rows)=wall(),f=Film(s,whole)
        let stops=[rows[15],rows[8],rows[4],rows[1]].map{middle(s,$0.id)}
        var at=NSPoint(x:600,y:330)
        f.roll(0.5)
        for p in stops {f.roll(0.65){t in let q=glide(at,p,t);s.pointer(q,over:s.at(q))};at=p;f.roll(0.35)}
        let away=NSPoint(x:560,y:300);f.roll(0.6){t in let q=glide(at,away,t);s.pointer(q,over:s.at(q))}
        s.pointer(nil,over:nil);f.roll(0.7)
    }
    static func choose(){
        let (s,rows)=wall(),f=Film(s,CGRect(x:0,y:30,width:440,height:276),scale:3)
        for i in [3,5,1] {let p=middle(s,rows[i].id);s.pointer(p,over:rows[i].id);f.roll(0.4);s.pick(rows[i].id);f.roll(1.0)}
        s.pointer(nil,over:nil);f.roll(0.3)
    }
    static func quit(){
        let (s,rows)=wall(.sun),f=Film(s,whole),id=rows[3].id
        f.roll(0.4);s.pick(id);f.roll(0.5);s.send(id);f.roll(0.2);s.release(id)
        f.until{s.cord(id)==nil};hang(s,.open,without:[id]);f.until{s.resident.act == .still};f.roll(1.2)
    }
    static func sort(){
        let (s,_)=wall(),f=Film(s,whole)
        for o in [Order.open,.last,.memory,.open] {hang(s,o);f.roll(o == .open ? 1.2:1.9)}
    }
    static func dust(){
        let s=Stage(hour:.window,growth:Growth(days:104),coat:Markings.bitsy)!
        hang(s,.last);for _ in 0..<900 {s.advance(1/60)}
        let f=Film(s,CGRect(x:0,y:30,width:440,height:276),scale:3)
        f.roll(0.2);for c in s.cords {c.push(P(60,0))};f.roll(3.2)
    }
    static func restart(){
        let s=Stage(hour:.lamp,growth:Growth(0),coat:1)!
        hang(s,.open,fresh:true);for _ in 0..<600 {s.advance(1/60)}
        s.resident.arrive()
        let f=Film(s,whole)
        f.roll(5.2)
    }

    // MARK: Who lives here
    static func coats(){
        var n=0
        for c in [9,0,1,2,3,4,5,6,7,8] {
            let s=Stage(hour:.window,growth:Growth(days:60),coat:c)!;s.mark([])
            for _ in 0..<40 {s.advance(1/60)}
            let f=Film(s,CGRect(x:440,y:296,width:320,height:184),scale:3);f.n=n
            s.pointer(NSPoint(x:560,y:300),over:nil);f.roll(0.5);s.pointer(NSPoint(x:690,y:230),over:nil);f.roll(0.6);n=f.n
        }
    }
    static func ages(){
        for (i,d) in [0.0,14,45,210].enumerated() {
            let s=Stage(hour:.window,growth:Growth(days:d),coat:Markings.bitsy)!;s.mark([])
            for _ in 0..<70 {s.advance(1/60)}
            save(Film(s,CGRect(x:452,y:284,width:300,height:196),scale:3).shot(),"age-\(i)")
        }
    }

    // MARK: Small things
    static func bitmap(_ w:CGFloat,_ h:CGFloat,_ k:CGFloat,_ draw:(CGContext)->Void)->CGImage{
        let c=CGContext(data:nil,width:Int(w*k),height:Int(h*k),bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x:0,y:h*k);c.scaleBy(x:k,y:-k)
        NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:true);draw(c)
        return c.makeImage()!
    }
    // The window of the disk image: two threads to hang the app and the
    // folder from.
    static func disk(){
        let i=NSImage(contentsOf:URL(fileURLWithPath:"App/Wall/0.webp"))!;i.size=NSSize(width:760,height:560)
        for (k,name) in [(CGFloat(1),"disk"),(2,"disk@2x")] {
            save(bitmap(600,380,k){_ in
                i.draw(in:Box(x:0,y:0,width:600,height:380),from:Box(x:0,y:180,width:600,height:380),operation:.copy,fraction:1,respectFlipped:true,hints:nil)
                NSColor(white:1,alpha:0.30).setFill();Box(x:0,y:28,width:600,height:352).fill(using:.sourceOver)
                for x in [160.0,440] {
                    for (dx,w,a) in [(1.5,2.4,0.16),(0,1.0,0.95),(-0.9,0.5,0.6)] {
                        let p=NSBezierPath();p.move(to:Point(x:x+dx,y:27))
                        p.curve(to:Point(x:x+dx*0.4,y:122),controlPoint1:Point(x:x+dx*2.4,y:58),controlPoint2:Point(x:x-dx*2,y:90))
                        (dx==1.5 ? NSColor(white:0,alpha:a):NSColor(white:1,alpha:a)).setStroke();p.lineWidth=w;p.stroke()
                    }
                }
                let a=NSBezierPath();a.move(to:Point(x:262,y:181));a.curve(to:Point(x:338,y:178),controlPoint1:Point(x:288,y:172),controlPoint2:Point(x:312,y:172))
                a.move(to:Point(x:325,y:167));a.line(to:Point(x:339,y:178));a.line(to:Point(x:324,y:188))
                NSColor(hex:0x26302a,alpha:0.55).setStroke();a.lineWidth=2.4;a.lineCapStyle = .round;a.lineJoinStyle = .round;a.stroke()
            },name)
        }
    }
    static func download(){
        save(bitmap(256,56,3){_ in
            let b=NSBezierPath(roundedRect:Box(x:1,y:1,width:254,height:54),xRadius:15,yRadius:15)
            NSGradient(starting:NSColor(hex:0x6b4f39),ending:NSColor(hex:0x4a3425))!.draw(in:b,angle:90)
            NSColor(hex:0xfff6e8,alpha:0.22).setStroke();b.lineWidth=1;b.stroke()
            let text="Download for Mac",font=NSFont.rounded(18,.semibold),w=extent(text,font).width+28
            let mark=NSImage(systemSymbolName:"apple.logo",accessibilityDescription:nil)!.withSymbolConfiguration(.init(pointSize:18,weight:.medium).applying(.init(paletteColors:[.linen])))!
            mark.draw(in:Box(x:128-w/2,y:28-mark.size.height/2-1,width:mark.size.width,height:mark.size.height),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
            ink(text,Box(x:128-w/2+28,y:0,width:w,height:56),font:font,color:.linen)
        },"download")
    }
}
