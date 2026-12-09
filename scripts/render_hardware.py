"""Run with Linux Blender in background mode. Bake hardware against the live Lua layout."""
import bpy, math, subprocess, sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
OUT=Path(sys.argv[sys.argv.index("--")+1]); OUT.mkdir(parents=True,exist_ok=True)
src="""local h={}; assert(loadfile('Layouts.lua'))('HandCaster',h)
for _,id in ipairs(h.layoutOrder) do local l=h.layouts[id]; for _,k in ipairs(l.keys) do print(id,l.width,l.height,k.id,k.x,k.y,k.w,k.h) end end"""
layouts={}
for row in subprocess.check_output(["lua5.1","-"],input=src,text=True,cwd=ROOT).splitlines():
    name,w,h,key,x,y,kw,kh=row.split()
    layouts.setdefault(name,[float(w),float(h),[]])[2].append((key,*map(float,(x,y,kw,kh))))

def material(name,rgb,metal,rough,grain=0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb,1); p.inputs["Metallic"].default_value=metal
    p.inputs["Roughness"].default_value=rough
    if grain:
        noise=m.node_tree.nodes.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value=grain
        bump=m.node_tree.nodes.new("ShaderNodeBump"); bump.inputs["Strength"].default_value=.15; bump.inputs["Distance"].default_value=.013
        m.node_tree.links.new(noise.outputs["Fac"],bump.inputs["Height"]); m.node_tree.links.new(bump.outputs["Normal"],p.inputs["Normal"])
    return m

def rounded(x,y,w,h,r):
    r=min(r,w/2-.001,h/2-.001)
    pts=[]
    for cx,cy,angle in [(x+w-r,y+r,-90),(x+w-r,y+h-r,0),(x+r,y+h-r,90),(x+r,y+r,180)]:
        for n in range(7):
            a=math.radians(angle+n*15); pts.append((cx+math.cos(a)*r,cy+math.sin(a)*r))
    return pts

def solid(name,levels,material,bevel=.03):
    verts=[(x,-y,z) for pts,z in levels for x,y in pts]
    n=len(levels[0][0]); last=(len(levels)-1)*n
    faces=[tuple(range(n)),tuple(last+i for i in reversed(range(n)))]
    for l in range(len(levels)-1):
        for i in range(n):
            j=(i+1)%n; a=l*n
            faces.append((a+j,a+i,a+i+n,a+j+n))
    mesh=bpy.data.meshes.new(name); mesh.from_pydata(verts,[],faces); mesh.update()
    o=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(o); o.data.materials.append(material)
    if bevel:
        mod=o.modifiers.new("Machined edge","BEVEL"); mod.width=bevel; mod.segments=3
        norm=o.modifiers.new("Face normals","WEIGHTED_NORMAL"); norm.keep_sharp=True
    return o

def plate(name,xy,z,thickness,m,bevel=.03):
    return solid(name,[(xy,z),(xy,z+thickness)],m,bevel)
def disk(x,y,r,z,thickness,m,n=48):
    xy=[(x+r*math.cos(i*2*math.pi/n),y+r*math.sin(i*2*math.pi/n)) for i in range(n)]
    return plate("Turned detail",xy,z,thickness,m,min(.035,thickness*.25))
def keycap(x,y,w,h,mat):
    return solid("Dished keycap",[(rounded(x,y,w,h,.10),.29),(rounded(x+.025,y+.02,w-.05,h-.04,.10),.38),
        (rounded(x+.072,y+.033,w-.144,h-.16,.11),.58),(rounded(x+.12,y+.085,w-.24,h-.25,.12),.61),
        (rounded(x+.16,y+.125,w-.32,h-.33,.12),.593)],mat,.018)
def area(name,loc,power,size,color,target):
    light=bpy.data.lights.new(name,"AREA"); light.energy=power; light.shape="DISK"; light.size=size; light.color=color
    ob=bpy.data.objects.new(name,light); bpy.context.collection.objects.link(ob); ob.location=loc
    ob.rotation_euler=(Vector(target)-ob.location).to_track_quat("-Z","Y").to_euler()

