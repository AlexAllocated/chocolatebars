-- Centers in key pitches. The offline molds read these through mouse_layout.lua.
local _,H=...
local L=H.L
local plates={
    {"12","Naga / MMO 12",{{1,-0.433,-1,0.919,0.919},{2,-0.433,0,0.919,0.919},{3,-0.433,1,0.919,0.919},{4,0.567,-1,0.919,0.919},{5,0.567,0,0.919,0.919},{6,0.567,1,0.919,0.919},{7,1.567,-1,0.919,0.919},{8,1.567,0,0.919,0.919},{9,1.567,1,0.919,0.919},{10,2.567,-1,0.919,0.919},{11,2.567,0,0.919,0.919},{12,2.567,1,0.919,0.919}}},
    {"6","Naga / MMO 6",{{1,-0.113,0.59,1.103,1.063},{2,1.067,0.705,1.103,1.063},{3,2.247,0.59,1.103,1.063},{4,-0.113,-0.59,1.103,1.063},{5,1.067,-0.475,1.103,1.063},{6,2.247,-0.59,1.103,1.063}}},
    {"2","Razer / 2",{{1,0.4,0.046,1.271,1.46},{2,1.734,0.046,1.271,1.46}}},
    {"3","Basilisk / 3",{{1,0.382,0.622,1.303,1.071},{2,1.752,0.622,1.303,1.071},{3,1.067,-0.565,1.303,1.071}}},
    {"hex","Naga Hex",{{1,1.067,1.112,0.848,0.808},{2,2.2664,0.556,0.848,0.808},{3,2.2664,-0.556,0.848,0.808},{4,1.067,-1.112,0.848,0.808},{5,-0.1324,-0.556,0.848,0.808},{6,-0.1324,0.556,0.848,0.808}}},
    {"ring","Naga / 7",{{1,1.067,1.142,0.848,0.808},{2,2.182,0.745,0.848,0.808},{3,2.468,-0.198,0.848,0.808},{4,1.622,-1.117,0.848,0.808},{5,0.512,-1.117,0.848,0.808},{6,-0.334,-0.198,0.848,0.808},{7,-0.048,0.745,0.848,0.808}}},
    {"4","MMO 4",{{1,0.557,-0.51,0.947,0.947},{2,0.557,0.51,0.947,0.947},{3,1.577,-0.51,0.947,0.947},{4,1.577,0.51,0.947,0.947}}},
    {"9","MMO 9",{{1,0.047,-1.02,0.947,0.947},{2,0.047,0.0,0.947,0.947},{3,0.047,1.02,0.947,0.947},{4,1.067,-1.02,0.947,0.947},{5,1.067,0.0,0.947,0.947},{6,1.067,1.02,0.947,0.947},{7,2.087,-1.02,0.947,0.947},{8,2.087,0.0,0.947,0.947},{9,2.087,1.02,0.947,0.947}}},
}
H.mouseOrder={}
local function device(plate,mirror,minimal,extras)
    local kind,name,cells=unpack(plate)
    local id="mouse"..kind
    local d={name=name,family="mouse",mouse=kind,bank=id,keys={},byID={},mirror=mirror,mini=minimal}
    local x0,y0,x1,y1=10,10,0,0
    for _,cell in ipairs(cells) do
        local n,x,y,w,h=unpack(cell)
        -- Use the physical rows for the two light bands. On the two-button
        -- plate split left and right, keeping the backing itself tricolored.
        local row=y>.4 and 1 or y<-.4 and 4 or 2
        if kind=="2" then row=n end
        x=4.8+(x-.2)*(mirror and -1 or 1)-w/2
        y=2.4-y-h/2
        local k={id="M"..n,label=tostring(n),x=x,y=y,w=w,h=h,mouse=true,row=row,mirror=mirror}
        d.keys[#d.keys+1]=k
        d.byID[k.id]=k
        x0,y0=math.min(x0,x-.18),math.min(y0,y-.18)
        x1,y1=math.max(x1,x+w+.18),math.max(y1,y+h+.18)
    end
    d.width,d.height=9.6,4.8
    if minimal then
        for _,k in ipairs(d.keys) do k.x=k.x-x0; k.y=k.y-y0 end
        d.width,d.height=x1-x0,y1-y0
    end
    if extras then
        -- A detachable row of five bonbons, never the player's camera wheel
        -- unless they explicitly bind it. Keep the mold at its original scale.
        local width=math.max(d.width,5.86)
        for _,k in ipairs(d.keys) do k.x=k.x+(width-d.width)/2 end
        local tips={L("Wheel up"),L("Wheel click"),L("Wheel down")}
        for i,label in ipairs({"Up","Mid","Dn","+1","+2"}) do
            local k={id="MX"..i,label=label,controlName=tips[i],mouse=true,extra=true,
                x=width/2+.01+(i-3)*1.11-.50,y=d.height+.22,w=.99,h=.99}
            d.keys[#d.keys+1]=k
            d.byID[k.id]=k
        end
        d.width,d.height=width,d.height+1.41
        d.extras=true
    end
    d.wrapWidth,d.dockPitch,d.seam,d.bottomStagger=d.width,d.width,0,0
    return d
end
for _,plate in ipairs(plates) do
    local d=device(plate,false,false)
    d.reverse=device(plate,true,false)
    d.minimal=device(plate,false,true)
    d.reverse.minimal=device(plate,true,true)
    for _,view in ipairs({d,d.reverse,d.minimal,d.reverse.minimal}) do
        view.expanded=device(plate,view.mirror,view.mini,true)
    end
    for _,k in ipairs(d.expanded.keys) do if k.extra then d.byID[k.id]=k end end
    H.layouts[d.bank],H.familyLayouts[d.bank]=d,d.expanded
    H.mouseOrder[#H.mouseOrder+1]=d.bank
end

-- Saved bar identity is scoped to its device, even when two devices use "dynamic".
local ids=setmetatable({},{__mode="k"})
function H.indexDevice(id)
    local g=H.db.views[id]
    for _,s in ipairs(g.widgets) do ids[s]=id end
    if g.thumb then ids[g.thumb]=id end
end
function H.deviceOf(s)
    return ids[s] or H.db.layout
end
local function deviceOrder(list,focus)
    local order,seen={},{}
    for _,id in ipairs(type(list)=="table" and list or {}) do
        if H.layouts[id] and not seen[id] then order[#order+1]=id; seen[id]=true end
    end
    if not seen[focus] then return {focus} end
    return order
end
function H.initDevices(account)
    for _,id in ipairs(H.mouseOrder) do
        H.migrateWidgets(account,id)
        local d=H.layouts[id]
        local inputs=account.inputs[id]
        for i=1,5 do if inputs["MX"..i]==nil then inputs["MX"..i]=false end end
        for n,k in ipairs(d.keys) do
            if inputs[k.id]==nil then
                if #d.keys<=3 then inputs[k.id]="BUTTON"..(n+3)
                else inputs[k.id]=n==11 and "NUMPADMINUS" or n==12 and "NUMPADPLUS" or "NUMPAD"..(n%10) end
            end
        end
    end
    for id,g in pairs(account.views) do
        if H.layouts[id] then
            H.indexDevice(id)
            -- Older multi-device saves swapped the selected device's style
            -- into the account fields and copied it to every unused device.
            -- Only a different, non-selected snapshot represents a distinct look.
            local p=g.presentation
            if id~=account.layout and type(p)=="table" then
                local choice=p.art=="wrapped" and (p.side or "left") or p.art
                if choice~=H.artworkValue() then g.artwork=choice end
            end
            g.presentation=nil
            H.validateStyles(g,account.layerThemes)
        end
    end
    -- Fan out old shared layer choices once. New edits belong to this device.
    wipe(account.layerThemes)
    account.devices=deviceOrder(account.devices,account.layout)
end
function H.activeDevices()
    local list=H.db.devices
    if list then
        for _,id in ipairs(list) do if id==H.db.layout then return list end end
    end
    -- Old callers can still switch a single profile directly.
    return {H.db.layout}
end
-- The side plate determines button signals. The added mouse owns its bars.
-- Keep a stable placement prefix so even characters that are offline keep
-- their own Edit Mode positions when the account switches plates.
local function changePlate(old,new)
    local views=H.db.views
    local active,spare=views[old],views[new]
    active.placementID=active.placementID or old
    spare.placementID=spare.placementID or new
    views[new],views[old]=active,spare
    H.indexDevice(new)
    H.indexDevice(old)
end
-- Keep only device selection in the layout. The device's bars, settings and
-- action banks remain shared. A mouse's stable ID follows its bars even when
-- another layout uses a different side plate for that same mouse.
function H.deviceSelection()
    local state={order=CopyTable(H.activeDevices()),focus=H.db.layout,disabled={},plates={}}
    for id in pairs(H.layouts) do
        local g=H.db.views[id]
        if g.disabled then state.disabled[id]=true end
        if g.placementID and g.placementID~=id then state.plates[id]=g.placementID end
    end
    return state
end
function H.restoreDevices(state)
    local db=H.db
    for _,id in ipairs(H.mouseOrder) do
        local want=state.plates[id] or id
        if (db.views[id].placementID or id)~=want then
            for _,other in ipairs(H.mouseOrder) do
                if (db.views[other].placementID or other)==want then changePlate(other,id); break end
            end
        end
    end
    for id in pairs(H.layouts) do db.views[id].disabled=state.disabled[id] end
    local focus=H.layouts[state.focus] and state.focus or H.layoutOrder[1]
    db.devices=deviceOrder(state.order,focus)
    H.focusDevice(focus,nil,true)
end
function H.setDeviceEnabled(id,enabled)
    H.db.views[id].disabled=not enabled
    H.editProfiles.saveDevices()
end
function H.focusDevice(id,replacePlate,restoring)
    if not id or not H.layouts[id] or id==H.db.layout then return end
    local db=H.db
    if replacePlate then changePlate(db.layout,id) end
    local g=db.views[id]
    db.layout=id
    if id=="tartarus" then db.tartarusModel="V2" elseif id=="tartarusPro" then db.tartarusModel="Pro" end
    if not restoring then H.editProfiles.saveDevices() end
    if not restoring and not InCombatLockdown() and H.live and H.live.devices and H.live.devices[id] then
        local view=H.live.devices[id]
        for _,k in ipairs({"layout","inputs","records","headroom","multipleBars","barArtwork","wrapSide"}) do H.live[k]=view[k] end
    end
    local editor=H.editor
    if editor then
        editor.id=H.layouts[id].keys[1].id
        editor.transfer,editor.styleLayer,editor.fingerLayer=nil,nil,nil
        editor.widgetIndex=1
        if H.layouts[id].mouse and not g.follow then editor.layer=1 end
    end
end
function H.changeDevice(id,operation)
    if not H.layouts[id] then return end
    local list=H.activeDevices()
    local at,current,replacePlate
    for i,v in ipairs(list) do
        if v==H.db.layout then current=i end
        if v==id then at=i end
    end
    if operation=="remove" then
        if #list==1 or not at then return end
        table.remove(list,at)
        id=list[math.min(at,#list)]
    elseif not at then
        if operation=="add" then
            list[#list+1]=id
            local bar=H.db.views[id].widgets[1]
            if bar.y=="BOTTOM" then
                local pos=H.editProfiles.placement(bar,true)
                if pos.y=="BOTTOM" then pos.x,pos.y=H.defaultPosition(#list) end
            end
        else
            replacePlate=H.layouts[H.db.layout].mouse and H.layouts[id].mouse
            list[current or 1]=id
        end
    end
    H.db.devices=list
    if id==H.db.layout then H.editProfiles.saveDevices() else H.focusDevice(id,replacePlate) end
    return true
end
function H.fixedInput(key,layout,deviceID)
    if not key then return false end
    if key.mouse then return not H.db.views[layout and layout.bank or H.db.layout].follow end
    if not key.fixedThumb then return false end
    local id=deviceID or H.db.layout
    local group=H.db.views[id]
    return not group or not group.thumbFollow or key.pair~=nil
end


-- Resolve every active profile before touching secure frames. The device order
-- is stable across settings changes. Empty layer guards never win over casts.
local function score(entry)
    if entry.move and H.moves[entry.move] and not H.moves[entry.move].utility then return 4 end
    if entry.action or entry.stances or (entry.explicit and entry.move) then return 3 end
    return entry.move and 2 or 1
end
function H.setDeviceGeometry(device)
    H.live.headroom,H.live.multipleBars=device.headroom,device.multipleBars
end

-- Cosmetic edits can update the active projection without rebuilding routes.
function H.commitButtonStyles()
    if not H.live then return end
    if InCombatLockdown() then H.pending=true; return end
    for id,device in pairs(H.live.devices) do device.buttonStyle=H.buttonStyle(id) end
end

function H.prepareDevices()
    local db=H.db
    local live={stanceBySlot=H.stanceBySlot,enabled=false,titleBars=db.titleBars,devices={},order={},conflicts={}}
    local all,slots={},{}
    local plan,claimed={},{}
    for _,id in ipairs(H.activeDevices()) do
        local footprint=H.artworkFootprint(id)
        local layout,configured,saved=H.current(id,footprint)
        local inputs=H.effectiveInputs(layout,configured,saved)
        local records=H.resolveRecords(layout,inputs,saved,id)
        local artwork,side=H.presentation(id)
        local group=db.views[id]
        local view={id=id,layout=layout,inputs=inputs,records=records,claims={},barArtwork=artwork,wrapSide=side,footprint=footprint,
            bites=db.bites,disabled=group.disabled, fixed=layout.mouse and not group.follow,thumbFollow=group.thumbFollow,
            buttonStyle=H.buttonStyle(id),mappedKeyLabels=group.mappedKeyLabels,emptyKeyLabels=group.emptyKeyLabels}
        live.devices[id]=view
        live.order[#live.order+1]=id
        if db.enabled and not view.disabled then
            live.enabled=true
            for _,key in ipairs(layout.keys) do
                local uid=id.."/"..key.id
                all[#all+1]={id=uid}
                slots[uid]=records[key.id]
            end
            for _,entry in ipairs(H.bindingPlan(layout,inputs,records)) do
                entry.device,entry.token=id,inputs[entry.id]
                -- Only a route for this exact chord can block another device.
                -- A mirrored WoW shortcut and a guard against Base leaking
                -- through an empty modifier layer are not assignments.
                if entry.explicit or entry.move or entry.action or entry.stances
                    or (entry.layer==1 and records[entry.id].emptyMovement) then
                    local layers=view.claims[entry.token] or {}
                    layers[entry.layer]=true
                    view.claims[entry.token]=layers
                end
                local slot=claimed[entry.key]
                local old=slot and plan[slot]
                if not old then
                    plan[#plan+1]=entry; claimed[entry.key]=#plan
                elseif score(old)<score(entry) then
                    plan[slot]=entry
                elseif score(old)>=3 and score(entry)>=3 and
                    (old.action~=entry.action or old.move~=entry.move or old.stances~=entry.stances) then
                    live.conflicts[entry.key]=old.device
                end
            end
        end
    end
    local selected=live.devices[db.layout]
    live.layout,live.inputs,live.records=selected.layout,selected.inputs,selected.records
    live.barArtwork,live.wrapSide=selected.barArtwork,selected.wrapSide
    H.snapshotInactiveCues(live)
    H.live=live
    H.prepareNativeSlots(plan,live.enabled and {keys=all},slots)
    return live,plan
end

function H.otherClaim(layout,token,layer)
    if not token or not H.live or not H.live.devices then return end
    local family=layout.bank or layout.family
    for _,id in ipairs(H.activeDevices()) do
        local d=H.live.devices[id]
        if d and not d.disabled and id~=H.db.layout and (d.layout.bank or d.layout.family)~=family then
            local layers=d.claims[token]
            if layers and (not layer or layers[layer]) then return H.deviceName(d.layout) end
        end
    end
end

