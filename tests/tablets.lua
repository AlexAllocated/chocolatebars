-- Inspect the actual HUD slices, not the offline illustration or its CSS.
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
local function view(w)
    for v in pairs(H.editMode.handles) do
        if v.root:IsShown() and v.settings==w then return v end
    end
    error("No HUD for "..w.id)
end
local function bottom(v,flavor)
    local a,b=math.huge,-math.huge
    local first,last
    for id,t in pairs(v.sculpture) do
        if t:IsShown() and (id=="base" or tostring(id):match("^slice")) then
            assert(t.tex:find(H.ui.media..flavor.."Tablet",1,true)==1,t.tex)
            local uv=t.texCoord
            assert(uv[1]>=-.00001 and uv[2]<=1.00001 and uv[3]>=0 and uv[4]<=1.00001,t.tex.." "..table.concat(uv,","))
            local x,y=t.point[4],-t.point[5]
            local level=(v.layout.height+.24)*v.units
            if y<=level and y+t:GetHeight()>=level then
                if v.layout.rows and (v.joinLeft or v.joinRight) then
                    assert(t.tex:match("TabletAnsi%.blp$"),"mixed lighting on a snapped front wall")
                    if flavor=="Smores" or flavor=="CookiesCream" then
                        local pitch=(uv[2]-uv[1])*11.89*v.units/t:GetWidth()
                        assert(math.abs(pitch-1)<.08,flavor.." stretched front edge")
                    end
                end
                if x<a then a,first=x,uv[1] end
                if x+t:GetWidth()>b then b,last=x+t:GetWidth(),uv[2] end
            end
        end
    end
    assert(a<b)
    return a,b,first,last
end
local function checkKeypadFoot(v,p,x,uv)
    local u=v.units
    if v.wrapped then
        -- Eight transparent texels precede the coil in its 64-row cell.
        local top=-v.rollBody.point[5]
        assert(top+v.rollBody:GetHeight()*8/64<=(H.moldHeight(v.layout)-.04)*u,"gap above keypad roll")
        assert(math.abs(top+v.rollBody:GetHeight()-H.deviceHeight(v.layout)*u)<.001)
    end
    if v.wrappedLeft then
        assert(x<=v.cutLeft.point[4]+v.cutLeft:GetWidth(),"gap beside left wrapper")
        -- At the bottom of the thick casting the bevel leaves transparent
        -- columns before the first solid texel on each keypad atlas.
        if not p.paperboard and p.artwork~="Smores" then
            local solid=v.layout.hardware=="SamplerV2Pro" and 32 or 39
            assert(uv*1024>=solid,v.layoutID.." "..p.id.." exposed corner inside sleeve")
        end
    else
        assert(uv<.001,"lost the free left bevel")
    end
