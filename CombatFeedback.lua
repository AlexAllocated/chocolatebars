local _,H=...
local cast,reticle,autoRepeat,nextSpell,assistantSpell
local states={
    UNIT_SPELLCAST_START="Cast", UNIT_SPELLCAST_CHANNEL_START="Ch", UNIT_SPELLCAST_EMPOWER_START="Emp",
    UNIT_SPELLCAST_INTERRUPTED="X", UNIT_SPELLCAST_FAILED="X",
}
local castEvents={}
for _,name in ipairs({"START","STOP","CHANNEL_START","CHANNEL_STOP","EMPOWER_START","EMPOWER_STOP",
    "FAILED","INTERRUPTED","SUCCEEDED","RETICLE_TARGET","RETICLE_CLEAR"}) do castEvents["UNIT_SPELLCAST_"..name]=true end
H.castEvents=castEvents
local function matches(id,state,base)
    return state and id and (state.id==id or state.id==base)
end
function H.addCombatFeedback(b,legend)
    local function layer()
        local f=CreateFrame("Frame",nil,legend)
        f:SetAllPoints(b.icon); f:EnableMouse(false); f:SetAlpha(0)
        return f
    end
    b.proc=layer()
    local glow=b.proc:CreateTexture(nil,"ARTWORK")
    glow:SetPoint("TOPLEFT",-3,3); glow:SetPoint("BOTTOMRIGHT",3,-3)
    glow:SetTexture("Interface\\AddOns\\HandCaster\\Media\\CurrentSpellBorder")
    glow:SetVertexColor(1,.69,.17); glow:SetBlendMode("ADD")
    local spark=b.proc:CreateTexture(nil,"OVERLAY")
    spark:SetTexture("Interface\\Cooldown\\star4"); spark:SetSize(14,14); spark:SetPoint("TOPRIGHT",4,4)
    spark:SetVertexColor(1,.8,.3); spark:SetBlendMode("ADD")
    b.repeatFlash=layer()
    local flash=b.repeatFlash:CreateTexture(nil,"OVERLAY")
    flash:SetAllPoints(); flash:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    flash:SetVertexColor(1,.35,.16); flash:SetBlendMode("ADD")
    -- Animate only while a visible key has a repeating attack.
    if flash.CreateAnimationGroup then
        local group=flash:CreateAnimationGroup()
        for i=1,2 do
            local a=group:CreateAnimation("Alpha"); a:SetOrder(i); a:SetDuration(.4)
            a:SetFromAlpha(i==1 and .15 or .95); a:SetToAlpha(i==1 and .95 or .15)
        end
        group:SetLooping("REPEAT"); b.repeatPulse=group
    end
    b.assisted=legend:CreateTexture(nil,"OVERLAY")
    b.assisted:SetSize(13,13); b.assisted:SetPoint("TOPLEFT",b.icon,"TOPLEFT",-2,2)
    b.assisted:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    b.assisted:SetVertexColor(.4,1,.9); b.assisted:Hide()
    b.castBar=CreateFrame("StatusBar",nil,legend)
    b.castBar:SetPoint("BOTTOMLEFT",b.icon,"BOTTOMLEFT",0,1)
    b.castBar:SetPoint("BOTTOMRIGHT",b.icon,"BOTTOMRIGHT",0,1)
    b.castBar:SetHeight(3); b.castBar:EnableMouse(false)
    b.castBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8"); b.castBar:Hide()
    b.castLabel=legend:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    b.castLabel:SetPoint("CENTER",b.icon); b.castLabel:SetFont(STANDARD_TEXT_FONT,9,"OUTLINE")
end
function H.readAssisted()
    assistantSpell,nextSpell=nil,nil
    if C_AssistedCombat and C_AssistedCombat.GetActionSpell and C_AssistedCombat.GetNextCastSpell then
        local assistant=C_AssistedCombat.GetActionSpell()
        if H.public(assistant) and assistant then
            assistantSpell=assistant
            local id=C_AssistedCombat.GetNextCastSpell(false)
            if H.public(id) then nextSpell=id end
        end
    end
