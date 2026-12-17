"""Build one foil compartment and detachable button pieces in the original lighting rig."""
from pathlib import Path
import math
# Load the same geometry helpers and materials as the molded mice.
source=Path(__file__).with_name('mold.py').read_text()
exec(source[:source.index('def mouse():')])
cam=b.data.cameras.new('Candy counter')
cam.type='ORTHO'
s.camera=link(b.data.objects.new('Product',cam))
s.camera.location=(0,0,16)
def render(name,w,h,pitch=150):
    cam.ortho_scale=w
    s.render.resolution_x=round(w*pitch);s.render.resolution_y=round(h*pitch)
    s.render.filepath=os.path.abspath(name+'.png')
    b.ops.render.render(write_still=True)

if which=='caps':
    for i,(w,h) in enumerate([(.919,.919),(1.103,1.063),(.848,.808),(1.271,1.46),(1.303,1.071),(1.72,.95),(.947,.947)]):
        prior=set(s.objects)
        tile(i,0,0,w,h)
        render(flavor+str(i),w,h,174)
        for piece in set(s.objects)-prior:b.data.objects.remove(piece,do_unlink=True)
else:
    # Each curve in the rectangular foil cup has the same perimeter parameter.
    # Fluting gathers at the rounded corners and flattens toward the base.
    goldmat=mat('Brushed gold',(.81,.493,.089),.31,.83,.3)
    seam=mat('Rolled edge',(.98,.57,.172),.24,.86,.1)
    base=mat('Foil floor',(.619,.357,.081),.525,.49,.29)
    brass=mat('Copper recess',(.398,.149,.028),.284,.78,.21)
    shape=[(.00,.00,.00),(.01,.07,.009),(.04,.104,.014),(.070,.122,.013),(.102,.105,.017),(.121,.077,.014),(.153,.069,.008),(.19,.18,.041),(.248,.27,.052),(.285,.278,.054),(.339,.25,.050),(.401,.117,.028),(.47,-.074,.01),(.51,-.11,.003),(.57,-.128,0),(.637,-.117,0),(.657,-.103,0),(.68,-.112,0),(.70,-.138,0)]
    # 44, 21, and 5 pleats per section, rounded corners.
    def rim(d):
        hx,hy=4.794-d,2.574-d
        r=.57-d*.47
        for q in range(4):
            center=(hx-r)*(1 if q in (0,3) else -1),(hy-r)*(1 if q<2 else -1)
            for k in range(5*8):
                a=pi/2*(q+k/40)
                yield center[0]+r*cos(a),center[1]+r*sin(a)
            for k in range((44 if q%2==0 else 21)*8):
                vx,vy=center[0],center[1]
                if q%2==0: yield vx*(1-2*k/(44*8)),math.copysign(hy,vy)
                else: yield math.copysign(hx,vx),vy*(1-2*k/(21*8))
    v=[];f=[];n=len(list(rim(0)))
    for j,(d,z,amp) in enumerate(shape):
        for i,(x,y) in enumerate(rim(d)):
            wave=cos((i+j*.09)*pi*.25)
            v.append((x,y,z+amp*(wave+.04*sin(i*4.12)+.16*cos(i*1.57))))
            if j:
                a=n*j+i;c=n*j+((i+1)%n);f.append((a-n,c-n,c,a))
    f.append(tuple(range(len(v)-n,len(v))))
    cup=addmesh('Pleated paper',v,f,goldmat)
    for material in (base,seam,brass):cup.data.materials.append(material)
    for face_ in cup.data.polygons:
        band=face_.index//n
        if band in [1,2,7,8,15]:face_.material_index=2
        elif band in [4,5,13,16]:face_.material_index=3
        elif band>=14:face_.material_index=1
    cup.data.polygons[-1].use_smooth=False
    lamp('Ceiling',(0,1,8),455,(1,.81,.61),6,.4)
    render('gold',9.6,5.16)
