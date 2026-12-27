// The top level views share one Pip. Sampling stops outside Memory and CPU.
let mode='apps',outfit=0,previewOutfit=0,previewAge=0,dressPoke=-10,mirrorStart=0
let stats=new Map(),histories=new Map(),metrics=null,waiting=false,folder=null,diskPending=false
let holdOrder=false,leaderUntil=0,onlyAway=false
$('onlyAway').onclick=()=>{
 onlyAway=!onlyAway
 $('onlyAway').setAttribute('aria-pressed',String(onlyAway))
 $('rank').replaceChildren();leaderUntil=0;renderMetrics()
 $('note').textContent=modeHint()
}
const choices=['Apricot','Blueberry','Cocoa']
const dayChoice=[.1,3,12,35]
const names=['Sprout','Bud','Bloom','Elder']
function element(tag,cls,label){
 const el=document.createElement(tag);if(cls)el.className=cls
 if(label!=null)el.textContent=label
 return el
}
function key(label,fn,cls='action'){
 const el=element('button',cls,label)
 el.type='button';el.onclick=fn
 return el
}
function size(n){
 if(n==null)return 'Unavailable'
 const units=['B','KB','MB','GB','TB','PB']
 let i=0
 while(n>=1000&&i<units.length-1){n/=1000;i++}
 return (i>0&&n<10?n.toFixed(2):i>0&&n<100?n.toFixed(1):Math.round(n))+' '+units[i]
}
function amount(n){
 if(n==null)return 'N/A'
 return mode==='cpu'?(n<10?n.toFixed(1):Math.round(n))+'%':size(n)
}
function modeHint(){
 return {apps:hint,ram:'Poke Pip for the largest memory footprint',cpu:'Poke Pip for the busiest app  ·  100% = one core',disk:'Folder sizes use allocated space  ·  Nothing is deleted'}[mode]
}
function switchView(next){
 clearPick()
 mode=next
 for(const button of $('tabs').children)button.setAttribute('aria-pressed',button.dataset.view===mode)
 $('rack').hidden=$('toolbar').hidden=mode!=='apps'
 const monitor=mode==='ram'||mode==='cpu'
 $('resources').hidden=!monitor
 $('storage').hidden=mode!=='disk'
 $('note').textContent=modeHint()
 if(monitor!==waiting){waiting=monitor;nativeCommand('meter',monitor?1:0)}
 if(monitor){$('rank').replaceChildren();holdOrder=false;leaderUntil=0;renderMetrics()}
 else {stats.clear();histories.clear();metrics=null}
 if(mode==='disk'&&!diskPending&&!folder)emptyDisk()
 if(mode==='disk'&&folder)diskResult(folder)
 if(mode!=='disk'&&diskPending)cancelDisk()
}
function idleTools(){
 if(diskPending)cancelDisk()
 waiting=false;holdOrder=false;leaderUntil=0
 stats.clear();histories.clear();metrics=null
 $('rank').replaceChildren()
 if($('wardrobe').open)$('wardrobe').close()
}
function resumeTools(){
 if(mode==='ram'||mode==='cpu'){waiting=true;nativeCommand('meter',1);renderMetrics()}
}
function readings(data){
 if(!['ram','cpu'].includes(mode))return
 metrics=data
 stats=new Map(data.readings.map(row=>[row.id,row]))
 for(const row of data.readings){
   if(!histories.has(row.id))histories.set(row.id,[])
   const h=histories.get(row.id)
   if(row.cpu!=null)h.push(row.cpu)
   if(h.length>22)h.shift()
 }
 renderMetrics()
}
function resourceList(){
 return items.filter(a=>!onlyAway||(!a.front&&(a.away??a.min)>=900)).map(a=>({...a,...stats.get(a.id)})).sort((a,b)=>
   (b[mode]??-1)-(a[mode]??-1)||a.name.localeCompare(b.name))
}
function summary(a){
 const last=a.front?'in front':a.away!=null?'away '+span(a.away):a.min>=60?'away ≥ '+span(a.min):'not seen yet'
 return (a.age==null?'Open time unknown':'Open '+span(a.age))+'  ·  '+last
}
function graph(node,a,highest){
 const value=a[mode]
 if(value==null){node.replaceChildren();return}
 if(mode==='ram'){bar(node,value,highest);return}
 const data=histories.get(a.id)??[]
 const peak=Math.max(highest,10,...data)
 const coords=data.map((n,i)=>(100-(data.length-i-1)*4.6).toFixed(1)+','+(23-n*20/peak).toFixed(1))
 if(coords.length<2){bar(node,value,peak);return}
 const d=coords.join(' ')
 node.innerHTML='<svg viewBox="0 0 102 26"><path d="M0 23H102" stroke="#ffffff20"/><polyline points="'+d+'" fill="none" stroke="#ffbc81" stroke-width="2" stroke-linejoin="round"/><circle cx="100" cy="'+coords.at(-1).split(',')[1]+'" r="2" fill="#ffdb89"/></svg>'
}
function bar(node,n,peak){
 const em=element('em'),fill=element('i')
 fill.style.width=(n>0?Math.max(2,100*n/Math.max(peak,1)):0)+'%'
 em.append(fill);node.replaceChildren(em)
}
function metricRow(a){
 const row=element('div','heavy')
 row.dataset.id=a.id
 const pick=key('',()=>nativeCommand('visit',a.id),'select')
 const img=new Image();img.src=a.icon;img.alt=''
 const text=element('span','label')
 text.append(element('strong',null,a.name),element('small',null,summary(a)))
 pick.append(img,text,element('span','trace'),element('span','value'))
 pick.oncontextmenu=e=>{e.preventDefault();nativeCommand('actions',a.id)}
 pick.onmouseenter=()=>{$('note').textContent=detail(appOf(a.id))}
 pick.onmouseleave=()=>{$('note').textContent=modeHint()}
 const menu=key('•••',()=>nativeCommand('actions',a.id));menu.title='Switch, reveal or quit '+a.name
 menu.setAttribute('aria-label',a.name+' options')
 row.append(pick,menu)
 return row
}
function renderMetrics(){
 if(mode!=='cpu'&&mode!=='ram')return
 const cpu=mode==='cpu',list=resourceList(),root=$('rank')
 const max=list[0]?.[mode]??0
 const graphMax=cpu?Math.max(10,max,...list.map(a=>Math.max(0,...(histories.get(a.id)||[])))):max
 $('readout').textContent=!metrics?'Measuring…':cpu?metrics.cores+' cores  ·  live CPU':size(metrics.memory)+' installed'
 $('explain').textContent=cpu?'100% per core  ·  Up to 55s':'Physical footprint  ·  Includes helpers'
 if(!list.length){
   const empty=element('div','bigEmpty')
   empty.append(element('strong',null,onlyAway?'No webs yet':'No open apps'),element('span',null,onlyAway?'Apps will appear here once they’ve been away for 15 minutes.':'Your apps will appear here as they open.'))
   if(onlyAway)empty.append(key('Show all apps',()=>$('onlyAway').click()))
   root.replaceChildren(empty)
   return
 }
 const current=new Set(list.map(a=>a.id))
 for(const old of [...root.children])if(!current.has(+old.dataset.id))old.remove()
 const freeze=root.dataset.sorted==='yes'&&(holdOrder||root.contains(document.activeElement)||performance.now()<leaderUntil)&&root.childElementCount
 root.dataset.sorted=max>0?"yes":"no"
 const initial= !root.childElementCount
 list.forEach((a,i)=>{
   let row=root.querySelector('[data-id="'+a.id+'"]')
   if(!row){row=metricRow(a);root.append(row)}
   if(!freeze&&root.children[i]!==row)root.insertBefore(row,root.children[i]||null)
   row.querySelector('.label small').textContent=summary(a)
   const val=row.querySelector('.value')
   val.textContent=(!metrics||cpu&&a.cpu==null&&a.ram!=null&&!histories.get(a.id)?.length&&!a.incomplete)?'…':amount(a[mode])
   const n=a.processes
   val.append(element('small',null,n?n+(n===1?' process':' processes')+(a.incomplete?'*':''):''))
   row.querySelector('.select').title=stamp(a)+(a.incomplete?'  ·  Partial reading':'')
   graph(row.querySelector('.trace'),a,graphMax)
 })
 if(initial)root.scrollTop=0
}
function pointToLeader(){
 const first=resourceList().find(a=>a[mode]!=null)
 if(!first){$('note').textContent=onlyAway&&!resourceList().length?'No apps have been away that long yet.':'Waiting for a reading…';return}
 const row=$('rank').querySelector('[data-id="'+first.id+'"]')
 if(!row)return
 row.scrollIntoView({block:'nearest'})
 $('rank').querySelector('.winner')?.classList.remove('winner')
 row.classList.add('winner')
 leaderUntil=performance.now()+4800
 $('note').textContent=first.name+'  ·  '+amount(first[mode])+(mode==='cpu'?' CPU':' memory')+'  ·  '+summary(first)
 const until=leaderUntil
 setTimeout(()=>{if(until===leaderUntil){row.classList.remove('winner');inform()}},4900)
}
$('rank').onpointerenter=()=>{holdOrder=true}
$('rank').onpointerleave=()=>{holdOrder=false;renderMetrics()}

