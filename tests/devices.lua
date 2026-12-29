local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
H.openEditor("F",1)
local E=H.editor
local function click(b) b.scripts.OnClick(b,"LeftButton",false) end
local function choose(name)
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()==name then click(row); return end
    end
    error("No visible menu item "..name)
end
local function view(id,thumb)
    for v in pairs(H.editMode.handles) do
        if v.layoutID==id and v.root:IsShown() and v.isThumb==(thumb or false) then return v end
    end
    error("Missing "..id)
end
click(E.globalTab)
click(E.devices); choose("Add device"); choose("Naga / MMO 12")
assert(H.db.layout=="mouse12" and #H.db.devices==2 and H.live.devices.ansi)
assert(H.db.views.mouse12.flavors and H.db.views.mouse12.flavors~=H.db.views.ansi.flavors)
assert(view("mouse12").sculpture.mouse:IsShown())
assert(view("ansi").sculpture.base:IsShown())
click(E.controlTab)
assert(H.fixedInput(H.current().keys[1]))
assert(H.put("M1",1,{kind="spell",id=701}))
assert(H.apply())
local a=H.live.devices.mouse12
assert(a.inputs.M1=="NUMPAD1" and a.records.M1[1].id==701)
assert(H.mappingPage("M1",2)==1)
assert(env.overrides.NUMPAD1)
H.db.views.mouse12.disabled=true
assert(H.apply() and H.live.enabled and not env.overrides.NUMPAD1)
assert(view("ansi").root:IsVisible())
-- Disabling the device selected in Settings must not stop input feedback on
-- other live bars. A refresh while held must not synthesize another press.
local f=H.hudAnchor("F",1,"ansi")
local function tick()
    for _,frame in ipairs(env.frames) do
        if frame.scripts.OnUpdate and frame:IsVisible() then frame.scripts.OnUpdate(frame,1/30) end
    end
end
env.downKeys.F=true
tick()
assert(f.depressed,"the enabled keyboard should still react")
local paint=H.setKeyDepressed
H.setKeyDepressed=function(tile,down)
    assert(tile~=f or down,"dropped a held input")
    return paint(tile,down)
end
H.refreshHUD(true)
H.setKeyDepressed=paint
env.downKeys.F=false
tick()
assert(not f.depressed)
H.flashWheelKey("F",1,"ansi")
assert(f.depressed)
env.now=GetTime()+.2
tick()
assert(not f.depressed)
H.db.views.mouse12.disabled=false
assert(H.apply() and env.overrides.NUMPAD1 and H.live.devices.mouse12.records.M1[1].id==701)
click(E.devices); choose("Follow modifiers")
assert(H.mappingPage("M1",2)==2)
assert(H.put("M1",2,{kind="spell",id=702}))
assert(H.apply())
click(E.devices); choose("Wheel and extras")
assert(#H.current().keys==17 and H.current().extras and not H.live.inputs.MX1)
assert(H.map("MX5","BUTTON8") and H.put("MX5",1,{kind="spell",id=998}))
assert(H.apply())
assert(H.live.records.MX5[1].id==998)
click(E.devices); choose("Wheel and extras")
assert(#H.current().keys==12 and not H.live.records.MX5)
click(E.devices); choose("Mirror mouse")
assert(H.current().mirror)
click(E.device)
local visible=0
for _,item in ipairs(E.menuRows) do if item:IsVisible() then visible=visible+1 end end
assert(visible==2,"The selector should list only the two active devices")
choose(H.layouts.ansi.name)
-- Capturing a shared input is allowed between banks, never twice in one.
assert(H.map("F","NUMPAD1") and H.put("F",1,{kind="spell",id=703}) and H.apply())
assert(not H.map("G","NUMPAD1"))
assert(env.overrides.NUMPAD1.target.attrs["*spell1"]==703)
assert(env.overrides["SHIFT-NUMPAD1"].target.attrs["*spell1"]==702)
assert(H.live.devices.mouse12.records.M1[1].id==701)
assert(H.put("F",1,nil) and H.map("F",nil) and H.apply())
assert(env.overrides.NUMPAD1.target.attrs["*spell1"]==701)
click(E.devices); choose("Add device"); choose("Tartarus V2")
local thumb=view("tartarus",true)
assert(thumb.routes[2]==1)
assert(thumb.sculpture.base:IsShown() and thumb.sculpture.base.tex==H.ui.media.."ChocolateTabletTartarus.blp")
H.selectTheme("espresso")
assert(thumb.sculpture.base.tex==H.ui.media.."EspressoTabletTartarus.blp")
H.selectTheme("chocolate")
assert(H.current().refill)
local tid=H.current().thumbBar.keys[1].id
click(E.devices); choose("Thumb follows modifiers")
assert(H.live.devices.tartarus.thumbFollow and thumb.routes[2]==2)
assert(H.mappingPage(tid,2)==2 and H.mappingPage("PADNE",2)==1)
assert(H.put(tid,2,{kind="spell",id=783}) and H.apply())
assert(H.live.records[tid][2].id==783)
click(E.devices); choose("Thumb follows modifiers")
assert(thumb.routes[2]==1 and H.mappingPage(tid,2)==1)
assert(not H.live.records[tid][2] and H.record(tid)[2].id==783)
click(E.globalTab)
click(E.device); choose("Naga / MMO 12")
assert(H.live.devices.mouse12.records.M1[2].id==702)
local mouse=H.db.views.mouse12
H.setViewScale(mouse.widgets[1],.86)
for _,id in ipairs(H.mouseOrder) do
    assert(H.changeDevice(id,"replace"))
    assert(H.db.views[id]==mouse and mouse.follow)
    local g=H.db.views[id]
    for _,mode in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
        H.setArtwork(nil,nil,mode=="wrapped" and "left" or mode,id)
        g.mirror=not g.mirror
        assert(H.apply())
        H.refreshEditor("device")
        assert(view(id).layout.mouse and view(id).root:GetScale()==.86)
        assert(view("ansi").artworkMode=="wrapped")
    end
    H.setArtwork(nil,nil,nil,id)
    assert(H.apply())
end
-- Return the same device to the 12-button plate, then remove and restore it.
assert(H.changeDevice("mouse12","replace") and H.apply())
click(E.devices); choose("Remove device")
assert(#H.db.devices==2)
H.db.views.mouse12.mirror=true
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)))
assert(H.apply() and H.changeDevice("mouse12","add"))
assert(H.apply())
assert(H.live.layout.mirror and H.live.records.M1[2].id==702)
assert(H.db.inputs.mouse12.MX5=="BUTTON8" and H.record("MX5")[1].id==998)
assert(not H.map("M1","BUTTON1") and not H.map("M1","BUTTON2"))
local previous=H.live
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
H.changeDevice("ansi","remove")
H.changed()
assert(H.pending and H.live==previous and H.live.devices.ansi)
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
assert(not H.pending and not H.live.devices.ansi and H.live.devices.mouse12)
print("Multiple devices, input protection, mouse plates, profile persistence and modifier routing passed.")

