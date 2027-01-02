-- Exercise the reveal at the same lifecycle and HUD entry points as the client.
local function login(config,alreadyLoggedIn)
    local env=dofile("tests/runtime.lua")
    if alreadyLoggedIn then IsLoggedIn=function() return true end end
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
        if file=="UI/Components/WrapperPeel.lua" then env.peelDriver=env.frames[#env.frames] end
    end
    ChocolateBarsDB=config
    ChocolateBarsCharacterDB=nil
    env.event("ADDON_LOADED","chocolatebars")
    env.event("PLAYER_LOGIN")
    return env,H
end

local function usesPrint(H,peel,edition,flavor)
    return peel.inkUV==assert(H.brandCells[edition])
        and peel.inkPath==H.ui.compactMedia..(flavor or peel.flavor).."Cover.blp"
end

local function view(H,settings)
    for v in pairs(H.editMode.handles) do if v.settings==settings and v.root:IsShown() then return v end end
end

-- Check the actual anchors of the artwork, including the parent that fades
-- the full group. A sideways offset inherited from a falling frame is a diagonal.
local function checkWithdrawal(H,v)
    local p=v.peeling
    local s=p.stock
    local left,right,top=s.leftAnchor.point,s.rightAnchor.point,s.deck.point
    assert(left[2]==v.deck and left[4]<0 and left[5]==0)
    assert(right[2]==v.deck and right[4]>0 and right[5]==0)
    assert(top[2]==v.deck and top[4]==0 and top[5]>0)
    assert(s.shell.point[2]==s.leftAnchor and s.leftStamp.point[2]==s.leftAnchor)
    assert(s.endRight.point[2]==s.rightAnchor and s.rightStamp.point[2]==s.rightAnchor)
    for _,t in ipairs({s.headerPaper,s.topHem,s.leftFlap,s.rightFlap,s.thumbPaper}) do
        if t:IsShown() then assert(t.point[2]==s.deck) end
    end
    if s.caption and s.caption:IsShown() then assert(s.caption.point[2]==s.deck) end
    assert(s.bottomHem.point[2]==s.bottomAnchor and s.bottomAnchor.point[2]==p.frame)
    local coil=p.frame.point
    assert(coil[2]==v.deck and coil[4]==0 and coil[5]<(p.lid and 0 or H.wrapperHeaderHeight*v.units))
    assert(p.frame:GetAlpha()>0 and p.frame:GetAlpha()<1)
    for _,t in ipairs(s.textures) do
        if t:IsShown() then assert(t:GetEffectiveAlpha()==p.frame:GetEffectiveAlpha()) end
    end
end

local function driver(env)
    local f=env.peelDriver
    if f.scripts.OnUpdate then return f end
end

-- WoW only dispatches OnUpdate to visible frames, and a frame stalled by disk
-- or login work may carry a very large delta even though it was presented once.
local function update(f,seconds,count)
    for _=1,count or 1 do
        if f:IsVisible() and f.scripts.OnUpdate then f.scripts.OnUpdate(f,seconds) end
    end
end
local function enter(env)
    env.event("PLAYER_ENTERING_WORLD",false,true)
    local tick=driver(env)
    if tick then update(tick,.05,7) end
    return tick
end

local env,H=login({layout="left"},true)
local group=H.viewSettings("left")
local second=H.addWidget("left")
H.toggleWidgetLayer(group,second,2)
env.setWrapEnds(H,"both")
assert(H.apply())
local base,shift=view(H,group.widgets[1]),view(H,second)
local place=H.viewPosition(shift)
place.dockTo,place.dockSide=base.settings.id,1
H.positionBars()
assert(not base.peeling and not shift.peeling)
assert(not driver(env), "already logged in at ADDON_LOADED must still wait for world entry")
UIParent:Hide()
env.event("LOADING_SCREEN_ENABLED")
env.event("PLAYER_ENTERING_WORLD",true,false)
local tick=assert(driver(env))
UIParent:Show()
update(tick,.25,16)
assert(not base.peeling and not shift.peeling, "loading screen covers an otherwise-visible HUD")
UIParent:Hide()
env.event("LOADING_SCREEN_DISABLED")
update(tick,2,5)
assert(not base.peeling and not shift.peeling)
UIParent:Show()
update(tick,2)
local a,b=assert(base.peeling),assert(shift.peeling)
assert(a.geometry=="LeftWJ" and b.geometry=="LeftJW")
local strip=a.strips[1]
assert(a.used>0 and strip:IsVisible() and strip.parent==a.frame and not strip.mask)
local function checkSheet(p,offset,span)
    for i=1,p.used do
        local t=p.strips[i]
        local x,y=t.point[4],-t.point[5]
        local w,h=p.frame:GetWidth(),p.frame:GetHeight()
        local u1,u2,v1,v2=unpack(t.texCoord)
        -- All strips, including narrow cuts at the seams, share one print.
        assert(math.abs((u1-.0005)/.499*span-offset-x/w)<1e-8)
        assert(math.abs((u2-.0005)/.499*span-offset-(x+t:GetWidth())/w)<1e-8)
        assert(math.abs((v1-.5)*2-y/h)<1e-8)
        assert(math.abs((v2-.5)*2-(y+t:GetHeight())/h)<1e-8)
    end
end
local sheetPitch=base.layout.dockPitch/base.layout.wrapWidth
checkSheet(a,0,1+sheetPitch)
checkSheet(b,sheetPitch,1+sheetPitch)
assert(strip.texCoord[3]>=.501 and strip.texCoord[4]<1)
assert(strip.tex:match("ChocolateJacket%.blp$") and b.foil.tex:match("PeelFoilLeftJW.blp$"))
assert(a.frame.mouseEnabled==false and b.frame.mouseEnabled==false)
assert(base.tiles[1]:IsVisible() and base.rollBody.alpha==0 and shift.rollBody.alpha==0)
local tile=base.tiles[1]
local frame=a.frame
b.strips[1].loading=true
update(tick,.1,22)
assert(a.index==0 and b.index==0, "both snapped bars must wait for the last atlas")
b.strips[1].loading=false
assert(usesPrint(H,b,"Full","Chocolate") and b.visibleInk.tex==b.inkPath and b.visibleInk:IsVisible())
b.visibleInk.loading=true
update(tick,.10,3)
assert(a.index==0 and b.index==0 and #env.sounds==0,"wait for the illustrated cover before moving or playing audio")
b.visibleInk.loading=false
update(tick,3,2)
assert(a.index==0 and b.index==0)
update(tick,.05,25)
assert(a.index==0 and strip:IsVisible() and #env.sounds==0,"the closed login wrapper must linger silently for 1.40 seconds")
update(tick,.05,12)
assert(a.index>0 and b.index==a.index and a.frame==frame)
assert(#env.sounds==1 and env.sounds[1].path==H.ui.media.."WrapperTear-Paper01-V25.ogg" and env.sounds[1].channel=="SFX")
local box=assert(a.inkBox)
for i=1,a.used do
    local piece=a.strips[i].ink
    if piece:IsShown() then
        local u1,u2,v1,v2=unpack(piece.texCoord)
        assert(u1>=0 and u1<u2 and u2<=1 and v1>=0 and v1<v2 and v2<=1)
        local u=(u1-a.inkUV[1])/(a.inkUV[2]-a.inkUV[1])
        local x=box[1]+u*(box[3]-box[1])
        assert(math.abs(piece.point[4]-x*a.frame:GetWidth())<.00001)
    end
end
assert(H.apply() and base.peeling==a and base.tiles[1]==tile and a.index>0)
env.mods=1;env.event("MODIFIER_STATE_CHANGED")
assert(base.peeling==a and shift.peeling==b and b.foil.alpha==1)
assert(base.peeling.strips[1].alpha==1 and base.leftStamp:GetAlpha()==0)
update(tick,.1,20)
assert(not base.peeling and not shift.peeling and not frame:IsShown())
assert(strip.ink.tex==nil and not strip.ink:IsShown() and strip.tex==nil and a.foil.tex==nil and not tick.scripts.OnUpdate)
assert(base.rollBody.tex:match("PeelRestLeftWJ$") and shift.rollBody.alpha==1 and base.leftStamp:GetAlpha()==1)
env.event("PLAYER_LEAVING_WORLD"); env.event("PLAYER_ENTERING_WORLD")
assert(not base.peeling and not shift.peeling and not tick.scripts.OnUpdate)

-- Shared settings repaint both inheriting bars together. A later bar override
-- gets a fresh peel without rewinding its already-moving neighbor.
H.setFlavor(nil,nil,"ruby")
a,b=assert(base.peeling),assert(shift.peeling)
assert(a.flavor=="Ruby" and b.flavor=="Ruby" and a.run==b.run)
update(tick,.05,23)
assert(b.index==0 and a.index==0 and #env.sounds==1,"theme changes also hold the illustration before playing a tear")
update(tick,.05,9)
local earlier=b.index
assert(earlier>0 and #env.sounds==2)
H.setFlavor(base.settings,nil,"mint")
assert(base.peeling.flavor=="MintChocolate" and base.peeling.index==0)
assert(shift.peeling==b and b.index==earlier and base.peeling.frame==frame)
H.setFlavor(nil,nil,"ruby")
assert(shift.peeling==b)
update(tick,.1,32)
H.setFlavor(nil,nil,"dark")
assert(not base.peeling and shift.peeling.flavor=="DarkChocolate")
H.setFlavor(base.settings,nil,nil)
assert(base.peeling.flavor=="DarkChocolate")
env.setArtwork(H,"unwrapped")
assert(base.peeling and base.peeling.removing and base.peeling.geometry=="LeftWJ")
H.setFlavor(base.settings,nil,"ruby")
assert(base.peeling.removing and base.peeling.flavor=="Ruby" and not base.rollBody:IsShown())

env,H=login({layout="right",layerThemes={[2]="mint"}})
base=view(H,H.viewSettings("right").widgets[1])
enter(env)
assert(base.peeling.geometry=="LeftWW")
env.mods=1;env.event("MODIFIER_STATE_CHANGED")
local mint=assert(base.peeling)
assert(mint.flavor=="MintChocolate" and mint.geometry=="LeftWW" and mint.index==0)
env.event("MODIFIER_STATE_CHANGED");assert(base.peeling==mint)
env.mods=0;env.event("MODIFIER_STATE_CHANGED")
assert(base.peeling.flavor=="Chocolate" and base.peeling.frame==mint.frame and base.peeling.index==0)
local objects=#env.all
for n=1,12 do env.mods=n%2;env.event("MODIFIER_STATE_CHANGED") end
assert(#env.all==objects and base.peeling.flavor=="Chocolate")
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
env.mods=1;env.event("MODIFIER_STATE_CHANGED")
assert(not base.peeling and base.rollBody:IsShown())
env.combat=false;env.event("PLAYER_REGEN_ENABLED");assert(not base.peeling)
env.mods=0;env.event("MODIFIER_STATE_CHANGED");assert(base.peeling.flavor=="Chocolate")

-- Check the actual deck regions and the live button anchors through fracture.
local function checkBacking(v,p,thumb)
    local board=assert(thumb and p.thumbBacking or p.backing)
    local path=v.artworkMode=="keycaps" and "BreakBacking.blp" or v.layout.family=="tartarus" and "Sampler.blp" or "TypingKeys"
    if v.layout.hardware then
        path=v.layout.hardware..(v.artworkMode=="keycaps" and "Backing.blp" or ".blp")
    end
    assert(board.owner==p and board.deck==v.deck and board.used==(v.layout.atlasCut and 4 or 2))
    for i=1,board.used do
        local part=board.parts[i]
        assert(part.face.parent==v.deck and part.face.drawLayer=="ARTWORK" and part.face.sublevel<0)
        assert(part.face:IsVisible() and part.face.tex:find(path,1,true))
        assert(part.mask.allPoints==part.face and part.face.mask==part.mask)
        assert(part.face.point[4]==part.x and part.face.point[5]==0)
        assert(part.face:GetAlpha()==0)
        if part.side==1 then
            local intact=part.intact
            assert(intact and intact.parent==v.deck and intact:IsVisible() and intact:GetEffectiveAlpha()>0)
            assert(not intact.mask and intact.sublevel>part.face.sublevel)
            local palette=H.ui.paletteFor(v.deck)
            local mold=v.layout.hardware and palette.artwork..v.layout.hardware
                or palette.bare..H.deviceArtFiles[v.moldID or v.layoutID]
            if not v.layout.hardware and v.layout.family=="tartarus" and palette.artwork~="MintChocolate"
                and palette.artwork~="CookiesCream" and palette.artwork~="Smores" then
                mold=palette.artwork.."Sampler"
            end
            assert(intact.tex==part.face.tex)
            for j=1,4 do assert(intact.texCoord[j]==part.face.texCoord[j]) end
            if v.artworkMode~="keycaps" then
                assert(intact.tex==(v.layout.family=="tartarus" and H.ui.media or H.ui.compactMedia)..mold..".blp")
                assert(intact.texCoord[1]==part.l and intact.texCoord[2]==part.r)
            end
            assert(intact.point[4]==part.x and intact.point[5]==0)
        end
    end
    return board
end

local function checkBreak(board)
    assert(board.split)
    for i=1,board.used do
        local part=board.parts[i]
        assert((part.face.point[4]-part.x)*(part.side==1 and -1 or 1)>0 and part.face.point[5]<0)
        assert(part.face:GetAlpha()>0 and part.face:GetAlpha()<1)
        assert(not part.intact or not part.intact:IsVisible())
        assert(part.mask.texCoord[1]==part.l and part.mask.texCoord[2]==part.r)
    end
end

local function checkGone(board)
    assert(not board.owner)
    for _,part in ipairs(board.parts) do
        assert(not part.face:IsShown() and not part.face.tex and not part.mask.tex)
        assert(not part.intact or not part.intact:IsShown() and not part.intact.tex)
    end
end

-- Both expanded widths use the original art at its native key pitch.
-- The stationary deck and the fracture masks cover the full wider bar.
for _,id in ipairs({"ansi","right"}) do
    for _,mode in ipairs({"keycaps","outlined","actions","unwrapped","wrapped"}) do
        local world,C=login({layout=id,views={[id]={extendedKeys=true}},barArtwork=mode,wrapSide="both"})
        local v=view(C,C.viewSettings(id).widgets[1])
        local f=assert(enter(world))
        local reveal=assert(v.peeling)
        assert(v.layout.extended and v.layout.byID["="] and reveal.frame:IsVisible())
        local board=reveal.backing
        if C.hasChocolateArtwork(mode) then
            assert(not board)
        else
            assert(board.used==20)
            local area=0
            for i=1,board.used,2 do
                local part=board.parts[i]
                local uv=part.mask.texCoord
                local w=v.units*v.layout.width
                assert(math.abs(uv[1]-part.x/w)<.0001)
                assert(math.abs(uv[2]-(part.x+part.face:GetWidth())/w)<.0001)
                assert(uv[1]>=0 and uv[2]<=1.0001 and uv[3]>=0 and uv[4]<=1)
                assert(part.l>=0 and part.r<=1.0001 and part.r>part.l)
                area=area+(uv[2]-uv[1])*(uv[4]-uv[3])
            end
            assert(math.abs(area-1)<.0001)
            assert(board.parts[13].face.tex:find("BreakBacking"))
            assert(board.parts[19].face.tex:find("BreakBacking"))
        end
        update(f,.1,60)
        assert(not v.peeling)
        if board then checkGone(board) end
    end
end

-- Each bare style begins with intact stock. Legacy wrapper preferences cannot leave paper behind.
for _,mode in ipairs({"keycaps","outlined","actions"}) do
  for _,wrapped in ipairs({true,false}) do
    local bare=mode~="keycaps" and mode or nil
    env,H=login({layout="left",artwork=false,bareKeyStyle=bare,wrapped=wrapped,hudOpacity=.65,layerThemes={[2]="mint"}})
    base=view(H,H.viewSettings("left").widgets[1])
    assert(env.screenAlpha(base.root)==.65)
    env.event("PLAYER_ENTERING_WORLD",false,true)
    assert(env.screenAlpha(base.root)==.65)
    tick=assert(driver(env),mode.." should unwrap on login")
    repeat
        update(tick,.05)
        assert(env.screenAlpha(base.root)==.65)
    until base.peeling
    local p=assert(base.peeling)
    assert(p.removing and p.geometry=="LeftWW")
    assert((p.stock or base).headerPaper:IsVisible())
    assert(base.tiles[1].bareKeyStyle==bare and env.screenAlpha(p.frame)==.65)
    local board=checkBacking(base,p)
    local tile=base.tiles[1]
    local buttonPoint,facePoint=tile.point,tile.face.point
    board.parts[1].mask.loading=true
    update(tick,.1,3);assert(not p.run.ready and p.index==0)
    board.parts[1].mask.loading=false
    for _,phase in ipairs({1,12,24,36,46}) do
        while p.index<phase do update(tick,.02) end
        assert(p.index<47 and not board.split and #env.sounds==1)
        assert(env.screenAlpha(base.root)==.65 and env.screenAlpha(p.frame)==.65)
        assert(checkBacking(base,p)==board)
    end
    while not p.run.fractured do update(tick,.05) end
    update(tick,.05,8);checkBreak(board)
    assert(tile.point==buttonPoint and tile.face.point==facePoint and tile:IsVisible())
    assert(tile.cap:IsVisible()==(mode=="keycaps"))
    update(tick,.1,6);checkGone(board)
    assert(p.run.fractured and #env.sounds==2 and not base.peeling and not p.frame:IsVisible())
    assert(not base.shell:IsVisible() and not base.headerPaper:IsVisible() and not base.rollBody:IsVisible())
    assert(not base.cutLeft:IsVisible() and not base.endRight:IsVisible() and not base.leftStamp:IsVisible())
    assert(env.screenAlpha(base.root)==.65 and H.db.barArtwork==mode)
    local empty=H.hudAnchor("X",1)
    assert(not empty.hasKeyContent and empty.cap:IsVisible()==(mode=="keycaps"))
    assert((empty.slotRim and empty.slotRim:IsVisible() or false)==(mode=="outlined"))
    env.mods=1;env.event("MODIFIER_STATE_CHANGED")
    assert(base.peeling.removing and base.peeling.flavor=="MintChocolate")
    assert(checkBacking(base,base.peeling)==board)
    H.setWrapperAnimations(false)
    checkGone(board)
    assert(not base.peeling and not driver(env) and env.screenAlpha(base.root)==.65)
  end
end
for _,config in ipairs({{artwork=false,wrapperAnimations=false},{enabled=false},{wrapperAnimations=false}}) do
    env,H=login(config);enter(env)
    assert(not driver(env) and #env.sounds==0)
end
env,H=login({wrapSide="both"})
base=view(H,H.viewSettings("ansi").widgets[1])
env.event("LOADING_SCREEN_DISABLED");env.event("PLAYER_ENTERING_WORLD",true,false)
update(assert(driver(env)),.05);assert(base.peeling.geometry=="AnsiWW")
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
assert(not base.peeling and base.tiles[1]:IsVisible() and base.rollBody.alpha==1)
env.combat=false;env.event("PLAYER_REGEN_ENABLED");assert(not base.peeling)
-- New accounts get the introduction, then the choice. Only Classic peels.
local function skipIntro(env)
    env.advanceTimers(.5)
    assert(ChocolateBarsIntroduction:IsShown() and not driver(env))
    ChocolateBarsIntroduction:Hide()
    env.advanceTimers(.5)
end
env,H=login({});env.event("PLAYER_ENTERING_WORLD",true,false)
assert(not driver(env) and #env.sounds==0)
skipIntro(env)
H.editor.presetWindow.apply.scripts.OnClick()
assert(driver(env))
for index=2,4 do
    env,H=login({});env.event("PLAYER_ENTERING_WORLD",true,false)
    skipIntro(env)
    H.editor.presetWindow.cards[index].scripts.OnClick()
    H.editor.presetWindow.apply.scripts.OnClick()
    assert(not driver(env) and #env.sounds==0)
end
-- Existing profiles still start their reveal on world entry.
env,H=login({version=2});env.combat=true;env.event("PLAYER_ENTERING_WORLD")
assert(not driver(env))
env,H=login({version=2});enter(env)
base=view(H,H.viewSettings("ansi").widgets[1]);assert(base.peeling)
env.event("PLAYER_LEAVING_WORLD")
assert(not base.peeling and not driver(env))
env,H=login({version=2});env.event("PLAYER_ENTERING_WORLD",false,true)
env.event("PLAYER_LEAVING_WORLD");assert(not driver(env))
env,H=login({version=2});env.event("LOADING_SCREEN_ENABLED");env.event("PLAYER_ENTERING_WORLD",true,false)
env.event("PLAYER_REGEN_DISABLED");env.event("LOADING_SCREEN_DISABLED");assert(not driver(env))
env,H=login({version=2});env.event("LOADING_SCREEN_DISABLED");env.event("PLAYER_ENTERING_WORLD",true,false)
base=view(H,H.viewSettings("ansi").widgets[1])
tick=assert(driver(env));update(tick,.05);assert(base.peeling)
base.peeling.strips[1].loading=true;update(tick,.1,60)
assert(not base.peeling and not driver(env) and base.rollBody.alpha==1 and base.leftStamp:GetAlpha()==1 and #env.sounds==0)

-- Muting sound does not interrupt the picture. Skipping the picture should
-- restore the resting spiral at once, with future flavor switches still tracked.
env,H=login({soundEffects=false,tearVolume=.25,breakVolume=.7})
tick=enter(env);base=view(H,H.viewSettings("ansi").widgets[1])
update(tick,.1,18)
assert(base.peeling.index>0 and #env.sounds==0)
H.setWrapperAnimations(false)
assert(not base.peeling and not driver(env) and base.rollBody:IsShown() and base.rollBody:GetAlpha()>0)
H.setFlavor(nil,nil,"ruby")
assert(not base.peeling and #env.sounds==0)
local settings=CopyTable(H.db)
env,H=login(settings);enter(env);base=view(H,H.viewSettings("ansi").widgets[1])
assert(not base.peeling and not H.db.soundEffects and not H.db.wrapperAnimations)
assert(H.db.tearVolume==.25 and H.tearSliderValue()==.5 and H.db.breakVolume==.7)
H.setBarSounds(true);H.setWrapperAnimations(true);H.refreshHUDPeels()
assert(not base.peeling and #env.sounds==0)
H.setFlavor(nil,nil,"mint");tick=assert(driver(env));update(tick,.1,16)
assert(base.peeling.index>0 and #env.sounds==1 and env.sounds[1].path==H.ui.media.."WrapperTear-Paper01-V25.ogg")
H.setBarSounds(false);assert(env.sounds[1].stopFade and base.peeling)
env,H=login({version=2});env.event("PLAYER_ENTERING_WORLD",false,true)
assert(driver(env));H.setWrapperAnimations(false);assert(not driver(env) and #env.sounds==0)

-- A visible appearance preview and any affected HUD bars share one reveal.
env,H=login({layout="left"});tick=enter(env);update(tick,.1,36)
base=view(H,H.viewSettings("left").widgets[1])
H.openEditor();local E=H.editor
local function click(b) b.scripts.OnClick(b) end
local function chooseStyle(field,label)
    if field~="theme" and E.tab~="global" then click(E.globalTab) end
    local control=field=="artwork" and E.bg or E.flavorRow.choice
    assert(control:IsVisible())
    click(control)
    for _,row in ipairs(E.menuRows) do
        if row:IsVisible() and row.caption:GetText()==label then click(row);return end
    end
    error(label)
end
click(E.globalTab)
local preview=E.previewArt
assert(not preview.peeling)
do
    local replay=E.previewReplay
    assert(replay:IsVisible() and replay:GetParent()==E.previewBox and replay.point[1]=="BOTTOMRIGHT")
    click(replay)
    local first=assert(preview.peeling)
    assert(first.index==0 and first.run==base.peeling.run and replay:GetFrameLevel()>first.frame:GetFrameLevel())
    update(tick,.1,16); assert(first.index>0)
    click(replay); assert(preview.peeling.index==0 and preview.peeling.run~=first.run and preview.peeling.run==base.peeling.run)
end
chooseStyle("theme","Peppermint Bark")
assert(preview.peeling.flavor=="PeppermintBark" and preview.peeling.run==base.peeling.run)
local sounds=#env.sounds
update(tick,.1,15)
assert(preview.peeling.index==base.peeling.index and #env.sounds==sounds+1)
local reveal=preview.peeling;H.refreshEditor();assert(preview.peeling==reveal)
do
    local hud=base.peeling; assert(hud.index>0)
    click(E.previewReplay)
    assert(preview.peeling.run~=hud.run and preview.peeling.index==0 and base.peeling.run==preview.peeling.run and base.peeling.index==0)
end
chooseStyle("artwork","Both ends wrapped")
assert(preview.peeling.geometry=="LeftWW" and preview.peeling.index==0 and preview.peeling.run==base.peeling.run)
chooseStyle("artwork","Unwrapped")
assert(preview.peeling.removing and preview.peeling.geometry=="LeftWW" and preview.peeling.run==base.peeling.run)
local beforeUnwrapSounds=#env.sounds
while not preview.peeling.run.fractured do update(tick,.03) end
update(tick,.10,3)
checkWithdrawal(H,preview); checkWithdrawal(H,base)
update(tick,.1,6)
assert(#env.sounds==beforeUnwrapSounds+2 and env.sounds[#env.sounds].path:find("BarBreak",1,true),"HUD and Settings share one tear and one fracture")
assert(base.peeling.bite and preview.peeling.bite)
update(tick,.1,4)
assert(#env.sounds==beforeUnwrapSounds+3 and env.sounds[#env.sounds].path:find("BarCrunch",1,true))
assert(not preview.peeling and not base.peeling and not preview.rollBody:IsShown() and not base.rollBody:IsShown())
chooseStyle("artwork","Both ends wrapped")
assert(preview.peeling.geometry=="LeftWW" and preview.peeling.run==base.peeling.run)
chooseStyle("artwork","Right wrapped")
assert(preview.peeling.geometry=="LeftWW" and preview.peeling.ends[1].breakEnd=="left" and preview.peeling.run==base.peeling.run)
reveal=preview.peeling;chooseStyle("artwork","Right wrapped");assert(preview.peeling==reveal)
click(E.controlTab);assert(not preview.peeling and base.peeling)
click(E.globalTab);click(E.sectionButtons.effects);click(E.peelToggle);assert(not base.peeling)
click(E.sectionButtons.appearance)
chooseStyle("theme","Milk Chocolate");assert(not preview.peeling and not base.peeling)
do
    chooseStyle("artwork","Actions only")
    H.setBarSounds(false); local before=#env.sounds
    click(E.previewReplay); assert(preview.peeling.removing and preview.peeling.backing and base.peeling.backing and preview.peeling.run==base.peeling.run)
    update(tick,.1,45)
    assert(not preview.peeling and not H.db.wrapperAnimations and not base.peeling and #env.sounds==before)
    env.combat=true; click(E.previewReplay); assert(not preview.peeling and not base.peeling and E.notice:find("after combat"))
    env.combat=false; click(E.previewReplay); assert(preview.peeling and E.notice=="")
    click(E.controlTab); assert(not preview.peeling and not E.previewReplay:IsVisible())
    click(E.globalTab); chooseStyle("artwork","Right wrapped"); H.setBarSounds(true)
end
click(E.sectionButtons.effects);click(E.peelToggle);click(E.widgetTab)
click(E.widgetRows[1]);assert(not preview.peeling)
click(E.styleTarget)
for _,row in ipairs(E.menuRows) do if row:IsVisible() and row.caption:GetText()=="Shift layer" then click(row);break end end
assert(E.styleLayer==2)
base.settings.opacity=.55;H.applyAppearance()
chooseStyle("theme","Espresso Truffle")
assert(env.screenAlpha(base.root)==.55,"a settings-only peel leaves HUD opacity alone")
assert(preview.peeling.flavor=="Espresso" and not base.peeling,"an inactive layer should animate only in its preview")
assert(E.previewReplay:IsVisible())
click(E.previewReplay); assert(preview.peeling.flavor=="Espresso" and preview.peeling.index==0)
assert(base.peeling.run==preview.peeling.run and base.peeling.flavor=="Chocolate" and base.displayLayer==1)
click(E.layoutPage); assert(not E.previewReplay:IsVisible() and not preview.peeling)
click(E.stylePage); click(E.previewReplay); assert(preview.peeling)
E.panel:Hide();assert(not preview.peeling and base.peeling)
update(tick,.1,45); assert(not base.peeling and env.screenAlpha(base.root)==.55)
-- Replaying while the login reveal settles must not enroll a HUD frame twice.
env,H=login({layout="left"})
base=view(H,H.viewSettings("left").widgets[1])
base.settings.opacity=.65; H.applyAppearance()
env.event("PLAYER_ENTERING_WORLD",false,true); tick=assert(driver(env))
H.openEditor(); E=H.editor; click(E.globalTab); click(E.previewReplay)
do
    local run=base.peeling.run
    update(tick,.05,8); assert(base.peeling.run==run and E.previewArt.peeling.run==run)
    update(tick,.1,42); assert(not base.peeling and env.screenAlpha(base.root)==.65)
    -- The same driver stays alive for the independent visual rebound.
    update(tick,.1,5); assert(not driver(env) and not base.biteMotion and not E.previewArt.biteMotion)
end
-- A hidden HUD stays hidden while the settings preview still plays.
click(E.globalTab); click(E.sectionButtons.actions); click(E.enabled)
click(E.previewReplay); assert(E.previewArt.peeling and not base.peeling and not base.root:IsShown())
E.panel:Hide(); assert(not E.previewArt.peeling)
-- Choose the same flavor on different devices using the actual device menu.
-- The new HUD may require additional pooled frames and a joined or loose thumb.
env,H=login({layout="left",theme="peppermintbark"})
tick=enter(env);update(tick,.1,36);H.openEditor();E=H.editor;click(E.globalTab)
local function chooseDevice(id)
    click(E.globalTab)
    click(E.device)
    for _,option in ipairs(E.menuRows) do
        if option:IsVisible() and option.caption:GetText()==(id=="tartarus" and "Tartarus V2" or H.layouts[id].name) then click(option);return end
    end
    error("Missing device "..id)
end
local function deviceReveal(id,edition)
    local hud=assert(view(H,H.viewSettings(id).widgets[1]).peeling)
    local settings=assert(E.previewArt.peeling)
    assert(usesPrint(H,hud,edition,"PeppermintBark"))
    assert(settings.inkPath==hud.inkPath and settings.inkUV==hud.inkUV and settings.run==hud.run and hud.index==0 and settings.index==0)
    return hud
end
chooseDevice("right");local rightPeel=deviceReveal("right","Right")
update(tick,.1,17);assert(rightPeel.index>0)
chooseDevice("right");assert(E.previewArt.peeling.run==rightPeel.run and rightPeel.index>0)
chooseDevice("tartarus");local refillPeel=deviceReveal("tartarus","Full")
assert(refillPeel.sheetThumb and not refillPeel.sheetThumb.peeling)
chooseDevice("ansi");local fullPeel=deviceReveal("ansi","Full")
assert(not refillPeel.lid:IsShown() and not fullPeel.lid)
update(tick,.1,40)
H.setWrapperAnimations(false);chooseDevice("left")
assert(not E.previewArt.peeling and not view(H,H.viewSettings("left").widgets[1]).peeling)
H.setWrapperAnimations(true)
env.combat=true;env.event("PLAYER_REGEN_DISABLED");chooseDevice("tartarus")
assert(H.pending and H.live.layout==H.layouts.left and not E.previewArt.peeling)
env.combat=false;env.event("PLAYER_REGEN_ENABLED");deviceReveal("tartarus","Full")
H.setThumbMode("detached");chooseDevice("left");chooseDevice("tartarus")
local tartarus=H.viewSettings("tartarus")
assert(view(H,tartarus.widgets[1]).peeling.lid.tex:match("SamplerLid%.blp$"))
assert(usesPrint(H,view(H,tartarus.thumb).peeling,"Thumb"))
chooseStyle("artwork","Unwrapped");chooseDevice("right")
assert(H.presentation("tartarus")=="unwrapped")
chooseStyle("artwork","Unwrapped")
assert(deviceReveal("right","Right").removing)
H.db.barArtwork="keycaps"; assert(H.apply()); chooseDevice("ansi")
assert(H.presentation("right")=="keycaps")
chooseStyle("artwork","Keycaps only")
local bareReveal=deviceReveal("ansi","Full")
assert(bareReveal.removing and E.previewArt.peeling.removing)
local previewBacking=checkBacking(E.previewArt,E.previewArt.peeling)
update(tick,.1,45)
assert(not E.previewArt.peeling and not E.previewArt.shell:IsVisible() and not E.previewArt.rollBody:IsVisible())
checkGone(previewBacking)

-- WoW composites a clipped subtree at the clip's own level. Its outside
-- level and the paper inside must both clear every key drawn under the sheet.
local function coverAboveKeys(v,tiles)
    local clip=v.peelRegions.clip
    local sheet=v.peeling.frame
    assert(sheet:GetParent()==clip)
    for _,key in ipairs(tiles) do
        for _,paint in ipairs({key.face,key.cd,key.lockout,key.legend:GetParent(),key.proc,key.activeGlow,key.castBar}) do
            assert(math.min(clip:GetFrameLevel(),sheet:GetFrameLevel())>paint:GetFrameLevel(),
                "The wrapper draws below a key's icon, cooldown, legend or combat feedback")
        end
    end
end

-- Match the four snapped layers in the HUD. A missing outer cuff changes
-- only the tear. The label's position, scale, color and clock are shared.
for _,device in ipairs({"left","right","ansi"}) do
    env,H=login({layout=device,theme="peanutbutter",wrapSide="left",
        titleBars=device=="left" and "hidden" or device=="right" and "hover" or "always"})
    local group=H.viewSettings(device)
    for _,layer in ipairs({2,3,5}) do
        assert(H.toggleWidgetLayer(group,H.addWidget(device),layer))
    end
    assert(H.apply())
    local row={}
    for i,widget in ipairs(group.widgets) do
        row[i]=view(H,widget)
        if i>1 then
            local place=H.viewPosition(row[i])
            place.dockTo,place.dockSide=row[i-1].settings.id,1
        end
    end
    H.positionBars();H.refreshHUD(true)
    -- The shared wrapper must also clear a neighbor raised above the first deck.
    row[#row].deck:SetFrameLevel(row[1].deck:GetFrameLevel()+16)
    tick=enter(env)
    local cover=row[1].peeling
    local pitch=row[1].layout.dockPitch/row[1].layout.wrapWidth
    for i,v in ipairs(row) do
        local p=assert(v.peeling)
        assert(p.run==cover.run and p.groupFirst==row[1] and p.groupLast==row[4])
        for _,member in ipairs(row) do coverAboveKeys(v,member.tiles) end
        if i>1 then
            assert(p.frame:GetFrameLevel()>row[i-1].peeling.frame:GetFrameLevel())
            assert(v.peelRegions.clip:GetFrameLevel()>row[i-1].peelRegions.clip:GetFrameLevel())
        end
        assert(usesPrint(H,p,"Panorama","PeanutButter") and p.printPath==H.ui.media.."PeanutButterJacket.blp")
        assert(p.alpha==1 and p.inkBox[2]==cover.inkBox[2] and p.inkBox[4]==cover.inkBox[4])
        for _,edge in ipairs({1,3}) do
            assert(math.abs(p.inkBox[edge]+(i-1)*pitch-cover.inkBox[edge])<1e-8)
        end
        assert(p.inkOffset==(i-1)*pitch)
        checkSheet(p,(i-1)*pitch,1+3*pitch)
        assert(p.paperU==(i>1 and .5 or 0) and p.paperV==(i<#row and .5 or 0))
        for n=1,p.used do
            local strip=p.strips[n]
            if strip.ink:IsShown() then
                local u=(strip.ink.texCoord[1]-p.inkUV[1])/(p.inkUV[2]-p.inkUV[1])
                assert(math.abs(p.inkBox[1]+u*(p.inkBox[3]-p.inkBox[1])-strip.ink.point[4]/p.frame:GetWidth())<1e-8)
            end
        end
    end
    if device=="left" then
        local width=(cover.inkBox[3]-cover.inkBox[1])/(1+3*pitch)
        assert(width>.75 and width<1, "the four-bar cover must use most of the closed sheet")
    end
    assert(row[4].peeling.geometry:sub(-2)=="JW" and row[4].peeling.ends[1].breakEnd=="right")
    update(tick,.1,19);assert(#env.sounds==1 and cover.index>0 and row[4].peeling.index==cover.index)
    env.setWrapEnds(H,"right")
    local new=row[4].peeling
    assert(new.geometry:sub(-2)=="JW" and new.groupFirst==row[1] and new.index==0)
    for k=1,4 do assert(row[1].peeling.inkBox[k]==cover.inkBox[k]) end
    update(tick,.1,15)
    local neighbor=row[1].peeling
    H.setFlavor(row[4].settings,nil,"dark")
    assert(row[1].peeling==neighbor and neighbor.groupLast==row[3] and not row[4].peeling.groupFirst)
    local edition=({ansi="Full",left="Half",right="Right"})[device]
    assert(usesPrint(H,row[4].peeling,edition))
    for i,v in ipairs(row) do
        local p=v.peeling
        if i<4 then assert(p.groupFirst==row[1] and p.inkOffset==(i-1)*pitch) end
        assert(p.alpha==1)
        for k=1,4 do assert(H.peelPaper[p.geometry].ink[k]==H.peelPaper[neighbor.geometry].ink[k]) end
    end
    env.setWrapEnds(H,"left")
    for k=1,4 do assert(H.peelPaper[row[4].peeling.geometry].ink[k]==H.peelPaper[neighbor.geometry].ink[k]) end
    H.setFlavor(row[4].settings,nil,nil)
    for _,v in ipairs(row) do assert(v.peeling.groupLast==row[4] and v.peeling.run==row[1].peeling.run) end
    if device=="left" then
        H.selectTheme("ube")
        local v=row[2]
        local p=assert(v.peeling)
        assert(usesPrint(H,p,"Panorama","Ube") and not v.peelRegions.clip.clipsChildren
            and v.headerPaper:IsVisible() and v.header:IsVisible())
        local function paperOver(key)
            local x=(key.x+key.w/2)*v.units
            local y=(key.y+key.h/2+H.wrapperHeaderHeight)*v.units
            for n=1,p.used do
                local strip=p.strips[n]
                local left,top=strip.point[4],-strip.point[5]
                if x>=left and x<left+strip:GetWidth() and y>=top and y<top+strip:GetHeight() then return true end
            end
            return false
        end
        local first,last=v.layout.keys[1],v.layout.keys[#v.layout.keys]
        assert(p.index==0 and paperOver(first) and paperOver(last))
        for n=1,48 do
            update(tick,.05)
            if not paperOver(first) then break end
        end
        assert(not paperOver(first) and paperOver(last) and p.foil:IsVisible())
        coverAboveKeys(v,v.tiles)
    end
    env.setArtwork(H,"unwrapped")
    for _,v in ipairs(row) do
        assert(v.peeling.removing and v.peeling.groupFirst==row[1] and v.peeling.groupLast==row[4])
    end
    env.setArtwork(H,"wrapped")
    assert(row[4].peeling.groupFirst==row[1])
    H.viewPosition(row[4]).dockTo=nil;H.positionBars();H.refreshHUD(true)
    H.setFlavor(nil,nil,"ruby")
    assert(row[1].peeling.groupLast==row[3] and not row[4].peeling.groupFirst)
end

-- A bare snapped row shares its sheet, including the attached Tartarus thumb.
for _,device in ipairs({"right","tartarus","tartarusPro","tartarusV2Pro"}) do
    env,H=login({layout=device,artwork=false,bareKeyStyle="outlined",wrapped=true,tartarusWheel=false})
    group=H.viewSettings(device); second=H.addWidget(device)
    H.toggleWidgetLayer(group,second,2)
    assert(H.apply())
    base,shift=view(H,group.widgets[1]),view(H,second)
    local pos=H.viewPosition(shift); pos.dockTo,pos.dockSide=base.settings.id,1
    H.positionBars(); H.refreshHUD(true)
    tick=enter(env)
    a,b=assert(base.peeling),assert(shift.peeling)
    assert(a.removing and b.removing and a.run==b.run and a.groupLast==shift and b.groupFirst==base)
    coverAboveKeys(base,base.tiles)
    local board=checkBacking(base,a)
    local nextBoard=checkBacking(shift,b)
    local thumbBoard
    if group.thumb then
        thumbBoard=checkBacking(view(H,group.thumb),b,true)
        local d=H.layouts[device]
        if base.layout.atlasSkip then
            assert(board.parts[3].l==(base.layout.atlasCut+base.layout.atlasSkip)/d.width)
        else
            assert(board.parts[1].mask.tex:match("BreakSamplerV2ProTop$"))
        end
        assert(thumbBoard.parts[1].l==d.thumbBar.atlasOffset/d.width)
        local thumb=view(H,group.thumb)
        assert(a.sheetThumb==thumb and thumb.coveredRefill==a and not thumb.peeling)
        assert(not thumb.headerPaper:IsVisible() and b.stock.thumbPaper:IsVisible())
        assert(a.frame:GetWidth()==(2*base.layout.width+thumb.layout.width)*base.units)
        coverAboveKeys(base,thumb.tiles)
    end
    while not a.run.fractured do update(tick,.05) end
    update(tick,.05,8);checkBreak(board);checkBreak(nextBoard)
    if thumbBoard then
        checkBreak(thumbBoard)
    end
    env.combat=true; env.event("PLAYER_REGEN_DISABLED")
    assert(not driver(env) and not base.peeling and not shift.peeling and not a.frame:IsVisible())
    assert(not base.headerPaper:IsVisible() and not shift.rollBody:IsVisible() and not base.captionStock)
    checkGone(board);checkGone(nextBoard)
    if thumbBoard then checkGone(thumbBoard) end
end

-- With animations disabled, all five modes go straight to their final appearance.
for _,device in ipairs({"ansi","left","right","tartarus"}) do
    env,H=login({layout=device,wrapperAnimations=false,titleBars="hidden"})
    if device=="tartarus" then H.setThumbMode("detached") end
    group=H.viewSettings(device)
    for _,mode in ipairs({"wrapped","unwrapped","keycaps","outlined","actions"}) do
        env.setArtwork(H,mode)
        for _,side in ipairs({"left","right","both"}) do
            env.setWrapEnds(H,side)
            local function check(v)
                assert(not v.peeling and not v.header:IsVisible())
                assert(v.shell:IsVisible()==(mode=="wrapped" and (not v.layout.rows or side~="right")))
                assert(v.sculpture.base:IsVisible()==(mode=="wrapped" or mode=="unwrapped"))
                assert(v.headerPaper:IsVisible()==(mode=="wrapped") and v.rollBody:IsVisible()==(mode=="wrapped"))
                assert(v.wrappedLeft==(mode=="wrapped" and side~="right"))
                assert(v.wrappedRight==(mode=="wrapped" and side~="left"))
            end
            check(view(H,group.widgets[1]))
            if device=="tartarus" then check(view(H,group.thumb)) end
        end
    end
end

-- The thumb keeps its own flavor under the shared sheet and releases its
-- decorations when detached, hidden or replaced by another artwork mode.
env,H=login({layout="tartarus",artwork=false})
group=H.viewSettings("tartarus")
H.setFlavor(group.thumb,nil,"espresso")
tick=enter(env)
base=view(H,group.widgets[1])
local thumbView=view(H,group.thumb)
local thumbBacking=checkBacking(thumbView,base.peeling,true)
assert(thumbBacking.flavor=="Espresso" and thumbBacking.parts[1].face.tex:match("EspressoBreakBacking%.blp$"))
H.setThumbMode("detached"); update(tick,.05)
H.selectTheme("mint");H.setFlavor(group.thumb,nil,"ruby")
local loose=assert(thumbView.peeling)
assert(checkBacking(thumbView,loose)==thumbBacking and thumbBacking.flavor=="Ruby")
H.setThumbMode("hidden");update(tick,.05);checkGone(thumbBacking)
H.db.barArtwork="actions";H.apply()
checkBacking(base,assert(base.peeling))
H.db.barArtwork="wrapped";H.apply()
assert(not base.peeling.backing)
checkGone(base.breakBacking)
H.finishWrapperPeels()

-- Adjacent matching flavors share a printed cover, even when the same flavor
-- appears again beyond a different bar. Exercise both paper renderers.
for _,device in ipairs({"left","right","ansi","tartarus"}) do
    env,H=login({layout=device,theme="peppermintbark",wrapSide="left",bites=false})
    group=H.viewSettings(device)
    for _,layer in ipairs({2,3,5}) do assert(H.toggleWidgetLayer(group,H.addWidget(device),layer)) end
    H.setFlavor(group.widgets[3],nil,"white")
    assert(H.apply())
    local row={}
    for i,bar in ipairs(group.widgets) do
        row[i]=view(H,bar)
        if i>1 then
            local pos=H.viewPosition(row[i])
            pos.dockTo,pos.dockSide=row[i-1].settings.id,1
        end
    end
    H.positionBars(); H.refreshHUD(true)
    tick=enter(env)
    local function expectSheet(first,last)
        local a=row[first].peeling
        for i=first,last do
            local p=assert(row[i].peeling)
            assert(p.run==a.run and p.flavor==a.flavor and p.index==a.index)
            assert(p.groupFirst==(first<last and row[first] or nil))
            assert(p.groupLast==(first<last and row[last] or nil))
            assert(p.sheetCount==last-first+1)
            if p.lid then
                assert(p.sheetLeader==row[first] and p.lid:IsShown()==(i==first))
            elseif first<last then
                local pitch=row[i].layout.dockPitch/row[i].layout.wrapWidth
                assert(p.inkOffset==(i-first)*pitch and p.inkPath==a.inkPath)
                for _,side in ipairs({1,3}) do assert(math.abs(p.inkBox[side]+p.inkOffset-a.inkBox[side])<1e-8) end
            else assert(not p.inkBox and not p.inkOffset) end
        end
        if a.lid then
            local thumb=last==4 and view(H,group.thumb) or nil
            assert(a.sheetThumb==thumb)
            local width=(last-first+1)*H.refill.width+(thumb and H.thumbBar.width or 0)
            assert(math.abs(a.frame:GetWidth()-width*row[first].units)<.001)
            if thumb then assert(thumb.coveredRefill==a) end
        end
    end
    expectSheet(1,2); expectSheet(3,3); expectSheet(4,4)
    assert(row[1].peeling.inkUV~=H.brandCells.Panorama)
    if device=="ansi" then assert(usesPrint(H,row[1].peeling,"Banner") or usesPrint(H,row[1].peeling,"Wide")) end
    assert(row[1].peeling.flavor==row[4].peeling.flavor and row[1].peeling.flavor~=row[3].peeling.flavor)
    update(tick,.1,19)
    local original=row[1].peeling
    -- Two independent pairs. Replaying the edited pair leaves the first moving.
    H.setFlavor(row[4].settings,nil,"white")
    expectSheet(1,2); expectSheet(3,4)
    assert(row[1].peeling==original and original.index>0 and row[3].peeling.index==0)
    update(tick,.1,45)
    H.openEditor(); E=H.editor; click(E.widgetTab); click(E.widgetRows[2]); click(E.previewReplay)
    expectSheet(1,2); assert(not row[3].peeling and not row[4].peeling)
    assert(row[2].peeling.run==E.previewArt.peeling.run)
    click(E.globalTab); click(E.previewReplay)
    expectSheet(1,2); expectSheet(3,4)
    for _,bar in ipairs(row) do assert(bar.peeling.run==E.previewArt.peeling.run) end
    local soundsBefore=#env.sounds
    E.panel:Hide(); update(tick,.1,45)
    assert(#env.sounds==soundsBefore+2 and not E.previewArt.peeling)
    -- Edit an interior bar while all bars are at rest. Only its matching
    -- neighbors replay, including those to the right of the changed bar.
    H.setFlavor(row[2].settings,nil,"white")
    assert(not row[1].peeling); expectSheet(2,4)
    H.setFlavor(row[3].settings,nil,nil)
    expectSheet(2,2); expectSheet(3,3); expectSheet(4,4)
    H.setFlavor(row[2].settings,nil,nil)
    expectSheet(1,3); expectSheet(4,4)
    -- Restoring the last flavor joins the whole row again.
    H.setFlavor(row[4].settings,nil,nil); expectSheet(1,4)
    assert(usesPrint(H,row[1].peeling,"Panorama"))
    if device=="tartarus" then
        local owner=row[1].peeling
        H.setFlavor(group.thumb,nil,"white")
        assert(row[1].peeling==owner and usesPrint(H,owner,"Banner") and owner.samplerPrint.ink.tex==owner.inkPath)
        H.setFlavor(group.thumb,nil,nil)
        assert(row[1].peeling==owner and usesPrint(H,owner,"Panorama") and owner.samplerPrint.ink.tex==owner.inkPath)
    end
    update(tick,.1,40)
    for _,v in ipairs(row) do assert(not v.peeling) end
    if device=="tartarus" then assert(not view(H,group.thumb).coveredRefill) end
end

-- All bars, including detached ones, keep global opacity during any HUD
-- peel. Restore per-bar opacity and the current modifier when it ends.
env,H=login({layout="left",inactive=.25,inactiveCues={fade=true}})
group=H.viewSettings("left")
second=H.addWidget("left");assert(H.toggleWidgetLayer(group,second,2))
local third=H.addWidget("left");assert(H.toggleWidgetLayer(group,third,3))
group.widgets[1].opacity,second.opacity,third.opacity=.45,.65,.8
assert(H.apply())
base,shift=view(H,group.widgets[1]),view(H,second)
local bare=view(H,third)
local function barAlpha(v,root,layer)
    assert(env.screenAlpha(v.root)==root)
    assert(v.shell:GetAlpha()==1 and v.headerPaper:GetAlpha()==1 and v.tiles[1].face:GetAlpha()==layer)
    assert(v.header:GetAlpha()==1)
    if v.peeling then
        for _,copy in pairs(v.peeling.stamps) do assert(copy:GetAlpha()==v.header:GetAlpha()) end
        assert(v.peeling.alpha==1)
    end
end
barAlpha(base,.45,1);barAlpha(shift,.65,.25);barAlpha(bare,.8,.25)
env.event("PLAYER_ENTERING_WORLD",false,true)
tick=assert(driver(env))
for _,v in ipairs({base,shift,bare}) do barAlpha(v,1,1) end
update(tick,.1,23);assert(base.peeling and shift.peeling and bare.peeling)
H.setFlavor(second,nil,"ruby")
second.opacity=.55;H.applyAppearance()
env.mods=1;env.event("MODIFIER_STATE_CHANGED")
update(tick,.1,26)
assert(not base.peeling and shift.peeling and not bare.peeling)
for _,v in ipairs({base,shift,bare}) do barAlpha(v,1,1) end
update(tick,.1,16)
barAlpha(base,.45,.25);barAlpha(shift,.55,1);barAlpha(bare,.8,.25)
H.setFlavor(second,nil,"mint")
assert(shift.peeling);barAlpha(bare,1,1)
env.combat=true;env.event("PLAYER_REGEN_DISABLED")
barAlpha(base,.45,.25);barAlpha(shift,.55,1);barAlpha(bare,.8,.25)
assert(not shift.peeling)
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
H.setFlavor(second,nil,"dark");barAlpha(bare,1,1)
H.setHUDOpacity(.5);barAlpha(bare,.5,1);barAlpha(shift,.5,1)
H.setWrapperAnimations(false);barAlpha(bare,.4,.25);barAlpha(shift,.275,1)

-- Select every shipping print through the real theme and layout entry points.
for _,device in ipairs({"ansi","left","right"}) do
    env,H=login({layout=device})
    base=view(H,H.viewSettings(device).widgets[1]);tick=enter(env)
    local edition=({ansi="Full",left="Half",right="Right"})[device]
    for _,palette in ipairs(H.ui.themeOrder) do
        H.setFlavor(nil,nil,palette.id)
        assert(usesPrint(H,base.peeling,edition,palette.artwork) and base.peeling.visibleInk.tex==base.peeling.inkPath)
        update(tick,.1,17)
        assert(base.peeling.index>0)
    end
    assert(#env.sounds==#H.ui.themeOrder)
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    assert(not base.peeling and env.sounds[#env.sounds].stopFade)
end
-- An unwrapped bar starts as a whole package on the same playable keyboard.
-- The fracture follows the tear, and only the loose mold and paper move.
for _,device in ipairs({"left","right","ansi"}) do
    env,H=login({layout=device,wrapped=false,wrapSide="left",breakVolume=.35,bites=false})
    base=view(H,H.viewSettings(device).widgets[1])
    local key=base.tiles[1]
    local keyX,keyY=key.point[4],key.point[5]
    local oldHeaderLevel=base.header:GetFrameLevel()
    tick=enter(env)
    local p=assert(base.peeling)
    local s=assert(p.stock)
    assert(not p.backing,"a chocolate bar keeps its mold when only the wrapper comes off")
    assert(p.geometry==(device=="ansi" and "AnsiWW" or "LeftWW") and p.removing)
    assert(s.shell:IsShown() and s.endRight:IsShown() and s.headerPaper:IsShown())
    assert(s.shell.mask==s.leftMask and s.endRight.mask==s.rightMask)
    assert(s.leftStamp:IsShown() and s.rightStamp:IsShown() and s.leftStamp.tex==s.rightStamp.tex)
    assert(base.captionStock==s and base.header:GetFrameLevel()>p.frame:GetFrameLevel())
    -- Test readiness on a fresh run, before it has presented a loaded frame.
    H.setFlavor(nil,nil,"espresso")
    p=base.peeling;assert(s==p.stock)
    s.rightMask.loading=true
    update(tick,.1,18);assert(p.index==0 and #env.sounds==0)
    s.rightMask.loading=false
    update(tick,.1,15)
    assert(p.index>0 and #env.sounds==1 and env.sounds[1].path:find("WrapperTear",1,true))
    while not p.run.fractured do update(tick,.03) end
    assert(p.index==47 and p.foil:IsVisible() and p.foil:GetAlpha()==1)
    assert(#env.sounds==2 and env.sounds[2].path==H.ui.media.."BarBreak-Foley01-V35.ogg")
    update(tick,.05,2)
    assert(s.leftAnchor.point[4]<0 and s.rightAnchor.point[4]>0)
    assert(not base.captionStock and base.header:GetFrameLevel()==oldHeaderLevel)
    update(tick,.1,2)
    checkWithdrawal(H,base)
    local left,right,top,coil,alpha=s.leftAnchor.point[4],s.rightAnchor.point[4],s.deck.point[5],p.frame.point[5],p.frame:GetAlpha()
    update(tick,.1,3)
    checkWithdrawal(H,base)
    assert(s.leftAnchor.point[4]<left and s.rightAnchor.point[4]>right and s.deck.point[5]>top)
    assert(p.frame.point[5]<coil and p.frame:GetAlpha()<alpha)
    assert(key:IsVisible() and key.point[4]==keyX and key.point[5]==keyY)
    update(tick,.1,4)
    assert(not base.peeling and not p.frame:IsShown() and not base.rollBody:IsShown())
    for _,tex in ipairs(s.textures) do assert(not tex:IsShown()) end
    assert(base.tiles[1]==key and #env.sounds==2)
    H.setFlavor(nil,nil,"ruby")
    assert(base.peeling.stock==s and base.peeling.frame:GetAlpha()==1)
    for _,anchor in ipairs({s.leftAnchor,s.rightAnchor,s.deck}) do
        assert(anchor.point[2]==base.deck and anchor.point[4]==0 and anchor.point[5]==0)
    end
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    assert(not base.peeling and not base.captionStock and base.header:GetFrameLevel()==oldHeaderLevel)
    assert(not s.headerPaper:IsShown() and #env.sounds==2)
end

env,H=login({layout="left",wrapped=false,bites=false})
group=H.viewSettings("left")
second=H.addWidget("left");assert(H.toggleWidgetLayer(group,second,2))
assert(H.apply())
base,shift=view(H,group.widgets[1]),view(H,second)
place=H.viewPosition(shift);place.dockTo,place.dockSide=base.settings.id,1
H.positionBars();H.refreshHUD(true);tick=enter(env)
assert(base.peeling.geometry=="LeftWJ" and shift.peeling.geometry=="LeftJW")
assert(base.peeling.groupLast==shift and base.peeling.stock.shell:IsShown() and not base.peeling.stock.endRight:IsShown())
assert(shift.peeling.stock.endRight:IsShown() and not shift.peeling.stock.shell:IsShown())
while not base.peeling.run.fractured do update(tick,.03) end
update(tick,.1,3)
checkWithdrawal(H,base); checkWithdrawal(H,shift)
assert(base.peeling.stock.deck.point[5]==shift.peeling.stock.deck.point[5])
update(tick,.1,6)
assert(not base.peeling and not shift.peeling and #env.sounds==2)
for _,config in ipairs({{soundEffects=false},{tearVolume=0,breakVolume=0,crunchVolume=0}}) do
    config.wrapped=false
    env,H=login(config);tick=enter(env)
    base=view(H,H.viewSettings("ansi").widgets[1])
    local p=assert(base.peeling)
    update(tick,.1,45)
    assert(p.run.fractured and not base.peeling and #env.sounds==0)
end

-- A one-sided finish always opens a full sheet. Only the exterior piece on
-- the opposite end can break, including when that end belongs to a thumb.
for _,device in ipairs(H.layoutOrder) do
    for _,side in ipairs({"left","right"}) do
        env,H=login({layout=device,wrapped=true,wrapSide=side,bites=false})
        group=H.viewSettings(device)
        local second=H.addWidget(device)
        assert(H.toggleWidgetLayer(group,second,2) and H.apply())
        local first,last=view(H,group.widgets[1]),view(H,second)
        local pos=H.viewPosition(last)
        pos.dockTo,pos.dockSide=first.settings.id,1
        H.positionBars(); H.refreshHUD(true)
        local outer=group.thumb and view(H,group.thumb) or last
        local keep=side=="left" and first or outer
        local loose=side=="left" and outer or first
        local owner=side=="left" and last or first
        local kept=side=="right" and keep.endRight or group.thumb and keep.cutLeft or keep.shell
        local key=loose.tiles[1]
        local header=loose.headerPaper.point[4]
        env.event("PLAYER_ENTERING_WORLD",false,true)
        tick=assert(driver(env))
        while not first.peeling do update(tick,.05) end
        local p=assert(owner.peeling)
        local cap=assert(p.ends[1])
        assert(cap.art==loose and cap.breakEnd~=side and not p.removing and not p.stock)
        assert(not (owner==first and last or first).peeling.ends[1])
        assert(first.peeling.geometry:sub(-2)=="WJ")
        if group.thumb then
            assert(first.peeling.lastEdge=="W" and first.peeling.wings[2]:IsShown())
            assert(outer.coveredRefill==first.peeling and not outer.peeling)
        else
            assert(last.peeling.geometry:sub(-2)=="JW")
        end
        assert(kept:IsVisible() and cap.deck:IsVisible() and cap.headerSealed)
        assert(cap.shell:IsVisible()==(side=="right") and cap.endRight:IsVisible()==(side=="left"))
        local mark=cap[cap.breakEnd.."Stamp"]
        local copy=assert(p.stamps[mark])
        local stay=keep[side.."Stamp"]
        local fixed=assert((side=="left" and first or last).peeling.stamps[stay])
        assert(copy:IsVisible() and copy.allPoints==mark and copy.tex==mark.tex and mark:GetAlpha()==0)
        assert(fixed:IsVisible() and fixed.allPoints==stay and fixed.tex==stay.tex and stay:GetAlpha()==0)
        assert(mark.point[2]==cap.deck and not cap[side.."Stamp"]:IsShown())
        copy.loading=true;update(tick,.1,5)
        assert(p.index==0 and not p.run.ready)
        copy.loading=false
        assert(cap.headerPaper:IsVisible() and cap.deck.point[4]==0 and cap.deck.point[2]==loose.deck)
        local tip=side=="left" and cap.rightFlap or cap.leftFlap
        tip.loading=true;update(tick,.1,16)
        assert(p.index==0 and #env.sounds==0)
        tip.loading=false
        update(tick,.05,50)
        assert(p.index>0 and p.index<47 and #env.sounds==1 and cap.deck.point[4]==0)
        update(tick,.05,19)
        assert(p.landed and p.run.fractured and p.index==47 and not p.foil:IsShown())
        if group.thumb and side=="right" then
            -- The departing sleeve carries the small corner with it. The
            -- final moving coil and the permanent one must meet exactly.
            assert(cap.cuffFoot:IsVisible() and cap.cuffFoot.point[2]==cap.deck)
            assert(math.abs(p.foil.point[5]-first.rollBody.point[5])<.001)
            assert(math.abs(p.foil:GetHeight()-first.rollBody:GetHeight())<.001)
        end
        assert(tip:IsVisible() and not cap.headerPaper:IsShown() and not cap.headerSealed)
        assert(cap.deck:GetAlpha()>0 and cap.deck:GetAlpha()<1 and cap.deck.point[5]==0)
        assert(not copy:IsShown() and mark:IsVisible() and mark:GetAlpha()==1)
        assert(stay:IsVisible() and stay:GetAlpha()>0)
        assert(cap.deck.point[4]*(side=="left" and 1 or -1)>0)
        assert(kept:IsVisible() and loose.rollBody:GetAlpha()==1 and keep.rollBody:GetAlpha()==1)
        assert(loose.headerPaper.point[4]==header and loose.tiles[1]==key and key:IsVisible())
        update(tick,.1,10)
        assert(not first.peeling and not last.peeling and not cap.deck:IsVisible())
        assert(#env.sounds==2 and env.sounds[2].path:find("BarBreak",1,true))
        assert(kept:IsVisible() and loose.headerPaper:IsVisible())
        H.replayWrapperPeels(owner,{})
        assert(owner.peeling.ends[1]==cap and cap.deck:GetAlpha()==1 and cap.deck.point[4]==0)
        env.combat=true;env.event("PLAYER_REGEN_DISABLED")
        assert(not cap.deck:IsVisible() and not owner.peeling and kept:IsVisible())
        assert(not copy:IsShown() and not mark:IsVisible() and stay:GetAlpha()>0)
    end
end

-- Independent overrides can remove both outer cuffs, or just the thumb's
-- stock, while keeping one print, one tear and a single fracture sound.
for _,pair in ipairs({{"right","left",2},{"left","unwrapped",0},{"right","outlined",1},
        {"unwrapped","left",1},{"unwrapped","both",0},{"left","both",0}}) do
    env,H=login({layout="tartarusV2Pro"})
    group=H.viewSettings("tartarusV2Pro")
    H.setArtwork(group.widgets[1],nil,pair[1])
    H.setArtwork(group.thumb,nil,pair[2])
    assert(H.apply())
    base=view(H,group.widgets[1])
    local thumb=view(H,group.thumb)
    tick=enter(env)
    local p=assert(base.peeling)
    assert(#p.ends==pair[3] and p.sheetThumb==thumb and p.lastEdge=="W",pair[1].."/"..pair[2])
    assert(p.wings[1]:IsShown() and p.wings[2]:IsShown())
    if not thumb.paperHeader then
        assert(p.thumbStock and p.thumbStock.headerSealed and p.thumbStock.endRight:IsVisible())
        assert(not p.stock and p.thumbStock.deck.point[2]==thumb.deck)
        if not thumb.showArtwork then assert(p.thumbBacking) end
    end
    update(tick,.05,64)
    if p.breaks then
        assert(p.run.fractured and #env.sounds==2)
        for _,cap in ipairs(p.ends) do assert(cap.deck.point[4]*(cap.breakEnd=="right" and 1 or -1)>0) end
        if p.thumbStock then
            assert(p.thumbStock.deck.point[5]>0 and p.thumbStock.rightAnchor.point[4]>0)
            assert(base.headerPaper:IsVisible() and base.rollBody:GetAlpha()==1)
        end
    else assert(not base.peeling and #env.sounds==1) end
    update(tick,.05,24)
    assert(not base.peeling and not thumb.coveredRefill and not thumb.captionStock)
    assert(thumb.endRight:IsVisible()==(pair[2]=="both"))
    assert(thumb.headerPaper:IsVisible()==thumb.paperHeader)
    assert(base.headerPaper:IsVisible()==base.paperHeader)
    for _,cap in ipairs(p.ends) do assert(not cap.deck:IsVisible()) end
    H.setArtwork(group.thumb,nil,"right");assert(H.apply())
    assert(base.peeling and base.peeling.thumbFinish=="right")
end

-- An attached thumb shares the reveal and retains its independent bindings.
for _,wrapped in ipairs({true,false}) do
    env,H=login({layout="tartarus",wrapped=wrapped})
    tick=enter(env)
    base=view(H,H.viewSettings("tartarus").widgets[1])
    local p=assert(base.peeling)
    assert(p.geometry=="SamplerWJ" and p.lid.tex:match("ChocolateSamplerStock%.blp$"))
    assert(p.lid:GetHeight()==H.moldHeight(H.refill)*base.units and usesPrint(H,p,"Full") and p.samplerPrint.ink.tex==p.inkPath and p.frame:GetWidth()==(base.layout.width+H.thumbBar.width)*base.units and not view(H,H.viewSettings("tartarus").thumb).peeling)
    p.lid.loading=true;update(tick,.1,10);assert(p.index==0)
    p.lid.loading=false;update(tick,.1,20)
    assert(p.index>0 and p.lid:GetHeight()<H.moldHeight(H.refill)*base.units and p.foil:IsShown())
    assert(p.caps[1]:IsShown() and p.caps[1].texCoord[3]==.5)
    assert(p.caps[2]:IsShown() and p.caps[2].texCoord[3]==0)
    update(tick,.1,40)
    assert(not base.peeling and not p.frame:IsShown() and #env.sounds==2)
    H.selectTheme("espresso");assert(base.peeling.lid.tex:match("EspressoSamplerStock%.blp$"))
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    assert(not base.peeling and not p.frame:IsShown())
end

-- A detached thumb is a narrow, independent print. It stays inside either
-- open end and clears cleanly if it attaches or disappears during a reveal.
for _,wrapped in ipairs({true,false}) do
    env,H=login({layout="tartarus",wrapped=wrapped})
    H.setThumbMode("detached")
    group=H.viewSettings("tartarus")
    tick=enter(env)
    base=view(H,group.widgets[1])
    local thumb=view(H,group.thumb)
    local p=assert(thumb.peeling)
    assert(usesPrint(H,p,"Thumb") and p.samplerPrint.ink.tex==p.inkPath and p.visibleInk:IsShown())
    assert(p.frame:GetWidth()==H.thumbBar.width*thumb.units and not p.sheetThumb)
    local box=p.inkBox
    local aspect=(box[3]-box[1])*p.frame:GetWidth()/((box[4]-box[2])*p.frame:GetHeight())
    assert(math.abs(aspect-.6)<1e-6)
    -- Milk uses the separate embossed Refill print over unprinted stock.
    assert(base.peeling.lid.tex:match("ChocolateSamplerStock%.blp$"))
    assert(usesPrint(H,base.peeling,"Refill","Chocolate") and base.peeling.visibleInk.tex==base.peeling.inkPath and base.peeling.visibleInk:IsShown())
    update(tick,.1,20); assert(p.index>0)
    if not wrapped then
        while not p.run.fractured do update(tick,.03) end
        update(tick,.10,3)
        checkWithdrawal(H,thumb); checkWithdrawal(H,base)
    end
    H.setThumbMode("attached"); update(tick,.05)
    assert(not thumb.peeling and not p.frame:IsShown())
    H.selectTheme("espresso"); assert(usesPrint(H,base.peeling,"Full","Espresso"))
    H.setThumbMode("hidden"); update(tick,.05)
    assert(not thumb.root:IsShown() and not thumb.peeling and not thumb.coveredRefill)
end

-- The compact wheel-less pack uses the same art scale and animates to its
-- own edge, whether a single pack, two refills, or a row with a thumb.
for _,wrapped in ipairs({true,false}) do
    for _,mode in ipairs({"attached","hidden","detached"}) do
        env,H=login({layout="tartarus",tartarusWheel=false,wrapped=wrapped,wrapSide="both"})
        H.setThumbMode(mode)
        group=H.viewSettings("tartarus")
        base=view(H,group.widgets[1])
        local width=base.root:GetWidth()
        if mode~="detached" then
            assert(H.toggleWidgetLayer(group,H.addWidget("tartarus"),2) and H.apply())
            local other=view(H,group.widgets[2])
            local pos=H.viewPosition(other)
            pos.dockTo,pos.dockSide=base.settings.id,1
            H.positionBars(); H.refreshHUD(true)
            width=width+other.root:GetWidth()
        end
        if mode=="attached" then width=width+view(H,group.thumb).root:GetWidth() end
        tick=enter(env)
        local p=assert(base.peeling)
        assert(math.abs(p.frame:GetWidth()-width)<.001)
        assert(p.lid:IsShown() and p.removing==(not wrapped))
        if mode=="detached" then
            assert(usesPrint(H,p,"Refill") and p.visibleInk:IsShown())
            local box=p.inkBox
            assert(math.abs((box[3]-box[1])*width/((box[4]-box[2])*p.frame:GetHeight())-1.5)<.001)
        end
        update(tick,.1,24)
        assert(p.index>0 and p.foil:IsShown() and math.abs(p.frame:GetWidth()-width)<.001)
        update(tick,.1,45)
        assert(not base.peeling and base.rollBody:IsShown()==wrapped)
    end
end

-- Matching refills share a continuous illustration, paper and roll. The
-- attached thumb lies under that sheet without acquiring any layer actions.
for _,wrapped in ipairs({true,false}) do
    env,H=login({layout="tartarus",wrapped=wrapped,wrapSide="both",
        inactiveCues={matte=true,foil=true,print=true,fade=true}})
    group=H.viewSettings("tartarus")
    local count=wrapped and 2 or 3
    for n=2,count do assert(H.toggleWidgetLayer(group,H.addWidget("tartarus"),n)) end
    assert(H.apply())
    local row={}
    for i,bar in ipairs(group.widgets) do
        row[i]=view(H,bar)
        if i>1 then
            local position=H.viewPosition(row[i]); position.dockTo,position.dockSide=group.widgets[i-1].id,1
        end
    end
    H.positionBars(); H.refreshHUD(true)
    env.event("PLAYER_ENTERING_WORLD",false,true);tick=assert(driver(env))
    while not row[1].peeling do update(tick,.05) end
    local thumb=view(H,group.thumb)
    local function joined()
        local owner=assert(row[1].peeling)
        assert(owner.frame:GetWidth()==(count*H.refill.width+H.thumbBar.width)*row[1].units)
        assert(owner.frame:GetHeight()==H.moldHeight(H.refill)*row[1].units)
        assert(owner.sheetThumb==thumb and thumb.coveredRefill==owner and not thumb.peeling)
        coverAboveKeys(row[1],thumb.tiles)
        for _,member in ipairs(row) do coverAboveKeys(row[1],member.tiles) end
        assert(owner.lid.tex:match("SamplerStock%.blp$") and owner.lid:IsShown() and not owner.lid.mask)
        assert(usesPrint(H,owner,"Panorama") and owner.samplerPrint.ink.tex==owner.inkPath and owner.samplerPrint.ink:IsShown())
        assert(owner.lid:GetWidth()>count*H.refill.width*row[1].units)
        assert(thumb.rollBody:GetAlpha()==0)
        for i,v in ipairs(row) do
            local p=assert(v.peeling)
            assert(p.groupFirst==row[1] and p.groupLast==row[count] and p.sheetCount==count and p.sheetLeader==row[1])
            assert(p.run==owner.run and not v.matte and env.screenAlpha(v.root)==1 and not v.foilTab:IsShown() and not v.printMark:IsShown() and not v.underline:IsShown())
            if i>1 then
                assert(not p.lid:IsShown() and not p.samplerPrint.ink:IsShown() and not p.foil:IsShown())
                assert(not p.caps[1]:IsShown() and not p.caps[2]:IsShown())
            end
        end
    end
    joined()
    local headerArt=wrapped and thumb or row[count].peeling.stock
    local thumbPaper=wrapped and thumb.headerPaper or headerArt.thumbPaper
    assert(thumbPaper.tex:match("SamplerThumbHeader%.blp$"))
    assert(math.abs(thumbPaper:GetWidth()-thumb.layout.width*thumb.units)<.001)
    local seals={}
    for i,v in ipairs(row) do
        local art=v.peeling.stock or v
        assert(art.headerPaper.tex:match("SamplerThumbHeader%.blp$"))
        seals[i]=assert(art.sealParts[art.headerPaper])
    end
    seals[#seals+1]=assert(headerArt.sealParts[thumbPaper])
    for _,part in ipairs(seals) do
        assert(part:IsShown() and part.tex:match("SamplerHeaderSeal%.blp$"))
        assert(part.point[5]+H.wrapperHeaderHeight*row[1].units>.30*row[1].units)
        assert(math.abs(-part.point[5]+part:GetHeight()-part.point[2]:GetHeight())<.001)
    end
    local topSeal=seals[#seals]
    local closedHeight=topSeal:GetHeight()
    topSeal.loading=true; update(tick,.10,12)
    assert(row[1].peeling.index==0 and topSeal:GetHeight()==closedHeight and #env.sounds==0)
    topSeal.loading=false
    local p=row[1].peeling
    assert(p.geometry=="SamplerWJ" and (wrapped and row[1].cutLeft or p.stock.shell):IsShown())
    assert(not row[count].peeling.wings[2]:IsShown() and not thumb.cutLeft:IsShown())
    if wrapped then assert(thumb.endRight.tex:match("SamplerThumbEnd%.blp$")) else assert(not thumb.endRight:IsVisible()) end
    if wrapped then
        assert(thumb.endRight:IsShown() and row[1].leftStamp:IsShown() and thumb.rightStamp:IsShown())
        assert(p.stamps[row[1].leftStamp]:IsVisible() and row[count].peeling.stamps[thumb.rightStamp]:IsVisible())
    else
        assert(p.stock.leftStamp:IsVisible() and row[count].peeling.stock.rightStamp:IsVisible())
    end
    p.samplerPrint.ink.loading=true
    update(tick,.1,13);assert(p.index==0 and #env.sounds==0)
    p.samplerPrint.ink.loading=false
    env.mods=1;env.event("MODIFIER_STATE_CHANGED")
    while p.index==0 do update(tick,.03) end
    assert(topSeal:IsShown() and topSeal:GetHeight()<closedHeight)
    assert(p.foil.point[5]>0 and p.lid.point[5]==0)
    update(tick,.1,6);assert(p.index>0);joined()
    for _,part in ipairs(seals) do assert(not part:IsShown()) end
    if not wrapped then
        local endStock=assert(row[count].peeling.stock)
        assert(endStock.smoothRight and endStock.endRight:IsShown() and endStock.endRight.tex:match("SamplerThumbEnd%.blp$"))
        assert(endStock.endRight.point[4]>row[count].layout.width*row[count].units)
        while not p.run.fractured do update(tick,.03) end
        update(tick,.10,3)
        for _,member in ipairs(row) do checkWithdrawal(H,member) end
        assert(endStock.thumbPaper.point[2]==endStock.deck and not row[2].foilTab:IsShown())
    end
    update(tick,.1,35)
    assert(not thumb.coveredRefill and thumb.rollBody:GetAlpha()==1)
    assert(not row[1].peeling and #env.sounds==(wrapped and 1 or 2))
    assert(row[2].foilTab:IsShown() and row[2].underline:IsShown() and row[1].matte)
    H.openEditor(); E=H.editor; click(E.globalTab)
    H.setArranging(true)
    chooseStyle("theme","Espresso Truffle"); joined()
    assert(E.previewArt.peeling and E.previewArt.peeling.run==row[1].peeling.run)
    assert(E.previewArt.peeling.sheetThumb==E.previewThumb and E.previewArt.peeling.lid.tex:match("EspressoSamplerStock%.blp$"))
    coverAboveKeys(E.previewArt,E.previewKeys)
    coverAboveKeys(E.previewArt,E.previewThumbKeys)
    local previewStock=E.previewArt.peeling.stock
    local previewThumb=previewStock or E.previewThumb
    local previewPaper=previewStock and previewStock.thumbPaper or previewThumb.headerPaper
    assert(previewPaper.tex:match("SamplerThumbHeader%.blp$") and previewThumb.sealParts[previewPaper]:IsVisible())
    local current=row[1].peeling
    chooseStyle("theme","Espresso Truffle");assert(row[1].peeling==current)
    update(tick,.1,45)
    click(E.previewReplay)
    assert(E.previewArt.peeling.sheetThumb==E.previewThumb and E.previewReplay:GetFrameLevel()>E.previewArt.peeling.frame:GetFrameLevel())
    assert(row[1].peeling.run==E.previewArt.peeling.run and thumb.coveredRefill==row[1].peeling)
    joined(); update(tick,.1,45)
    H.setFlavor(row[1].settings,nil,"mint")
    assert(row[1].peeling and not row[1].peeling.groupFirst and not row[2].peeling)
    H.setFlavor(row[1].settings,nil,nil);joined()
    env.combat=true;env.event("PLAYER_REGEN_DISABLED")
    assert(not row[1].peeling and not E.previewArt.peeling and row[2].foilTab:IsShown())
    assert(not previewThumb.sealParts[previewPaper]:IsShown() and not topSeal:IsShown())
end

-- Inheritance, tears, logo placement and split ends through the settings picker.
env,H=login({layout="tartarus"}); H.setThumbMode("detached")
group=H.viewSettings("tartarus");base=view(H,group.widgets[1]);tick=enter(env)
update(tick,.1,38);H.openEditor();E=H.editor;click(E.globalTab)
for _,ends in ipairs({{"Right wrapped","OW"},{"Both ends wrapped","WW"},{"Left wrapped","WO"}}) do
    chooseStyle("artwork",ends[1])
    local thumb=view(H,group.thumb)
    for _,part in ipairs({thumb.leftFlap,thumb.rightFlap}) do
        if part:IsShown() then
            local torn=part==thumb.leftFlap and thumb.tornLeft or part==thumb.rightFlap and thumb.tornRight
            assert(part.texCoord[3]==(torn and .5 or 0) and part.texCoord[4]==(torn and 1 or .5))
        end
    end
    for _,v in ipairs({base,E.previewArt}) do
        local p=assert(v.peeling)
        local left,right=ends[2]:sub(1,1)=="W",ends[2]:sub(2)=="W"
        assert(p.geometry=="SamplerWW" and p.wings[1]:IsShown() and p.wings[2]:IsShown())
        if left and right then assert(not p.ends[1])
        else assert(p.ends[1].breakEnd==(left and "right" or "left")) end
        assert(v.cutLeft:IsShown()==left and v.endRight:IsShown()==right)
        assert(v.leftStamp:IsShown()==left and v.rightStamp:IsShown()==right)
        assert(v.leftStamp:GetWidth()/v.units>=.70 and v.rightStamp:GetWidth()==v.leftStamp:GetWidth())
        -- The full logo box fits between the stock's outer edge and the foil,
        -- even where the broad end reaches into the empty gutter.
        for _,side in ipairs({false,true}) do
            local stamp=side and v.rightStamp or v.leftStamp
            local extent=side and (v.layout.width+H.samplerCuff)-stamp.point[4]/v.units
                or stamp.point[4]/v.units+H.samplerCuff+stamp:GetWidth()/v.units
            local top=-stamp.point[5]/v.units
            assert(extent-stamp:GetWidth()/v.units>=.20)
            assert(top>=.2 and top+stamp:GetHeight()/v.units<=H.moldHeight(v.layout)*.84)
            for i=0,20 do
                local y=(-stamp.point[5]+stamp:GetHeight()*i/20)/(v.units*H.moldHeight(v.layout))
                assert(extent+.018<H.samplerFoldDepth(side,y))
            end
        end
        assert(v.tornLeft==not left and v.tornRight==not right)
        assert(v.sealParts[v.leftFlap].texCoord[4]==(left and .5 or 1))
        assert(v.sealParts[v.rightFlap].texCoord[4]==(right and .5 or 1))
        assert(v.topHem:IsShown()==(left and right) and v.bottomHem:IsShown()==(left and right))
        assert(v.rollLeft.texCoord[3]==.5 and v.rollRight.texCoord[3]==0)
        assert(not p.lid.mask and not p.samplerPrint.ink.mask)
        assert(not p.edges[1]:IsShown() and not p.edges[2]:IsShown())
        for i,piece in ipairs(p.edges) do assert(piece.mask==p.edgeMasks[i]) end
    end
    update(tick,.1,38)
end

print("Verified visible login and reload peels, loading-screen order, streamed textures, stalled frames, synchronized bars, global and scoped themes, modifier flavors, reusable overlays and combat interruption.")

-- A detached keypad and its thumb use different impressions from one plate.
-- The keypad's first frame must not contain the English preprinted lid.
do
    local oldLocale=GetLocale
    GetLocale=function() return "frFR" end
    env,H=login({layout="tartarus",wrapped=true})
    H.setThumbMode("detached")
    group=H.viewSettings("tartarus")
    tick=enter(env)
    for _,entry in ipairs({{group.widgets[1],"Refill"},{group.thumb,"Thumb"}}) do
        local v=view(H,entry[1])
        local p=assert(v.peeling)
        local path,cell=H.brandPrint("Chocolate",entry[2])
        local count=0
        for _,copy in pairs(p.stamps) do
            assert(copy:IsVisible() and copy.tex==H.ui.media..H.brandStamp("Chocolate"))
            count=count+1
        end
        assert(count==2,"both ends of a localized package need a logo")
        assert(p.lid.tex==H.ui.media.."ChocolateSamplerStock.blp")
        assert(p.samplerPrint.ink.tex==path and p.inkUV==cell and p.visibleInk:IsShown())
        update(tick,.1)
        local uv=p.visibleInk.texCoord
        assert(uv[1]>=cell[1] and uv[2]<=cell[2] and uv[3]>=cell[3] and uv[4]<=cell[4])
    end

    env,H=login({layout="left",wrapped=true,theme="chocolate"})
    group=H.viewSettings("left")
    second=H.addWidget("left")
    assert(H.toggleWidgetLayer(group,second,2) and H.apply())
    base,shift=view(H,group.widgets[1]),view(H,second)
    place=H.viewPosition(shift)
    place.dockTo,place.dockSide=base.settings.id,1
    H.positionBars();H.refreshHUD(true);tick=enter(env)
    local p=assert(base.peeling)
    assert(p.groupLast==shift and p.inkUV~=H.brandCells.Half)
    local logo=H.ui.media..H.brandStamp("Chocolate")
    assert(p.stamps[base.leftStamp].tex==logo and not p.stamps[base.rightStamp])
    local endMark=shift.wrappedRight and shift.rightStamp or shift.peeling.ends[1].rightStamp
    assert(shift.peeling.stamps[endMark].tex==logo and not shift.peeling.stamps[shift.leftStamp])
    assert(p.inkUV==shift.peeling.inkUV and p.inkPath==shift.peeling.inkPath)
    for _,v in ipairs({base,shift}) do
        local b=v.peeling
        for i=1,b.used do
            local ink=b.strips[i].ink
            if ink:IsShown() then
                local uv=ink.texCoord
                assert(uv[1]>=b.inkUV[1]-1e-8 and uv[2]<=b.inkUV[2]+1e-8)
                assert(uv[3]>=b.inkUV[3]-1e-8 and uv[4]<=b.inkUV[4]+1e-8)
            end
        end
    end
    GetLocale=oldLocale
end
print("Verified localized wrapper artwork on a snapped keyboard, standalone keypad and thumb during the peel.")
