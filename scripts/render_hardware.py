"""Run with Linux Blender in background mode. Bake hardware against the live Lua layout."""
import bpy, json, math, subprocess, sys
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[1]
args=sys.argv[sys.argv.index("--")+1:]
OUT=Path(args[0]); OUT.mkdir(parents=True,exist_ok=True)
flavor=args[1]
wrapped=args[2]=="wrapped"
# Linear-light colors for the slab, molded face, wrapper and surface finish.
recipes={
    "Chocolate": ((.066,.019,.008),(.084,.025,.010),(.36,.042,.052),.43),
    "DarkChocolate": ((.023,.009,.006),(.031,.012,.008),(.125,.025,.080),.32),
    "WhiteChocolate": ((.48,.350,.198),(.78,.64,.419),(.055,.215,.161),.40),
    "PeanutButter": ((.235,.103,.031),(.345,.161,.055),(.47,.11,.027),.48),
    "CookiesCream": ((.39,.331,.253),(.755,.704,.618),(.045,.153,.276),.44),
    "Caramel": ((.094,.034,.012),(.123,.047,.016),(.43,.183,.036),.36),
}
src="""local h={}; assert(loadfile('Layouts.lua'))('HandCaster',h)
for _,id in ipairs(h.layoutOrder) do local l=h.layouts[id]; for _,k in ipairs(l.keys) do print(id,l.width,l.height,k.id,k.x,k.y,k.w,k.h) end end"""
layouts={}
for row in subprocess.check_output(["lua5.1","-"],input=src,text=True,cwd=ROOT).splitlines():
    name,w,h,key,x,y,kw,kh=row.split()
    layouts.setdefault(name,[float(w),float(h),[]])[2].append((key,*map(float,(x,y,kw,kh))))

(OUT/"layouts.json").write_text(json.dumps(layouts))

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

def flavor_surface(surface,base_color):
    # Object-space coordinates continue across the slab and travel with each
    # moving key. Crumbs and ribbons stay on the same spot during a press.
    if flavor not in ("CookiesCream","PeanutButter","Caramel"):
        return
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    coords=nodes.new("ShaderNodeTexCoord").outputs["Object"]
    if flavor=="Caramel":
        pattern=nodes.new("ShaderNodeTexWave")
        pattern.bands_direction="DIAGONAL"
        pattern.inputs["Scale"].default_value=.24
        pattern.inputs["Distortion"].default_value=13
        pattern.inputs["Detail Scale"].default_value=1.25
        stops=[(0,base_color),(.84,base_color),(.92,(.21,.084,.026)),(.985,(.295,.134,.043)),(1,(.26,.105,.03))]
    else:
        pattern=nodes.new("ShaderNodeTexNoise")
        if flavor=="CookiesCream":
            pattern.inputs["Scale"].default_value=4.3
            pattern.inputs["Detail"].default_value=1.6
            stops=[(0,(.025,.013,.010)),(.289,(.047,.028,.019)),(.319,(.135,.088,.053)),(.348,base_color),(1,base_color)]
        else:
            pattern.inputs["Scale"].default_value=1.7
            pattern.inputs["Distortion"].default_value=2.1
            stops=[(0,(.12,.046,.016)),(.38,(.20,.072,.018)),(.54,base_color),(.67,(.46,.235,.083)),(1,base_color)]
    link(coords,pattern.inputs["Vector"])
    ramp=nodes.new("ShaderNodeValToRGB")
    elements=ramp.color_ramp.elements
    elements.remove(elements[1])
    for i,(position,color) in enumerate(stops):
        element=elements[0] if i==0 else elements.new(position)
        element.position=position; element.color=(*color,1)
    link(pattern.outputs["Fac"],ramp.inputs["Fac"])
    link(ramp.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])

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
def chocolate_piece(x,y,w,h,mat):
    # Broad sloping shoulders and a shallow impression on the flat face are
    # the profile of a molded chocolate square. Keep its base inside the key.
    levels=[]
    for inset,z,r in [(0,.28,.075),(.025,.34,.065),(.145,.56,.055),
                       (.17,.58,.052),(.195,.565,.048)]:
        levels.append((rounded(x+w*inset,y+h*inset,w*(1-2*inset),h*(1-2*inset),r),z))
    return solid("Molded chocolate segment",levels,mat,.014)

