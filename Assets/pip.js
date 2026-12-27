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
  // Combed fibre layers are seeded once. Re-use the same pelts between frames.
  function pelt(part){
    if(cache.has(part))return cache.get(part)
    let old=c,can=document.createElement('canvas');can.width=can.height=768;c=can.getContext('2d')
    c.translate(384,384);c.scale(3,3)
    let r=seeded(633+part.length),pale=part==='paw',dark=part==='body'
    oval(0,0,100,100,pale?rad(-34,-48,157,'#fffbe5','#ffe1b0','#ca8056','#4b2d44'):
      dark?rad(14,-50,152,'#756898','#47416b','#211c3a','#100d21'):rad(-36,-57,165,'#73739a','#434569','#27233f','#121022'))
    const count=pale?8500:35500
    for(let j=0;j<count;j++){
      const a=r()*tau,rho=1-Math.pow(r(),1.45),x=cos(a)*rho,y=sin(a)*rho,z=sqrt(1-rho*rho)
      const rim=pow(rho,10),l=max(0,-.42*x-.76*y+.42*z)
      const lum=(pale?1:0.83)*l+.36*rim+.26*max(0,x-y*.3)*rim+(r()-.45)*.46
      const col=pale?[161+lum*110,97+lum*126,69+lum*111]:[17+lum*81,15+lum*85,36+lum*103]
      let ax=a+sin(6*a+rho*2)*.23+(r()-.5)*.83
      let len=(pale?5:3.8)*(1+r()*1.4)*(1+.2*rim)
      let dx=cos(ax)*len+z*1.8,dy=sin(ax)*len+z*2
      c.beginPath();c.moveTo(x*99,y*99);c.quadraticCurveTo(x*99+dx*.54+sin(a*4),y*99+dy*.44,x*99+dx,y*99+dy)
      c.strokeStyle='rgba('+col.map(v=>Math.round(v)).join(',')+','+(.24+r()*.52)+')'
      c.lineWidth=.19+r()*.46;c.stroke()
    }
    for(let i=0;i<1100;i++){
      const a=r()*tau,x=cos(a),y=sin(a),v=r()*10+99
      c.beginPath();c.moveTo(x*97,y*97);c.quadraticCurveTo(x*v,y*v,x*(v+r()*6)+r()*5-2,y*(v+r()*6))
      c.strokeStyle=pale?'#ffe6b681':y<-.3?'#ffd5a479':'#8f8ac054';c.lineWidth=.17+r()*.45;c.stroke()
    }
    c=old;cache.set(part,can);return can
  }
  function fur(part,x,y,w,h,angle=0){local(x,y,angle,w/100,h/100,()=>c.drawImage(pelt(part),-128,-128,256,256))}
  function limb(x,y,X,Y,r,R,lit,tip=false) {
    const l=Math.hypot(X-x,Y-y)
    local(x,y,Math.atan2(Y-y,X-x),1,1,()=>{
      const color=stops(c.createLinearGradient(0,-r,0,r),lit?['#9285a5','#534d72','#332e52','#211d39','#17112a']:['#57466a','#332a4a','#211932','#171027','#130e22'])
      c.beginPath();c.arc(0,0,r,PI/2,PI*1.5);c.lineTo(l,-R);c.arc(l,0,R,-PI/2,PI/2);c.closePath();c.fillStyle=color;c.fill()
      let rng=seeded(12)
      for(let i=0;i<155;i++){
        const u=rng(),v=rng()>.5?-1:1,h=(r*(1-u)+R*u)*v
        c.beginPath();c.moveTo(u*l,h*.75);c.lineTo(u*l+2+rng()*5,h+v*4*rng());c.strokeStyle=lit?'#756f9868':'#3a2a4e85';c.lineWidth=.6;c.stroke()
      }
      if(tip){
        const b=l*.69
        stroke('M'+b+' '+(-R-1)+' q5 '+R+' 0 '+(R*2+2),stops(c.createLinearGradient(0,-R,0,R),'#ffdfa0 #e69a53 #87444a'.split(' ')),4)
      }
      oval(l,0,R+.4,R+.4,rad(l-3,-3,R*1.4,lit?'#504568':'#302644','#18132a'))
    })
  }
  function glass(x,y,size,open,dx,dy,small=false){
    local(x,y,0,size/35,size/35,()=>{
      if(!small)light(0,1,49,48,'#08051cff')
      if(open<.13){stroke('M-26 4 Q-2 18 26 3','#0d0a22',5.5);stroke('M-23 8 Q0 20 22 7','#97829c',1.2);return}
      local(0,0,0,1,open,()=>{
        oval(0,0,36.4,37.8,stops(c.createLinearGradient(0,-37,0,38),['#161226','#090719','#827191','#d2b7ae']))
        oval(0,0,34.7,36,rad(0,-11,49,'#100b21','#1a1222','#49252c','#ee9850'))
        oval(dx,dy-1,29.6,30.9,rad(dx,dy-4,36,'#040413','#080617','#100819','#1b1022'))
        oval(-2,-13,29,19,rad(-16,-29,42,'#b9d5ff69','#8e97da31','#bdbcff00'),-.23)
        stroke('M-22 20 Q-1 41 22 20','#ffcb8657',1.45)
        if(!small){
          oval(-12+dx*.35,-15+dy*.25,8.1,9.5,'#fffef4',.58)
          oval(-1+dx*.35,-22,3,3,'#fff4d4')
          oval(17+dx*.3,12,3.8,3.8,'#ffe8bd')
          oval(21,5,1.6,1.6,'#fff')
        }else oval(-9,-13,10,10,'#fff7d4')
      })
    })
  }
  function face(age,gx,gy,blink,hide,peek,wiggle,t){
    fur('head',0,0,96,81)
    // A windblown lock with a single honey-coloured fibre.
    let rng=seeded(718)
    for(let i=0;i<126;i++){
      const x=rng()*24-20,y=-71-rng()*6,z=rng()*12
      stroke('M'+x+' '+y+' Q'+(x-5+wiggle)+' '+(-87-z)+' '+(x+6+wiggle*1.7+z*.6)+' '+(-85-z-rng()*6),['#636289','#9290b0','#514e73','#807da1','#f6c685'][i%9>3?i%4:i%5],.25+rng()*.97)
    }
    local(gx*9,gy*6,0,1,1,()=>{
      for(const s of [-1,1]){
        glass(s*79,3,9,1-blink,gx,gy,true)
        light(s*64,34,22,12,'#fd916ea6')
        for(let i=0;i<3;i++)oval(s*(56+i*6),32+(i%2)*4,1.6,1.45,'#ffcb94')
        oval(22*s,-42-4*peek,6.8,3.5,'#f9c27e',s*.33)
        glass(39*s,3,34.7-age*.95,1-max(blink,hide*(s===-1?1:1-peek)),gx*3.8,gy*3.4)
      }
      // Three grains of pollen form Pip's crown.
      oval(0,-53,4.8,7.6,'#ffda92',.15)
      oval(-10,-49,2.4,4.5,'#e8a065',-.45);oval(10,-49,2.4,4.5,'#e8a065',.45)
      stroke('M-6 38 Q0 45 6 38','#100a20',3.3)
      for(let s of [-1,1]){
        const raised=hide*(s===1?1-peek*.91:1)
        let x=s*(18+14*raised+sin(t*3+s)*1.5),y=57-50*raised+cos(t*4+s)*1.8
        light(x,y+5,29,27,'#08041dc7')
        fur('paw',x,y,14+11*raised,17+11*raised,s*(.37+.18*raised))
      }
    })
  }
  function draw(ctx,{x=0,y=0,scale=1,days=30,t=0,poke=12,lookX,lookY,reach=0}={}){
    c=ctx
    let age=clamp(Math.log(1+days/3)/Math.log(11)),k=.53+.47*age
    const h=bump(.1,.33,.83,1.32,poke),peek=bump(.52,.77,1.05,1.28,poke)
    const pop=bump(0,.095,.11,.29,poke),up=bump(.95,1.28,1.35,1.8,poke)
    const settle=poke>.92?sin((poke-.92)*17)*exp(-4*(poke-.92)):0
    const tilt=sin(t*1.4)*.045+.09*sin(t*.8)+.19*peek-.14*up
    const bx=lookX??(.54*sin(t*1.24)+.18*sin(t*2.1)),by=lookY??(.31*cos(t*1.8))
    const breath=sin(t*2.7)*2+sin(t*1.4)
    const blink=max(bump(1.48,1.56,1.6,1.735,t%5.8),bump(4.4,4.465,4.5,4.63,t%7.2))
    const lift=pop*26-h*14+up*7+settle*6+breath
    local(x,y,0,scale*k,scale*k,()=>{
      light(0,-6,181,25,'#24132c80');light(0,-6,143,16,'#21122c85')
      const knees=[[110,-119,143,-40],[141,-99,169,-24],[137,-76,153,-6],[108,-58,106,4]]
      function legs(i){
        for(let s of [-1,1]){
          let [kx,ky,fx,fy]=knees[i],v=1-(1-age)*.16
          kx=(kx*v+3*sin(t*2+i)-h*7)*s;ky-=lift*.52
          fx*=s*v;fy+=-max(0,pop*13-i*3)
          if(i===3){
            let paw=s===1?max(reach,up):0
            fx+=s*(paw*47-h*32);fy-=paw*69+h*22;ky-=paw*13
          }
          light(fx,5+min(0,knees[i][3]),21,5,'#19112c88')
          limb(s*55,-76-lift*.55,kx,ky,13,11,i>1)
          limb(kx,ky,fx,fy,12.7,9.6,i>1,i>=2)
          light(kx,ky,16,16,i>1?'#8e81ab80':'#6e608954')
        }
      }
      legs(0);legs(1)
      const ax=39+age*18-bx*16,ay=-116-age*16-lift*.66+sin(t*2.7+1)*2
      local(ax,ay,-.1,1,1,()=>{
        const R=63+age*31
        fur('body',0,0,R,R*.92)
        for(let j=0;j<3;j++)oval(R*(.21+j*.2),R*(-.75+j*.13),R*.064,R*.081,rad(R*(.17+j*.2),R*(-.79+j*.13),R*.14,'#ffe6aa','#fabd68','#a55a4b'),.6)
      })
      legs(2);legs(3)
      const headScale=1-.042*(1-age)
      local(bx*11-7,-92-lift,tilt,headScale*(1+.045*h),headScale*(1-.07*h),()=>face(age,bx,by,blink,h,peek,settle*9+sin(t*3)*1.7,t))
    })
  }
  return {draw,seeded}
})()