end
local count=0
for _,id in ipairs(H.layoutOrder) do
    H.changeDevice(id,"replace")
    local g=H.db.views[id]
    if g.thumb then
        env.setArtwork(H,"wrapped")
        env.setWrapEnds(H,"left")
        H.selectTheme("peanutbutter")
        local v=view(g.widgets[1])
        local p=H.ui.paletteFor(v.deck)
        local x,_,uv=bottom(v,p.artwork)
        checkKeypadFoot(v,p,x,uv)
    end
    if H.layouts[id].rows then
        env.setArtwork(H,"unwrapped")
        H.selectTheme("peanutbuttercups")
        local solo=view(g.widgets[1])
        local x=solo.header.point[4]/solo.units
        assert(math.abs(x-solo.layout.seam+.05)<.0001)
        assert(math.abs(x+solo.header:GetWidth()/solo.units-solo.layout.width-.04)<.0001)
    end
    for i=2,4 do
        local w=H.addWidget(id);H.toggleWidgetLayer(g,w,i)
        local p=H.editProfiles.placement(w,true)
        p.dockTo=g.widgets[i-1].id;p.dockSide=1
    end
    for _,style in ipairs({"unwrapped","left","right","both"}) do
        local mode=style=="unwrapped" and style or "wrapped"
        H.db.barArtwork=mode;H.db.wrapSide=mode=="wrapped" and style or "both"
        assert(H.apply())
        for _,scale in ipairs({.65,1,1.35}) do
            H.setViewScale(g.widgets[1],scale)
            for _,p in ipairs(H.ui.themeOrder) do
                H.selectTheme(p.id)
                local prev,previousUV
                for i=1,g.thumb and 5 or 4 do
                    local v=view(i==5 and g.thumb or g.widgets[i])
                    local a,b,first,last=bottom(v,p.artwork)
                    if g.thumb and i==1 then checkKeypadFoot(v,p,a,first) end
                    if v.layout.rows then
                        if mode=="unwrapped" then
                            local l=v.layout
                            local headerEnd=(v.header.point[4]+v.header:GetWidth())/v.units
                            local start=l.seam-(v.joinLeft and 0 or p.paperboard and .05 or .12)
                            assert(math.abs(v.header.point[4]/v.units-start)<.0001)
                            local target=l.seam+l.dockPitch
                            if not v.joinRight and p.paperboard then target=l.width+.04 end
                            assert(math.abs(headerEnd-target)<.0001,id.." "..p.id.." title end")
                            if not v.joinRight then assert(math.abs(v.arrange.point[4]/v.units-target+.43)<.0001) end
                        end
                        if p.paperboard then
                            -- Exposed card reaches the full keyboard width. Only
                            -- joins use the offset of the bottom row.
                            local l=v.layout
                            local start,finish=H.foilSpan(v,false)
                            local seam=l.seam+l.bottomStagger
                            if v.joinLeft then
                                assert(start==seam)
                            elseif not v.wrappedLeft then
                                assert(a/v.units<l.seam and start<=l.seam)
                            end
                            if v.joinRight then
                                assert(finish==seam+l.dockPitch)
                            elseif not v.wrappedRight then
                                assert(b/v.units>l.width and finish>=l.width)
                                if v.wrapped then
                                    local corner=v.sculpture.trayCorner
                                    assert(corner:IsShown() and corner.point[4]+corner:GetWidth()>=l.width*v.units)
                                end
                            end
                        end
                        local wash=v.sculpture.edgeLight
                        local visible=wash and wash:IsShown() or false
                        local freeRight=i==4 and (style=="left" or style=="unwrapped")
                        local freeLeft=i==1 and style=="right"
                        local endPiece=v.sculpture.flank1
                        local bitten=(freeRight or freeLeft) and not p.paperboard
                        assert((endPiece and endPiece:IsShown() or false)==bitten,id.." retained end")
                        if bitten then
                            local sheet=v.wrapped and "TabletLeft.blp" or "Jacket.blp"
                            assert(endPiece.tex==H.ui.media..p.artwork..sheet)
                            assert((endPiece.texCoord[1]>(v.wrapped and .5 or .875))==freeRight)
                        end
                        assert(visible==(freeRight and not bitten),id.." edge lighting")
                        if visible then
                            assert(wash.gradient.axis=="HORIZONTAL")
                            assert(wash.gradient.left.a==0 and wash.gradient.right.a==1)
                            local x,width=wash.point[4]/v.units,wash:GetWidth()/v.units
                            assert(width>1.4 and wash:GetHeight()/v.units>3.5)
                            for _,row in ipairs(v.layout.rows) do
                                assert(x>=row.first.x and x+width<=row.last.x+row.last.w+.001)
                            end
                            assert(wash.tex==H.ui.media..p.artwork.."Tablet"..(id=="ansi" and "Ansi" or "Left")..".blp")
                        end
                    end
                    if previousUV then
                        assert(math.abs(first-previousUV)<.006,id.." lighting discontinuity")
                    end
                    previousUV=last
                    if g.thumb then
                        local last=i==5
                        assert(v.arrange:IsShown()==last and v.settingsButton:IsShown()==last and v.flavorButton:IsShown()==last)
                        if last then
                            local left=v.arrange.point[4]-2.5*v.toolWidth+v.settingsButton.point[4]+v.flavorButton.point[4]
                            assert(left>=v.header.point[4]+v.title.point[4]+v.title:GetStringWidth(),id.." thumb title collision")
                        end
                    end
                    if mode=="wrapped" then
                        local part=g.thumb and (i==5 and "thumbFill" or "keypadFill") or "rowFill0"
                        local fill=v.sculpture[part]
                        assert(fill and fill:IsShown() and fill.tex==H.ui.media..p.artwork.."TabletCrown.blp")
                        if g.thumb then
                            assert(v.headerPaper.tex:match("SamplerThumbHeader%.blp$"))
                            if i==1 then assert(v.cutLeft.tex:match("SamplerThumbEnd%.blp$")) end
                        else
                            assert(fill.sublevel<=v.sculpture.base.sublevel,"the cast must sit behind playable keys")
                            assert(math.abs(fill.point[5]/v.units-.9)<.001)
                            assert(math.abs(fill:GetHeight()/v.units-2.0675)<.001)
                        end
                    end
                    if prev then assert(a<=prev+.001,id.." "..i.." split wall") end
                    prev=b-v.units*v.layout.dockPitch
                    if i==1 and mode=="wrapped" and style~="right" then
                        assert(v.sculpture.crimpLeft.tex==H.ui.media..p.artwork.."GiltEnd.blp")
                    end
                end
                count=count+1
            end
        end
    end
