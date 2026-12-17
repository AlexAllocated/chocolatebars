-- Measure against the buttons, title rail and visible projected geometry,
-- independently of the frame that reserves space for the folded paper.
local env=dofile("tests/runtime.lua")
local H={}
for f in io.lines("chocolatebars.toc") do
    if f:match("%.lua$") then assert(loadfile(f))("chocolatebars",H) end
end
HandCasterDB={layout="left",wrapperAnimations=false,barArtwork="unwrapped"}
UIParent:SetSize(2800,1600)
env.event("ADDON_LOADED","chocolatebars");env.event("PLAYER_LOGIN")
local function view(w)
    for v in pairs(H.editMode.handles) do if v.root:IsVisible() and v.settings==w then return v end end
    error("Missing visible bar")
end
local group=H.viewSettings("left")
for n=2,4 do
    local w=H.addWidget("left")
    H.toggleWidgetLayer(group,w,n)
    local pos=H.editProfiles.placement(w,true)
    pos.dockTo,pos.dockSide=group.widgets[n-1].id,1
end
assert(H.apply())
local a,d=view(group.widgets[1]),view(group.widgets[4])
H.saveViewPosition(a,780,800)
local function close(v,target) assert(math.abs(v-target)<.01,v.." differs from "..target) end
for _,mode in ipairs({"unwrapped","wrapped"}) do
    H.db.barArtwork=mode
    H.db.wrapSide="both"
    for _,title in ipairs({"hidden","hover","always"}) do
        H.db.titleBars=title;assert(H.apply())
        for _,scale in ipairs({.5,.75,1,1.17,1.5}) do
            H.setViewScale(a.settings,scale)
            H.setArranging(true)
            local f=assert(a.arrangeFrame)
            assert(f:IsVisible() and a.rightBar and d.leftBar)
            local unit=scale*a.units
            local start=a.barX-a.root:GetWidth()*scale/2
            local roof=a.barY+a.root:GetHeight()*scale/2
            local deck=roof-a.deviceLive.headroom*scale
            local x,y=start+f.point[4],roof+f.point[5]
            local other=d.barX-d.root:GetWidth()*scale/2
            local across=mode=="wrapped"
            local left=start+unit*(across and -.087 or a.layout.seam-.12)
            local right=other+unit*(across and d.layout.wrapWidth+.087 or d.layout.width+.18)
            local top=deck+(across and .90*unit or 20*scale)
            local bottom=deck-unit*(4.335+.38+(across and .38 or 0))
            close(left-x,10); close(y-top,10)
            close(x+f:GetWidth()-right,10); close(bottom-y+f:GetHeight(),10)
            H.setArranging(false)
            if mode=="unwrapped" then
                -- A later segment sits above the preceding paper. Its dark
                -- shoulder must never stick out from under its own title.
                H.replayWrapperPeels(a,{a})
                for i=2,4 do
                    local v=view(group.widgets[i])
                    local stock=assert(v.peeling.stock)
                    local paper=stock.headerPaper
                    local seam=v.layout.seam*v.units
                    assert(paper.point[4]<=stock.rowFill0.point[4],"chocolate over adjacent header")
                    assert((seam-paper.point[4])*v.deck:GetEffectiveScale()>=.54)
                    assert(paper.snapToPixelGrid==false and paper.texelBias==0)
                    local seal=assert(stock.sealParts[paper])
                    assert(seal:IsShown() and seal.point[2]==paper and seal:GetWidth()==paper:GetWidth())
                end
                H.finishWrapperPeels()
            end
        end
    end
end
-- The closed cover must run past the lowest visible row of the projected
-- wall. The stock uses subrectangles, so inspect the bottom-most strip.
for _,id in ipairs(H.layoutOrder) do
    H.changeDevice(id,"replace")
    for _,mode in ipairs({"wrapped","unwrapped"}) do
        H.db.barArtwork=mode;H.db.wrapSide="both";assert(H.apply())
        local v=view(H.viewSettings(id).widgets[1])
        H.replayWrapperPeels(v,{})
        local p=assert(v.peeling)
        local endY=0
        if p.lid then
            endY=p.lid:GetHeight()/v.units
        else
            for n=1,p.used do
                local t=p.strips[n]
                endY=math.max(endY,(-t.point[5]+t:GetHeight())/v.units-H.wrapperHeaderHeight)
            end
        end
        assert(endY+.001>=H.moldHeight(v.layout),id.." cover stops at "..endY)
        assert((p.stock or v).headerSealed)
        H.clearWrapperPeel(v)
        assert(not v.headerSealed and not (p.stock and p.stock.headerSealed))
    end
end
H.changeDevice("mouse12","add")
H.db.barArtwork="wrapped";assert(H.apply())
local m=view(H.db.views.mouse12.widgets[1])
assert(m.headerPaper:IsVisible() and m.headerPaper.tex:match("BoxRail%.blp$"))
assert(not m.leftFlap:IsVisible() and not m.rightFlap:IsVisible())
for _,side in ipairs({"left","right"}) do
    env.setWrapEnds(H,side)
    assert(m.leftFlap:IsVisible()==(side=="right") and m.rightFlap:IsVisible()==(side=="left"))
    local tip=side=="left" and m.rightFlap or m.leftFlap
    assert(tip.tex:match("Jacket%.blp$") and tip:GetWidth()==m.units)
end
print("Verified 30 Arrange frames, 12 closed wrapper footprints and the three mouse rails.")
