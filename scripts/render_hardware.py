"""Run with Linux Blender in background mode. Bake hardware against the live Lua layout."""
import bpy, json, math, subprocess, sys
from pathlib import Path
from mathutils import Matrix, Vector
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"scripts"))
from wrapper_outline import PEPPERMINT_FREQUENCY, keyboard_lip, keyboard_paper_edge
args=sys.argv[sys.argv.index("--")+1:]
OUT=Path(args[0]); OUT.mkdir(parents=True,exist_ok=True)
flavor=args[1]
wrapped=args[2]=="wrapped"
# Linear-light colors for the slab, molded face, wrapper and surface finish.
recipes={
    "Chocolate": ((.066,.019,.008),(.084,.025,.010),(.36,.042,.052),.43),
    "DarkChocolate": ((.023,.009,.006),(.031,.012,.008),(.125,.025,.080),.32),
    "WhiteChocolate": ((.31,.190,.090),(.86,.735,.53),(.055,.215,.161),.58),
    "PeanutButter": ((.092,.032,.013),(.57,.282,.092),(.47,.11,.027),.57),
    "PeanutCups": ((.092,.032,.013),(.57,.282,.092),(.47,.11,.027),.57),
    "CookiesCream": ((.235,.195,.166),(.49,.435,.372),(.045,.153,.276),.63),
    "MintChocolate": ((.048,.024,.019),(.035,.016,.012),(.014,.14,.085),.52),
    "ChocolateOrange": ((.092,.039,.019),(.076,.027,.014),(.58,.132,.014),.50),
    "ChocolateCherry": ((.092,.026,.033),(.076,.021,.027),(.32,.017,.052),.51),
    "Caramel": ((.094,.034,.012),(.123,.047,.016),(.43,.183,.036),.36),
    "Smores": ((.10,.045,.020),(.058,.020,.010),(.075,.126,.232),.49),
    "Honeycomb": ((.072,.034,.018),(.032,.017,.010),(.51,.275,.036),.53),
    "Ruby": ((.32,.101,.144),(.65,.246,.317),(.23,.043,.133),.42),
    "Pistachio": ((.21,.148,.066),(.42,.52,.215),(.225,.24,.066),.57),
    "Wafer": ((.090,.043,.025),(.058,.025,.014),(.113,.182,.285),.50),
    "BirthdayCake": ((.47,.330,.212),(.84,.695,.505),(.235,.14,.43),.54),
    "RedVelvet": ((.135,.024,.029),(.132,.015,.024),(.62,.449,.303),.61),
    "Ube": ((.077,.024,.116),(.056,.009,.113),(.46,.47,.52),.55),
    "Pretzel": ((.054,.022,.011),(.074,.025,.011),(.52,.317,.12),.41),
    "Neapolitan": ((.072,.026,.015),(.064,.024,.014),(.16,.34,.31),.53),
    "Espresso": ((.017,.008,.006),(.021,.011,.009),(.46,.153,.057),.37),
    "PeppermintBark": ((.19,.09,.055),(.85,.73,.59),(.46,.025,.045),.54),
    "Brownie": ((.039,.013,.010),(.028,.007,.005),(.14,.016,.041),.46),
    "Macadamia": ((.31,.181,.10),(.70,.52,.31),(.067,.239,.251),.55),
    "Coconut": ((.068,.033,.021),(.052,.022,.015),(.113,.246,.148),.47),
    "IceCream": ((.042,.014,.008),(.065,.023,.012),(.145,.583,.81),.65),
}

# Each ring defines an inset, a height and the material of the exposed side.
# The tops use a single smooth material so patterns stay outside the legend field.
layer_profiles={
    "CookiesCream": [(0,.28,"edge"),(.024,.36,"edge"),(.052,.425,"filling"),(.073,.46,"edge"),(.095,.513,"face"),(.11,.552,"face")],
    "Smores": [(0,.28,"edge"),(.016,.34,"edge"),(.040,.38,"edge"),(.037,.405,"filling"),
               (.087,.485,"filling"),(.147,.505,"filling"),(.150,.543,"face"),(.17,.57,"face")],
    "Honeycomb": [(0,.28,"edge"),(.029,.36,"edge"),(.078,.505,"face"),(.106,.559,"face")],
    "Ruby": [(0,.28,"edge"),(.035,.353,"edge"),(.148,.532,"face"),(.182,.563,"face")],
    "Pistachio": [(.003,.28,"edge"),(.025,.35,"edge"),(.081,.435,"edge"),
                  (.097,.468,"filling"),(.138,.546,"face"),(.153,.562,"face")],
    "Wafer": [(0,.28,"edge"),(.024,.34,"edge"),(.060,.375,"filling"),(.082,.405,"edge"),
              (.118,.444,"filling"),(.135,.472,"edge"),(.146,.518,"face"),(.159,.56,"face")],
    "BirthdayCake": [(0,.28,"edge"),(.030,.34,"edge"),(.061,.414,"edge"),
                     (.077,.470,"filling"),(.093,.525,"face"),(.10,.552,"face")],
    "RedVelvet": [(0,.28,"edge"),(.035,.36,"edge"),(.070,.395,"edge"),(.125,.45,"filling"),
                  (.128,.487,"face"),(.157,.553,"face")],
    "Ube": [(0,.28,"edge"),(.025,.358,"edge"),(.097,.513,"face"),(.125,.56,"face")],
    "Pretzel": [(0,.28,"edge"),(.022,.365,"edge"),(.045,.453,"edge"),
                (.055,.463,"filling"),(.067,.498,"face"),(.115,.545,"face")],
    "Neapolitan": [(0,.28,"face"),(.028,.35,"face"),(.092,.51,"face"),(.12,.548,"face")],
    "Espresso": [(0,.28,"edge"),(.023,.34,"edge"),(.066,.397,"filling"),(.11,.473,"face"),(.16,.53,"face")],
    "PeppermintBark": [(0,.28,"edge"),(.025,.382,"edge"),(.059,.425,"filling"),(.09,.53,"face")],
    "Brownie": [(0,.28,"edge"),(.018,.351,"edge"),(.042,.433,"edge"),(.055,.488,"edge"),
               (.071,.502,"face"),(.078,.516,"filling"),(.094,.541,"face"),(.117,.555,"face")],
    "Macadamia": [(0,.28,"edge"),(.034,.354,"edge"),(.070,.412,"filling"),
                  (.082,.451,"filling"),(.117,.511,"face"),(.149,.567,"face")],
    "Coconut": [(0,.28,"edge"),(.033,.34,"edge"),(.059,.396,"filling"),(.155,.452,"filling"),(.18,.51,"face"),(.20,.55,"face")],
}
layer_colors={
    "IceCream": ((.047,.015,.006),(.94,.823,.62)),
    "CookiesCream": ((.36,.293,.24),(.040,.025,.018)),
    "Smores": ((.38,.177,.065),(.76,.625,.415)),
    "Honeycomb": ((.081,.036,.013),(.60,.265,.037)),
    "Ruby": ((.264,.082,.104),(.66,.269,.327)),
    "Pistachio": ((.203,.111,.029),(.36,.24,.095)),
    "Wafer": ((.116,.048,.017),(.51,.288,.133)),
    "BirthdayCake": ((.445,.226,.098),(.59,.375,.190)),
    "RedVelvet": ((.127,.020,.025),(.80,.65,.45)),
    "Ube": ((.056,.013,.095),(.50,.26,.68)),
    "Pretzel": ((.125,.048,.015),(.41,.172,.045)),
    "Neapolitan": ((.09,.034,.017),(.71,.54,.35)),
    "Espresso": ((.025,.011,.008),(.52,.277,.114)),
    "PeppermintBark": ((.053,.024,.015),(.53,.38,.247)),
    "Brownie": ((.106,.030,.014),(.77,.57,.33)),
    "Macadamia": ((.18,.087,.033),(.46,.25,.088)),
    "Coconut": ((.070,.034,.016),(.83,.68,.47)),
}
src="""local h={}; assert(loadfile('Features/Devices/Layouts.lua'))('chocolatebars',h); assert(loadfile('UI/Themes/Palettes.lua'))('chocolatebars',h)
assert(loadfile("scripts/legacy_tartarus.lua"))("chocolatebars",h)
for _,id in ipairs(h.layoutOrder) do local l=h.layouts[id]; for _,k in ipairs(l.keys) do print(id,l.width,l.height,k.id,k.x,k.y,k.w,k.h,h.ui.keyBand(k.id) or "Cocoa") end end"""
layouts={}
key_bands={}
for row in subprocess.check_output(["lua5.1","-"],input=src,text=True,cwd=ROOT).splitlines():
    name,w,h,key,x,y,kw,kh,band=row.split()
    key_bands[key]=band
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
    # moving key, so a caramel ribbon stays in place during a press.
    if flavor!="Caramel":
        return
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    coords=nodes.new("ShaderNodeTexCoord").outputs["Object"]
    pattern=nodes.new("ShaderNodeTexWave")
    pattern.bands_direction="DIAGONAL"
    pattern.inputs["Scale"].default_value=.24
    pattern.inputs["Distortion"].default_value=13
    pattern.inputs["Detail Scale"].default_value=1.25
    stops=[(0,base_color),(.84,base_color),(.92,(.21,.084,.026)),(.985,(.295,.134,.043)),(1,(.26,.105,.03))]
    link(coords,pattern.inputs["Vector"])
    ramp=nodes.new("ShaderNodeValToRGB")
    elements=ramp.color_ramp.elements
    elements.remove(elements[1])
    for i,(position,color) in enumerate(stops):
        element=elements[0] if i==0 else elements.new(position)
        element.position=position; element.color=(*color,1)
    link(pattern.outputs["Fac"],ramp.inputs["Fac"])
    link(ramp.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])

