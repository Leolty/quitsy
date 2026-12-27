const $=id=>document.getElementById(id)
loft($('sky'))
const stage=$('pip').querySelector('canvas').getContext('2d')
function paint(data){
 stage.setTransform(2,0,0,2,0,0);stage.clearRect(0,0,305,191)
 Pip.draw(stage,{x:152,y:174,scale:.706,...data})
}
const span=(n,long=false)=>{
 if(n===null)return 'unknown'
 n=Math.floor(Math.max(0,n))
 if(n<60)return long?n+'s':'<1m'
 const d=Math.floor(n/86400),h=Math.floor(n/3600)%24,m=Math.floor(n/60)%60
 return d?d+'d'+(h?' '+h+'h':''):h?h+'h'+(m?' '+m+'m':''):m+'m'
}
function silk(seconds,seed){
 if(!seconds||seconds<900)return ''
 const n=Math.min(17,1+Math.floor(1.62*Math.log2(seconds/900+0.1))),r=Pip.seeded(seed+38)
 let paths=''
 for(let i=0;i<n;i++){
   let y=54-r()*Math.min(41,8+2.4*n),end=57-r()*Math.min(22,5+n)
   paths+='<path d="M7 '+y+' Q31 '+(end+10)+' 63 '+end+'" stroke="#fff7e8" stroke-width="'+(.55+1.15*r())+'" opacity="'+(.32+r()*.38)+'"/>'
 }
 return '<svg viewBox="0 0 70 70" fill="none" style="filter:drop-shadow(0 .6px .35px #3a1b29a6)">'+paths+'</svg>'
}
function hanger(){
 return '<svg viewBox="0 0 560 40" class="line"><path d="M11 5 Q280 33 549 5" fill="none" stroke="#f4daba88"/><circle cx="11" cy="5" r="2" fill="#d89660"/><circle cx="549" cy="5" r="2" fill="#d89660"/></svg>'
}
function drawApps(apps,days){
 $('up').textContent=days==null?'Restart unknown':'Up '+span(days*86400)
 $('count').textContent=apps.length+' open app'+(apps.length===1?'':'s')
 const rack=$('rack');rack.replaceChildren()
 for(let i=0;i<apps.length;i+=5){
   let row=document.createElement('div');row.className='row';row.innerHTML=hanger()
   let slice=apps.slice(i,i+5)
   slice.forEach((a,j)=>{
    const btn=document.createElement('button'),charm=document.createElement('div'),img=new Image()
    btn.className='app';btn.dataset.id=a.id;charm.className='charm'
    let u=(j+(6-slice.length)*.5)/5,hang=5+56*u*(1-u)
    charm.style.marginTop='22px';charm.style.setProperty('--hang',(29-hang)+'px')
    img.src=a.icon;img.alt='';img.draggable=false
    charm.append(img);charm.insertAdjacentHTML('beforeend',silk(a.away??a.min,a.id))
    const name=document.createElement('b'),age=document.createElement('span'),last=document.createElement('span')
    name.textContent=a.name;age.textContent=a.age==null?'Open time ?':'Open '+span(a.age)
    last.className='when '+(a.front?'now':a.away===null?'muted':a.away>86400?'old':'')
    last.textContent=a.front?'● In front':a.away!==null?span(a.away)+' ago':a.min>=60?'≥ '+span(a.min)+' ago':'Not seen yet'
    btn.append(charm,name,age,last);row.append(btn)
   })
   rack.append(row)
 }
}