end
function H.assistedChanged()
    local old,nextID=assistantSpell,nextSpell
    H.readAssisted()
    return assistantSpell~=old or nextSpell~=nextID
end
function H.isAssistantSpell(id) return assistantSpell~=nil and assistantSpell==id end
function H.assistedDisplay(id)
    return id==assistantSpell and nextSpell or id
end
function H.combatFeedback(b)
    local id,base=b.displaySpellID or b.effectSpellID,b.assignedSpellID
    local overlay=false
    if id and C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed then
        overlay=C_SpellActivationOverlay.IsSpellOverlayed(id)
    elseif b.flyoutID and C_Flyout and C_SpellActivationOverlay then
        local info=C_Flyout.GetFlyoutInfo(b.flyoutID)
        for i=1,info and info.numSlots or 0 do
            local slot=C_Flyout.GetFlyoutSlotInfo(b.flyoutID,i)
            if slot and slot.isKnown then
                local value=C_SpellActivationOverlay.IsSpellOverlayed(slot.overrideSpellID or slot.spellID)
                if H.public(value) and value then overlay=true; break end
            end
        end
    end
    b.proc:SetAlphaFromBoolean(overlay)
    local repeatState=false
    if id and C_Spell.IsAutoAttackSpell and C_Spell.IsAutoAttackSpell(id) then repeatState=C_Spell.IsCurrentSpell(id)
    elseif id and C_Spell.IsAutoRepeatSpell and C_Spell.IsAutoRepeatSpell(id) then
        repeatState=autoRepeat
        if repeatState==nil then repeatState=C_Spell.IsCurrentSpell(id) end
    end
    b.repeatFlash:SetAlphaFromBoolean(repeatState)
    if b.repeatPulse then
        if not H.public(repeatState) or repeatState then
            if not b.repeatPulse:IsPlaying() then b.repeatPulse:Play() end
        else b.repeatPulse:Stop() end
    end
    b.assisted:SetShown(id~=nil and id==nextSpell and base~=assistantSpell and GetCVarBool("assistedCombatHighlight"))
    local mark=matches(id,cast,base) and cast.label or matches(id,reticle,base) and "+" or ""
    local running=matches(id,cast,base) and cast.hasDuration and b.castBar.SetTimerDuration
    if running and b.castTrack~=cast then
        local direction=Enum.StatusBarTimerDirection
        b.castBar:SetStatusBarColor(cast.label=="Emp" and 1 or .3,cast.label=="Emp" and .68 or .86,cast.label=="Emp" and .24 or 1)
        b.castBar:SetTimerDuration(cast.duration,Enum.StatusBarInterpolation.Immediate,
            cast.label=="Ch" and direction.RemainingTime or direction.ElapsedTime)
    end
    b.castTrack=running and cast or nil
    b.castBar:SetShown(not not running)
    b.castLabel:SetText(mark)
    if mark=="X" then b.castLabel:SetTextColor(1,.35,.28) else b.castLabel:SetTextColor(.85,1,1) end
end
function H.onCastEvent(event,unit,guid,id,complete)
    if not H.public(unit) or unit~="player" then return end
    if not H.public(guid) then guid=nil end
    if not H.public(id) or not id then
        if event=="UNIT_SPELLCAST_RETICLE_CLEAR" then reticle=nil
        elseif event:match("_STOP$") then cast=nil end
        H.refreshCombatFeedback()
        return
    end
    if event=="UNIT_SPELLCAST_RETICLE_TARGET" then reticle={id=id,guid=guid}
    elseif event=="UNIT_SPELLCAST_RETICLE_CLEAR" then
        if reticle and reticle.id==id then reticle=nil end
    else
        local label=states[event]
        if event=="UNIT_SPELLCAST_EMPOWER_STOP" and H.public(complete) and complete==false then label="X" end
        if label then
            local getDuration=(label=="Cast" and UnitCastingDuration) or (label=="Ch" and UnitChannelDuration)
                or (label=="Emp" and UnitEmpoweredChannelDuration)
            local duration
            if getDuration then duration=getDuration("player") end
            cast={id=id,guid=guid,label=label,duration=duration,hasDuration=not H.public(duration) or duration~=nil}
            if label=="X" then
                local interrupted=cast
                C_Timer.After(.4,function() if cast==interrupted then cast=nil; H.refreshCombatFeedback() end end)
            end
        elseif cast and cast.id==id and (not guid or not cast.guid or cast.guid==guid) and cast.label~="X" then
            if event~="UNIT_SPELLCAST_SUCCEEDED" or cast.label=="Cast" then cast=nil end
        end
        if reticle and reticle.id==id then reticle=nil end
    end
    H.refreshCombatFeedback()
