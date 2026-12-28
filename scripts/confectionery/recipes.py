"""Flavor-specific geometry and materials for the projected tablet, in Blender."""
import ast
from pathlib import Path


def dies():
    # Use the same cutting dies as the masks for spells and status indicators.
    source=Path(__file__).resolve().parents[1]/"render_hardware.py"
    syntax=ast.parse(source.read_text())
    keep={"rounded","ivory_outline","cup_outline","orange_segment","cherry_heart","tablet_outline","layered_outline"}
    ns=dict(math=math,flavor=recipe)
    for node in syntax.body:
        if isinstance(node,ast.FunctionDef) and node.name in keep:
            exec(compile(ast.Module(body=[node],type_ignores=[]),str(source),"exec"),ns)
        if isinstance(node,ast.Assign) and getattr(node.targets[0],"id",None) in ("recipes","layer_colors"):
            ns[node.targets[0].id]=ast.literal_eval(node.value)
    return ns


def glaze(rgb,gain):
    return tuple(min(1,x*gain) for x in rgb)


dieset=dies()
baseColor,topColor,_,finish=dieset["recipes"][recipe]
accents={"ChocolateOrange":(.93,.227,.016),"ChocolateCherry":(.74,.009,.028),
         "MintChocolate":(.11,.58,.31),"WhiteChocolate":(.98,.788,.48),"PeanutButter":(.71,.356,.057),"PeanutCups":(.71,.356,.057)}
waferColor,creamColor=dieset["layer_colors"].get(recipe,(baseColor,accents.get(recipe,topColor)))
gloss=max(.285,min(.414,finish*.75))
groove=mat("Tempered base",glaze(baseColor,1.31),gloss+.08,0,.17)
sole=mat("Channel",glaze(baseColor,.53),.44)
wall=mat("Bite",glaze(waferColor,1.25),gloss,0,.19)
lid=mat("Lustre",glaze(topColor,1.62),gloss-.045,0,.14)
line=mat("Emboss",glaze(topColor,.88),gloss)
facet=mat("Face",glaze(topColor,1.22),gloss+.055,0,.16)
truffle=mat("Praline",glaze(topColor,1.08),gloss)
filling=mat("Filling",creamColor,.31,0,.18)
if recipe=="Smores":
    marshmallow=mat("Whipped marshmallow",(.99,.92,.81),.55,0,.09)
    # A little light diffuses through the foam even in the cap's shadow.
    foam=marshmallow.node_tree.nodes["Principled BSDF"]
    foam.inputs["Emission Color"].default_value=(1,.91,.8,1)
    foam.inputs["Emission Strength"].default_value=.23
vanilla=mat("Vanilla",(.88,.69,.47),.37)
chips=[mat("Candy",v,.325) for v in ((.66,.025,.03),(.006,.32,.52),(.79,.46,.035),(.07,.5,.29))]


def frozen_slab(surface,low,high):
    # Two soft dark biscuits around one layer of vanilla, continuous even
    # on the tooth marks and on the rounded ends of a mouse.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    pos=nodes.new("ShaderNodeSeparateXYZ")
    link(nodes.new("ShaderNodeTexCoord").outputs["Object"],pos.inputs[0])
    def bound(op,z):
        n=nodes.new("ShaderNodeMath")
        n.operation=op
        link(pos.outputs["Z"],n.inputs[0])
        n.inputs[1].default_value=z
        return n.outputs[0]
    inside=nodes.new("ShaderNodeMath")
    inside.operation="MULTIPLY"
    link(bound("GREATER_THAN",low),inside.inputs[0])
    link(bound("LESS_THAN",high),inside.inputs[1])
    split=nodes.new("ShaderNodeMixRGB")
    link(inside.outputs[0],split.inputs[0])
    split.inputs[1].default_value=(*baseColor,1)
    split.inputs[2].default_value=(*creamColor,1)
    bs=nodes["Principled BSDF"].inputs
    link(split.outputs[0],bs["Base Color"])
    bs["Roughness"].default_value=.68
    bs["Coat Weight"].default_value=0


