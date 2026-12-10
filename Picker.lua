local _,H=...
local E,ui=H.editor,H.ui
local pageSize=7
local function update()
    local list={}
    local query=(E.search:GetText() or ""):lower()
    for _,spell in ipairs(E.catalog) do
        local text=(spell.name.." "..(spell.detail or "").." "..spell.group):lower()
        if query=="" or text:find(query,1,true) then list[#list+1]=spell end
    end
    local pages=math.max(1,math.ceil(#list/pageSize))
    E.spellPage=math.min(E.spellPage,pages)
    for i,b in ipairs(E.spellRows) do
        local spell=list[(E.spellPage-1)*pageSize+i]
        b.spell=spell; b:SetShown(spell~=nil)
        if spell then b.icon:SetTexture(spell.icon); b.name:SetText(spell.name); b.rank:SetText(spell.detail) end
    end
    E.previous:SetEnabled(E.spellPage>1); E.next:SetEnabled(E.spellPage<pages)
    E.pageText:SetText(#list==0 and "No learned spells match." or ("%d spells - Page %d of %d"):format(#list,E.spellPage,pages))
end
local function assign(b)
    if not b.spell then return end
    local ok,why=H.put(E.id,E.layer,{kind="spell",id=b.spell.id},H.editorStance())
    if ok then
        E.picker:Hide(); E.notice=H.changed().."  "..b.spell.name
    else E.notice=why; E.picker:Hide() end
    H.refreshEditor()
end
local function build()
    local f=CreateFrame("Frame",nil,E.body); E.picker=f
    f:SetAllPoints(); f:SetFrameLevel(E.body:GetFrameLevel()+48); f:EnableMouse(true)
    ui.rect(f,0,0,720,474,{.035,.035,.04,.92})
    local card=ui.box(f,104,10,512,453,ui.deep)
    E.pickerTitle=ui.text(card,16,11,380,32,20,ui.gold)
    ui.button(card,406,14,88,27,"Close",function() f:Hide() end,"quiet")
    local field=ui.box(card,16,53,480,34,ui.surface)
    E.search=CreateFrame("EditBox",nil,field); E.search:SetAutoFocus(false)
    E.search:SetPoint("TOPLEFT",11,-2); E.search:SetPoint("BOTTOMRIGHT",-9,2)
    E.search:SetFontObject(GameFontHighlight); E.search:SetMaxLetters(72)
    E.placeholder=ui.text(field,12,0,438,34,13,ui.muted,"Search learned spells")
    E.search:SetScript("OnTextChanged",function(self) E.placeholder:SetShown(self:GetText()==""); E.spellPage=1; update() end)
    E.search:SetScript("OnEscapePressed",function() f:Hide() end)
    E.search:SetScript("OnEnterPressed",function() if E.spellRows[1].spell then assign(E.spellRows[1]) end end)
    E.spellRows={}
    for i=1,pageSize do
        local b=ui.button(card,16,97+(i-1)*42,480,39,"",assign,"quiet")
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("LEFT",5,0); b.icon:SetSize(30,30); b.icon:SetTexCoord(.07,.93,.07,.93)
        b.name=ui.text(b,45,1,270,36,14,ui.ink); b.rank=ui.text(b,319,1,150,36,12,ui.muted,"","RIGHT")
        E.spellRows[i]=b
    end
    E.pageText=ui.text(card,16,402,251,33,12,ui.muted)
    E.previous=ui.button(card,299,405,88,28,"Previous",function() E.spellPage=E.spellPage-1; update() end)
    E.next=ui.button(card,397,405,88,28,"Next",function() E.spellPage=E.spellPage+1; update() end)
    f:SetScript("OnHide",function() E.search:ClearFocus() end)
end
function H.openSpellPicker()
    if InCombatLockdown() then E.notice="Choose a learned spell after combat."; H.refreshEditor(); return end
    if not E.picker then build() end
    E.catalog=H.learnedSpells(); E.spellPage=1
    local layout=H.layouts[H.db.layout]
    E.pickerTitle:SetText("Choose spell / "..ui.controlName(layout.byID[E.id],layout.family))
    E.picker:Show(); E.search:SetText(""); E.search:SetFocus(); update()
end
