-- The three keypad profiles have independent views. Only V2 and Pro share actions.
local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do
    if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
    if f=="UI/Components/WrapperPeel.lua" then env.peelDriver=env.frames[#env.frames] end
end
local spell={kind="spell",id=810}
local second={kind="spell",id=812}
env.nativeLayout={layoutName="Raid",layoutType=Enum.EditModeLayoutType.Account}
env.movementBindings={MOVEFORWARD={"UP"}}
ChocolateBarsDB={layout="tartarus",tartarusModel="Pro",tartarusWheel=false,wrapperAnimations=false,
    mode="fixed",positions={Raid={["tartarus:1"]={x=.35,y=.26,scale=.85},
    ["tartarus:2"]={dockTo=1,dockSide=1},["tartarus:thumb"]={thumbMode="detached"}}}}
ChocolateBarsCharacterDB={positions={Solo={["tartarus:1"]={x=.4,y=.28,scale=.65}}},
    assignments={tartarus={K20={[1]=spell}}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local function visible(s)
    for v in pairs(H.editMode.handles) do
        if v.root:IsVisible() and v.settings==s then return v end
    end
end
local E=H.editor
local function click(b) assert(b:IsVisible() and b:IsEnabled()); b.scripts.OnClick(b) end
local function selectModel(model)
    click(E.device)
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()=="Tartarus "..model then click(row); return end
    end
    error(model)
end
assert(H.db.layout=="tartarusPro")
local v2,pro=H.viewSettings("tartarus"),H.viewSettings("tartarusPro")
assert(#v2.widgets==2 and #pro.widgets==2 and v2.widgets[1]~=pro.widgets[1])
assert(not v2.wheel and not pro.wheel and H.thumbMode()=="detached")
local pos=H.db.positions.Raid
assert(pos["tartarusPro:2"].dockTo==1 and pos["tartarusPro:1"].scale==.85)
assert(H.char.positions.Solo["tartarusPro:1"].x==.4)
pos["tartarusPro:1"].x=.52
H.char.positions.Solo["tartarusPro:1"].scale=.92
H.removeWidget(pro,2); assert(H.apply())
assert(#v2.widgets==2 and #pro.widgets==1 and pos["tartarus:2"] and not pos["tartarusPro:2"])
assert(H.setThumbMode("hidden"))
H.openEditor("K1",1); click(E.widgetTab); click(E.wheelToggle)
assert(pro.wheel and not v2.wheel and H.live.layout.byID.WU)
local proCenter=H.editMode.captureCenters()[pos["tartarusPro:1"]]
selectModel("V2")
assert(H.thumbMode()=="detached" and not H.live.layout.byID.WU and H.record("K20")[1].id==810)
local v2Center=H.editMode.captureCenters()[pos["tartarus:1"]]
assert(math.abs(v2Center.x-proCenter.x)<.001 and math.abs(v2Center.y-proCenter.y)<.001)
assert(pos["tartarus:1"].scale==.85 and H.char.positions.Solo["tartarus:1"].scale==.65)
selectModel("Pro")
assert(H.thumbMode()=="hidden" and H.live.layout.byID.WU and H.record("K20")[1].id==810)
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(not H.db.positions.Raid["tartarusPro:2"] and math.abs(H.db.positions.Raid["tartarusPro:1"].x-.52)<.00001)
assert(H.char.positions.Solo["tartarusPro:1"].scale==.92)
selectModel("V2 Pro")
assert(H.db.layout=="tartarusV2Pro" and not E.wheelToggle:IsVisible())
local function checkDownload(model,filename,checks)
    assert(E.getProfile.caption:GetText()=="Get "..model.." profile")
    click(E.getProfile)
    assert(E.profileGuide:IsVisible() and E.profileTitle:GetText()=="Tartarus "..model.." setup")
    assert(E.profileChecks:IsVisible()==checks and E.profileCard:GetHeight()==(checks and 492 or 222))
    if checks then
        local text={}
        for _,item in ipairs(env.all) do
            if item.parent==E.profileChecks and item.kind=="Text" then text[#text+1]=item:GetText() end
        end
        local guide=table.concat(text," / ")
        assert(guide:find("Standard mode") and guide:find("Keyboard Function") and guide:find("Save"))
        assert(guide:find("Rotated, 4%-way, arrow keys"))
        for i,signal in ipairs({"F10","F11","F12","L"}) do
            assert(guide:find((27+i).." / [^/]+ / "..signal.." / "),guide)
        end
    end
    assert(E.profileLink.focused and E.profileLink.highlightedText=="https://github.com/AlexAllocated/chocolatebars/raw/refs/heads/main/profiles/"..filename)
    assert(E.profilePath:GetText()=="Interface/AddOns/chocolatebars/profiles/"..filename)
    click(E.profileGuide)
    assert(not E.profileGuide:IsVisible() and not E.profileLink.focused)
end
checkDownload("V2 Pro","ChocolateBars-Tartarus-V2-Pro.synapse4",true)
local d=H.live.layout
local group=H.viewSettings(H.db.layout)
local base,thumb=visible(group.widgets[1]),visible(group.thumb)
assert(#d.keys==39 and #base.layout.keys==27 and #thumb.layout.keys==12)
assert(thumb.refillNeighbor==base and thumb.layout.isThumb and not H.live.layout.byID.WU)
assert(math.abs(thumb.barX-base.barX-d.width*base.units*base.barScale/2)<.01)
local seen={}
local signals={"1","2","3","4","5","6","Q","W","E","R","T","Y","A","S","D","F","G","H",
    "Z","X","C","V","B","F6","F7","F8","F9","F10","F11","F12","L"}
for i,token in ipairs(signals) do
    local k=d.byID["K"..i]
    assert(k.profileInput==token and not seen[token] and k.fixedThumb==(i>27))
    seen[token]=true
    if i<=27 then assert(k.row==(i>=24 and 5 or math.ceil(i/6))) end
end
for _,k in ipairs(d.keys) do
    assert(k.x>=0 and k.y>=0 and k.x+k.w<=d.width and k.y+k.h<=d.height)
    if k.pair then assert(not H.canAssign(d,{}, {},k.id,1)) end
    for _,b in ipairs(d.keys) do
        assert(k==b or k.x+k.w<=b.x or b.x+b.w<=k.x or k.y+k.h<=b.y or b.y+b.h<=k.y,k.id.."/"..b.id)
    end
end
for _,i in ipairs({1,7,13,19,24}) do assert(d.byID["K"..i].w>d.byID.K2.w*1.7) end
assert(d.byID.K23.cut=="Shoulder" and d.byID.K27.cut=="Slope")
assert(H.record("K20")[1]==nil)
assert(H.put("K20",2,second) and H.put("K23",1,spell) and H.put("K27",2,second))
assert(not H.put("PADN",1,spell))
for i=28,31 do assert(H.put("K"..i,5,second,123)) end
assert(H.apply())
assert(env.overrides["B"].target.attrs["*spell1"]==810)
assert(not env.overrides["SHIFT-Z"] and not env.overrides["SHIFT-SPACE"])
assert(env.overrides["SHIFT-X"].target.attrs["*spell1"]==812)
assert(env.overrides["SHIFT-F9"].target.attrs["*spell1"]==812)
for i=28,31 do
    for _,layer in ipairs(H.layers) do
        assert(env.overrides[layer.prefix:upper()..signals[i]].target.attrs["*spell1"]==812)
    end
end
assert(H.setThumbMode("detached") and not thumb.refillNeighbor)
assert(H.setThumbMode("hidden") and not visible(group.thumb) and env.overrides["SHIFT-L"])
assert(H.setThumbMode("attached"))
H.selectTheme("cherry")
for _,mode in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
    env.setArtwork(H,mode)
    local b=base.tiles[27]
    local mold=H.pieceMasks.ChocolateCherry[5]
    assert(b.key.cut=="Slope" and b.rim.tex==H.ui.media..mold.."Rims.blp")
    H.setKeyDepressed(b,true)
    assert(b.pressedCap.tex==H.ui.media.."ChocolateCherryPieces.blp" and not b.pressedCap.mask)
    assert(b.piece==5 and b.pressedCap.texCoord[2]-b.pressedCap.texCoord[1]>.24)
    if mode=="outlined" then
        assert(b.faceMaskName==mold.."Down.blp" and b.icon:GetWidth()==b:GetWidth())
    else
        assert(b.iconShape==H.castFaces.Chocolate)
    end
    H.setKeyDepressed(b,false)
end
selectModel("Pro")
checkDownload("Pro","ChocolateBars-Tartarus-Pro.synapse4",false)
assert(H.record("K20")[1].id==810 and not env.overrides["SHIFT-X"])
selectModel("V2 Pro")
checkDownload("V2 Pro","ChocolateBars-Tartarus-V2-Pro.synapse4",true)
assert(H.record("K20")[2].id==812 and H.thumbMode()=="attached")
print("Verified independent V2 and Pro migrations, all V2 Pro controls, thumb bar routing, artwork, setup guide and retained mappings.")
