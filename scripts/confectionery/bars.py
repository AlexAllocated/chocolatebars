"""MOOQUAKE • mold the playable bar. Layout and print measurements in key pitches."""
exec(open('studio.py').read())
from mathutils import Matrix
import csv,sys,os
flavor='milk'
device,style=which.split('-')
refill=style.startswith('refill')
if refill:style=style[len('refill'):]
classic=device=='tartarus'
pro=device=='tartarusV2Pro'
stick_pose=pro and style in ('cardinals','diagonals')
pad=classic or pro
shoulders=style in ("shoulder","corner")
flanks=shoulders or style in ("sides","nibbled")
stock=style=='stock'
crown=style=='wrapped' or stock
both=style=='both'
L=style in ('left','both')
R=style in ('right','both')
keys=[]
for idx,name,x,y,w,h,part in csv.reader(open('pieces.tsv'),delimiter='\t'):
    if idx!=device or (refill and part=='thumb'):continue
    keys.append(dict(name=name,x=float(x),y=float(y),w=float(w),h=float(h),thumb=part=='thumb'))
x0=min(t['x'] for t in keys)
y0=.12 if classic else .16 if pro else .2
rows=5 if pro else 4
height=rows+(.45 if classic else .24)
extent=max(t['x']+t['w'] for t in keys)-x0+.3
if pad:extent=11.40 if pro else 9.42
rawW=round(extent,3)
# Measure each flavor's slab in key pitches. Keep the projected foot
# fixed for shared wrappers and snaps by trading wall height for top face.
recipe=os.environ.get("TABLET_RECIPE","Chocolate")
bitten=style=="bite" and recipe!="PeanutCups"
standard_depth=.825
thick={"Smores":.27,"PeanutCups":.095}.get(recipe,standard_depth)
capZ=.331
tiltX=.206
tiltY=.385
# The minimalist break masks fit the flat deck exactly, without projected
# side walls. Keep the cap legends legible as the cover rolls past.
loose=style in ("loose","push")
flat_pose=loose or style in ("intact","backing","pressed")
if flat_pose:
    tiltX=tiltY=0
rightGap=.285
lowerGap=.505
bleed=.06
wrap=1.185
offX=(wrap if L else 0)+bleed
offY=.74+bleed
W=round(rawW+(L+R)*wrap+2*bleed,3)
H=round(height+offY+bleed,3)
for t in keys:
    t['x']+=offX-x0+.15;t['y']+=offY-y0+.15
surfaceW=W;surfaceH=H
W+=rightGap;H+=lowerGap
center=W*.5,H*.5
def pt(x,y,z=0):
    return (x-center[0],center[1]-y,z)
def flat(name,outline,z1,z2,r,material):
    coords=[pt(x,y,z) for z in (z1,z2) for x,y in outline]
    n=len(outline)
    faces=[tuple(range(n)),tuple(reversed(range(n,n*2)))]
    for i in range(n):faces.append((i,i+n,(i+1)%n+n,(i+1)%n))
    obj=addmesh(name,coords,faces,material,False)
    bev=obj.modifiers.new('Softened corners','BEVEL');bev.segments=6;bev.width=r;bev.harden_normals=True
    wn=obj.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return obj
exec(Path(__file__).with_name("caps.py").read_text())
if recipe=="IceCream":
    frozen_slab(groove,-.54,-.16)
elif recipe=="Smores":
    graham_cracker(groove)
elif recipe=="MintChocolate":
    creme_de_menthe(groove,-.56,-.225,-.058)
elif recipe=="CookiesCream":
    cookies_and_cream(groove)
elif recipe=="PeppermintBark":
    peppermint_bark(groove,-.425,.115)
    cocoa=wall
elif recipe=="Neapolitan":
    # Place the seams under the break lines between the physical rows. Object
    # coordinates keep the bands continuous down the projected side walls.
    pour_bands(groove,center[1]-offY-1.115,center[1]-offY-3.115)
