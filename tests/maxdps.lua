-- Run with an optional upstream MaxDps/Buttons.lua to exercise its actual
-- scan, standard overlays, spell matching and clearing on the simulated HUD.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
local cat=3412
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo() return 132115,env.stanceSlot==1,true,cat end
C_AssistedCombat={GetActionSpell=function() return 1229376 end,GetNextCastSpell=function() return 810 end}
C_Spell.PickupSpell=function(id) env.cursor={"spell",0,0,id} end
C_Item.GetItemSpell=function(id) if id==44 then return "Use",901 end end
local function spell(id) return {kind="spell",id=id} end
HandCasterDB={layout="left",wrapperAnimations=false}
env.slots[169]=spell(902)
local dps={Spells={},SpellsGlowing={},db={global={highlightColor={r=.2,g=1,b=.6,a=1},enableCooldowns=true}}}
local other=CreateFrame("Button",nil,UIParent)
local hook=hooksecurefunc
function hooksecurefunc(target,key,fn)
    if target~=dps then return hook(target,key,fn) end
    local original=assert(dps[key])
    dps[key]=function(...) original(...); fn(...) end
end
function dps:DisableRotation() self.rotationEnabled=false; self.Spell=nil end
function dps:InvokeNextSpell()
    if self.suggest then self.Spell=self.suggest; self:GlowNextSpell(self.Spell) end
end
local function install()
    MaxDps=dps
    if arg[1] then
        -- The checkout contains no MaxDps dependencies or redistributed code.
        tremove=table.remove
        local glow={}
        function glow.PixelGlow_Start(frame,_,_,_,_,_,_,_,_,id) frame.pixel=id end
        function glow.PixelGlow_Stop(frame,id) if frame.pixel==id then frame.pixel=nil end end
        LibStub=setmetatable({IterateLibraries=function() return nil,{} end},{__call=function(_,name)
            if name=="LibCustomGlow-1.0" then return glow end
        end})
        C_AddOns={IsAddOnLoaded=function() return false end}
        FindBaseSpellByID=C_Spell.GetBaseSpell
        FindSpellOverrideByID=C_Spell.GetOverrideSpell
        C_Spell.RequestLoadSpellData=function() end
        function dps:IsRetailWow() return arg[2]=="retail" end
        function dps:IsForeverWow() return not self:IsRetailWow() end
        function dps:IsClassicWow() return false end
        function dps:IsTBCWow() return false end
        function dps:GetTexture() return "test" end
        function dps:DisableRotationTimer() end
        function dps:EnableRotationTimer() end
        assert(loadfile(arg[1]))("MaxDps",dps)
    else
        function dps:AddButton(id,frame)
            self.Spells[id]=self.Spells[id] or {}
            table.insert(self.Spells[id],frame)
        end
        function dps:Glow(frame,kind)
            frame.MaxDpsOverlays=frame.MaxDpsOverlays or {}
            local overlays=frame.MaxDpsOverlays
            overlays[kind]=overlays[kind] or CreateFrame("Frame",nil,frame)
            overlays[kind]:Show()
        end
        function dps:HideGlow(frame,kind)
            local overlay=frame.MaxDpsOverlays and frame.MaxDpsOverlays[kind]
            if overlay then overlay:Hide() end
        end
        function dps:GlowClear()
            for id,on in pairs(self.SpellsGlowing) do
                if on==1 then for _,b in ipairs(self.Spells[id]) do self:HideGlow(b,"next") end end
            end
            wipe(self.SpellsGlowing)
        end
        function dps:GlowNextSpell(id)
            self:GlowClear()
            for _,b in ipairs(self.Spells[id]) do self:Glow(b,"next") end
            self.SpellsGlowing[id]=1
        end
        function dps:FetchBlizzard() end
        function dps:Fetch()
            self:GlowClear()
            self.Spells,self.Spell={},nil
            self:FetchBlizzard()
            self:InvokeNextSpell()
        end
    end
    env.event("ADDON_LOADED","MaxDps")
end
local function key(id,layer) return H.hudAnchor(id,layer or 1) end
local function glowing(b,kind)
    local a=b.maxDpsAnchor
    local glow=a and a.MaxDpsOverlays and a.MaxDpsOverlays[kind or "next"]
    return glow and glow:IsVisible()
end
local function shift(on) env.mods=on and 1 or 0; env.event("MODIFIER_STATE_CHANGED") end
local function form(slot) env.stanceSlot=slot; env.event("UPDATE_SHAPESHIFT_FORM") end

if arg[2]=="retail" then install() end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
env.widgetLayout(H,false)
assert(H.put("F",1,spell(810)) and H.put("G",1,spell(811)))
assert(H.put("G",2,spell(810)) and H.put("F",2,spell(812)))
assert(H.put("G",2,spell(813),cat) and H.put("F",2,spell(810),cat))
assert(H.put("C",1,{kind="macro",id="Heal"}))
assert(H.put("R",1,{kind="item",id=44}))
assert(H.put("V",1,{kind="slot",id=169}))
assert(H.put("T",1,spell(1229376)) and H.apply())
local f,g=key("F"),key("G")
if not MaxDps then
    assert(not f.maxDpsAnchor)
    install()