def stripe_material(surface, axis, stops, repeat=False):
    """Cut planar bands from ingredient or paper colors, in board coordinates."""
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    projection=nodes.new("ShaderNodeVectorMath")
    projection.operation="DOT_PRODUCT"
    projection.inputs[1].default_value=axis
    link(nodes.new("ShaderNodeTexCoord").outputs["Object"],projection.inputs[0])
    value=projection.outputs["Value"]
    if repeat:
        cycle=nodes.new("ShaderNodeMath"); cycle.operation="FRACT"
        link(value,cycle.inputs[0]); value=cycle.outputs[0]
    ramp=nodes.new("ShaderNodeValToRGB"); ramp.color_ramp.interpolation="CONSTANT"
    elements=ramp.color_ramp.elements; elements.remove(elements[1])
    for i,(position,color) in enumerate(stops):
        element=elements[0] if i==0 else elements.new(position)
        element.position=position; element.color=(*color,1)
    link(value,ramp.inputs["Fac"])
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

def ivory_outline(x,y,w,h):
    # One long clipped corner catches the light like a hand-cut couverture tile.
    short=min(w,h)*.075
    cut=min(w,h)*.22
    return [(x+short,y),(x+w-cut,y),(x+w,y+cut),(x+w,y+h-short),
            (x+w-short,y+h),(x+short,y+h),(x,y+h-short),(x,y+short)]

def cup_outline(x,y,w,h,exponent,flutes):
    # Match the number of folds on the glassine liner of the round cups.
    points=[]
    folds=25 if flavor=='PeanutCups' else 16
    steps=100 if flavor=='PeanutCups' else 96
    for i in range(steps):
        angle=2*math.pi*i/steps
        c,s=math.cos(angle),math.sin(angle)
        radius=1-flutes*(1-math.cos(folds*angle))/2
        px=math.copysign(abs(c)**exponent,c)
        py=math.copysign(abs(s)**exponent,s)
        points.append((x+w/2*(1+radius*px),y+h/2*(1+radius*py)))
    return points

def orange_segment(x,y,w,h):
    # Curved peel at the top, with two flanks tapering toward the heart of the orange.
    arc=[(.5+.48*math.cos(math.pi+i*math.pi/16),.26+.25*math.sin(math.pi+i*math.pi/16)) for i in range(17)]
    flank=[(.975,.36),(.855,.83),(.76,.94),(.54,.99),(.46,.99),(.24,.94),(.145,.83),(.025,.36)]
    return [(x+w*px,y+h*py) for px,py in arc+flank]

def cherry_heart(x,y,w,h):
    # Shallow cleft, broad center and a soft point, as on a chocolate cordial.
    half=[(.50,.16),(.59,.09),(.70,.038),(.79,.026),(.87,.049),(.94,.115),
          (.976,.210),(.984,.308),(.968,.424),(.921,.541),(.851,.655),
          (.760,.766),(.647,.866),(.551,.944),(.50,.976)]
    return [(x+w*px,y+h*py) for px,py in half+[(1-px,py) for px,py in reversed(half[1:-1])]]

def tablet_outline(x,y,w,h,cut):
    return [(x+w*px,y+h*py) for px,py in [(cut,0),(1-cut,0),(1,cut),(1,1-cut),
        (1-cut,1),(cut,1),(0,1-cut),(0,cut)]]

