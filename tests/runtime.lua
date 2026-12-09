-- Minimal WoW interface for checking HandCaster's lifecycle and protected write boundary.
local env={frames={},overrides={},events={},messages={},timers={},mods=0,combat=false}
local noop=function() end
local methods={}
local object={__index=function(_,k) return methods[k] end}
local function frame(kind,name,parent,template)
    local f=setmetatable({kind=kind,name=name,parent=parent,scripts={},attrs={},shown=true,level=1,
        protected=template=="SecureActionButtonTemplate",width=1920,height=1080,scale=1},object)
    if kind=="Button" or kind=="Frame" or kind=="Cooldown" then env.frames[#env.frames+1]=f end
    if name then _G[name]=f end
    return f
end
local function writable(f)
    if f.protected and env.combat then error("protected write in combat") end
end
function methods:SetAttribute(k,v) writable(self); self.attrs[k]=v end
function methods:GetAttribute(k) return self.attrs[k] end
function methods:RegisterForClicks(...) writable(self); self.clicks={...} end
function methods:CreateTexture() return frame("Texture",nil,self) end
function methods:CreateFontString() return frame("Text",nil,self) end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:HookScript(k,fn)
    local old=self.scripts[k]; self.scripts[k]=function(...) if old then old(...) end; fn(...) end
end
function methods:RegisterEvent(k) env.events[k]=self end
function methods:SetSize(w,h) writable(self); self.width=w; self.height=h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:SetScale(v) writable(self); self.scale=v end
function methods:SetPoint(...) writable(self); self.point={...} end
function methods:ClearAllPoints() writable(self) end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetName() return self.name end
function methods:GetFrameLevel() return self.level end
function methods:SetFrameLevel(v) self.level=v end
function methods:GetText() return self.text end
function methods:SetText(v) self.text=v end
function methods:SetTexture(v) self.tex=v end
function methods:SetEnabled(v) self.enabled=v end
function methods:EnableKeyboard(v) self.keyboard=v end
function methods:SetShown(v) writable(self); self.shown=v end
function methods:Show() self:SetShown(true) end
function methods:Hide()
    self:SetShown(false)
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:SetCooldownFromDurationObject(v) self.duration=v end
function methods:Clear() self.duration=nil end
for _,k in ipairs({"SetFont","SetTexCoord","SetColorTexture","SetTextColor","SetJustifyH","SetVertexColor",
    "SetDesaturated","SetAllPoints","SetDrawSwipe","SetDrawEdge","SetHideCountdownNumbers","SetCooldown",
    "EnableMouse","EnableMouseWheel","SetHighlightTexture","SetMovable","SetClampedToScreen","SetFrameStrata",
    "RegisterForDrag","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetAlpha","SetPropagateKeyboardInput"}) do methods[k]=noop end
CreateFrame=frame
UIParent=frame("Frame","UIParent"); UIParent:SetSize(1440,900)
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
function IsShiftKeyDown() return env.mods%2==1 end
function IsControlKeyDown() return math.floor(env.mods/2)%2==1 end
function IsAltKeyDown() return env.mods>=4 end
function UnitExists() return true end
function GetBuildInfo() return "1.60.1","71346","",16001 end
function GetNumMacros() return 1,1 end
Constants={MacroConsts={MAX_ACCOUNT_MACROS=138}}
function GetMacroInfo(i)
    if i==1 then return "Heal",123 end
    if i==139 then return env.duplicateMacro and "Heal" or "Buff",456 end
end
function GetMacroSpell() return 42 end
function GetCursorInfo() if env.cursor then return unpack(env.cursor) end end
function ClearCursor() env.cursor=nil end
function geterrorhandler() return function(why) error(why,2) end end
function ClearOverrideBindings(_) assert(not env.combat); wipe(env.overrides) end
function SetOverrideBinding(_,_,key,cmd) assert(not env.combat); env.overrides[key]={move=cmd} end
function SetOverrideBindingClick(_,_,key,name,button) assert(not env.combat); env.overrides[key]={target=_G[name],button=button} end
function SetBinding() error("persistent binding mutation") end
function SaveBindings() error("persistent binding mutation") end
function GetBindingAction() error("native binding read") end
C_Timer={After=function(_,fn) fn() end,NewTicker=function(_,fn) env.timers[#env.timers+1]=fn; return {} end}
C_EventUtils={IsEventValid=function() return true end}
local secret=setmetatable({},{__tostring=function() error("secret formatted") end})
issecretvalue=function(v) return rawequal(v,secret) end
C_Spell={GetSpellName=function(id) return "Spell "..id end,GetSpellTexture=function() return 42 end,
    GetSpellDisplayCount=function() return secret end,GetSpellChargeDuration=function() return {} end,
    GetSpellCooldownDuration=function() return {} end,IsSpellUsable=function() return secret end,
    IsSpellInRange=function() return secret end}
C_Item={GetItemNameByID=function() return "Item" end,GetItemIconByID=function() return 333 end,
    GetItemCount=function() return secret end,GetItemCooldown=function() return secret,secret,true end,
    IsUsableItem=function() return secret end}
function env.event(id,...)
    local f=assert(env.events[id],id)
    f.scripts.OnEvent(f,id,...)
end
return env
