"""Shared Blender tools for keyboard, keypad and mouse confections."""
def rect(x,y,w,h):
    return [(x,y),(x+w,y),(x+w,y+h),(x,y+h)]
def rpath(poly,r):
    for i,(x,y) in enumerate(poly):
        prev=poly[i-1];nxt=poly[(i+1)%len(poly)]
        a,b=Vector(prev)-Vector((x,y)),Vector(nxt)-Vector((x,y))
        cut=min(r,a.length*.425,b.length*.425)
        A=a.normalized()*cut; B=b.normalized()*cut
        for j in range(9):
            f=j/8
            yield x+A.x*(1-f)**2+B.x*f**2, y+A.y*(1-f)**2+B.y*f**2
def loft(name,contours,materials):
    v=[];f=[];indices=[]
    for level,(poly,z,shade) in enumerate(contours):
        if level==0:n=len(poly)
        assert n==len(poly)
        for x,y in poly:v.append(pt(x,y,z))
        if level:
            for i in range(n):
                j=level*n+i;k=level*n+(i+1)%n
                f.append((j-n,j,k,k-n));indices.append(shade)
    f.append(tuple(reversed(range(len(v)-n,len(v)))));indices.append(shade)
    f.append(tuple(range(n)));indices.append(0)
    o=addmesh(name,v,f,materials[0])
    for m in materials[1:]:o.data.materials.append(m)
    for p,idx in zip(o.data.polygons,indices):
        p.material_index=idx
    for face_ in o.data.polygons[-2:]:face_.use_smooth=False
    return o
# Dark channels, soft beveled sides and a shallow raised lip around each top.
sole=mat('Darkened chocolate edge',(.067,.015,.005),.40,0,.16)
groove=mat('Poured grooves',(.092,.021,.007),.385,0,.20)
wall=mat('Milk chocolate slope',(.138,.037,.014),.32,0,.24)
lid=mat('Cocoa butter sheen',(.179,.054,.019),.328,0,.25)
facet=mat('Cast face',(.133,.0385,.016),.37,0,.22)
line=mat('Stamped edge',(.111,.028,.008),.36,0,.20)
truffle=mat('Praline',(.114,.024,.006),.293,0,.19)
brass=mat('Burnished edge',(.72,.328,.060),.295,.82,.15)
edgeLight=mat('Foil edge',(.95,.626,.187),.234,.78,.08)
if recipe!="Chocolate":
    exec(Path(__file__).with_name("recipes.py").read_text())
def cap(x,y,w,h,name='',cut='',rad=.124,scale=1,band=None):
    def inset(d):
        d*=scale
        left=x+d;top=y+d;right=x+w-d;bottom=y+h-d
        p=rect(left,top,right-left,bottom-top)
        if cut:
            gap=.71 if cut=='shoulder' else 1.055
            p[2:3]=[(right, y+h-gap*.572-d*.37),(x+w-gap-d*.34,bottom)]
        return list(rpath(p,rad*scale-d*.34))
    if recipe!="Chocolate":
        return flavored_cap(x,y,w,h,name,cut,scale,inset,band)
    profile=[(.011,-.029,0),(.001,.045,0),(.004,.069,1),(.01,.085,1),
             (.022,.108,1),(.080,.273,1),(.092,.299,2),(.109,.315,2),
             (.124,.323,2),(.135,.323,2),(.145,.317,3),(.151,.311,3),
             (.162,.310,4),(.173,.314,4),(.188,.317,4)]
    # Keep a pressed chocolate rim and a bright beveled break.
    return loft('Mold '+name,[(inset(d),z if z<0 else z*scale,idx) for d,z,idx in profile],[groove,wall,lid,line,facet])