def layered_outline(x,y,w,h,inset):
    kw,kh=w*(1-2*inset),h*(1-2*inset)
    left=x+w*inset
    if flavor in ("Smores","Wafer","RedVelvet"):
        # Offset the upper layers to expose their cut edge along the front.
        outline=rounded(left,y+h*inset*.27,kw,kh,.085 if flavor=="RedVelvet" else .045)
        if flavor=="RedVelvet":
            # A softly piped frosting edge along the front of the cake slice.
            start,end=outline[13],outline[14]
            amplitude=.041*h if inset in (.125,.128) else 0
            piping=[]
            for step in range(1,24):
                t=step/24
                piping.append((start[0]+(end[0]-start[0])*t,start[1]+amplitude*math.sin(4*math.pi*t)**2))
            outline[14:14]=piping
        return outline
    top=y+h*inset
    if flavor=="Brownie":
        # Pull back the cocoa lid along one sinuous cut. The lower rings keep
        # the full outline, exposing a ribbon of cheesecake through the top.
        points=[(.04,.018),(.40,0),(.46,.023),(.93,.010),(.98,.06),
                (1,.65),(.983,.72),(.99,.925),(.89,1),(.79,.967),
                (.70,.987),(.56,.974),(.08,.997)]
        for step in range(40,-1,-1):
            v=.045+.90*step/40
            wave=.20*math.exp(-((v-.30)/.19)**2)+.09*math.exp(-((v-.81)/.15)**2)
            u=.012+.018*math.cos(v*8)
            points.append((u+(wave if inset>=.078 else 0),v))
        return [(left+kw*u,y+h*inset*.23+kh*v) for u,v in points]
    if flavor=="Macadamia":
        # A near-round kernel with one flattened shoulder, set off-center over
        # its toasted rim. Use the same outline for the white-chocolate icon mask.
        outline=cup_outline(left+w*inset*.15,y+h*inset*.72,kw,kh,.88,0)
        return [(px,min(py,y+h*inset*.72+kh*(.85+.30*(px-left)/kw))) for px,py in outline]
    if flavor=="Pretzel":
        # The bite is one continuous pillow. Pull back the upper rings at the
        # lower left so the milk-chocolate coating stands proud of the toasted corner.
        outline=cup_outline(left,top,kw,kh,.65,0)
        if inset < .055:
            return outline
        dipped=[]
        for px,py in outline:
            u=(px-left)/kw
            edge_y=top+kh*(.61+.96*u+.045*math.sin(math.pi*min(1,u/.41)))
            dipped.append((px,min(py,edge_y)))
        return dipped
    if flavor=="PeppermintBark":
        points=[(.02,.03),(.27,.045),(.41,.018),(.58,.042),(.65,0),(.76,.067),(.85,.035),
                (.92,.13),(.99,.10),(.976,.28),(1,.39),(.98,.75),(.995,.91),(.93,.974),
                (.66,.96),(.46,1),(.18,.973),(.04,.99),(0,.82),(.02,.53),(0,.27)]
        return [(left+kw*px,top+kh*py) for px,py in points]
    if flavor=="Ube": return ivory_outline(left,top,kw,kh)
    if flavor in ("Espresso","Coconut"):
        return cup_outline(left,y+h*inset*.33,kw,kh+h*.48*inset,.58 if flavor=="Espresso" else .65,0)
    if flavor=="Ruby": return tablet_outline(left,top,kw,kh,.18)
    if flavor=="Honeycomb": return ivory_outline(left,top,kw,kh)
    if flavor=="Pistachio": return cup_outline(left,top,kw,kh,.75,0)
    return rounded(left,top,kw,kh,.14)

def candy_sprinkles(spots,z,scale=1,parent=None):
    colors=[(.68,.045,.115),(.018,.39,.45),(.80,.33,.026),(.29,.07,.47),(.038,.39,.18)]
    for i,(cx,cy,angle) in enumerate(spots):
        name="Sugar sprinkle "+str(i%len(colors))
        mat=bpy.data.materials.get(name) or material(name,colors[i%len(colors)],0,.48)
        pts=rounded(-.054*scale,-.019*scale,.108*scale,.038*scale,.018*scale)
        pts=[(cx+px*math.cos(angle)-py*math.sin(angle),cy+px*math.sin(angle)+py*math.cos(angle)) for px,py in pts]
        obj=plate("Candy sprinkle",pts,z,.012*scale,mat,.004*scale)
        if parent is not None: obj.parent=parent

