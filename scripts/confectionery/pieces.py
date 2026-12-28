"""Isolated casts for the HUD. Run in the tablet scene before projection."""
pressed=style=="pushPieces"
style="push" if pressed else "loose"
tiltX=tiltY=0
keys=[]

def piece(cell,x,y,w=.935,h=.935,cut="",radius=.126,band="Cocoa"):
    # Same dies and materials as the assembled device. Coordinates here
    # only space the casts apart for lighting and antialiasing.
    keys.append(dict(cell=cell,x=x,y=y,w=w,h=h))
    start=len(s.objects)
    cap(x,y,w,h,str(cell),cut,.31 if cut and recipe=="PeanutCups" else radius,min(1,h/.86),band)
    if pressed and recipe not in ("Smores","PeanutCups","IceCream"):
        # Compress the stamp around the key center. Keep the footprint
        # fixed and let the lip recede with the icon on the downstroke.
        cx,cy,_=pt(x+w/2,y+h/2)
        for obj in list(s.objects)[start:]:
            if obj.type!="MESH":continue
            for vert in obj.data.vertices:
                p=vert.co
                f=min(1,max(0,(p.z-.09)/.2))
                p.x+=(cx-p.x)*.08*f
                p.y+=((cy-p.y)*.08-.068*min(w,h))*f

piece(0,5.45,2.62)
piece(1,3.36,2.62,1.685)
piece(3,6.84,2.62,1.935,cut="shoulder")
piece(5,6.84,3.97,1.935,cut="slope")
piece(8,3.38,1.27,1.595,.655,radius=.23,band="Strawberry")
piece(10,3.35,3.98,1.705,.715,radius=.23)
piece(12,6.95,1.12,1.445,.995,radius=.23,band="Strawberry")
piece(14,9.24,2.59,.875,.935,radius=.23)
piece(15,9.24,3.98,.875,.935,radius=.23,band="Vanilla")
if recipe=="Neapolitan":
    piece(24,5.45,1.12,band="Strawberry")
    piece(25,5.45,3.97,band="Vanilla")
    piece(26,1.19,1.12,1.685,band="Strawberry")
    piece(28,1.19,2.62,1.685,band="Vanilla")

# Extract the actual eight petals and hub, with no backing or opaque
# rectangle between the directional inputs.
start=len(s.objects)
stick_pose=pressed
cup(1.75,4.19,1.418,True)
stick_pose=False
for obj in list(s.objects)[start:]:
    obj.hide_render=not obj.name.startswith(("Truffle dome","Pressed wedge","Thumb segment"))
keys.append(dict(cell=7,x=1.125,y=3.565,w=1.25,h=1.25))
for i in range(8):
    keys.append(dict(cell=16+i,x=.375+i*1.39,y=5.135,w=1.25,h=1.25))
style="pushPieces" if pressed else "pieces"
