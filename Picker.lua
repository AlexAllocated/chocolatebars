local _,H=...
local L=H.L
local E,ui=H.editor,H.ui
local pageSize=6
local lower=strlower or string.lower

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
    spell=L("Browse active spells learned by this character. Select a spell to cast it from the chosen key, layer and Base stance."),
    macro=L("Macros with the same name can be used if they are on different tabs in WoW. Rename duplicates on the same tab."),
    item=L("Browse items currently in your backpack and equipped bags. Assign an item here to use it from the chosen key while you have it in your inventory."),
    binding=L("Assign a WoW command to the physical shortcut in your active WoW binding set. It works with ChocolateBars disabled. Assigning a Base command also clears this control's ChocolateBars stance overrides."),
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
    if row.disabled then
        if E.mappingType.id=="macro" then return L("Multiple macros have this name. Rename one in the WoW macro editor so ChocolateBars can run the one you choose.") end
        return L("This is a custom binding. Assign its shortcut directly in WoW Keybindings.")
    end
    if E.inputError then return E.inputError end
    if E.mappingType.id=="binding" then
        local effect=E.mappingTarget.layer==1 and L("This replaces the Base assignment and all stance overrides for this control.") or L("This replaces the ChocolateBars assignment on the selected layer.")
        return H.F("Save {1} in WoW Keybindings for the selected shortcut. If both slots are occupied, choose which shortcut to replace. {2}",row.name, effect)
    end
    return H.F("{1} from {2}. Assigning it clears any existing WoW shortcut on that key and modifier combination.",resultHelp[row.kind or E.mappingType.id] or row.name, E.mappingTarget.label)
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
            b.name:SetText(row.name); b.detail:SetText(row.detail)
            b:SetEnabled(not row.disabled and not E.inputError)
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

local function selectType(t)
    E.mappingType=t; E.mappingPage=1; E.slotPrompt:Hide()
    for i,tab in ipairs(E.mappingTabs) do tab:Tone(types[i]==t) end
    E.inputError=nil
    local target=E.mappingTarget
    local hint=""
    if t.id=="binding" then
        local _,why=H.nativeMappingInput(target.id,target.layer)
        E.inputError=why
        local stances=target.layer==1 and H.record(target.id).stances
        hint=why or (stances and next(stances) and L("Saves in WoW and replaces Base and its stance overrides.")
            or L("Saves in WoW Keybindings and works with ChocolateBars disabled."))
    elseif t.id=="collection" then hint=L("Pets, outfits, mounts, toys, sets and flyouts")
    elseif t.id=="macro" then hint=L("Account and character macros")
    elseif t.id=="item" then hint=L("Items in your backpack and equipped bags")
    else hint=L("Active spells learned by this character") end
    local layout,configured,records=H.current()
    local inputs=H.effectiveInputs(layout,configured,records)
    local canCapture=t.id=="binding" and E.inputError and not inputs[target.id] and
        (layout.mouse or (layout.family=="keyboard" and inputs[target.id]==false))
    E.bindInput:SetShown(not not canCapture)
    if canCapture then hint=L("Capture the physical input for this shortcut.") end
    E.pickerHint:SetWidth(canCapture and 421 or 544)
    E.pickerHint:SetText(hint)
    ui.fitLine(E.pickerHint,12)
    E.placeholder:SetText(t.search)
    E.catalog={}; E.search:SetText(""); E.placeholder:Show()
    reload(); E.search:SetFocus()
end