end
-- Expose the finger section without a thumb. Only the outside end
-- has a wall or a folded return, including with the wheel cut out.
for _,id in ipairs({"tartarus","tartarusPro","tartarusV2Pro"}) do
    H.changeDevice(id,"replace")
    local g=H.db.views[id]
    for _,wheel in ipairs(id=="tartarusV2Pro" and {true} or {true,false}) do
        g.wheel=wheel
        assert(H.setThumbMode(wheel and "hidden" or "detached"))
        for _,style in ipairs({"right","both","left","unwrapped"}) do
            H.db.barArtwork=style=="unwrapped" and style or "wrapped"
            H.db.wrapSide=style=="unwrapped" and "both" or style
            assert(H.apply())
            for _,p in ipairs(H.ui.themeOrder) do
                H.selectTheme(p.id)
                local inner,v=view(g.widgets[3]),view(g.widgets[4])
                assert(inner.joinRight and not inner.endRight:IsShown())
                assert(not inner.sculpture.refillWall:IsShown())
                local paper=style=="right" or style=="both"
                local edge=paper and v.endRight or v.sculpture.refillWall
                local file=H.ui.media..p.artwork.."BreakBacking.blp"
                assert(edge:IsShown() and edge.tex==file)
                assert(v.endRight:IsShown()==paper and v.sculpture.refillWall:IsShown()~=paper)
                local x=(id=="tartarusV2Pro" and 192 or 128)+(paper and 24 or 0)
                assert(edge.texCoord[1]==(x+.5)/1024)
                local _,finish=bottom(v,p.artwork)
                local bitten=id=="tartarusV2Pro" and not paper and not p.paperboard
                local top,foot=v.sculpture.bite0,v.sculpture.bite1
                assert((top and top:IsShown() or false)==bitten)
                if bitten then
                    assert(foot:IsShown() and top.tex==H.ui.media..p.artwork.."TabletTartarusV2Pro.blp")
                    assert(math.abs(top.point[4]-6*v.units)<.001 and math.abs(foot.point[4]-finish)<.001)
                    assert(math.abs(top.point[5]-top:GetHeight()-foot.point[5])<.001)
                    assert(math.abs(edge.point[5]-edge:GetHeight()-top.point[5])<.001)
                    assert(math.abs(top.point[4]+top:GetWidth()-edge.point[4]-edge:GetWidth())<.001)
                    if style=="left" then
                        assert(v.rightShell.point[4]+v.rightShell:GetWidth()<=finish+.001)
                    end
                    finish=edge.point[4]
                end
                assert(math.abs(edge.point[4]-finish)<.001,id.." refill gap")
                local reach=paper and H.samplerCuff or H.refillOverhang
                assert(math.abs((finish+edge:GetWidth())/v.units-v.layout.width-reach)<.001)
                if style=="left" then
                    local shoulder=v.sculpture.refillShoulder
                    assert(shoulder:IsShown() and math.abs(shoulder.point[4]-finish)<.001,id.." "..p.id.." right shoulder")
                    assert(math.abs(shoulder.point[5]-shoulder:GetHeight()-edge.point[5])<.001)
                end
            end
        end
        assert(H.setThumbMode("attached"))
        local v=view(g.widgets[4])
        assert(v.joinRight and not v.sculpture.refillWall:IsShown())
        assert(not v.sculpture.bite0 or not v.sculpture.bite0:IsShown())
    end
end
-- Temporary paperboard also needs to mesh at the joint when it peels
-- away from the keycaps. The outer edge stays straight on all four rows.
for _,id in ipairs({"ansi","left","right"}) do
    H.changeDevice(id,"replace")
    local g=H.db.views[id]
    H.selectTheme("peanutbuttercups")
    env.setArtwork(H,"keycaps")
    local first,second=view(g.widgets[1]),view(g.widgets[2])
    H.replayWrapperPeels(first,{first})
    local a,b=assert(first.peeling.backing),assert(second.peeling.backing)
    assert(a.used==8 and b.used==8)
    for i,row in ipairs(first.layout.rows) do
        local left,right=a.parts[i*2-1],b.parts[i*2-1]
        local edge=(left.x+left.intact:GetWidth())/first.units
        assert(left.x==0 and math.abs(edge-right.x/second.units-first.layout.dockPitch)<.0001)
        assert(edge>=row.last.x+row.last.w and right.x/second.units<=row.first.x)
        assert(left.intact.point[5]==left.y and left.face.texCoord[3]==left.intact.texCoord[3] and left.mask.texCoord[3]*.5==left.intact.texCoord[3])
    end
    H.finishWrapperPeels()
end
print(count.." snapped HUD cases checked across all tablet flavors, three scales and six devices.")

