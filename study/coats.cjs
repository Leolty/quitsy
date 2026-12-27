// Execute the production fibre painter once per coat. Only the base materials are cached.
const {chromium}=require('playwright')
const fs=require('node:fs')
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME})
 try{
   const p=await browser.newPage()
   await p.setContent('<canvas width="360" height="250"></canvas>')
   const source=fs.readFileSync('Assets/pip.js','utf8')
   await p.addScriptTag({content:source.replace('return {draw,seeded,warm}','return {draw,seeded,warm,cache}')})
   const tiles=await p.evaluate(()=>{
     const c=document.querySelector('canvas').getContext('2d')
     for(let coat=0;coat<3;coat++)Pip.draw(c,{coat})
     return Array.from(Pip.cache.entries(),([key,image])=>[key,image.toDataURL().split(',')[1]])
   })
   if(tiles.length!==10)throw Error('Wrong number of materials')
   fs.mkdirSync('Assets/Coats',{recursive:true})
   for(const [key,bytes] of tiles)fs.writeFileSync('Assets/Coats/'+key+'.png',Buffer.from(bytes,'base64'))
 }finally{await browser.close()}
})()