# A straight-on fracture pose catches the studio light head-on. Preserve
# the dark legend field while keeping the gloss on the raised edges.
if flat_pose and recipe in ("Smores","MintChocolate"):
    facet=mat("Matte chocolate",glaze(topColor,.70),.52)
    glaze_shader=facet.node_tree.nodes["Principled BSDF"].inputs
    glaze_shader["Coat Weight"].default_value=0
    glaze_shader["Specular IOR Level"].default_value=.25
def ring(name,x,y,z,r,radius,material):
    b.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=radius,major_segments=128,minor_segments=12,location=pt(x,y,z))
    o=b.context.object;o.name=name;o.data.materials.append(material)
    for p in o.data.polygons:p.use_smooth=True
def cup(x,y,r,isolated=False):
    # Corrugated foil around an actual segmented praline.
    n=320;v=[];f=[]
    sections=[(1,-.01,.007),(1,.095,.016),(.985,.225,.02),(.964,.258,.021),(.934,.241,.021),(.905,.14,.016),(.863,.06,.003)]
    for j,(a,z,q) in enumerate(sections):
        for i in range(n):
            angle=i*2*pi/n;rr=r*(a+q*cos(angle*40))
            v.append(pt(x+rr*cos(angle),y+rr*sin(angle),z+.016*cos(angle*40)))
            if j:
                u=j*n+i;w=j*n+(i+1)%n;f.append((u-n,u,w,w-n))
    o=addmesh('Fluted praline foil',v,f,brass)
    o.data.materials.append(edgeLight)
    for poly in o.data.polygons:
        a=poly.index//n
        if a in (1,2,3):poly.material_index=1
    cx,cy,_=pt(x,y)
    revolve('Chocolate rosette',cx,cy,r,r,[(.927,.01),(.92,.14),(.899,.19),(.847,.205),(.2,.21)],bitter,2)
    ring('Glint',x,y,.19,r*.89,.016,edgeLight)
    if style=="backing":return
    if stick_pose:
        # Cast alternate directions together. Their raised neighbors and
        # the center dome still occlude and shade the sunken pieces.
        color=facet.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value
        inset=mat('Depressed chocolate',tuple(c*.39 for c in color[:3]),.48,0,.14)
        seam=mat('Well',(.009,.003,.002),.46)
    for i in range(8):
        axis=-pi/2+i*pi/4
        if isolated:
            # Spread the eight segments across the sheet in compass order.
            x=1+1.39*i-.871*cos(axis)
            y=5.76-.871*sin(axis)
        def arc(rr,da):return (x+r*rr*cos(axis+da),y+r*rr*sin(axis+da))
        down=stick_pose and (isolated or i%2==int(style=='diagonals'))
        profile=[(0,.181,0),(.008,.218,0),(.024,.291,1),(.046,.333,2),(.065,.346,2),(.079,.348,3)]
        if down:
            # The outer rim stays put. Bevel inward to a recessed face
            # just above the floor of the chocolate rosette.
            profile=[(-.003,.184,0),(-.003,.246,0),(.013,.296,1),(.029,.297,2),
                     (.052,.239,0),(.072,.221,0),(.089,.235,2),(.102,.237,3)]
        steps=[]
        for d,z,idx in profile:
            inner=.321+d;outer=.862-d
            d0=.356-d*.83;d1=.374-d*.62
            points=[arc(outer,k*d1/6) for k in range(-6,7)]+[arc(inner,k*d0/5) for k in range(5,-6,-1)]
            steps.append((list(rpath(points,.048)),z,idx))
        if down:
            loft('Pressed wedge',steps,[seam,wall,lid,inset])
        else:
            loft('Thumb segment',steps,[sole,wall,lid,facet])
    revolve('Truffle dome',cx,cy,r,r,[(.337,.11),(.334,.25),(.311,.335),(.268,.383),(.16,.41),(.1,.416)],truffle,2)
    if classic:
        curve=[]
        for j in range(42):
            a=j*.288;rr=r*(.014+.0061*j)
            curve.append(pt(x+cos(a)*rr,y+sin(a)*rr,.435-rr**2*.56))
        cord('Caramel swirl',curve,.024,toffee)
