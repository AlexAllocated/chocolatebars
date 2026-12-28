-- The shared renderer owns the controls. This adapter owns one in-memory
-- session and its last finished report. No saved variables, party or chat IO.
local _,H=...
local L,ui,lib,D=H.L,H.ui,H.LibChev,H.diagnosticChecks
local topics={
    setup={"ChocolateBars",L("Global settings"),"INV_Misc_Gear_01"},
    devices={L("Devices"),L("Input device").." / "..L("Keyboard layout"),"INV_Gizmo_GoblinBoomBox_01"},
    hud={L("ChocolateBars HUD"),L("Global HUD opacity").." / "..L("Title bars"),"INV_Misc_Spyglass_03"},
    keys={L("Key mappings"),L("Physical input").." / "..L("Mapping scope"),"INV_Misc_Key_03"},
    layers={L("Layers & placement"),L("Bars").." / "..L("Layer"),"INV_Misc_Map_01"},
    effects={L("Animation and sound"),L("Play bar sounds").." / "..L("Take a bite"),"INV_Misc_Horn_01"},
    all={L("Check everything"),L("Diagnostics"),"INV_Misc_EngGizmos_30"},
}
local labels={pass=L("Passed"),warning=L("Check this"),failed=L("Failed"),unknown=L("Inconclusive"),
    pending=L("Waiting"),running=L("In progress"),skipped=L("Skipped")}