def biscuit(surface):
    # Recessed docking holes in a four by four grid. UVs live on the
    # individual lid, so the dimples travel with the wafer as it sinks.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    bs=nodes["Principled BSDF"].inputs
    bs["Coat Weight"].default_value=0
    bs["Specular IOR Level"].default_value=.17
    bs["Roughness"].default_value=.69
    repeat=nodes.new("ShaderNodeVectorMath")
    repeat.operation="FRACTION"
    uv=nodes.new("ShaderNodeTexCoord").outputs["UV"]
    link(uv,repeat.inputs[0])
    radial=nodes.new("ShaderNodeVectorMath")
    radial.operation="DISTANCE"
    link(repeat.outputs[0],radial.inputs[0])
    radial.inputs[1].default_value=(.5,.5,0)
    ramp=nodes.new("ShaderNodeValToRGB")
    link(radial.outputs["Value"],ramp.inputs[0])
    ramp.color_ramp.interpolation="EASE"
    a,b_=ramp.color_ramp.elements
    a.position=.062
    a.color=(.003,.001,.0005,1)
    b_.position=.173
    b_.color=(*topColor,1)
    # The four central vents sit underneath a key legend. Press them
    # lightly so that the strong perimeter pattern never obscures a label.
    dist=nodes.new("ShaderNodeVectorMath")
    dist.operation="DISTANCE"
    link(uv,dist.inputs[0])
    dist.inputs[1].default_value=(2,2,0)
    contrast=nodes.new("ShaderNodeMapRange")
    link(dist.outputs["Value"],contrast.inputs["Value"])
    for k,v in (("From Min",1.10),("From Max",1.62),("To Min",.155)):
        contrast.inputs[k].default_value=v
    ink=nodes.new("ShaderNodeMixRGB")
    link(contrast.outputs[0],ink.inputs[0])
    ink.inputs[1].default_value=(*topColor,1)
    link(ramp.outputs["Color"],ink.inputs[2])
    crumb=nodes.new("ShaderNodeTexNoise")
    crumb.inputs["Scale"].default_value=42
    crumb.inputs["Detail"].default_value=2
    link(nodes.new("ShaderNodeTexCoord").outputs["Object"],crumb.inputs[0])
    grain=nodes.new("ShaderNodeMixRGB")
    grain.blend_type="OVERLAY"
    grain.inputs[0].default_value=.50
    link(ink.outputs[0],grain.inputs[1])
    link(crumb.outputs["Fac"],grain.inputs[2])
    link(grain.outputs[0],bs["Base Color"])
    bump=nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value=.62
    bump.inputs["Distance"].default_value=.13
    link(ink.outputs[0],bump.inputs["Height"])
    link(bs["Normal"].links[0].from_socket,bump.inputs["Normal"])
    link(bump.outputs["Normal"],bs["Normal"])


if recipe=="IceCream":
    biscuit(facet)
    ice=filling.node_tree.nodes["Principled BSDF"].inputs
    ice["Emission Color"].default_value=(*creamColor,1)
    ice["Emission Strength"].default_value=.34


