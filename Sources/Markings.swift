import Foundation
import simd

// Nine natural coats and Bitsy. The face carries the marking, so it can be
// seen however the head is turned.
enum Markings {
    static let coats=10,bitsy=9
    static let names=["Rust","Honey","Cream","Cocoa","Silver","Ink","Snow","Oat","Straw","Bitsy"]
    static let paint:[(main:Int,deep:Int,light:Int)]=[
        (0xa45736,0x582d26,0xffe0b1),(0xce8848,0x653923,0xffedc4),(0xefd7af,0x795039,0xfff6e1),
        (0x56362d,0x271920,0xf7c48e),(0x89929b,0x444757,0xf4f1e9),(0x262732,0x151622,0xffecd0),
        (0xece6dc,0x9c958f,0xffffff),(0xa38a72,0x4f3c30,0xf5e8d3),(0xdcae69,0x94602f,0xfff4dc),
        (0x815946,0x624033,0xf5d8b3)]
    private static func patch(_ u:V,_ x:Float,_ y:Float,_ rx:Float,_ ry:Float)->Float{
        smooth(1.25,0.67,sq((u.x-x)/rx)+sq((u.y-y)/ry))
    }
    static func color(_ a:Solid,_ u:V,coat:Int,_ g:Growth)->V{
        let grown=coat==bitsy ? mascot(a,u,g):natural(a,u,coat)
        if g.stage>=2 {return grown}
        let infant=newborn(a,u,down:coat==bitsy ? 0:coat==4 ? 2:coat%3)
        // A cub shows its colours early, and fills them in later.
        if g.stage<=1 {return mix(infant,mix(hex(0xe8ccae),grown,0.665),smooth(0.05,1,g.stage))}
        return mix(mix(hex(0xe8ccae),grown,0.665),grown,g.stage-1)
    }
    private static func newborn(_ a:Solid,_ u:V,down:Int)->V{
        let brown=hex([0xeacc9d,0xc49671,0x999699][down]),cream=hex([0xffedcc,0xf5dbad,0xece0d2][down])
        let y=u.y
        switch a.part {
        case .head:
            let mask=smooth(0.68,0.2,y)*smooth(0,0.65,u.z)
            return mix(mix(brown,cream,0.43*mask),cream,0.85*smooth(-0.22,-0.72,y))
        case .socket:return mix(brown,cream,0.085+0.09*y)
        case .rump:return mix(brown,cream,smooth(0.15,0.03,abs(u.z-0.37))*0.37)
        case .palp:return mix(brown,cream,0.14+0.12*u.z)
        case .toe:return mix(brown,cream,0.34)
        default:return mix(brown,cream,0.1+0.58*smooth(0.5,1,abs(y)))
        }
    }
    private static func mascot(_ a:Solid,_ u:V,_ g:Growth)->V{
        let brown=hex(0x815946),cream=mix(hex(0xf5d8b3),hex(0xfff9ed),g.old),x=abs(u.x),y=u.y
        switch a.part {
        case .head:
            let mask=smooth(0.68,0.2,y)*smooth(0,0.65,u.z)
            var c=mix(brown,hex(0x624033),0.86*mask)
            let crown=x-0.153*sq(y+0.21)
            let blaze=smooth(0.151,0.058,abs(crown))*smooth(0.344,0.824,y)
            let sides=smooth(0.146,0.03,abs(x-0.73))*smooth(0.22,0.66,y)
            c=mix(c,cream,sat(blaze*0.81+sides*0.66))
            return mix(c,cream,0.85*smooth(-0.22,-0.72,y))
        case .socket:
            return mix(mix(brown,hex(0x28191b),0.24+0.62*smooth(0.21,0.65,u.z)),mix(hex(0x827572),cream,smooth(-0.05,0.72,y)),g.old)
        case .rump:return mix(brown,cream,smooth(0.15,0.03,abs(u.z-0.37))*0.37)
        case .palp:return mix(brown,cream,mix(0.14+0.12*u.z,0.84,g.old))
        case .toe:return mix(brown,cream,0.34)
        default:return mix(brown,cream,0.1+0.58*smooth(0.5,1,abs(y)))
        }
    }
    private static func natural(_ a:Solid,_ u:V,_ coat:Int)->V{
        let p=paint[coat],ground=hex(p.main),deep=hex(p.deep),milk=hex(p.light)
        let x=abs(u.x),y=u.y,z=u.z,left=a.center.x<0
        // Let the fine undercoat soften the edges of markings.
        let edge=0.014*sin(u.y*24+u.x*19)+0.013*sin(u.z*17-u.y*26)
        let face=smooth(-0.03,0.45,z)
        switch a.part {
        case .head:
            let chin=smooth(-0.25,-0.69,y),hood=smooth(0.84,0.26,y)*face,v=V(x,y,z)
            var c=mix(ground,deep,0.31*hood),spot:Float=0,shade:Float=0
            switch coat {
            case 0:
                let width=0.178-0.133*smooth(0.29,0.75,y)
                spot=smooth(width+0.04,width-0.01,x+edge)*smooth(0.055,0.39,y)*smooth(0.91,0.81,y)
                spot=max(spot,0.84*patch(v,0.852,0.274,0.143,0.089))
            case 1:
                let side=x-(0.32+0.184*(y-0.63))
                var stripe=smooth(0.068,0.009,x+edge-0.093*(y-0.41))*smooth(0.20,0.79,y)
                stripe+=smooth(0.112,0.045,abs(side)+edge)*smooth(0.51,0.88,y)
                shade=0.997*stripe+0.69*patch(v,0.766,0.52,0.145,0.071)
                spot=0.82*smooth(0.35,0.08,y+0.33*x)
            case 2:
                shade=smooth(0.203,0.329,-u.x-0.105*y+edge)*smooth(0.81,0.635,y+0.04*u.x)*smooth(-0.63,-0.244,y)
                shade=max(shade,patch(u,0.877,0.404,0.136,0.226))
                spot=0.74*patch(u,0.159,0.39,0.254,0.66)
            case 3:
                spot=patch(v,0.511,0.658+edge,0.101,0.112)
                spot=max(spot,0.57*patch(v,0.773,-0.106,0.227,0.145))
                spot=max(spot,smooth(0.311,0.215,x)*smooth(0.06,-0.25,y))
            case 4:
                let vee=0.126+0.51*sq(0.71-y)
                spot=smooth(vee+0.03,vee-0.043,x+edge)*smooth(0.735,0.448,y)
                shade=smooth(0.168,0.041,abs(x-0.58+0.404*y)+edge)*smooth(0.48,0.86,y)*0.83
            case 5:
                let cap:Float=0.51+0.224*smooth(0.02,0.41,x)-0.866*smooth(0.412,0.96,x)
                spot=smooth(cap+0.059,cap-0.041,y+edge)
            case 6:
                shade=0.80*smooth(0.42,0.74,y+edge-0.35*x)
                shade=max(shade,0.7*patch(u,-0.80,0.05,0.20,0.24))
            case 7:
                shade=0.93*smooth(0.36,0.24,abs(y-0.07-0.16*x)+edge)*smooth(0.10,0.24,x)
                spot=0.8*smooth(0.13,0.05,x+edge)*smooth(0.86,0.6,y)*smooth(-0.5,-0.2,y)
            default:
                spot=smooth(0.03,-0.05,y-0.40+1.05*x+edge)
                shade=0.45*smooth(0.6,0.95,y)
            }
            c=mix(c,deep,sat(shade))
            return mix(c,milk,sat(max(spot*face,chin)))
        case .socket:
            let under=coat==5 ? milk:coat==2&&left ? deep:ground
            return mix(under,deep,(coat==5 ? 0.22:0.32)+0.34*smooth(0.3,0.89,z))
        case .palp:return mix(ground,milk,coat==5||coat==4 ? 0.85:0.51+0.18*z)
        case .toe,.leg:
            let f=a.axes*u
            var leg=coat==2&&left&&a.center.z>0.55 ? deep:ground
            if coat==1 {leg=mix(leg,deep,0.59*smooth(0.4,0.53,a.center.y+f.y*0.25))}
            if coat==4 {leg=mix(leg,deep,0.45)}
            let sock:Float=coat==2 ? (left ? 0.10:0.8):coat==0 ? (left ? 0.96:0.07):coat==3 ? 0.7:1
            let height=a.center.y+(a.axes*(a.r*u)).y
            return mix(leg,milk,sock*smooth(0.29,0.171,height+edge))
        case .rump:
            // Broad, soft shapes only. Never spots.
            let w=edge*1.6
            if coat==1||coat==7 {return mix(ground,deep,0.72*smooth(-0.05,0.45,sin(8.6*(u.z-0.25*u.x*u.x)+0.6)+w*4)*smooth(-0.45,0.1,y))}
            if coat==0||coat==4 {return mix(ground,milk,0.7*smooth(0.30,0.20,x+w)*smooth(-0.35,0.1,y))}
            return ground
        default:return ground
        }
    }
    static func lid(_ u:V,coat:Int,_ g:Growth)->V{
        let p=paint[coat]
        let tone=coat==bitsy ? hex(0x97664e):mix(hex(p.main),hex(p.light),0.24)
        let baby=hex([0xeacc9d,0xc49671,0x999699][coat==bitsy ? 0:coat==4 ? 2:coat%3])
        return mix(mix(tone,baby,g.baby),hex(0xffefd7),0.14+0.08*u.y)
    }
}
