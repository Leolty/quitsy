const {chromium}=require("playwright"), fs=require('node:fs'),path=require('node:path')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try{
 const p=await browser.newPage({viewport:{width:580,height:680},deviceScaleFactor:2})
 p.on('pageerror',e=>{console.error(e);process.exitCode=1})
 p.on('console',msg=>{if(msg.type()==='error')console.error(msg.text())})
 const file=name=>pathToFileURL(path.resolve(name)).href
 const mode=process.argv[2]
 if(mode==='cast'||mode==='gif'){
  await p.setContent('<canvas style="display:block"></canvas><style>body{margin:0}</style>')
  await p.addScriptTag({path:'Assets/pip.js'})
  await p.evaluate(()=>{
    const c=document.querySelector('canvas'),g=c.getContext('2d')
    window.paint=(t,poke,mode)=>{
      let still=mode==='cast'
      c.width=still?1280:480;c.height=still?960:354
      const bg=g.createLinearGradient(0,0,0,c.height);bg.addColorStop(0,'#fff8ed');bg.addColorStop(1,'#efdcc6');g.fillStyle=bg;g.fillRect(0,0,c.width,c.height)
      if(still){
        let days=[0,3,12,31],xs=[150,455,776,1104]
        for(let coat=0;coat<3;coat++)for(const [i,d] of days.entries()){
          Pip.draw(g,{x:xs[i],y:244+coat*312,coat,scale:.95,days:d,t:[2,3.1,4.7,5.25][i],lookX:[.35,.85,-.8,-.26][i],reach:i===2?.6:0})
          g.fillStyle='#493454';g.textAlign='center';g.font='600 17px system-ui'
          g.fillText(['Apricot','Blueberry','Cocoa'][coat]+'   ·   '+['First day','3 days','12 days','30+ days'][i],xs[i],290+coat*312)
        }
      }else{
       Pip.draw(g,{x:240,y:294,scale:1.08,days:12,t,poke})
       if(poke>-.5&&poke<.28){
        const u=Math.min(1,Math.max(0,poke<0?(poke+.5)*2:1-poke/.28))
        g.save();g.translate(244+(1-u)*74,111-(1-u)*180);g.rotate(-.1);g.scale(1,-1)
        const pointer=new Path2D('M0 0 L1 29 L8 22 L13 33 L19 30 L14 20 L24 20 Z')
        g.lineJoin='round';g.lineWidth=3;g.strokeStyle='white';g.stroke(pointer);g.fillStyle='#282438';g.fill(pointer);g.restore()
       }
      }
      return c.toDataURL().split(',')[1]
    }
  })
  for(let i=0;i<(mode==='cast'?1:144);i++){
   let t=i/24
   const png=await p.evaluate(({t,mode})=>paint(t,t<2.5?10:t-3,mode),{t,mode})
   fs.writeFileSync(mode==='cast'?'previews/Growth.png':'work/frames/'+String(i).padStart(3,'0')+'.png',Buffer.from(png,'base64'))
  }
 }else{
   await p.goto(file('study/'+mode+'.html'))
   await p.waitForTimeout(900)
   await p.screenshot({path:'work/'+mode+'.png',fullPage:true})
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