def finish_layered_key(obj,x,y,w,h,filling,edge):
    if flavor=="Smores":
        # The graham stays rigid. Flatten the marshmallow and spread the upper
        # chocolate forward, leaving a thinner exposed seam on the pressed sheet.
        obj.shape_key_add(name="Basis")
        compressed=obj.shape_key_add(name="Compressed marshmallow")
        pressed=[(0,.28),(.016,.34),(.040,.38),(.037,.391),(.049,.405),(.07,.419),(.074,.457),(.096,.488)]
        index=0
        for inset,z in pressed:
            for px,py in layered_outline(x,y,w,h,inset):
                compressed.data[index].co=(px,-py,z)
                index+=1
    elif flavor=="Ube":
        shave=[(.62,.126),(.713,.126),(.875,.288),(.875,.407)]
        plate("Lavender cut face",[(x+w*px,y+h*py) for px,py in shave],.56,.012,filling,.004).parent=obj
    elif flavor=="Brownie":
        # The knife draws the cream out of the exposed left ribbon, across
        # the lid and into a taper. A fine cocoa feather runs back through it.
        fold=(int(x*5+y*7)%4)/3
        for name,mat,z,start,end in (
                ("Fudge feather",obj.data.materials[0],.519,.09,.56),
                ("Cheesecake feather",filling,.556,.111,.76+.09*fold)):
            inner,outer=[],[]
            for step in range(33):
                t=step/32
                along=start+(end-start)*t
                bend=math.sin(math.pi*t)
                if name=="Fudge feather":
                    u=.086+.088*bend**2
                    v=along
                    du,dv=.011*bend,0
                else:
                    u=along
                    v=.162+(.099+.026*fold)*math.sin((1.6+.72*fold)*math.pi*t)*(1-t)+(.015+.048*fold)*t
                    du,dv=0,(.059+.016*fold)*bend**.62*(1-t)
                inner.append((x+w*(u-du),y+h*(v-dv)))
                outer.append((x+w*(u+du),y+h*(v+dv)))
            plate(name,inner+outer[-2:0:-1],z,.004,mat,.001).parent=obj
        # Small pockets on the exposed front edge give the slice a cake crumb.
        for u,v in ((.32,.900),(.39,.887),(.65,.895)):
            pts=[(x+w*(u+du),y+h*(v+dv)) for du,dv in ((-.012,0),(.005,-.009),(.015,.004),(-.004,.011))]
            plate("Fudge crumb pocket",pts,.490,.004,obj.data.materials[0],.001).parent=obj
    elif flavor=="Macadamia":
        # A crescent of pale kernel showing through the toasted skin.
        chip=plate("Macadamia kernel sliver",[(x+w*u,y+h*v) for u,v in
            ((.20,.769),(.25,.787),(.35,.844),(.47,.858),(.36,.874),(.26,.837))],
            .454,.012,obj.data.materials[0],.004)
        chip.parent=obj
    elif flavor=="Pretzel":
        # Two small salt facets sit on the exposed bread, below the chocolate lip.
        salt=bpy.data.materials.get("Flake salt") or material("Flake salt",(.78,.66,.46),0,.57)
        for cx,cy,size in ((.138,.806,.032),(.207,.868,.024)):
            flake=[(cx-size,cy+.18*size),(cx-.12*size,cy-size),
                   (cx+size,cy-.17*size),(cx+.14*size,cy+.66*size)]
            plate("Salt on toasted corner",[(x+w*u,y+h*v) for u,v in flake],.466,.008,salt,.002).parent=obj
    elif flavor=="Espresso":
        # The downstroke pulls the front lip back to uncover more crema.
        obj.shape_key_add(name="Basis")
        pressed=obj.shape_key_add(name="Exposed espresso crema")
        sides=len(layered_outline(x,y,w,h,0))
        for i,vertex in enumerate(pressed.data):
            if i//sides>=2:
                front=max(0,min(1,(-vertex.co.y-y)/h-.42))/.58
                retreat=(.155,.086,.024)[i//sides-2]
                vertex.co.y+=h*retreat*front*front
    elif flavor=="PeppermintBark":
        red=bpy.data.materials.get("Peppermint chips") or material("Peppermint chips",(.59,.018,.031),0,.52)
        for px,py,dx,dy in [(.20,.15,.065,.031),(.72,.14,.052,.035),(.846,.23,.035,.045),(.83,.82,.039,.030),(.16,.79,.045,.037)]:
            shard=[(px-dx,py),(px+.1*dx,py-dy),(px+dx,py-.3*dy),(px+.6*dx,py+dy)]
            plate("Candy cane shard",[(x+w*u,y+h*v) for u,v in shard],.53,.012,red,.002).parent=obj
    elif flavor=="Coconut":
        toast=bpy.data.materials.get("Toasted fibers") or material("Toasted fibers",(.42,.205,.072),0,.58)
        for px,py in [(.32,.81),(.43,.828),(.53,.811),(.63,.818)]:
            tip=[(px-.028,py+.017),(px-.014,py-.001),(px+.027,py-.013),(px+.005,py+.008)]
            plate("Coconut fiber",[(x+w*u,y+h*v) for u,v in tip],.453,.008,toast,.002).parent=obj
    elif flavor=="Honeycomb":
        # A snapped amber corner with three cells, clear of the letter field.
        cut=[(.60,.108),(.718,.108),(.891,.281),(.891,.403)]
        facet=plate("Exposed honeycomb",[(x+w*px,y+h*py) for px,py in cut],.558,.010,filling,.004)
        facet.parent=obj
        for px,py,r in [(.711,.164,.036),(.791,.235,.038),(.849,.298,.032)]:
            disk(x+w*px,y+h*py,r*min(w,h),.568,.003,edge,6).parent=obj
    elif flavor=="BirthdayCake":
        # Stagger the colors on the outer frosting without putting sugar under letters.
        twist=(int(x*8+y*5)%4)*.35
        spots=[(.24,.14,.12),(.68,.14,-.32),(.855,.43,1.40),(.76,.852,.15),(.24,.855,-.58)]
        candy_sprinkles([(x+w*px,y+h*py,angle+twist) for px,py,angle in spots],.552,min(w,h),obj)

def molded_key(x,y,w,h,face,edge,filling):
    # Each band is part of one moving mesh, including the exposed filling.
    # The final polygon stays smooth for letters, movement glyphs and icons.
    if flavor in layer_profiles:
        materials={"face":face,"edge":edge,"filling":filling}
        profile=[(inset,z,materials[role],0) for inset,z,role in layer_profiles[flavor]]
    elif flavor=="WhiteChocolate":
        profile=[(.005,.28,edge,0),(.026,.34,edge,0),(.083,.515,edge,0),
                 (.113,.558,face,0),(.14,.568,face,0)]
    elif flavor in ("PeanutButter","PeanutCups"):
        profile=[(.025,.28,edge,.065),(0,.38,edge,.085),(.046,.49,edge,.085),
                 (.096,.545,edge,.048),(.126,.545,edge,0),(.145,.55,face,0)]
    elif flavor=="MintChocolate":
        profile=[(.005,.28,edge,0),(.025,.34,edge,0),(.061,.37,edge,0),
                 (.115,.432,filling,0),(.126,.48,face,0),(.157,.557,face,0)]
    elif flavor=="ChocolateOrange":
        profile=[(.003,.28,edge,0),(.022,.34,edge,0),(.063,.389,edge,0),
                 (.122,.453,filling,0),(.146,.525,face,0),(.162,.555,face,0)]
    elif flavor=="ChocolateCherry":
        profile=[(.003,.28,edge,0),(.018,.335,edge,0),(.049,.386,edge,0),
                 (.101,.445,filling,0),(.128,.52,face,0),(.155,.56,face,0)]
    else:
        return chocolate_piece(x,y,w,h,face)

    rings=[]
    for inset,z,_,flutes in profile:
        bounds=(x+w*inset,y+h*inset,w*(1-2*inset),h*(1-2*inset))
        if flavor in layer_profiles:
            outline=layered_outline(x,y,w,h,inset)
        elif flavor=="WhiteChocolate":
            outline=ivory_outline(*bounds)
        elif flavor=="MintChocolate":
            # Offset layers to expose the mint on the lower and right cut edges.
            outline=rounded(x+w*inset*.43,y+h*inset*.43,bounds[2],bounds[3],.068)
        elif flavor=="ChocolateOrange":
            outline=orange_segment(*bounds)
        elif flavor=="ChocolateCherry":
            outline=cherry_heart(*bounds)
        else:
            outline=cup_outline(*bounds,1 if flavor=="PeanutCups" else .63,flutes)
        rings.append((outline,z))
    obj=solid("Molded confection",rings,face,.009)
    indices={face:0}
    sides=len(rings[0][0])
    for band,(_,_,surface,_) in enumerate(profile[1:]):
        if surface not in indices:
            indices[surface]=len(obj.data.materials)
            obj.data.materials.append(surface)
        for side in range(sides):
            band_surface=surface
            if flavor=="Brownie" and surface==filling and rings[band][0][side][0]>x+w*.4:
                band_surface=edge  # Cheesecake shows through the marbled side of the slice.
            if flavor=="Espresso" and surface==filling and rings[band][0][side][1]<y+h*.64:
                band_surface=edge
            if flavor=="ChocolateOrange" and surface==filling and side>=16:
                band_surface=edge  # Zest follows the curved peel only.
            if flavor=="ChocolateCherry" and surface==filling and rings[band][0][side][1]<y+h*.48:
                band_surface=edge  # Cherry filling peeks out along the lower half.
            obj.data.polygons[2+band*sides+side].material_index=indices[band_surface]
    if flavor in layer_profiles:
        finish_layered_key(obj,x,y,w,h,filling,edge)
    return obj

def crumpled_foil(rim,hem,z):
    # Alternating high and low ridges catch the studio lights even at HUD scale.
    # Split each panel on a diagonal to create long creases and small bright tips.
    silver=[material("Silver foil",(.64,.69,.74),.82,.27),
            material("Silver in shadow",(.31,.36,.42),.85,.36),
            material("Bright silver fold",(.85,.88,.92),.77,.21)]
    verts=[]; triangles=[]; tones=[]
    for segment in range(len(rim)-1):
        ax,ay=rim[segment]; bx,by=rim[segment+1]
        steps=max(1,round(math.hypot(bx-ax,by-ay)/.18))
        for step in range(steps+int(segment==len(rim)-2)):
            t=step/steps
            rx,ry=ax+(bx-ax)*t,ay+(by-ay)*t
            hx=hem[segment][0]*(1-t)+hem[segment+1][0]*t
            hy=hem[segment][1]*(1-t)+hem[segment+1][1]*t
            index=len(verts)//3
            ridge=(.33,.63,.51,.43,.70)[index%5]
            width=math.hypot(hx-rx,hy-ry)
            verts.extend([(rx,-ry,z+.006),
                          (rx+(hx-rx)*ridge,-(ry+(hy-ry)*ridge),z+width*(.34 if index%2 else .09)),
                          (hx,-hy,z+.020)])
            if index:
                a=index*3-3
                triangles.extend([(a,a+1,a+3),(a+1,a+4,a+3),(a+1,a+2,a+5),(a+1,a+5,a+4)])
                tones.extend(((0,2,1,0),(1,0,2,0),(0,1,0,2))[index%3])
    mesh=bpy.data.meshes.new("Crumpled foil"); mesh.from_pydata(verts,[],triangles); mesh.update()
    sheet=bpy.data.objects.new("Folded silver lining",mesh); bpy.context.collection.objects.link(sheet)
    for mat in silver: mesh.materials.append(mat)
    for poly,tone in zip(mesh.polygons,tones):
        if poly.normal.z<0: poly.flip()
        poly.material_index=tone

def torn_wrapper(edge,hem,outer,z,paper):
    plate("Torn wrapper paper",hem+outer,z,.050,paper,.009)
    crumpled_foil(edge,hem,z+.030)

def keyboard_wrapper(top,bottom,first_key,paper):
    # A fitted sleeve covers the top, side and bottom of the new chocolate rim.
    left=.021
    lip=keyboard_lip(top,bottom,first_key)
    hem=keyboard_paper_edge(lip)
    paper_top=.643
    # Carry the paper down the outside wall and lay its lip over the molded tops.
    plate("Sleeve side fold",rounded(left,top,.048,bottom-top,.022),
          -.098,paper_top+.093,paper,.012)
    torn_wrapper(lip,hem,[(left+.043,bottom),(left,bottom-.043),
                          (left,top+.043),(left+.043,top)],paper_top-.050,paper)
    edge_x=first_key-.32
    for y,span in [(top+.072,lip[0][0]-.18),(top+.125,lip[0][0]-.20),
                   (bottom-.125,edge_x+1.01),(bottom-.072,edge_x+1.08)]:
        plate("Wrapper crimp",rounded(left+.042,y,span,.017,.008),paper_top-.001,.009,paper,.003)
    if flavor=="BirthdayCake":
        candy_sprinkles([(.14,.48,.6),(.20,.85,-.5),(.20,1.32,.7),(.49,1.77,-.35),
            (.26,2.18,-.72),(.69,2.61,.49),(.27,3.05,.4),(.91,3.76,-.22)],paper_top+.001,.95)

def palm_imprint(surface,detail,cy=7.03,scale=1):
    # Keep ingredient marks below the controls. Wafer paper also has a blind emboss.
    cx,z=3.02,.525
    def stroke(points,closed=False,angular=False):
        curve=bpy.data.curves.new("Molded line","CURVE")
        curve.dimensions="3D"; curve.resolution_u=6
        curve.bevel_depth=.030*scale; curve.bevel_resolution=2; curve.use_fill_caps=True
        path=curve.splines.new("BEZIER"); path.bezier_points.add(len(points)-1)
        for point,(x,y) in zip(path.bezier_points,points):
            point.co=(cx+scale*x,-(cy+scale*y),z)
            point.handle_left_type=point.handle_right_type="VECTOR" if angular else "AUTO"
        path.use_cyclic_u=closed
        obj=bpy.data.objects.new("Ingredient embossing",curve)
        bpy.context.collection.objects.link(obj); obj.data.materials.append(surface)

    if flavor=="Wafer":
        # Clip two families of parallel diagonal grooves to the same wafer.
        for sign in (-1,1):
            for offset in (-1.32,-.99,-.66,-.33,0,.33,.66,.99,1.32):
                start=max(-1.16,(-.68-offset)/.78)
                end=min(1.16,(.68-offset)/.78)
                if end>start:
                    stroke([(sign*start,.78*start+offset),(sign*end,.78*end+offset)])
    elif flavor=="Smores":
        stroke([(-.80,.43),(0,.48),(.80,.43)])
        stroke([(-.78,.24),(-.38,.33),(.02,.22),(.43,.32),(.79,.24)])
        stroke([(-.73,.06),(-.36,.08),(.40,.08),(.73,.06)])
        stroke([(-.18,-.09),(-.35,-.35),(-.16,-.72),(-.04,-.49),(.14,-.65),(.28,-.31),(.11,-.09)],True)
    elif flavor=="Honeycomb":
        for hx,hy in [(-.30,-.17),(.30,-.17),(0,.35)]:
            stroke([(hx+.29*math.cos(i*math.pi/3+math.pi/6),hy+.29*math.sin(i*math.pi/3+math.pi/6)) for i in range(6)],True,angular=True)
    elif flavor=="Ruby":
        # Straight facet lines avoid rounding off the gem.
        verts=[(-.73,-.20),(-.40,-.53),(.40,-.53),(.73,-.20),(0,.65)]
        for i,v in enumerate(verts): stroke([v,verts[(i+1)%len(verts)]])
        stroke([verts[0],verts[3]])
        for x in (-.26,.26): stroke([(x,-.20),verts[4]])
    elif flavor=="Pistachio":
        stroke([(-.66,.45),(-.65,-.04),(-.27,-.47),(.40,-.55),(.73,-.34),(.50,.17),(.05,.53)],True)
        stroke([(-.47,.37),(-.17,.12),(.16,-.16),(.50,-.38)])
    elif flavor=="BirthdayCake":
        stroke([(-.67,.41),(-.65,.02),(0,-.05),(.65,.02),(.67,.41)],False)
        stroke([(-.75,.44),(.75,.44)])
        stroke([(0,-.11),(0,-.49)])
        stroke([(-.03,-.53),(-.11,-.68),(.05,-.86),(.13,-.67)],True)
    elif flavor=="RedVelvet":
        stroke([(-.73,.32),(.36,.45),(.76,.15),(.69,-.37),(.28,-.51),(-.71,-.13)],True,angular=True)
        stroke([(-.62,.13),(.31,.24),(.69,.03)])
        stroke([(-.61,-.05),(.26,.05),(.62,-.16)])
    elif flavor=="Ube":
        stroke([(-.82,.22),(-.52,-.21),(.09,-.42),(.64,-.30),(.78,-.03),(.42,.29),(-.28,.45)],True)
        for x,y in [(-.42,.04),(.03,-.08),(.44,-.12)]: stroke([(x-.07,y-.045),(x+.03,y+.025)])
    elif flavor=="Pretzel":
        stroke([(-.59,.32),(-.75,-.20),(-.44,-.46),(-.17,-.32),(.38,.25),(.52,.37)])
        stroke([(.59,.32),(.75,-.20),(.44,-.46),(.17,-.32),(-.38,.25),(-.52,.37)])
        stroke([(-.60,.33),(0,.52),(.60,.33)])
    elif flavor=="Neapolitan":
        stroke([(-.72,-.33),(.72,-.33),(.72,.33),(-.72,.33)],True,angular=True)
        for x in (-.24,.24): stroke([(x,-.33),(x,.33)])
    elif flavor=="Espresso":
        stroke([(-.53,.44),(-.67,-.08),(-.26,-.50),(.37,-.48),(.60,-.18),(.41,.31),(-.07,.52)],True)
        stroke([(-.40,.33),(-.24,.10),(.06,.02),(.25,-.25),(.38,-.37)])
    elif flavor=="PeppermintBark":
        stroke([(-.35,.56),(.28,-.27),(.23,-.57),(-.08,-.61),(-.33,-.34)])
        stroke([(-.17,.65),(.45,-.21),(.42,-.67),(.06,-.83),(-.29,-.72),(-.48,-.40)])
        for x,y in [(-.22,.43),(-.02,.16),(.18,-.12)]: stroke([(x,y),(x+.12,y+.11)])
    elif flavor=="Coconut":
        stroke([(-.77,-.12),(-.55,.30),(0,.54),(.55,.30),(.77,-.12)])
        stroke([(-.77,-.12),(-.40,-.31),(0,-.36),(.44,-.29),(.77,-.12),(.40,.03),(0,.08),(-.42,.02)],True)
    elif flavor=="WhiteChocolate":
        for i in range(5):
            angle=i*2*math.pi/5
            petal=[(0,-.14),(-.21,-.40),(-.12,-.74),(0,-.87),(.19,-.57),(.15,-.31)]
            stroke([(x*math.cos(angle)-y*math.sin(angle),x*math.sin(angle)+y*math.cos(angle)) for x,y in petal],True)
        disk(cx,cy,.155,z,.028,detail)
    elif flavor in ("PeanutButter","PeanutCups"):
        stroke([(-.85,.36),(-.80,.02),(-.48,-.16),(-.21,-.22),(.08,-.52),
                (.51,-.65),(.85,-.42),(.84,-.05),(.49,.16),(.16,.23),
                (-.12,.53),(-.52,.65)],True)
        for x,y in [(-.51,.25),(-.12,.03),(.29,-.20)]:
            stroke([(x-.09,y-.17),(x+.01,y),(x+.13,y+.16)])
    elif flavor=="MintChocolate":
        stroke([(-.65,.59),(0,.02),(.60,-.56)])
        stroke([(-.05,.09),(-.08,-.43),(.25,-.68),(.64,-.66),(.58,-.29),(.34,-.02)],True)
        stroke([(-.28,.29),(-.73,.26),(-.85,-.12),(-.47,-.17),(-.13,.12)],True)
    elif flavor=="ChocolateOrange":
        stroke([(-.83,-.31),(-.67,.16),(-.32,.47),(0,.54),(.32,.47),(.67,.16),(.83,-.31),
                (.40,-.27),(0,-.24),(-.40,-.27)],True)
        for x,y in [(-.58,.18),(0,.40),(.58,.18)]:
            stroke([(x*.14,-.15),(x*.54,y*.45-.08),(x,y)])
    elif flavor=="ChocolateCherry":
        for x,y in [(-.46,.17),(.39,.39)]:
            stroke([(x,y-.29),(x+.26,y-.16),(x+.30,y+.09),(x+.12,y+.29),
                    (x-.16,y+.29),(x-.29,y+.08),(x-.25,y-.18)],True)
        stroke([(-.46,-.12),(-.21,-.37),(.21,-.62),(.38,-.74)])
        stroke([(.39,.10),(.40,-.24),(.30,-.53),(.38,-.74)])
        stroke([(.30,-.61),(-.04,-.70),(-.26,-.60),(-.04,-.50)],True)
    else:
        stroke([(-.84,-.15),(-.55,-.36),(0,-.43),(.55,-.36),(.84,-.15),
                (.55,.04),(0,.12),(-.55,.04)],True)
        stroke([(-.84,-.08),(-.76,.12),(0,.31),(.76,.12),(.84,-.08)])
        stroke([(-.82,.14),(-.65,.34),(0,.46),(.65,.34),(.82,.14)])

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
    long=1500 if name=="ansi" else 850
    sc.render.resolution_x=round(long*w/max(w,h)); sc.render.resolution_y=round(long*h/max(w,h)); sc.render.resolution_percentage=100
    # Keep the established keyboard studio lighting across keyboard widths.
    light_span=11.315 if name=="ansi" else w
    target=(light_span/2,-h/2,0); area("Softbox",(light_span*.24,2,7),850,8,(1,.9,.76),target)
    area("Edge",(light_span+.7,-h*.55,4.5),550,6,(.59,.78,1),target)
    area("Fill",(light_span*.3,-h-3,7),370,8,(.83,.89,1),target)
    sc.view_settings.view_transform="AgX"
    sc.view_settings.look="AgX - Medium High Contrast"
    sc.view_settings.exposure=-.26
    sc.render.filepath=str(OUT/(name+".png"))
    return sc

def keyboard_perimeter(keys, margin):
    # Trace the outside of the four staggered rows, including the staggered bottom row.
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

def depress_key(obj,depth=.21,travel=.065):
    if obj.data.shape_keys:
        obj.data.shape_keys.key_blocks[1].value=1
        depth=.135
        if flavor=="Espresso":
            # Keep the crema above the deck and within the cropped hit area.
            depth,travel=.050,.034
    if flavor=="Pretzel":
        # Seat the bite in the mold without burying the shallow toasted corner.
        depth=min(depth,.095)
        travel=min(travel,.045)
    if flavor in ("Coconut","Brownie","Macadamia"): depth=min(depth,.095)
    obj.location.z-=depth
    obj.location.y-=travel


def build(name,w,h,keys):
    sc=scene(name,w,h)
    strokes=[]
    def actuator(obj,depth=.21,travel=.065):
        strokes.append((obj,depth,travel))
    slab,face,wrapper_color,roughness=recipes[flavor]
    if flavor=='PeanutCups':face=(.073,.019,.006)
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
    faces={"Cocoa":caps}
    if flavor=="Neapolitan":
        strawberry=(.69,.235,.307)
        vanilla=(.83,.658,.442)
        faces["Strawberry"]=material("Strawberry chocolate",strawberry,0,roughness,210)
        faces["Vanilla"]=material("Vanilla chocolate",vanilla,0,roughness,210)
        # Follow the stagger of the finger rows. Each actual key uses its solid band.
        pad=name=="tartarus"
        axis=(.13/8 if pad else 0,-1/8,0)
        seams=(1.97,3.99) if pad else (1.167,3.167)
        for surface in (chassis,well):
            stops=[(0,tuple(v*.77 for v in strawberry)),(seams[0]/8,tuple(v*.78 for v in vanilla)),(seams[1]/8,slab)]
            stripe_material(surface,axis,stops)
    def key_face(key):
        return faces.get(key_bands[key],caps)
    edge=caps
    filling=caps
    if flavor in layer_colors:
        edge_rgb,filling_rgb=layer_colors[flavor]
        edge=material("Confection base",edge_rgb,0,.55)
        filling=material("Exposed filling",filling_rgb,0,.56)
    elif flavor=="WhiteChocolate":
        edge=material("Golden ivory bevel",(.52,.337,.16),0,.53)
    elif flavor=="PeanutButter":
        edge=material("Fluted chocolate cup",(.063,.020,.008),0,.46)
    elif flavor=="PeanutCups":
        edge=material("Glassine liner",(.006,.004,.003),0,.58)
    elif flavor=="MintChocolate":
        edge=material("Dark chocolate shell",(.048,.023,.018),0,.52)
        filling=material("Peppermint fondant",(.205,.53,.32),0,.60)
    elif flavor=="ChocolateOrange":
        edge=material("Cocoa segment",(.072,.026,.012),0,.50)
        filling=material("Candied orange peel",(.54,.167,.032),0,.52)
    elif flavor=="ChocolateCherry":
        edge=material("Cherry couverture",(.084,.025,.029),0,.54)
        filling=material("Ruby cherry cordial",(.37,.023,.048),0,.36)
    brass=material("Warm foil",(.80,.67,.47),.72,.34)
    paper_metal={"Ube":.68,"Espresso":.66}.get(flavor,.04)
    paper=material("Wrapper paper",wrapper_color,paper_metal,.40 if paper_metal>.5 else .46,140)
    paper_colors=[wrapper_color]
    if flavor=="PeppermintBark":
        paper_colors.extend([(.84,.76,.59),(.76,.35,.34)])
        stripe_material(paper,(PEPPERMINT_FREQUENCY[0],-PEPPERMINT_FREQUENCY[1],0),list(zip((0,.43,.89),paper_colors)),repeat=True)
    if flavor=="Ube":
        grain=paper.node_tree.nodes.get("Noise Texture")
        coords=paper.node_tree.nodes.new("ShaderNodeTexCoord")
        stretch=paper.node_tree.nodes.new("ShaderNodeVectorMath"); stretch.operation="MULTIPLY"
        stretch.inputs[1].default_value=(.21,2.8,1)
        paper.node_tree.links.new(coords.outputs["Object"],stretch.inputs[0])
        paper.node_tree.links.new(stretch.outputs["Vector"],grain.inputs["Vector"])
    if name=="Palm":
        outer=[(.58,5.01),(1.35,4.66),(4.69,4.59),(5.43,4.92),(5.55,7.58),(5.32,8.2),(4.90,8.60),(4.08,8.78),(2.04,8.78),(1.22,8.53),(.64,8.08),(.44,7.55)]
        plate("Palm rest frame",outer,0,.30,chassis,.13)
        inset=[(2.98+(x-2.98)*.92,6.66+(y-6.66)*.92) for x,y in outer]
        base,top=.24,.52
        if flavor=="MintChocolate" and not wrapped:
            plate("Palm rest filling",inset,.235,.10,filling,.065)
            inset=[(2.98+(x-2.98)*.955,6.66+(y-6.66)*.955) for x,y in inset]
            base=.30
        plate("Cushion",inset,base,top-base,paper if wrapped else rubber,.14 if base==.30 else .19)
        if wrapped:
            edge=[(1.25,5.76),(1.57,5.91),(1.93,5.79),(2.26,6.02),(2.64,5.90),
                  (3.04,6.16),(3.36,6.02),(3.80,6.25),(4.15,6.11),(4.65,6.32)]
            crumpled_foil(edge,[(x,y+.11+.035*(i%2)) for i,(x,y) in enumerate(edge)],.526)
        if wrapped and flavor=="BirthdayCake":
            candy_sprinkles([(1.22,6.6,.77),(1.40,7.72,-.42),(1.87,8.13,.3),(2.59,8.25,-.76),
                (3.48,8.24,.42),(4.37,8.0,-.22),(4.70,7.55,.85),(4.83,6.81,-.12)],.523,2.0)
        if not wrapped and flavor=="CookiesCream":
            # A broken biscuit set into the palm uses the same cocoa as the key seams.
            cookie=[(.58*math.cos(i*math.pi/16),.58*math.sin(i*math.pi/16)) for i in range(4,30)]
            cookie.extend([(.30,-.12),(.35,.05),(.22,.17),(.31,.27)])
            plate("Broken cocoa biscuit",[(3.03+x,7.02+y) for x,y in cookie],.523,.026,filling,.014)
            for ox,oy in [(-.32,-.13),(-.16,.23),(.05,-.28),(.08,.11)]:
                disk(3.03+ox,7.02+oy,.044,.549,.007,edge,8)
            for x,y,r in [(3.51,6.89,.085),(3.70,7.10,.051),(3.55,7.24,.046)]:
                disk(x,y,r,.523,.012,filling,5)
        elif not wrapped and (flavor in layer_profiles or flavor in ("WhiteChocolate","PeanutButter","PeanutCups","MintChocolate","ChocolateOrange","ChocolateCherry")):
            palm_imprint(mods,edge)
        elif wrapped and flavor=="Wafer":
            palm_imprint(paper,brass,cy=7.68,scale=.83)
        else:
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
                    if flavor in layer_profiles:
                        keycap=molded_key(x+.04,y+.07,kw-.08,kh-.14,key_face(key),edge,filling)
                        pivot=Matrix.Translation((cx,-cy,0))
                        keycap.matrix_world=pivot @ Matrix.Rotation(-a,4,"Z") @ pivot.inverted()
                    else:
                        xy=[(cx+(px-cx)*math.cos(a)-(py-cy)*math.sin(a),cy+(px-cx)*math.sin(a)+(py-cy)*math.cos(a))
                            for px,py in rounded(x+.04,y+.07,kw-.08,kh-.14,.20)]
                        keycap=plate("Angled thumb actuator",xy,.28,.29,mods,.075)
                    actuator(keycap,.20,.045)
                else: actuator(molded_key(x,y,kw,kh,key_face(key),edge,filling))
            elif key=="THUMB":
                if flavor in layer_profiles:
                    switch=molded_key(x,y,kw,kh,key_face(key),edge,filling)
                else:
                    switch=plate("Thumb switch",rounded(x,y,kw,kh,.32),.28,.23,mods,.09)
                actuator(switch,.17,.045)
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
        disk(cx,cy,1.00,.252,.065,well); disk(cx,cy,.94,.30,.08,filling if flavor in ("MintChocolate","ChocolateOrange","ChocolateCherry") else chassis)
        disk(cx,cy,.85,.38,.10,rubber)
        for i in range(8):
            a=i*math.pi/4
            poly=[(cx+r*math.cos(a+b),cy+r*math.sin(a+b)) for r,b in [(.32,-.29),(.78,-.34),(.83,0),(.78,.34),(.32,.29)]]
            actuator(plate("Directional rocker",poly,.47,.09,mods,.03),.055,.022)
        disk(cx,cy,.32,.48,.135,caps); disk(cx,cy,.23,.597,.025,well)
        indicator=brass if wrapped else caps
        for i in range(3): plate("Indicator",rounded(5.88+i*.18,2.0,.083,.19,.036),.25,.025,indicator,.01)
        if wrapped:
            lip=[(.18,.66),(.46,.60),(.71,.69),(.96,.50),(1.24,.54),(1.55,.35)]
            hem=[(x,y-dy) for (x,y),dy in zip(lip,(.045,.090,.114,.074,.083,.026))]
            torn_wrapper(lip,hem,[(1.48,.31),(.40,.44),(.18,.51)],.293,paper)
            if flavor=="BirthdayCake":
                candy_sprinkles([(.46,.493,-.4),(.70,.51,.2)],.344,.74)
    else:
        perimeter=keyboard_perimeter(keys,.17)
        if wrapped:
            # The exposed face and the sleeve share a continuous left silhouette.
            right_edge=perimeter[1:1+len(perimeter)//2]
            bottom=right_edge[-1][1]
            slab=[(.046,perimeter[0][1]),*right_edge,(.046,bottom)]
            plate("Wrapped chocolate slab",slab,-.11,.38,chassis,.055)
            # Continue the mold one column to the left of each row. These are
            # static chocolate pieces, outside the Lua layout and press atlas.
            pitch=keys[1][1]-keys[0][1]
            first_in_row={}
            for key,x,y,kw,kh in keys:
                if y not in first_in_row or x<first_in_row[y][1]:
                    first_in_row[y]=(key,x,kw,kh)
            for y,(key,x,kw,kh) in first_in_row.items():
                start=max(.06,x-pitch)
                end=x-pitch+kw
                molded_key(start,y,end-start,kh,key_face(key),edge,filling)
            keyboard_wrapper(perimeter[0][1]-.009,bottom+.009,min(x for _,x,_,_,_ in keys),paper)
        else:
            plate("Bare chocolate slab",perimeter,-.11,.38,chassis,.055)
        for key,x,y,kw,kh in keys:
            actuator(molded_key(x,y,kw,kh,key_face(key),edge,filling))
    bpy.ops.render.render(write_still=True)
    if strokes:
        # Bake the same camera and stationary housing at the bottom of the stroke.
        # The HUD samples only the rectangle of each held control.
        for obj,depth,travel in strokes:
            depress_key(obj,depth,travel)
        pressed_tint=.78
        for surface in (*faces.values(),mods,rubber):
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

def visible_key_faces(cap,w,h):
    # Project the beveled mesh from the keyboard camera. The slab hides the
    # lower rings on the downstroke, even though they remain part of the mesh.
    bpy.context.view_layer.update()
    key=cap.evaluated_get(bpy.context.evaluated_depsgraph_get())
    vertices=[key.matrix_world @ vertex.co for vertex in key.data.vertices]
    faces=[]
    deck_z=.27  # Both keyboard slabs rise from -.11 by .38.
    for polygon in key.data.polygons:
        points=[vertices[i] for i in polygon.vertices]
        clipped=[]
        previous=points[-1]
        for point in points:
            if (point.z>=deck_z)!=(previous.z>=deck_z):
                t=(deck_z-previous.z)/(point.z-previous.z)
                clipped.append(previous.lerp(point,t))
            if point.z>=deck_z:
                clipped.append(point)
            previous=point
        if len(clipped)>=3:
            faces.append([(round(p.x/w,6),round(-p.y/h,6)) for p in clipped])
    return faces


if args[3:]==["key-faces"]:
    # The plan camera looks straight down. Project the same mesh polygon that
    # forms the key's flat top, including any shape key used on the downstroke.
    _,_,_,kw,kh=layouts["ansi"][2][0]
    forms={}
    outlines={}
    for flavor in recipes:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        surfaces=[material(name,(.3,.2,.1),0,.5) for name in ("face","edge","filling")]
        cap=molded_key(0,0,kw,kh,*surfaces)
        top=cap.data.polygons[1].vertices[:]
        def projected(vertices):
            return [(vertices[i].co.x/kw,-vertices[i].co.y/kh) for i in top]
        forms[flavor]=projected(cap.data.vertices)
        if cap.data.shape_keys:
            forms[flavor+"Down"]=projected(cap.data.shape_keys.key_blocks[1].data)
        up=visible_key_faces(cap,kw,kh)
        depress_key(cap)
        outlines[flavor]=[up,visible_key_faces(cap,kw,kh)]
    (OUT/"faces.json").write_text(json.dumps(forms))
    (OUT/"outlines.json").write_text(json.dumps(outlines,separators=(",",":")))
else:
    devices={key:value for key,value in layouts.items() if key!="right"}
    for name in (args[3:] or devices):
        build(name,*devices[name])
