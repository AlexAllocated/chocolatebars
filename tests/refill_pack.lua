local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
env.nativeLayout={layoutName="Raid",layoutType=Enum.EditModeLayoutType.Account}
env.movementBindings={MOVEFORWARD={"UP"},TOGGLEAUTORUN={"SHIFT-UP"}}
HandCasterDB={layout="tartarus",inputs={tartarus={PADN="W",K20="F9",K1="F10"}}}
local spell={kind="spell",id=810}
local old={kind="spell",id=812}
HandCasterCharacterDB={assignments={tartarus={K20={[1]=spell,[2]=old,stances={[123]=old}}}}}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
local group=H.viewSettings("tartarus")
local function visible(settings)
    for v in pairs(H.editMode.handles) do if v.settings==settings and v.root:IsVisible() then return v end end
end
local function checkRoute()
    for i,layer in ipairs(H.layers) do
        local key=layer.prefix:upper()
        assert(env.overrides[key.."L"].target.attrs["*spell1"]==810)
        if i>1 then assert(env.overrides[key.."UP"].move=="MOVEFORWARD") end
        assert(not H.put("PADN",i,old,123))
    end
    assert(H.live.records.K20.stances==nil and H.record("K20").stances[123].id==812)
    assert(H.record("K20")[2].id==812)
end
local function touch(a,b)
    assert(math.abs(b.barX-a.barX-(a.root:GetWidth()+b.root:GetWidth())*a.barScale/2)<.01)
    assert(a.barY==b.barY and a.barScale==b.barScale)
end
local function drag(v,x,y)
    env.pointerX,env.pointerY=v.barX,v.barY
    v.handle.scripts.OnDragStart(v.handle)
    env.pointerX,env.pointerY=x,y
    v.handle.scripts.OnUpdate(v.handle)
end
local function release(v) v.handle.scripts.OnDragStop(v.handle) end

local base,thumb=visible(group.widgets[1]),assert(visible(group.thumb))
assert(#base.layout.keys==22 and #thumb.layout.keys==10 and not H.live.multipleBars)
touch(base,thumb); checkRoute()
local shift=H.addWidget("tartarus")
H.toggleWidgetLayer(group,shift,2)
H.selectLayerTheme(2,"espresso")
assert(H.put("K1",1,spell) and H.put("K1",2,old) and H.apply())
local other=visible(shift); thumb=visible(group.thumb)
env.editActive=true; EventRegistry.callbacks["EditMode.Enter"]()
H.saveViewPosition(base,560,350)
drag(other,base.barX+base.root:GetWidth(),base.barY+9)
assert(other.drag.target==base and not other.dockParent and base.snapEdges.RIGHT:IsShown())
release(other); touch(base,other); touch(other,thumb)
assert(not base.snapEdges.RIGHT:IsShown() and thumb.dockParent==other and not thumb.arrange:IsShown())

env.mods=1; env.event("MODIFIER_STATE_CHANGED")
assert(thumb.displayLayer==1 and thumb.layerLabel=="Thumb" and not thumb.foilTab:IsShown())
assert(H.ui.paletteFor(thumb.deck)==H.ui.themes.chocolate and H.ui.paletteFor(other.deck)==H.ui.themes.espresso)
assert(env.overrides["SHIFT-1"].target.attrs["*spell1"]==812); checkRoute()
drag(thumb,1050,620); release(thumb)
assert(H.thumbMode()=="detached" and not thumb.dockParent and thumb.arrange:IsShown())
assert(thumb.headerPaper.tex:match("SamplerThumbHeader%.blp$"))
H.setViewScale(thumb.settings,.75); assert(thumb.barScale==.75)
drag(thumb,base.barX-(base.root:GetWidth()+thumb.root:GetWidth())/2,base.barY)
assert(not thumb.drag.target); release(thumb)
drag(thumb,other.barX+(other.root:GetWidth()+thumb.root:GetWidth())/2,other.barY)
assert(thumb.drag.target==other and not other.snapEdges.LEFT:IsShown()); release(thumb)
touch(other,thumb)
H.removeWidget(group,2); assert(H.apply()); thumb=visible(group.thumb); touch(base,thumb)
assert(H.setThumbMode("hidden")); assert(not visible(group.thumb)); checkRoute()
H.openEditor("K20",2); assert(H.editor.layerChoice.caption:GetText()=="Thumb (all layers)" and not H.editor.layerChoice.enabled)
assert(H.editor.selectedAction.id==810 and H.editorStance()==0)
env.nativeLayout={layoutName="Solo",layoutType=Enum.EditModeLayoutType.Account}
H.layoutSwitched(); assert(H.thumbMode()=="attached" and visible(group.thumb))
H.setWrapperAnimations(false); H.setHUDOpacity(.48)
assert(visible(group.widgets[1]).root:GetAlpha()==.48 and visible(group.thumb).root:GetAlpha()==.48)
assert(H.setThumbMode("detached") and visible(group.thumb).root:GetAlpha()==.48)
env.nativeLayout.layoutName="Raid"; H.layoutSwitched(); assert(not visible(group.thumb)); checkRoute()
H.db.layout="left"; assert(H.apply() and visible(H.viewSettings("left").widgets[1]).root:GetAlpha()==.48); assert(not env.overrides.L and not env.overrides["SHIFT-UP"])
H.db.layout="tartarus"; H.db.enabled=false; assert(H.apply() and not next(env.overrides))
print("Verified one shared thumb pack, movement and actions on eight chords, right-only docking, hidden inputs, independent styling, detached scale and profile restoration.")
