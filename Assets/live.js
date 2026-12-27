// The bridge exchanges simple snapshots and opaque session IDs. All rendering stays local.
const nativeCommand=(action,id=0)=>window.webkit?.messageHandlers?.attic?.postMessage({action,id})
let items=[],order='Recent first',days=0,shown=false,reduced=false
let lastSnapshot=0,petStart=-100,swipes=0,priorX=0,swipeDir=0,swipedAt=-1000
let target=null,focusId=null,anchorX=0,anchorY=0,turn=0,look=0,lookY=0,lastPoke=-100,frame=0,started=0,previous=-1
let pickedUntil=0,chosen=0,movedAt=-5000
const images=new Map()
const hint='Poke Pip to find a forgotten app'
const line=document.createElementNS('http://www.w3.org/2000/svg','svg')
line.id='tug';line.innerHTML='<path fill="none" stroke="#ffc574" stroke-width="3" opacity=".17"/><path fill="none" stroke="#ffe0a5" stroke-width="1.1"/><circle r="3" fill="#fff1c1"/>'
document.body.append(line)

function sortItems(arr){
 const byName=(a,b)=>a.name.localeCompare(b.name)||a.id-b.id
 const byAge=(a,b)=>(b.age??-1)-(a.age??-1)||byName(a,b)
 const recent=(a,b)=>Number(b.front)-Number(a.front)||Number(a.away===null)-Number(b.away===null)||
   (a.away??0)-(b.away??0)||byAge(a,b)
 const forgotten=(a,b)=>Number(a.front)-Number(b.front)||(b.away??b.min)-(a.away??a.min)||byAge(a,b)
 return [...arr].sort({'Recent first':recent,'Longest open':byAge,'Away longest':forgotten,'Name':byName}[order])
}
function tile(id){return $('rack').querySelector('[data-id="'+id+'"]')}
function appOf(id){return items.find(a=>a.id===id)}
function detail(a){
 if(!a)return hint
 const last=a.front?'in front now':a.away!==null?'last in front '+span(a.away,true)+' ago':
   a.min>=60?'not in front for at least '+span(a.min):'last focus unknown'
 return a.name+'  ·  '+(a.age===null?'launch time unknown':'open '+span(a.age,true))+'  ·  '+last
}
const precise=new Intl.DateTimeFormat(undefined,{month:'short',day:'numeric',hour:'numeric',minute:'2-digit',second:'2-digit'})
function stamp(a){
 const now=lastSnapshot,book=[]
 if(a.age!=null)book.push('Opened '+precise.format(now-1000*a.age))
 if(!a.front&&a.away!=null)book.push('Last in front '+precise.format(now-1000*a.away))
 return book.length?book.join('  ·  '):detail(a)
}
function inform(){
 if(mode!=='apps'){if(mode!=='disk'||!folder)$('note').textContent=modeHint();return}
 const a=appOf(target)
 $('note').textContent=a?(chosen===a.id&&pickedUntil>performance.now()?pickText(a):detail(a)):
   focusId?detail(appOf(focusId)):hint
}
function pickText(a){
 if(a.away===null&&a.min<60)return 'Long stay! '+a.name+' has been open '+span(a.age,true)+'.'
 if(a.away===null)return a.name+' hasn’t been in front for at least '+span(a.min)+'.'
 return a.name+' was last in front '+span(a.away,true)+' ago.'
}
function clearPick(){
 tile(chosen)?.classList.remove('picked')
 chosen=0;target=null;pickedUntil=0;line.style.display='none';inform()
}
function setTarget(id){
 target=id
 if(!id){line.style.display='none';inform();return}
 const el=tile(id)
 if(!el){clearPick();return}
 const b=el.querySelector('.charm').getBoundingClientRect()
 anchorX=b.x+b.width/2;anchorY=b.y+4
 line.style.display='block'
 inform()
}
function updateList(resetScroll=false){
 const rack=$('rack'),pos=rack.scrollTop
 const old=Number(document.activeElement?.dataset.id)
 drawApps(sortItems(items),days)
 if(items.length===0){
   let note=document.createElement('p');note.textContent='Pip is waiting for your first app.';rack.append(note)
 }
 for(const a of items){
   const el=tile(a.id)
   el.setAttribute('aria-label',detail(a));el.title=stamp(a)
   el.onmouseenter=()=>{if(!chosen)setTarget(a.id)}
   el.onmouseleave=()=>{if(!chosen&&target===a.id)setTarget(null)}
   el.onfocus=()=>{focusId=a.id;inform()}
   el.onblur=()=>{focusId=null;inform()}
   el.onclick=()=>nativeCommand('visit',a.id)
   el.oncontextmenu=e=>{e.preventDefault();nativeCommand('actions',a.id)}
 }
 rack.scrollTop=resetScroll?0:pos
 if(old)tile(old)?.focus({preventScroll:true})
 if(chosen)tile(chosen)?.classList.add('picked')
 if(target)setTarget(target)
}
function receive(data,style){
 if(Number.isInteger(style)&&style>=0&&style<=2)outfit=style
 lastSnapshot=Date.now()
 days=data.days??null;reduced=data.reduce||window.matchMedia('(prefers-reduced-motion: reduce)').matches
 items=data.apps.map(a=>{
   if(a.icon)images.set(a.id,a.icon)
   return {...a,icon:images.get(a.id)||blankIcon,age:a.age??null,away:a.away??null,min:a.min||0}
 })
 for(const id of images.keys())if(!appOf(id))images.delete(id)
 updateList(!shown)
 if(mode==='cpu'||mode==='ram')renderMetrics()
 if(!shown){
   document.body.classList.remove('rest');shown=true;petStart=-100;resumeTools();started=performance.now();previous=-1;lastPoke=-100
   paint({days:days??0,t:0})
   frame=requestAnimationFrame(animate)
 }
}
const blankIcon='data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><rect x="10" y="10" width="80" height="80" rx="18" fill="#665263"/><text x="40" y="64" font-size="42" fill="white">?</text></svg>')
function sleep(){
 document.body.classList.add('rest');idleTools();$('guide').close();shown=false;cancelAnimationFrame(frame);clearPick()
 turn=0;look=0;lookY=0;focusId=null;document.activeElement?.blur()
}
function reorder(name){
 order=name;$('order').firstElementChild.textContent=name;clearPick();updateList(true)
}
function poke(){
 clearPick()
 petStart=-100;lastPoke=(performance.now()-started)/1000
 if(mode==="cpu"||mode==="ram"){pointToLeader();return}
 if(mode==="disk"){if(folder?.entries?.length){$("files").scrollTop=0;$("note").textContent=folder.entries[0].name+"  ·  "+size(folder.entries[0].bytes)}return}
 const others=items.filter(a=>!a.front)
 const candidates=others.filter(a=>a.away!==null||a.min>=60)
 const pool=candidates.length?candidates:others.filter(a=>a.age!==null)
 if(!pool.length){$('note').textContent='Everyone’s here!';return}
 const score=a=>candidates.length?(a.away??a.min):a.age
 const a=pool.sort((a,b)=>score(b)-score(a)||(b.age??0)-(a.age??0))[0]
 chosen=a.id;pickedUntil=performance.now()+5500
 const el=tile(chosen)
 const rack=$('rack'),rect=rack.getBoundingClientRect(),pos=el.getBoundingClientRect()
 if(pos.top<rect.top||pos.bottom>rect.bottom)rack.scrollTop+=pos.top-rect.top
 el.classList.add('picked');setTarget(chosen)
}
function animate(now){
 if(!shown)return
 frame=requestAnimationFrame(animate)
 const active=$("wardrobe").open||now-movedAt<750||(now-started)/1000-petStart<1.6||(now-started)/1000-lastPoke<2.5
 if(previous!==-1&&now-previous<(reduced?210:active?14:30))return
 previous=now
 if($('wardrobe').open){renderMirror(now);return}
 if(chosen&&now>=pickedUntil)clearPick()
 const t=(now-started)/1000,elapsed=t-lastPoke
 const tugs=mode==="apps"&&target&&(!chosen||elapsed>.98||reduced)
 const side=anchorX<290?-1:1
 const x=tugs?(anchorX-290)/275:turn,y=tugs ? .8 : lookTargetY
 look+=.21*(x-look);lookY+=.21*(y-lookY)
 const pull=tugs?Math.min(1,Math.max(0,lookY*1.23)):0
 if(reduced&&stage.canvas.dataset.resting&&!tugs){line.style.opacity='0';return}
 const hands=paint({days:days??0,t:reduced?0:t,poke:reduced?12:elapsed,pet:reduced?12:t-petStart,
  lookX:reduced?0:look+.13*Math.sin(t*1.42),lookY:reduced?0:lookY+.09*Math.sin(t*2.2),reach:reduced?0:pull*.7*side})
 if(reduced)stage.canvas.dataset.resting='yes'
 else delete stage.canvas.dataset.resting
 if(tugs){
   const paw=hands[side],box=stage.canvas.getBoundingClientRect()
   const sx=box.left+paw.x*box.width,sy=box.top+paw.y*box.height
   const bend=reduced?0:Math.sin(t*6)*4
   const top=$('rack').getBoundingClientRect().top
   const charm=tile(target)?.querySelector('.charm').getBoundingClientRect()
   if(charm){anchorX=charm.x+charm.width/2;anchorY=charm.y+6}
   // Follow the real tip of the foreleg and thread between icons in the upper row.
   const gap=anchorX-side*55+bend
   const d=anchorY-top<145
     ?'M'+sx+' '+sy+' Q'+(sx+bend)+' '+(sy+66)+' '+anchorX+' '+anchorY
     :'M'+sx+' '+sy+' C'+sx+' '+(sy+57)+' '+gap+' '+(top-49)+' '+gap+' '+(top+15)+' L'+gap+' '+(anchorY-40)+' Q'+gap+' '+(anchorY-25)+' '+anchorX+' '+anchorY
   const [glow,thread,dot]=line.children
   for(const path of [glow,thread])path.setAttribute('d',d)
   const f=chosen&&!reduced?Math.min(1,Math.max(0,(elapsed-1)*1.45)):1
   const dew=thread.getPointAtLength(thread.getTotalLength()*f)
   dot.setAttribute('cx',dew.x);dot.setAttribute('cy',dew.y)
   line.style.opacity=String(.65+pull*.35)
 }else line.style.opacity='0'
}
let lookTargetY=0
document.onmousemove=e=>{movedAt=performance.now();turn=Math.max(-1,Math.min(1,(e.clientX-290)/200));lookTargetY=Math.max(-1,Math.min(1,(e.clientY-112)/120))}
document.onmouseleave=()=>{turn=lookTargetY=0;if(!chosen&&mode==='apps')setTarget(null)}
$('rack').onscroll=()=>{
 if(!target)return
 const b=tile(target)?.querySelector('.charm').getBoundingClientRect()
 if(!b||b.y<$("rack").getBoundingClientRect().top-6||b.y>innerHeight-47)clearPick()
 else{anchorX=b.x+b.width/2;anchorY=b.y+4}
}
$('pip').onclick=poke
$('order').onclick=()=>nativeCommand('sort')
$('options').onclick=()=>nativeCommand('menu')
document.addEventListener('keydown',e=>{
 if($('guide').open||$('wardrobe').open)return
 if(e.key==='Escape')nativeCommand('hide')
 const t=e.target.closest('.app')
 if(!t)return
 const choices=[...$('rack').querySelectorAll('.app')],i=choices.indexOf(t)
 let d={ArrowDown:5,ArrowUp:-5,ArrowLeft:-1,ArrowRight:1}[e.key]
 if(d){e.preventDefault();choices[i+d]?.focus()}
 if(e.key==='F10'&&e.shiftKey){e.preventDefault();nativeCommand('actions',Number(t.dataset.id))}
})
function notice(text){$('note').textContent=text}
$('pip').addEventListener('pointermove',e=>{
 if(reduced||!shown)return
 const x=e.clientX-290,y=e.clientY
 if(Math.abs(x)>85||y<32||y>158)return
 const dx=x-priorX
 if(Math.abs(dx)<5)return
 priorX=x
 const now=performance.now()
 if(now-swipedAt>450)swipes=0
 if(Math.sign(dx)!==swipeDir){swipes++;swipeDir=Math.sign(dx)}
 swipedAt=now
 const t=(now-started)/1000
 if(swipes>=4&&t-petStart>1.6&&t-lastPoke>1.55){
   petStart=t;swipes=0
 }
})
Pip.warm().then(()=>nativeCommand('ready'))
