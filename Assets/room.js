// Static scenery, painted once at the resolution of the display.
function loft(el){
 const c=el.getContext('2d'),r=Pip.seeded(165)
 c.scale(2,2)
 function grad(a,b,...colors){let g=c.createLinearGradient(0,a,0,b);colors.forEach((s,i)=>g.addColorStop(i/(colors.length-1),s));return g}
 function rect(x,y,w,h,s){c.fillStyle=s;c.fillRect(x,y,w,h)}
 function dot(x,y,r,s){c.fillStyle=s;c.beginPath();c.arc(x,y,r,0,7);c.fill()}
 function line(d,w,s){c.strokeStyle=s;c.lineWidth=w;c.stroke(new Path2D(d))}
 function poly(d,s){c.fillStyle=s;c.fill(new Path2D(d))}
 function glow(x,y,sz,color){const g=c.createRadialGradient(x,y,0,x,y,sz);g.addColorStop(0,color);g.addColorStop(1,'transparent');dot(x,y,sz,g)}
 rect(0,0,560,202,grad(0,178,'#211833','#352644','#634050'))
 for(let i=-1;i<16;i++) {
  let x=i*39+6
  rect(x,0,38,173,i%2?'#f6a06007':'#170e1922')
  for(let j=0;j<26;j++){
   const u=x+r()*37
   line('M'+u+' 0q'+(4*r()-2)+' 94 0 180',.4+r(),r()>.5?'#ffa36606':'#110c1a14')
  }
 }
 for(let i of [0,1]){
   c.save();if(i){c.translate(560,0);c.scale(-1,1)}
   c.translate(-20,96);c.rotate(-.48)
   rect(0,-105,314,110,'#241b36')
   rect(0,0,315,25,'#140d1a55');rect(0,-14,314,23,grad(-14,9,'#49303a','#382232','#241420'))
   rect(0,7,314,1,'#a9674870');rect(0,-12,314,1,'#edab6c34')
   c.restore()
 }
 glow(280,122,250,'#fea85f9a')
 const cx=280,cy=101
 for(const [radius,color] of [[105,'#402124'],[101,'#d1814e'],[99,'#6c3430'],[92,'#341929'],[89,'#ffc784']])dot(cx,cy,radius,color)
 c.save();c.beginPath();c.arc(cx,cy,88,0,7);c.clip()
 rect(186,0,191,190,grad(10,140,'#342f76','#8c6ebe','#f6959e','#ffda8b','#fff3c7'))
 for(let i=0;i<58;i++){let x=181+192*r(),y=13+73*r();dot(x,y,.25+r()*.75,'#fff9d9bd')}
 glow(321,43,32,'#ffcf7e91');dot(321,43,11,'#fff1c5');dot(325,39,10,'#9d76af')
 for(let i=0;i<11;i++){let x=168+r()*197,y=r()*53+49;rect(x,y,r()*47,.7+r()*1.1,'#fff1b84c')}
 for(let j=0;j<3;j++){
   let d='M170 170'
   for(let x=170;x<410;x+=8)d+='L'+x+' '+(111+j*13+sinus(x*.048+j)*7-r()*12)
   poly(d+'L410 190Z',['#dd796e','#a35059','#643247'][j])
 }
 function sinus(a){return Math.sin(a)}
 rect(276,0,8,180,'#633234');rect(277,0,1,180,'#b77551')
 rect(180,90,200,7,'#753d39');rect(180,90,200,1,'#ffcc7e')
 c.restore()
 glow(277,136,127,'#fe9f4747')
 for(let i=0;i<90;i++){
   const x=r()*560,y=r()*171,sz=.23+r()**3*1.18
   dot(x,y,sz,'#ffe2a663');if(sz>1.18)glow(x,y,7,'#ffcc6c55')
 }
 // Strings of warm glass lamps and a few leaves in the eaves.
 function sprig(x,y,angle,l){
    c.save();c.translate(x,y);c.rotate(angle);c.scale(l,l)
    poly('M0 0 Q-15 0 -14 19 Q1 16 0 0',grad(0,19,'#699f91','#346772','#244456'))
    line('M-1 1L-12 16',.6,'#b1e3a95e');c.restore()
 }
 for(const side of [1,-1]){
    c.save()
    if(side===-1){c.translate(560,0);c.scale(-1,1)}
    for(let k=0;k<3;k++){
      let h=[96,63,41][k]
      const x=k*20+4
      line('M'+x+' 0 q-10 '+(h*.5)+' 1 '+h,1.5,'#4c6860')
      for(let j=0;j<Math.floor(h/12);j++){
        sprig(x-1+3*sinus(j),j*12,j%2?-.93:.16,.54+.34*r())
      }
    }
    line('M0 4 Q86 97 193 10',1.1,'#a47367')
    for(let i=0;i<9;i++){
      const u=.04+.112*i,x=172*u+21*u*u,y=4+186*u-180*u*u
      line('M'+x+' '+y+'v6',1,'#fcbc77')
      glow(x,y+7,17,'#ff8b37a9');glow(x,y+7,7,'#ffd45aca')
      dot(x,y+7,2.4+r(),'#fff5be')
    }
    c.restore()
 }
 // The sill catches the last warm light.
 rect(0,163,560,23,grad(163,186,'#cb8250','#ffbd70','#a45834'))
 const amber=c.createRadialGradient(280,169,0,280,169,320)
 amber.addColorStop(0,'#ffc3707d');amber.addColorStop(1,'#351525c9');rect(0,163,560,24,amber)
 rect(0,185,560,17,grad(185,202,'#db8754','#844135','#412331','#271a28'))
 rect(0,187,560,1,'#40182499')
 for(let i=0;i<105;i++){
   let x=r()*590-40,y=164+r()*34
   rect(x,y,10+r()*106,r()*.8,r()>.42?'#45132038':'#ffefaa31')
 }
 for(let i=0;i<20000;i++){
  let x=r()*560,y=r()*198
  rect(x,y,.7,.7,r()>.5?'#fff0c514':'#1208201f')
 }
}

