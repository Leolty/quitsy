// No native calls. The icons and times in this test are entirely synthetic.
const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
const path=require('node:path')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try{
  const page=await browser.newPage({viewport:{width:560,height:592},deviceScaleFactor:2})
  const errors=[]
  page.on('pageerror',err=>errors.push(err.message))
  await page.addInitScript(()=>{
    window.messages=[]
    window.webkit={messageHandlers:{attic:{postMessage:data=>window.messages.push(data)}}}
  })
  await page.goto(pathToFileURL(path.resolve('Assets/index.html')).href)
  const icons=['Safari','Terminal','Notes','Slack','Music','Mail','Messages','Photos','Preview','Calculator']
  await page.evaluate(names=>{
    window.fixtures=Array.from({length:40},(_,i)=>({
      name:names[i%10],id:i+1,age:330000-i,front:i===0,min:i===0?0:20,away:i===0?0:null
    }))
    receive({days:4,apps:fixtures.slice(0,5)})
  },icons)
  assert.equal(await page.locator('.row').count(),1)
  assert.equal(await page.locator('.app .muted').count(),4)
  assert.match(await page.locator('.app').first().getAttribute('title'),/Opened/)
  assert.equal(await page.locator('.charm svg').count(),0)
  await page.locator('#pip').click()
  assert.equal(await page.locator('.picked').getAttribute('data-id'),'2')
  await page.evaluate(()=>{clearPick();fixtures.forEach((item,i)=>{if(i>0)item.min=900});receive({days:4,apps:fixtures})})
  assert.equal(await page.locator('.app').count(),40)
  assert.equal(await page.locator('.row').count(),8)
  assert.equal(await page.locator('.charm svg').count(),39)
  await page.evaluate(()=>{fixtures.forEach((a,i)=>a.away=i*80);fixtures[39].away=120000;fixtures[3].age=null;receive({days:4,apps:fixtures})})
  await page.locator('#pip').click()
  assert.equal(await page.locator('.picked').getAttribute('data-id'),'40')
  await page.waitForTimeout(1520)
  assert.ok(await page.locator('#tug').isVisible())
  assert.ok(await page.locator('#rack').evaluate(e=>e.scrollTop>100))
  for(const [mode,id] of [['Away longest','40'],['Recent first','1'],['Longest open','1'],['Name','10']]){
    await page.evaluate(mode=>reorder(mode),mode)
    assert.equal(await page.locator('.app').first().getAttribute('data-id'),id)
  }
  await page.locator('.app').first().click()
  await page.locator('.app').first().click({button:'right'})
  await page.keyboard.press('Escape')
  assert.deepEqual(await page.evaluate(()=>messages.map(m=>m.action)),['ready','visit','actions','hide'])
  await page.evaluate(()=>{sleep();receive({days:.23,apps:[]})})
  assert.equal(await page.locator('.app').count(),0)
  await page.evaluate(()=>{sleep();receive({days:.24,apps:[fixtures[0]]})})
  assert.equal(await page.locator('.app').count(),1)
  assert.equal(await page.evaluate(()=>document.body.scrollWidth),560)
  await page.evaluate(()=>{document.getElementById('guide').showModal()})
  await page.getByText('Got it').click()
  assert.equal(await page.locator('dialog').isVisible(),false)
  assert.deepEqual(errors,[])
  console.log('Scene tests passed. 0, 1, 5 and 40 apps, first minute, 15 min, sorting, poke, scroll, commands and guide.')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
