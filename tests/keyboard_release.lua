-- Load the same modules in the same order as the packaged addon.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
assert(table.concat(H.layoutOrder,",")=="ansi,left,right,tartarus,tartarusPro,tartarusV2Pro")
assert(H.layouts.tartarus==H.familyLayouts.tartarus and #H.layouts.tartarus.keys==32)
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.db.layout=="ansi" and H.live.layout==H.layouts.ansi and H.boundCount==0)
assert(not next(H.db.inputs.tartarus) and H.db.views.tartarus)
local base=next(H.editMode.handles)
local function checkBottomCenter()
    local root=base.root
    local point,scale=root.point,root:GetScale()
    assert(root:IsShown() and point[4]*scale==UIParent:GetWidth()/2)
    assert(math.abs((point[5]-root:GetHeight()/2)*scale-45)<.00001)
end
checkBottomCenter()
UIParent:SetSize(2560,1440); env.event("DISPLAY_SIZE_CHANGED")
checkBottomCenter()
local cx,cy=base.barX+.09*base.units,base.barY+base.foilOverhang/2
H.setViewScale(base.settings,1.25)
assert(math.abs(base.barX+.09*base.units*1.25-cx)<.001)
assert(math.abs(base.barY+base.foilOverhang*1.25/2-cy)<.001)
H.saveViewPosition(base,640,720)
assert(base.barX==640 and base.barY==720)
UIParent:SetSize(1440,900); env.event("DISPLAY_SIZE_CHANGED")
assert(base.barX==360 and base.barY==450)
H.resetEditPositions(); H.apply(); checkBottomCenter()
H.setViewScale(base.settings,1)
H.openEditor("F",1)
local E=H.editor
local function click(button) button.scripts.OnClick(button) end
local deviceNames={H.layouts.ansi.name,H.layouts.left.name,H.layouts.right.name,"Tartarus V2","Tartarus Pro","Tartarus V2 Pro"}
local function choose(button,id)
    click(button)
    local seen=0
    local option
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() then
            seen=seen+1
            assert(row.caption:GetText()==deviceNames[seen])
            if row.caption:GetText()==H.layouts[id].name then option=row end
        end
    end
    assert(seen==#deviceNames and option)
    click(option)
    assert(H.db.layout==id and H.live.layout==H.layouts[id])
end
-- An implicit replacement via the single-device dropdown preserves the
-- current size and position, including the earlier scale adjustment.
local priorX,priorY=base.barX,base.barY
local function checkSwapped()
    assert(base.root:IsShown() and base.barScale==1)
    assert(math.abs(base.barX-priorX)<.001 and math.abs(base.barY-priorY)<.001)
end
click(E.globalTab); choose(E.device,"left"); checkSwapped()
click(E.globalTab)
assert(E.palm==nil)
click(E.globalTab); choose(E.device,"right"); checkSwapped()
-- Each wrapped right cuff continues the stripe phase of its keyboard.
H.selectTheme("peppermintbark")
for _,id in ipairs({"ansi","left","right"}) do
    H.db.layout=id
    H.db.wrapSide="both"
    assert(H.apply())
    for bar in pairs(H.editMode.handles) do
        if bar.root:IsShown() then
            local uv=bar.rightFlap.texCoord
            assert(bar.rightFlap:IsShown() and uv[1]==(id=="ansi" and 896/1024 or 0))
            assert(uv[3]==(id=="ansi" and 0 or .5))
        end
    end
end
for _,f in ipairs(env.frames) do
    if type(f.tex)=="string" then assert(not f.tex:find("Sampler",1,true)) end
end

-- A saved keypad restores its own actions and releases them on the keyboards.
local padInputs={K1="F9",WU="MOUSEWHEELUP"}
local padActions={K1={{kind="spell",id=812}}}
local positions={Raid={["tartarus:1"]={x=.42,y=.62,scale=.85}}}
local account={version=1,layout="tartarus",palm=true,mode="fixed",positions=positions,
    inputs={tartarus=padInputs},views={tartarus={shown={true,true},fixed={{scale=.85,background=false},{scale=.72}}}}}
local char={version=1,assignments={keyboard={F={{kind="spell",id=810}}},tartarus=padActions},
    scopes={["spec:99"]={tartarus=CopyTable(padActions)}}}
assert(H.openDB(account,char) and H.apply())
assert(account.layout=="tartarus" and H.live.layout==H.layouts.tartarus)
assert(not env.overrides.F and env.overrides["1"] and not env.overrides.F9 and not env.overrides.MOUSEWHEELUP)
assert(account.inputs.tartarus==padInputs and char.assignments.tartarus==padActions)
assert(char.scopes["spec:99"].tartarus.K1[1].id==812)
assert(account.barArtwork=="keycaps" and account.palm==nil and account.positions==positions)
local savedBars=account.views.tartarus
assert(savedBars.widgets[1].scale==.85 and savedBars.widgets[2].scale==.72)
for _,id in ipairs(H.layoutOrder) do
    account.layout=id
    assert(H.openDB(account,char) and H.apply())
    assert(account.layout==id and account.views.tartarus==savedBars and not next(account.inputs.tartarus))
    assert((env.overrides["1"]~=nil)==(H.layouts[id].compact~=nil))
end
print("Passed keyboard and Tartarus installation, bottom-center placement, both device menus, layout switching and saved keypad migration.")
