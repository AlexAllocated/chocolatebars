-- Blizzard owns only the launcher. Leave the editor out of the UIPanel stack.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local E=H.editor
local window=E.panel
local function click(b) assert(b:IsVisible()); b.scripts.OnClick(b,"LeftButton") end
local function escape()
    for _,name in ipairs(UISpecialFrames) do
        local f=_G[name]
        if f and f:IsShown() then f:Hide(); return f end
    end
end
local function fit()
    assert(window:GetWidth()<UIParent:GetWidth() and window:GetHeight()<UIParent:GetHeight())
    assert(math.abs(E.body:GetWidth()*E.body.scale+8-window:GetWidth())<.001)
    assert(math.abs(E.body:GetHeight()*E.body.scale+8-window:GetHeight())<.001)
end
assert(window.parent==UIParent and window.topLevel and window.point[1]=="CENTER")
assert(not E.body and not window:IsVisible() and E.launch.parent==env.panel)
Settings.OpenToCategory(E.category:GetID())
assert(E.launch:IsVisible() and not E.body)
env.combat=true; click(E.launch); env.combat=false
assert(SettingsPanel:IsShown() and not window:IsVisible() and E.toastText:GetText():find("after combat",1,true))
SettingsPanel.pendingChanges=true; click(E.launch)
assert(SettingsPanel:IsShown() and not window:IsVisible())
SettingsPanel.pendingChanges=nil
local show=window.scripts.OnShow
window:SetScript("OnShow",function(self)
    assert(not SettingsPanel:IsShown() and not env.gameMenu)
    show(self)
end)
UIParent:SetSize(620,395)
click(E.launch); fit()
assert(E.body:IsVisible() and E.globalTab.selected and not env.panel:IsVisible())
local body=E.body
local function startDrag(handle)
    assert(handle.dragButton=="LeftButton")
    env.downKeys.LeftButton=true
    env.pointerX,env.pointerY=120,240
    handle.scripts.OnDragStart(handle)
    assert(window.scripts.OnUpdate and not window.moving)
end
local function bounded()
    assert(#window.points==1 and window.point[2]==UIParent)
    assert(math.abs(window.point[4])*2+window:GetWidth()<=UIParent:GetWidth())
    assert(math.abs(window.point[5])*2+window:GetHeight()<=UIParent:GetHeight())
end
local function drag(handle)
    startDrag(handle)
    for _,delta in ipairs({-3000,3000}) do
        env.pointerX,env.pointerY=delta,-delta
        window.scripts.OnUpdate(window)
        bounded()
    end
    env.downKeys.LeftButton=nil
    handle.scripts.OnDragStop(handle)
    assert(not window.scripts.OnUpdate)
end
local function atHome()
    assert(E.globalTab.selected and E.globalPages.appearance:IsVisible() and not E.home.arrow:IsShown())
    assert(not E.page and not E.studio.root:IsVisible())
end
drag(E.home); atHome(); drag(window)
for _,tab in ipairs({E.deviceTab,E.widgetTab,E.controlTab}) do
    click(E.sectionButtons.cues)
    click(tab); assert(tab.selected and E.home.arrow:IsVisible())
    click(E.home); atHome()
end
click(E.deviceTab)
assert(E.studio.root:IsVisible() and E.close.point[2]>E.controlTab.point[2]+E.controlTab:GetWidth())
assert(E.close.point[2]+E.close:GetWidth()<body:GetWidth())
click(E.close); assert(not window:IsVisible() and not env.gameMenu)
-- Neither chat commands nor direct HUD links should route via the category.
Settings.OpenToCategory=function() error("An editor shortcut reopened Blizzard Settings") end
UIParent:SetSize(1440,900)
SlashCmdList.CHOCOLATEBARS(""); fit()
assert(E.body==body and E.globalTab.selected and window:IsVisible())
UIParent:SetScale(.75)
startDrag(window)
local x,y=window.point[4],window.point[5]
env.pointerX,env.pointerY=150,225
window.scripts.OnUpdate(window)
assert(window.point[4]==x+40 and window.point[5]==y-20)
env.downKeys.LeftButton=nil
window.scripts.OnUpdate(window)
assert(not window.scripts.OnUpdate)
-- Exercise Escape while dragging, then scale changes and both launchers.
startDrag(E.home)
assert(escape()==window and not window.scripts.OnUpdate)
env.downKeys.LeftButton=nil
UIParent:SetScale(1)
SlashCmdList.CHOCOLATEBARS("")
startDrag(window)
UIParent:SetSize(650,425)
window.scripts.OnEvent(window,"DISPLAY_SIZE_CHANGED")
assert(not window.scripts.OnUpdate)
env.downKeys.LeftButton=nil
bounded()
UIParent:SetSize(1440,900)
window.scripts.OnEvent(window,"UI_SCALE_CHANGED")
local function loseWindow()
    window.raised=nil
    window:ClearAllPoints()
    window:SetPoint("CENTER",UIParent,"CENTER",9000,-8000)
    assert(window:IsVisible())
end
loseWindow()
env.panel:Show(); SettingsPanel:Show()
click(E.launch); bounded(); assert(window.raised)
loseWindow()
H.openEditor("F",2); bounded(); assert(window.raised and E.controlTab.selected)
loseWindow()
for v in pairs(H.editMode.handles) do
    if v.root:IsShown() and v.settingsButton:IsVisible() then
        click(v.settingsButton); break
    end
end
atHome(); bounded(); assert(window.raised)
assert(escape()==window and not window:IsVisible())
H.openEditor("F",2)
assert(E.controlTab.selected and E.id=="F" and E.layer==2)
click(E.layerChoice); assert(E.popup:IsVisible())
assert(escape()==window and not E.popup:IsShown())
H.openEditor(); click(E.widgetTab)
function ShowUIPanel(frame)
    assert(not window:IsShown() and frame==EditModeManagerFrame)
    env.openedEdit=true
end
H.openEditMode()
assert(env.openedEdit and not env.gameMenu and not SettingsPanel:IsShown())
print("Verified settings launcher handoff, combat and pending changes, small windows, dragging, close, Escape, cog, slash command, key navigation and Edit Mode.")
