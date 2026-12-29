import AppKit
import Metal
import QuartzCore
import simd

// Made once, away from the main thread, and kept while the app runs.
final class Kit:@unchecked Sendable {
    let device:MTLDevice,queue:MTLCommandQueue,library:MTLLibrary
    let wall:MTLRenderPipelineState,silk:MTLRenderPipelineState,icon:MTLRenderPipelineState,shade:MTLRenderPipelineState
    let board:MTLRenderPipelineState,cast:MTLRenderPipelineState
    let solid:MTLDepthStencilState,glass:MTLDepthStencilState,none:MTLDepthStencilState
    let animal:Animal
    private static let made:Kit? = {let k=try? Kit();if k != nil {ready=true}else{failed=true};return k}()
    nonisolated(unsafe) private(set) static var ready=false
    nonisolated(unsafe) private(set) static var failed=false
    static var shared:Kit? {made}
    static func warm(){DispatchQueue.global(qos:.userInitiated).async{_=made}}

    private init()throws{
        guard let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue() else{throw CocoaError(.featureUnsupported)}
        device=d;queue=q
        let lib=try d.makeLibrary(source:Shaders.source+Shaders.scene,options:nil)
        library=lib
        func pipe(_ v:String,_ f:String,blend:Bool=true)throws->MTLRenderPipelineState{
            let p=MTLRenderPipelineDescriptor()
            p.vertexFunction=lib.makeFunction(name:v);p.fragmentFunction=lib.makeFunction(name:f)
            p.rasterSampleCount=Animal.samples;p.depthAttachmentPixelFormat = .depth32Float
            let c=p.colorAttachments[0]!
            c.pixelFormat = .bgra8Unorm;c.isBlendingEnabled=blend
            c.sourceRGBBlendFactor = .one;c.destinationRGBBlendFactor = .oneMinusSourceAlpha
            c.sourceAlphaBlendFactor = .one;c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try d.makeRenderPipelineState(descriptor:p)
        }
        wall=try pipe("sheet","plaster",blend:false);silk=try pipe("silkline","silklight");icon=try pipe("icon","iconlight")
        shade=try pipe("iconshade","iconshadow");board=try pipe("ground","boardshadow");cast=try pipe("ground","wallshadow")
        func depth(_ f:MTLCompareFunction,_ write:Bool)->MTLDepthStencilState{
            let s=MTLDepthStencilDescriptor();s.depthCompareFunction=f;s.isDepthWriteEnabled=write
            return d.makeDepthStencilState(descriptor:s)!
        }
        solid=depth(.less,true);glass=depth(.lessEqual,false);none=depth(.always,false)
        animal=try Animal(d,library:lib)
    }
}

struct Hang {
    var id:Int,key:String,share:Float,dust:Float,image:()->CGImage?
}
struct Mark {var share:Float,label:String}

private struct Seg {var a:SIMD4<Float>,b:SIMD4<Float>,k:SIMD4<Float>,t:SIMD4<Float>}
private struct Card {var at:SIMD4<Float>,turn:SIMD4<Float>,more:SIMD4<Float>}
private struct Room {var view:SIMD4<Float>,light:SIMD4<Float>,marks:SIMD4<Float>,pencil:SIMD4<Float>}

// One picture. It draws only while something in it moves.
@MainActor final class Stage:NSView {
    static let size=NSSize(width:760,height:560)
    static let slices=5,most=64
    private let kit:Kit
    private let metal=CAMetalLayer()
    private(set) var cords=[Cord]()
    let resident:Resident
    private var slot=[Int:Int](),free=Array((0..<Stage.most).reversed())
    private var art:MTLTexture
    private var walls=[Int:MTLTexture]()
    private var marks:MTLTexture?,before:MTLTexture?,markMix:Float=1
    private var color:MTLTexture?,depth:MTLTexture?
    private var link:CADisplayLink?
    private var last:CFTimeInterval=0
    private var buffers=[MTLBuffer](),turnOf=0
    private let gate=DispatchSemaphore(value:1)
    private(set) var hour:Hour
    var reduce=false {didSet{resident.eager = !reduce}}
    var chosen:Int?
    private(set) var hot:Int?
    var warmth=[Int:Float]()
    // Asked to quit: these fade until they are gone.
    var fading=Set<Int>() {didSet{if fading != oldValue {wake()}}}
    private var seen:P?,seenAt:CFTimeInterval=0
    // Called on every frame, so a label can stay with its icon.
    var moved:(()->Void)?
    private(set) var frames=0
    private var stillFor:Float=0
    private var coat:Int

