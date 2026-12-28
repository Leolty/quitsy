import AppKit
import simd

// Draws Bitsy's portraits in the README and the background of the disk image,
// with the same wall and spider as the app. scripts/pictures.sh runs it.
@main @MainActor struct Pictures {
    static var out=URL(fileURLWithPath:".")
    static func main(){
        Stage.folder=URL(fileURLWithPath:"App/Wall")
        let what=CommandLine.arguments[1]
        out=URL(fileURLWithPath:CommandLine.arguments[2])
        try? FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
        switch what {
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
    }

    // MARK: Who lives here
    static func coats(){
        var n=0
        for c in [9,0,1,2,3,4,5,6,7,8] {
            let s=Stage(hour:.window,growth:Growth(days:60),coat:c)!;s.mark([])
            for _ in 0..<40 {s.advance(1/60)}
            let f=Film(s,CGRect(x:440,y:296,width:320,height:184));f.n=n
            s.pointer(NSPoint(x:560,y:300),over:nil);f.roll(0.5);s.pointer(NSPoint(x:690,y:230),over:nil);f.roll(0.6);n=f.n
        }
        try! Array(repeating:"40",count:n).joined(separator:"\n").write(to:out.appendingPathComponent("times.txt"),atomically:true,encoding:.utf8)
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
