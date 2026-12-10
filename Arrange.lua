local _,H=...
local targets={}
local drag,preview

-- Only HandCaster targets participate. Releasing over another window or the
-- world cancels the drag, even if there's a HandCaster key behind it.
function H.registerDragTarget(frame,tile)
    targets[frame]=tile
end
local function followCursor()
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    preview:ClearAllPoints()
    preview:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale+9,y/scale-9)
end
function H.isDraggingAbility()
    return drag~=nil
end
function H.cancelAbilityDrag()
    drag=nil
    if preview then preview:Hide() end
end
function H.startAbilityDrag(tile)
    if InCombatLockdown() or GetCursorInfo() or not tile.displayAction then return end
    GameTooltip:Hide()
    drag={layout=H.db.layout,id=tile.key.id,layer=tile.displayLayer,action=tile.displayAction}
    if not preview then
        preview=CreateFrame("Frame",nil,UIParent)
        preview:SetFrameStrata("TOOLTIP"); preview:SetSize(30,30); preview:EnableMouse(false)
        preview.icon=preview:CreateTexture(nil,"ARTWORK"); preview.icon:SetAllPoints()
        preview.icon:SetTexCoord(.07,.93,.07,.93)
        preview:SetScript("OnUpdate",followCursor)
    end
    preview.icon:SetTexture(H.actionIcon(drag.action)); followCursor(); preview:Show()
end
function H.dropAbilityOn(tile,releaseLayer)
    if not drag then return false end
    local from=drag
    H.cancelAbilityDrag()
    if not tile or not tile:IsVisible() or H.db.layout~=from.layout or InCombatLockdown() or GetCursorInfo() then return true end
    local layout,inputs,records=H.current()
    local source=records[from.id]
    if not source or source[from.layer]~=from.action then return true end
    local layer=tile.fixedLayer or releaseLayer or H.layerNow()
    if from.id==tile.key.id and from.layer==layer then return true end
    local ok,why=H.canAssign(layout,inputs,records,from.id,from.layer)
    if ok then ok,why=H.transfer(from.id,from.layer,tile.key.id,layer,"swap") end
    if ok then
        local applied,err=H.apply()
        local swapped=H.record(from.id)[from.layer]~=nil
        local verb=swapped and "Swapped" or "Moved"
        local function cell(id,n) return H.layers[n].name.." "..layout.byID[id].label end
        why=applied and (verb.." "..cell(from.id,from.layer)..(swapped and " with " or " to ")..cell(tile.key.id,layer)..".") or tostring(err)
        ok=applied
        H.refreshEditor()
    end
    H.feedback(why,ok)
    return true
end
function H.finishAbilityDrag()
    if not drag then return end
    local released,layer=drag,H.layerNow()
    -- Let the client release mouse capture and deliver OnReceiveDrag first.
    C_Timer.After(0,function()
        if drag==released then H.dropAbilityOn(targets[GetMouseFoci()[1]],layer) end
    end)
end

function H.setArranging(enabled)
    if enabled and (InCombatLockdown() or not H.db.enabled or H.editMode.active) then
        H.feedback("Arrange abilities outside combat and Edit Mode.",false); return
    end
    H.cancelAbilityDrag()
    H.arranging=enabled
    H.refreshDropTargets(true)
    H.updateArrangeButtons()
    if enabled then H.feedback("Drag abilities between keys. Click the checkmark to finish.",true) end
end
