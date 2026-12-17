-- Inspect the actual HUD slices, not the offline illustration or its CSS.
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
HandCasterDB={layout="left",wrapperAnimations=false}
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
                        local pitch=(uv[2]-uv[1])*13.14*v.units/t:GetWidth()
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
local count=0
for _,id in ipairs(H.layoutOrder) do
    H.changeDevice(id,"replace")
    local g=H.db.views[id]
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
                    if v.layout.rows then
                        local wash=v.sculpture.edgeLight
                        local visible=wash and wash:IsShown() or false
                        assert(visible==(i==4 and (style=="left" or style=="unwrapped")),id.." edge lighting")
                        if visible then
                            assert(wash.gradient.axis=="HORIZONTAL")
                            assert(wash.gradient.left.a==0 and wash.gradient.right.a==1)
                            local x,width=wash.point[4]/v.units,wash:GetWidth()/v.units
                            assert(width>1.4 and wash:GetHeight()/v.units>3.5)
                            for _,row in ipairs(v.layout.rows) do
                                assert(x>=row.first.x and x+width<=row.last.x+row.last.w+.001)
                            end
                            assert(wash.tex==H.ui.media..p.artwork.."Tablet"..(id=="ansi" and "Ansi" or id=="left" and "Left" or "Right")..".blp")
                        end
                    end
                    if previousUV and v.layout.rows then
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
print(count.." snapped HUD cases checked across all tablet flavors, three scales and six devices.")

