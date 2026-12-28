import Foundation
import Metal
import simd

struct Bone {
    var c=SIMD4<Float>.zero,r=SIMD4<Float>.zero
    var x=SIMD4<Float>.zero,y=SIMD4<Float>.zero,z=SIMD4<Float>.zero,lag=SIMD4<Float>.zero
}
struct Frame {
    var key=SIMD4<Float>.zero,rim=SIMD4<Float>.zero,cam=SIMD4<Float>.zero,up=SIMD4<Float>.zero
    var place=SIMD4<Float>.zero,view=SIMD4<Float>.zero,gaze=SIMD4<Float>.zero
    var tint=SIMD4<Float>(1,1,1,1)
}

enum Lens {
    static let cam=normalize(V(0,0.096,1)),up=cross(cam,V(1,0,0))
    static func lights(_ hour:Int)->(key:V,rim:V){
        switch hour {
        case 1:return (normalize(V(-0.72,0.80,0.62)),normalize(V(0.45,0.41,-0.74)))
        case 2:return (normalize(V(-0.86,0.78,0.51)),normalize(V(0.76,0.51,-0.71)))
        default:return (normalize(V(-0.62,0.97,0.78)),normalize(V(0.30,0.73,-0.77)))
        }
    }
}

// The spider as the graphics chip sees it.
final class Animal {
    static let samples=4
    private let device:MTLDevice
    private let groom:MTLComputePipelineState
    private let hairPipe:MTLRenderPipelineState,skinPipe:MTLRenderPipelineState
    private let sphere:MTLBuffer,index:MTLBuffer
    private var hair:MTLBuffer?,lit:MTLBuffer?,paint:MTLBuffer?
    private var under=0,over=0
    private(set) var growth=Growth(0)
    private(set) var coat=0
    // Trails behind each part of the body.
    private var last=[V](repeating:.zero,count:Anatomy.count),trail=[V](repeating:.zero,count:Anatomy.count),speed=[V](repeating:.zero,count:Anatomy.count)
    private var fresh=true
    var hairs:Int{under+over}

    init(_ device:MTLDevice,library:MTLLibrary,format:MTLPixelFormat = .bgra8Unorm)throws{
        self.device=device
        groom=try device.makeComputePipelineState(function:library.makeFunction(name:"groom")!)
        func pipe(_ v:String,_ f:String,coverage:Bool)throws->MTLRenderPipelineState{
            let d=MTLRenderPipelineDescriptor()
            d.vertexFunction=library.makeFunction(name:v);d.fragmentFunction=library.makeFunction(name:f)
            d.colorAttachments[0].pixelFormat=format;d.depthAttachmentPixelFormat = .depth32Float
            d.rasterSampleCount=Self.samples;d.isAlphaToCoverageEnabled=coverage
            return try device.makeRenderPipelineState(descriptor:d)
        }
        hairPipe=try pipe("hairline","hairlight",coverage:true)
        skinPipe=try pipe("skin","skinlight",coverage:false)
        let points=Fur.sphere.flatMap{[$0.x,$0.y,$0.z]},tris=Fur.triangles
        sphere=device.makeBuffer(bytes:points,length:points.count*4,options:.storageModeShared)!
        index=device.makeBuffer(bytes:tris,length:tris.count*2,options:.storageModeShared)!
    }
    // Kept from one opening to the next. It grows a little every few days.
    func wear(_ g:Growth,coat:Int)->Growth{
        let g=Growth((g.stage*40).rounded()/40)
        if hair == nil || g.stage != growth.stage || coat != self.coat {wear(Fur(g,coat:coat),g,coat:coat)}
        fresh=true
        return g
    }
    // Two pictures may share this animal, each with its own idea of it.
    func dress(_ g:Growth,coat:Int){if hair == nil || g.stage != growth.stage || coat != self.coat {_=wear(g,coat:coat)}}
    func wear(_ fur:Fur,_ g:Growth,coat:Int){
        growth=g;self.coat=coat
        under=fur.under.count;over=fur.over.count
        let all=fur.under+fur.over
        hair=all.withUnsafeBytes{device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)}
        lit=device.makeBuffer(length:max(16,all.count*16),options:.storageModePrivate)
        paint=fur.skin.withUnsafeBytes{device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)}
        fresh=true
    }
    func settle(){fresh=true}

    // Follow the body with a spring for each bone, in body units.
    func bones(_ solids:[Solid],lid:Float,offset:V,step:Float)->[Bone]{
        solids.map{a in
            let here=a.center+offset
            if fresh {last[a.id]=here;trail[a.id] = .zero;speed[a.id] = .zero}
            if step>0 && !fresh {
                let move=here-last[a.id];last[a.id]=here
                trail[a.id]+=move*0.42
                var left=step
                while left>0 {
                    let h=min(left,0.006);left-=h
                    speed[a.id]+=(trail[a.id] * -520-speed[a.id]*20)*h
                    trail[a.id]+=speed[a.id]*h
                }
                let l=length(trail[a.id])
                if l>0.5 {trail[a.id]*=0.5/l}
            }
            let ground=a.r
            return Bone(c:SIMD4(a.center,a.coat),r:SIMD4(ground,Float(a.part.rawValue)),x:SIMD4(a.axes.x,0),y:SIMD4(a.axes.y,0),z:SIMD4(a.axes.z,0),lag:SIMD4(trail[a.id],lid))
        }
    }
    func moved(){fresh=false}

    func light(_ cmd:MTLCommandBuffer,_ bones:[Bone],_ frame:Frame){
        guard let hair,let lit,let e=cmd.makeComputeCommandEncoder() else{return}
        var frame=frame
        e.setComputePipelineState(groom)
        e.setBuffer(hair,offset:0,index:0);e.setBuffer(lit,offset:0,index:1)
        bones.withUnsafeBytes{e.setBytes($0.baseAddress!,length:$0.count,index:2)}
        e.setBytes(&frame,length:MemoryLayout<Frame>.stride,index:3)
        e.dispatchThreads(MTLSize(width:hairs,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:groom.threadExecutionWidth,height:1,depth:1))
        e.endEncoding()
    }
    func draw(_ e:MTLRenderCommandEncoder,_ bones:[Bone],_ frame:Frame){
        guard let hair,let lit,let paint else{return}
        var frame=frame,count=Int32(Fur.sphere.count),two=Int32(2),four=Int32(4)
        e.setRenderPipelineState(skinPipe)
        e.setVertexBuffer(sphere,offset:0,index:0);e.setVertexBuffer(paint,offset:0,index:1)
        bones.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:$0.count,index:2);e.setFragmentBytes($0.baseAddress!,length:$0.count,index:2)}
        e.setVertexBytes(&frame,length:MemoryLayout<Frame>.stride,index:3);e.setFragmentBytes(&frame,length:MemoryLayout<Frame>.stride,index:3)
        e.setVertexBytes(&count,length:4,index:4)
        e.drawIndexedPrimitives(type:.triangle,indexCount:Fur.triangles.count,indexType:.uint16,indexBuffer:index,indexBufferOffset:0,instanceCount:Anatomy.count)
        e.setRenderPipelineState(hairPipe)
        e.setVertexBuffer(hair,offset:0,index:0);e.setVertexBuffer(lit,offset:0,index:1)
        e.setVertexBytes(&two,length:4,index:4)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:5,instanceCount:under)
        e.setVertexBytes(&four,length:4,index:4)
        e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:9,instanceCount:over,baseInstance:under)
    }
}
