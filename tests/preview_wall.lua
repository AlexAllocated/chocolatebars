-- Each editor shows a standalone bar even when the live keyboard is snapped.
-- The last row must meet the foil without relying on the HUD's joined wall.
local env=dofile("tests/runtime.lua")
local H={}
for path in io.lines("chocolatebars.toc") do
    if path:match("%.lua$") then assert(loadfile(path))("chocolatebars",H) end
end
ChocolateBarsDB={layout="left",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars")
env.event("PLAYER_LOGIN")
H.openEditor()
H.selectTheme("cherry")
local e=H.editor
e.deviceTab.scripts.OnClick(e.deviceTab)
local function check(tab,v)
    tab.scripts.OnClick(tab,"LeftButton")
    local d,u=v.layout,v.units
    local context=tab.caption:GetText().." "..d.artID.." "..H.db.wrapSide
    assert(v.wrappedLeft==(H.db.wrapSide~="right") and v.wrappedRight==(H.db.wrapSide~="left"),context)
    assert(v.layoutID==H.db.layout and v.rollBody:IsVisible(),context.." foil")
    local row=d.rows[#d.rows]
    local lip=-v.rollBody.point[5]/u
    assert(lip>row.first.y+1)
    for y=row.first.y+.94,lip,.03 do
        local edge=row.first.x+.1
        -- Find the continuous span of opaque cast pieces through this height.
        repeat
            local before=edge
            for id,t in pairs(v.sculpture) do
                if t:IsVisible() and (id=="base" or id:match("^slice")) then
                    local x,top=t.point[4]/u,-t.point[5]/u
                    if x<=edge+.001 and top<=y and top+t:GetHeight()/u>=y then
                        edge=math.max(edge,x+t:GetWidth()/u)
                    end
                end
            end
        until edge==before
        assert(edge>=row.last.x+row.last.w-.1,context.." gap above foil at "..y)
    end
end
for _,id in ipairs({"left","ansi","right"}) do
    if H.db.layout~=id then e.studio.change(id,"replace") end
    local g=H.db.views[id]
    for i=2,4 do
        local w=H.addWidget(id)
        H.toggleWidgetLayer(g,w,i==4 and 5 or i)
        local p=H.editProfiles.placement(w,true)
        p.dockTo=g.widgets[i-1].id
        p.dockSide=1
    end
    for _,side in ipairs({"left","right","both"}) do
        H.db.barArtwork="wrapped"
        H.db.wrapSide=side
        assert(H.apply())
        H.refreshEditor()
        check(e.deviceTab,e.studio.frames[1])
        check(e.globalTab,e.previewArt)
        check(e.widgetTab,e.previewArt)
        check(e.controlTab,e.art)
    end
end
print("Front wall reaches the foil in all four keyboard previews and three wrap styles.")
