local _,H=...
local L=H.L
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
local markInks={"queueInk","procInk","procInk","procInk","hudMuted","resourceInk","warningInk","warningInk"}
function H.addCombatFeedback(b,legend)
    local slot=b.artSlot
    -- Rim art encodes the outer bevel and its downstroke in whole-key coordinates.
    local function layer()
        local f=CreateFrame("Frame",nil,legend)
        f:SetAllPoints(slot); f:EnableMouse(false); f:SetAlpha(0)
        return f
    end
    local function rim(parent,role)
        local t=parent:CreateTexture(nil,"ARTWORK")
        t:SetAllPoints(slot)
        H.ui.paint(t,"SetVertexColor",role)
        return t
    end
    b.feedbackMarks={}
    local function mark(parent,cell,anchor,x,y,order)
        local t=parent:CreateTexture(nil,"OVERLAY",nil,order or 0)
        t:SetTexture(H.ui.media.."CombatMarks")
        t:SetTexCoord(cell/8,(cell+1)/8,0,1)
        H.ui.paint(t,"SetVertexColor",markInks[cell+1])
        t:SetPoint(anchor,slot,anchor,x,y)
        b.feedbackMarks[#b.feedbackMarks+1]=t
        return t
    end
    b.resourceFlash=rim(legend,"resourceInk")
    b.resourceFlash:Hide()
    b.outfitLock=mark(legend,7,"TOPLEFT",1,-1)
    b.outfitLock:Hide()
    b.autoMark=legend:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    b.autoMark:SetPoint("TOPLEFT",slot,"TOPLEFT",1,-1)
    b.autoMark:SetText("A")
    b.autoMark:Hide()
    b.currentSpellBorder=rim(legend,"queueInk")
    b.currentSpellBorder:SetAlpha(0)
    -- Share the top-left corner with the transient proc mark, behind it.
    b.quality=legend:CreateTexture(nil,"ARTWORK")
    b.quality:SetPoint("TOPLEFT",slot,"TOPLEFT",1,-1)
    b.quality:Hide()
    -- Share the item quality position. Party Sync and proc cues sit above
    -- both the seal and digit, including when the proc state is secret.
    b.rankMark=legend:CreateTexture(nil,"ARTWORK")
    b.rankMark:SetTexture(H.ui.media.."RankMarks")
    b.rankMark:SetPoint("TOPLEFT",slot,"TOPLEFT",-1,1)
    b.rankMark:Hide()
    b.proc=layer()
    local procRim=rim(b.proc,"procInk")
    mark(b.proc,1,"TOPLEFT",1,-1)
    b.activeGlow=layer()
    local activeRim=rim(b.activeGlow,"queueInk")
    mark(b.activeGlow,0,"BOTTOMLEFT",1,1)
    b.repeatFlash=layer()
    local flash=rim(b.repeatFlash,"procInk")
    b.keyRims={b.currentSpellBorder,procRim,flash,activeRim,b.rim}
    mark(b.repeatFlash,2,"LEFT",0,0)
    if flash.CreateAnimationGroup then
        local group=flash:CreateAnimationGroup()
        for i=1,2 do
            local a=group:CreateAnimation("Alpha"); a:SetOrder(i); a:SetDuration(.4)
            a:SetFromAlpha(i==1 and .5 or 1); a:SetToAlpha(i==1 and 1 or .5)
        end
        group:SetLooping("REPEAT"); b.repeatPulse=group
    end
    b.assisted=mark(legend,3,"RIGHT",0,0); b.assisted:Hide()
    -- On a key with several restrictions, put the most specific mark on top.
    -- Solid-backed marks also work over spell art of the same hue.
    b.unusableMark=mark(legend,4,"BOTTOM",0,0,1)
    b.lowMark=mark(legend,5,"BOTTOM",0,0,2)
    b.farMark=mark(legend,6,"BOTTOM",0,0,3)
    b.lockoutMark=mark(legend,7,"BOTTOM",0,0,4)
    for _,t in ipairs({b.unusableMark,b.lowMark,b.farMark,b.lockoutMark}) do t:SetAlpha(0) end
    b.castBar=CreateFrame("StatusBar",nil,legend)
    b.castBar:SetPoint("BOTTOMLEFT",b.icon,"BOTTOMLEFT",0,1)
    b.castBar:SetPoint("BOTTOMRIGHT",b.icon,"BOTTOMRIGHT",0,1)
    b.castBar:SetHeight(4); b.castBar:EnableMouse(false)
    b.castBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8"); b.castBar:Hide()
    local track=b.castBar:CreateTexture(nil,"BACKGROUND")
    track:SetAllPoints(); H.ui.paint(track,"SetColorTexture","castGround")
    b.castLabel=legend:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    b.castLabel:SetPoint("CENTER",b.icon); b.castLabel:SetFont(STANDARD_TEXT_FONT,10,"OUTLINE")
    b.castPlate=legend:CreateTexture(nil,"ARTWORK")
    b.castPlate:SetPoint("TOPLEFT",b.castLabel,"TOPLEFT",-2,1)
    b.castPlate:SetPoint("BOTTOMRIGHT",b.castLabel,"BOTTOMRIGHT",2,-1)
    H.ui.paint(b.castPlate,"SetColorTexture","castGround"); b.castPlate:Hide()
end
local restrictions={
    {"lockoutMark",L("Locked out by loss of control (padlock)")},
    {"farMark",L("Target out of range (!)")},
    {"lowMark",L("Not enough resources (drop)")},
    {"unusableMark",L("Unavailable (slash)")},
}
local castStatus={[L("Cast")]=L("Casting"),[L("Ch")]=L("Channeling"),[L("Emp")]=L("Empowering"),["+"]=L("Choose a ground target (+)")}

local function lit(region)
    local alpha=region:GetAlpha()
    if H.public(alpha) then return alpha>0 end
end

local function cooling(region)
    if not region.GetCooldownTimes or not lit(region) then return false end
    local start,duration=region:GetCooldownTimes()
    return H.public(start) and H.public(duration) and start and duration and duration>0
        and start+duration>GetTime()*1000
end

-- Both the indicator and inline spell labels use the same 8x8 atlas.
function H.rankBadge(rank,highest)
    return rank.level-1+(highest and 32 or 0),highest and "rankMaxInk" or "rankInk"
end

local function rankStatus(b,a)
    local menu=a and a.kind=="spell" and H.spellRankMenu(a.id) or nil
    local index=menu and menu.ids[a.id]
    if menu==b.rankMenu and index==b.rankIndex then return end
    b.rankMenu,b.rankIndex=menu,index
    if index then
        local cell,role=H.rankBadge(menu[index],index==1)
        b.rankMark:SetTexCoord((cell%8)/8,(cell%8+1)/8,math.floor(cell/8)/8,(math.floor(cell/8)+1)/8)
        H.ui.paint(b.rankMark,"SetVertexColor",role)
    end
    b.rankMark:SetShown(index~=nil and H.db.showRankBadges)
end

function H.paintActionStatus(b,a)
    rankStatus(b,a)
    local slot=b.nativeSlot
    local outfit=a and a.kind=="outfit" and a.id
    if slot then
        local kind,id=GetActionInfo(slot)
        if H.public(kind) and H.public(id) and kind=="outfit" then outfit=id end
        if C_ActionBar.IsEquippedGearOutfitAction then
            local clear=C_ActionBar.IsEquippedGearOutfitAction(slot)
            if H.public(clear) and clear then outfit=0 end
        end
        if C_ActionBar.IsAutoCastPetAction and C_ActionBar.IsEnabledAutoCastPetAction then
            local allowed=C_ActionBar.IsAutoCastPetAction(slot)
            if H.public(allowed) and allowed then
                local enabled=C_ActionBar.IsEnabledAutoCastPetAction(slot)
                if H.public(enabled) then b.petAuto=enabled end
            end
        end
    end
    local api=C_TransmogOutfitInfo
    local locked
    if C_LevelLink then
        if slot and C_LevelLink.IsActionLocked then locked=C_LevelLink.IsActionLocked(slot)
        elseif b.displaySpellID and C_LevelLink.IsSpellLocked then locked=C_LevelLink.IsSpellLocked(b.displaySpellID) end
    end
    b.levelLocked=H.public(locked) and locked
    if outfit and api then
        local locked
        if outfit==0 and api.IsEquippedGearOutfitLocked then locked=api.IsEquippedGearOutfitLocked()
        elseif outfit~=0 and api.IsLockedOutfit then locked=api.IsLockedOutfit(outfit) end
        b.outfitLocked=H.public(locked) and locked
    end
    b.outfitLock:SetShown(not not (b.outfitLocked or b.levelLocked))
    local game=GameRulesUtil
    if game and game.GetActionButtonTypeOverlayStrategy and game.ActionButtonTypeOverlayStrategy
        and SpellTypeIconOverlayMixin and SpellTypeIconOverlayMixin.UpdateForSpellID and b.displaySpellID
        and game.GetActionButtonTypeOverlayStrategy()~=game.ActionButtonTypeOverlayStrategy.None then
        if not b.typeOverlay then
            b.typeOverlay=CreateFrame("Frame",nil,b,"SpellTypeIconOverlayTemplate")
            b.typeOverlay:Attach(b)
        end
        b.typeOverlay:UpdateForSpellID(b.displaySpellID)
    elseif b.typeOverlay then b.typeOverlay:Hide() end
    b.autoMark:SetShown(b.petAuto~=nil)
    if b.petAuto~=nil then H.ui.paint(b.autoMark,"SetTextColor",b.petAuto and "queueInk" or "hudMuted") end
end

-- Read the same marks that are painted on the hovered key. Retail can keep
-- a region's alpha or cooldown secret even while the player can see it.
function H.keyIndicatorText(b)
    if not b.displayAction then return b.depressed and L("Key held down") or nil end
    local lines={}
    if b.rankMenu then
        if b.displayAction.pinnedRank then lines[#lines+1]=L("Pinned rank")
        elseif b.rankMenu[1].id==b.displayAction.id then lines[#lines+1]=L("Highest learned rank") end
        if b.widget and not H.arranging then
            lines[#lines+1]=L("Right-click to choose a rank")
            if not InCombatLockdown() then lines[#lines+1]=L("Scroll to change rank. Scroll to the top to unpin") end
        end
    end
    if b.levelLocked then lines[#lines+1]=L("Locked by Party Sync") end
    if b.outfitLocked then lines[#lines+1]=L("Outfit locked") end
    if b.petAuto~=nil then
        lines[#lines+1]=b.petAuto and L("Autocast on") or L("Autocast off")
        if not H.arranging and type(b.petActionID)=="number" then lines[#lines+1]=L("Middle-click to toggle autocast") end
    end
    for _,entry in ipairs(restrictions) do
        local active=lit(b[entry[1]])
        if active==nil then break end
        if active then lines[#lines+1]=entry[1]=="unusableMark" and b.petError or entry[2]; break end
    end
    local casting=b.castLabel:GetText() or ""
    if casting=="X" and cast then lines[#lines+1]=cast.failure
    elseif castStatus[casting] then lines[#lines+1]=castStatus[casting] end
    local repeating,toggled=lit(b.repeatFlash),lit(b.activeGlow)
    if repeating then lines[#lines+1]=L("Repeating attack (double arrows)") end
    if toggled then lines[#lines+1]=b.displayItemID and EQUIPPED or L("Toggled on (check)") end
    if repeating==false and toggled==false and casting=="" and lit(b.currentSpellBorder) then
        lines[#lines+1]=b.displaySpellID and L("Queued for next swing (outline)") or L("Current action (outline)")
    end
    if lit(b.proc) then lines[#lines+1]=L("Proc available (star)") end
    if b.assisted:IsShown() then lines[#lines+1]=L("Suggested by Assisted Combat") end
    if cooling(b.cd) then lines[#lines+1]=L("On cooldown") end
    if cooling(b.recharge) then lines[#lines+1]=L("Charge recharging") end
    local count=b.count:GetText()
    local uses=H.public(count) and tonumber(count)
    if uses then
        if uses==0 then lines[#lines+1]=L("No uses remaining (0)")
        else lines[#lines+1]=(uses==1 and H.F("{1} use available",uses) or H.F("{1} uses available",uses)) end
    end
    if b.depressed then lines[#lines+1]=L("Key held down") end
    if #lines>0 then return table.concat(lines,".  ") end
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
    if b.nativeSlot and C_ActionBar.IsAutoRepeatAction and C_ActionBar.IsAttackAction and C_ActionBar.IsCurrentAction then
        repeatState=C_ActionBar.IsAutoRepeatAction(b.nativeSlot)
        if H.public(repeatState) and not repeatState then
            local attack=C_ActionBar.IsAttackAction(b.nativeSlot)
            if H.public(attack) and attack then repeatState=C_ActionBar.IsCurrentAction(b.nativeSlot) end
        end
    elseif id and C_Spell.IsAutoAttackSpell and C_Spell.IsAutoAttackSpell(id) then repeatState=C_Spell.IsCurrentSpell(id)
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
        H.ui.paint(b.castBar,"SetStatusBarColor",cast.label=="Emp" and "procInk" or "queueInk")
        b.castBar:SetTimerDuration(cast.duration,Enum.StatusBarInterpolation.Immediate,
            cast.label=="Ch" and direction.RemainingTime or direction.ElapsedTime)
    end
    b.castTrack=running and cast or nil
    b.castBar:SetShown(not not running)
    b.castLabel:SetText(L(mark))
    b.castPlate:SetShown(mark~="")
    H.ui.paint(b.castLabel,"SetTextColor",mark=="X" and "warningInk" or mark=="+" and "procInk" or "hudInk")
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
                cast.failure=event=="UNIT_SPELLCAST_FAILED" and L("Cast failed (X)")
                    or event=="UNIT_SPELLCAST_EMPOWER_STOP" and L("Cast canceled (X)") or L("Cast interrupted (X)")
                local interrupted=cast
                H.defer("Spells","cast",.4,function() if cast==interrupted then cast=nil; H.refreshCombatFeedback() end end)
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
        b.lockoutMark:SetAlphaFromBoolean(info.isActive)
    else
        b.lockout:SetAlpha(0); b.lockoutMark:SetAlpha(0)
    end
    b.cd:SetAlphaFromBoolean(replace,0,1)
    b.recharge:SetAlphaFromBoolean(replace,0,1)
end

function H.flashMissingResource(b)
    if H.arranging or not b.displayAction or not b.resourceFlash or not C_GameRules or not Enum.GameRule then return end
    local rule=Enum.GameRule.FlashActionButtonOnInsufficientResource
    if not rule or not C_GameRules.IsGameRuleActive(rule) then return end
    local missing
    if b.nativeSlot and IsActionLackingRequirements then missing=IsActionLackingRequirements(b.nativeSlot)
    elseif b.displaySpellID then missing=select(2,C_Spell.IsSpellUsable(b.displaySpellID)) end
    if not H.public(missing) or not missing or b.resourceFlash:IsShown() then return end
    b.resourceFlash:Show()
    H.defer("Spells",b,.5,function() b.resourceFlash:Hide() end)
end
function H.updateUsability(b)
    local id,item=b.displaySpellID,b.displayItemID
    local usable,low,range
    if b.petActionID then usable,low,range=H.petUsability(b.petActionID)
    elseif b.nativeSlot and C_ActionBar.IsUsableAction then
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
    local far=b.combatFar or (H.public(range) and range==false)
    local missing=b.levelLocked or (H.public(usable) and usable==false)
    local resource=H.public(low) and low==true
    b.icon:SetDesaturated(missing and not resource and not far)
    H.ui.paint(b.icon,"SetVertexColor",far and "farTint" or resource and "lowTint" or missing and "unusableTint" or "white")
    -- Secret range and resource flags may pass directly into a native widget.
    -- Each mask has a separate draw order, so range retains highest priority.
    if H.public(low) then
        b.lowMark:SetAlpha(resource and 1 or 0); b.lowMask:SetAlpha(0)
    else
        b.lowMark:SetAlphaFromBoolean(low); b.lowMask:SetAlphaFromBoolean(low,.35,0)
    end
    if H.public(usable) then
        b.unusableMark:SetAlpha(missing and 1 or 0); b.unusableMask:SetAlpha(0)
    else
        b.unusableMark:SetAlphaFromBoolean(usable,0,1); b.unusableMask:SetAlphaFromBoolean(usable,0,.55)
    end
    if b.combatFar or H.public(range) then
        b.farMark:SetAlpha(far and 1 or 0); b.farMask:SetAlpha(0)
    else
        b.farMark:SetAlphaFromBoolean(range,0,1); b.farMask:SetAlphaFromBoolean(range,0,.35)
    end
end