def torn_wrapper(edge,outer,z,paper,foil):
    # The two polygons share the outside contour. The foil peeks out along
    # the torn edge, as on the ChocolateBars emblem.
    plate("Exposed foil",edge+outer,z,.028,foil,.009)
    inset=[(x-.075,y+.08) for x,y in edge]
    plate("Torn red paper",inset+outer,z+.028,.022,paper,.009)

def cocoa_seal(cx,cy,size,z,foil):
    # Two gold lobes leave the crooked crease of a cacao bean in the paper.
    angle=math.radians(28)
    def place(x,y):
        return (cx+size*(x*math.cos(angle)-y*math.sin(angle)),
                cy+size*(x*math.sin(angle)+y*math.cos(angle)))
    for side in (-1,1):
        outer,inner=[],[]
        for i in range(21):
            t=i/20
            spread=math.sin(math.pi*t)
            outer.append(place(side*.28*spread**.66,t-.5))
            if 0<i<20:
                crease=.07*math.sin(2*math.pi*t)+side*.046*spread
                inner.append(place(crease,t-.5))
        plate("Cocoa bean foil stamp",outer+list(reversed(inner)),z,.012,foil,.004)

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
    sc.view_settings.look="AgX - Medium High Contrast"
    sc.view_settings.exposure=-.26
    sc.render.filepath=str(OUT/(name+".png"))
    return sc

def keyboard_perimeter(keys, margin):
    # Trace the outside of the four staggered rows, including the shorter bottom row.
    rows={}
    for _,x,y,kw,kh in keys:
        rows.setdefault(y,[]).append((x,x+kw,y+kh))
    left,right=[],[]
    ordered=sorted(rows.items())
    for index,(y,spans) in enumerate(ordered):
        outer_left=min(start for start,_,_ in spans)-margin
        outer_right=max(end for _,end,_ in spans)+margin
        bottom=max(base for _,_,base in spans)
        top=y-margin if index==0 else y-.015
        base=bottom+margin if index==len(ordered)-1 else bottom+.015
        left.extend([(outer_left,top),(outer_left,base)])
        right.extend([(outer_right,top),(outer_right,base)])
    return [left[0],*right,*reversed(left[1:])]

