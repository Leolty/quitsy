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
    const key=part+(part==='paw'?0:shade)
    if(cache.has(key))return cache.get(key)
    let old=c,can=document.createElement('canvas');can.width=can.height=800;c=can.getContext('2d')
    c.translate(400,400);c.scale(3,3)
    const paw=part==='paw', body=part==='body',leg=part==='leg',face=part==='head'
    const r=seeded(74+part.length),n=paw?16000:leg?20000:62500
    oval(0,0,100,100,rad(-24,-54,155,'#c98f55','#8a583a','#442229','#24141b'))
    const stops=paw?cream:coats[shade]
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
      if(face)grade+=-.35*socket+.19*blaze+.07*brow+ash*.13
      if(body)grade+=-.19+.07*cos(x*14+y*6)+.015*k
      if(leg)grade=.23+.22*z-.145*y-.104*x+.08*edge+.045*cos(y*7-1)+.014*k
      if(paw)grade+=.14
      const q=(r()-.5)*.13+((r()+r())-1)*.09
      const varg=clamp(grade+q)
      const pitch=a*.3+sin(y*6+k*.28)*.28
      let dir=Math.atan2(y+.33*z+(face?ash*.19:0),x+.12*z)+.1*k+sin(a*5)*.13
      if(leg)dir=Math.atan2(y+.76*z,x*.84)
      if(face&&y<-.4)dir+=.33*z
      dir+=(r()-.5)*.72
      let l=(paw?11:leg?8:6.4)*(.39+r()*1.19+.15*k+.33*edge)*(r()<.027?1.27:1)
      let dx=cos(dir)*l,dy=sin(dir)*l
      let curl=(r()-.5)*.42-.2*cos(4*a)
      fibers.push([z,X,Y,dx,dy,curl,varg,edge,face?clamp((y-.08+.16*cos(x*5)) * 5+.18*k):0])
    }
    fibers.sort((a,b)=>a[0]-b[0])
    for(const [z,X,Y,dx,dy,curl,v,edge,bib] of fibers){
      const mx=X+dx*.5-dy*curl,my=Y+dy*.5+dx*curl
      const width=.18+r()*.48
      c.lineWidth=width*1.6
      c.strokeStyle=ink(bib?rgb(dye(v-.11),rgb(cream[2],cream[5],v*1.6),bib):dye(v-.11),.64)
      c.beginPath();c.moveTo(X,Y);c.quadraticCurveTo(mx,my,X+dx*.91,Y+dy*.91);c.stroke()
      c.lineWidth=width*.74;c.strokeStyle=ink(bib?rgb(dye(v+.07),rgb(cream[4],cream[6],v*1.9),bib):dye(v+.07+edge*.16),.78)
      c.beginPath();c.moveTo(X+dx*.23-dy*curl*.77,Y+dy*.23+dx*curl*.77);c.quadraticCurveTo(mx+.14*dx,my+.14*dy,X+dx,Y+dy);c.stroke()
    }
    if(leg||paw){
      for(let i=0;i<470;i++){
        const a=r()*tau,x=cos(a),y=sin(a),h=29+41*r(),d=77*r(),X=x*d+r()*31-15,Y=y*d+r()*32-27
        const dx=x*h*.85+sin(Y*.1)*4,dy=(y*.64+.53)*h
        stroke('M'+X+' '+Y+' q'+(dx*.59)+' '+(dy*.22)+' '+dx+' '+dy,ink(dye(.37+r()*.53-y*.1),.45),.75+1.55*r())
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
    c=old;cache.set(key,result);return result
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
        oval(0,0,35.5,37,rad(-3,-10,48,'#241210','#1c0e0b','#803a2a','#ffb538'))
        c.save();c.clip()
        if(!small){
          let rng=seeded(141)
          for(let i=0;i<235;i++){
            let a=rng()*tau,u=27+rng()*5
            stroke('M'+cos(a)*u+' '+sin(a)*u+' L'+cos(a)*36+' '+sin(a)*37,'rgba(255,193,96,'+(.02+.24*max(0,sin(a))*rng())+')',.13+rng()*.65)
          }
        }
        oval(dx*.6,dy*.6-1,31.2,31.9,rad(dx-6,dy-12,40,'#230e25','#120b22','#0a0818','#2a1128'))
        light(-6,-24,37,24,'#9792f751')
        light(-8,24,34,17,'#faa76d72')
        if(!small){
          local(-11+dx*.34,-14+dy*.22,.62,1,1,()=>{
            light(-1,0,17,17,'#fffaff77')
            oval(-2,0,8.7,10.2,'#fffdf4')
            oval(7,-10,2.6,2.6,'#fff8db')
          })
          oval(15+dx*.5,10,4,3.9,'#fff5da')
          oval(20+dx*.5,3,1.8,1.8,'#fffeec')
          stroke('M-32 -3 Q-34 8 -27 17','#fff4d05c',.9)
        }else oval(-12,-13,8,11,'#fff7d4')
        c.restore()
      })
      c.restore()
      if(close>0 && !purring){
        c.save();c.globalAlpha*=close
        const m=mid*2-83*open
        stroke('M-33 '+m*.15+' Q0 '+m*.85+' 33 '+m*.15,'#381e18',3.6)
        stroke('M-29 '+(m*.15+2)+' Q0 '+(m*.85+3)+' 29 '+(m*.15+2),'#d8a675',1.15)
        c.restore()
      }
    })
  }
  // The crown and fur follow the same head transform. New leaves unfurl with uptime.
  const coats = [
    [[59,22,39],[119,44,50],[190,79,63],[233,121,78],[255,170,109],[255,222,166],[255,249,222]],
    [[28,18,49],[55,37,89],[83,70,140],[118,112,186],[163,154,223],[205,206,249],[250,242,255]],
    [[40,22,32],[85,43,41],[132,72,48],[171,110,76],[217,163,114],[247,216,173],[255,248,218]]
  ]
  const cream=[[84,38,50],[156,83,69],[197,136,98],[240,190,136],[253,224,178],[255,244,214],[255,254,246]]
  let shade=0,life=0,happy=0,purring=false
  function bloom(x,y,r,spin,star=false){
    local(x,y,spin,r/12,r/12,()=>{
      for(let i=0;i<5;i++){
        c.rotate(tau/5)
        oval(0,-7,star?3.2:5.3,star?8:6.3,rad(-1,-12,12,'#fffefd','#fff6c4','#f4a056'))
      }
      oval(0,0,5.6,5.6,rad(-1,-3,8,'#fff398','#ffbf39','#e1602d'))
      oval(-1,-2,1.65,1.5,'#ffffc7')
    })
  }
  function leaf(x,y,a,l,w){
    local(x,y,a,l/32,w/14,()=>{
      const p=new Path2D('M0 0Q1 -18 32 -9Q22 8 0 0')
      c.fillStyle=stops(c.createLinearGradient(10,-13,18,4),['#eefca1','#96cd64','#37835e','#295545'])
      c.fill(p);stroke('M2 -1 Q13 -6 27 -8','#fffca65e',1.25)
    })
  }
  function crown(wiggle,t){
    local(0,-78,wiggle*.027+.045*sin(t*2.7),1,1,()=>{
      stroke('M0 2 Q-3 -9 6 -14','#7f883d',2.9)
      leaf(2,-10,-.14,23+life*2,13)
      leaf(0,-7,-2.28,17+life*1.4,12)
      if(shade===1&&life>0){
        // A small cluster of blueberries on the twilight coat.
        for(let i=0;i<=life;i++){
          const bx=[-4,8,15,-15][i],by=[-13,-8,-18,-4][i],sz=i===0?10:8
          oval(bx,by,sz,sz,rad(bx-3,by-4,sz*1.6,'#b5caff','#7356c6','#29154a'))
          oval(bx-3,by-4,1.9,1.6,'#f3f4ff')
        }
        return
      }
      if(shade===2&&life>0){
        local(0,-8,.36,1,1,()=>{
          oval(0,0,10,13,rad(-5,-6,20,'#ffd58b','#b35b2f','#653327'))
          oval(0,-7,13,6,rad(-5,-12,16,'#a16846','#58302b'))
          stroke('M0 -10 Q0 -16 3 -17','#71422f',3)
          if(life>=2)leaf(7,-4,-.37,21,14)
          if(life===3)bloom(-13,3,7,0)
        })
        return
      }
      if(life>=1) {
        leaf(-4,-2,-2.94,26,15)
        bloom(0,-10,life===1?8:12,.1*sin(t*2),shade===1)
      }
      if(life>=2){
        leaf(19,-3,.27,19,11)
        bloom(17,-5,7,-.46,shade===1)
      }
      if(life>=3)bloom(-16,-6,8,.51)
    })
  }
  function glasses(){
    const metal=stops(c.createLinearGradient(0,-25,0,46),['#a45634','#ffe399','#b56235','#ffefb0'])
    for(const s of [-1,1]){
      const x=43*s
      c.beginPath();c.arc(x,10,38,0,tau);c.lineWidth=5.8;c.strokeStyle='#67263988';c.stroke()
      c.lineWidth=3.9;c.strokeStyle=metal;c.stroke()
      stroke('M'+(x-31)+' -5 q7 -15 22 -18','#fff7d6',2)
      stroke('M'+(s*80)+' 6 l'+(13*s)+' -4',metal,4)
      oval(x,10,36,36,rad(x-20,-16,60,'#fff9d32c','#ffcd5b03','#ffffff11'))
    }
    stroke('M-6 6 Q0 1 6 6',metal,3.4)
  }
  function face(age,gx,gy,blink,hide,peek,wiggle,t,snuggle,adjust){
    fur('head',0,0,103,90)
    const baby=life===0
    const rng=seeded(84)
    for(let i=0;i<48;i++){
      const a=-PI+.31+rng()*(PI-.62),x=cos(a)*100,y=sin(a)*87
      const l=(3+rng()**2*12),dx=cos(a)*l+wiggle,dy=sin(a)*l
      stroke('M'+x+' '+y+' q'+(dx*.24)+' '+(dy*.6-3)+' '+dx+' '+dy,'#fff3caa1',rng()*.67+.22)
    }
    crown(wiggle,t)
    local(gx*9,gy*6,0,1,1,()=>{
      for(const s of [-1,1]){
        glass(s*88,-5,7,1-blink*.18,gx,gy,true)
        const lid=1-max(blink,hide*(s===-1?1:1-peek))
        glass(41*s,2,baby?36.6:34.8,lid*(1-snuggle),gx*5,gy*5)
        if(snuggle>.72)stroke('M'+(41*s-26)+' 4 q26 -21 52 0','#501e36',4.2)
        // Little feathered eyebrows soften when Pip feels safe.
        const arch=-41-happy*3-wiggle*.16
        oval(s*40,arch,11,3.6,'#fff0c9de',s*(.22-.48*peek))
        light(s*63,38,25,15,'#fa496cc9')
        oval(s*63,38,11.5,4.9,'#fd758b82',-.16*s)
        for(let j=0;j<3;j++)oval(s*(57+j*6),37+(j%2)*3,1.7,1.5,'#fff3cc')
      }
      // Cream blaze, a tiny smile and a glimpse of tongue on the hop.
      const joy=happy
      if(joy>.18){
        oval(0,35,8.1,3+6*joy,'#572036')
        oval(0,37+joy*2,5.4,2.8*joy,'#ff9b97')
      }else stroke('M-7 31 Q0 41 7 31','#5b2334',3.25)
      if(life===3)local(0,adjust*9,-.05*adjust,1,1,glasses)
      for(let s of [-1,1]){
        const raised=hide*(s===1?1-peek*.92:1)
        let x=s*(21+17*raised+sin(t*3+s)*1.7),y=62-56*raised+cos(t*4+s)*2-joy*3
        light(x,y+7,28,30,'#4c1e33bb')
        fur('paw',x,y,16.8+11*raised,19+12*raised,s*(.43+.1*raised))
      }
    })
  }
  function draw(ctx,{x=0,y=0,scale=1,days=30,t=0,poke=12,lookX,lookY,reach=0,coat=0,pet=12}={}){
    const hands={}
    c=ctx;c.imageSmoothingQuality='high'
    shade=coat;life=days<1?0:days<7?1:days<30?2:3
    let age=clamp(Math.log(1+days/3)/Math.log(11)),k=.72+.28*age
    const snuggle=bump(0,.18,.9,1.4,pet)
    purring=snuggle>.7
    const adjust=bump(.07,.42,1,1.23,poke)
    happy=max(snuggle,bump(.93,1.19,1.72,2.03,poke))
    const h=bump(.1,.36,.83,1.32,poke),peek=bump(.52,.77,1.05,1.28,poke)
    const pop=bump(0,.112,.124,.32,poke)+(life===0?.56*bump(1.24,1.42,1.47,1.66,poke):0),up=bump(.95,1.28,1.35,1.8,poke)
    const settle=poke>.92?sin((poke-.92)*17)*exp(-4*(poke-.92)):0
    const tilt=sin(t*1.4)*.047+.078*sin(t*.8)+.19*peek-.14*up+snuggle*sin(10*t)*.11
    const bx=lookX??(.54*sin(t*1.24)+.18*sin(t*2.1)),by=lookY??(.31*cos(t*1.8))
    const breath=sin(t*2.7)*2.4+sin(t*1.4)
    const blink=(poke<1.64?0:1)*max(bump(1.48,1.56,1.6,1.735,t%5.8),bump(4.4,4.465,4.5,4.63,t%7.2))
    const lift=pop*(life===0?34:life===3?16:24)-h*8+up*7+settle*6+breath-snuggle*9
    local(x,y,0,scale*k,scale*k,()=>{
      light(0,-6,181,25,'#24132c80');light(0,-6,143,16,'#21122c85')
      const knees=[[105,-84,117,-48],[123,-77,143,-28],[114,-62,143,-9],[90,-52,110,4]]
      function legs(i){
        for(let s of [-1,1]){
          let [kx,ky,fx,fy]=knees[i],v=1-(1-age)*.16
          kx=(kx*v+3*sin(t*2+i)-h*7)*s;ky-=lift*.52
          fx*=s*v;fy+=-max(0,pop*13-i*3)
          if(i===3){
            let paw=s===1?max(reach,reach<-.2?0:up):max(-reach,reach<-.2?up:0)
            fx+=s*(paw*47-h*32);fy-=paw*69+h*22;ky-=paw*13
          }
          if(i===3){
            const point=c.getTransform().transformPoint({x:fx,y:fy-2})
            hands[s]={x:point.x/ctx.canvas.width,y:point.y/ctx.canvas.height}
          }
          light(fx,5+min(0,knees[i][3]),21,5,'#19112c88')
          if(i<3)limb(s*56,-51-lift*.55,kx,ky,20,16,i>1)
          else limb(s*78,-49-lift*.55,kx,ky,14,15,true)
          const ex=kx+(fx-kx)*.62+s*6,ey=ky+(fy-ky)*.58
          limb(kx,ky,ex,ey,18,14,i>1)
          limb(ex,ey,fx,fy,12.5,8.6,i>1,true)
          if(i===3){fur('paw',fx,fy-2,12,10,s*.18);for(let n=1;n<=4;n++){
            const u=n/5
            light(kx*(1-u)+ex*u,ky*(1-u)+ey*u,19,17,'#ffe2b422')
          }}
          light(kx,ky,20,20,i>1?'#f7d5ac50':'#36202645')
        }
      }
      legs(0);legs(1)
      const ax=25+age*21-bx*16,ay=-76-age*8-lift*.66+sin(t*2.7+1)*2
      local(ax,ay,-.1,1,1,()=>{
        const R=65+age*15
        fur('body',0,0,R,R*.92)
      })
      legs(2)
      const headScale=1+.028*(1-age)
      local(bx*11-4,-95-lift,tilt,headScale*(1+.045*h),headScale*(1-.07*h),()=>face(age,bx,by,blink,h,peek,settle*9+sin(t*3)*1.7,t,snuggle,adjust))
      legs(3)
      if(pet<1.46){
        for(let i=0;i<3;i++){
          const u=clamp((pet-i*.19)/1.08),s=sin(PI*u)
          if(s<.01)continue
          local((i%2===0?1:-1)*(91+u*36),-119-u*94+i*6,.15*sin(t*8+i),s,s,()=>{
            c.shadowBlur=7;c.shadowColor='#ff6788'
            c.fillStyle=i===1?'#ffbb9c':'#ff6c94'
            c.fill(new Path2D('M0 10 C-21 -3 -6 -15 0 -6 C7 -16 20 -3 0 10'))
            oval(-5,-4,1.7,2.6,'#fff8dd',.7)
          })
        }
      }
    })
    return hands
  }
  // Cache only procedural fur, never faces or poses. A missing texture falls
  // back to the same painter, so the renderer can run in isolation.
  function warm(){
    const tasks=[]
    for(const part of ['paw','leg','head','body']){
      for(let i=0;i<(part==='paw'?1:3);i++){
        const key=part+i,image=new Image()
        tasks.push(new Promise(resolve=>{
          image.onload=()=>{cache.set(key,image);resolve()}
          image.onerror=resolve
          image.src=window.atticFibres?.[key]||'Coats/'+key+'.png'
        }))
      }
    }
    return Promise.all(tasks)
  }
  return {draw,seeded,warm}
})()

