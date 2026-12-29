-- Read only ChocolateBars' own state and public client settings. Never export
-- names, assignments, key sequences, Edit Mode IDs, macro text or debug events.
local _,H=...
local lib,L=H.LibChev,H.L
local D={}
function H.clientDiagnostics() return GetBuildInfo() end
H.diagnosticChecks=D

local function set(words)
    local out={}
    for word in words:gmatch("%S+") do out[word]=true end
    return out
end
local layouts={}
for _,list in ipairs({H.layoutOrder,H.mouseOrder}) do
    for _,id in ipairs(list) do layouts[id]=true end
end
local enums={
    locale=set("enUS enGB deDE frFR esES esMX itIT ptBR ruRU koKR zhCN zhTW"),
    layout=layouts, scope=set("shared spec loadout blizzard"),
    keyboard=set("QWERTY AZERTY QWERTZ Dvorak Colemak"),
    titles=set("always hover hidden"), artwork=set("wrapped unwrapped keycaps outlined actions"),
    blizzardBars=set("show main all"),
}
local flags=set([[settings started ready pending enabled selectedDisabled arranging awaitingCursor fixed
    animations bites sounds audio sfx]])
local numbers=set([[interface devices active opacity visible conflicts installed expected bars missing
    layer1 layer2 layer3 layer4 layer5 layer6 layer7 layer8 tear crunch snap]])
local function encode(key,v)
    if not lib.CanAccess(v) then return "inaccessible" end
    if key=="version" or key=="client" or key=="library" then
        if type(v)=="string" and #v<=20 and v:match("^%d+%.%d+%.%d+$") then return v end
        return "unknown"
    end
    if key=="build" and type(v)=="string" and v:match("^%d+$") and #v<=10 then return v end
    -- Keep each field on its own allowlist. Even valid numbers are rejected
    -- in a text or toggle field, and unrecognized strings never reach the UI.
    if (enums[key] and type(v)=="string") or (flags[key] and type(v)=="boolean")
        or (numbers[key] and type(v)=="number" and v>=0 and v<=1000000) then
        return lib.DiagnosticValue(v,enums[key])
    end
    return "unknown"
