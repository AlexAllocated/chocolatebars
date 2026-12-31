local _,H=...
local L=H.L
local E,ui=H.editor,H.ui
local pageSize=6
local lower=strlower or string.lower

-- Popups are scoped to the selection they describe, even when the
-- character changes form, loadout or Edit Mode profile behind them.
function H.mappingSelection()
    local layout,inputs,records=H.current()
    local k=layout.byID[E.id]
    local stance=H.editorStance()
    local layer=H.fixedInput(k) and (layout.mouse and L("All layers") or L("Thumb (all layers)")) or H.layerName(E.layer,stance)
    return {id=E.id,layer=E.layer,stance=stance,layout=H.db.layout,records=records,tab=E.tab,
        profile=H.editProfiles.group(),input=inputs[E.id],label=ui.controlName(k,layout.family).." / "..layer}
end

local function current(target)
    local layout,inputs,records=H.current()
    return target and E.tab==target.tab and target.layout==H.db.layout and target.records==records
        and target.id==E.id and layout.byID[E.id] and target.input==inputs[E.id]
        and target.layer==E.layer and target.stance==H.editorStance() and target.profile==H.editProfiles.group()
end

local function dismissReview()
    if E.review then E.review:Hide() end
end

function H.checkMappingDialogs()
    if E.review and E.review:IsShown() and not current(E.review.target) then dismissReview() end
    if E.picker and E.picker:IsShown() and not current(E.mappingTarget) then E.picker:Hide() end
    if E.capture and E.capture:IsShown() and not current(E.capture.target) then H.cancelCapture() end
end

local function buildReview()
    local f=CreateFrame("Frame",nil,E.body); E.review=f
    f:SetAllPoints(); f:SetFrameLevel(E.body:GetFrameLevel()+65); f:EnableMouse(true)
    ui.rect(f,0,0,E.body:GetWidth(),E.body:GetHeight(),"scrim")
    local card=ui.dialog(f,466,226)
    f.title=ui.heading(card,18,5,430,36,"")
    f.context=ui.text(card,18,54,430,24,13,"accent")
    f.message=ui.text(card,18,80,430,84,13,"ink")
    f.message:SetWordWrap(true)
    f.cancel=ui.button(card,18,175,158,34,L("Cancel"),dismissReview,"quiet",L("Keep the current mapping."))
    f.accept=ui.button(card,184,175,264,34,"",function()
        local apply,target=f.apply,f.target
        dismissReview()
        if apply and not InCombatLockdown() and current(target) then apply() end
    end,"primary",function() return f.message:GetText() end)
    f:SetScript("OnHide",function()
        f.apply,f.target=nil,nil
        if E.picker and E.picker:IsVisible() then E.search:SetFocus() end
    end)
    f:SetScript("OnKeyDown",function(self,key)
        if InCombatLockdown() then return end
        self:SetPropagateKeyboardInput(key~="ESCAPE")
        if key=="ESCAPE" then dismissReview() end
    end)
    f:EnableKeyboard(true)
end

function H.confirmMapping(title,context,message,accept,apply)
    if InCombatLockdown() then H.feedback(L("Choose a mapping after combat."),false); return end
    if not E.review then buildReview() end
    if E.picker and E.picker:IsVisible() then E.search:ClearFocus() end
    local f=E.review
    f.target,f.apply=H.mappingSelection(),apply
    f.title:SetText(title); ui.fitLine(f.title,18,true)
    f.context:SetText(context); ui.fitLine(f.context,13)
    f.message:SetText(message)
    f.accept:Label(accept)
    f:Show()
end

