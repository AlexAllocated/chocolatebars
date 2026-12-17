
'use strict'
const $=id=>document.getElementById(id)
const clamp=x=>Math.max(0,Math.min(x,1)),phase=(x,a,b)=>clamp((x-a)/(b-a))
const smooth=t=>t*t*(3-2*t), lerp=(a,b,t)=>a+(b-a)*t
function sequence(seed){
 return ()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296)
}
const path=(d,fill,stroke='none',width=1,attrs='')=>`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}" ${attrs}/>`
const grad=(id,stops,attrs='x2="0" y2="1"')=>`<linearGradient id="${id}" ${attrs}>${stops.map((p,i)=>`<stop offset="${Array.isArray(p)?p[0]:i/(stops.length-1)}" stop-color="${Array.isArray(p)?p[1]:p}"/>`).join('')}</linearGradient>`
const ref=id=>`url(#${id})`, gilt=ref('gold')
const star=(x,y,r=10,ink=gilt)=>`<path d="M${x},${y-r*1.5}q${r*.1},${1.36*r} ${r},${r*1.5}q${-r*.9},${r*.14} ${-r},${1.5*r}q${-.1*r},${-1.36*r} ${-r},${-r*1.5}q${.9*r},${-.14*r} ${r},${-1.5*r}" fill="${ink}"/>`
const fontStyle=document.createElement('style')
fontStyle.textContent=Object.entries(media.fonts).map(([name,url])=>'@font-face{font-family:'+name+';src:url('+url+') format("truetype");font-weight:100 900}').join('')
document.head.append(fontStyle)
function stock(){
 const metal=[[0,'#8a4817'],[.11,'#ffe799'],[.19,'#f7ac54'],[.30,'#fff2ae'],[.45,'#ffc96c'],[.57,'#ffd784'],[.73,'#ffedb3'],[.81,'#ce822f'],[.875,'#fffac9'],[.95,'#faaf49'],[1,'#9e5317']]
 return grad('gold',metal,'x2=".97" y2=".19"')+grad('bevel',['#fff4c4','#ffd675','#ad591b','#d88c3b','#fff0ad'])+
 grad('toffee',['#ffe9ac','#eca045','#b4540b','#823711'])+
 grad('band',[[0,'#ffe2a9'],[.03,'#ffcc7d'],[.07,'#ffe8a3'],[.31,'#fff4c6'],[.85,'#f9bc60'],[.94,'#ffdf8b'],[1,'#a64619']])+
 grad('face',[[0,'#fffdea'],[.22,'#fff8db'],[.76,'#ffdd97'],[.92,'#f6b553'],[1,'#ffea97']])+
 grad('ink',[[0,'#420c1b'],[.02,'#ab1b2b'],[.033,'#ee4b42'],[.058,'#c52029'],[.26,'#b1192a'],[.488,'#ca1d29'],[.77,'#a11022'],[.955,'#750b20'],[.986,'#aa1122'],[1,'#550b1f']])+
 grad('edge',[[0,'#410712'],[.13,'#630916'],[.53,'#8d1221'],[.79,'#650b1a'],[1,'#340915']])+
 grad('glint',[[0,'#ffdba500'],[.083,'#fcac6b21'],[.127,'#ffeec840'],[.196,'#f59b5b0f'],[.46,'#e9351200'],[.77,'#ffb46f0a'],[.86,'#ffdfb334'],[.917,'#d01a2022'],[1,'#60031730']],'x1=".01" y1=".4" x2=".97" y2=".55"')+
 grad('fold',[[0,'#300616'],[.12,'#59051a'],[.21,'#961525'],[.34,'#d8242b'],[.52,'#ec4639'],[.66,'#aa1321'],[.91,'#850b1a'],[1,'#740815']],'x2="1" y2="0"')+
 grad('brass',metal)+grad('crimp',['#5b0919','#e43732','#97091b','#4b0c15','#a91520','#ff4e3c'])+
 `<radialGradient id="light"><stop stop-color="#ffac55" stop-opacity=".63"/><stop offset=".8" stop-color="#f7511c" stop-opacity=".17"/><stop offset="1" stop-color="#df2c1900"/></radialGradient>
 <radialGradient id="glory"><stop stop-color="#ffdc83"/><stop offset=".35" stop-color="#ffd181" stop-opacity=".81"/><stop offset="1" stop-color="#ffa369" stop-opacity="0"/></radialGradient>
 <pattern id="grain" width="11" height="11" patternUnits="userSpaceOnUse" patternTransform="rotate(24)"><circle cx="5" cy="5" r="1.1" fill="#ffecaf" opacity=".13"/></pattern>
 <pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(-36)"><path d="M1 0V7" stroke="#ffde9f" opacity=".38" stroke-width="1.2"/></pattern>
 <pattern id="flutes" width="50" height="9.4" patternUnits="userSpaceOnUse"><rect width="50" height="9.6" fill="url(#crimp)"/></pattern>
 <pattern id="goldflutes" width="23" height="9.4" patternUnits="userSpaceOnUse"><rect width="23" height="9.5" fill="url(#brass)"/></pattern>
 <linearGradient id="metal" x2="0" y2="1">${['#60352c','#b8803e','#fdefba','#fff7dc','#ffe6a2','#a65c25','#d78132','#ffcc72','#fff4cf','#fedf95','#a96a27','#714018'].map((col,i)=>`<stop offset="${i/11}" stop-color="${col}"/>`).join('')}</linearGradient>
 <filter id="lift" x="-50%" y="-30%" width="220%" height="190%"><feDropShadow dx="4.4" dy="9" stdDeviation="5.2" flood-color="#360612" flood-opacity=".65"/></filter>
 <filter id="drop" x="-80%" y="-80%" width="290%" height="290%"><feDropShadow dx="1.4" dy="3" stdDeviation="1.8" flood-color="#300818" flood-opacity=".68"/></filter>
 ${media.letters}`
}
function titleSeal(){
 // Recessed, hot-stamped lettering follows the original hand-drawn wordmark.
 const stamp=(fill,stroke,n,y=0,x=0)=>`<use href="#brandword" x="${x}" y="${y}" fill="${fill}" stroke="${stroke}" stroke-width="${n}" stroke-linejoin="round"/>`
 const head=`M33 -32 Q265 -62 501 -32 L489 -3 Q267 -20 46 -2Z`
 const ribbon=`M46 129 Q267 111 488 129 L482 176 Q265 163 52 176Z`
 const ends=`M161 140L-4 154L18 176L-2 200L144 188L139 169Z`
 return `<g transform="translate(-264 -65) rotate(-4.6 263 58)">
 <g transform="translate(2 4)" fill="#500d18" stroke="#410719" stroke-width="4">
 <path d="${head}"/><path d="${ribbon}"/></g>
 ${path(head,'#560e1a',gilt,2.6)}
 <path id="creamery" d="M55 -9 Q267 -32 484 -10" fill="none"/>
 <text font-size="22" font-weight="700" letter-spacing="4.1" fill="#fff1ce" font-family="Barlow" text-anchor="middle"><textPath href="#creamery" startOffset="50%">THUNDER BLUFF CREAMERY</textPath></text>
 ${star(81,-20,5)}${star(453,-20,5)}
 <g stroke-linejoin="round">
 ${[0,1].map(i=>`<g transform="${i?'translate(534,0) scale(-1,1)':''}">${path(ends,'#5c1120','#510818',3.5)}${path(ends,ref('toffee'),'#ffe3a0',1.75)}${path('M52 174L144 188L128 164Z','#803211','#c98337',1)}</g>`).join('')}
 ${path(ribbon,ref('band'),'#64121c',6)}
 ${path(ribbon,'none','#ffe5ac',2)}
 ${path('M53 134 Q267 117 481 134 M59 171 Q267 158 476 171','none','#9d4617',1.1)}
 <path id="descriptor" d="M53 165 Q265 150 481 165" fill="none"/>
 <text font-size="29" letter-spacing="2.2" font-weight="900" font-family="Fraunces" text-anchor="middle" fill="#5c1918"><textPath href="#descriptor" startOffset="50%">MILK CHOCOLATE</textPath></text>
 ${star(82,151,6,'#a35218')}${star(451,151,6,'#a35218')}
 </g>
 <g transform="translate(0 1)">
 ${stamp('#4d0b17','#460818',16,10,3)}
 ${stamp('#8a4019',ref('bevel'),14,7,2)}
 ${stamp('#49121b','#49121b',10,6,2)}
 ${stamp('#692619','#4b0e16',11,0)}
 ${stamp('#df8329','#dc812f',3,4)}
 ${stamp(ref('face'),'#fff4bf',1.55,0)}
 </g>
 </g>`
}
function burst(x,y,r,n){
 let s=''
 for(let i=0;i<n;i++){
   const a=i*2*Math.PI/n,b=(i+.43)*2*Math.PI/n,l=r*(.88+.12*Math.cos(i*2.53))
   s+=`M0 0L${Math.cos(a)*l} ${Math.sin(a)*l}L${Math.cos(b)*l} ${Math.sin(b)*l}Z`
 }
 return `<g transform="translate(${x} ${y})"><circle r="${r*.93}" fill="url(#glory)" opacity=".79"/><path d="${s}" fill="url(#glory)" opacity=".93"/></g>`
}
function scene(m){
 if(['left','right'].includes(m.d.device))return shortPrint(m)
 const {w,h,top,l,r,short,pad}=m
 const left=l?106:m.alo+14, right=r?w-101:m.ahi-6,span=right-left
 const mid=(left+right)*.5,cy=(top+h)*.5
 const narrow=span<750,medium=span<1070
 const jar=medium?321:pad?404:366
 const seal=narrow?span*.75:medium?span*.69:Math.min(pad?718:688,span*.568)
 const u=seal/540
 const bx=left+jar*(narrow?.416:medium?.47:.455),by=cy+(narrow?55:medium?16:4)
 const sx=mid+(narrow?.096:medium?.13:.024)*span,sy=cy-(narrow?49:medium?38:pad?30:29)
 const cube=medium?0:Math.min(span*.247,344)
 const qx=right-cube*.455,qy=cy+14
 const rnd=sequence(90)
 let flecks=''
 for(let i=0;i<36;i++){
    let x=left+span*rnd(),y=top+20+(h-top-45)*rnd()
    flecks+=star(x,y,2+rnd()*6,i%2?'#ffdf92':gilt)
 }
 const tagline=narrow?Math.min(26,span/24):Math.min(34,span/26)
 const base=Math.min(h-47,sy+u*139+tagline*1.27)
 const tWidth=tagline*5.95
 return `<g>
 <ellipse cx="${mid}" cy="${cy}" rx="${span*.662}" ry="${h*.607}" fill="url(#light)"/>
 ${burst(bx,by,jar*.777,29)}
 ${cube?burst(qx,qy,cube*.81,25):''}
 <g opacity=".88">${flecks}</g>
 ${path('M'+(bx-jar*.32)+' '+(by-jar*.16)+'l-43 8m61 7l-84 14m67-2l-31 9','none','#ffdc91',3,'stroke-linecap="round"')}
 <image href="${media.bottle}" x="${bx-jar/2}" y="${by-jar/2}" width="${jar}" height="${jar}" filter="url(#lift)"/>
 ${cube?`<image href="${media.chunks}" x="${qx-cube*.5}" y="${qy-cube*.5}" width="${cube}" height="${cube}" filter="url(#lift)"/>`:''}
 <g transform="translate(${sx} ${sy}) scale(${u})" filter="url(#lift)">${titleSeal()}</g>
 <g transform="translate(${sx+10} ${base}) rotate(-3)" filter="url(#drop)">
 <text fill="#fff0c4" font-family="Fraunces" font-weight="540" font-size="${tagline}" text-anchor="middle" transform="skewX(-13)">Shake well. Stand back.</text>
 ${star(-tWidth-.26*tagline,-tagline*.32,tagline*.20)}${star(tWidth+.26*tagline,-tagline*.32,tagline*.2)}
 </g></g>`
}