// The Mac host holds the actual URLs. Results expose one level and opaque item numbers.
function diskMessage(title,caption,buttons=[]){
 const block=element('div','bigEmpty')
 block.append(element('strong',null,title),element('span',null,caption))
 const buttonsEl=element('div');buttonsEl.append(...buttons);block.append(buttonsEl)
 $('files').replaceChildren(block)
}
function emptyDisk(reason=''){
 folder=null;diskPending=false
 $('where').textContent='Storage';$('tools').replaceChildren()
 diskMessage('What’s taking up space?',reason||'Choose a folder to compare its contents, or look at your installed apps. Pip can show you an item in Finder.',[
  key('Choose folder…',()=>nativeCommand('folder')),key('Applications',()=>nativeCommand('applications'))])
}
function cancelDisk(){nativeCommand('stop');emptyDisk()}
function scanning(n){
 if(mode!=='disk')return
 diskPending=true;folder=null
 $('where').textContent='Measuring…'
 $('tools').replaceChildren(key('Stop',cancelDisk))
 diskMessage('Counting files',n?n.toLocaleString()+' items checked':'Checking the selected folder…')
}
function diskError(message){emptyDisk(message)}
function diskResult(data){
 if(mode!=='disk')return
 folder=data;diskPending=false
 $('tools').replaceChildren()
 if(data.canGoBack)$('tools').append(key('Back',()=>nativeCommand('parent')))
 $('tools').append(key('Refresh',()=>nativeCommand('rescan')),key('Choose…',()=>nativeCommand('folder')))
 $('where').textContent=data.label+'  ·  '+size(data.total)
 $('where').title=data.label+'  ·  '+data.counted.toLocaleString()+' entries checked'
 const files=$('files');files.replaceChildren()
 if(!data.entries.length)diskMessage('Nothing to show','This folder is empty or its contents are unavailable.')
 const max=data.entries[0]?.bytes||0
 for(const entry of data.entries){
   const row=element('div','heavy')
   const action=key('',()=>nativeCommand(entry.folder?'inside':'reveal',entry.id),'select')
   const text=element('span','label'),trace=element('span','trace')
   const kind=entry.folder?entry.name.endsWith('.app')?'Application':'Folder':'File'
   text.append(element('strong',null,entry.name),element('small',null,kind+(data.total?'  ·  '+(100*entry.bytes/data.total).toFixed(1)+'%':'')))
   action.title=entry.name
   const badge=element('span','fileIcon')
   badge.innerHTML=entry.folder?'<svg width="35" height="30" viewBox="0 0 35 30"><path fill="#6f96c8" d="M1 6Q1 3 4 3H13L17 6H31Q34 6 34 9V24H1Z"/><rect x="1" y="10" width="33" height="17" rx="3" fill="#88d8e0"/></svg>':'<svg width="26" height="32"><path d="M1 1H17L25 9V31H1Z" fill="#eeebff"/><path d="M17 1V9H25" fill="#ada6ca"/></svg>'
   bar(trace,entry.bytes,max)
   action.append(badge,text,trace,element('span','value',size(entry.bytes)))
   const reveal=key('↗',()=>nativeCommand('reveal',entry.id));reveal.title='Show in Finder';reveal.setAttribute('aria-label','Show '+entry.name+' in Finder')
   row.append(action,reveal);files.append(row)
 }
 files.scrollTop=0
 $('note').textContent=(data.free?size(data.free)+' free on volume  ·  ':'')+(data.entries.length===120?'Largest 120  ·  ':'')+(data.skipped?data.skipped+' skipped  ·  ':'')+'↗ Show in Finder'
}

