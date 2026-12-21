function cuff(f,right){
 const [,line,hi,d,dk,ink,metal]=flavors[f],id=f+(right?'r':'l')
 const path='M26 0 H137 V47 Q137 60 130 69 Q112 84 119 110 L114 503 Q112 522 134 545 V606 H26 Q0 606 0 580 V26 Q0 0 26 0Z'
 return `<div class="cuff ${right?'right':'left'}"><svg viewBox="0 0 141 606" width="141" height="606">
 <defs><linearGradient id="${id}" x2="1" y2=".1"><stop stop-color="${dk}"/><stop offset=".1" stop-color="${hi}"/><stop offset=".36" stop-color="${d}"/><stop offset=".94" stop-color="${hi}"/><stop offset="1" stop-color="${dk}"/></linearGradient></defs>
 <g transform="${right?'translate(141) scale(-1 1)':''}">
 <path d="${path}" fill="${dk}" transform="translate(0 8)"/><path d="${path}" fill="url(#${id})"/>
 <path d="M135 13H28Q13 13 13 28V578Q13 593 29 593H133M109 482L113 111Q112 86 129 57M107 491Q106 520 128 542" stroke="${metal}" stroke-width="2" fill="none"/>
 <path d="M23 131V56Q45 56 45 36H101M23 475V550Q45 550 45 570H101" stroke="${ink}" fill="none" opacity=".68" stroke-width="2"/>
 <path d="M64 86L72 101L64 116L56 101ZM64 490L72 505L64 520L56 505Z" fill="${ink}"/>
 <path d="M64 130 V219 M64 385V475" stroke="${metal}" stroke-width="2"/></g>
 </svg></div>`
}
function lid(row){
 const {w,ids}=row,mid=w/2,f=ids[0],count=0
 const [name,subtitle,hi,d,dk,ink,metal]=flavors[f]
 const id='panel'+ids[0],print=null
 const [titleShadow,titleInk]=f==='PeanutCups'?['#341414','#ffd708']:print?['#301220','#fff1c2']:[dk,ink]
 const windowD=`M183 181 H${w-183} Q${w-170} 216 ${w-121} 218 V646 Q${w-170} 648 ${w-183} 685 H183 Q170 648 121 646 V218 Q170 216 183 181Z`
 const corners=[0,1,2,3].map(i=>`<g transform="translate(${i%2?w:0} ${i>1?816:0}) scale(${i%2?-1:1} ${i>1?-1:1})"><path d="M42 143V83Q42 42 83 42H204M55 119V88Q55 55 88 55H133" stroke="url(#gold)" stroke-width="3" fill="none"/>${stars(91,94,18,29)}${stars(126,83,7,11)}${stars(79,131,6,9)}</g>`).join('')
 const scallop=Array.from({length:52},(_,i)=>{let a=i*Math.PI/26,r=i%2?73:81;return (i?'L':'M')+r*Math.cos(a)+' '+r*Math.sin(a)}).join(' ')+'Z'
 const side=ids.length>1? [1,-1].map(k=>`<g transform="translate(${mid} 95) scale(${k} 1)"><path d="M476 0H${mid-236}M529 10H${mid-330}" stroke="url(#gold)" stroke-width="2.6"/>${stars(mid-197,0,19,26)}</g>`).join(''):''
 const shine=k=>'#'+metal.slice(1).match(/../g).map(pair=>{
   const c=parseInt(pair,16)
   return Math.round(k>0?c+(255-c)*k:c*(1+k)).toString(16).padStart(2,'0')
 }).join('')
 const gold=`<linearGradient id="gold" x2=".87" y2=".36"><stop stop-color="${metal}"/><stop offset=".27" stop-color="${shine(.58)}"/><stop offset=".53" stop-color="${shine(-.28)}"/><stop offset=".74" stop-color="${shine(.49)}"/><stop offset="1" stop-color="${shine(-.1)}"/></linearGradient>`
 return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="816" viewBox="0 0 ${w} 816"><defs>${gold}${print?.defs||''}
 <linearGradient id="ink" x2=".32" y2="1"><stop stop-color="${hi}"/><stop offset=".54" stop-color="${d}"/><stop offset="1" stop-color="${dk}"/></linearGradient>
 <linearGradient id="glass" x2=".83" y2=".56"><stop stop-color="#fff" stop-opacity=".23"/><stop offset=".34" stop-color="#ffeac1" stop-opacity=".02"/><stop offset=".79" stop-color="#fff" stop-opacity=".08"/><stop offset=".84" stop-color="#fff" stop-opacity=".19"/><stop offset=".845" stop-color="#fff" stop-opacity=".03"/></linearGradient>
 <path id="frame" fill-rule="evenodd" d="M35 1 H${w-35}Q${w-1} 1 ${w-1} 34 V782Q${w-1} 815 ${w-35} 815 H35 Q1 815 1 782V34Q1 1 35 1Z ${windowD}"/>
 <pattern id="dot" width="17" height="17" patternUnits="userSpaceOnUse"><circle cx="8" cy="8" r="1.35" fill="${metal}" opacity=".23"/></pattern>
 <clipPath id="clip"><path d="${windowD}"/></clipPath></defs>
 ${print?.paper||`<use href="#frame" fill="${dk}" transform="translate(0 10)"/><use href="#frame" fill="url(#ink)"/>`}<use href="#frame" fill="url(#dot)"/>
 <rect x="5" y="5" rx="32" width="${w-10}" height="806" stroke="${print?.rim||hi}" fill="none" stroke-width="7"/>
 <rect x="17" y="17" rx="21" width="${w-34}" height="782" stroke="url(#gold)" fill="none" stroke-width="3"/>
 <rect x="27" y="27" rx="14" width="${w-54}" height="762" stroke="url(#gold)" fill="none" stroke-width="1.2"/>
 ${corners}${side}
 <g text-anchor="middle" font-family="Barlow" fill="url(#gold)" font-size="26" letter-spacing="5" ${print?'paint-order="stroke" stroke="#251222bc" stroke-width="3"':''}><text x="${mid}" y="64">${print?'THE GIFT ASSORTMENT  ·  MAY CONTAIN MACROS':subtitle}</text></g>
 <g font-family="Fraunces" font-size="88" text-anchor="middle" font-weight="900" letter-spacing="-3.6" ${print?'word-spacing="6"':''}>
 <text x="${mid+2}" y="153" stroke="${titleShadow}" stroke-width="10" fill="${titleShadow}" stroke-linejoin="round">Mouse au Chocolat</text>
 <text x="${mid}" y="147" fill="${titleInk}" stroke="url(#gold)" stroke-width="1.1">Mouse au Chocolat</text></g>
 ${stars(mid-447,105,16,24)}${stars(mid+447,105,16,24)}
 <path d="${windowD}" stroke="url(#gold)" stroke-width="14" fill="none"/><path d="${windowD}" stroke="${print?.cut||dk}" stroke-width="3" fill="url(#glass)"/>
 <g clip-path="url(#clip)"><g class="shine" opacity=".2" fill="white"><path d="M-64 170H114L-117 695H-295ZM137 170H164L-67 695H-94Z"/></g></g>
 ${print?.captions||` 
`}
 </svg>`.replace(/(id="|url\(#|href="#)(gold|ink|glass|clip|dot|frame)/g,`$1${id}$2`)
}
function stars(x,y,w,h,r=0){return '<path transform="translate('+x+' '+y+') scale('+w+' '+h+') rotate('+r+')" d="M0 -1 Q.12 -.13 1 0 Q.12 .13 0 1 Q-.12 .13 -1 0 Q-.12 -.13 0 -1" fill="url(#gold)"/>'}