local function assign(row,replace)
    if not row or row.disabled or E.inputError then return end
    if InCombatLockdown() then E.picker:Hide(); return end
    local target,t=E.mappingTarget,E.mappingType
    if target.layout~=H.db.layout then E.picker:Hide(); return end
    local ok,why,slots
    if t.id=="binding" then
        ok,why,slots=H.assignNative(target.id,target.layer,row.id,replace)
    elseif t.id=="collection" and not H.collectionAction(row.kind,row.id) then
        why=L("This action cannot be mapped to a ChocolateBars key.")
    elseif t.id=="macro" and not H.macro(row.id,row.scope) then why=L("This macro was renamed, removed or has a duplicate name.")
    else
        if t.id=="item" then
            local carried=false
            for _,item in ipairs(bagItems()) do if item.id==row.id then carried=true; break end end
            if not carried then why=L("This item is no longer in your bags.") end
        end
        if not why then ok,why=H.placeAbility(target.id,target.layer,{kind=row.kind or t.id,id=row.id,scope=row.scope},target.stance) end
    end
    if slots then
        E.replaceRow=row; E.replaceTitle:SetText(row.name)
        for i,button in ipairs(E.replaceButtons) do button.key=slots[i]; button:Label(H.F("Replace {1}",slots[i])) end
        E.search:ClearFocus(); E.slotPrompt:Show()
    elseif ok then
        E.picker:Hide()
        E.notice=why
        H.refreshEditor()
    else
        E.slotPrompt:Hide(); reload(); E.pickerHint:SetText(why or L("Could not save the mapping."))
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
    E.pickerHint=ui.text(card,16,84,544,25,12,"muted")
    E.bindInput=ui.button(card,448,84,112,24,L("Bind input"),function()
        H.captureForMapping(function() H.openMappingPicker("binding") end)
    end,"quiet",L("Capture the key, wheel or mouse button for this control so WoW can bind the selected layer to a command. Confirm the input to return to Key Bindings."))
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
    E.search:SetScript("OnEnterPressed",function() if not E.slotPrompt:IsShown() then assign(E.mappingRows[1].option) end end)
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
    local prompt=CreateFrame("Frame",nil,card); E.slotPrompt=prompt
    prompt:SetAllPoints(); prompt:SetFrameLevel(card:GetFrameLevel()+10); prompt:EnableMouse(true)
    ui.rect(prompt,0,0,576,460,"scrim")
    local dialog=ui.dialog(prompt,450,155)
    E.replaceTitle=ui.text(dialog,16,12,320,30,18,"accent")
    ui.text(dialog,16,52,418,35,14,"ink",L("Both shortcuts are in use. Which one should this key replace?"))
    E.replaceButtons={}
    for i=1,2 do
        E.replaceButtons[i]=ui.button(dialog,16+(i-1)*213,103,205,32,"",function(self) assign(E.replaceRow,self.key) end,nil,function(self)
            return H.F("Replace {1} for {2} with the shortcut for {3}. WoW saves the change in the active binding set and keeps the other shortcut.",self.key, E.replaceRow.name, E.mappingTarget.label)
        end)
    end
    ui.button(dialog,347,14,86,27,L("Back"),function() prompt:Hide(); E.search:SetFocus() end,"quiet",L("Return to the search results to choose a different command. Both existing WoW shortcuts are kept until you choose one to replace."))
    prompt:Hide()
    f:SetScript("OnHide",function() E.search:ClearFocus(); prompt:Hide() end)
end

function H.openMappingPicker(kind)
    if InCombatLockdown() then E.notice=L("Choose a mapping after combat."); H.refreshEditor(); return end
    if not E.picker then build() end
    local layout=H.layouts[H.db.layout]
    local stance=H.editorStance()
    local label=ui.controlName(layout.byID[E.id],layout.family).." / "..(H.fixedInput(layout.byID[E.id]) and (layout.mouse and L("All layers") or L("Thumb (all layers)")) or H.layerName(E.layer,stance))
    E.mappingTarget={id=E.id,layer=E.layer,stance=stance,layout=H.db.layout,label=label}
    E.pickerTitle:SetText(label); E.picker:Show()
    selectType(kind=="binding" and types[4] or types[1])
end

local events={BAG_UPDATE_DELAYED="item",GET_ITEM_INFO_RECEIVED="item",UPDATE_MACROS="macro",
    PET_BAR_UPDATE="collection",UNIT_PET="collection",TRANSMOG_OUTFITS_CHANGED="collection",PET_JOURNAL_LIST_UPDATE="collection",
    EQUIPMENT_SETS_CHANGED="collection",SPELL_FLYOUT_UPDATE="collection",TOYS_UPDATED="collection",NEW_TOY_ADDED="collection",NEW_MOUNT_ADDED="collection",
    UPDATE_BINDINGS="binding",SPELLS_CHANGED="spell",UPDATE_SHAPESHIFT_FORMS="spell"}
function H.refreshMappingPicker(event)
    if not E.picker or not E.picker:IsVisible() then return end
    if event=="PLAYER_REGEN_DISABLED" then E.picker:Hide(); return end
    if E.mappingType.id==events[event] then reload() end
end
