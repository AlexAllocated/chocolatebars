
const fs=require('fs'),path=require('path'),vm=require('vm')
const {chromium}=require('playwright-core')
const root=path.resolve(__dirname,'../..'), build=path.resolve(root,'.local/cast')
const src=path.resolve(process.env.STUDIO||path.resolve(root,'.local/milk-studio'))
const read=p=>fs.readFileSync(p,'utf8')
const palettes=[...read(path.join(root,'UI/Themes/Palettes.lua')).matchAll(/artwork="(\w+)", foil="([a-f0-9]{6})"[^\n]*\n\s*swatches=\{"\w+","(\w+)"/g)].map(x=>[x[1],x[3],x[2]])
const requested=new Set(process.argv.slice(2))
if(!palettes.length||[...requested].some(id=>!palettes.some(([name])=>name===id)))throw Error('Check flavor table')
const image=p=>'data:image/png;base64,'+fs.readFileSync(path.resolve(src,'bakes',p+'.png')).toString('base64')
const art=read(path.join(root,'scripts/art/covers/Chocolate.svg'))
const fonts=Object.fromEntries(['Fraunces','Barlow','Bricolage'].map(name=>[name,'data:font/ttf;base64,'+fs.readFileSync(path.resolve(process.env.FONTS||path.join(root,'.local/tv-spot-v2/fonts'),name+'.ttf')).toString('base64')]))
const data={fonts,letters:art.match(/<g id="brandword"[\s\S]*?<\/g>/)[0],bottle:image('bottle'),chunks:image('chunks'),marks:{}}
;(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME,headless:true,args:['--no-sandbox']})
 try{
 const page=await browser.newPage({viewport:{width:1212,height:816}})
 await page.setContent('<style>body{margin:0}svg{display:block;width:100%;height:100%}</style>')
 await page.evaluate(a=>{window.media=a;window.flavors={}},data)
 for(const file of ['paper.js','lid.js'])await page.addScriptTag({path:path.join(__dirname,file)})
 await page.evaluate(async()=>Promise.all([...document.fonts].map(f=>f.load())))
 async function snap(name,w=1212,h=816){
   await page.setViewportSize({width:w,height:h})
   await page.evaluate(async()=>{await document.fonts.ready;await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))})
   await page.screenshot({path:path.join(build,name+'.png'),omitBackground:true})
 }
 for(const [id,rgb,foil] of palettes){
    if(requested.size&&!requested.has(id))continue
    await page.evaluate(([id,rgb,foil])=>{
      const hue={Chocolate:'bb2034',MintChocolate:'008871',DarkChocolate:'81376a',WhiteChocolate:'2e9f87'}[id]||rgb
      const tone=k=>'#'+hue.match(/../g).map(x=>Math.round(parseInt(x,16)*k).toString(16).padStart(2,'0')).join('')
      flavors[id]=['','C H O C O L A T E B A R S',tone(1),tone(.59),tone(.37),'#fff2c1','#'+foil]
      document.body.innerHTML=lid({w:1212,ids:[id]})
    },[id,rgb,foil])
    await snap(id+'Box')
    await page.evaluate(id=>{media.marks[id]='';document.body.innerHTML=cuff(id,false).replace(/<image[^>]+>/,'')},id)
    await snap(id+'Cuff',141,606)
 }
 if(requested.size&&!requested.has('Chocolate'))return
 for(const [edition,w,h] of [['Full',1330,477],['Kit',1130,525],['Refill',888,517],['Half',829,544],['Right',785,540],['Wide',2020,505],['Panorama',2310,497],['Banner',3050,499]]){
    await page.evaluate(([edition,w,h])=>{
       const m={w,h:h+90,top:78,l:true,r:true,pad:['Kit','Refill'].includes(edition),d:{device:['Half','Right'].includes(edition)?'left':'ansi'}}
       document.body.innerHTML=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 86 ${w} ${h}"><defs>${stock()}</defs>${scene(m)}</svg>`
       document.querySelector('ellipse').remove()
       // Account for the sealed lip and the ragged edge of the open end.
       const svg=document.querySelector('svg')
       if(edition==='Full')svg.setAttribute('viewBox','0 86 1388 477')
       if(edition==='Half'||edition==='Right')svg.setAttribute('viewBox',`0 58 ${w} ${h+27}`)
    },[edition,w,h])
    await snap('ChocolateCover'+edition,w,h)
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)})

