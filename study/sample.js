const examples=[['Safari',769,0],['Terminal',769,3],['Notes',195,18],['Slack',768,42],['Music',52,86],['Mail',768,216],['Messages',767,580],['Photos',123,1640],['Preview',765,5170],['Calculator',323,16402]]
const sample=examples.map(([name,h,m],id)=>({name,age:Math.floor(h*3600-64*id),id:id+1,front:!m,away:m*60,icon:'../work/icons/'+name+'.png'}))
drawApps(sample,32.15)
document.querySelector("[data-view=apps]").setAttribute("aria-pressed","true")
paint({days:32.15,t:2.4,lookX:-.43,lookY:.2})
