-- Exercise the editor and actual tile pool together. The picker mock sends a
-- setup callback, live previews and cancellation in the same order as WoW.
local env=dofile("tests/runtime.lua")
local function instance()
    local H={}
    for file in io.lines("chocolatebars.toc") do
        if file:match("%.lua$") then assert(loadfile(file))("chocolatebars",H) end
    end
    return H
end
local H=instance()
ChocolateBarsDB={layout="left",devices={"left","right"},barArtwork="outlined",wrapperAnimations=false}
env.event("ADDON_LOADED","chocolatebars"); env.event("PLAYER_LOGIN")
assert(H.put("F",1,{kind="spell",id=810}) and H.apply())
H.openEditor()
local e=H.editor
local function click(b)
    assert(b:IsEnabled() and b:IsVisible(),"control unavailable")
    b.scripts.OnClick(b)
end
local function key(id,device) return H.hudAnchor(id,1,device) end
local function equalRGB(a,r,g,b)
    assert(a and math.abs(a[1]-r)<.001 and math.abs(a[2]-g)<.001 and math.abs(a[3]-b)<.001)
end
local picker=CreateFrame("Frame")
picker:Hide()
ColorPickerFrame=picker
function picker:SetupColorPickerAndShow(info)
    self.swatchFunc=info.swatchFunc
    self.cancelFunc=info.cancelFunc
    self.rgb={info.r,info.g,info.b}
    self.swatchFunc()
    self:Show()
end
function picker:GetColorRGB() return unpack(self.rgb) end
function picker:select(...) self.rgb={...};self.swatchFunc() end
function picker:cancel() self.cancelFunc(); self:Hide() end
local function chooseColor(button,r,g,b)
    click(button)
    assert(picker:IsShown())
    picker:select(r,g,b)
    picker:Hide()
end
local function chooseOutline(button,index)
    click(button); click(e.menuRows[index])
end

click(e.sectionButtons.buttons)
local p=e.buttonOptions
local c=p.controls
local b=key("F")
local other=key("J","right")
assert(b.slotRim.texCoord[1]==.5 and b.legend.fontSize==9 and b.legend.outline=="OUTLINE")
assert(not p.resets.labelSize:IsEnabled() and not H.db.buttonAppearance)
local hitWidth,mask=b:GetWidth(),b.icon.mask
local snapshot=H.live
c.labelSize:SetValue(150)
chooseOutline(c.labelOutline,4)
assert(b.legend.fontSize==14 and b.legend.outline=="THICKOUTLINE")
assert(other.legend.fontSize==14 and e.previewKeys[1].legend.fontSize==14)
assert(b.count.fontSize==11 and b:GetWidth()==hitWidth and b.icon.mask==mask)
click(c.labelColor); assert(not H.buttonChoice(nil,"labelColor"))
picker:select(0,1,0)
equalRGB(b.legend.textColor,0,1,0)
picker:cancel()
assert(not H.buttonChoice(nil,"labelColor"))
equalRGB(b.legend.textColor,unpack(H.ui.palette.hotkeyInk))
chooseColor(c.labelColor,1,0,0)
chooseColor(c.borderColor,0,0,0)
for width=0,3 do
    c.borderWidth:SetValue(width)
    assert(b.slotRim:IsShown()==(width~=0) and other.slotRim:IsShown()==(width~=0))
    if width>0 then
        H.setKeyDepressed(b,true)
        assert(b.slotRim.texCoord[1]==(4+width)/8 and b.slotRim.texCoord[3]==.5)
        assert(b.keyRims[5].texCoord[1]==.5 and b.currentSpellBorder.texCoord[1]==0)
        H.setKeyDepressed(b,false)
        assert(b.slotRim.texCoord[3]==0)
    end
end
assert(H.live==snapshot)
-- Simulate a modifier chord that would spill left if scaled all the way.
local label=b.legend
label:SetText("C-S-F")
function label:GetUnboundedStringWidth() return self.fontSize*3 end
H.refreshKeyFonts()
assert(label.fontSize==math.floor((b.slotWidth-4)/3) and label:GetText()=="C-S-F")
label:SetText("F")
label.GetUnboundedStringWidth=nil
H.refreshKeyFonts()
assert(label.fontSize==14)
for _,flavor in ipairs(H.ui.themeOrder) do
    H.selectTheme(flavor.id)
    assert(b.slotRim.tex==H.ui.media..H.pieceMasks[flavor.artwork][0].."Rims.blp")
    equalRGB(b.slotRim.tint,0,0,0)
    equalRGB(b.legend.textColor,1,0,0)
