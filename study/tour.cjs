// Stage a deterministic tour of the shipped scene. No real activity data.
const {chromium}=require('playwright')
const {pathToFileURL}=require('node:url')
const fs=require('node:fs'),path=require('node:path')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try {
  const p=await browser.newPage({viewport:{width:580,height:680},deviceScaleFactor:1})
  p.on('pageerror',e=>{console.error(e);process.exitCode=1})
  const names=['Safari','Terminal','Notes','Slack','Music','Mail','Messages','Photos','Preview','Calculator']
  const icons=names.map(n=>'data:image/png;base64,'+fs.readFileSync('work/icons/'+n+'.png').toString('base64'))
  fs.mkdirSync('work/tour',{recursive:true})
  await p.clock.install({time:new Date('2026-05-06T12:00:00Z')})
  await p.clock.pauseAt(new Date('2026-05-06T12:00:01Z'))
  await p.goto(pathToFileURL(path.resolve('Assets/index.html')).href)
  await p.evaluate(({icons,names})=>{
    const hours=[769,769,195,768,52,768,767,123,765,323],mins=[0,3,18,42,86,216,580,1640,5170,16402]
    const apps=names.map((name,i)=>({id:i+1,name,icon:icons[i],age:hours[i]*3600-i*64,away:mins[i]*60,min:0,front:i===0}))
    receive({days:32.15,apps},0)
    const hand=document.createElement('div');hand.id='hand'
    hand.style='position:fixed;width:24px;height:28px;pointer-events:none;z-index:100;filter:drop-shadow(0 2px 3px #1e0d2f88)'
    hand.innerHTML='<svg viewBox="0 0 24 28"><path d="M2 2L3 23L8 17L13 26L17 24L12 15L21 15Z" fill="#191729" stroke="white" stroke-width="1.6" stroke-linejoin="round"/></svg>'
    document.body.append(hand)
    window.place=(x,y,down)=>{hand.style.left=x+'px';hand.style.top=y+'px';hand.style.transform=down?'scale(.83)':'none'}
    window.group=()=>{
     const gb=[2.87,0.23,0.47,1.42,0.81,1.02,0.52,0.93,1.56,0.085]
     readings({memory:32000000000,cores:10,readings:apps.map((a,i)=>({id:a.id,ram:gb[i]*1e9,cpu:i,processes:[12,3,1,10,1,2,1,3,1,1][i]}))})
    }
  },{names,icons})
  const keys=[[0,580,100],[14,285,84],[18,285,84],[27,396,58],[57,415,57],[69,219,239],[78,219,239],[89,512,286],[99,512,286],[107,524,261],[128,524,261],[140,85,235],[150,85,235],[162,595,150]]
  const clicks=[17,74,94,147]
  for(let i=0;i<162;i++){
    let k=keys.findIndex(v=>v[0]>i),a=keys[k-1],b=keys[k],t=(i-a[0])/(b[0]-a[0]);t=t*t*(3-2*t)
    const x=a[1]+t*(b[1]-a[1]),y=a[2]+t*(b[2]-a[2])
    await p.mouse.move(x,y)
    await p.evaluate(([x,y,d])=>place(x,y,d),[x,y,clicks.some(n=>Math.abs(i-n)<2)])
    if(clicks.includes(i))await p.mouse.click(x,y)
    if(i===74)await p.evaluate(()=>group())
    await p.clock.runFor(56)
    await p.screenshot({path:'work/tour/'+String(i).padStart(3,'0')+'.png'})
  }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