end
function H.setRepeating(active) autoRepeat=active; H.refreshCombatFeedback() end

function H.updateLockout(b,id,actionSlot)
    local api=actionSlot and C_ActionBar or C_Spell
    local getInfo=actionSlot and api.GetActionLossOfControlCooldownInfo or api.GetSpellLossOfControlCooldownInfo
    local getDuration=actionSlot and api.GetActionLossOfControlCooldownDuration or api.GetSpellLossOfControlCooldownDuration
    local key=actionSlot or id
    local info=key and getInfo and getInfo(key)
    b.lockout:Clear()
    local replace=false
    if info then
        replace=info.shouldReplaceNormalCooldown
        if getDuration and b.lockout.SetCooldownFromDurationObject then
            local duration=getDuration(key)
            if duration then b.lockout:SetCooldownFromDurationObject(duration) end
        elseif H.public(info.startTime) and H.public(info.duration) then
            b.lockout:SetCooldown(info.startTime,info.duration,info.modRate)
        end
        b.lockout:SetAlphaFromBoolean(info.isActive)
    else b.lockout:SetAlpha(0) end
    b.cd:SetAlphaFromBoolean(replace,0,1)
    b.recharge:SetAlphaFromBoolean(replace,0,1)
end

function H.updateUsability(b)
    local id,item=b.displaySpellID,b.displayItemID
    local usable,low,range
    if b.nativeSlot and C_ActionBar.IsUsableAction then
        usable,low=C_ActionBar.IsUsableAction(b.nativeSlot)
        if C_ActionBar.IsActionInRange then range=C_ActionBar.IsActionInRange(b.nativeSlot,"target") end
    elseif item then
        usable,low=C_Item.IsUsableItem(item)
        if b.toyID and C_ToyBox and C_ToyBox.IsToyUsable then usable=C_ToyBox.IsToyUsable(item) end
        -- WoW can block direct item range queries from addon code. The on-use
        -- spell supplies range feedback when the client can resolve it.
        if b.effectSpellID then range=C_Spell.IsSpellInRange(b.effectSpellID,"target") end
    elseif id then
        usable,low=C_Spell.IsSpellUsable(id)
        range=C_Spell.IsSpellInRange(id,"target")
    else return end
    local far=H.public(range) and range==false
    local missing=H.public(usable) and usable==false
    local resource=H.public(low) and low==true
    b.icon:SetDesaturated(missing and not resource and not far)
    if far then b.icon:SetVertexColor(1,.42,.38)
    elseif resource then b.icon:SetVertexColor(.42,.58,1)
    elseif missing then b.icon:SetVertexColor(.55,.55,.55)
    else b.icon:SetVertexColor(1,1,1) end
    -- Secret range and resource flags may pass directly into a native widget.
    -- Each mask has a separate draw order, so range retains highest priority.
    if H.public(low) then b.lowMask:SetAlpha(0) else b.lowMask:SetAlphaFromBoolean(low,.35,0) end
    if H.public(usable) then b.unusableMask:SetAlpha(0) else b.unusableMask:SetAlphaFromBoolean(usable,0,.55) end
    if H.public(range) then b.farMask:SetAlpha(0)
    else b.farMask:SetAlphaFromBoolean(range,0,.35) end
end