const toPath=pts=>pts.map(a=>a.map(v=>v.toFixed(2)).join(' ')).join('L')
function setup(d){
 const m={d,w:d.front*100,h:d.foot*100+7,top:84,pad:d.device.includes('tartarus'),pro:d.device==='tartarusV2Pro'}
 m.bare=d.style==='bare';m.l=d.style==='both'||d.style==='left';m.r=d.style==='both'||d.style==='right'
 const {w,h,top,pad,l,r}=m
 const edges=d.edges.map(arr=>arr.map(x=>x*100))
 m.alo=l?0:Math.max(...edges.map(row=>row[0]))+8
 m.ahi=r?w:Math.min(...edges.map(row=>row[1]))-7
 m.ah0=r?w:Math.min(w-10,edges[0][1]-6)
 m.al0=l?0:edges[0][0]+8
 const rng=sequence(738)
 function makeSide(right){
   let o=[]
   const wrapped=right?r:l
   const outer=[],n=Math.ceil((h+36)/6)
   for(let j=0;j<=n;j++){
      const y=(h+36)*j/n, f=clamp((y-top)/(h-top)),t=(y-105)/100
      const a=Math.floor(Math.max(0,t-.17)),b=Math.min(a+1,edges.length-1)
      const k=+right
      const early=edges[Math.min(a,edges.length-1)][k],late=edges[b][k]
      const g=late<early&&right||late>early&&!right
      const amount=smooth(phase(t-.17-a,g?.73:.26,g?1.37:.88))
      const boundary=lerp(early,late,amount)
      const lo=right?w-boundary:boundary
      const dist=Math.min(lo-15,Math.max(60,lo-29-(right?f:(1-f))*36+7*Math.sin(y*.041)+5*Math.cos(y*.089)+13*(rng()-.5)))
      const safe=pad?Math.max(dist,116-42*smooth(right?f:1-f)+5*Math.sin(y*.11)+10*(rng()-.5)):dist
      const x=right?w-safe:safe
      // A partly removed sleeve leaves the chocolate visible on its open end.
      const edge=right?lerp(m.ah0,m.ahi,smooth(f)):lerp(m.al0,m.alo,smooth(f))
      const open=edge+Math.sin(6*f)*7+Math.cos(19*f)*3+(rng()-.5)*11+(right?1:-1)*Math.max(0,(85-y)*.46)
      outer.push([wrapped?(right?w:0):open,y])
      o.push([wrapped?x:open+(right?30:-30),y])
   }
   return {seam:o,outline:outer}
 }
 const ls=makeSide(false),rs=makeSide(true)
 m.ls=ls;m.rs=rs
 m.outer='M'+toPath(ls.outline)+'L'+toPath([...rs.outline].reverse())+'Z'
 function atY(p,y){
    const v=clamp(y/(h+36))*(p.length-1),a=Math.floor(v)
    return [lerp(p[a][0],p[Math.min(a+1,p.length-1)][0],v-a),y]
 }
 m.at=atY
 // A shallow tear, wide enough for the gold roll to fold over it.
 const a=atY(ls.seam,top)[0],b=atY(rs.seam,top)[0]
 const n=Math.round((b-a)/6)
 m.crown=Array.from({length:n+1},(_,i)=>{
  const x=lerp(a,b,i/n)
  return [x,top-(Math.sin(6.28*i/n*5.5)*4+Math.sin(x*.097)*2.1+(rng()-.5)*6.5)*Math.min(1,i/5,(n-i)/5)]
 })
 m.edgePath=y=>{
   const partial=p=>[atY(p,top),...p.filter(([,v])=>v>top&&v<y),atY(p,y)]
   const right=partial(rs.seam), left=partial(ls.seam)
   const pts=[...left.reverse(),...m.crown.slice(1,-1),...right]
   return 'M'+toPath(pts)
 }
 return m
}
function endTrim(m,right){
 const {w,h,pad}=m
 const side=right?'translate('+w+',0) scale(-1,1)':''
 const width=right||pad?114:Math.min(158,m.d.edges.at(-1)[0]*100-50),size=width*(pad?.71:right?.74:.8)
 const y=right?157:h-68
 const x=width*(pad?.514:.534)
 const starX=49
 const bands=`<path d="M18 11H71 M18 ${h-6}H71" stroke="url(#gold)" stroke-width="3"/>
 <path d="M35 16V${h-11}M42 22V${y-77} M42 ${y+81} V${h-18}" stroke="url(#gold)" stroke-width="1.7" fill="none"/>
 <path d="M50 20H90V26Q63 28 59 59L50 59Z M50 ${h-18} H90 V${h-25}Q63 ${h-29} 59 ${h-61}H50Z" fill="#600b19" opacity=".68"/>
 ${path('M52 53Q77 52 78 26M52 '+(h-58)+'Q77 '+(h-56)+' 78 '+(h-26),'none',gilt,2)}
 ${star(51,42,5)}${star(52,h-40,5)}`
 const n=90,flute=Array.from({length:n+1},(_,i)=>[i%2?-8:-13,i*(h+17)/n])
 return `<g transform="${side}">
 ${path('M1 2 L'+toPath(flute)+`L26 ${h+17}V2Z`,ref('goldflutes'),'#743416',.85)}
 <rect x="5" y="2" width="35" height="${h+15}" fill="url(#fold)"/>
 <rect x="16" y="5" width="14" height="${h+7}" fill="url(#flutes)" opacity=".9"/>
 <rect x="23" y="3" width="9" height="${h+15}" fill="url(#fold)" opacity=".6"/>
 <path d="M14 4V${h+10}M30 7V${h+11}" stroke="#fabb66" stroke-width="1.6"/>
 ${bands}
 <path d="M36 5 H134 L32 43Z M33 ${h-42} L127 ${h+10} H33Z" fill="#ffdea4" opacity=".085"/>
 ${[.39,.5,.61].map((k,i)=>star(starX+5,k*h,i===1?7:3.4)).join('')}
 <g transform="translate(${x} ${y}) scale(${right?-1:1} 1)" filter="url(#drop)">
 <image href="${media.stamp}" x="${-size/2}" y="${-size/2}" width="${size}" height="${size}"/></g></g>`
}
function headTrim(m){
 const {w,top,pad,pro,d,l,r}=m
 const start=l?85:Math.max(m.al0+48,80)
 const end=r?w-82:m.ah0-4
 const tx=pad?(pro?6.96:6.45)*100+d.ox*100:end+88
 const toolx=(pad?tx-26:end)-142
 const ruleL=start+135,ruleR=toolx-23
 const long=ruleR-ruleL>200,c=lerp(ruleL,ruleR,.5)
 const gap=long?21:0
 const thumb=pad?`<path d="M${tx} 20 v45" stroke="#ffcd7999" stroke-width="2"/><text x="${tx+30}" y="56" font-family="Fraunces" font-size="36" font-weight="700" fill="url(#face)">Thumb</text>`:''
 return `<g>
 <path d="M33 12 H${w-33} M34 18 H${w-36}" stroke="url(#gold)" stroke-width="1.7"/>
 <path d="M46 69H${w-45}" stroke="#ed9763" opacity=".53" stroke-width="1.4"/>
 <g filter="url(#drop)">
 <text class="headName" x="${start+9}" y="57" font-size="39" font-weight="700" fill="url(#face)" font-family="Fraunces">Base</text>
 ${thumb}
 ${[symbols.flavor,symbols.settings,symbols.arrange].map((symbol,i)=>`<g transform="translate(${toolx+i*50+4} 24) scale(1.18)" color="#ffedb0">${symbol}</g>`).join('')}
 </g>
 ${ruleR>ruleL+40?`<path d="M${ruleL} 43H${c-gap} M${c+gap} 43H${ruleR}" stroke="url(#gold)" stroke-width="1.7"/>${star(ruleL,43,3.5)}${star(ruleR,43,3.5)}${long?star(c,43,9):''}`:''}
 </g>`
}
function edgeFoil(m){
 const g=sequence(763)
 function splinters(line,face){
    let out=[]
    for(let i=1;i<line.length;i++){
       const [x0,y0]=line[i-1],[x1,y1]=line[i]
       const ox=face==='bottom'?0:face==='right'?7:-7,oy=face==='bottom'?-7:0
       const pt=[x1+ox*(.25+g()),y1+oy*(.2+g())]
       const color=['#828397','#fff6d5','#fff8dc','#8b837f','#ffe0a0','#eceafa'][Math.floor(g()*6)]
       out.push(path('M'+toPath([[x0,y0],[x1,y1],pt])+'Z',color))
    }
    return out.join('')
 }
 return splinters(m.crown,'bottom')+(m.l?splinters(m.ls.seam.filter(a=>a[1]>84),'left'):'')+(m.r?splinters(m.rs.seam.filter(a=>a[1]>84),'right'):'')
}
function wrapper(m){
 const {w,h,top,l,r,outer,d}=m
 return `<svg class="paper" viewBox="0 0 ${d.w*100} ${d.h*100}" style="overflow:visible">
 <defs>
 ${stock()}
 <clipPath id="outer"><path d="${outer}"/></clipPath>
 <clipPath id="seam"><path id="aperture" clip-rule="evenodd"/></clipPath>
 <clipPath id="realPaper"><rect x="0" y="1" width="${w}" height="${h+34}" rx="17"/></clipPath>
 <clipPath id="artBounds"><rect id="printArea" width="${w}" height="${h}"/></clipPath>
 </defs>
 <g clip-path="url(#outer)" class="spare">
 <path d="M6 ${top-38} H${w-6}V${top+43}H6Z" fill="#622814"/>
 <path d="M6 ${top+11}H${w-6}" stroke="#431709" stroke-width="8" opacity=".6"/>
 </g>
 <g id="paperAll">
 <g clip-path="url(#seam)">
 ${r?path('M'+(w-18)+' 1Q'+(w+6)+' 0 '+(w+16)+' 31 L'+(w+20)+' '+(h+15)+'Q'+(w+12)+' '+(h+39)+' '+(w-12)+' '+(h+35)+'Z',ref('fold')):''}
 <g clip-path="url(#outer)">
 <g clip-path="url(#realPaper)">
 <rect x="0" y="0" width="${w}" height="${h+36}" fill="url(#edge)"/>
 <rect x="0" y="-1" width="${w}" height="${h+9}" rx="13" fill="url(#ink)"/>
 <rect width="${w}" height="${h+11}" fill="url(#grain)"/>
 <path d="M0 ${h+15} H${w}" stroke="#ee3a28" stroke-width="3" opacity=".28"/>
 <path d="M0 ${h+24} H${w}" stroke="url(#gold)" stroke-width="1.7" opacity=".6"/>
 <rect x="0" y="${h-15}" width="${w}" height="5" fill="url(#gold)"/>
 <rect x="0" y="${h-23}" width="${w}" height="2" fill="url(#gold)"/>
 <g clip-path="url(#artBounds)">${scene(m)}</g>
 ${headTrim(m)}
 <rect width="${w}" height="${h+7}" fill="url(#glint)"/>
 ${!r?path('M'+toPath(m.rs.outline),'none','#ffddaa',5):''}
 ${!l?path('M'+toPath(m.ls.outline),'none','#ffdfb3',5):''}
 <g id="torn">
 <path id="cast" stroke="#2c0c08" transform="translate(2 4)" stroke-opacity=".5" stroke-width="18" fill="none" stroke-linejoin="round"/>
 <path id="silver" stroke="#fff3dd" stroke-width="14.5" fill="none" stroke-linejoin="round"/>
 <path id="hair" stroke="#daae70" stroke-width="6.5" fill="none" stroke-linejoin="round"/>
 <g id="shards">${edgeFoil(m)}</g>
 </g>
 </g></g>
 ${l?endTrim(m,false):''}${r?endTrim(m,true):''}
 </g></g>
 </svg>`
}