def ice_sandwich(x,y,w,h,cut,scale,standard):
    down=globals().get("style") in ("push","pressed")
    rings=[]
    for inset,z,idx in ((.041,-.012,0),(.013,.02,1),(.015,.055,1),(.038,.074,1),
                        (.052,.078,2),(.027,.105,2),(.024,.174,2),(.043,.224,2),
                        (.024,.229,2),(.018,.273,1),(.027,.303,1),(.042,.317,3),(.153,.317,4)):
        # Expose a broad vanilla edge at the front. Keep the raised wafer
        # centered on the same action face as the layered wafer mold.
        top=z>.225
        press=1 if down else 0
        d=inset+(.038 if down and top else -.018 if down and idx==2 else 0)
        lip=.167 if top else .018 if idx==2 else 0
        offset=.068*press if top else 0
        if cut:
            # Fit the shoulder and slope dies into the same shortened wafer
            # as the other keys. Leave the full footprint for the filling.
            start=y+d*scale
            height=h-2*d*scale
            path=[(u,v+h*(offset-lip*(v-start)/height)) for u,v in standard(d)]
        elif idx==4:
            path=dieset["rounded"](x+w*d,y+h*(d-.084+offset),w*(1-2*d),h*(1-2*d),.079)
        else:
            path=dieset["rounded"](x+w*d,y+h*(d+offset),w*(1-2*d),h*(1-2*d-lip),min(.123,.15*min(w,h)))
        if down:z-=min(.102,max(0,z-.074)*.68)
        rings.append((path,z*scale,idx))
    lid=loft("Vanilla ice cream sandwich",rings,[sole,wall,filling,facet,facet])
    mesh=lid.data
    uv=mesh.uv_layers.new()
    poly=rings[-2][0]
    x0=min(u for u,v in poly)
    y0=min(v for u,v in poly)
    dx=max(u for u,v in poly)-x0
    dy=max(v for u,v in poly)-y0
    cols,rows=round(4*w),round(4*h)
    # Center the quiet patch at (2,2), including on the wider keypad keys.
    for face_ in mesh.polygons:
        if face_.material_index not in (3,4):continue
        for loop in face_.loop_indices:
            index=mesh.loops[loop].vertex_index
            u,v=rings[index//len(poly)][0][index%len(poly)]
            uv.data[loop].uv=(2+((u-x0)/dx-.5)*cols,2+((v-y0)/dy-.5)*rows)
    return lid


def creme_de_menthe(surface, lower, upper, face):
    # Section the same pour through the bevels, side pieces and mouse body.
    # Dark buttons form the top layer over an exposed mint bed. A narrow
    # chocolate rim separates that bed from the filling on the cut edge.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    axis=nodes.new("ShaderNodeSeparateXYZ")
    link(nodes.new("ShaderNodeTexCoord").outputs["Object"],axis.inputs[0])
    cocoa=(.054,.022,.016,1)
    color=nodes.new("ShaderNodeRGB").outputs[0]
    color.default_value=cocoa
    for z,tint in ((lower,(.27,.65,.365,1)),(upper,cocoa),(face,(.155,.445,.246,1))):
        above=nodes.new("ShaderNodeMath")
        above.operation="GREATER_THAN"
        link(axis.outputs["Z"],above.inputs[0])
        above.inputs[1].default_value=z
        layer=nodes.new("ShaderNodeMixRGB")
        link(above.outputs[0],layer.inputs[0])
        link(color,layer.inputs[1])
        layer.inputs[2].default_value=tint
        color=layer.outputs[0]
    link(color,nodes["Principled BSDF"].inputs["Base Color"])


def cookies_and_cream(surface):
    # Slice a single volume of crushed biscuits through the cream. Object
    # coordinates keep the chips in place on the bevels and breakaway pieces.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    xyz=nodes.new("ShaderNodeTexCoord").outputs["Object"]
    scale=nodes.new("ShaderNodeVectorMath")
    scale.operation="MULTIPLY"
    # The shallow camera foreshortens pieces on the front wall.
    scale.inputs[1].default_value=(1,1,.62)
    link(xyz,scale.inputs[0])
    def noise(frequency):
        n=nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value=frequency
        n.inputs["Detail"].default_value=2
        link(scale.outputs[0],n.inputs["Vector"])
        return n.outputs
    warp=nodes.new("ShaderNodeVectorMath")
    warp.operation="MULTIPLY_ADD"
    link(noise(5)["Color"],warp.inputs[0])
    warp.inputs[1].default_value=(.26,.20,.24)
    link(scale.outputs[0],warp.inputs[2])
    chunks=nodes.new("ShaderNodeTexVoronoi")
    chunks.inputs["Scale"].default_value=2.03
    link(warp.outputs[0],chunks.inputs["Vector"])
    # Scattered crumbs around the broken pieces. The soft cocoa halo
    # makes deeper pieces show through the white chocolate.
    crumbs=nodes.new("ShaderNodeMath")
    crumbs.operation="MULTIPLY"
    link(noise(8)["Fac"],crumbs.inputs[0])
    crumbs.inputs[1].default_value=1.105
    blend=nodes.new("ShaderNodeMath")
    blend.operation="MINIMUM"
    link(chunks.outputs["Distance"],blend.inputs[0])
    link(crumbs.outputs[0],blend.inputs[1])
    tint=nodes.new("ShaderNodeValToRGB")
    stops=tint.color_ramp.elements
    stops[0].position=.128
    stops[0].color=(.012,.005,.004,1)
    stops[1].position=.43
    stops[1].color=(.59,.51,.425,1)
    stops.new(.25).color=(.028,.012,.008,1)
    stops.new(.294).color=(.113,.074,.063,1)
    stops.new(.36).color=(.396,.326,.281,1)
    link(blend.outputs[0],tint.inputs[0])
    link(tint.outputs[0],nodes["Principled BSDF"].inputs["Base Color"])


def graham_cracker(surface):
    # Work in key pitches so the grain and docking holes keep their size
    # across the different tablet molds, torn edges and curved mouse body.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    bs=nodes["Principled BSDF"]
    bs.inputs["Coat Weight"].default_value=0
    bs.inputs["Roughness"].default_value=.73
    xyz=nodes.new("ShaderNodeTexCoord").outputs["Object"]
    def grain(scale):
        noise=nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value=scale
        noise.inputs["Detail"].default_value=2
        link(xyz,noise.inputs["Vector"])
        return noise.outputs["Fac"]
    def mix(fraction,a,b):
        m=nodes.new("ShaderNodeMixRGB")
        link(fraction,m.inputs[0])
        for i,v in enumerate((a,b),1):
            if isinstance(v,tuple):m.inputs[i].default_value=(*v,1)
            else:link(v,m.inputs[i])
        return m.outputs[0]
    def ramp(source,points):
        curve=nodes.new("ShaderNodeValToRGB")
        stops=curve.color_ramp.elements
        stops.remove(stops[1])
        for i,(pos,rgb) in enumerate(points):
            stop=stops.new(pos) if i else stops[0]
            stop.position=pos
            stop.color=(*rgb,1)
        link(source,curve.inputs[0])
        return curve.outputs[0]
    def math_node(op,a,b):
        node=nodes.new("ShaderNodeMath")
        node.operation=op
        link(a,node.inputs[0])
        if isinstance(b,float):node.inputs[1].default_value=b
        else:link(b,node.inputs[1])
        return node.outputs[0]
    def grey(value):
        return (value,)*3
    crumb=grain(14)
    crust=ramp(crumb,[(.29,(.125,.048,.008)),(.44,(.365,.181,.026)),
                      (.56,(.585,.319,.073)),(.72,(.83,.532,.224))])
    toast=grain(2.25)
    # Score long fingers across the biscuit and a central break across
    # them. Carry each crease down the front and side faces so it
    # stays readable even where the keys hide nearly all of the top surface.
    axis=nodes.new("ShaderNodeSeparateXYZ")
    link(xyz,axis.inputs[0])
    x,y,z=axis.outputs
    dx=math_node("PINGPONG",x,.75)
    dy=math_node("PINGPONG",y,2.25)
    crease=math_node("MINIMUM",dx,dy)
    def perforations(across,along):
        segment=math_node("PINGPONG",math_node("ADD",along,z),1/6)
        return math_node("MAXIMUM",across,math_node("MULTIPLY",segment,.39))
    slits=math_node("MINIMUM",perforations(dx,y),perforations(dy,x))
    score=ramp(crease,[(.012,grey(.46)),(.036,grey(.56)),(.055,grey(.90)),(.084,grey(.69))])
    cuts=ramp(slits,[(.024,grey(.025)),(.04,grey(1))])
    # Two larger holes flank each finger, with a smaller hole between
    # rows. The light lip surrounds a dark, pressed-in crumb.
    def pin(x,y):
        return math_node("ADD",math_node("MULTIPLY",x,x),math_node("MULTIPLY",y,y))
    row=math_node("PINGPONG",y,.34)
    large=pin(math_node("SUBTRACT",dx,.375),math_node("SUBTRACT",row,.34))
    small=pin(math_node("SUBTRACT",dx,.75),row)
    distance=math_node("MINIMUM",large,math_node("MULTIPLY",small,2.4))
    relief=ramp(distance,[(.001,grey(.035)),(.003,grey(.35)),(.005,grey(.92)),(.009,grey(.69))])
    normal=nodes.new("ShaderNodeSeparateXYZ")
    link(nodes.new("ShaderNodeNewGeometry").outputs["Normal"],normal.inputs[0])
    top=ramp(normal.outputs["Z"],[(.63,(0,)*3),(.9,(1,)*3)])
    holes=mix(top,grey(.69),relief)
    height=mix(ramp(crease,[(.045,grey(0)),(.09,grey(1))]),score,holes)
    height=math_node("MINIMUM",height,cuts)
    biscuit=mix(height,(.046,.012,.002),mix(toast,(.515,.255,.045),crust))
    link(biscuit,bs.inputs["Base Color"])
    bump=nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value=.74
    bump.inputs["Distance"].default_value=.055
    link(mix(math_node("MULTIPLY",crumb,.59),height,crumb),bump.inputs["Height"])
    link(bump.outputs["Normal"],bs.inputs["Normal"])


def peppermint_bark(surface,depth,ribbon):
    # A single material across the whole casting keeps the confection in
    # register on bevels, torn stock, the keypad and the mouse's curved back.
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    xyz=nodes.new("ShaderNodeTexCoord").outputs["Object"]
    axis=nodes.new("ShaderNodeSeparateXYZ")
    link(xyz,axis.inputs[0])
    def above(z):
        test=nodes.new("ShaderNodeMath")
        test.operation="GREATER_THAN"
        link(axis.outputs["Z"],test.inputs[0])
        test.inputs[1].default_value=z
        return test.outputs[0]
    fruit=(.68,.004,.024,1)
    coating=(.665,.47,.402,1)
    layers=nodes.new("ShaderNodeMixRGB")
    link(above(depth),layers.inputs[0])
    layers.inputs[1].default_value=(.042,.013,.017,1)
    layers.inputs[2].default_value=fruit
    # Broken sugar flecks, embedded in the upper pour only.
    flecks=nodes.new("ShaderNodeTexVoronoi")
    flecks.distance="MANHATTAN"
    flecks.inputs["Scale"].default_value=2.45
    warp=nodes.new("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value=2.9
    warp.inputs["Detail"].default_value=1
    link(xyz,warp.inputs["Vector"])
    irregular=nodes.new("ShaderNodeVectorMath")
    irregular.operation="MULTIPLY_ADD"
    link(warp.outputs["Color"],irregular.inputs[0])
    irregular.inputs[1].default_value=(.24,.19,.09)
    link(xyz,irregular.inputs[2])
    link(irregular.outputs[0],flecks.inputs["Vector"])
    candy=nodes.new("ShaderNodeValToRGB")
    ramp=candy.color_ramp
    ramp.elements[0].position=.156
    ramp.elements[0].color=fruit
    ramp.elements[1].position=.30
    ramp.elements[1].color=coating
    ramp.elements.new(.205).color=(.96,.763,.674,1)
    link(flecks.outputs["Distance"],candy.inputs[0])
    bark=nodes.new("ShaderNodeMixRGB")
    link(above(depth+ribbon),bark.inputs[0])
    link(layers.outputs[0],bark.inputs[1])
    link(candy.outputs[0],bark.inputs[2])
    link(bark.outputs[0],nodes["Principled BSDF"].inputs["Base Color"])


def pour_bands(surface,upper,lower):
    nodes=surface.node_tree.nodes
    link=surface.node_tree.links.new
    axis=nodes.new("ShaderNodeSeparateXYZ")
    link(nodes.new("ShaderNodeTexCoord").outputs["Object"],axis.inputs[0])
    coord=nodes.new("ShaderNodeMapRange")
    coord.inputs["From Min"].default_value=-5
    coord.inputs["From Max"].default_value=5
    link(axis.outputs["Y"],coord.inputs["Value"])
    tint=nodes.new("ShaderNodeValToRGB")
    tint.color_ramp.interpolation="CONSTANT"
    stops=tint.color_ramp.elements
    stops[0].color=(*glaze(baseColor,1.31),1)
    stops[1].position=.5+upper/10
    stops[1].color=(*glaze(strawberry,.76),1)
    stops.new(.5+lower/10).color=(*glaze(vanillaColor,.77),1)
    link(coord.outputs[0],tint.inputs[0])
    link(tint.outputs[0],nodes["Principled BSDF"].inputs["Base Color"])


def ice_cream(name,color):
    return [mat(name+" "+label,glaze(color,m),rough,0,.16)
            for label,m,rough in (("base",.52,.44),("slope",.75,.37),("lip",1.10,.31),
                                  ("stamp",.71,.365),("face",1,.37))]

strawberry=(.69,.235,.307)
vanillaColor=(.83,.658,.442)
if recipe=="Neapolitan":
    pours={"Strawberry":ice_cream("Strawberry",strawberry),"Vanilla":ice_cream("Vanilla",vanillaColor)}


if recipe=="PeanutCups":
    # Matte stock, black glassine and satin milk chocolate have very different
    # responses to the same strip lights. Share the die with the mouse mold.
    def paper(name,color):
        p=mat(name,color,.62,0,.36)
        shader=p.node_tree.nodes['Principled BSDF'].inputs
        shader['Coat Weight'].default_value=0
        shader['Specular IOR Level'].default_value=.19
        return p
    groove=paper("Ivory folding carton",(.72,.55,.348))
    crease=paper("Uncoated cut edge",(.405,.218,.092))
    stripe=paper("Burnt orange ink",(.63,.109,.008))
    brass=paper("Black glassine",(.004,.0026,.0021))
    edgeLight=paper("Pleat edges",(.023,.014,.010))
    wall=mat("Milk chocolate flutes",(.115,.031,.009),.36,0,.13)
    lid=mat("Soft rolled lip",(.178,.050,.015),.32)
    facet=mat("Set milk chocolate",(.065,.016,.005),.433,0,.09)
    facet.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value=.24
    truffle=facet


def peanut_cup(x,y,w,h,cut,standard):
    # Lay the pleats out by distance, so they also wrap around the two
    # clipped keypad keys and the long thumb buttons without bunching up.
    short=min(w,h)
    folds=round(25*(w+h)/(2*short))
    count=4*folds
    if cut:
        path=standard(.008)
    else:
        # A circle on square keys. Stretch only the middle on longer molds.
        path=[]
        for i in range(96):
            a=(i+.5)*math.pi/48
            c,s=math.cos(a),math.sin(a)
            path.append((x+w/2+.49*(c*short+math.copysign(w-short,c)),
                         y+h/2+.49*(s*short+math.copysign(h-short,s))))
    lengths=[0]
    for a,b_ in zip(path,path[1:]+path[:1]):
        lengths.append(lengths[-1]+math.dist(a,b_))
    j=0
    points=[]
    for i in range(count):
        distance=lengths[-1]*i/count
        while lengths[j+1]<distance:j+=1
        t=(distance-lengths[j])/(lengths[j+1]-lengths[j])
        u,v=path[j];u2,v2=path[(j+1)%len(path)]
        points.append((u+t*(u2-u),v+t*(v2-v)))
    normals=[]
    for i,(u,v) in enumerate(points):
        a,b_=points[i-1];c,d=points[(i+1)%count]
        length=math.hypot(c-a,d-b_)
        normals.append(((d-b_)/length,(a-c)/length))
    levels=[]
    pressed=globals().get("style") in ("pressed","push")
    # Inset from the rim, pleat amplitude, elevation, material index.
    # The black liner folds back inside itself, leaving a deep shadow
    # between its paper edge and the fine ribs on the chocolate shoulder.
    for inset,pleat,z,shade in [
            (.090,.012,-.012,0),(.080,.021,.036,0),(.032,.026,.183,0),
            (.022,.024,.228,0),(.023,.024,.243,1),(.033,.021,.241,1),
            (.046,.016,.195,0),(.057,.011,.169,0),(.069,.012,.224,2),
            (.065,.011,.267,2),(.070,.010,.294,2),(.077,.006,.315,3),
            (.084,.003,.326,3),(.093,.001,.330,3),(.101,0,.328,2),
            (.114,0,.318,4),(.127,0,.315,4),(.156,0,.315,4)]:
        # Compress the cup inside its stationary liner on the downstroke.
        # The pleated paper opens a little to reveal the peanut butter.
        if pressed and shade>=2:
            z-=.085
            if shade==3:shade=5
        contour=[]
        for i,((u,v),(nx,ny)) in enumerate(zip(points,normals)):
            depth=short*(inset+pleat*(1,0,-1,0)[i%4])
            if cut:
                # On a narrow clipped corner, intersecting normals would
                # invert the top face. Taper the die about its center.
                nx,ny=(u-x-w/2)*2/w,(v-y-h/2)*2/h
            if pressed and shade>=2:
                depth+=.030*short
                v+=.068*short
            contour.append((u-nx*depth,v-ny*depth))
        levels.append((contour,z,shade))
    return loft("Buttercup in pleated paper",levels,[brass,edgeLight,wall,lid,facet,filling])


def smore(x,y,w,h,cut,scale,path,materials):
    # Sandwich a soft pillow between a fixed biscuit and the rigid chocolate.
    # The compressed center displaces filling into lobes at either side.
    pose=globals().get("style")
    down=pose in ("pressed","push")
    materials[5]=marshmallow
    levels=[]
    def layer(d,z,shade,puff=0):
        contour=path(d)
        points=[]
        for i,((u,v),(a,b_)) in enumerate(zip(contour,contour[1:]+contour[:1])):
            # Subdivide the long edges of every ring at matching intervals.
            steps=16 if (i+1)%(9 if cut else 7)==0 else 1
            for step in range(steps):
                px=u+(a-u)*step/steps
                py=v+(b_-v)*step/steps
                dx=(px-x)/w-.5
                dy=(py-y)/h-.5
                if puff:
                    # Ease round the clipped corners of the two angled keys too.
                    corner=(4*dx*dy)**4
                    wave=math.sin(5*pi*dx+.5)
                    bulge=(.085 if down else .024)+.022*math.cos(5*pi*dy)
                    px+=w*dx*puff*(bulge-.32*corner)
                    lip=.034+.041*wave if dy>0 else .009+.015*wave
                    py+=h*puff*dy*(lip-.27*corner)
                    if down and dy>0:
                        py+=h*puff*dy*(.069-.192*math.exp(-26*dx*dx))
                if down and shade in (2,3,4):
                    px-=.08*w*dx
                    py-=.08*h*dy
                    py+=h*(.068 if not cut else .03)
                if pose=="pressed":
                    # The tilted sandwich projects beyond the crop at the foot
                    # of a key. Continue the cream into that stationary strip.
                    if shade==5:
                        py+=h*max(0,dy)*.195
                    elif shade in (2,3,4):
                        # Follow the lower bevel only. The stamp must stay
                        # registered with the HUD's scaled icon and cooldown.
                        py+=h*max(0,.216-z)*.75
                points.append((px,py))
        levels.append((points,z*scale,shade))
    layer(.041,-.012,0)
    layer(.035,.025,1)
    layer(.046,.048,1)
    # The upper lip sinks into the marshmallow on the downstroke.
    for inset,z,fullness in ((.095,.052,0),(.063,.069,.57),(.053,.114,1),
                             (.058,.161,.92),(.081,.194,.48),(.124,.196,0)):
        layer(inset,.048+(z-.048)*(.37 if down else 1),5,fullness)
    for inset,z,shade in ((.094,.198,2),(.086,.222,2),(.091,.271,2),(.111,.308,2),
                          (.129,.318,2),(.135,.312,3),(.144,.308,3),(.153,.314,4),(.17,.317,4)):
        layer(inset,z-(.098 if down else 0),shade)
    return loft("Chocolate on soft marshmallow",levels,materials)


def flavored_cap(x,y,w,h,name,cut,scale,standard,band):
    if recipe=="IceCream":return ice_sandwich(x,y,w,h,cut,scale,standard)
    if recipe=='PeanutCups':return peanut_cup(x,y,w,h,cut,standard)
    materials=[groove,wall,lid,line,facet,filling]
    if recipe=="Neapolitan":
        if band is None:
            row=round(y-offY-.15)
            band="Strawberry" if row==0 else "Vanilla" if row in (1,2) else "Cocoa"
        materials=pours.get(band,materials)
    def ring_path(d):
        if cut or recipe in ("Caramel","DarkChocolate"):
            return standard(d)
        q=d*scale
        bounds=(x+w*q,y+h*q,w*(1-2*q),h*(1-2*q))
        if recipe=="ChocolateCherry":return dieset["cherry_heart"](*bounds)
        if recipe=="ChocolateOrange":return dieset["orange_segment"](*bounds)
        if recipe=="WhiteChocolate":return dieset["ivory_outline"](*bounds)
        if recipe=="PeanutButter":return dieset["cup_outline"](*bounds,.63,.072*max(0,1-q/.14))
        if recipe=="MintChocolate":return dieset["cup_outline"](*bounds,.63,0)
        return dieset["layered_outline"](x,y,w,h,q)
    if recipe=="Smores":return smore(x,y,w,h,cut,scale,ring_path,materials)
    # A wafer, its filling, a glossy shoulder and a second small step into the stamp.
    strata=[(.007,-.02,0),(.002,.06,1),(.012,.101,1),(.025,.148,1),(.04,.177,5),
            (.056,.216,5),(.061,.229,1),(.078,.266,1),(.097,.296,2),(.111,.308,2),
            (.129,.318,2),(.135,.312,3),(.144,.308,3),(.153,.314,4),(.17,.317,4)]
    if recipe in ('Caramel','DarkChocolate','Neapolitan'): strata=[(d,z,i if i!=5 else 1) for d,z,i in strata]
    if recipe=="Brownie":strata=[(d,z,5 if .077<d<.109 else 1 if i==5 else i) for d,z,i in strata]
    mold=loft("Confection "+name,[(ring_path(d),z*scale,i) for d,z,i in strata],materials)
    # Garnishes stay in the outer gutter, out of the icon and numeral fields.
    if not cut and recipe in ("BirthdayCake","CookiesCream","PeppermintBark","Pretzel","Macadamia","Coconut"):
        import random
        rng=random.Random(int(10000*x+300*y))
        for i in range(5 if recipe!="CookiesCream" else 3):
            t=.23+i*.125+rng.random()*.07
            s=.156+rng.random()*.045
            if i%2:s=1-s
            if recipe in ("Macadamia","Coconut") and i>2:continue
            a=rng.random()*pi
            r=.021+rng.random()*.009
            chip=(chips[i%4] if recipe=="BirthdayCake" else chips[0] if recipe=="PeppermintBark" else
                  filling if recipe=="CookiesCream" else wall if recipe=="Macadamia" else vanilla)
            ball("Garnish",pt(x+w*t,y+h*s,.318*scale),(r,r*.54,.007),chip,a)
    return mold