end
local target=f.maxDpsAnchor
assert(target and target:GetParent()==f.face and target.allPoints==f.icon and target.mouseEnabled==false)
assert(not target.protected and not f.MaxDpsOverlays)
assert(#dps.Spells[810]==1 and not dps.Spells[1229376] and not key("T").maxDpsAnchor)
assert(dps.Spells[42][1]==key("C").maxDpsAnchor and dps.Spells[901][1]==key("R").maxDpsAnchor)
assert(dps.Spells[902][1]==key("V").maxDpsAnchor)
dps.rotationEnabled=true
dps.suggest=810
dps:Fetch()
assert(glowing(f) and not glowing(g))
dps:AddButton(810,other)
H.openEditor("F",1); H.refreshHUD(true); H.refreshHUD(true)
assert(#dps.Spells[810]==2 and dps.Spells[810][2]==other)
dps:Glow(g.maxDpsAnchor,811,nil,"cooldown",{r=1,g=1,b=1,a=1})
assert(glowing(g,811))
local binding=env.overrides.F.target
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
shift(true)
assert(not glowing(f) and glowing(g) and not glowing(g,811))
assert(#dps.Spells[810]==2 and dps.Spells[810][1]==other and not dps.Spells[811])
form(1)
assert(glowing(f) and not glowing(g) and not dps.Spells[812] and dps.Spells[813])
assert(env.overrides.F.target==binding and f.maxDpsAnchor==target)
dps:GlowClear()
assert(not glowing(f))
dps.suggest=813; dps:InvokeNextSpell()
assert(glowing(g))
form(0); assert(not glowing(g) and not dps.Spells[813])
dps:GlowClear() -- No dangling ID for the last key removed from a spell.
shift(false)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
dps.suggest=810; dps:Fetch(); dps:Fetch()
assert(glowing(f) and #dps.Spells[810]==1 and dps.Spells[810][1]==target)
H.setArranging(true); H.startAbilityDrag(f)
assert(not glowing(f) and not dps.Spells[810])
H.cancelAbilityDrag(); H.setArranging(false)
assert(glowing(f) and #dps.Spells[810]==1)
-- Duplicates on separate modifier bars should both match the same spell.
env.widgetLayout(H,true); assert(H.apply())
local second=key("G",2)
assert(#dps.Spells[810]==2 and glowing(f) and glowing(second))
env.widgetLayout(H,false); assert(H.apply())
assert(#dps.Spells[810]==1 and not glowing(second))
-- Cooldown-only mode can still set Spell. It must not create a next-cast
-- marker when the player reveals a layer with that spell.
dps:GlowClear(); dps.db.global.cdOnlyMode=true
shift(true); assert(not glowing(g))
shift(false); assert(not glowing(f))
dps.db.global.cdOnlyMode=false
if arg[1] then
    dps.db.global.customGlow=true; dps.db.global.customGlowType="pixel"
    dps:Fetch(); assert(target.pixel=="next")
    shift(true); assert(not target.pixel and g.maxDpsAnchor.pixel=="next")
    shift(false); assert(target.pixel=="next" and not g.maxDpsAnchor.pixel)
end
dps:DisableRotation()
assert(not glowing(f) and not target.pixel)
dps.db.global.customGlow=false
H.refreshHUD(true)
assert(not dps.Spells[810])
dps.suggest=nil; dps.Spell=nil; dps:Fetch()
assert(#dps.Spells[810]==1 and not glowing(f))
dps.rotationEnabled=true; dps.suggest=810; dps:InvokeNextSpell()
assert(glowing(f))
-- Mouse, keypad and keyboard all show recommendations independently.
for _,pair in ipairs({{"mouse12","M1"},{"tartarus","K1"}}) do
    H.changeDevice(pair[1],"add")
    assert(H.put(pair[2],1,spell(810)) and H.apply())
    local extra=key(pair[2])
    assert(glowing(extra) and glowing(f) and #dps.Spells[810]==2)
    H.setDeviceEnabled(pair[1],false); assert(H.apply())
    assert(glowing(f) and not glowing(extra) and #dps.Spells[810]==1)
end
dps:AddButton(810,other)
H.db.enabled=false; assert(H.apply())
assert(not glowing(f) and #dps.Spells[810]==1 and dps.Spells[810][1]==other)
assert(not next(env.overrides))
-- A broken external renderer must not abort setup or drop our bindings.
H.focusDevice("left")
function dps:AddButton() error("Incompatible MaxDps") end
H.db.enabled=true
assert(H.apply() and H.live and env.overrides.F and H.apply())
assert(#dps.Spells[810]==1 and dps.Spells[810][1]==other)
print("Verified MaxDps button discovery, combat, stance/layer swaps, native slots, duplicate glows, rescans, drag and cleanup.")
