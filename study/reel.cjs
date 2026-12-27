// A short cast reel using the exact same rig and time functions as the Mac app.
const {chromium}=require('playwright')
const fs=require('node:fs')
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROME})
  try{
    const page=await browser.newPage()
    await page.addScriptTag({path:'Assets/pip.js'})
    await page.evaluate(async()=>{
      // Repaint directly from the fibre seed for a portable recording.
      const canvas=document.createElement('canvas'),ctx=canvas.getContext('2d')
      canvas.width=842;canvas.height=248
      const stars=Pip.seeded(239)
      const dots=Array.from({length:74},()=>[842*stars(),175*stars(),stars()*1.5+.25])
      window.cast=(frame)=>{
        const t=frame/20,turn=t*Math.PI/3
        let night=ctx.createLinearGradient(0,0,0,248)
        night.addColorStop(0,'#1d1932');night.addColorStop(.84,'#634059');night.addColorStop(.842,'#bc7153');night.addColorStop(.93,'#e89660');night.addColorStop(.94,'#84412f');night.addColorStop(1,'#442338')
        ctx.fillStyle=night;ctx.fillRect(0,0,842,248)
        for(let [x,y,r] of dots){
          ctx.beginPath();ctx.arc(x,y,r,0,7);ctx.fillStyle='rgba(252,213,146,'+(.44+.33*Math.sin(x+turn))+')';ctx.fill()
        }
        for(let x of [142,421,700]){
          const light=ctx.createRadialGradient(x,150,0,x,150,175)
          light.addColorStop(0,'#ffb47569');light.addColorStop(1,'#ffb47500')
          ctx.fillStyle=light;ctx.fillRect(x-175,0,350,221)
        }
        // Draw a staggered double take, a cuddle, and the elder fixing its glasses.
        const common={y:217,scale:.81}
        Pip.draw(ctx,{...common,x:150,t,coat:1,days:.02,lookX:.58+.3*Math.cos(turn*2),poke:t<.42?12:t-.42})
        Pip.draw(ctx,{...common,x:405,t:t+1.88,coat:0,days:10,lookX:-.76*Math.sin(turn),pet:t<2.23?12:t-2.23})
        Pip.draw(ctx,{...common,x:693,t:t+4.15,coat:2,days:40,lookX:-.56*Math.cos(turn*2),poke:t<3.86?12:t-3.86})
        return canvas.toDataURL().split(',')[1]
      }
    })
    fs.mkdirSync('work/reel',{recursive:true})
    for(let i=0;i<120;i++){
      const data=await page.evaluate(n=>cast(n),i)
      fs.writeFileSync('work/reel/'+String(i).padStart(3,'0')+'.png',Buffer.from(data,'base64'))
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
