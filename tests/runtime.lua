-- Minimal WoW interface for checking ChocolateBars's lifecycle and protected write boundary.
local env={frames={},overrides={},events={},messages={},timers={},mods=0,combat=false}
env.all={}
local noop=function() end
local methods={}
local object={__index=function(_,k) return methods[k] end}
local function frame(kind,name,parent,template)
    local f=setmetatable({kind=kind,name=name,parent=parent,scripts={},attrs={},shown=true,
        protected=template=="SecureActionButtonTemplate",width=1920,height=1080,scale=1},object)
    f.index=#env.all+1; env.all[f.index]=f
    if kind=="Button" or kind=="Frame" or kind=="Cooldown" then env.frames[#env.frames+1]=f end
    if name then _G[name]=f end
    return f
end
-- Record native animation groups without running a wall clock in the test HUD.
function methods:CreateAnimationGroup()
    local group={animations={},playing=false}
    function group:CreateAnimation(kind)
        local a={kind=kind,SetOrder=function(self,v) self.order=v end,
            SetDuration=function(self,v) self.duration=v end,SetSmoothing=function(self,v) self.smoothing=v end,
            SetOrigin=function(self,p,x,y) self.origin={p,x,y} end,
            SetScaleFrom=function(self,x,y) self.scaleFrom={x,y} end,
            SetScaleTo=function(self,x,y) self.scaleTo={x,y} end,
            SetFromAlpha=function(self,v) self.from=v end,SetToAlpha=function(self,v) self.to=v end}
        self.animations[#self.animations+1]=a
        return a
    end
    function group:SetLooping(v) self.looping=v end
    function group:IsPlaying() return self.playing end
    function group:Play() self.playing=true end
    function group:Stop() self.playing=false end
    self.animationGroup=group
    return group
end
function methods:SetPropagateMouseMotion(enabled) self.propagatesMouseMotion=enabled end
function methods:EnableMouse(value) self.mouseEnabled=value end
local function writable(f)
    if f.protected and env.combat then error("protected write in combat") end
end
function methods:SetAttribute(k,v) writable(self); self.attrs[k]=v end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:Execute(body) setfenv(assert(loadstring(body)),self.scope or {})() end
function methods:SetFrameRef(k,v) self.refs=self.refs or {}; self.refs[k]=v end
function methods:GetFrameRef(k) return self.refs and self.refs[k] end
function methods:RegisterForDrag(...) writable(self); self.dragButton=...; self.dragButtons={...} end
function methods:RegisterForClicks(...) writable(self); self.clicks={...} end
function methods:CreateMaskTexture() return frame("MaskTexture",nil,self) end
function methods:AddMaskTexture(mask)
    assert(mask.parent==self.parent)
    self.masks=self.masks or {}
    assert(not self.masks[mask] and self:GetNumMaskTextures()<3)
    self.masks[mask]=true
    self.mask=mask
end
function methods:GetNumMaskTextures()
    local n=0
    for _ in pairs(self.masks or {}) do n=n+1 end
    return n
end
function methods:RemoveMaskTexture(mask)
    assert(self.masks[mask])
    self.masks[mask]=nil
    self.mask=next(self.masks)
end
function methods:SetDrawLayer(layer,subLevel) self.drawLayer,self.subLevel=layer,subLevel end
function methods:SetSwipeTexture(path,r,g,b,a) self.swipeTexture=path; self.swipeColor={r,g,b,a} end
function methods:SetSwipeColor(...) self.swipeColor={...} end
function methods:SetEdgeColor(...) self.edgeColor={...} end
function methods:SetStatusBarColor(...) self.barColor={...} end
function methods:CreateTexture(_,layer,_,level) local f=frame("Texture",nil,self); f.drawLayer=layer; f.sublevel=level; return f end
function methods:CreateFontString() return frame("Text",nil,self) end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:HookScript(k,fn)
    local old=self.scripts[k]; self.scripts[k]=function(...) if old then old(...) end; fn(...) end
end
function methods:RegisterEvent(k)
    env.events[k]=env.events[k] or {}
    env.events[k][self]=true
end
function methods:UnregisterAllEvents()
    for _,frames in pairs(env.events) do frames[self]=nil end
end
function methods:IsProtected() return self.protected==true end
function methods:IsForbidden() return false end
function methods:SetSize(w,h) writable(self); self.width=w; self.height=h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) writable(self); self.parent=parent end
function methods:IsMouseOver() return not not self.mouseOver end
function methods:IsVisible() return self:IsShown() and (not self.parent or self.parent:IsVisible()) end
function methods:GetScale() return self.scale end
function methods:SetScale(v) writable(self); self.scale=v end
function methods:SetPoint(...) writable(self); self.point={...}; self.points=self.points or {}; self.points[#self.points+1]=self.point end
function methods:ClearAllPoints() writable(self); self.points={}; self.allPoints=nil end
function methods:GetPoint() if self.point then return unpack(self.point) end end
function methods:GetTexture() return self.tex end
function methods:GetDrawLayer() return self.drawLayer,self.subLevel or self.sublevel or 0 end
function methods:GetTexCoord()
    local uv=self.texCoord
    if not uv then return 0,0,0,1,1,0,1,1 end
    if #uv==8 then return unpack(uv) end
    local l,r,t,b=unpack(uv)
    return l,t,l,b,r,t,r,b
end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetName() return self.name end
function methods:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel()+1) or 1 end
function methods:SetClipsChildren(v) self.clipsChildren=v end
function methods:SetFrameLevel(v) self.level=v end
function methods:GetText() return self.text end
function methods:SetText(v) self.text=v end
function methods:GetStringHeight() return math.ceil(#(self.text or "")/60)*16 end
function methods:SetScrollChild(child) self.scrollChild=child end
function methods:SetVerticalScroll(value) self.scrollOffset=value end
function methods:GetVerticalScroll() return self.scrollOffset or 0 end
function methods:SetMultiLine(value) self.multiline=value end
function methods:SetSpacing(value) self.spacing=value end
function methods:SetToplevel(value) self.topLevel=value end
function methods:Raise() self.raised=true end
function methods:StartMoving() assert(self.movable); self.moving=true end
function methods:StopMovingOrSizing() self.moving=false end
function methods:SetMovable(value) self.movable=value end
function methods:SetTexture(v) self.tex=v end
function methods:SetRotation(v) self.rotation=v end
function methods:IsObjectLoaded() return not self.loading end
function methods:SetBlendMode(v) self.blendMode=v end
function methods:SetAlphaFromBoolean(v,on,off)
    self.activeValue=v
    if type(v)=="boolean" then self.alpha=v and (on or 1) or (off or 0) end
end
function methods:SetMotionScriptsWhileDisabled(value) self.motionWhileDisabled=value end
function methods:SetMouseMotionEnabled(value) self.mouseMotion=value end
function methods:IsEnabled() return self.enabled~=false end
function methods:Enable() self:SetEnabled(true) end
function methods:Disable() self:SetEnabled(false) end
function methods:SetEnabled(v)
    local change=self.enabled~=v
    self.enabled=v
    local fn=self.scripts[v and "OnEnable" or "OnDisable"]
    if change and fn then fn(self) end
end
function methods:EnableKeyboard(v) self.keyboard=v end
function methods:SetShown(v) writable(self); self.shown=v end
function methods:Show() local hidden=not self.shown; self:SetShown(true); if hidden and self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide()
    self:SetShown(false)
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:SetCooldownFromDurationObject(v) self.duration=v end
function methods:Clear() self.duration=nil end
for _,k in ipairs({"SetFont","SetTexCoord","SetColorTexture","SetTextColor","SetJustifyH","SetVertexColor",
    "SetStatusBarTexture","SetDesaturated","SetAllPoints","SetDrawSwipe","SetDrawEdge","SetHideCountdownNumbers","SetCooldown",
    "SetNormalTexture","SetPushedTexture","SetHighlightTexture","SetClampedToScreen",
    "SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetPropagateKeyboardInput"}) do methods[k]=noop end
function methods:SetFrameStrata(value) self.strata=value end
function methods:GetFrameStrata() return self.strata or self.parent and self.parent:GetFrameStrata() or "MEDIUM" end
function methods:SetClampRectInsets(...) writable(self); self.clampInsets={...} end
function methods:EnableMouseWheel(enabled) self.wheelEnabled=enabled end
function methods:SetColorTexture(...) self.color={...} end
function methods:SetTextColor(...) self.textColor={...} end
function methods:SetShadowColor(...) self.shadowColor={...} end
function methods:GetShadowOffset() return self.shadowX or 1,self.shadowY or -1 end
function methods:SetShadowOffset(x,y) self.shadowX,self.shadowY=x,y end
function methods:SetFont(file,size,outline) self.fontFile=file; self.fontSize=size; self.outline=outline end
function methods:GetFont() return self.fontFile,self.fontSize,self.outline end
function methods:SetAllPoints(target) self.allPoints=target or self.parent end
function methods:SetVertexColor(...) self.tint={...}; self.gradient=nil end
function CreateColor(r,g,b,a) return {r=r,g=g,b=b,a=a} end
function methods:SetGradient(axis,left,right)
    self.gradient={axis=axis,left=left,right=right}
end
function methods:SetDesaturated(value) self.desaturated=value; self.desaturation=value and 1 or 0 end
function methods:SetDesaturation(value) self.desaturation=value; self.desaturated=value>0 end
function methods:SetAtlas(atlas) self.tex=atlas end
function methods:SetTexCoord(...) self.texCoord={...} end
function methods:SetSnapToPixelGrid(snap) self.snapToPixelGrid=snap end
function methods:SetTexelSnappingBias(bias) self.texelBias=bias end
function methods:SetAlpha(alpha) self.alpha=alpha end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetJustifyH(align) self.align=align end
function methods:SetBackdropColor(...) self.backdropColor={...} end
function methods:SetBackdropBorderColor(...) self.borderColor={...} end
function methods:SetWordWrap(enabled) self.wordWrap=enabled end
function methods:GetStringWidth() return #(self.text or "")*6 end
function methods:GetValue() return self.value end
function methods:SetTextInsets(...) self.textInsets={...} end
function methods:SetValue(v) self.value=v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function methods:GetLeft() return self.left end
function methods:GetTop() return self.top end
function methods:GetBottom() return 70 end
function methods:SetFlattensRenderLayers(on)
    assert(on or not self.frameBuffer)
    self.flatten=on
end
function methods:SetIsFrameBuffer(on)
    assert(not on or self.flatten)
    self.frameBuffer=on
end
function methods:GetEffectiveAlpha()
    return self:GetAlpha()*(self.parent and not self.parent.frameBuffer and self.parent:GetEffectiveAlpha() or 1)
end
-- Include the final composite, which is separate from inherited alpha.
function env.screenAlpha(region)
    return region:GetAlpha()*(region.parent and env.screenAlpha(region.parent) or 1)
end
function methods:SetHideCountdownNumbers(hide) self.hideCountdownNumbers=hide end
function methods:GetEffectiveScale() return self.scale*(self.parent and self.parent:GetEffectiveScale() or 1) end
function CreateFont(name) return frame("Font",name) end
function methods:SetCountdownFont(name)
    local digits=self:GetCountdownFontString()
    digits.fontSize=_G[name].fontSize
end
function methods:GetCountdownFontString()
    self.digits=self.digits or self:CreateFontString()
    return self.digits
end
function methods:ShowHighlighted() self.selected=false; self:Show() end
function methods:ShowSelected() self.selected=true; self:Show() end
function methods:SetSystem(system) self.system=system end
function methods:SetMinMaxValues(low,high) self.low,self.high=low,high end
function methods:SetValueStep(step) self.valueStep=step end
for _,name in ipairs({"SetJustifyV","SetOrientation","SetObeyStepOnDrag","SetThumbTexture",
    "SetAutoFocus","SetFontObject","SetMaxLetters"}) do methods[name]=noop end
function methods:SetFocus() self.focused=true end
function methods:ClearFocus() self.focused=false end
function methods:HighlightText() self.highlightedText=self:GetText() end
CreateFrame=frame
UIParent=frame("Frame","UIParent"); UIParent:SetSize(1440,900)
NumberFontNormalSmallGray=CreateFont("NumberFontNormalSmallGray")
NumberFontNormalSmallGray:SetFont("number-font",12,"OUTLINE")
STANDARD_TEXT_FONT="font"; UISpecialFrames={}; SlashCmdList={}; tinsert=table.insert
DEFAULT_CHAT_FRAME={AddMessage=function(_,s) env.messages[#env.messages+1]=s end}
function wipe(t) for k in pairs(t) do t[k]=nil end; return t end
function CopyTable(t)
    local out={}
    for k,v in pairs(t) do out[k]=type(v)=="table" and CopyTable(v) or v end
    return out
end
function InCombatLockdown() return env.combat end
function IsLoggedIn() return false end
env.downKeys={}
function IsKeyDown(token,excludeBindingState)
    assert(excludeBindingState==true)
    return env.downKeys[token]
end
function IsMouseButtonDown(name) return env.downKeys[name] or false end
function GetCurrentKeyBoardFocus() return env.keyboardFocus end
function GetCVarBool(name) return name=="enableMouseoverCast" and env.mouseoverEnabled or false end
function GetModifiedClick(name) return name=="MOUSEOVERCAST" and (env.mouseoverModifier or "NONE") or "NONE" end
function GetTime() return env.now or 0 end
function IsShiftKeyDown() return env.mods%2==1 end
env.sounds={}
function PlaySoundFile(path,channel)
    env.sounds[#env.sounds+1]={path=path,channel=channel}
    return true,#env.sounds
end
function StopSound(handle,fade) env.sounds[handle].stopFade=fade end
function IsControlKeyDown() return math.floor(env.mods/2)%2==1 end
function IsAltKeyDown() return env.mods>=4 end
function UnitExists() return true end
GameTooltip=frame("Frame","GameTooltip",UIParent); GameTooltip:Hide()
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:GetOwner() return self.owner end
function GameTooltip:SetSpellByID(id) self.tooltipSpell=id end
function GameTooltip:SetItemByID(id) self.tooltipItem=id end
function GameTooltip:SetAction(slot) self.tooltipAction=slot end
function GameTooltip:AddLine(text) self.detail=text end
SettingsPanel=frame("Frame","SettingsPanel"); SettingsPanel:Hide()
function SettingsPanel:Close(skipTransition)
    assert(not InCombatLockdown())
    if self.pendingChanges then return end
    env.panel:Hide(); self:Hide()
    if not skipTransition then env.gameMenu=true end
end
Settings={RegisterCanvasLayoutCategory=function(panel,name)
    env.panel=panel; env.categoryName=name; panel:SetSize(720,510); panel:Hide()
    return {GetID=function() return 55 end}
end,RegisterAddOnCategory=noop,OpenToCategory=function(id)
    assert(not InCombatLockdown(),"protected OpenSettingsPanel called in combat")
    assert(id==55); SettingsPanel:Show(); env.panel:Show()
end}
EventRegistry={callbacks={},RegisterCallback=function(self,event,cb,owner) self.callbacks[event]=function(...) cb(owner,...) end end}
CVarCallbackRegistry={callbacks={},
    SetCVarCachable=noop,
    GetCVarValueBool=function(_,key) assert(key=="countdownForCooldowns"); return env.countdown end,
    RegisterCallback=function(self,key,fn) self.callbacks[key]=fn end}
env.hooks={}
function hooksecurefunc(target,key,fn)
    if type(target)=="string" then env.hooks[target]=key else env.hooks[key]=fn end
end
Enum={ForbiddenAspect={ScriptedInput=1},SpellBookSpellBank={Player=0,Pet=1},SpellBookItemType={Spell=1},EditModeLayoutType={Preset=0,Account=1,Character=2}}
EditModeManagerFrame=frame("Frame",nil,UIParent)
EditModeManagerFrame.Grid={gridSpacing=20}
function EditModeManagerFrame:IsEditModeActive() return env.editActive end
function EditModeManagerFrame:IsSnapEnabled() return env.snap end
function EditModeManagerFrame:GetActiveLayoutInfo() return env.nativeLayout end
function GetMouseFoci() return env.mouseFoci or {} end
function GetCursorPosition() return env.pointerX or 500, env.pointerY or 350 end
C_ActionBar={HasAction=function(slot) return env.slots[slot]~=nil end}
env.slots={}
function GetActionInfo(slot) local a=env.slots[slot]; if a then return a.kind,a.id end end
function PlaceAction(slot)
    assert(not InCombatLockdown())
    local cursor=assert(env.cursor)
    local incoming=env.picked or {kind=cursor[1],id=cursor[1]=="spell" and cursor[4] or cursor[2]}
    local previous=env.slots[slot]
    env.slots[slot]=incoming
    env.picked=previous
    env.cursor=previous and {"action",slot} or nil
end
function PickupAction(slot,copy)
    if env.slots[slot] then env.pick(slot,{"action",slot},copy) end
end
function env.pick(slot,payload,copy)
    env.picked=assert(env.slots[slot]); env.cursor=payload
    if not copy then env.slots[slot]=nil end
    env.hooks.PickupAction(slot,copy); env.event("CURSOR_CHANGED")
end
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {itemIndexOffset=0,numSpellBookItems=3,name="Magic"} end,
    GetSpellBookItemInfo=function(slot)
        if slot==1 then return {spellID=810,name="Flame",itemType=1,iconID=111,subName="Rank 2"} end
        if slot==2 then return {spellID=811,name="Passive",itemType=1,isPassive=true} end
        if slot==3 then return {spellID=812,name="Ice",itemType=1,iconID=112,subName=""} end
    end}
function GetBuildInfo() return "1.60.1","71346","",16001 end
function GetNumMacros() return 1,1 end
Constants={MacroConsts={MAX_ACCOUNT_MACROS=138}}
function GetMacroInfo(i)
    if i==1 then return "Heal",123 end
    if i==139 then return env.duplicateMacro and "Heal" or "Buff",456 end
end
function GetMacroSpell() return 42 end
function SetCursor(texture) env.cursorTexture=texture end
function GetCursorInfo() if env.cursor then return unpack(env.cursor) end end
function ClearCursor() env.cursor=nil; env.picked=nil end
function geterrorhandler() return function(why) error(why,2) end end
function ClearOverrideBindings(_) assert(not env.combat); wipe(env.overrides) end
function SetOverrideBinding(_,_,key,cmd) assert(not env.combat); env.overrides[key]={move=cmd} end
function SetOverrideBindingClick(_,_,key,name,button) assert(not env.combat); env.overrides[key]={target=_G[name],button=button} end
env.movementBindings={}
env.bindingSet=1
env.savedBindings={}
local function normalized(key)
    local alt,ctrl,shift=false,false,false
    while true do
        local mod,rest=key:match("^([A-Z]+)%-(.+)$")
        if mod=="ALT" then alt=true elseif mod=="CTRL" then ctrl=true elseif mod=="SHIFT" then shift=true else break end
        key=rest
    end
    return (alt and "ALT-" or "")..(ctrl and "CTRL-" or "")..(shift and "SHIFT-" or "")..key
end
local bindingNames={}
function GetNumBindings()
    wipe(bindingNames)
    for name in pairs(env.movementBindings) do bindingNames[#bindingNames+1]=name end
    table.sort(bindingNames); return #bindingNames
end
function GetBinding(i)
    local name=bindingNames[i]
    local category=env.bindingCategories and env.bindingCategories[name] or "BINDING_HEADER_MISC"
    return name,category,unpack(env.movementBindings[name])
end
function GetBindingKey(command) return unpack(env.movementBindings[command] or {}) end
function GetBindingAction(key,overrides,context)
    assert(overrides==false)
    local wanted=normalized(key)
    local function find(ctx)
        for command,keys in pairs(env.movementBindings) do
            if C_KeyBindings.GetBindingContextForAction(command)==ctx then
                for _,chord in ipairs(keys) do if normalized(chord)==wanted then return command end end
            end
        end
    end
    local owner=find(context or env.activeContext) or (not context and find(nil))
    if owner then return owner end
    local base=key:match("([^%-]+)$")
    if base and base~=key then return GetBindingAction(base,false,context) end
    return ""
end
C_KeyBindings={IsBindingContextActive=function(ctx) return env.activeContext==ctx end,GetCustomBindingType=function(i) return (env.customBindings or {})[bindingNames[i]] end,GetBindingContextForAction=function(command) return env.bindingContexts and env.bindingContexts[command] end}
function GetBindingText(chord,abbreviated)
    assert(abbreviated==1)
    return (chord:gsub("SHIFT%-","S-"):gsub("CTRL%-","C-"):gsub("ALT%-","A-"))
end
function GetBindingName(command) return (env.bindingLabels or {})[command] or command end
function GetCurrentBindingSet() return env.bindingSet end
function SetBinding(key,command,context)
    assert(not env.combat)
    env.nativeWrites=(env.nativeWrites or 0)+1
    if env.rejectKey==key then return nil end
    for action,keys in pairs(env.movementBindings) do
        for i=#keys,1,-1 do
            if normalized(keys[i])==normalized(key) and context==C_KeyBindings.GetBindingContextForAction(action) then
                table.remove(keys,i)
            end
        end
    end
    if command then
        env.movementBindings[command]=env.movementBindings[command] or {}
        table.insert(env.movementBindings[command],key)
    end
    return true
end
function SaveBindings(set)
    assert(set==env.bindingSet and not env.combat)
    env.saveCalls=(env.saveCalls or 0)+1
    if env.failSave then env.failSave=false; error("save failed") end
    env.savedBindings[set]=CopyTable(env.movementBindings)
end
C_Timer={After=function(_,fn) fn() end,NewTicker=function(_,fn) env.timers[#env.timers+1]=fn; return {} end}
local pendingTimers={}
function C_Timer.NewTimer(delay,callback)
    local timer={expires=GetTime()+delay,callback=callback}
    function timer:Cancel() pendingTimers[self]=nil end
    pendingTimers[timer]=true
    return timer
end
function env.advanceTimers(seconds)
    env.now=GetTime()+seconds
    local due={}
    for timer in pairs(pendingTimers) do
        if timer.expires<=env.now then due[#due+1]=timer end
    end
    for _,timer in ipairs(due) do
        if pendingTimers[timer] then timer:Cancel(); timer.callback() end
    end
end
C_EventUtils={IsEventValid=function() return true end}
local secret=setmetatable({},{__tostring=function() error("secret formatted") end})
issecretvalue=function(v) return rawequal(v,secret) end
-- Execute the addon's secure pre-click body with simulated macro conditions.
function SecureHandlerWrapScript(button,script,header,body,after)
    assert(not env.combat and script=="OnClick")
    if button.securePreClick or body:find('GetFrameRef("panel")',1,true) then
        header.scope=header.scope or {}
        local function compile(snippet)
            if not snippet then return end
            local fn=assert(loadstring("return function(self,button,down,message) "..snippet.." end"))()
            setfenv(fn,header.scope); return fn
        end
        button.flyoutPre,button.flyoutPost=compile(body),compile(after)
        return
    end
    local scope={control=header,GetActionInfo=GetActionInfo,
        IsPressHoldReleaseSpell=function(id) return C_Spell.IsPressHoldReleaseSpell and C_Spell.IsPressHoldReleaseSpell(id) end,
        GetActionBarPage=function() return C_ActionBar.GetActionBarPage() end,SecureCmdOptionParse=function(rule)
        if rule:find("vehicleui",1,true) then return env.temporary and "yes" end
        for condition,name in rule:gmatch("%[([^%]]+)%]%s*(%w+)") do
            local slot=tonumber(condition:match("form:(%d+)"))
            if GetShapeshiftForm()==slot and (not condition:match("nomod") or env.mods==0) then return name end
        end
    end,
        IsModifiedClick=function(name) return IsModifiedClick(name) end,
        UnitExists=function(unit) return UnitExists(unit) end,
        PlayerCanAssist=function(unit) return UnitCanAssist("player",unit) end,
        PlayerCanAttack=function(unit) return UnitCanAttack("player",unit) end,
        IsSpellHelpful=function(value) return C_Spell.IsSpellHelpful(value) end,
        IsSpellHarmful=function(value) return C_Spell.IsSpellHarmful(value) end,
        IsHelpfulItem=function(value) return C_Item.IsHelpfulItem(value) end,
        IsHarmfulItem=function(value) return C_Item.IsHarmfulItem(value) end}
    local handle={GetAttribute=function(_,name) return button:GetAttribute(name) end,
        GetEffectiveAttribute=function(_,name,key) return SecureButton_GetModifiedAttribute(button,name,key) end,
        SetAttribute=function(_,name,value) button.attrs[name]=value end}
    local function snippet(code)
        local fn=assert(loadstring("return function(self,button,down) "..code.." end"))()
        setfenv(fn,scope)
        return function(_,...) return fn(handle,...) end
    end
    button.securePreClick=snippet(body)
    button.securePostClick=after and snippet(after)
end
function env.routedButton(button,name,down)
    if button.securePreClick then
        local route,message=button:securePreClick(name,down)
        return route or name,message
    end
    return name
end
function env.dispatch(button,name,down,keyboard,mouse)
    local route,message=env.routedButton(button,name,down)
    SecureActionButton_OnClick(button,route,down,keyboard,mouse)
    if message~=nil then button:securePostClick(message,route,down) end
end
function GetShapeshiftForm() return env.stanceSlot or 0 end
function GetNumShapeshiftForms() return 0 end
C_Spell={GetBaseSpell=function(id) return id end,GetOverrideSpell=function(id) return id end,
    GetSpellSubtext=function() return "" end,GetSpellIDForSpellIdentifier=function() return nil end,
    IsCurrentSpell=function() return false end,IsActiveSpell=function() return false end,GetSpellName=function(id) return "Spell "..id end,GetSpellTexture=function() return 42 end,
    GetSpellDisplayCount=function() return secret end,GetSpellChargeDuration=function() return {} end,
    GetSpellCooldownDuration=function() return {} end,IsSpellUsable=function() return secret end,
    IsSpellInRange=function() return secret end}
NUM_TOTAL_EQUIPPED_BAG_SLOTS=5
env.bags={}
C_Container={GetContainerNumSlots=function(bag) return #(env.bags[bag] or {}) end,
    GetContainerItemInfo=function(bag,slot) return env.bags[bag][slot] end}
C_Item={GetItemNameByID=function(id) return env.itemNames and env.itemNames[id] or "Item" end,GetItemIconByID=function() return 333 end,
    GetItemCount=function() return secret end,GetItemCooldown=function() return secret,secret,true end,
    IsUsableItem=function() return secret end}
function env.event(id,...)
    local listeners={}
    for f in pairs(assert(env.events[id],id)) do listeners[#listeners+1]=f end
    for _,f in ipairs(listeners) do if env.events[id][f] then f.scripts.OnEvent(f,id,...) end end
end
-- Build the two legacy arrangements through the same saved-data migration used on upgrade.
function env.widgetLayout(H,separate,all)
    local shown={true,true}
    if all then for n=1,8 do shown[n]=true end end
    local previous=H.db.views[H.db.layout]
    H.db.views[H.db.layout]={shown=shown}
    H.migrateWidgets(H.db,H.db.layout,separate)
    local g=H.db.views[H.db.layout]
    g.flavors,g.layerArtwork=previous.flavors,previous.layerArtwork
    H.indexDevice(H.db.layout)
end
function env.legacyWidgetID(view)
    local id=view.settings.id
    return type(id)=="number" and id or nil
end
function env.setArtwork(H,mode)
    H.db.barArtwork=mode
    H.changed()
    H.refreshEditor("style")
end
function env.setWrapEnds(H,side)
    H.db.wrapSide=side
    H.changed()
    H.refreshEditor("style")
end
return env