function shortPrint(m){
 const {w,h,l,r,d}=m
 const nearRight=d.device==='right'
 const lo=l?56:118, hi=r?w-127:m.ahi+(nearRight?77:0)-37
 const span=hi-lo, sx=(hi+lo)/2,seal=Math.min(span,539),u=seal/540
 const sy=101+u*113
 const floor=sy+u*104
 const ll=l?184:m.alo+20, rr=r?w-67:m.ahi-11
 const botSpan=rr-ll
 const cy=(h+floor-16)*.5,jar=Math.min(h-floor-33,botSpan*.535)
 const bx=ll+.245*botSpan,tx=ll+.727*botSpan
 const pt=Math.min(botSpan*.074,34)
 const rng=sequence(77)
 const stars=Array.from({length:16},()=>star(lo+span*rng(),92+(h-125)*rng(),2+6*rng())).join('')
 return `<ellipse cx="${w/2}" cy="${h/2}" rx="${w/1.55}" ry="${h*.7}" fill="url(#light)"/>
 ${stars}
 ${burst(bx,cy,jar*.79,25)}
 <image href="${media.bottle}" x="${bx-jar*.5}" y="${cy-jar*.5}" width="${jar}" height="${jar}" filter="url(#lift)"/>
 <g transform="translate(${sx} ${sy}) scale(${u})" filter="url(#lift)">${titleSeal()}</g>
 <g transform="translate(${tx} ${cy+9}) rotate(-6)" filter="url(#drop)">
 <text fill="#fff4c9" font-weight="640" font-family="Fraunces" font-size="${pt}" text-anchor="middle" transform="skewX(-12)">
 <tspan x="0" y="${-pt*.22}">Shake well.</tspan><tspan x="0" dy="1.1em">Stand back.</tspan></text>
 ${star(0,pt*1.47,pt*.27)}${path(`M${-pt*2.03} ${pt*1.47}h${pt*1.47}m${pt*1.12} 0h${pt*1.47}`,'none',gilt,1.8)}
 </g>`
}

