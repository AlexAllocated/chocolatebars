-- Generated from the molded keyboard tops by scripts/art.py.
-- Values are the square image span and center offsets in key units.
local _,H=...
H.actionFaces={
    Chocolate={texture="ActionFaceChocolate", span=0.61000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    DarkChocolate={texture="ActionFaceChocolate", span=0.61000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    WhiteChocolate={texture="ActionFaceWhiteChocolate", span=0.72000, x=0, y=0, glyphScale=0.98438, glyphY=-0.02344},
    PeanutButter={texture="ActionFacePeanutButter", span=0.71000, x=0, y=0, glyphScale=0.98438, glyphY=0.00781},
    PeanutCups={texture="ActionFacePeanutCups", span=0.71000, x=0, y=0, glyphScale=0.85938, glyphY=0.00781},
    CookiesCream={texture="ActionFaceCookiesCream", span=0.78000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    MintChocolate={texture="ActionFaceMintChocolate", span=0.68600, x=-0.08949, y=0.08949, glyphScale=1.00000, glyphY=0.00000},
    ChocolateOrange={texture="ActionFaceChocolateOrange", span=0.66248, x=0, y=0, glyphScale=0.84375, glyphY=0.06250},
    ChocolateCherry={texture="ActionFaceChocolateCherry", span=0.66792, x=0, y=-0.00069, glyphScale=0.65625, glyphY=0.03125},
    Caramel={texture="ActionFaceChocolate", span=0.61000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    Smores={texture="ActionFaceSmores", span=0.69400, x=0, y=0.11169, glyphScale=1.00000, glyphY=0.00000},
    Honeycomb={texture="ActionFaceHoneycomb", span=0.78800, x=0, y=0, glyphScale=0.98438, glyphY=-0.02344},
    Ruby={texture="ActionFaceRuby", span=0.63600, x=0, y=0, glyphScale=0.98438, glyphY=0.00781},
    Pistachio={texture="ActionFacePistachio", span=0.69400, x=0, y=0, glyphScale=0.92188, glyphY=0.00781},
    Wafer={texture="ActionFaceWafer", span=0.68200, x=0, y=0.11607, glyphScale=1.00000, glyphY=0.00000},
    BirthdayCake={texture="ActionFaceBirthdayCake", span=0.80000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    RedVelvet={texture="ActionFaceRedVelvet", span=0.68600, x=0, y=0.11461, glyphScale=1.00000, glyphY=0.00000},
    Ube={texture="ActionFaceHoneycomb", span=0.75000, x=0, y=0, glyphScale=0.98438, glyphY=-0.02344},
    Pretzel={texture="ActionFacePretzel", span=0.77000, x=0, y=0, glyphScale=0.85938, glyphY=0.07031},
    Neapolitan={texture="ActionFaceNeapolitan", span=0.76000, x=0, y=0, glyphScale=1.00000, glyphY=0.00000},
    Espresso={texture="ActionFaceEspresso", span=0.75680, x=0, y=0.0688, glyphScale=0.92188, glyphY=0.00781},
    EspressoDown={texture="ActionFaceEspressoDown", span=0.74597, x=0, y=0.07421, glyphScale=0.92188, glyphY=0.00781},
    PeppermintBark={texture="ActionFacePeppermintBark", span=0.82000, x=0, y=0, glyphScale=0.98438, glyphY=-0.00781},
    Brownie={texture="ActionFaceBrownie", span=0.76600, x=0.01532, y=0.09009, glyphScale=0.75000, glyphY=-0.09375},
    Macadamia={texture="ActionFaceMacadamia", span=0.70200, x=0.02235, y=0.04172, glyphScale=0.85938, glyphY=0.00781},
    Coconut={texture="ActionFaceCoconut", span=0.69600, x=0, y=0.086, glyphScale=0.85938, glyphY=0.00781},
    IceCream={texture="ActionFaceIceCream", span=0.69400, x=0, y=0.084, glyphScale=1.00000, glyphY=0.00000},
}
-- The cast keys have different bevels from the flat press and loose caps.
local function cast(die,span,x,y,asymmetric)
    local stencil=H.actionFaces[die]
    local function face(texture,dx)
        return {texture=texture,span=span,x=dx,y=y,glyphScale=stencil.glyphScale,glyphY=stencil.glyphY}
    end
    local shape=face(stencil.texture,x)
    if asymmetric then shape.reverse=face(stencil.texture.."Mirror",-x) end
    return shape
end
H.castFaces={
    Chocolate=cast("Chocolate",0.65348,0,0),
    DarkChocolate=cast("DarkChocolate",0.67273,0,0),
    WhiteChocolate=cast("WhiteChocolate",0.69400,0,0,true),
    PeanutCups=cast("PeanutCups",0.75160,0,0),
    PeanutButter=cast("PeanutButter",0.69400,0,0),
    CookiesCream=cast("CookiesCream",0.69400,0,0),
    Caramel=cast("Caramel",0.67273,0,0),
    MintChocolate=cast("PeanutButter",0.69400,0,0),
    ChocolateOrange=cast("ChocolateOrange",0.68012,0,0),
    ChocolateCherry=cast("ChocolateCherry",0.67179,0,-0.00069),
    Smores=cast("Smores",0.69400,0,0.11169),
    Honeycomb=cast("Honeycomb",0.69400,0,0,true),
    Ruby=cast("Ruby",0.69400,0,0),
    Pistachio=cast("Pistachio",0.69400,0,0),
    Wafer=cast("Wafer",0.69400,0,0.11169),
    BirthdayCake=cast("BirthdayCake",0.69400,0,0),
    RedVelvet=cast("RedVelvet",0.69400,0,0.11169),
    Ube=cast("Ube",0.69400,0,0,true),
    Pretzel=cast("Pretzel",0.69400,0,0,true),
    Neapolitan=cast("Neapolitan",0.69400,0,0),
    Espresso=cast("Espresso",0.76744,0,0.06579),
    PeppermintBark=cast("PeppermintBark",0.69400,0,0,true),
    Coconut=cast("Coconut",0.76744,0,0.06579),
    Brownie=cast("Brownie",0.69400,0.01388,0.11781,true),
    Macadamia=cast("Macadamia",0.69400,0.02295,0.04284,true),
    IceCream=cast("IceCream",0.69400,0,0.084),
}
