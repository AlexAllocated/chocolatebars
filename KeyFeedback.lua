local _,H=...
local activeView,activeLayer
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

local function showPress(tile,down)
    if tile.pressLit~=down then
        tile.pressLit=down
        tile.pressGlow:SetShown(down)
    end
end

local function sample()
    local typing=GetCurrentKeyBoardFocus()
    local now=GetTime()
    for i=1,#H.live.layout.keys do
        local tile=activeView.tiles[i]
        local down=not typing and (now<tile.wheelUntil or isDown(tile.pressInput)) or false
        showPress(tile,down)
    end
end

local elapsed=0
observer:SetScript("OnUpdate",function(_,dt)
    elapsed=elapsed+dt
    if elapsed>=1/60 then
        elapsed=elapsed%(1/60)
        sample()
    end
end)

function H.trackPressedView(view,layer)
    if activeView~=view or activeLayer~=layer then
        if activeView then
            for _,tile in ipairs(activeView.tiles) do
                tile.wheelUntil=0
                showPress(tile,false)
            end
        end
        activeView,activeLayer=view,layer
        observer:SetShown(view~=nil)
    end
    if view then sample() end
end

-- Scrolling has no held state. Pulse the exact wheel cell when WoW
-- dispatches its existing HandCaster binding.
function H.flashWheelKey(id,layer)
    if not activeView or layer~=activeLayer or GetCurrentKeyBoardFocus() then return end
    for i=1,#H.live.layout.keys do
        local tile=activeView.tiles[i]
        if tile.key.id==id then
            tile.wheelUntil=GetTime()+.12
            showPress(tile,true)
            return
        end
    end
end