def scene(name,w,h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.cycles.samples=18; sc.cycles.use_denoising=True
    sc.render.threads_mode="FIXED"; sc.render.threads=12; sc.render.film_transparent=True
    sc.world=bpy.data.worlds.new("Studio"); sc.world.use_nodes=True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value=(.42,.45,.51,1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value=.32
    cam=bpy.data.cameras.new("Plan"); obj=bpy.data.objects.new("Plan",cam); sc.collection.objects.link(obj)
    obj.location=(w/2,-h/2,20); obj.rotation_euler=(0,0,0); cam.type="ORTHO"; cam.ortho_scale=max(w,h); sc.camera=obj
    long=1500 if name=="ansi" else (1100 if name=="right" else 850)
    sc.render.resolution_x=round(long*w/max(w,h)); sc.render.resolution_y=round(long*h/max(w,h)); sc.render.resolution_percentage=100
    target=(w/2,-h/2,0); area("Softbox",(w*.24,2,7),850,8,(1,.9,.76),target)
    area("Edge",(w+.7,-h*.55,4.5),550,6,(.59,.78,1),target)
    area("Fill",(w*.3,-h-3,7),370,8,(.83,.89,1),target)
    sc.view_settings.view_transform="AgX"
    sc.render.filepath=str(OUT/(name+".png"))
    return sc

def keyboard_perimeter(name,w,h,keys):
    if name=="ansi": return rounded(.015,.012,w-.03,h-.035,.23)
    # Follow the actual cut through the typing rows of the parent ANSI board.
    rows={}
    for _,x,y,kw,kh in keys:
        rows.setdefault(round(y,3),[]).append((x,x+kw))
    contour=[]
    ys=sorted(rows)
    for index,y in enumerate(ys):
        side=max(end for _,end in rows[y])+.14 if name=="left" else min(start for start,_ in rows[y])-.14
        y0=.03 if index==0 else y-.035
        y1=h-.035 if index==len(ys)-1 else ys[index+1]-.16
        contour.extend([(side,y0),(side,y1)])
    return ([(.025,.03)]+contour+[(.025,h-.035)]) if name=="left" else ([contour[0],(w-.025,.03),(w-.025,h-.035)]+list(reversed(contour[1:])))

def build(name,w,h,keys):
    sc=scene(name,w,h)
    chassis=material("Graphite anodized aluminum",(.066,.077,.093),.74,.34,160)
    well=material("Recessed switch plate",(.018,.020,.024),.38,.45)
    caps=material("Charcoal PBT",(.041,.048,.059),.14,.36,115)
    mods=material("Slate PBT",(.044,.053,.067),.14,.38,110)
    brass=material("Champagne anodizing",(.46,.27,.092),.78,.30)
    rubber=material("Embossed elastomer",(.029,.036,.042),.03,.58,150)
    screw=material("Black chrome",(.085,.093,.097),.92,.20)
    if name=="Palm":
        outer=[(.58,5.01),(1.35,4.66),(4.69,4.59),(5.43,4.92),(5.55,7.58),(5.32,8.2),(4.90,8.60),(4.08,8.78),(2.04,8.78),(1.22,8.53),(.64,8.08),(.44,7.55)]
        plate("Palm rest frame",outer,0,.30,chassis,.13)
        inset=[(2.98+(x-2.98)*.92,6.66+(y-6.66)*.92) for x,y in outer]
        plate("Cushion",inset,.24,.28,rubber,.19)
        for i in range(8):
            plate("Grip flute",rounded(1.38+i*.38,6.99,.033,.64,.014),.514,.012,well,.005)
    elif name=="tartarus":
        shell=[(.07,.64),(.20,.41),(2.38,.11),(5.47,.04),(5.73,.22),(5.77,1.74),(6.20,1.78),(7.29,2.26),(7.80,3.18),(8.02,4.62),(7.86,5.14),(8.02,5.73),(7.45,6.52),(6.09,6.58),(5.62,6.01),(5.29,5.40),(4.69,5.15),(2.16,5.14),(1.19,5.42),(.67,4.96),(.44,3.84)]
        plate("Contoured chassis",shell,-.04,.29,chassis,.115)
        deck=[(.25,.74),(.34,.53),(2.27,.30),(5.41,.18),(5.54,.35),(5.51,4.90),(4.98,5.00),(2.18,4.98),(1.24,5.20),(.83,4.81)]
        plate("Finger well",deck,.23,.05,well,.05)
        for key,x,y,kw,kh in keys:
            if key.startswith("K"):
                if key=="K20":
                    cx,cy=x+kw/2,y+kh/2
                    a=math.radians(-15)
                    xy=[(cx+(px-cx)*math.cos(a)-(py-cy)*math.sin(a),cy+(px-cx)*math.sin(a)+(py-cy)*math.cos(a))
                        for px,py in rounded(x+.04,y+.07,kw-.08,kh-.14,.20)]
                    plate("Angled thumb actuator",xy,.28,.29,mods,.075)
                else: keycap(x,y,kw,kh,caps)
            elif key=="THUMB": plate("Thumb switch",rounded(x,y,kw,kh,.32),.28,.23,mods,.09)
        plate("Wheel channel",rounded(4.76,3.39,.79,1.42,.23),.28,.035,well,.06)
        center=4.09
        for i in range(23):
            y=3.46+i*.056
            arch=math.sqrt(max(0,1-((y-center)/.69)**2))
            half=.275+.055*arch
            plate("Wheel knurl",rounded(5.15-half,y,half*2,.047,.018),.31,.10+.39*arch,rubber,.011)
        for x in (4.75,5.52):
            plate("Wheel guide",rounded(x,3.60,.035,.94,.012),.29,.11,chassis,.008)
        cx,cy=6.78,4.21
        disk(cx,cy,1.00,.252,.065,well); disk(cx,cy,.94,.30,.08,chassis)
        disk(cx,cy,.85,.38,.10,rubber)
        for i in range(8):
            a=i*math.pi/4
            poly=[(cx+r*math.cos(a+b),cy+r*math.sin(a+b)) for r,b in [(.32,-.29),(.78,-.34),(.83,0),(.78,.34),(.32,.29)]]
            plate("Directional rocker",poly,.47,.09,mods,.03)
        disk(cx,cy,.32,.48,.135,caps); disk(cx,cy,.23,.597,.025,well)
        for i in range(3): plate("Indicator",rounded(5.88+i*.18,2.0,.083,.19,.036),.25,.025,brass,.01)
        for x,y in [(5.40,.27),(5.40,4.90),(7.76,5.65)]: disk(x,y,.069,.245,.032,screw)
    else:
        perimeter=keyboard_perimeter(name,w,h,keys)
        plate("Chamfered chassis",perimeter,-.11,.36,chassis,.10)
        inset=rounded(.12,.11,w-.24,h-.22,.16) if name=="ansi" else [(w/2+(x-w/2)*.985,h/2+(y-h/2)*.968) for x,y in perimeter]
        plate("Plate insert",inset,.24,.035,well,.035)
        for key,x,y,kw,kh in keys:
            if key in ("F","J","NUMPAD5"):
                plate("Homing ridge",rounded(x+kw*.34,y+kh*.71,kw*.32,.033,.015),.602,.019,caps,.008)
        for key,x,y,kw,kh in keys:
            keycap(x,y,kw,kh,caps if len(key)==1 or key.startswith("NUMPAD") else mods)
        if name in ("ansi","right"):
            for i in range(3): disk(w-2.56+i*.32,.64,.065,.274,.022,brass if i==0 else screw)
        for x in ((.12,w-.12) if name=="ansi" else (.12,) if name=="left" else (w-.12,)):
            for y in (.11,h-.12): disk(x,y,.050,.246,.025,screw)
    bpy.ops.render.render(write_still=True)

for name,(w,h,keys) in layouts.items(): build(name,w,h,keys)
build("Palm",8.15,8.92,[])
