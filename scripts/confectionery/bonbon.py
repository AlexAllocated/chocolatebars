"""Original creamery bottle and loose pieces for the printed MOOQUAKE scene."""
exec(open('studio.py').read())
import random
from mathutils import Euler,Matrix
tau=2*pi
random.seed(72)
s.view_settings.exposure=-.12
milk=mat('Milk',(1,.888,.68),.224,0,.07)
vanilla=mat('Foam',(1,.955,.856),.246)
glass=mat('Celadon lip',(.295,.646,.56),.17,.24)
glaze=mat('Ribbed glass',(.67,.909,.776),.19,.21)
pool=mat('Inside rim',(.09,.24,.224),.29,.19)
red=mat('Enamel',(.544,.012,.018),.29,.123)
trim=mat('Apricot gilt',(.932,.42,.06),.23,.56)
leather=mat('Cowboy boots',(.285,.043,.011),.32,0,.24)
coffee=mat('Sole',(.053,.012,.004),.433)
originalBox=box
def box(n,p,*args):return originalBox(n,*p,*args)
def parent(ob,obj):
    ob.parent=obj
    return ob
def root(name):
    return link(b.data.objects.new(name,None))
def torus(name,center,r,d,m):
    b.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=d,major_segments=98,minor_segments=12,location=center)
    obj=b.context.object;obj.name=name;obj.data.materials.append(m)
    for p in obj.data.polygons:p.use_smooth=True
    return obj
