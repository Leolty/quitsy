// Deterministic, fictional observations. Only the app artwork comes from the Mac.
const {chromium}=require('playwright')
const {pathToFileURL}=require('node:url')
const fs=require('node:fs'),path=require('node:path')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try{
  const page=await browser.newPage({viewport:{width:580,height:680},deviceScaleFactor:2})
  page.on('pageerror',err=>{console.error(err);process.exitCode=1})
  const names=['Safari','Terminal','Notes','Slack','Music','Mail','Messages','Photos','Preview','Calculator']
  const icons=names.map(n=>'data:image/png;base64,'+fs.readFileSync('work/icons/'+n+'.png').toString('base64'))
  await page.goto(pathToFileURL(path.resolve('Assets/index.html')).href)
  await page.evaluate(({names,icons})=>{
   const hours=[769,769,195,768,52,768,767,123,765,323],mins=[0,3,18,42,86,216,580,1640,5170,16402]
   const apps=names.map((name,i)=>({id:i+1,name,icon:icons[i],age:hours[i]*3600-i*64,away:mins[i]*60,min:0,front:i===0}))
   receive({days:12.17,apps:apps.map(a=>({...a,age:Math.min(a.age,1036790-a.id*1770)}))},0)
   switchView('ram')
   const gb=[2.87,0.23,0.47,1.42,0.81,1.02,0.52,0.93,1.56,0.085]
   const cpu=[3,42,1,7,4,1.3,0.2,9.4,2,0.01]
   const rng=Pip.seeded(4)
   for(let j=0;j<22;j++)readings({memory:32000000000,cores:10,readings:apps.map((a,i)=>({id:a.id,ram:gb[i]*1e9,cpu:cpu[i]*(.3+rng()*2.4)*(j%8===4?2:1),processes:[12,3,1,10,1,2,1,3,1,1][i]}))})
  },{names,icons})
  const shot=async name=>{await page.waitForTimeout(450);await page.screenshot({path:'previews/'+name+'.png',animations:'disabled'})}
  await shot('Memory')
  await page.evaluate(()=>switchView('cpu'))
  await shot('CPU')
  await page.evaluate(()=>{switchView('disk');diskResult({label:'Projects',total:28500000000,free:158600000000,skipped:2,counted:2718,entries:['Film studies','Photo archive','Paper drafts','Exports','The Attic'].map((name,i)=>({name,id:i+1,folder:true,bytes:[16.3,7.42,2.6,1.95,.23][i]*1e9}))})})
  await shot('Storage')
  await page.evaluate(()=>{switchView('apps');dress();previewOutfit=1;previewAge=2;wardrobeButtons()})
  await page.waitForTimeout(1900)
  await shot('Wardrobe')
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