end
local function count(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    return n
end
local function soundEnabled(key)
    local read=C_CVar and C_CVar.GetCVar or GetCVar
    if not read then return end
    local ok,value=pcall(read,key)
    if ok and lib.CanAccess(value) then
        if value=="0" then return false end
        if value=="1" then return true end
    end
end

-- All exported field names come from this fixed set of readers. An exception
-- records only the reader's ID. A failed reader cannot suppress the others.
local readers={}
function readers.setup(h,out)
    out.settings=h.db~=nil and h.char~=nil
    out.started=not not h.started
    out.ready=h.live~=nil
    out.pending=not not h.pending
    out.enabled=h.db and h.db.enabled
    out.library=lib.VERSION
    out.locale=h.locale
    out.version=h:GetAddonVersion()
    local version,build,_,interface=GetBuildInfo()
    out.client,out.build,out.interface=version,build,interface
end
function readers.devices(h,out)
    local live=h.live
    if not live then return end
    out.layout=h.db.layout
    out.keyboard=h.db.keyboardLayout
    out.devices=#live.order
    out.active=0
    out.selectedDisabled=not not live.devices[h.db.layout].disabled
    for _,id in ipairs(live.order) do
        if live.enabled and not live.devices[id].disabled then out.active=out.active+1 end
    end
end
function readers.hud(h,out)
    if not h.db then return end
    out.opacity=h.db.hudOpacity
    out.titles=h.db.titleBars
    out.artwork=h.db.barArtwork
    out.blizzardBars=h.db.blizzardBarMode
    out.visible=0
    for view in pairs(h.editMode.handles) do
        if view.root:IsShown() then out.visible=out.visible+1 end
    end
end
function readers.keys(h,out)
    if not h.live then return end
    out.scope=h.char.mappingScope
    out.conflicts=count(h.live.conflicts)
    out.installed=h.boundCount
    out.arranging=not not h.arranging
    out.awaitingCursor=not not h.awaitingCursor
    -- Count distinct chords from the applied snapshot. Do not call apply,
    -- prepareDevices, GetBindingAction or anything that touches secure frames.
    local expected={}
    for _,view in pairs(h.live.devices) do
        if h.live.enabled and not view.disabled then
            for _,binding in ipairs(h.bindingPlan(view.layout,view.inputs,view.records)) do
                expected[binding.key]=true
            end
        end
    end
    out.expected=count(expected)
end
function readers.layers(h,out)
    if not h.live then return end
    local id=h.db.layout
    local group=h.db.views[id]
    out.bars=#group.widgets
    out.fixed=not not h.live.devices[id].fixed
    out.missing=0
    for layer=1,8 do
        -- Report numeric bar positions, never user-supplied widget IDs.
        local index=out.fixed and 1 or h.barIndexForLayer(group,layer)
        out["layer"..layer]=index or 0
        if not index or not group.widgets[index] then out.missing=out.missing+1 end
    end
end
function readers.effects(h,out)
    if not h.db then return end
    out.animations=h.db.wrapperAnimations
    out.bites=h.db.bites
    out.sounds=h.db.soundEffects
    out.tear=h.db.tearVolume
    out.crunch=h.db.crunchVolume
    out.snap=h.db.breakVolume
    out.audio=soundEnabled("Sound_EnableAllSound")
    out.sfx=soundEnabled("Sound_EnableSFX")
end

local retry=L("Type /reload, then run the check again. If it still fails, share the report privately.")
local function issue(key,v)
    if v["fault."..key] then return "unknown",retry end
    if key=="setup" then
        if v.settings=="false" then return "failed",L("Unknown settings version. ChocolateBars is paused.").." "..retry end
        if v.started~="true" or v.ready~="true" or v.pending=="true" then return "failed",retry end
        if v.enabled=="false" then return "warning",L("Turn on ChocolateBars HUD in Global > Action bars.") end
        if not v.version or not v.client or not tonumber(v.interface) then return "unknown",retry end
    elseif key=="devices" then
        if not v.layout or v.layout=="unknown" then return "unknown",retry end
        if v.selectedDisabled=="true" or v.active=="0" then
            return "warning",L("Enable the selected device in Devices. Each Edit Mode layout has its own device list.")
        end
    elseif key=="hud" then
        if not tonumber(v.opacity) then return "unknown",retry end
        if v.opacity=="0" then return "warning",L("Raise Global HUD opacity in Global > Appearance. Keys still work at zero opacity.") end
        if v.visible=="0" then return "failed",retry end
    elseif key=="keys" then
        if not tonumber(v.installed) or not tonumber(v.expected) then return "unknown",retry end
        if v.expected~=v.installed then return "failed",retry end
        if (tonumber(v.conflicts) or 0)>0 then return "warning",L("Two devices share a key. The first enabled device with a mapping for it takes priority.") end
        if v.awaitingCursor=="true" then return "warning",L("Finish moving the action or press Escape, then try again.") end
        if v.arranging=="true" then return "warning",L("Unlock the padlock to move spells. Lock it again to cast by clicking.") end
    elseif key=="layers" then
        if not v.bars then return "unknown",retry end
        if v.missing~="0" then return "failed",L("Check each layer under Bars > Layers & placement.") end
        if v.fixed=="true" then return "warning",L("Enable Follow modifiers in Devices to switch layers on the mouse.") end
    elseif key=="effects" then
        if v.audio=="false" or v.sfx=="false" then return "warning",L("Enable sound and sound effects in WoW's audio settings.") end
        if v.animations=="false" or v.sounds=="false" or v.snap=="0" or v.tear=="0" or v.crunch=="0" or v.bites=="false" then
            return "warning",L("Some effects are off or muted. Review Global > Animation and sound.")
        end
        if not v.audio or not v.sfx then return "unknown",L("Check sound effects in WoW's audio settings.") end
    end
    for _,value in pairs(v) do
        if value=="inaccessible" or value=="unknown" then return "unknown",retry end
    end
    return "pass"
end

D.order={"setup","devices","hud","keys","layers","effects"}
function D.read(key)
    local facts=lib.CaptureDiagnosticChecks(H,{[key]=readers[key]},encode)
    local status,info=issue(key,facts)
    return {key=key,facts=facts,status=status,info=info}
end
function D.report(session)
    local report=lib.NewSupportReport("ChocolateBars diagnostics v1","End ChocolateBars diagnostics")
    report.line("topic="..session.topic)
    report.line("reason="..session.reason)
    for _,key in ipairs(D.order) do
        report.section("before."..key..".",session.before[key].facts)
    end
    for _,check in ipairs(session.checks) do
        report.line("check."..check.key.."="..check.status)
        if check.facts then report.section("after."..check.key..".",check.facts,session.before[check.key].facts) end
    end
    if H.performanceFacts then report.section("runtime.",H.performanceFacts()) end
    return report.finish()
end
