"""A falling, broken sample of each bar for the foil label."""
from pathlib import Path
import random

# Use the exact same profile, filling and glint as the playable keys.
src=Path(__file__).with_name("bars.py").read_text()
exec(src[:src.index("def ring(")])
rng=random.Random(recipe)
def piece(x,y,z,tilt,scale):
    pivot=link(b.data.objects.new("Tasting piece",None))
    prior=set(s.objects)
    if recipe!="PeanutCups":
        flat("Chocolate underside",rect(center[0]-.494,center[1]-.494,.988,.988),-.197,.015,.049,groove)
    cap(center[0]-.4675,center[1]-.4675,.935,.935)
    for obj in s.objects:
        if obj not in prior:obj.parent=pivot
    pivot.location=(x,y,z)
    pivot.rotation_euler=tilt
    pivot.scale=(scale,)*3

piece(-.144,-.054,0,(.53,-.388,.456),1.195)
piece(.62,.57,.10,(-.12,.33,-.321),.56)
piece(.62,-.59,.25,(.84,.242,-.41),.42)
for i in range(18):
    a=rng.uniform(0,2*pi)
    r=rng.uniform(.87,1.109)
    b.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=rng.uniform(.024,.069),location=(r*cos(a),r*sin(a),.09))
    obj=b.context.object
    obj.rotation_euler=(a*.66,a*1.3,.21)
    obj.data.materials.append(lid if i%3==0 else wall)
cam=b.data.cameras.new("Taster")
s.camera=link(b.data.objects.new("Front",cam))
cam.type='ORTHO'
s.camera.location=(0,0,15)
cam.ortho_scale=2.52
s.render.resolution_y=s.render.resolution_x
lamp("Window",(-2,2.2,4),221,(1,.91,.77),3,1.86)
lamp("Bounce",(2.8,-1,3),133,(.89,.936,1),1.47,3)
lamp("Rim",(2.2,2.7,-.4),287,(1,.76,.5),1.6,3)
s.render.filepath=os.path.abspath("bakes/sample.png")
b.ops.render.render(write_still=True)

