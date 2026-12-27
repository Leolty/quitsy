const {chromium}=require('playwright'), fs=require('node:fs')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try{
  const p=await browser.newPage()
  await p.setContent('<canvas width="1024" height="1024"></canvas>')
  await p.addScriptTag({path:'Assets/pip.js'})
  const icon=await p.evaluate(()=>{
   const canvas=document.querySelector('canvas'), c=canvas.getContext('2d')
   c.shadowColor='#34172545';c.shadowBlur=24;c.shadowOffsetY=14
   c.beginPath();c.roundRect(98,98,828,828,192)
   let g=c.createLinearGradient(0,98,0,926)
   for(let [offset,v] of [[0,'#201936'],[.24,'#645eaa'],[.52,'#eda49e'],[.782,'#ffe6a7'],[.784,'#c56438'],[.83,'#ae492c'],[.84,'#ffc579'],[1,'#94422e']])g.addColorStop(offset,v)
   c.fillStyle=g;c.fill();c.shadowColor='transparent';c.clip()
   c.fillStyle='#fff0c9';c.beginPath();c.arc(512,615,341,0,7);c.fill()
   const r=Pip.seeded(99)
   for(let i=0;i<120;i++){c.fillStyle='#fff6d57b';c.beginPath();c.arc(96+r()*828,90+r()*500,r()*4,0,7);c.fill()}
   Pip.draw(c,{x:522,y:755,scale:2.49,days:12,t:4.79,lookX:0,lookY:-.25})
   return canvas.toDataURL().split(',')[1]
  })
  fs.writeFileSync('work/icon.png',Buffer.from(icon,'base64'))
 }finally{await browser.close()}
})()
