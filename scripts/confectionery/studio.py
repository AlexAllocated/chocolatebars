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
'milk':((.112,.029,.012),(.161,.048,.019)),
'berry':((.073,.021,.013),(.121,.034,.02)),
'mint':((.049,.018,.012),(.078,.028,.019)),
'cream':((.73,.443,.217),(.91,.66,.355)),
}
def silk_color(value):
    return tuple(((v/255+.055)/1.055)**2.4 if v>10 else v/3294.6 for v in bytes.fromhex(value[1:]))
bodyC,capC=recipes[flavor]
accent,thread=json.loads(Path('ribbon-colors.json').read_text())[flavor]
ribbonC=silk_color(accent)
edgeC=silk_color(thread)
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
