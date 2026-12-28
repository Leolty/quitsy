import AppKit

// Only in test builds: the films in the README. The app's real window, recorded
// as it runs, with an example wall. An app may always take pictures of its own
// window, so this needs no permission.
#if QUITSY_TEST
final class Camera:@unchecked Sendable {
    private typealias Shoot=@convention(c)(CGRect,UInt32,UInt32,UInt32)->Unmanaged<CGImage>?
    private let shoot=unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern:-2),"CGWindowListCreateImage"),to:Shoot.self)
    private let folder:URL,number:UInt32,done=DispatchSemaphore(value:0),room=DispatchSemaphore(value:24)
    private let store=DispatchQueue(label:"film",qos:.userInitiated,attributes:.concurrent)
    private var rolling=true,times=[Double](),size=(0,0,0)
    static let rate=50.0

    init(_ w:NSWindow,_ folder:URL){number=UInt32(w.windowNumber);self.folder=folder}
    func start(){
        try? FileManager.default.removeItem(at:folder);try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let t=Thread{[self] in
            let from=CACurrentMediaTime();var beat=0.0
            while rolling {
                let at=CACurrentMediaTime()-from
                // While it opens, macOS may show the window a little smaller.
                if let cg=shoot(.null,8,number,1|16)?.takeRetainedValue(),size.0==0 || (cg.width,cg.height,cg.bytesPerRow)==size {
                    let n=times.count;times.append(at);size=(cg.width,cg.height,cg.bytesPerRow);room.wait()
                    store.async{[self] in autoreleasepool{try! (cg.dataProvider!.data! as Data).write(to:raw(n))};room.signal()}
                }
                beat=max(beat+1,((CACurrentMediaTime()-from)*Self.rate).rounded(.down))
                let left=from+beat/Self.rate-CACurrentMediaTime();if left>0 {Thread.sleep(forTimeInterval:left)}
            }
            done.signal()
        }
        t.qualityOfService = .userInteractive;t.start()
    }
    private func raw(_ n:Int)->URL{folder.appendingPathComponent("\(n).raw")}
    /// Stops, cuts out `box` and scales it to `wide` pixels.
    @MainActor func stop(_ box:CGRect,wide:Int){
        rolling=false;done.wait();store.sync(flags:.barrier){}
        let (w,h,row)=size,k=CGFloat(w)/Home.size.width,cut=CGRect(x:box.minX*k,y:box.minY*k,width:box.width*k,height:box.height*k),high=Int((CGFloat(wide)*box.height/box.width).rounded())
        let info=CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue,colours=CGColorSpace(name:CGColorSpace.sRGB)!
        DispatchQueue.concurrentPerform(iterations:times.count){n in autoreleasepool{
            let data=try! Data(contentsOf:raw(n))
            let all=CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:row,space:colours,bitmapInfo:CGBitmapInfo(rawValue:info),provider:CGDataProvider(data:data as CFData)!,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
            let c=CGContext(data:nil,width:wide,height:high,bitsPerComponent:8,bytesPerRow:0,space:colours,bitmapInfo:info)!
            c.interpolationQuality = .high;c.draw(all.cropping(to:cut)!,in:CGRect(x:0,y:0,width:wide,height:high))
            try! NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(String(format:"%04d.png",n)))
            try? FileManager.default.removeItem(at:raw(n))
        }}
        // How long each picture stays, in milliseconds.
        let ends=times.dropFirst()+[(times.last ?? 0)+1/Self.rate],ms=zip(times,ends).map{Int(($1*1000).rounded())-Int(($0*1000).rounded())}
        try! ms.map(String.init).joined(separator:"\n").write(to:folder.appendingPathComponent("times.txt"),atomically:true,encoding:.utf8)
        print(times.count,"pictures in",String(format:"%.1f s, longest gap %d ms",times.last ?? 0,ms.max() ?? 0))
    }
}

extension Quitsy {
    func film(_ name:String) async {
        func wait(_ s:Double)async{try? await Task.sleep(nanoseconds:UInt64(s*1e9))}
        func until(_ what:()->Bool)async{for _ in 0..<900 where !what(){await wait(0.02)}}
        func resident()->Resident{home!.stage!.resident}
        func at(_ i:Int)->Point{let c=home!.stage!.cord(home!.rows[i].id)!;return Point(x:CGFloat(c.center.x),y:CGFloat(c.center.y))}
        func glide(_ a:Point,_ b:Point,_ s:Double)async{
            let t=CACurrentMediaTime()
            while CACurrentMediaTime()-t<s {let u=CGFloat((CACurrentMediaTime()-t)/s),k=u*u*(3-2*u);home!.point(Point(x:a.x+(b.x-a.x)*k,y:a.y+(b.y-a.y)*k));await wait(0.008)}
        }
        let whole=CGRect(origin:.zero,size:Home.size),corner=CGRect(x:0,y:28,width:440,height:324)
        let shot=["film-choose","film-dust"].contains(name) ? corner:whole
        show(sample:Example.picture(fresh:name=="film-restart"),hour:name=="film-restart" ? .lamp:name=="film-quit" ? .sun:.window)
        await until{home?.stage != nil}
        let camera=Camera(window!,URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("work/pictures/"+name.replacingOccurrences(of:"film-",with:"")))
        if name != "film-restart" {await until{resident().act == .still};await wait(6)}
        let far=Point(x:570,y:330)
        switch name {
        case "film":
            camera.start();await wait(0.4)
            await glide(far,at(12),0.8);await glide(at(12),at(5),0.8);await glide(at(5),at(2),0.7);await wait(0.3)
            home!.select(home!.rows[2].id);await wait(0.6);await glide(at(2),Point(x:250,y:497),0.6)
            home!.askQuit();await until{resident().act == .cling};await until{resident().act == .still};await wait(0.9)
            sortBy(.memory);await wait(2.4);sortBy(.last);await wait(2.4);sortBy(.open);await wait(2.2)
        case "film-point":
            camera.start();await wait(0.4);var from=far
            for i in [15,8,4,1] {await glide(from,at(i),0.65);from=at(i);await wait(0.35)}
            await glide(from,far,0.6);home!.stage!.pointer(nil,over:nil);await wait(0.7)
        case "film-choose":
            camera.start();await wait(0.2);var from=Point(x:420,y:300)
            for i in [3,5,1] {await glide(from,at(i),0.45);from=at(i);home!.select(home!.rows[i].id);await wait(1.05)}
        case "film-quit":
            camera.start();await wait(0.3);home!.select(home!.rows[3].id);await wait(0.6)
            home!.askQuit();await until{resident().act == .cling};await until{resident().act == .still};await wait(1.2)
        case "film-sort":
            camera.start();await wait(0.8);for o in [Order.last,.memory,.cpu,.open] {sortBy(o);await wait(1.9)}
        case "film-dust":
            sortBy(.last);await wait(6);camera.start();await wait(0.2)
            for c in home!.stage!.cords {c.push(P(60,0))};home!.stage!.wake();await wait(3.2)
        case "film-restart":
            await until{home!.stage!.frames>4};await wait(0.15);camera.start();await until{resident().act == .still};await wait(1.4)
        default:print("no film called",name);return
        }
        camera.stop(shot,wide:name=="film" ? 1140:800);hide()
    }
}
#endif