def badge(name,arr,z,d,bevel,m):
    n=len(arr)
    pts=[(x,y,z+h) for h in (-d/2,d/2) for x,y in arr]
    faces=[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    ob=addmesh(name,pts,faces,m,False)
    bev=ob.modifiers.new('Pressed edge','BEVEL');bev.width=bevel;bev.segments=4;bev.harden_normals=True
    ob.modifiers.new('Surface','WEIGHTED_NORMAL')
    return ob
def radial(n,r1,r2,turn=0):
    return [((r1 if i%2==0 else r2)*cos(i*pi/n+turn),(r1 if i%2==0 else r2)*sin(i*pi/n+turn)) for i in range(n*2)]
def axis(name,arr,mats,owner):
    verts=[];faces=[];indices=[];n=96
    for i,(y,r,m) in enumerate(arr):
        for j in range(n):
            a=j*tau/n
            verts.append((r*sin(a),y,r*cos(a)))
            if i:
                k=i*n+j;q=i*n+(j+1)%n
                faces.append((k-n,q-n,q,k));indices.append(m)
    o=addmesh(name,verts,faces,mats[0])
    for m in mats[1:]:o.data.materials.append(m)
    for p,k in zip(o.data.polygons,indices):p.material_index=k
    return parent(o,owner)
def foot(x,y,r,side):
    q=root('Kick')
    for ob in [
      box('Boot shaft',(0,.07,.02),.328,.446,.355,.089,leather),
      box('Boot cuff',(0,.26,.02),.399,.117,.425,.042,leather),
      box('Cuff piping',(0,.234,.026),.404,.027,.432,.01,trim),
      box('Heel',(-.062,-.236,.01),.25,.174,.34,.035,coffee),
      ball('Toe box',(.132,-.149,.02),(.32,.164,.196),leather,.07),
      ball('Toe',(.354,-.153,.016),(.206,.12,.182),leather,.19),
      ball('Leather sole',(.173,-.235,.012),(.377,.062,.198),coffee,.03),
      cord('Spur shank',[(-.099,-.117,.104),(-.27,-.157,.114),(-.376,-.146,.125)],.039,trim),
      cord('Toe cap',[(.338,-.041,.034),(.378,-.066,.137),(.427,-.141,.169),(.394,-.226,.145)],.018,trim),
      cord('Trim',[(-.148,.178,.162),(-.067,.139,.208),(0,.032,.214),(.065,.142,.208),(.148,.18,.163)],.015,cream),
      ball('Stud',(0,.134,.21),(.037,.037,.033),gold)
     ]:parent(ob,q)
    star=badge('Spur',radial(7,.135,.087),.15,.045,.009,trim)
    star.location=(-.339,-.141,0);parent(star,q)
    parent(ball('Rivet',(-.339,-.141,.191),(.038,.038,.022),coffee),q)
    q.location=(x,y,.03)
    q.rotation_euler=(.14,.026,r)
    q.scale=(side,1,1)
def droplets(owner,points,m=milk):
    for i,(x,y,z,r,a) in enumerate(points):
        parent(ball('Droplet',(x,y,z),(r*.76,r*1.27,r*.788),m,a),owner)
def bottle():
    hero=root('Thunder Bluff Creamery')
    glassProfile=[
       (-.965,.004,0),(-.966,.487,1),(-.963,.533,1),(-.953,.563,1),(-.923,.59,2),(-.884,.602,1),(-.844,.6,2),(-.821,.59,2),
       (-.774,.59,0),(-.749,.594,0),(-.719,.60,0),(-.651,.60,0),(-.647,.594,0),(-.119,.594,0),(-.066,.598,0),(.063,.598,0),
       (.102,.592,0),(.25,.567,0),(.358,.53,0),(.5,.435,0),(.599,.343,0),(.677,.293,0),(.737,.275,0),(.961,.273,0),(.99,.291,0),
       (1.008,.315,1),(1.034,.321,2),(1.06,.309,2),(1.069,.291,1),(1.124,.29,0),(1.196,.289,0),(1.21,.306,1),
       (1.227,.346,1),(1.268,.354,2),(1.303,.346,2),(1.331,.311,2),(1.335,.263,1),(1.314,.242,1),(1.284,.23,3),(1.193,.228,3),(1.193,0,0)]
    axis('Glass bottle',glassProfile,[vanilla,glass,glaze,pool],hero)
    axis('Flame-red label',[(-.731,.597,0),(-.717,.606,1),(-.688,.607,1),(-.671,.607,0),(-.662,.607,1),(-.646,.607,0),(-.060,.607,0),(-.046,.607,1),(-.028,.607,0),(.002,.607,1),(.014,.596,1)],[red,trim],hero)
    # A dropped enamel seal on a ribbed brass sun.
    med=root('Milk drop')
    for ob in [badge('Sun',radial(22,.446,.402),0,.072,.009,trim),torus('Inlay',(0,0,.045),.352,.016,cream),
        ball('Enamel disk',(0,0,.043),(.35,.35,.051),red),
        badge('Drop',[(.148,.009),(.063,.124),(.0,.239),(-.076,.102),(-.159,-.018),(-.16,-.113),(-.116,-.17),(-.053,-.209),(.052,-.21),(.124,-.172),(.164,-.094)],.114,.07,.032,vanilla),
        ball('Bubble',(.187,.137,.088),(.03,.04,.03),cream,-.25),
        ball('Bubble',(-.194,.041,.095),(.019,.022,.018),cream)]:parent(ob,med)
    med.location=(0,-.36,.634);parent(med,hero)
    # Booted legs kick away from each other.
    parent(cord('Knee L',[(-.29,-.82,.0),(-.376,-1.054,.01),(-.591,-1.238,.063),(-1.012,-1.064,.091)],.092,coffee),hero)
    parent(cord('Knee R',[(.25,-.834,.015),(.42,-1.006,.033),(1.368,-.826,.116),(1.587,-.938,.08)],.089,coffee),hero)
    foot(-1.524,-1.02,-1.03,-1)
    foot(1.235,-1.724,.13,1)
    parent(cord('Bright reflection',[(-.213,.662,.212,.16),(-.366,.483,.274,1),(-.46,.251,.333,.87),(-.489,.116,.337,.09)],.028,spark),hero)
    parent(cord('Lower reflection',[(.447,-.787,.405,.2),(.423,-.841,.441,.95),(.32,-.859,.513,.15)],.021,spark),hero)
    for pts in [[(-.025,1.237,.0,.82),(-.072,1.586,.01,.52),(-.316,1.868,.02,.51),(-.547,1.839,.05,.17)],[(.07,1.212,0,.77),(.12,1.571,0,.46),(.38,1.78,0,.37),(.609,1.734,.0,.115)],[(0,1.226,.04,.77),(.13,1.74,.06,.476),(.048,2.08,.12,.24)]]:
        parent(cord('Splash',pts,.204,vanilla),hero)
    droplets(hero,[(-.494,1.861,.045,.078,-1.34),(-.675,1.71,.096,.054,-.46),(.045,2.051,.112,.059,.41),(.706,1.721,.01,.06,.96),(.534,1.516,.22,.037,1),(-.219,2.064,.157,.04,.38)],vanilla)
    hero.location=(-.081,-.158,0)
    hero.rotation_euler=(.25,.035,-.275)
    lid=root('Airborne cap')
    for ob in [badge('Brass cap',radial(24,.362,.328),0,.14,.017,trim),
        torus('Cap lip',(0,0,.069),.31,.033,gold),ball('Cap seal',(0,0,.063),(.303,.303,.068),red),badge('Star',radial(5,.21,.095,.4),.136,.032,.012,cream)]:parent(ob,lid)
    lid.location=(1.14,1.92,-.121);lid.rotation_euler=(-.47,.54,-.26)
def chunks():
    def square(x,y,z,a,h,v,sz):
        ob=root('Broken square')
        for thing in [box('Tablet',(0,0,-.192),1.18,1.18,.346,.065,cocoa),
          revolve('Cut',0,0,.573,.573,[(1,-.052),(.995,.03),(.9,.262),(.847,.286),(.789,.312),(.736,.304),(.693,.285),(.65,.296)],cocoa,8),
          revolve('Center',0,0,.376,.376,[(1,.287),(.955,.302),(.8,.303)],face,9)]:
            parent(thing,ob)
        akey=badge('Break mark',[(.12,.239),(-.157,-.028),(-.041,-.029),(-.116,-.211),(.158,.047),(.031,.044)][::-1],.308,.021,.006,cocoa);parent(akey,ob)
        ob.rotation_euler=(h,v,a);ob.location=(x,y,z);ob.scale=(sz,)*3
    square(-.364,-.253,-.108,.41,.34,-.415,1.28)
    square(.675,.698,.064,-.28,.36,-.34,.83)
    square(.65,-.802,.486,-.29,.466,.23,.65)
    for i in range(15):
        a=i*2.4;radius=random.uniform(1.02,1.55);x=radius*cos(a);y=radius*sin(a)
        b.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=random.uniform(.039,.146),location=(x,y,.066))
        ob=b.context.object;ob.rotation_euler=(a,2*a,0)
        ob.data.materials.append(cocoa)
        be=ob.modifiers.new('Crumb','BEVEL');be.width=.016;be.segments=3
    drops=root('Spray')
    for points in [[(-1.428,-.451,-.03,.122),(-1.261,-1.181,.06,.79),(-.648,-1.357,.119,1.1),(.625,-1.043,.875,.77),(1.474,-.231,.769,.037)],[(.145,-1.23,.748,.23),(1.15,-.94,.775,.518),(1.481,-.34,.763,.096)],[(.76,-.916,.762,.18),(1.46,-.599,.54,.3),(1.627,-.344,.29,.069)]]:
        cord('Milk wave',points,.174,vanilla)
    droplets(drops,[(-1.466,-.349,.06,.069,.33),(-1.61,-.772,.24,.038,.55),(1.485,-.302,.5,.064,-.27),(1.632,-.31,.3,.04,-.35),(1.441,.09,.155,.068,-.21),(1.626,-.72,.485,.048,-.91),(.191,-1.48,.4,.07,-1.42)],vanilla)
if which=='bottle':bottle()
else:chunks()
cam=b.data.cameras.new('Vignette');s.camera=link(b.data.objects.new('Front',cam));cam.type='ORTHO';s.camera.location=(0,0,15)
cam.ortho_scale=4.68 if which=='bottle' else 3.85
s.render.resolution_y=W
lamp('Window',(-3.1,3.7,4.7),499,(1,.897,.802),3,2.1)
lamp('Bounce',(3.04,-1.18,3.7),188,(.89,.936,1),1.47,4.05)
lamp('Edge',(-2.96,-1.41,-.6),241,(1,.617,.38),2,.64)
lamp('Sky',(3,3.6,-.3),564,(1,.76,.5),1.6,4.12)
s.render.filepath=os.path.abspath('bakes/'+which+'.png')
b.ops.render.render(write_still=True)

