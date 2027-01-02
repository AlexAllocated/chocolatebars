-- Mapped labels belong to the visible action, not to the physical input.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.movementBindings={MOVEFORWARD={"W"},TOGGLEAUTORUN={"R"},TOGGLEQUESTLOG={"L"}}
ChocolateBarsDB={layout="ansi",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.openEditor()
local e=H.editor
local s=e.studio
local function click(b)
    if type(b)=="string" then b=s.buttons[b] end
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton",false)
end
local function find(keys,id)
    for _,b in ipairs(keys) do
        if b.key and b.key.id==id and b:IsVisible() then return b end
    end
    error("No visible key "..id)
end
local function key(device,id)
    for v in pairs(H.editMode.handles) do
        if v.layoutID==device and v.root:IsVisible() then
            for _,b in ipairs(v.tiles) do if b.key.id==id and b:IsVisible() then return b end end
        end
    end
    error(device.." has no visible key "..id)
end
local function preview(id,n)
    return find(s.frames[n or 1].previewKeys,id)
end
local function held(mask)
    env.mods=mask; env.event("MODIFIER_STATE_CHANGED")
end
for id,g in pairs(H.db.views) do
    local d=H.layouts[id]
    if d then assert(g.mappedKeyLabels==(d.family~="tartarus") and g.emptyKeyLabels,id) end
end
click(e.deviceTab)
assert(s.buttons.mappedKeyLabels.mark:IsShown() and s.buttons.emptyKeyLabels.mark:IsShown())
click("mappedKeyLabels")
for _,k in ipairs({"R","W"}) do
    for _,b in ipairs({key("ansi",k),preview(k)}) do
        assert(not b.legend:IsShown() and b.arrow:IsShown())
    end
end
assert(key("ansi","G").legend:IsShown() and preview("G").legend:IsShown())
held(1); assert(key("ansi","R").legend:IsShown()); held(0)
click("add"); click("picktartarusV2Pro")
assert(not s.buttons.mappedKeyLabels.mark:IsShown() and s.buttons.emptyKeyLabels.mark:IsShown())
local pro="tartarusV2Pro"
local spell={kind="spell",id=810}
assert(H.put("K2",1,spell)); H.changed(); H.refreshEditor()
for _,b in ipairs({key(pro,"K2"),preview("K2")}) do
    assert(b.icon.tex and not b.legend:IsShown())
end
assert(key(pro,"K31").arrow:IsShown() and not key(pro,"K31").legend:IsShown())
assert(preview("K28",2).legend:IsShown())
H.setCarriedCell({layout=pro,id="K2",layer=1,stance=0,action=spell})
assert(key(pro,"K2").legend:IsShown() and preview("K2").legend:IsShown())
H.setCarriedCell(nil)
assert(not key(pro,"K2").legend:IsShown() and not preview("K2").legend:IsShown())
click("mappedKeyLabels"); click("emptyKeyLabels")
assert(key(pro,"K2").legend:IsShown() and preview("K2").legend:IsShown())
assert(key(pro,"K31").legend:IsShown() and not preview("K28",2).legend:IsShown())
assert(not key(pro,"K3").legend:IsShown() and not preview("K3").legend:IsShown())
assert(not key("ansi","R").legend:IsShown() and key("ansi","G").legend:IsShown())
held(1); assert(not key(pro,"K2").legend:IsShown()); held(0)
click("keys")
assert(find(e.keys,"K2").legend:IsShown() and not find(e.keys,"K3").legend:IsShown())
click(e.deviceTab)
-- Character reload, detached thumb bar and queued changes must preserve false.
assert(H.setThumbMode("detached"))
assert(H.openDB(CopyTable(H.db),CopyTable(H.char)) and H.apply())
assert(key(pro,"K2").legend:IsShown() and not key(pro,"K28").legend:IsShown())
assert(not key("ansi","W").legend:IsShown() and key("ansi","G").legend:IsShown())
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
H.db.views[pro].emptyKeyLabels=true
H.changed(); held(1)
assert(H.pending and not key(pro,"K3").legend:IsShown())
env.combat=false; env.event("PLAYER_REGEN_ENABLED"); held(0)
assert(not H.pending and key(pro,"K3").legend:IsShown())
for _,id in ipairs({"tartarus","tartarusPro"}) do
    assert(H.changeDevice(id,"add") and H.apply())
    assert(key(id,"K7").arrow:IsShown() and not key(id,"K7").legend:IsShown())
    local wheel=key(id,"WC")
    assert(wheel.symbol:GetText()=="F7")
    assert(H.setButtonChoice(id,"labelSize",125) and H.setButtonChoice(id,"labelOutline",2))
    assert(H.setButtonChoice(id,"labelColor","00FFFF"))
    assert(wheel.symbol.fontSize==15 and wheel.symbol.outline=="THICKOUTLINE")
    assert(wheel.symbol.textColor[1]==0 and wheel.symbol.textColor[2]==1)
    assert(H.setButtonChoice(id,"labelColor","FF0000",2))
    held(1)
    assert(wheel.symbol.textColor[1]==1 and wheel.symbol.textColor[2]==0)
    held(0)
    assert(wheel.symbol.textColor[1]==0 and wheel.symbol.textColor[2]==1)
    H.db.views[id].emptyKeyLabels=false; assert(H.apply())
    assert(not key(id,"WC").legend:IsShown() and key(id,"WC").symbol:GetText()=="")
end
-- No UP or NE over the stick arrows, even with both label settings
-- enabled. Keep the V2 Pro center press and any actual letter shortcuts.
for _,id in ipairs({"tartarus","tartarusPro","tartarusV2Pro"}) do
    local view=H.db.views[id]
    view.emptyKeyLabels,view.mappedKeyLabels=true,true
    H.setArtwork(nil,nil,"outlined",id)
    assert(H.apply())
    local count=0
    for _,k in ipairs(H.layouts[id].thumbBar.keys) do
        if k.sector then
            local b=key(id,k.id)
            assert(b.arrow:IsShown() and not b.legend:IsShown() and b.legend:GetText()=="")
            count=count+1
        end
    end
    assert(count==8)
end
assert(key(pro,"K31").legend:IsShown())
local sample=H.makeTile(UIParent,false)
sample.cellDevice,sample.displayLayer=pro,1
for _,style in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
    H.placeTile(sample,UIParent,H.layouts[pro].byID.PADN,36,1,style)
    sample.input="UP"
    H.styleTile(sample,nil,"MOVEFORWARD")
    assert(sample.arrow:IsShown() and not sample.legend:IsShown())
    sample.input="V"
    H.styleTile(sample,nil,"MOVEFORWARD")
    assert(sample.legend:IsShown() and sample.legend:GetText()=="V")
end
assert(H.changeDevice("mouse3","add") and H.apply())
H.db.views.mouse3.emptyKeyLabels=false
assert(H.changeDevice("mouse12","replace") and H.apply())
assert(not key("mouse12","M1").legend:IsShown())
print("Verified per-device key labels, action icons, preview, drag, modifier, thumb, plate and deferred changes.")
