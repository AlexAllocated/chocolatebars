"""ChocolateBars concept. Model a side-view hollow confection, facing the cable."""
import bpy as b, math, sys, os, json
from math import pi,cos,sin,sqrt
from mathutils import Vector
from pathlib import Path
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene
which,flavor,width,samples=sys.argv[sys.argv.index('--')+1:]
W=int(width); H=W//2
s.render.engine='CYCLES'
s.cycles.samples=int(samples)
s.cycles.max_bounces=5
s.cycles.use_denoising=True
s.cycles.use_adaptive_sampling=True
s.cycles.adaptive_threshold=.016
pref=b.context.preferences.addons['cycles'].preferences
pref.compute_device_type='CUDA';pref.refresh_devices()
if any(d.type=='CUDA' for d in pref.devices):
    for d in pref.devices:d.use=(d.type=='CUDA')
    s.cycles.device='GPU'
s.render.resolution_x=W;s.render.resolution_y=H;s.render.resolution_percentage=100
s.render.film_transparent=True
s.render.image_settings.file_format='PNG'
s.render.image_settings.color_mode='RGBA'
s.view_settings.view_transform='AgX'
s.view_settings.look='AgX - Medium High Contrast'
s.view_settings.exposure=.15
world=b.data.worlds.new('Softbox');s.world=world;world.use_nodes=True
world.node_tree.nodes['Background'].inputs['Color'].default_value=(.59,.48,.49,1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value=.34
def link(o):
    s.collection.objects.link(o);return o
def mat(name,color,rough=.36,metal=0,texture=.0):
    m=b.data.materials.new(name);m.use_nodes=True
    nodes=m.node_tree.nodes;links=m.node_tree.links
    bs=nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Coat Weight'].default_value=.09 if not metal else .21
    bs.inputs['Coat Roughness'].default_value=rough
    if texture:
        noise=nodes.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=115;noise.inputs['Detail'].default_value=3
        bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=texture;bump.inputs['Distance'].default_value=.003
        links.new(noise.outputs[0],bump.inputs['Height']);links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    return m
# The silk uses the accent from each flavor's printed carton. The highlight
# thread stays in the same hue as the silk even under the warm studio lights.
recipes={
'milk':((.087,.023,.011),(.112,.033,.016)),
'berry':((.073,.021,.013),(.121,.034,.02)),
'mint':((.049,.018,.012),(.078,.028,.019)),
'cream':((.73,.443,.217),(.91,.66,.355)),
}
def silk_color(value):
    return tuple(((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in bytes.fromhex(value[1:]))
bodyC,capC,ribbonC,_=json.loads(Path('recipes.json').read_text())[flavor]
sample={'Chocolate':'milk','MintChocolate':'mint','WhiteChocolate':'cream','DarkChocolate':'berry'}.get(flavor)
if sample:
    bodyC,capC=recipes[sample]
    ribbonC=silk_color(dict(milk='#bb2034',mint='#007953',cream='#83d7c1',berry='#81376a')[sample])
edgeC=tuple(.19+.81*v for v in ribbonC)
cocoa=mat('Tempered chocolate',bodyC,.407,0,.32)
face=mat('Milk center',capC,.369,0,.33)
dark=mat('Ganache',(.027,.006,.003),.39)
bitter=mat('Shadow',(bodyC[0]*.43,bodyC[1]*.38,bodyC[2]*.37),.35)
cream=mat('White chocolate',(.96,.672,.341),.32)
toffee=mat('Caramel',(.56,.19,.047),.33)
eye=mat('Glossy candy',(.009,.002,.0018),.14)
spark=mat('Fondant',(1,.92,.72),.23)
inner=mat('Strawberry chocolate',(.57,.129,.076),.38)
silk=mat('Bow',ribbonC,.34,.27,.13)
fold=mat('Bow hem',edgeC,.26,.23)
gold=mat('Foil',(.92,.453,.077),.245,.79,.11)
def addmesh(name,verts,faces,m,smooth=True):
    mesh=b.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    ob=link(b.data.objects.new(name,mesh));ob.data.materials.append(m)
    for p in mesh.polygons:p.use_smooth=smooth
    return ob
def ball(name,loc,rad,m,rot=0):
    b.ops.mesh.primitive_uv_sphere_add(segments=50,ring_count=32,location=loc)
    obj=b.context.object;obj.name=name;obj.scale=rad;obj.rotation_euler.z=rot;obj.data.materials.append(m)
    for p in obj.data.polygons:p.use_smooth=True
    return obj
def cord(name,arr,r,m,cyclic=False):
    path=b.data.curves.new(name,'CURVE');path.dimensions='3D';path.resolution_u=16
    path.bevel_depth=r;path.bevel_resolution=6;path.use_fill_caps=True
    sp=path.splines.new('BEZIER');sp.bezier_points.add(len(arr)-1);sp.use_cyclic_u=cyclic
    for p,co in zip(sp.bezier_points,arr):
        p.co=co[:3];p.handle_left_type=p.handle_right_type='AUTO'
        if len(co)>3:p.radius=co[3]
    o=link(b.data.objects.new(name,path));o.data.materials.append(m);return o
def spow(v,p):return math.copysign(abs(v)**p,v)
def revolve(name,cx,cy,rx,ry,rings,m,n=3.3,turn=0,k=96):
    v=[];f=[]
    for i,(r,z) in enumerate(rings):
        for a in range(k):
            t=a*2*pi/k
            x=r*rx*spow(cos(t),2/n);y=r*ry*spow(sin(t),2/n)
            v.append((cx+cos(turn)*x-sin(turn)*y,cy+sin(turn)*x+cos(turn)*y,z))
            if i:
                j=i*k+a;l=i*k+(a+1)%k;f.append((j-k,l-k,l,j))
    f.append(tuple(reversed(range(k))))
    f.append(tuple(range(len(v)-k,len(v))))
    return addmesh(name,v,f,m)
def contour(name,cx,cy,w,h,z,r,m,corner=.18):
    coords=[]
    for i in range(4):
        a=(i*.5)*pi
        for j in range(10):
            t=a+j*pi/20
            x=math.copysign(w*.5-corner,cos(a+.45))+corner*cos(t)
            y=math.copysign(h*.5-corner,sin(a+.45))+corner*sin(t)
            coords.append((cx+x,cy+y,z))
    return cord(name,coords,r,m,True)
def box(name,x,y,z,w,h,d,r,m):
    b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=b.context.object;o.name=name
    o.dimensions=(w,h,d);b.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m)
    bevel=o.modifiers.new('Rounded mold','BEVEL');bevel.width=r;bevel.segments=7;bevel.harden_normals=True
    o.modifiers.new('Satin normals','WEIGHTED_NORMAL')
    return o
def lamp(name,point,energy,color,size,h,aim=(0,0,0)):
    l=b.data.lights.new(name,'AREA');l.shape='RECTANGLE';l.size=size;l.size_y=h;l.energy=energy;l.color=color
    obj=link(b.data.objects.new(name,l));obj.location=point
    obj.rotation_euler=(Vector(aim)-obj.location).to_track_quat('-Z','Y').to_euler()
lamp('Storefront',(-4.7,5.3,6.8),820,(1,.878,.76),5,3.1)
lamp('Cream rim',(2.8,4.3,-1.1),1000,(1,.72,.43),5.8,1.4)
lamp('Silk strip',(5,.35,5.8),358,(1,.85,.78),1.9,5)
lamp('Bounce',(-2.9,-4.8,4.7),220,(1,.64,.54),5,4)
lamp('Edge',(-5,1.6,-1),310,(.82,.91,1),1,4)
# Side-on silhouette with the large ear sculpted in relief. Interior coordinates in key widths.
model=which
shorten={'2':1.64,'3':1.12,'4':1.5,'6':.52,'ring':.44,'hex':.42,'9':.86}.get(model,0)
# Align the shared tablet die with the flat portion of the mouse shell.
# The shoulder starts just inside it and the crown sits above the highest point.
def pt(x,y,z=0):
    return (x,-y,1.006+z)

recipe=flavor
exec(Path(__file__).with_name("caps.py").read_text())
shell=cocoa
ear_center=inner
if recipe=="IceCream":
    shell=mat("Cocoa cookie",baseColor,.63)
    frozen_slab(shell,-.48,.46)
    ear_center=filling
elif recipe=="Smores":
    shell=mat("Graham cracker",waferColor)
    graham_cracker(shell)
    ear_center=filling
elif recipe=="CookiesCream":
    shell=mat("Cookies and cream",bodyC,.39,0,.17)
    cookies_and_cream(shell)
    ear_center=filling
elif recipe=="PeppermintBark":
    shell=mat('Peppermint bark',bodyC,.394,0,.25)
    peppermint_bark(shell,.38,.15)
    cocoa=wall
    ear_center=mat("Candy cane",(.59,.009,.021),.34)
elif recipe=="Neapolitan":
    shell=mat('Three chocolate pours',bodyC,.395,0,.25)
    pour_bands(shell,.5,-.5)
    cocoa=pours["Strawberry"][1]
    face=pours["Vanilla"][4]
    ear_center=pours["Vanilla"][2]
elif recipe=="MintChocolate":
    shell=mat("Crème de menthe",bodyC,.385,0,.18)
    creme_de_menthe(shell,.14,.54,.745)
    ear_center=mat("Mint filling",(.22,.68,.39),.32)
elif recipe not in ("Chocolate","DarkChocolate","Caramel","WhiteChocolate"):
    ear_center=filling

def tile(num,cx,cy,w,h,band="Cocoa"):
    cap(cx-w/2,-cy-h/2,w,h,str(num),scale=min(1,h/.86),band=band)

def mouse():
    # Tempered piping at the back as a curled tail.
    path=[(2.35,-1.23,-.22),(3.44,-1.39,-.20),(4.19,-1.04,-.13),(4.48,-.36,-.03),
          (4.31,.26,.05,.92),(3.92,.42,.12,.86),(3.67,.18,.24,.74),(3.79,-.09,.27,.58),(3.99,-.12,.28,.23)]
    path=[(p[0]-shorten,*p[1:]) for p in path]
    cord('Curl',path,.153,wall if recipe=='Neapolitan' else cocoa)
    ball('Tail tip',path[-1][:3],(.036,)*3,wall if recipe=='Neapolitan' else cocoa)
    revolve('Body',.99-shorten*.5,-.012,2.57-shorten*.5,1.97,[(.45,-1.03),(.76,-.86),(.918,-.60),(.977,-.34),(1,0),(.994,.25),(.966,.49),(.915,.72),(.841,.9),(.77,1.02),(.6,1.05),(.24,1.055)],shell,3.4)
    # Paws with relief toes
    for j,(x,y) in enumerate([(-1.42,-1.68),(2.38-shorten,-1.77)]):
        ball('Hind leg' if j else 'Front leg',(x+.13,y+.17,.52),(.61,.55,.42),wall if recipe=='Neapolitan' else cocoa)
        ball('Paw',(x-.14,y-.13,.75),(.59,.285,.37),face)
        for i in range(2):
            ball('Toe',(x-.53+i*.194,y-.166,.943),(.155,.212,.163),face,-.48)
    # Head and far ear
    ball('Far ear',(-2.89,1.34,-.3),(.66,.74,.29),cocoa,.3)
    ball('Far ear relief',(-2.93,1.385,-.08),(.49,.56,.182),bitter,.3)
    # Tapered snout and raised cheek
    sections=[(-4.00,-.45,.105),(-3.85,-.44,.31),(-3.6,-.36,.54),(-3.35,-.22,.79),
        (-3.1,-.08,1.03),(-2.8,.0,1.25),(-2.5,.018,1.365),(-2.18,0,1.4),
        (-1.86,-.03,1.34),(-1.58,-.055,1.234),(-1.29,-.12,1.045),(-.85,-.14,.75)]
    n=56;v=[];f=[]
    for i,(x,y,r) in enumerate(sections):
        for j in range(n):
            a=2*pi*j/n;v.append((x,y+r*cos(a),r*.835*sin(a)+.195))
            if i:
                h=i*n+j;q=i*n+(j+1)%n;f.append((h-n,q-n,q,h))
    f+=[tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))]
    head=addmesh('Head',v,f,cocoa);sub=head.modifiers.new('Curved nose','SUBSURF');sub.render_levels=2
    ball('Muzzle',(-3.40,-.48,.635),(.566,.448,.365),face,-.02)
    ball('Truffle nose',(-3.989,-.382,.608),(.232,.203,.233),dark,.09)
    ball('Shine',(-4.044,-.311,.818),(.052,.026,.024),cream,.51)
    ball('Eye rim',(-2.965,.225,1.035),(.305,.369,.15),bitter,-.16)
    ball('Eye',(-2.979,.223,1.096),(.249,.31,.185),eye,-.16)
    ball('Catchlight',(-3.047,.341,1.258),(.069,.08,.041),spark,.17)
    ball('Glint',(-2.891,.163,1.269),(.025,.025,.022),cream,.19)
    cord('Brow',[(-3.176,.68,.882,.1),(-3.01,.795,.879),(-2.856,.782,.99,.2)],.052,dark)
    cord('Smile',[(-3.82,-.545,.85,.38),(-3.61,-.726,.922,.88),(-3.36,-.757,.966,.91),(-3.14,-.58,1.016,.9),(-3.123,-.53,1.04,.15)],.038,dark)
    for x,y,z in [(-3.638,-.385,.968),(-3.47,-.466,1.001),(-3.543,-.315,.965)]:ball('Freckle',(x,y,z),(.040,)*3,bitter)
    for i in range(3):
        cord('Whisker',[(-3.27,-.49+i*.09,1.035,.15),(-2.95,-.46+i*.098,1.136),(-2.55,-.68+i*.176,1.328,.06)],.019,toffee)
    # A ribbon swept behind the near ear with metallic piping.
    for dx in [-.10,0,.10]:
        cord('Collar',[(-1.45+dx,.66,.82),(-1.39+dx,-.19,1.141),(-1.58+dx,-.91,1.018),(-1.89+dx,-1.409,.74)],.167,silk)
    for dx in [-.174,.174]:
        cord('Gold stitch',[(-1.45+dx,.66,.95),(-1.39+dx,-.19,1.29),(-1.58+dx,-.91,1.164),(-1.89+dx,-1.409,.88)],.015,gold)
    # Scalloped shell ear
    ear=(-1.931,1.181,.823,.94)
    revolve('Ear',*ear,[(.42,.47),(.89,.69),(.992,.938),(1,1.17),(.967,1.29),(.90,1.36),(.827,1.391),(.73,1.358),(.658,1.257),(.59,1.18),(.46,1.141),(.16,1.087)],cocoa,2.06,-.36)
    revolve('Ear filling',*ear,[(.65,1.186),(.651,1.274),(.62,1.309),(.54,1.284),(.4,1.235),(.21,1.218)],ear_center,2.06,-.36)
    cord('Ear fold',[(-2.337,1.006,1.279,.38),(-2.07,.791,1.297),(-1.90,.971,1.29,.2)],.082,cocoa)
    for side in (-1,1):
        ball('Bow',(-1.765+.31*side,-1.207,1.191),(.36,.288,.162),silk,.23*side)
        cord('Pinch',[(-1.765+.121*side,-1.206,1.353,.12),(-1.765+.331*side,-1.16,1.348,.93),(-1.765+.55*side,-1.14,1.28,.12)],.032,fold)
    ball('Ribbon knot',(-1.77,-1.231,1.365),(.173,.182,.141),gold)
mouse()
slots=[]
cx=1.067-shorten*.5
for row in Path("plates.tsv").read_text().splitlines():
    plate,num,x,y,w,h,band=row.split()
    if plate!=model:continue
    x,y,w,h=map(float,(x,y,w,h))
    tile(num,x-shorten*.5,y,w,h,band)
    slots.append([int(num),x,y,w,h])
assert slots,model
if model in ("hex","ring"):
    ball('Truffle seal',(cx,0,1.09),(.542,.536,.176),bitter)
    cord('Swirl',[(cx+cos(t*.47)*(.4-t*.018),sin(t*.47)*(.4-t*.018),1.255-.002*abs(t-15)) for t in range(21)],.042,cream)
cam=b.data.cameras.new('Side elevation');cam.type='ORTHO';cam.ortho_scale=9.6
s.camera=link(b.data.objects.new('Side',cam));s.camera.location=(.2-shorten*.5,0,13)
dest=Path(os.getcwd())/('mouse-'+flavor+'-'+which)
dest.with_suffix('.json').write_text(json.dumps(slots))
s.render.filepath=str(dest.with_suffix('.png'))
b.ops.render.render(write_still=True)