end
click(e.deviceTab); click(e.studio.buttons.buttonAppearance)
local d=e.studio.buttonOptions
assert(d.root:IsVisible() and not d.resets.labelColor:IsEnabled())
d.controls.borderWidth:SetValue(1)
d.controls.labelSize:SetValue(75)
chooseColor(d.controls.labelColor,0,0,1)
chooseOutline(d.controls.labelOutline,2)
assert(b.slotRim.texCoord[1]==.625 and b.legend.fontSize==7 and b.legend.outline=="")
assert(other.slotRim.texCoord[1]==.875 and other.legend.fontSize==14 and other.legend.outline=="THICKOUTLINE")
equalRGB(b.legend.textColor,0,0,1)
equalRGB(e.studio.frames[1].previewKeys[1].legend.textColor,0,0,1)
click(d.controls.borderColor)
picker:select(1,1,1); picker:cancel()
assert(not H.buttonChoice("left","borderColor") and not d.resets.borderColor:IsEnabled())
click(e.controlTab)
equalRGB(e.keys[1].legend.textColor,0,0,1)
click(e.globalTab); click(e.sectionButtons.buttons)
equalRGB(e.previewKeys[1].legend.textColor,1,0,0)
chooseColor(c.labelColor,1,1,0)
equalRGB(b.legend.textColor,0,0,1)
equalRGB(other.legend.textColor,1,1,0)
click(e.deviceTab); click(e.studio.buttons.buttonAppearance)
for _,id in ipairs({"borderWidth","labelSize","labelColor","labelOutline"}) do click(d.resets[id]) end
assert(not H.db.views.left.buttonAppearance and b.legend.fontSize==14 and b.slotRim.texCoord[1]==.875)
equalRGB(b.legend.textColor,1,1,0)
click(e.studio.buttons.done)
assert(not d.root:IsVisible() and e.studio.buttons.buttonAppearance:IsVisible())

-- Keep the HUD committed during combat. The preview can show staged edits.
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(H.setButtonChoice("left","borderWidth",0))
assert(H.pending and b.slotRim:IsVisible() and not e.studio.frames[1].previewKeys[1].slotRim:IsShown())
env.combat=false;env.event("PLAYER_REGEN_ENABLED")
assert(not key("F").slotRim:IsShown() and other.slotRim:IsVisible())
assert(H.setButtonChoice("left","borderWidth",nil))
for _,mode in ipairs({"keycaps","actions","wrapped","unwrapped","outlined"}) do
    H.db.barArtwork=mode
    assert(H.apply())
    b=key("F")
    assert(b.slotRim:IsShown()==not H.hasChocolateArtwork(mode))
    if mode=="actions" then assert(not key("G").slotRim:IsShown()) end
    equalRGB(b.legend.textColor,1,1,0)
    assert(b.legend.fontSize==14 and b.legend.outline=="THICKOUTLINE")
end
-- A color belongs to a displayed chord, independent of the inherited
-- ability and the physical modifier that happens to be down right now.
local function selectLayer(options,n)
    click(options.controls.labelLayer)
    local row=e.menuRows[n+1]
    assert(row.colorChip:IsShown())
    click(row)
    assert(options.layer==(n>0 and n or nil))
end
local function held(layer)
    env.mods=layer-1
    env.event("MODIFIER_STATE_CHANGED")