function wardrobeButtons(){
 for(const [id,selected] of [['coats',previewOutfit],['ages',previewAge]]){
   Array.from($(id).children).forEach((el,i)=>el.setAttribute('aria-pressed',i===selected))
 }
 $('ageText').textContent=['First day. Just a little sprout.','Days 1–6. A bud of Pip’s own.','Days 7–29. All grown in.','Day 30 onward. Tiny reading glasses.'][previewAge]+' Your Mac’s uptime sets Pip’s age.'
}
function dress(){
 previewOutfit=outfit;previewAge=days>=30?3:days>=7?2:days>=1?1:0
 dressPoke=-10;mirrorStart=performance.now()
 wardrobeButtons()
 $('wardrobe').showModal()
}
function renderMirror(now){
 const g=$('mirror').querySelector('canvas').getContext('2d')
 g.setTransform(2,0,0,2,0,0);g.clearRect(0,0,360,220)
 const t=(now-mirrorStart)/1000
 Pip.draw(g,{x:180,y:197,scale:.855,days:dayChoice[previewAge],t:reduced?0:t,poke:reduced?12:t-dressPoke,coat:previewOutfit})
}
for(const button of $('tabs').children)button.onclick=()=>switchView(button.dataset.view)
$('tabs').firstElementChild.setAttribute('aria-pressed','true')
$('looks').onclick=dress
$('mirror').onclick=$('tryPoke').onclick=()=>{dressPoke=(performance.now()-mirrorStart)/1000}
$('closeStyle').onclick=()=>$('wardrobe').close()
$('saveStyle').onclick=()=>{
 outfit=previewOutfit;nativeCommand('coat',outfit);$('wardrobe').close()
 delete stage.canvas.dataset.resting
}
choices.forEach((name,i)=>{
 const button=key(name,()=>{previewOutfit=i;wardrobeButtons()})
 const chip=element('i');chip.style.background=['#ffaf6a','#a899ff','#c28a62'][i];button.prepend(chip)
 $('coats').append(button)
})
names.forEach((name,i)=>$('ages').append(key(name,()=>{previewAge=i;wardrobeButtons()})))
for(let i=0;i<12;i++){
 const spark=element('i')
 spark.style.cssText='left:'+(8+i*48)+'px;top:'+(44+i*71%125)+'px;animation-delay:-'+i*.83+'s'
 $('flies').append(spark)
}