# Edges in screen coordinates.
bounds=[]
for row in range(rows):
    group=[k for k in keys if abs(k['y']-offY-.15-row)<.02 and not k['thumb']]
    left=min(t['x'] for t in group)
    right=max(t['x']+t['w'] for t in group)
    if pad:right=rawW+offX-.15
    bounds.append([round(left,4),round(right,4)])
apron=(standard_depth-thick)*tiltY
if recipe=="PeanutCups" and not pad and not flat_pose:
    # The square edge of the card projects slightly farther than the bevel
    # on a chocolate slab. Tuck it inside the sealed keyboard's bottom fold.
    apron-=.025
refill_edge=7.04 if pro else 6.48
# One five-column casting supplies both sides of every standard keyboard.
# Only one end is sampled per group. The top right has spare room
# above P, the bottom left beside Z. Keep the arc outside the live caps.
def flank(right):
    x=surfaceW-.065 if right else -.28
    y=offY-(1.045 if shoulders else .004)
    foot=surfaceH-bleed+apron
    if style=="nibbled" and not right:
        marks=[(0,2.08),(.475,1.91),(.91,1.36),(1.22,.72),(1.42,0)]
    elif right and style=="corner":
        # Leave a ledge between the header tear and the first tooth.
        marks=[(1.16,0),(1.11,.63),(.98,1.38),(.655,2.025),(0,2.565)]
    elif right and style=="nibbled":
        marks=[(1.16,0),(1.06,.47),(.85,.93),(.555,1.39),(0,1.765)]
    else:
        return [(x,y),(x,foot)]
    def point(depth,distance):
        return (x-depth,y+distance) if right else (x+depth,foot-distance)
    face=[] if right else [(x,y)]
    dips=(.144,.168,.17,.187) if right else (.187,.17,.169,.145)
    for (a,start),(z,end),dip in zip(marks[:-1],marks[1:],dips,strict=True):
        dx,dy=z-a,end-start
        chord=math.hypot(dx,dy)
        for j in range(10):
            t=j/10
            d=dip*(4*t*(1-t))**.72*(1 if right else -1)
            face.append(point(a+dx*t+d*dy/chord,start+dy*t-d*dx/chord))
    face.append(point(*marks[-1]))
    if right:face.append((x,foot))
    return face
def edge(which):
    if flanks:return flank(which)
    if recipe=="PeanutCups" and not pad:
        # A folded tray spans the widest keys, even beside the short rows.
        # Only internal snap joints are staggered, by the HUD at draw time.
        x=surfaceW-bleed if which else bleed
        return [(x,offY-(1.045 if crown else .004)),(x,surfaceH-bleed+apron)]
    a=[]
    for i,pair in enumerate(bounds):
        x=pair[which]+(.15 if which else -.15)
        if not which and L:x=bleed
        if which and R:x=surfaceW-bleed
        y=offY+i+.117
        # Keep the full camera and lighting. Only the chocolate ends at the
        # finger section when there is no thumb bar against its right edge.
        if refill and which:x=refill_edge+.007  # Projects .045 past the grid with the camera shear.
        if stock:x+=1.185 if which else -1.185
        if not i:
            # Leave a full, square corner under the rip. This face and
            # the wall next to the first key are one extruded polygon.
            a.append((x,offY-(1.045 if crown else .004)))
        if i and abs(x-a[-1][0])>.001:a.extend([(a[-1][0],y),(x,y)])
        if i==len(bounds)-1:a.append((x,surfaceH-bleed+apron))
    return a
