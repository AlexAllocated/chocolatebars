local _,H=...
local tracked,activeLayer={}
local observer=CreateFrame("Frame",nil,UIParent)
observer:Hide()

local mouseNames={BUTTON1="LeftButton",BUTTON2="RightButton",BUTTON3="MiddleButton"}
for n=4,31 do mouseNames["BUTTON"..n]="Button"..n end
local modifiers={SHIFT=IsShiftKeyDown,CTRL=IsControlKeyDown,ALT=IsAltKeyDown}

-- Display-only inputs. Empty keyboard keys can light up without claiming a
-- binding. A captured signal always belongs to its configured control.
function H.pressInputs(layout,inputs)
    local result,claimed={},{}
    for _,token in pairs(inputs) do
        if token then claimed[token]=true end
    end
    for _,k in ipairs(layout.keys) do
        local token=inputs[k.id]
        if not token and layout.family=="keyboard" and not claimed[k.id] then token=k.id end
        result[k.id]=token
    end
    return result
end

local function isDown(token)
    if not token then return false end
    local mouse=mouseNames[token]
    if mouse then return IsMouseButtonDown(mouse) end
    local modifier=modifiers[token]
    if modifier then return modifier() end
    return IsKeyDown(token,true)
end

-- Physical inputs follow the active layer. A mouse press belongs to the
-- surface that received it, including an inactive widget or the editor.
local clicked={}
local function refreshPress(tile)
    local down=tile.inputDown or false
    if not down then
        for _,surface in pairs(clicked) do
            if surface.pressTile==tile then down=true; break end
        end
    end
    if tile.depressed~=down then
        H.setKeyDepressed(tile,down)
        if down and tile.widget then H.flashMissingResource(tile) end
    end
end

local function showInput(tile,down)
    if tile.inputDown==down then return end
    tile.inputDown=down
    refreshPress(tile)
end

local function releaseMouse(surface,button)
    if clicked[button]~=surface then return end
    clicked[button]=nil
    refreshPress(surface.pressTile)
    observer:SetShown(next(tracked)~=nil or next(clicked)~=nil)
end

-- In Arrange, HUD clicks edit or pick up an action. Keep real input
-- feedback and the independent settings preview working normally.
local function editing(surface)
    return H.arranging and surface.pressTile.widget
end

local function pressMouse(surface,button)
    if clicked[button] then releaseMouse(clicked[button],button) end
    if editing(surface) then return end
    clicked[button]=surface
    refreshPress(surface.pressTile)
    observer:Show()
end

local function clearSurface(surface)
    for button,owner in pairs(clicked) do
        if owner==surface then releaseMouse(surface,button) end
    end
end

function H.watchKeyClicks(surface,tile)
    surface.pressTile=tile
    surface:HookScript("OnMouseDown",pressMouse)
    surface:HookScript("OnMouseUp",releaseMouse)
    surface:HookScript("OnHide",clearSurface)
end

function H.resetKeyPress(tile)
    clearSurface(tile)
    if tile.dropTarget then clearSurface(tile.dropTarget) end
    showInput(tile,false)
end

-- A diagonal sends two signals, but the stick can only lean into one
-- segment. Resolve them once per thumb bar without changing either binding.
local function stickDirection(inputs)
    local n,s=not not isDown(inputs.PADN),not not isDown(inputs.PADS)
    local e,w=not not isDown(inputs.PADE),not not isDown(inputs.PADW)
    if n==s then return e~=w and (e and "PADE" or "PADW") end
    if e==w then return n and "PADN" or "PADS" end
    if n then return e and "PADNE" or "PADNW" end
    return e and "PADSE" or "PADSW"
end

local function sampleView(view,typing,now)
    local inputs=(view.deviceLive or H.live).inputs
    local direction
    for i=1,#(view.layout or H.live.layout).keys do
        local tile=view.tiles[i]
        local down=false
        if not typing then
            if tile.sector then
                if direction==nil then direction=stickDirection(inputs) end
                down=tile.key.id==direction
            elseif tile.pressInput==nil and tile.key.pair then
                local pair=tile.key.pair
                down=isDown(inputs[pair[1]]) and isDown(inputs[pair[2]])
            else
                down=now<tile.wheelUntil or isDown(tile.pressInput)
            end
        end
        showInput(tile,down)
    end
end

local function sample()
    -- Dragging away or hiding an overlay can redirect its mouse-up event.
    for button,surface in pairs(clicked) do
        if editing(surface) or not IsMouseButtonDown(button) or not surface:IsVisible() then releaseMouse(surface,button) end
    end
    if not next(tracked) then return end
    local typing,now=GetCurrentKeyBoardFocus(),GetTime()
    for v in pairs(tracked) do sampleView(v,typing,now) end
end

local elapsed=0
observer:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1/60 then
        elapsed=elapsed%(1/60)
        sample()
    end
end)

-- The selection in Settings can be disabled. Watch all active surfaces
-- equally, and keep a held press intact through unrelated HUD refreshes.
function H.trackPressedViews(views,layer)
    for v,previous in pairs(tracked) do
        if views[v]~=previous then
            for _,tile in ipairs(v.tiles) do
                tile.wheelUntil=0
                showInput(tile,false)
            end
        end
    end
    tracked,activeLayer=views,layer
    observer:SetShown(next(tracked)~=nil or next(clicked)~=nil)
    if next(tracked) then sample() end
end

-- Scrolling has no held state. Pulse the exact wheel cell when WoW
-- dispatches its existing ChocolateBars binding.
function H.flashWheelKey(id,layer,device)
    if not next(tracked) or layer~=activeLayer or GetCurrentKeyBoardFocus() then return end
    local tile=H.hudAnchor(id,layer,device)
    if tile and tile.key then tile.wheelUntil=GetTime()+.12; showInput(tile,true) end
end