end
click(e.globalTab); click(e.sectionButtons.buttons)
selectLayer(p,2)
assert(e.previewKeys[1].displayLayer==2)
chooseColor(c.labelColor,1,0,1)
assert(H.buttonChoice(nil,"labelColor",2)=="FF00FF" and H.buttonChoice(nil,"labelColor")=="FFFF00")
equalRGB(e.previewKeys[1].legend.textColor,1,0,1)
equalRGB(b.legend.textColor,1,1,0)
held(2)
equalRGB(b.legend.textColor,1,0,1)
equalRGB(other.legend.textColor,1,0,1)
click(c.labelLayer)
equalRGB(e.menuRows[3].colorChip.color,1,0,1)
click(e.menuRows[4])
assert(p.layer==3)
click(c.labelOutline)
assert(not e.menuRows[3].colorChip:IsShown())
click(e.menuRows[4])
chooseColor(c.labelColor,0,1,1)
selectLayer(p,1)
chooseColor(c.labelColor,1,1,1)
held(1)
equalRGB(b.legend.textColor,1,1,1)
selectLayer(p,0)
equalRGB(e.previewKeys[1].legend.textColor,1,1,0)
held(4)
equalRGB(b.legend.textColor,1,1,0)
click(e.deviceTab);click(e.studio.buttons.buttonAppearance)
selectLayer(d,2)
assert(not d.resets.labelColor:IsEnabled() and e.studio.frames[1].previewKeys[1].displayLayer==2)
equalRGB(e.studio.frames[1].previewKeys[1].legend.textColor,1,0,1)
click(d.controls.labelColor)
picker:select(0,0,1)
picker:cancel()
assert(not H.buttonChoice("left","labelColor",2))
chooseColor(d.controls.labelColor,1,0,0)
held(2)
equalRGB(b.legend.textColor,1,0,0)
equalRGB(other.legend.textColor,1,0,1)
selectLayer(d,0)
chooseColor(d.controls.labelColor,0,1,0)
equalRGB(b.legend.textColor,1,0,0)
held(3)
equalRGB(b.legend.textColor,0,1,0)
equalRGB(other.legend.textColor,0,1,1)
click(d.resets.labelColor)
equalRGB(b.legend.textColor,0,1,1)
selectLayer(d,2)
held(2)
click(d.resets.labelColor)
equalRGB(b.legend.textColor,1,0,1)
assert(not H.db.views.left.buttonAppearance)
assert(H.setButtonChoice(nil,"labelColor","FFFF00",2))
equalRGB(b.legend.textColor,1,1,0)
env.combat=true; env.event("PLAYER_REGEN_DISABLED")
assert(H.setButtonChoice("left","labelColor","FF0000",2))
held(3);held(2)
equalRGB(b.legend.textColor,1,1,0)
equalRGB(e.studio.frames[1].previewKeys[1].legend.textColor,1,0,0)
env.combat=false; env.event("PLAYER_REGEN_ENABLED")
equalRGB(key("F").legend.textColor,1,0,0)
click(d.resets.labelColor)
held(1)
for n=1,#H.layers do
    selectLayer(d,n)
    assert(H.setButtonChoice("left","labelColor",("%02x0000"):format(10+n),n))
    held(n)
    equalRGB(key("F").legend.textColor,(10+n)/255,0,0)
    equalRGB(e.studio.frames[1].previewKeys[1].legend.textColor,(10+n)/255,0,0)
    click(d.resets.labelColor)
end
held(1)
assert(not H.setButtonChoice(nil,"labelSize",120,1))
assert(not H.setButtonChoice(nil,"labelColor","000000",9))
assert(not H.setButtonChoice(nil,"labelColor","000000",0))
assert(not H.setButtonChoice(nil,"labelColor","FFFFFF",1))
assert(H.setButtonChoice(nil,"labelColor","FFFFFF",8))
assert(H.setButtonChoice(nil,"labelColor",nil,8))
assert(not H.buttonChoice(nil,"labelColor",8))
-- Burst updates are cosmetic only and coalesce to one render.
local queued,paint,after,refresh={},0,C_Timer.After,H.refreshButtonStyles
C_Timer.After=function(_,cb) queued[#queued+1]=cb end
H.refreshButtonStyles=function() paint=paint+1;refresh() end
for i=1,60 do H.setButtonChoice(nil,"borderWidth",i%4) end
assert(#queued==1 and paint==0); queued[1]()
assert(paint==1 and not b.slotRim:IsShown())
assert(not H.setButtonChoice(nil,"borderWidth",0) and #queued==1)
C_Timer.After=after
local saved=CopyTable(H.db)
saved.buttonAppearance.labelSize=500
saved.views.left.buttonAppearance={labelColor="bogus",borderWidth=-3,layerColors={[3]="abcdef",[7]=false,[9]="001122"}}
saved.views.right.buttonAppearance={layerColors=123}
assert(H.openDB(saved,H.char) and H.apply())
assert(H.buttonChoice("left","labelColor",3)=="ABCDEF" and not H.buttonChoice("left","labelColor",7))
assert(not H.buttonChoice("left","labelColor",9) and not H.db.views.right.buttonAppearance)
assert(H.buttonLabel(H.buttonStyle("right"),3).labelColor=="00FFFF")
assert(H.buttonStyle("left").labelSize==150 and H.buttonStyle("left").labelColor=="FFFF00")
assert(not H.buttonChoice("left","labelColor") and H.buttonChoice("left","borderWidth")==0)
assert(not H.setButtonChoice(nil,"labelColor","FFFF00XX"))
-- A picker from an earlier profile must not overwrite its replacement.
click(e.globalTab);click(e.sectionButtons.buttons);click(c.labelColor)
assert(H.openDB(CopyTable(H.db),H.char) and H.apply())
picker:select(0,1,0);picker:cancel()
assert(H.buttonChoice(nil,"labelColor")=="FFFF00")
click(c.labelColor)
local stale=picker.swatchFunc
env.event("PLAYER_LOGOUT")
assert(not picker:IsShown() and not H.setButtonChoice)
stale()
local second=instance()
assert(second.openDB({layout="left"},{}))
second.startRuntime()
assert(not second.buttonChoice("left","labelColor") and not second.buttonStyle("left").labelSize)
second.stopRuntime()
print("Passed button weights, colors, labels, inheritance, previews, combat, profiles and picker lifetime.")