poly=edge(1)
left_edge=edge(0)
if bitten:
    # Rounded tooth impressions cut through the whole pour. The keyboard
    # loses its last step, while the keypad keeps the shoulder of key 23.
    x,y=poly.pop()
    if not pro:
        poly.pop()
        x=poly.pop()[0]
    marks=([(0,.95),(.53,.85),(.96,.52),(1.18,0)] if pro else
           [(0,1.60),(.20,1.13),(.60,.84),(.90,.46),(1.05,0)])
    for (ax,ay),(bx,by),dip in zip(marks,marks[1:],(.165 if pro else .145,.18,.175,.16)):
        dx,dy=bx-ax,by-ay
        chord=math.hypot(dx,dy)
        for j in range(7):
            t=j/7
            depth=dip*(1-(2*t-1)**2)**.72
            poly.append((x-ax-t*dx+depth*dy/chord, y-ay-t*dy-depth*dx/chord))
    poly.append((x-marks[-1][0],y))
if recipe=="Smores" and not flat_pose:
    # A small notch where each break line meets the front lip.
    end,y=poly[-1]
    pitch=1.5
    x=center[0]+math.floor((end-center[0]-.17)/pitch)*pitch
    while x>left_edge[-1][0]+.17:
        poly.extend(((x+.098,y),(x,y-.073),(x-.098,y)))
        x-=pitch
front_corner=poly[-1]
poly.extend(reversed(left_edge))
if recipe=="PeanutCups":
    # The carton folds up along the lower edge, keeping the same projected
    # footprint as a deep chocolate bar even through a snapped joint.
    flat('Paperboard tray',poly,-thick,0,.013,groove)
    if not flat_pose:
        start=left_edge[-1][0]
        finish,fold=front_corner
        span=finish-start
        flat('Fold shadow',rect(start,fold-.203,span,.028),0,.008,.003,crease)
        flat('Turned paper edge',rect(start,fold-.172,span,.172),-.013,.078,.023,groove)
        flat('Carton pinstripe',rect(start,fold-.125,span,.037),.077,.080,.001,stripe)
    cocoa=crease
else:
    slab=flat('Scored tablet',poly,-thick,0,min(.033 if bitten or flanks else .108,thick*.165),groove)
    if bitten:slab.modifiers['Softened corners'].use_clamp_overlap=False
if pro and not refill:
    # Embossed corner flourishes around the thumb rosette.
    for sy in [1,-1]:
        for sx in [1,-1]:
            if sx==-1 and sy==-1:continue
            def flourish(points,thickness=.022):
                cord('Tempered scroll',[(*pt(offX+9.62+sx*u,offY+2.62+sy*v,.005),r) for u,v,r in points],thickness,cocoa)
            flourish([(1.47,1.1,.2),(1.385,1.47,.9),(1.13,1.79,1),(.66,1.91,1),(.27,1.85,.12)])
            flourish([(1.5,1.43,.14),(1.31,1.85,1),(1.08,2.02,.92),(.55,2.12,.14)])
            x=offX+9.62+sx*1.39;y=offY+2.62+sy*2.128
            flat('Diamond',[(x-.074,y),(x,y-.14),(x+.074,y),(x,y+.14)],.0,.038,.017,cocoa)
if classic or pro:
    divider=offX+(6.45 if classic else 6.96)
    # Score the entire thumb joint before wrapping, right up into the
    # unprinted stock. Its exposed length is determined by the paper tear.
    shoulder=.97 if crown else 0
    if not refill:
        flat('Thumb groove',rect(divider-.029,offY+.08-shoulder,.058,height-.16+shoulder+apron),.001,.018,.007,crease if recipe=='PeanutCups' else bitter)
    if classic:
        if recipe=="PeanutCups":
            # A score in the card separates the three wheel cups. Keep the
            # right gutter unprinted where the sleeve meets the thumb bar.
            flat('Wheel fold',rect(offX+5.135,offY+.085,.026,height-.138),.001,.016,.005,crease)
        else:
            flat('Wheel recess',rect(offX+5.145,offY+.085,1.216,height-.138),.001,.039,.018,sole)
