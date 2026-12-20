-- Exercise the shipped settings page with and without a stance selector.
local env=dofile("tests/runtime.lua")
local H={}
for file in io.lines("chocolatebars.toc") do
    if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
end
function GetNumShapeshiftForms() return 1 end
function GetShapeshiftFormInfo() return 3411,false,true,3411 end
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
H.openEditor()
local e=H.editor
local function click(b)
    assert(b:IsVisible() and b:IsEnabled())
    b.scripts.OnClick(b,"LeftButton",false)
end
local function bounds(obj)
    local p=obj.point
    local x,y=p[4] or p[2],-(p[5] or p[3])
    return x,y,x+obj.width,y+obj.height
end
local function inside(obj)
    local l,t,r,b=bounds(obj)
    local target=obj:GetParent()
    assert(l>=0 and t>=0 and r<=target.width and b<=target.height)
end
local function check(id,stance)
    assert(e.home:IsVisible() and e.controlTab.selected)
    assert(e.assigned:IsVisible() and e.scopeLabel:GetText()=="Mapping scope")
    assert(e.stanceLabel:IsVisible()==stance and e.stanceChoice:IsVisible()==stance)
    local edge=0
    for _,pair in ipairs({{e.device,e.deviceLabel},{e.scope,e.scopeLabel},{e.layerChoice,e.layerLabel},{e.stanceChoice,e.stanceLabel}}) do
        local control,label=unpack(pair)
        if control:IsVisible() then
            local x,_,r=bounds(control)
            local lx,_,lr=bounds(label)
            assert(x==lx and (control==e.device and r<lr or r==lr) and x>=edge+12)
            inside(control);inside(label)
            edge=r
        end
    end
    assert(edge==(stance and 704 or 544))
    local _,_,r,b=bounds(e.canvas)
    local x,y=bounds(e.inspector)
    assert(id=="ansi" and y>b or id~="ansi" and x>r)
    for _,o in ipairs({e.canvas,e.inspector,e.keyTitle,e.drop,e.dropIcon,e.dropName,e.dropHint,e.choose,e.more,e.inputInfo,e.mapping}) do inside(o) end
    local keypad=H.layouts[id].refill~=nil
    assert(e.mapping:IsVisible()==not keypad and e.getProfile:IsVisible()==keypad)
    if keypad then
        assert(e.getProfile:GetParent()==e.body)
        inside(e.getProfile);inside(e.profileHint)
    end
    assert(e.keys[1]:IsVisible() and e.mappingTitle:IsVisible())
end
local count=0
for _,list in ipairs({H.layoutOrder,H.mouseOrder}) do
    for _,id in ipairs(list) do
        if H.db.layout~=id then e.studio.change(id,"replace") end
        assert(H.db.layout==id)
        e.studio.go("device")
        click(e.studio.buttons.keys)
        check(id,H.layouts[id].mouse==nil)
        if H.layouts[id].mouse then
            assert(e.keyTitle:GetText()=="Key 1" and e.mappingTitle:GetText()=="All layers")
        else
            e.layer=2;H.refreshEditor();check(id,false)
        end
        click(e.deviceTab)
        assert(e.page=="device" and e.widgetIndex==1 and e.studio.root:IsVisible())
        count=count+1
    end
end
print("Mapping controls, stance reflow, preview, key inspector and return navigation passed on "..count.." devices.")
