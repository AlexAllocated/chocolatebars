local _,H=...
local activeView,activeLayer,thumbView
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
    if tile.depressed~=down then H.setKeyDepressed(tile,down) end
end

local function showInput(tile,down)
    if tile.inputDown==down then return end
    tile.inputDown=down
    refreshPress(tile)
end

local function releaseMouse(surface,button)
    if clicked[button]~=surface then return end
    clicked[button]=nil
    if button=="LeftButton" then H.focusBarClick(nil) end
    refreshPress(surface.pressTile)
    observer:SetShown(activeView~=nil or next(clicked)~=nil)
end

local function pressMouse(surface,button)
    if clicked[button] then releaseMouse(clicked[button],button) end
    clicked[button]=surface
    refreshPress(surface.pressTile)
    if button=="LeftButton" then
        local view=surface==surface.pressTile and surface.widget or nil
        H.focusBarClick(view)
    end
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

local function sampleView(view,typing,now)
    for i=1,#(view.layout or H.live.layout).keys do
        local tile=view.tiles[i]
        local down=not typing and (now<tile.wheelUntil or isDown(tile.pressInput)) or false
        if not typing and tile.pressInput==nil and tile.key.pair then
            local pair=tile.key.pair
            down=down or (isDown(H.live.inputs[pair[1]]) and isDown(H.live.inputs[pair[2]]))
        end
        showInput(tile,down)
    end
end

local function sample()
    -- Dragging away or hiding an overlay can redirect its mouse-up event.
    for button,surface in pairs(clicked) do
        if not IsMouseButtonDown(button) or not surface:IsVisible() then releaseMouse(surface,button) end
    end
    if not activeView then return end
    local typing,now=GetCurrentKeyBoardFocus(),GetTime()
    sampleView(activeView,typing,now)
    if thumbView then sampleView(thumbView,typing,now) end
end

local elapsed=0
observer:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1/60 then
        elapsed=elapsed%(1/60)
        sample()
    end
end)

function H.trackPressedView(view,layer,thumb)
    if thumbView~=thumb then
        if thumbView then
            for _,tile in ipairs(thumbView.tiles) do tile.wheelUntil=0; showInput(tile,false) end
        end
        thumbView=thumb
    end
    if activeView~=view or activeLayer~=layer then
        if activeView then
            for _,tile in ipairs(activeView.tiles) do
                tile.wheelUntil=0
                showInput(tile,false)
            end
        end
        activeView,activeLayer=view,layer
        observer:SetShown(view~=nil or next(clicked)~=nil)
    end
    if view then sample() end
end

-- Scrolling has no held state. Pulse the exact wheel cell when WoW
-- dispatches its existing ChocolateBars binding.
function H.flashWheelKey(id,layer)
    if not activeView or layer~=activeLayer or GetCurrentKeyBoardFocus() then return end
    local view=H.layouts.tartarus.byID[id] and H.layouts.tartarus.byID[id].fixedThumb and thumbView or activeView
    for i=1,#(view.layout or H.live.layout).keys do
        local tile=view.tiles[i]
        if tile.key.id==id then
            tile.wheelUntil=GetTime()+.12
            showInput(tile,true)
            return
        end
    end
end