def build(name,w,h,keys):
    sc=scene(name,w,h)
    strokes=[]
    def actuator(obj,depth=.21,travel=.065):
        strokes.append((obj,depth,travel))
    slab,face,wrapper_color,roughness=recipes[flavor]
    # Preserve the original milk recipe while giving the other flavors an
    # equally close tonal match between the slab and its molded controls.
    well_rgb=(.073,.024,.012) if flavor=="Chocolate" else tuple(v*.89 for v in slab)
    mod_rgb=(.079,.023,.010) if flavor=="Chocolate" else tuple(v*.94 for v in face)
    trim_rgb=(.075,.022,.010) if flavor=="Chocolate" else tuple(v*.92 for v in face)
    chassis=material("Chocolate slab",slab,0,roughness,190)
    well=material("Snap grooves",well_rgb,0,.47)
    caps=material("Tempered chocolate",face,0,roughness,210)
    mods=material("Molded buttons",mod_rgb,0,roughness)
    rubber=material("Chocolate trim",trim_rgb,0,.44)
    for surface,color in [(chassis,slab),(well,well_rgb),(caps,face),(mods,mod_rgb),(rubber,trim_rgb)]:
        flavor_surface(surface,color)
    brass=material("Warm foil",(.80,.67,.47),.72,.34)
    paper=material("Wrapper paper",wrapper_color,.04,.46,140)
    if name=="Palm":
        outer=[(.58,5.01),(1.35,4.66),(4.69,4.59),(5.43,4.92),(5.55,7.58),(5.32,8.2),(4.90,8.60),(4.08,8.78),(2.04,8.78),(1.22,8.53),(.64,8.08),(.44,7.55)]
        plate("Palm rest frame",outer,0,.30,chassis,.13)
        inset=[(2.98+(x-2.98)*.92,6.66+(y-6.66)*.92) for x,y in outer]
        plate("Cushion",inset,.24,.28,paper if wrapped else rubber,.19)
        if wrapped:
            edge=[(1.25,5.76),(1.57,5.91),(1.93,5.79),(2.26,6.02),(2.64,5.90),
                  (3.04,6.16),(3.36,6.02),(3.80,6.25),(4.15,6.11),(4.65,6.32)]
            cocoa_seal(3.04,6.70,.84,.528,brass)
            plate("Fold in the wrapper",edge+[(x,y+.09) for x,y in reversed(edge)],.522,.016,brass,.007)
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
                    actuator(plate("Angled thumb actuator",xy,.28,.29,mods,.075),.20,.045)
                else: actuator(chocolate_piece(x,y,kw,kh,caps))
            elif key=="THUMB": actuator(plate("Thumb switch",rounded(x,y,kw,kh,.32),.28,.23,mods,.09),.17,.045)
        plate("Wheel channel",rounded(4.76,3.39,.79,1.42,.23),.28,.035,well,.06)
        center=4.09
        for i in range(23):
            y=3.46+i*.056
            arch=math.sqrt(max(0,1-((y-center)/.69)**2))
            half=.275+.055*arch
            actuator(plate("Wheel knurl",rounded(5.15-half,y,half*2,.047,.018),.31,.10+.39*arch,rubber,.011),.09,.028)
        for x in (4.75,5.52):
            plate("Wheel guide",rounded(x,3.60,.035,.94,.012),.29,.11,chassis,.008)
        cx,cy=6.78,4.21
        disk(cx,cy,1.00,.252,.065,well); disk(cx,cy,.94,.30,.08,chassis)
        disk(cx,cy,.85,.38,.10,rubber)
        for i in range(8):
            a=i*math.pi/4
            poly=[(cx+r*math.cos(a+b),cy+r*math.sin(a+b)) for r,b in [(.32,-.29),(.78,-.34),(.83,0),(.78,.34),(.32,.29)]]
            actuator(plate("Directional rocker",poly,.47,.09,mods,.03),.055,.022)
        disk(cx,cy,.32,.48,.135,caps); disk(cx,cy,.23,.597,.025,well)
        indicator=brass if wrapped else caps
        for i in range(3): plate("Indicator",rounded(5.88+i*.18,2.0,.083,.19,.036),.25,.025,indicator,.01)
        if wrapped:
            torn_wrapper([(.18,.66),(.46,.60),(.71,.69),(.96,.50),(1.24,.54),(1.55,.35)],
                         [(1.48,.31),(.40,.44),(.18,.51)],.293,paper,brass)
    else:
        perimeter=keyboard_perimeter(keys,.17)
        if wrapped:
            # Fill the empty left margin below the staggered rows with a
            # folded wrapper corner. The tear never crosses a clickable key.
            right_edge=perimeter[1:1+len(perimeter)//2]
            slab=[(.04,perimeter[0][1]),*right_edge,(.04,right_edge[-1][1])]
            plate("Breakaway slab",slab,-.11,.38,chassis,.055)
            torn_wrapper([(.11,1.49),(.36,1.83),(.29,1.98),(.57,2.20),(.50,2.35),
                          (.78,2.69),(.72,2.86),(.91,3.10),(.88,3.23),(1.23,3.58),
                          (1.15,3.73),(1.40,4.09),(1.41,h-.09)],
                         [(.10,h-.09)],.271,paper,brass)
            cocoa_seal(.55,h-.66,.53,.326,brass)
            for offset,length in [(.19,1.05),(.25,.95)]:
                plate("Wrapper crimp",rounded(.14,h-offset,length,.025,.012),.324,.013,paper,.005)
        else:
            plate("Bare chocolate slab",perimeter,-.11,.38,chassis,.055)
        for key,x,y,kw,kh in keys:
            actuator(chocolate_piece(x,y,kw,kh,caps))
    bpy.ops.render.render(write_still=True)
    if strokes:
        # Bake the same camera and stationary housing at the bottom of the stroke.
        # The HUD samples only the rectangle of each held control.
        for obj,depth,travel in strokes:
            obj.location.z-=depth
            obj.location.y-=travel
        pressed_tint=.78
        for surface in (caps,mods,rubber):
            base=surface.node_tree.nodes.get("Principled BSDF").inputs["Base Color"]
            if base.is_linked:
                for element in base.links[0].from_node.color_ramp.elements:
                    r,g,b,a=element.color
                    element.color=(r*pressed_tint,g*pressed_tint,b*pressed_tint,a)
            else:
                r,g,b,a=base.default_value
                base.default_value=(r*pressed_tint,g*pressed_tint,b*pressed_tint,a)
        sc.render.filepath=str(OUT/(name+"Down.png"))
        bpy.ops.render.render(write_still=True)

for name,(w,h,keys) in layouts.items(): build(name,w,h,keys)
build("Palm",8.15,8.92,[])