local function bagItems()
    local rows,seen={},{}
    local last=NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS
    for bag=0,last do
        for slot=1,C_Container.GetContainerNumSlots(bag) do
            local info=C_Container.GetContainerItemInfo(bag,slot)
            if info and info.itemID then
                local row=seen[info.itemID]
                if not row then
                    local name=C_Item.GetItemNameByID(info.itemID)
                    if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(info.itemID) end
                    row={id=info.itemID,name=name or (H.F("Item {1}",info.itemID)),icon=info.iconFileID,quantity=0}
                    seen[info.itemID]=row; rows[#rows+1]=row
                end
                row.quantity=row.quantity+(info.stackCount or 1)
            end
        end
    end
    for _,row in ipairs(rows) do row.detail=H.F("{1} in bags",row.quantity) end
    return rows
end

local function bindingCategoryName(category)
    if type(category)~="string" then return nil end
    -- A literal addon category may share its name with a frame or namespace.
    local localized=_G[category]
    return type(localized)=="string" and localized or category
end

local function keyBindings()
    local rows={}
    for i=1,GetNumBindings() do
        local command,category,first,second=GetBinding(i)
        if command and command~="" then
            local custom=C_KeyBindings.GetCustomBindingType(i)
            local keys=first and (second and first.." / "..second or first) or second or ""
            rows[#rows+1]={id=command,name=GetBindingName(command),group=bindingCategoryName(category),
                detail=custom and L("Use WoW Keybindings") or keys~="" and keys or L("Unbound"),disabled=custom~=nil}
        end
    end
    return rows
end

local types={
    {id="spell",name=L("Spells"),search=L("Search learned spells"),empty=L("No learned spells"),load=H.learnedSpells},
    {id="macro",name=L("Macros"),search=L("Search macros"),empty=L("No macros"),load=H.availableMacros},
    {id="item",name=L("Bag Items"),search=L("Search items in your bags"),empty=L("No items in your bags"),load=bagItems},
    {id="binding",name=L("Key Bindings"),search=L("Search WoW commands, categories or shortcuts"),empty=L("No key bindings"),load=keyBindings},
    {id="collection",name=L("Collections"),search=L("Search collections"),empty=L("No available collections"),load=H.collectionRows},
}

local categoryHelp={
    spell=L("Browse active spells learned by this character. Select a spell for this key, layer and stance."),
    macro=L("Macros with the same name can be used if they are on different tabs in WoW. Rename duplicates on the same tab."),
    item=L("Browse items currently in your backpack and equipped bags. Assign an item here to use it from the chosen key while you have it in your inventory."),
    binding=L("Assign a command on this device. WoW keeps both saved shortcuts."),
    collection=L("Choose combat pet abilities, companions, outfits, mounts, toys, equipment sets or flyouts. Toys follow your Toy Box filters."),
}
local resultHelp={
    spell=L("Cast this learned spell"),macro=L("Run this macro by its saved name"),item=L("Use this bag item"),
    toy=L("Use this collected toy"),mount=L("Summon this mount"),equipmentset=L("Equip this saved gear set"),
    battlepet=L("Summon this companion"),outfit=L("Toggle this outfit"),
    flyout=L("Open this flyout and choose one of its learned spells"),
}
local function optionHelp(button)
    local row=button.option
    if not row then return end
    if row.reason then return row.reason end
    if row.disabled then
        if E.mappingType.id=="macro" then return L("Multiple macros have this name. Rename one in the WoW macro editor so ChocolateBars can run the one you choose.") end
        return L("This is a custom binding. Assign its shortcut directly in WoW Keybindings.")
    end
    if E.inputError then return E.pickerHint:GetText() end
    if E.mappingType.id=="binding" then
        return H.F("Use {1} on this device. {2}",row.name,E.mappingTarget.label)
    end
    return H.F("{1} from {2}. Your WoW shortcut stays saved.",resultHelp[row.kind or E.mappingType.id] or row.name, E.mappingTarget.label)
end

local function update()
    local query=lower(E.search:GetText() or "")
    local list={}
    for _,row in ipairs(E.catalog) do
        local text=lower(table.concat({row.name,row.detail or "",row.group or "",tostring(row.id)}," "))
        if query=="" or text:find(query,1,true) then list[#list+1]=row end
    end
    local pages=math.max(1,math.ceil(#list/pageSize))
    E.mappingPage=math.min(E.mappingPage,pages)
    for i,b in ipairs(E.mappingRows) do
        local row=list[(E.mappingPage-1)*pageSize+i]
        b.option=row; b:SetShown(row~=nil)
        if row then
            if E.mappingType.id=="binding" then H.showBindingIcon(b.icon,row.id,"secondary")
            else ui.paint(b.icon,"SetVertexColor","white"); b.icon:SetTexture(row.icon or 134400); b.icon:SetTexCoord(.07,.93,.07,.93) end
            local wheel=E.mappingType.id=="binding" and H.moves[row.id]
                and H.continuousWheel(E.bindingInput,row.id,E.mappingTarget.id)
            row.reason=wheel and L("Held movement needs a key or button with a release event.") or nil
            b.name:SetText(row.name); b.detail:SetText(wheel and L("Needs a key or button") or row.detail)
            ui.fitLine(b.detail,12)
            b:SetEnabled(not row.disabled and not row.reason and not E.inputError)
        end
    end
    E.previous:SetEnabled(E.mappingPage>1); E.next:SetEnabled(E.mappingPage<pages)
    local noResults=query~="" and L("No matches. Try another search.") or E.mappingType.empty.."."
    E.pageText:SetText(#list==0 and noResults or (L("%d results   /   %d of %d")):format(#list,E.mappingPage,pages))
    ui.refreshHelp()
end

local function reload()
    E.catalog=E.mappingType.load()
    table.sort(E.catalog,function(a,b)
        if a.name~=b.name then return a.name<b.name end
        if a.kind~=b.kind then return (a.kind or "")<(b.kind or "") end
        if type(a.id)~=type(b.id) then return type(a.id)<type(b.id) end
        if a.id~=b.id then return a.id>b.id end
        return (a.group or "")<(b.group or "")
    end)
    update()
end

local function selectType(t,query)
    E.mappingType=t; E.mappingPage=1
    for i,tab in ipairs(E.mappingTabs) do tab:Tone(types[i]==t) end
    E.bindingInput,E.inputError=nil,nil
    local target=E.mappingTarget
    local hint=""
    if t.id=="binding" then
        E.bindingInput,E.inputError=H.nativeMappingInput(target.id,target.layer,target.movement and target.movement.id)
        hint=E.inputError or L("Assign a command on this device. WoW keeps both saved shortcuts.")
    elseif t.id=="collection" then hint=L("Pets, outfits, mounts, toys, sets and flyouts")
    elseif t.id=="macro" then hint=L("Account and character macros")
    elseif t.id=="item" then hint=L("Items in your backpack and equipped bags")
    else hint=L("Active spells learned by this character") end
    local layout,configured,records=H.current()
    local inputs=H.effectiveInputs(layout,configured,records)
    local canCapture=E.inputError and not inputs[target.id] and (layout.mouse or layout.family=="keyboard")
    E.bindInput:SetShown(not not canCapture)
    if canCapture and (layout.mouse or inputs[target.id]==false) then
        hint=L("Shortcuts need a physical input. Choose Bind input.")
    elseif target.movement and not E.inputError then
        hint=H.F("You’ll confirm before replacing {1}.",H.moves[target.movement.id][2])
    end
    E.pickerHint:SetWidth(canCapture and 421 or 544)
    E.pickerHint:SetText(hint)
    ui.paint(E.pickerHint,"SetTextColor",(E.inputError or target.movement) and "accent" or "muted")
    E.pickerHint:SetWordWrap(true)
    E.placeholder:SetText(t.search)
    E.catalog={}; E.search:SetText(query or ""); E.placeholder:SetShown(not query or query=="")
    reload(); E.search:SetFocus()
end

local function assign(row,confirmed)
    if not row or row.disabled or row.reason or E.inputError or not E.picker:IsVisible()
        or (E.review and E.review:IsShown()) then return end
    if InCombatLockdown() or not current(E.mappingTarget) then E.picker:Hide(); return end
    local target,t=E.mappingTarget,E.mappingType
    if target.movement and not confirmed then
        local name=H.moves[target.movement.id][2]
        H.confirmMapping(L("Replace movement?"),target.label.."  /  "..E.scope.caption:GetText(),
            H.F("Replace {1} with {2} on this device? WoW keeps your saved shortcuts. To undo, choose Restore inherited binding.",name,row.name),
            L("Replace"),function()
                if E.mappingTarget==target and E.mappingType==t then assign(row,true) end
            end)
        return
    end
    local ok,why
    if t.id=="binding" and not target.movement then
        ok,why=H.assignNative(target.id,target.layer,row.id,target.stance)
    elseif t.id=="collection" and not H.collectionAction(row.kind,row.id) then
        why=L("This action cannot be mapped to a ChocolateBars key.")
    elseif t.id=="macro" and not H.macro(row.id,row.scope) then why=L("This macro was renamed, removed or has a duplicate name.")
    else
        if t.id=="item" then
            local carried=false
            for _,item in ipairs(bagItems()) do if item.id==row.id then carried=true; break end end
            if not carried then why=L("This item is no longer in your bags.") end
        end
        if not why then
            local action={kind=row.kind or t.id,id=row.id,scope=row.scope}
            if target.movement then ok,why=H.replaceKeyboardMovement(target.id,target.movement,action)
            else ok,why=H.placeAbility(target.id,target.layer,action,target.stance) end
        end
    end
    if ok then
        E.picker:Hide()
        E.notice=why
        H.refreshEditor()
    else
        reload(); E.pickerHint:SetText(why or L("Could not save the mapping."))
        ui.paint(E.pickerHint,"SetTextColor","error")
    end
end

local function build()
    local f=CreateFrame("Frame",nil,E.body); E.picker=f
    f:SetAllPoints(); f:SetFrameLevel(E.body:GetFrameLevel()+48); f:EnableMouse(true)
    ui.rect(f,0,0,E.body:GetWidth(),E.body:GetHeight(),"scrim")
    local card=ui.dialog(f,576,460)
    ui.heading(card,16,6,200,35,L("Choose Mapping"))
    E.pickerTitle=ui.text(card,219,7,243,33,14,"ink","","RIGHT")
    ui.button(card,474,9,86,28,L("Close"),function() f:Hide() end,"quiet",L("Return to the selected control. Browsing and searching leave its current assignment in place until you choose a result."))
    E.mappingTabs={}
    for i,t in ipairs(types) do
        E.mappingTabs[i]=ui.button(card,16+(i-1)*110,52,106,30,t.name,function() selectType(t) end,"tab",categoryHelp[t.id])
    end
    E.pickerHint=ui.text(card,16,82,544,29,12,"muted")
    E.bindInput=ui.button(card,448,84,112,24,L("Bind input"),function()
        local query=E.search:GetText()
        H.captureForMapping(function() H.openMappingPicker("binding",query) end)
    end,"primary",L("Capture the key, wheel or mouse button for this control so WoW can bind the selected layer to a command. Confirm the input to return to Key Bindings."))
    local field=ui.box(card,16,111,544,32,"surface")
    ui.image(field,"StudioField.blp",0,0,544,32,"BORDER")
    E.search=CreateFrame("EditBox",nil,field); E.search:SetAutoFocus(false)
    E.search:SetPoint("TOPLEFT",11,-2); E.search:SetPoint("BOTTOMRIGHT",-9,2)
    E.search:SetFontObject(GameFontHighlight); ui.paint(E.search,"SetTextColor","ink"); E.search:SetMaxLetters(72)
    E.placeholder=ui.text(field,12,0,519,32,13,"muted")
    ui.help(E.search,L("Search mappings"),function()
        return H.F("Filter {1} by name, details, group or ID. Press Enter to choose the first result on this page if it is enabled, or Escape to close the picker.",E.mappingType.name)
    end)
    E.search:SetScript("OnTextChanged",function(self)
        E.placeholder:SetShown(self:GetText()==""); E.mappingPage=1; update()
    end)
    E.search:SetScript("OnEscapePressed",function() f:Hide() end)
    E.search:SetScript("OnEnterPressed",function() assign(E.mappingRows[1].option) end)
    E.mappingRows={}
    for i=1,pageSize do
        local b=ui.button(card,16,153+(i-1)*43,544,40,"",function(self) assign(self.option) end,"row")
        if i>1 then ui.rect(card,16,151+(i-1)*43,544,1,"line","ARTWORK"):SetAlpha(.25) end
        ui.help(b,function(self) return self.option and self.option.name end,optionHelp)
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("LEFT",6,0); b.icon:SetSize(30,30)
        b.name=ui.text(b,45,1,318,38,14,"ink")
        b.detail=ui.text(b,367,1,165,38,12,"muted","","RIGHT")
        E.mappingRows[i]=b
    end
    E.pageText=ui.text(card,16,417,324,29,12,"muted")
    E.previous=ui.button(card,360,419,96,28,L("Previous"),function() E.mappingPage=E.mappingPage-1; update() end,nil,function()
        return E.mappingPage==1 and L("You are on the first page of results. Use Next to browse more matches when available.") or L("Show the previous page of results for this category and search. Your selected key stays the same.")
    end)
    E.next=ui.button(card,464,419,96,28,L("Next"),function() E.mappingPage=E.mappingPage+1; update() end,nil,function(self)
        return self:IsEnabled() and L("Show the next page of results for this category and search. Your selected key stays the same.") or L("There are no more pages of matches. Change the search or category to see other mappings.")
    end)
    f:SetScript("OnHide",function() dismissReview(); E.search:ClearFocus() end)
end

function H.openMappingPicker(kind,query)
    if InCombatLockdown() then E.notice=L("Choose a mapping after combat."); H.refreshEditor(); return end
    if not E.picker then build() end
    local target=H.mappingSelection()
    local layout,inputs,records=H.current()
    local _,_,protected=H.canAssign(layout,inputs,records,target.id,target.layer)
    if target.stance==0 and H.keyboardMovement(target.id,protected) then
        target.movement=H.shortcutAt(target.id,target.layer,protected,0)
    end
    E.mappingTarget=target
    E.pickerTitle:SetText(target.label); ui.fitLine(E.pickerTitle,14)
    E.picker:Show()
    selectType(kind=="binding" and types[4] or types[1],query)
end

local events={BAG_UPDATE_DELAYED="item",GET_ITEM_INFO_RECEIVED="item",UPDATE_MACROS="macro",
    PET_BAR_UPDATE="collection",UNIT_PET="collection",TRANSMOG_OUTFITS_CHANGED="collection",PET_JOURNAL_LIST_UPDATE="collection",
    EQUIPMENT_SETS_CHANGED="collection",SPELL_FLYOUT_UPDATE="collection",TOYS_UPDATED="collection",NEW_TOY_ADDED="collection",NEW_MOUNT_ADDED="collection",
    UPDATE_BINDINGS="binding",SPELLS_CHANGED="spell",UPDATE_SHAPESHIFT_FORMS="spell"}
function H.refreshMappingPicker(event)
    if event=="PLAYER_REGEN_ENABLED" then H.refreshMappingAccess(); return end
    if event=="PLAYER_REGEN_DISABLED" then
        H.refreshMappingAccess()
        dismissReview()
        if E.picker then E.picker:Hide() end
        return
    end
    if not E.picker or not E.picker:IsVisible() then return end
    if event=="UPDATE_BINDINGS" then
        local target=E.mappingTarget
        local layout,inputs,records=H.current()
        local _,_,protected=H.canAssign(layout,inputs,records,target.id,target.layer)
        if protected~=(target.movement and target.movement.id) or
            (target.movement and not H.shortcutUnchanged(target.movement,target.id,target.layer)) then
            E.picker:Hide(); H.feedback(L("The WoW shortcut changed. Try the assignment again."),false)
            return
        end
    end
    if E.mappingType.id==events[event] then reload() end
end
