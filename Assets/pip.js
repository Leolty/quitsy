// Pip, a small jumping spider. All coordinates relative to the floor between its feet.
const Pip=(()=>{
  const {sin,cos,PI,sqrt,exp,abs,min,max,pow}=Math, tau=2*PI
  const cache=new Map()
  function seeded(seed){return ()=>((seed=Math.imul(1664525,seed)+1013904223|0)>>>0)/4294967296}
  const clamp=v=>max(0,min(1,v))
  function ease(a,b,t){const u=clamp((t-a)/(b-a));return u*u*(3-2*u)}
  const bump=(a,b,c,d,t)=>ease(a,b,t)*(1-ease(c,d,t))
  let c
  function local(x,y,rot,sx,sy,f){c.save();c.translate(x,y);c.rotate(rot);c.scale(sx,sy);f();c.restore()}
  function oval(x,y,w,h,fill,rot=0){c.beginPath();c.ellipse(x,y,w,h,rot,0,tau);c.fillStyle=fill;c.fill()}
  function stops(g,colors){colors.forEach((s,i)=>g.addColorStop(i/(colors.length-1),s));return g}
  function rad(x,y,r,...colors){return stops(c.createRadialGradient(x,y,0,x,y,r),colors)}
  function stroke(d,color,w){c.strokeStyle=color;c.lineWidth=w;c.lineCap='round';c.stroke(new Path2D(d))}
  function light(x,y,w,h,color){local(x,y,0,w,h,()=>oval(0,0,1,1,rad(0,0,1,color,'#0000')))}
  const rgb=(a,b,u)=>a.map((n,i)=>n+(b[i]-n)*clamp(u))
  const ink=(a,k=1)=>'rgba('+a.map(n=>Math.round(n)).join(',')+','+k+')'
  // Layer silk fibres from the back rim toward the camera.
  function pelt(part){
    if(cache.has(part))return cache.get(part)
    let old=c,can=document.createElement('canvas');can.width=can.height=800;c=can.getContext('2d')
    c.translate(400,400);c.scale(3,3)
    const paw=part==='paw', body=part==='body',leg=part==='leg',face=part==='head'
    const r=seeded(74+part.length),n=paw?16000:leg?20000:62500
    oval(0,0,100,100,rad(-24,-54,155,'#c98f55','#8a583a','#442229','#24141b'))
    const stops=[[25,15,17],[55,34,28],[86,61,51],[133,100,77],[178,145,118],[232,205,175],[255,237,203]]
    function dye(v){v=clamp(v)*5.99;const j=Math.floor(v);return rgb(stops[j],stops[j+1],v-j)}
    let fibers=[]
    for(let i=0;i<n;i++){
      const a=r()*tau,rr=sqrt(r()),x=cos(a)*rr,y=sin(a)*rr,z=sqrt(1-rr*rr)
      let X=x*100,Y=y*100, k=sin(X*.16+sin(Y*.1)*1.8)+sin(Y*.18-X*.07)
      const edge=pow(rr,14)
      const ash=face?clamp((y-.24)*3+.15*k+.4*abs(x)):0
      const blaze=face?clamp(1-abs(x+.04*sin(y*5))*(5+sin(y*4)))*clamp((-y-.29)*4):0
      const brow=face?clamp(1-abs(y+.44+.125*sin(abs(x)*3.4)) *9+ .06*k)*clamp((abs(x)-.12)*7)*clamp((.78-abs(x))*7):0
      const socket=face?clamp(1.25-Math.hypot(abs(x)-.405,(y-.02)*.86)*2.6):0
      let grade=.29+.15*z-.235*y-.117*x+.014*k+.25*edge*(.76-.6*y)+.1*Math.max(x,0)*rr*rr
      if(face)grade+=-.47*socket+.12*blaze+.12*brow+ash*(.16+z*.15)
      if(body)grade+=-.19+.07*cos(x*14+y*6)+.015*k
      if(leg)grade=.23+.22*z-.145*y-.104*x+.08*edge+.045*cos(y*7-1)+.014*k
      if(paw)grade+=.035
      const q=(r()-.5)*.13+((r()+r())-1)*.09
      const varg=clamp(grade+q)
      const pitch=a*.3+sin(y*6+k*.28)*.28
      let dir=Math.atan2(y+.33*z+(face?ash*.19:0),x+.12*z)+.1*k+sin(a*5)*.13
      if(leg)dir=Math.atan2(y+.76*z,x*.84)
      if(face&&y<-.4)dir+=.33*z
      dir+=(r()-.5)*.72
      let l=(paw?17:leg?13:4.6)*(.39+r()*1.19+.15*k+.33*edge)*(r()<.027?1.27:1)
      let dx=cos(dir)*l,dy=sin(dir)*l
      let curl=(r()-.5)*.42-.2*cos(4*a)
      fibers.push([z,X,Y,dx,dy,curl,varg,edge])
    }
    fibers.sort((a,b)=>a[0]-b[0])
    for(const [z,X,Y,dx,dy,curl,v,edge] of fibers){
      const mx=X+dx*.5-dy*curl,my=Y+dy*.5+dx*curl
      const width=.18+r()*.48
      c.lineWidth=width*1.6
      c.strokeStyle=ink(dye(v-.11),.64)
      c.beginPath();c.moveTo(X,Y);c.quadraticCurveTo(mx,my,X+dx*.91,Y+dy*.91);c.stroke()
      c.lineWidth=width*.74;c.strokeStyle=ink(dye(v+.07+edge*.16),.78)
      c.beginPath();c.moveTo(X+dx*.23-dy*curl*.77,Y+dy*.23+dx*curl*.77);c.quadraticCurveTo(mx+.14*dx,my+.14*dy,X+dx,Y+dy);c.stroke()
    }
    if(leg||paw){
      for(let i=0;i<1000;i++){
        const a=r()*tau,x=cos(a),y=sin(a),h=29+41*r(),d=77*r(),X=x*d+r()*31-15,Y=y*d+r()*32-27
        const dx=x*h*.85+sin(Y*.1)*4,dy=(y*.64+.53)*h
        stroke('M'+X+' '+Y+' q'+(dx*.59)+' '+(dy*.22)+' '+dx+' '+dy,ink(dye(.27+r()*.56-y*.1),.45),.75+1.55*r())
      }
    }
    const coated=document.createElement('canvas');coated.width=coated.height=800
    const ctx=coated.getContext('2d');ctx.filter='blur('+(face?1.4:1.9)+'px)';ctx.drawImage(can,0,0)
    ctx.filter='none';ctx.globalAlpha=.11;ctx.drawImage(can,0,0)
    // Smaller layers avoid subpixel flicker on the feet as they move.
    let result=coated
    for(let step=0;step<((leg||paw)?2:1);step++){
      const next=document.createElement('canvas')
      next.width=next.height=result.width/2
      next.getContext('2d').drawImage(result,0,0,next.width,next.height)
      result=next
    }
    c=old;cache.set(part,result);return result
  }
  function fur(part,x,y,w,h,angle=0){local(x,y,angle,w/100,h/100,()=>c.drawImage(pelt(part),-133.333,-133.333,266.666,266.666))}
  function limb(x,y,X,Y,r,R,lit,tip=false) {
    const l=Math.hypot(X-x,Y-y)
    local(x,y,Math.atan2(y-Y,x-X)+PI/2,1,1,()=>{
      fur('leg',0,l*.45,r,l*.50+R*.63)
      if(tip){
        fur('leg',0,l-R*.72,R*1.08,R*1.62,.095)
      }
    })
  }
  function glass(x,y,size,open,dx,dy,small=false){
    local(x,y,0,size/35,size/35,()=>{
      // The eyelids cross the cornea. Its reflections stay on a round surface.
      c.save()
      const close=1-open,mid=6*close
      c.globalAlpha*=.18+.81*open;light(0,-1,51,54,'#2b0705')
      c.restore()
      c.save()
      if(close>0){
        c.beginPath();c.moveTo(-39,0)
        c.quadraticCurveTo(0,mid*2-83*open,39,0);c.quadraticCurveTo(0,mid*2+83*open,-39,0)
        c.clip()
      }
      if(open>.035)local(0,0,0,1,1,()=>{
        oval(0,0,36.6,38.5,stops(c.createLinearGradient(0,-39,0,38),['#200e0c','#120907','#633625','#ffc48a']))
        oval(0,0,35.5,37,rad(-3,-10,48,'#241210','#1c0e0b','#4e2315','#cb853a'))
        c.save();c.clip()
        if(!small){
          let rng=seeded(141)
          for(let i=0;i<235;i++){
            let a=rng()*tau,u=27+rng()*5
            stroke('M'+cos(a)*u+' '+sin(a)*u+' L'+cos(a)*36+' '+sin(a)*37,'rgba(255,193,96,'+(.02+.24*max(0,sin(a))*rng())+')',.13+rng()*.65)
          }
        }
        oval(dx*.6,dy*.6-1,33.4,34.7,rad(dx-6,dy-12,40,'#100d12','#090508','#090307','#160909'))
        light(8,-19,29,23,'#8e92a53b')
        light(-17,17,22,22,'#eee7dd47')
        if(!small){
          local(14+dx*.23,-16+dy*.15,-.85,1,1,()=>{
            light(-1,0,17,17,'#fffaff77')
            oval(-2,0,7.1,10.2,'#fffcf7e5')
            oval(7,-6,1.4,1.55,'#fff8db')
          })
          oval(-19+dx*.5,-4,2.3,2.7,'#ffdfac')
          oval(-16+dx*.5,19,1.7,2,'#ffe5b4ad')
          stroke('M-32 -3 Q-34 8 -27 17','#fff4d05c',.9)
        }else oval(12,-13,8,11,'#fff7d4')
        c.restore()
      })
      c.restore()
      if(close>0){
        c.save();c.globalAlpha*=close
        const m=mid*2-83*open
        stroke('M-33 '+m*.15+' Q0 '+m*.85+' 33 '+m*.15,'#381e18',3.6)
        stroke('M-29 '+(m*.15+2)+' Q0 '+(m*.85+3)+' 29 '+(m*.15+2),'#d8a675',1.15)
        c.restore()
      }
    })
  }
  function face(age,gx,gy,blink,hide,peek,wiggle,t){
    fur('head',0,0,101,76)
    let rng=seeded(84)
    for(let i=0;i<68;i++){
      const a=-PI+.23+rng()*(PI-.49),x=cos(a)*94,y=sin(a)*72
      const l=(6+rng()**2*26)*(1-.4*abs(cos(a))),dx=cos(a)*l+wiggle+(rng()-.48)*9,dy=sin(a)*l
      stroke('M'+x+' '+y+' q'+(dx*.24)+' '+(dy*.6-3)+' '+dx+' '+dy,'#eac291aa',rng()*.9+.3)
    }
    local(gx*9,gy*6,0,1,1,()=>{
      for(const s of [-1,1]){
        glass(s*91,-9,10.2,1-blink*.3,gx,gy,true)
        light(s*62,39,22,12,'#ff79465c')
        glass(42*s,-4,34.3-age*.35,1-max(blink,hide*(s===-1?1:1-peek)),gx*3.8,gy*3.4)
      }
      light(0,38,28,21,'#2c1416b0')
      for(let s of [-1,1]){
        const raised=hide*(s===1?1-peek*.92:1)
        let x=s*(31+7*raised+sin(t*3+s)*1.65),y=45-46*raised+cos(t*4+s)*1.8
        light(x,y+4,29,30,'#38150bdb')
        fur('paw',x,y,18+7*raised,21+8*raised,s*(.26+.15*raised))
      }
    })
  }
  function draw(ctx,{x=0,y=0,scale=1,days=30,t=0,poke=12,lookX,lookY,reach=0}={}){
    c=ctx;c.imageSmoothingQuality='high'
    let age=clamp(Math.log(1+days/3)/Math.log(11)),k=.55+.45*age
    const h=bump(.1,.36,.83,1.32,poke),peek=bump(.52,.77,1.05,1.28,poke)
    const pop=bump(0,.112,.124,.32,poke),up=bump(.95,1.28,1.35,1.8,poke)
    const settle=poke>.92?sin((poke-.92)*17)*exp(-4*(poke-.92)):0
    const tilt=sin(t*1.4)*.047+.078*sin(t*.8)+.19*peek-.14*up
    const bx=lookX??(.54*sin(t*1.24)+.18*sin(t*2.1)),by=lookY??(.31*cos(t*1.8))
    const breath=sin(t*2.7)*2.4+sin(t*1.4)
    const blink=(poke<1.64?0:1)*max(bump(1.48,1.56,1.6,1.735,t%5.8),bump(4.4,4.465,4.5,4.63,t%7.2))
    const lift=pop*26-h*8+up*7+settle*6+breath
    local(x,y,0,scale*k,scale*k,()=>{
      light(0,-6,181,25,'#24132c80');light(0,-6,143,16,'#21122c85')
      const knees=[[119,-99,130,-54],[136,-87,161,-36],[121,-66,165,-13],[94,-55,132,4]]
      function legs(i){
        for(let s of [-1,1]){
          let [kx,ky,fx,fy]=knees[i],v=1-(1-age)*.16
          kx=(kx*v+3*sin(t*2+i)-h*7)*s;ky-=lift*.52
          fx*=s*v;fy+=-max(0,pop*13-i*3)
          if(i===3){
            let paw=s===1?max(reach,reach<-.2?0:up):max(-reach,reach<-.2?up:0)
            fx+=s*(paw*47-h*32);fy-=paw*69+h*22;ky-=paw*13
          }
          light(fx,5+min(0,knees[i][3]),21,5,'#19112c88')
          if(i<3)limb(s*56,-51-lift*.55,kx,ky,20,16,i>1)
          const ex=kx+(fx-kx)*.62+s*6,ey=ky+(fy-ky)*.58
          limb(kx,ky,ex,ey,18,14,i>1)
          limb(ex,ey,fx,fy,12.5,8.6,i>1,true)
          if(i===3){for(let n=1;n<=4;n++){
            const u=n/5
            light(kx*(1-u)+ex*u,ky*(1-u)+ey*u,19,17,'#ffe2b422')
          }}
          light(kx,ky,20,20,i>1?'#f7d5ac50':'#36202645')
        }
      }
      legs(0);legs(1)
      const ax=25+age*24-bx*18,ay=-69-age*8-lift*.66+sin(t*2.7+1)*2
      local(ax,ay,-.1,1,1,()=>{
        const R=65+age*15
        fur('body',0,0,R,R*.92)
      })
      legs(2)
      const headScale=1-.042*(1-age)
      local(bx*11-6,-79-lift,tilt,headScale*(1+.045*h),headScale*(1-.07*h),()=>face(age,bx,by,blink,h,peek,settle*9+sin(t*3)*1.7,t))
      legs(3)
    })
  }
  return {draw,seeded}
})()

