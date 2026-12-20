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
assert(window.parent==UIParent and window.movable and window.point[1]=="CENTER")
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
assert(E.body:IsVisible() and E.deviceTab.selected and not env.panel:IsVisible())
local body=E.body
local function drag(handle)
    assert(handle.dragButton=="LeftButton")
    handle.scripts.OnDragStart(handle); assert(window.moving)
    handle.scripts.OnDragStop(handle); assert(not window.moving)
end
drag(E.home); click(E.globalTab); drag(window)
assert(E.global:IsVisible() and E.close.point[2]>E.controlTab.point[2]+E.controlTab:GetWidth())
assert(E.close.point[2]+E.close:GetWidth()<body:GetWidth())
click(E.close); assert(not window:IsVisible() and not env.gameMenu)
-- Neither chat commands nor direct HUD links should route via the category.
Settings.OpenToCategory=function() error("An editor shortcut reopened Blizzard Settings") end
UIParent:SetSize(1440,900)
SlashCmdList.HANDCASTER(""); fit()
assert(E.body==body and E.deviceTab.selected and window:IsVisible())
assert(escape()==window and not window:IsVisible())
for v in pairs(H.editMode.handles) do
    if v.root:IsShown() and v.settingsButton:IsVisible() then
        click(v.settingsButton); break
    end
end
assert(window:IsVisible())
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