if pad and not refill:
    dirs=[t for t in keys if t['thumb'] and t['name'] in ['N','E','S','W']]
    cx=sum(k['x']+k['w']/2 for k in dirs)/4;cy=sum(k['y']+k['h']/2 for k in dirs)/4
    cup(cx,cy,1.255 if classic else 1.418)
if flanks:
    # Trim only the raised decorative pieces using the slab contour.
    # Add playable keys after the cutter has been assigned.
    cutter=None
    if style in ("corner","nibbled"):
        cutter=flat("Corner die",poly,-1,1,.002,groove)
        cutter.modifiers.clear()
        cutter.hide_render=True
    def spare(x,row):
        before=set(s.objects)
        cap(x,offY+.15+row,.935,.935,band="Strawberry" if row<0 else None)
        if cutter:
            for obj in set(s.objects)-before:
                if obj.type!="MESH":continue
                m=obj.modifiers.new("Bitten rim","BOOLEAN")
                m.operation='INTERSECT'
                m.object=cutter
    # Only mold spares that fit whole before the bite. No chopped-off
    # key faces along the straight walls of an exposed end.
    if shoulders:
        for i in range(5):
            cap(bounds[0][0]+i,offY-.85,.935,.935,band="Strawberry")
        spare(bounds[0][1]+.065,-1)
    else:
        for row in (2,3):
            spare(bounds[row][0]-1,row)
    spare(bounds[0][1]+.065,0)
elif crown and not pad:
    # Every column continues under the paper, including the last one
    # revealed when the tear rises away from the end of the bar.
    for i in range(sum(t["y"]==keys[0]["y"] for t in keys)):
        cap(bounds[0][0]+i,offY-.85,.935,.935,band="Strawberry")
if L or R:
    for i,(a,bx) in enumerate(bounds):
        y=offY+.15+i
        if L:
            x=a-1
            while x>bleed+.05:
                cap(x,y,.935,.935);x-=1
        if R and not pad:
            x=bx+.065
            while x+.935<surfaceW-.08:
                cap(x,y,.935,.935);x+=1
if classic and style!="backing":
    cap(offX+4.15,offY+3.15,.935,.935,'Stamp')
    sx=offX+4.618;sy=offY+3.618
    pts=[(.15,-.24),(-.19,.027),(-.047,.035),(-.147,.226),(.19,-.046),(.04,-.052)]
    flat('Lightning signature',[(sx+x,sy+y) for x,y in pts][::-1],.313,.331,.005,line)
pieces=style in ("pieces","pushPieces")
if loose or pieces:
    for obj in s.objects:obj.hide_render=True
for t in ([] if pieces else keys):
    if loose and t["name"] not in ("2","23","27"):continue
    x,y,w,h=t['x'],t['y'],t['w'],t['h'];label=t['name']
    if style=="extension" or (bitten and not pro):
        # One shot contains a free end and, three pitches to its left, the
        # matching interior between two snapped bars. Keep neighboring caps
        # so their shadows fall naturally into both empty corners.
        row=round(y-offY-.15)
        col=round(bounds[row][1]-x-w)
        if row>=2 and col in ((0,3) if row==2 else (0,1,3,4)):continue
    segment=t['thumb'] and label in ['N','NE','E','SE','S','SW','W','NW','31']
    cut='shoulder' if pro and label=='23' else 'slope' if pro and label=='27' else ''
    if not segment and style!="backing":
        radius=.31 if cut and recipe=='PeanutCups' else .23 if t['thumb'] else .126
        cap(x,y,w,h,label,cut,radius,min(1,h/.86))
    if segment:
        if label!='31':
            theta=['N','NE','E','SE','S','SW','W','NW'].index(label)*pi/4
            t['x']=cx+sin(theta)*(.776 if classic else .871)-w/2
            t['y']=cy-cos(theta)*(.776 if classic else .871)-h/2
        t['wedge']=True
    if cut:t['cut']=cut
    if classic and label in ('Up','Click','Down'):t['wheel']=True