local tones={pass="success",warning="warning",failed="error",running="heading",pending="muted",skipped="muted",unknown="warning"}
local privacy=L("No names, key sequences, macros or chat are included. Nothing is sent automatically.")
local presenter,current,previous
local function page(id,title,body)
    local p={id=id,title=title,body=body,rows={},actions={}}
    function p:button(text,action)
        self.actions[#self.actions+1]={title=text,action=action}
    end
    function p:row(key,title,info,tone,action,selected)
        self.rows[#self.rows+1]={title=title,info=info,tone=tone,action=action,selected=selected,
            icon="Interface\\Icons\\"..topics[key][3]}
    end
    return p
end
local function allowed(f)
    return not H.isUIRestricted() and (not f or lib.CanMutateOwnedRegion(f))
end
local function close()
    local f=presenter.window
    if f and lib.CanMutateOwnedRegion(f) then f:Hide() end
end
local function finish(reason)
    for _,check in ipairs(current.checks) do
        if check.status=="running" or check.status=="pending" then check.status="skipped" end
    end
    current.reason=reason
    current.report=D.report(current)
    current.phase="results"
    previous=current
end
local show
local function start(topic)
    local s=current
    s.topic,s.phase,s.checks=topic,"running",{}
    for _,key in ipairs(D.order) do
        if key=="setup" or key==topic or topic=="all" or (key=="devices" and topic~="effects") then
            s.checks[#s.checks+1]={key=key,status="pending"}
        end
    end
    s.checks[1].status="running"
    show()
end
-- One actual check per frame. There is no time-based progress or artificial
-- delay. Closing the window stops the work, including on a combat transition.
local function step()
    local s=current
    local done=lib.DiagnosticProgress(s.checks)
    local key=s.checks[done+1].key
    local setup=s.checks[1].facts
    local devices=s.checks[2] and s.checks[2].facts
    if setup and (setup.settings~="true" or setup.ready~="true" or setup.pending=="true"
        or (key~="effects" and (setup.enabled=="false" or (devices and devices.active=="0")))) then
        s.checks[done+1].status="skipped"
    else
        s.checks[done+1]=D.read(key)
    end
    local nextCheck=s.checks[done+2]
    if nextCheck then nextCheck.status="running" else finish("complete") end
    show()
end
local function begin()
    current={phase="choose",before={}}
    for _,key in ipairs(D.order) do
        local result=D.read(key)
        current.before[key]=result
        if not current.suggest and (result.status=="warning" or result.status=="failed") then
            current.suggest=key=="setup" and "all" or key
        end
    end
    return show()
end
local function choose(s)
    local p=page("choose",L("What seems to be giving you trouble?"),
        L("Choose a topic to check your setup without changing any settings.").." "..privacy)
    p.columns=2
    for _,key in ipairs({"devices","hud","keys","layers","effects","all"}) do
        local item=topics[key]
        local suggested=key==s.suggest
        p:row(key,item[1],suggested and L("Recommended") or item[2],suggested and "success" or "heading",
            function() start(key) end,suggested)
    end
    if previous then
        p:button(L("Previous report"),function() current=previous; current.phase="results"; show() end)
    end
    p:button(L("Close"),close)
    return p
end
local function progress(s)
    local active=s.phase=="running"
    local done,total=lib.DiagnosticProgress(s.checks)
    -- DiagnosticProgress includes skipped rows when advancing the queue.
    -- Count only checks that actually ran in the completion label and bar.
    local skipped=0
    for _,check in ipairs(s.checks) do
        if check.status=="skipped" then skipped=skipped+1 end
    end
    local summary=H.F("{1}/{2} complete",done-skipped,total)
    if skipped>0 then summary=summary.."   ·   "..L("Skipped").."  "..skipped end
    local p=page(s.phase,active and L("Running checks") or L("View details"),summary.."   ·   "..topics[s.topic][1])
    p.progress=(done-skipped)/total
    for _,check in ipairs(s.checks) do
        local text=labels[check.status]
        if check.info then text=text.."   ·   "..check.info end
        if not active and check.facts then
            local facts={}
            for field,value in pairs(check.facts) do facts[#facts+1]=field.."="..value end
            table.sort(facts)
            text=text.."\n"..table.concat(facts,"   ")
        end
        p:row(check.key,topics[check.key][1],text,tones[check.status])
    end
    if active then
        p:button(L("Finish early"),function() finish("early"); show() end)
    else
        p:button(L("Back"),function() s.phase="results"; show() end)
    end
    return p
end
local function results(s)
    local passed,issues,unknown=0,0,0
    for _,check in ipairs(s.checks) do
        if check.status=="pass" then passed=passed+1
        elseif check.status=="unknown" or check.status=="skipped" then unknown=unknown+1
        else issues=issues+1 end
    end
    local title=s.reason~="complete" and L("Checks stopped early") or
        issues>0 and L("Check this") or L("Your report is ready.")
    local p=page("results",title,L("If the issue continues, copy the report and send it privately to the developer.").." "..privacy)
    p:row(s.topic,topics[s.topic][1],L("Passed").."  "..passed.."     "..L("Check this").."  "..issues..
        "     "..L("Inconclusive").."  "..unknown,"heading",nil,true)
    for _,check in ipairs(s.checks) do
        if check.info then
            p:row(check.key,topics[check.key][1].."   ·   "..labels[check.status],check.info,tones[check.status])
        end
    end
    p:button(L("Start over"),begin)
    p:button(L("View details"),function() s.phase="details"; show() end)
    p:button(L("Copy report"),function() s.phase="copy"; show() end)
    return p
end
local function copy(s)
    local p=page("copy",L("Copy report"),L("Report selected. Press Ctrl+C or Command+C to copy.").." "..privacy)
    p.report=s.report
    p:button(L("Back"),function() s.phase="results"; show() end)
    p:button(L("Select all"),show)
    p:button(L("Close"),close)
    return p
end
local pages={choose=choose,running=progress,results=results,details=progress,copy=copy}
show=function()
    return presenter:Show(pages[current.phase](current))
end

local function fit(f)
    f:SetScale(math.min(1,UIParent:GetWidth()/(f:GetWidth()+16),UIParent:GetHeight()/(f:GetHeight()+16)))
end
local function window()
    local name="ChocolateBarsDiagnostics"
    local f=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    f:Hide()
    f:SetSize(738,544)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f.contentInset,f.contentWidth,f.contentTop,f.contentBottom=22,694,68,18
    ui.surfaceFrame(f,"deep")
    ui.image(f,"StudioHead.blp",1,1,736,50,"BORDER")
    ui.rect(f,18,52,702,1,"line")
    local drag=CreateFrame("Frame",nil,f)
    drag:SetPoint("TOPLEFT")
    drag:SetSize(678,52)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart",function() if allowed(f) then f:StartMoving() end end)
    drag:SetScript("OnDragStop",function() f:StopMovingOrSizing() end)
    ui.image(drag,"AddonIcon.tga",18,9,34,34)
    ui.heading(drag,63,7,600,38,"ChocolateBars   /   "..L("Troubleshoot"))
    f:RegisterEvent("UI_SCALE_CHANGED")
    f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent",function(_,event)
        if not f:IsShown() then return end
        if event=="PLAYER_REGEN_DISABLED" then close()
        elseif allowed(f) then fit(f) end
    end)
    local elapsed=0
    f:SetScript("OnUpdate",function(_,dt)
        if not current then return end
        -- After the scan, poll for activity restrictions at most four times
        -- per second. Combat entry also has an immediate event above.
        elapsed=elapsed+dt
        if current.phase~="running" and f.palette==ui.palette and elapsed<.25 then return end
        elapsed=0
        if not allowed(f) then close()
        elseif current.phase=="running" then step()
        elseif f.palette~=ui.palette then show() end
    end)
    f:SetScript("OnHide",function()
        if current and current.phase=="running" then finish("early") end
        current=nil
        f:StopMovingOrSizing()
        f.box:ClearFocus()
    end)
    table.insert(UISpecialFrames,name)
    return f
end
local function scrollBar(f,scroll)
    local bar=CreateFrame("Slider",nil,f)
    bar:SetPoint("TOPLEFT",f.scroll,"TOPRIGHT",6,0)
    bar:SetWidth(14)
    bar:SetOrientation("VERTICAL")
    local track=ui.rect(bar,0,0,14,1,"surface")
    track:ClearAllPoints(); track:SetAllPoints()
    local thumb=ui.rect(bar,0,0,10,32,"accent")
    thumb:ClearAllPoints()
    bar:SetThumbTexture(thumb)
    bar:SetScript("OnValueChanged",function(_,value) if not bar.updating then scroll(value) end end)
    f.scrollBar=bar
end
presenter=lib.NewDiagnosticWizard({
    allowed=allowed,close=close,createWindow=window,fit=fit,scrollBar=scrollBar,
    createFrame=function(kind,name,parent,template)
        if template=="UIPanelButtonTemplate" then
            local button=ui.button(parent,0,0,220,30,"",nil,"quiet")
            button:ClearAllPoints()
            button.SetText=button.Label
            return button
        end
        return CreateFrame(kind,name,parent,template)
    end,
    syncScroll=function(f,value)
        local bar=f.scrollBar
        bar.updating=true
        bar:SetMinMaxValues(0,math.max(1,f.maximum))
        bar:SetValue(value)
        bar:SetShown(f.maximum>0)
        bar.updating=false
    end,
    theme=function()
        local p=ui.palette
        return {heading=p.accent,body=p.ink,muted=p.muted,success=p.secondary,warning=p.warningInk,error=p.error}
    end,
    present=function(f) f.palette=ui.palette end,
})
function H.openDiagnosticWizard()
    if not allowed(presenter.window) then
        DEFAULT_CHAT_FRAME:AddMessage(L("Run /chocolatebars diag outside combat and restricted activities."))
        return false
    end
    if current then return show() end
    return begin()
end