    init?(hour:Hour,growth:Growth,coat:Int){
        guard let kit=Kit.shared else{return nil}
        self.kit=kit;self.hour=hour;self.coat=coat
        resident=Resident(home:P(610,443),growth:kit.animal.wear(growth,coat:coat))
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:128,height:128,mipmapped:true)
        d.textureType = .type2DArray;d.arrayLength=Self.most;d.usage=[.shaderRead];d.storageMode = .shared
        guard let t=kit.device.makeTexture(descriptor:d) else{return nil}
        art=t
        super.init(frame:Box(origin:.zero,size:Self.size))
        for _ in 0..<3 {buffers.append(kit.device.makeBuffer(length:640*1024,options:.storageModeShared)!)}
        wantsLayer=true
        metal.device=kit.device;metal.pixelFormat = .bgra8Unorm;metal.framebufferOnly=true
        metal.colorspace=CGColorSpace(name:CGColorSpace.sRGB);metal.maximumDrawableCount=3
        metal.isOpaque=true
        resident.landed={[weak self] in self?.thud($0)}
        resident.bitten={[weak self] c in self?.trembled(c)}
        setAccessibilityElement(false)
    }
    required init?(coder:NSCoder){fatalError()}
    override func makeBackingLayer()->CALayer {metal}
    override var isFlipped:Bool {true}
    override func hitTest(_ point:NSPoint)->NSView? {nil}

    // MARK: What hangs here
    func hang(_ list:[Hang],opening:Bool=false){
        let spots=Rack.spots(list.map(\.share))
        for (i,(h,s)) in zip(list,spots).enumerated() {
            if let c=cords.first(where:{$0.id==h.id && $0.cut==nil}) {
                c.place=s.x;c.reach=s.length;c.wide=s.size;c.dust=h.dust
            }else{
                guard cords.count<Self.most,let n=free.popLast() else{continue}
                autoreleasepool{paint(h,n)}
                slot[h.id]=n
                let c=Cord(id:h.id,x:s.x,length:s.length,size:s.size,dropping:!reduce)
                c.reach=s.length;c.dust=h.dust
                if opening {c.delay=0.05+0.018*Float(i)}
                cords.append(c)
            }
        }
        let live=Set(list.map(\.id))
        // A Dock policy change or filtering is not an exit. Only release()
        // can cut a thread. Remove other hidden launches without a bite.
        for c in cords where !live.contains(c.id) && c.cut==nil {
            resident.callOff(c);expected.remove(c.id);ready.remove(c.id)
            if let n=slot.removeValue(forKey:c.id) {free.append(n)}
            warmth[c.id]=nil;kept=nil
        }
        cords.removeAll{!live.contains($0.id) && $0.cut==nil}
        wake()
    }
    var dropped:((Int)->Void)?
    private(set) var expected=Set<Int>()  // the spider is on its way to these
    func send(_ id:Int){
        guard let c=cord(id) else{return}
        c.wind(.on,atOnce:reduce);heating=true
        if reduce {wake();return}
        expected.insert(id);resident.fetch(c);wake()
    }
    // Its app has quit. If the spider is on its way it bites now. If it is busy
    // elsewhere the thread goes on its own: what has quit doesn't hang about.
    func release(_ id:Int){
        guard let c=cord(id) else{return}
        c.wind(.done,atOnce:reduce)
        if expected.contains(id),resident.minds(c) {
            if resident.target===c {resident.allow()}else{ready.insert(id)}
        }else{resident.callOff(c);c.snap(at:3);trembled(c)}
        wake()
    }
    private var ready=Set<Int>()
    func waiting(_ id:Int,slow:Bool){
        guard let c=cord(id) else{return}
        if slow {
            if expected.remove(id) != nil {resident.callOff(c);ready.remove(id)}
            c.wind(.loose,atOnce:reduce)
        }else if c.winding == .none {c.wind(.on,atOnce:reduce)}
    }
    func spare(_ id:Int){
        expected.remove(id);ready.remove(id)
        if let c=cord(id) {resident.callOff(c);c.wind(.off,atOnce:reduce);heating=true}
        wake()
    }
    func cord(_ id:Int)->Cord? {cords.first{$0.id==id && $0.cut==nil}}
    private func trembled(_ c:Cord){
        expected.remove(c.id);ready.remove(c.id);dropped?(c.id)
        for o in cords where o !== c && o.cut==nil {
            let d=abs(o.x.x-c.x.x)
            if d<190 {o.shiver(26*(1-d/190)*(o.x.x>c.x.x ? 1:-1))}
        }
    }
    private func thud(_ how:Float){
        for o in cords where o.cut==nil {
            let d=abs(o.x.x-resident.middle.x)
            if d<150 {o.shiver((how<1 ? 15:7)*(1-d/150)*(o.x.x<resident.middle.x ? -1:1))}
        }
    }

    // MARK: The pointer
    // Chosen: the thread is plucked, and a spider feels that in its feet.
    func pick(_ id:Int?){
        chosen=id
        guard let id,let c=cord(id) else{wake();return}
        if !reduce {c.tug();resident.feel(c.center)}
        wake()
    }
    func pointer(_ p:NSPoint?,over id:Int?){
        let now=CACurrentMediaTime()
        guard let p else{seen=nil;hot=nil;cords.forEach{$0.steady=false};resident.pointer=nil;wake();return}
        let q=P(Float(p.x),Float(p.y))
        if let id,let c=cord(id) {
            resident.pointer=c.center
            // Touched once on the way in. After that it holds still, so that
            // it can be read and clicked.
            if !reduce && hot != id {
                var x:Float=26
                if let s=seen,now-seenAt<0.12 {x=max(-70,min(70,(q.x-s.x)/Float(max(0.004,now-seenAt))*0.07))}
                c.push(P(x*Cord.give,0))
            }
        }else{resident.pointer=P(q.x,q.y)}
        for c in cords {c.steady=c.id==id}
        hot=id;seen=q;seenAt=now;wake()
    }
    func at(_ p:NSPoint)->Int?{
        // Where it belongs counts, not where it happens to swing. So nothing
        // slips away from under the pointer.
        let q=P(Float(p.x),Float(p.y)),here=cords.filter{$0.cut==nil}
        guard q.y>Cord.top else{return nil}
        func near(_ c:Cord)->Float {abs(q.x-c.place)}
        if let c=here.filter({c in
            let icon=Cord.top+c.reach+4,low=icon+c.wide+14
            return q.y<low && near(c)<(q.y>icon ? c.wide/2+4:min(9,c.wide/2))
        }).min(by:{near($0)<near($1)}) {return c.id}
        return here.first{c in let d=q-c.center,r=c.wideNow/2;return abs(d.x)<r && abs(d.y)<r}?.id
    }

    // MARK: Textures
    // Bitmaps are kept by app, so opening the window again costs nothing.
    private static var drawn=[String:Data]()
    private func paint(_ h:Hang,_ n:Int){
        let side=128
        var data=Self.drawn[h.key]
        if data==nil {
            guard let image=h.image(),let c=CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:side*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return}
            c.interpolationQuality = .high
            c.draw(image,in:CGRect(x:0,y:0,width:side,height:side))
            data=Data(bytes:c.data!,count:side*side*4)
            if Self.drawn.count>90 {Self.drawn.removeAll()}
            Self.drawn[h.key]=data
        }
        var pixels=[UInt8](data!),w=side,level=0
        while true {
            art.replace(region:MTLRegionMake2D(0,0,w,w),mipmapLevel:level,slice:n,withBytes:pixels,bytesPerRow:w*4,bytesPerImage:0)
            if w==1 {break}
            // Halve it for the next level.
            let half=w/2
            var next=[UInt8](repeating:0,count:half*half*4)
            for y in 0..<half {for x in 0..<half {for k in 0..<4 {
                let i=(y*2*w+x*2)*4+k
                let above=Int(pixels[i])+Int(pixels[i+4]),below=Int(pixels[i+w*4])+Int(pixels[i+w*4+4])
                next[(y*half+x)*4+k]=UInt8((above+below+2)/4)
            }}}
            pixels=next;w=half;level+=1
        }
    }
    private func wall(_ h:Hour)->MTLTexture?{
        if let t=walls[h.rawValue] {return t}
        guard let url=Bundle.main.url(forResource:"\(h.rawValue)",withExtension:"webp",subdirectory:"Wall") ?? Stage.loose(h),
              let s=CGImageSourceCreateWithURL(url as CFURL,nil),let i=CGImageSourceCreateImageAtIndex(s,0,nil),
              let c=CGContext(data:nil,width:i.width,height:i.height,bitsPerComponent:8,bytesPerRow:i.width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue) else{return nil}
        c.draw(i,in:CGRect(x:0,y:0,width:i.width,height:i.height))
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:i.width,height:i.height,mipmapped:false)
        d.usage = .shaderRead
        guard let t=kit.device.makeTexture(descriptor:d) else{return nil}
        t.replace(region:MTLRegionMake2D(0,0,i.width,i.height),mipmapLevel:0,withBytes:c.data!,bytesPerRow:i.width*4)
        walls=[h.rawValue:t]
        return t
    }
    static var folder:URL?
    private static func loose(_ h:Hour)->URL? {folder?.appendingPathComponent("\(h.rawValue).webp")}
    // Pencil on plaster, like the marks beside a door that show how tall a
    // child has grown.
    func mark(_ list:[Mark],beside spots:[Rack.Spot]=[]){
        before=marks;markMix=before==nil ? 1:0
        let w=Int(Self.size.width)*2,h=Int(Self.size.height)*2
        guard let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else{return}
        c.translateBy(x:0,y:CGFloat(h));c.scaleBy(x:2,y:-2)
        let old=NSGraphicsContext.current
        NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:true)
        let font=NSFont(name:"Bradley Hand",size:15) ?? .systemFont(ofSize:14)
        for m in list {
            let y=CGFloat(Rack.mark(m.share))
            let wide=(m.label as NSString).size(withAttributes:[.font:font]).width
            // Words step aside for whatever hangs in front of them.
            var x0:CGFloat=520
            for s in spots {
                let l=CGFloat(s.x-s.size/2)-4,r=CGFloat(s.x+s.size/2)+5,t=CGFloat(Cord.top+s.length)-2,b=t+CGFloat(s.size)+16
                if y+9>t && y-9<b && r>x0+4 && l<x0+8+wide {x0=r}
            }
            if x0+wide>745 {continue}
            let line=NSBezierPath();line.move(to:Point(x:20,y:y))
            var x:CGFloat=20
            while x<x0 {x=min(x0,x+20);line.line(to:Point(x:x,y:y+0.45*sin(x*0.031+y)))}
            line.lineWidth=0.9;NSColor(white:1,alpha:0.44).setStroke();line.stroke()
            (m.label as NSString).draw(at:Point(x:x0+6,y:y-font.ascender+3),withAttributes:[.font:font,.foregroundColor:NSColor(white:1,alpha:1)])
        }
        NSGraphicsContext.current=old
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:w,height:h,mipmapped:false)
        d.usage = .shaderRead
        marks=kit.device.makeTexture(descriptor:d)
        marks?.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:c.data!,bytesPerRow:w)
        wake()
    }
    // Somebody else, or the same one at another age.
    func change(_ g:Growth,coat:Int){
        guard coat != self.coat || g.stage != resident.growth.stage else{return}
        self.coat=coat;resident.growth=kit.animal.wear(g,coat:coat);wake()
    }
    func setHour(_ h:Hour){hour=h;resident.night=h == .lamp;wake()}

    // MARK: The clock
    func begin(){
        resident.night=hour == .lamp
        guard link==nil else{return}
        let l=displayLink(target:self,selector:#selector(tick(_:)))
        l.add(to:.main,forMode:.common);link=l;last=0;pace()
        Self.tidy()
    }
    // Nobody can see it, so there is nothing to draw.
    var covered=false {didSet{if covered != oldValue {link?.isPaused=covered;last=0;if !covered {wake()}}}}
    func stop(){link?.invalidate();link=nil;Self.tidy()}
    // Growing fur and reading icons leaves empty pages behind. Give them back.
    private static func tidy(){
        DispatchQueue.global(qos:.utility).asyncAfter(deadline:.now()+1.5){malloc_zone_pressure_relief(nil,0)}
    }
    func wake(){stillFor=0;if !covered,let l=link,l.isPaused {l.isPaused=false;last=0};pace()}
    private var lively:Bool {
        stillFor<0.4 || resident.busy
    }
    private func pace(){
        guard let link else{return}
        // Quick movement gets every frame. Breathing needs far fewer.
        let want:Float=lively ? 60:resident.act == .sleep ? 10:resident.restless ? 30:15
        if link.preferredFrameRateRange.preferred != want {link.preferredFrameRateRange=CAFrameRateRange(minimum:min(10,want),maximum:max(want,want==60 ? 60:want),preferred:want)}
    }
    @objc private func tick(_ l:CADisplayLink){
        let dt=last==0 ? 1/60:min(1/20,l.targetTimestamp-last)
        last=l.targetTimestamp
        advance(Float(dt))
        if gate.wait(timeout:.now()) == .timedOut {return}
        guard let drawable=metal.nextDrawable() else{gate.signal();return}
        render(to:drawable.texture,present:drawable)
        pace()
        if reduce && stillFor>0.6 {l.isPaused=true}
    }
    func advance(_ dt:Float){
        for c in cords {c.step(dt)}
        if let t=resident.target,ready.contains(t.id) {ready.remove(t.id);resident.allow()}
        resident.step(dt)
        // Released, so its picture can be used again.
        for c in cords where c.gone {if let n=slot.removeValue(forKey:c.id) {free.append(n)}}
        cords.removeAll{$0.gone}
        markMix=min(1,markMix+dt/0.35);if markMix==1 {before=nil}
        heating=false
        for c in cords {
            // The colour goes as the silk comes.
            let want:Float=fading.contains(c.id) || c.cut != nil && (warmth[c.id] ?? 0)<0 ? -0.4-0.6*c.wound:hot==c.id ? 1:chosen==c.id ? 0.55:0
            let w=warmth[c.id] ?? 0
            if c.turn(dt) {heating=true}
            if abs(want-w)>0.004 {warmth[c.id]=w+(want-w)*min(1,dt*12);heating=true}
        }
        let moving=cords.contains{!$0.resting && ($0.brisk>0.06 || $0.delay>0)} || markMix<1 || heating
        stillFor=moving ? 0:stillFor+dt
        moved?()
    }

    // MARK: Drawing
    private func targets(_ w:Int,_ h:Int){
        guard color?.width != w || color?.height != h else{return}
        func make(_ f:MTLPixelFormat)->MTLTexture?{
            let d=MTLTextureDescriptor()
            d.textureType = .type2DMultisample;d.pixelFormat=f;d.width=w;d.height=h;d.sampleCount=Animal.samples
            d.usage = .renderTarget;d.storageMode=kit.device.supportsFamily(.apple1) ? .memoryless:.private
            return kit.device.makeTexture(descriptor:d)
        }
        color=make(.bgra8Unorm);depth=make(.depth32Float)
    }
    override func setFrameSize(_ s:NSSize){super.setFrameSize(s);fit()}
    override func viewDidMoveToWindow(){super.viewDidMoveToWindow();fit()}
    override func viewDidChangeBackingProperties(){super.viewDidChangeBackingProperties();fit()}
    private func fit(){
        let k=window?.backingScaleFactor ?? 2,b=convertToBacking(bounds).size
        metal.contentsScale=k
        let size=CGSize(width:max(1,b.width.rounded()),height:max(1,b.height.rounded()))
        if metal.drawableSize != size {metal.drawableSize=size;wake()}
    }

    private func silk(_ segs:inout [Seg],_ pts:[P],z:Float,width:Float,alpha:Float,phase:Float,from:Float=0,kind:Float=0,taper:Float=1){
        // Neighbouring pieces share an edge, so the joints don't show.
        let n=pts.count
        func way(_ i:Int)->P{let d=pts[min(n-1,i+1)]-pts[max(0,i-1)],l=simd_length(d);return l<1e-4 ? P(0,1):d/l}
        var s=from
        for i in 0..<n-1 {
            let l=simd_length(pts[i+1]-pts[i])
            if l<0.01 {continue}
            let a=alpha*mix(1,taper,Float(i)/Float(max(1,n-1))),t0=way(i),t1=way(i+1)
            segs.append(Seg(a:SIMD4(pts[i].x,pts[i].y,z,width),b:SIMD4(pts[i+1].x,pts[i+1].y,z,a),k:SIMD4(s,s+l,phase,kind),t:SIMD4(t0.x,t0.y,t1.x,t1.y)))
            s+=l
        }
    }
    private func curve(_ a:P,_ m:P,_ b:P,_ n:Int=6)->[P]{(0...n).map{i in let t=Float(i)/Float(n);return a*(1-t)*(1-t)+m*2*t*(1-t)+b*t*t}}

    // Bands of silk from the bottom up, each one over the front and then on
    // behind the icon, close along its rounded corners.
    private func wrap(_ c:Cord,_ on:(Float,Float)->P,z:Float,_ front:inout [Seg]){
        let loops=12,fade=1-c.slack*c.slack,k=max(0.8,c.wideNow/42)
        for i in 0..<loops {
            let u=sat((c.wound*Float(loops)-Float(i))*1.5);if u<=0 {break}
            let r=Float(i),seed=sin(r*7.3+c.phase*3)
            let from=0.43-0.76*r/Float(loops)+0.035*seed,to=from-0.05-0.13*sin(r*2.1+c.phase),sag=0.035+c.slack*(0.26+0.12*seed)
            func edge(_ y:Float)->Float{let d=max(0,abs(y)-0.26);return 0.27+(0.235*0.235-min(d,0.2)*min(d,0.2)).squareRoot()}
            let y0=max(-0.44,min(0.45,from)),y1=max(-0.44,min(0.45,to)),x0 = -edge(y0),x1=edge(y1),n=8
            let line=(0...max(1,Int((Float(n)*u).rounded(.up)))).map{(j:Int)->P in
                let t=min(u,Float(j)/Float(n)),y=y0+(y1-y0)*t+sag*4*t*(1-t)
                return on(x0+(x1-x0)*t,c.slack>0 ? y:min(0.485,y))
            }
            silk(&front,line.map{$0+P(0.5,1.3)},z:z+4,width:1.9*k,alpha:0.30*fade,phase:0,kind:1)
            silk(&front,line,z:z+4.2,width:(2.5+0.5*seed)*k,alpha:0.92*fade,phase:c.phase+r*2.1)
        }
    }

    func render(to texture:MTLTexture,present drawable:CAMetalDrawable?=nil){
        frames+=1
        turnOf=(turnOf+1)%3
        let buffer=buffers[turnOf]
        targets(texture.width,texture.height)
        guard let color,let depth,let wall=wall(hour),let marks,let cmd=kit.queue.makeCommandBuffer() else{if drawable != nil {gate.signal()};return}
        let W=Float(Self.size.width),H=Float(Self.size.height),ratio=Float(texture.width)/W

        // The spider.
        kit.animal.dress(resident.growth,coat:coat)
        let now=resident.present()
        let lights=Lens.lights(hour.rawValue)
        var f=Frame()
        f.key=SIMD4(lights.key,0);f.rim=SIMD4(lights.rim,0);f.cam=SIMD4(Lens.cam,Float(hour.rawValue));f.up=SIMD4(Lens.up,resident.growth.old)
        f.place=SIMD4(now.origin.x,now.origin.y,now.scale,now.origin.z)
        f.view=SIMD4(W,H,ratio,0);f.gaze=SIMD4(now.gaze.x,now.gaze.y,resident.clock,resident.grounded ? 1:0)
        f.tint.w=(hour == .window ? 1.02:hour == .sun ? 1.12:1.08)+0.12*resident.away
        let travel=V(now.origin.x-resident.home.x,resident.home.y-now.origin.y,now.origin.z-60)/now.scale
        let bones=kit.animal.bones(now.solids,lid:now.lid,offset:travel,step:reduce ? 0:stepOf())
        kit.animal.moved()
        kit.animal.light(cmd,bones,f)

        // The silk and what hangs on it.
        // Nothing has moved since the last frame: use the same drawing again.
        let still=cords.allSatisfy(\.resting) && !heating && kept?.count==cords.count && kept?.dust==cords.map(\.dust)
        var shade=[Seg](),behind=[Seg](),front=[Seg](),cards=[Card](),casts=[Card]()
        if still,let k=kept {(shade,behind,front,cards,casts)=(k.shade,k.behind,k.front,k.cards,k.casts)}
        else {for (order,c) in cords.enumerated() {
            guard let n=slot[c.id] else{continue}
            let old=c.dust,w=c.wideNow,z:Float=order%2==0 ? 0:5
            let picked=warmth[c.id] ?? 0,thick:Float=3+old*2.4+0.9*picked,alpha:Float=0.92+0.08*picked
            let up=c.cut ?? Cord.count-1
            let fade=c.cut==nil ? 1:max(0,1-c.loose/1.1)
            let line=Array(c.pts[0...up])
            if line[up].y-Cord.top>1 {
                silk(&shade,line.map{$0+P(6.5,4.5)},z:-20,width:1.9+old,alpha:0.20*fade,phase:0,kind:1)
                silk(&behind,line,z:z,width:thick,alpha:alpha*fade,phase:c.phase)
                // Where it is fixed to the beam, a small fan.
                let knot=c.at(min(13,c.length.x*0.5))
                for (i,dx) in [Float(-4.6),-1.9,3.4].enumerated() {
                    let foot=P(c.x.x+dx*(1+old*0.5),Cord.top-0.5)
                    silk(&behind,curve(foot,P(c.x.x+dx*0.2,Cord.top+6),knot,4),z:z,width:1.1,alpha:0.42*fade,phase:c.phase+Float(i))
                }
            }
            if let k=c.cut {
                // The rest of the thread goes down with the icon.
                if !c.fallen {
                    let step:Float=max(3,c.length.x*0.018)*Float(min(6,12-k)),turn:Float=c.since*9+c.phase
                    let tail=(0..<5).map{(i:Int)->P in
                        let n=Float(i),aside:Float=sin(n*0.9+turn)*n*1.6
                        return c.end+P(aside,-n*step)
                    }
                    silk(&behind,tail,z:z,width:3,alpha:0.7,phase:c.phase,taper:0.2)
                }
            }
            if c.fallen {continue}
            let turned=cos(c.twist),ca=cos(c.angle),sa=sin(c.angle),mid=c.center
            func on(_ x:Float,_ y:Float)->P{let q=P(x*w*turned,y*w);return mid+P(q.x*ca-q.y*sa,q.x*sa+q.y*ca)}
            let hot=warmth[c.id] ?? 0,big=w*(1+0.07*hot+c.pop.x)
            let clip:Float=c.cut==nil ? 0:Cord.floor
            casts.append(Card(at:SIMD4(mid.x,mid.y,0,big),turn:SIMD4(c.angle,c.twist,old,1),more:SIMD4(0,0,0,clip)))
            for s in (0..<Self.slices).reversed() {
                cards.append(Card(at:SIMD4(mid.x,mid.y,z,big),turn:SIMD4(c.angle,c.twist,old,1),more:SIMD4(Float(s),hot,Float(n),clip)))
            }
            // The gleam that runs up from it when it is chosen.
            if c.pluck>=0,c.cut==nil {
                let u=c.pluck/0.46,l=c.length.x,mid=l*(1-u),half:Float=min(34,8+l*0.3),a=max(0,mid-half),b=min(l,mid+half)
                if b-a>2,u<1 {
                    silk(&front,(0...10).map{c.at(a+(b-a)*Float($0)/10)},z:z+1,width:9,alpha:sat(u*8)*sat((1-u)*3),phase:half,from:a-mid,kind:2)
                }
            }
            // The sling. Fine lines from the knot over both shoulders.
            if clip==0 || mid.y<Cord.floor-w {
                let e=c.end
                for (i,dx) in [Float(-0.40),-0.33,0.31,0.41].enumerated() {
                    let strong=i==0||i==3,edge=on(dx,-0.488),over=on(dx*1.09,-0.42)
                    silk(&front,curve(e,(e+edge)*0.5+P(dx*2,-0.4),edge,5)+[over],z:z+3.5,width:strong ? 2.1:1.2,alpha:strong ? 0.86:0.5,phase:c.phase+Float(i)*1.3,taper:0.75)
                }
                if c.wound>0 {wrap(c,on,z:z,&front)}
            }
        }
        kept=(cords.count,cords.map(\.dust),shade,behind,front,cards,casts)
        }
        // A jumping spider always leaves a line behind it.
        if resident.safetyFade>0.02 {
            let a=resident.anchor,b=resident.spinneret,d=simd_length(b-a)
            silk(&behind,curve(a,(a+b)/2+P(0,8+d*0.10),b,16),z:20,width:2.2,alpha:0.75*resident.safetyFade,phase:1.3)
        }
        if resident.arrivalThread>0.01 {
            let k=resident.arrivalThread,b=resident.spinneret,top=P(resident.home.x,Cord.top)
            let end=resident.act == .descend ? P(resident.middle.x,b.y-10):P(resident.home.x+6*(1-k),Cord.top+(b.y-Cord.top)*k)
            silk(&behind,curve(top,(top+end)/2+P(3*(1-k),0),end,14),z:20,width:2.6,alpha:min(1,k*1.4),phase:4.1)
        }

        let d=MTLRenderPassDescriptor()
        d.colorAttachments[0].texture=color;d.colorAttachments[0].resolveTexture=texture
        d.colorAttachments[0].loadAction = .dontCare;d.colorAttachments[0].storeAction = .multisampleResolve
        d.depthAttachment.texture=depth;d.depthAttachment.loadAction = .clear;d.depthAttachment.clearDepth=1;d.depthAttachment.storeAction = .dontCare
        guard let e=cmd.makeRenderCommandEncoder(descriptor:d) else{if drawable != nil {gate.signal()};return}
        let pencil:SIMD4<Float>=hour == .window ? SIMD4(0.15,0.19,0.15,0.74):hour == .sun ? SIMD4(0.20,0.12,0.07,0.70):SIMD4(0.96,0.89,0.79,0.52)
        var room=Room(view:SIMD4(W,H,ratio,resident.clock),light:SIMD4(Float(hour.rawValue),1,0,0),marks:SIMD4(markMix,1-markMix,0,0),pencil:pencil)
        e.setDepthStencilState(kit.none)
        e.setRenderPipelineState(kit.wall)
        e.setFragmentTexture(wall,index:0);e.setFragmentTexture(marks,index:1);e.setFragmentTexture(before ?? marks,index:2)
        e.setFragmentBytes(&room,length:MemoryLayout<Room>.stride,index:0)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)

        var at=0
        func put<T>(_ list:[T])->Int{
            let start=at,n=list.count*MemoryLayout<T>.stride
            guard start+n<=buffer.length else{return -1}
            list.withUnsafeBytes{if let p=$0.baseAddress {(buffer.contents()+start).copyMemory(from:p,byteCount:n)}}
            at=(start+n+255) & ~255
            return start
        }
        func draw<T>(_ list:[T],_ pipe:MTLRenderPipelineState,_ depth:MTLDepthStencilState){
            guard !list.isEmpty else{return}
            let start=put(list);guard start>=0 else{return}
            e.setRenderPipelineState(pipe);e.setDepthStencilState(depth);e.setFragmentTexture(art,index:0)
            e.setVertexBuffer(buffer,offset:start,index:0)
            e.setVertexBytes(&room,length:MemoryLayout<Room>.stride,index:1);e.setFragmentBytes(&room,length:MemoryLayout<Room>.stride,index:1)
            e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4,instanceCount:list.count)
        }
        draw(casts,kit.shade,kit.none)
        draw(shade,kit.silk,kit.none)
        func dim(_ pipe:MTLRenderPipelineState,_ box:SIMD4<Float>,_ rise:SIMD4<Float>){
            var box=box,rise=rise,f=f
            e.setRenderPipelineState(pipe);e.setDepthStencilState(kit.none)
            e.setVertexBytes(&room,length:MemoryLayout<Room>.stride,index:1);e.setVertexBytes(&box,length:16,index:2)
            bones.withUnsafeBytes{e.setFragmentBytes($0.baseAddress!,length:$0.count,index:2)}
            e.setFragmentBytes(&f,length:MemoryLayout<Frame>.stride,index:3);e.setFragmentBytes(&rise,length:16,index:4)
            e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        }
        let high=resident.altitude/now.scale
        if high<1.6 {
            let keep=f.place
            f.place.y=resident.home.y
            dim(kit.board,SIMD4(now.origin.x-230,400,min(W,now.origin.x+230),480),SIMD4(high*0.8,max(0,1-high/1.6),0,0))
            f.place=keep
        }
        if !resident.grounded {
            // Near the wall the shadow is close and sharp, further out it is not.
            let far=max(0,(now.origin.z-4)/56)
            let r=now.scale*2.4+40,o=P(12+34*far,13+30*far)
            dim(kit.cast,SIMD4(max(0,resident.middle.x-r+o.x),max(28,resident.middle.y-r+o.y),min(W,resident.middle.x+r+o.x),min(410,resident.middle.y+r+o.y)),SIMD4(6+14*far,(hour == .window ? 0.34:0.44)*(1-0.55*far),o.x,o.y))
        }
        e.setDepthStencilState(kit.solid)
        kit.animal.draw(e,bones,f)
        draw(behind,kit.silk,kit.glass)
        draw(cards,kit.icon,kit.glass)
        draw(front,kit.silk,kit.glass)
        e.endEncoding()
        if let drawable {
            cmd.present(drawable)
            let gate=gate
            cmd.addCompletedHandler{_ in gate.signal()}
            cmd.commit()
        }else{cmd.commit();cmd.waitUntilCompleted();gpu=(cmd.gpuEndTime-cmd.gpuStartTime)*1000}
    }
    private(set) var gpu=0.0
    private var kept:(count:Int,dust:[Float],shade:[Seg],behind:[Seg],front:[Seg],cards:[Card],casts:[Card])?
    private var heating=true
    private var lastStep:Float=0
    private func stepOf()->Float{let d=lastStep==0 ? 0:min(1/20,resident.clock-lastStep);lastStep=resident.clock;return d}

    // The same picture without a screen.
    func still(scale:Int=2)->CGImage?{
        let w=Int(Self.size.width)*scale,h=Int(Self.size.height)*scale
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        d.usage=[.renderTarget,.shaderRead];d.storageMode = .shared
        guard let t=kit.device.makeTexture(descriptor:d) else{return nil}
        render(to:t)
        guard let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue) else{return nil}
        t.getBytes(c.data!,bytesPerRow:w*4,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)
        return c.makeImage()
    }
}