if pieces:
    exec(Path(__file__).with_name("pieces.py").read_text())
# Orthographic projection with the upper face fixed to the input coordinates.
shear=Matrix(((1,0,-tiltX,capZ*tiltX),(0,1,tiltY,-capZ*tiltY),(0,0,1,0),(0,0,0,1)))
b.context.view_layer.update()
root=link(b.data.objects.new('Rake',None))
for o in list(s.objects):
    if o!=root:
        o.parent=root
        o.matrix_parent_inverse=shear
b.context.view_layer.update()
cam=b.data.cameras.new('Front');s.camera=link(b.data.objects.new('Orthographic',cam));cam.type='ORTHO';s.camera.location=(0,0,20)
cam.ortho_scale=W
s.render.resolution_x=round(W*int(width));s.render.resolution_y=round(H*int(width))
lamp('Confectionery window',(-4.4,5.5,7.2),720,(1,.87,.72),W*.76,2.7)
lamp('Lintel',(.3,4.8,1.9),295,(1,.76,.57),W,.6)
lamp('Rim',(W*.59,.2,5.6),485,(1,.93,.81),1.7,5.8)
lamp("Front edge",(-.4,-6.9,-1.7),270,(1,.6,.41),W*.71,.67)
lamp("Sunlit right",(W*.69,-.4,-.77),90,(1,.72,.58),3,.81)
lamp('Warm bounce',(-3.8,-5.6,4.2),168,(1,.61,.43),W*.65,3.2)
lamp('High strip',(-2.6,3.8,5),115,(1,.96,.9),W,.43)
lamp('Cool fill',(-W*.62,-1.4,2.6),180,(.85,.95,1),1.15,4)
if style=="pushPieces":
    for light in b.data.lights:
        light.energy*=.61
if stick_pose:
    for obj in s.objects:
        if obj.type in ('MESH','CURVE') and not obj.name.startswith('Pressed wedge'):
            obj.is_holdout=True
    s.render.use_border=True
    s.render.border_min_x=(cx-1.5)/W
    s.render.border_max_x=(cx+1.5)/W
    s.render.border_min_y=1-(cy+1.5)/H
    s.render.border_max_y=1-(cy-1.5)/H
if flanks:
    cam.ortho_scale=W+1.2
    s.render.resolution_x=round((W+1.2)*int(width))
    if shoulders:
        s.camera.location.y+=.30
        s.render.use_border=True
        s.render.border_min_y=.37
        s.render.border_max_y=1.
if crown:
    s.camera.location.y+=.30
    if stock:
        # Give the projecting ends of the continuous solid room to render.
        cam.ortho_scale=W+2.8
        s.render.resolution_x=round((W+2.8)*int(width))
        s.render.resolution_y=round((H+.60)*int(width))
        s.camera.location.y-=.30
    else:
        s.render.use_border=True
        s.render.border_min_y=.53
        s.render.border_max_y=1.
if refill:
    # A narrow window is enough for the bevel, the pitched wall and the
    # return under the wrapper. Preserve the full projection in the PNG.
    margin=1.4 if stock else 0
    s.render.use_border=True
    s.render.border_min_x=(refill_edge+margin-.35)/cam.ortho_scale
    s.render.border_max_x=(refill_edge+margin+(1.14 if stock else .42))/cam.ortho_scale
if bitten:
    s.render.use_border=True
    s.render.border_min_x=(5.0 if pro else 9.1)/W
    s.render.border_max_x=7.5/W if pro else 1.
    s.render.border_max_y=1-(4.55 if pro else 2.63)/H
s.render.filepath=os.path.abspath('bakes/'+which+'.png')
Path('bakes/'+which+'.json').write_text(json.dumps(dict(w=W,h=H,front=surfaceW,foot=surfaceH,keys=keys,top=offY,ox=offX,rows=rows,edges=bounds,style=style,device=device)))
b.ops.render.render(write_still=True)

