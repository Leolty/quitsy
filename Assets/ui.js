const $=id=>document.getElementById(id)
loft($('sky'))
const stage=$('pip').querySelector('canvas').getContext('2d')
function paint(data){
 stage.setTransform(2,0,0,2,0,0);stage.clearRect(0,0,315,210)
 return Pip.draw(stage,{x:157,y:181,scale:.70,coat:typeof outfit==='undefined'?0:outfit,...data})
}
const span=(n,long=false)=>{
 if(n===null)return 'unknown'
 n=Math.floor(Math.max(0,n))
 if(n<60)return long?n+'s':'<1m'
 const d=Math.floor(n/86400),h=Math.floor(n/3600)%24,m=Math.floor(n/60)%60
 return d?d+'d'+(h?' '+h+'h':''):h?h+'h'+(m?' '+m+'m':''):m+'m'
}
// Each tier expands a radial fan of scallops, with dew at the silk junctions.
function silk(seconds,seed){
 if(!seconds||seconds<900)return ''
 const tier=[900,3600,21600,86400,604800].filter(n=>seconds>=n).length
 let result=''
 function fan(x,y,radius,rotation,n,rings){
   const point=(i,k)=>{
     const a=(i/n)*Math.PI*.5
     return [Math.cos(a)*radius*k,-Math.sin(a)*radius*k]
   }
   let shape='',drops=''
   for(let i=0;i<=n;i++){
     const [u,v]=point(i,1)
     shape+='M0 0 L'+u+' '+v
     if(i===0)continue
     for(let j=1;j<=rings;j++){
       const k=j/rings,a=point(i-1,k),b=point(i,k),q=point(i-.5,k*(1-.29*(5/n)))
       shape+='M'+a.join(' ')+' Q'+q.join(' ')+' '+b.join(' ')
       if(j===rings||((i*5+j+seed)%7===0))
         drops+='<circle cx="'+b[0]+'" cy="'+b[1]+'" r="'+(j===rings?1.75:1.2)+'" fill="#fffefa"/>'
     }
   }
   result+='<g transform="translate('+x+' '+y+') rotate('+rotation+')"><path d="M0 0L'+radius+' 0Q'+radius+' '+(-radius)+' 0 '+(-radius)+'Z" fill="#7984bf" opacity=".26"/><path d="'+shape+'" stroke="#465282" stroke-width="2.7" opacity=".66"/><path d="'+shape+'" stroke="#e2f5ff" stroke-width="1.48"/>'+drops+'</g>'
 }
 fan(12,88,[0,31,44,55,67,77][tier],0,tier+2,1+Math.ceil(tier*.6))
 if(tier>=3)fan(88,12,[0,0,0,22,34,45][tier],180,tier+1,tier-1)
 return '<svg class="web tier'+tier+'" viewBox="0 0 100 100" fill="none" stroke-linecap="round" aria-hidden="true">'+result+'</svg>'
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
    btn.type='button';btn.className='app';btn.dataset.id=a.id;charm.className='charm'
    let u=(j+(6-slice.length)*.5)/5,hang=5+56*u*(1-u)
    charm.style.marginTop='21px';charm.style.setProperty('--hang',(29-hang)+'px')
    img.src=a.icon;img.alt='';img.draggable=false
    charm.append(img);charm.insertAdjacentHTML('beforeend',silk(a.away??a.min,a.id))
    const name=document.createElement('b'),age=document.createElement('span'),last=document.createElement('span')
    name.textContent=a.name;age.textContent=a.age==null?'Open time ?':'Open '+span(a.age)
    last.className='when '+(a.front?'now':a.away===null?'muted':a.away>86400?'old':'')
    last.textContent=a.front?'● In front':a.away!==null?span(a.away)+' ago':a.min>=60?'Away ≥ '+span(a.min):'Not seen yet'
    btn.append(charm,name,age,last);row.append(btn)
   })
   rack.append(row)
 }
}
