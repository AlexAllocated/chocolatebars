local _, H = ...
local ui = {themes = {}, themeOrder = {}}
H.ui = ui

local function rgb(hex)
    return {tonumber(hex:sub(1, 2), 16)/255, tonumber(hex:sub(3, 4), 16)/255, tonumber(hex:sub(5, 6), 16)/255}
end

local function mix(a, b, weight)
    return {a[1] + (b[1]-a[1])*weight, a[2] + (b[2]-a[2])*weight, a[3] + (b[3]-a[3])*weight}
end

local function translucent(color, alpha)
    return {color[1], color[2], color[3], alpha}
end

-- The HUD uses dark plates for occupied legends and prints empty legends directly on the chocolate.
local presets = {
    {id="chocolate", name="Milk Chocolate", artwork="Chocolate", bare="Unwrapped",
        swatches={"4d2b20","b45254"},
        colors={"291912","472d22","846046","fff1d9","ddc4ab","f5bd80","f39c9e"},
        print={"fff0d8","ffd5a4","f7bbbb"}, description="Smooth milk-chocolate squares with a red foil-lined wrapper."},
    {id="dark", name="Dark Chocolate", artwork="DarkChocolate",
        swatches={"2b1e1c","744563"},
        colors={"1d1519","33252a","765465","fff1e4","d7bec9","e6adc2","f2c88b"},
        description="Deep bittersweet chocolate with a berry-colored wrapper."},
    {id="white", name="White Chocolate", artwork="WhiteChocolate", plainPrint=true,
        swatches={"d8d4cd","5c9486"},
        colors={"1c2924","304037","607b69","fff4d8","d3d8c4","f5dda6","a6ddbc"},
        print={"2e2118","332316","19372c"}, description="Ivory tiles with one hand-cut corner, golden bevels and cocoa lettering. The wrapper is green."},
    {id="peanutbutter", name="Peanut Butter Chocolate", artwork="PeanutButter", plainPrint=true,
        swatches={"cfad8b","c37047"},
        colors={"2c2017","493222","87623e","fff1d6","dfc5a4","ffbe78","f1dc94"},
        print={"281710","301d0f","332011"}, description="Smooth peanut butter centers in fluted chocolate cups, with an orange wrapper."},
    {id="cookiescream", name="Cookies & Cream", artwork="CookiesCream", plainPrint=true,
        swatches={"484240","5485a5"},
        colors={"1d222a","303845","58697c","f5f1e9","c5cfd9","adcff2","ead6b8"},
        print={"fff3d9","fff5e5","e5f4ff"}, description="Dark cocoa wafers with a thin vanilla filling and cream lettering. The wrapper is blue."},
    {id="caramel", name="Caramel Chocolate", artwork="Caramel",
        swatches={"724424","bb8750"},
        colors={"2b1a16","473029","805a43","fff2db","dec0a6","f4bb64","ffc99b"},
        print={"fff6e3","ffedd0","ffe9c7"}, description="Golden caramel ribbons across the cocoa squares, with an amber wrapper."},
    {id="mint", name="Mint Chocolate", artwork="MintChocolate", plainPrint=true,
        swatches={"514846","397c67"},
        colors={"182722","293c34","547663","f0f6e9","bfd6c6","b0e9c4","a6e3d5"},
        print={"ebffed","f4ffea","d5ffea"}, description="Dark chocolate layered over a cool mint filling, with a peppermint-green wrapper."},
    {id="orange", name="Chocolate Orange", artwork="ChocolateOrange", plainPrint=true,
        swatches={"705248","ce7843"},
        colors={"291d19","433029","80573d","fff2e3","dec5b2","ffbd80","ffdc9c"},
        print={"fffcf2","fffef7","fffcf0"}, description="Chocolate segments with curved edges of candied orange peel and a tangerine wrapper."},
    {id="cherry", name="Chocolate Cherry", artwork="ChocolateCherry", plainPrint=true,
        swatches={"6f4f55","ae4053"},
        colors={"2a1920","432a34","805263","fff0e9","dec0c7","ffbbc7","ffdbcd"},
        print={"fff9f8","fffaf5","fff8fc"}, description="Heart-shaped chocolate bonbons with a ruby cherry filling and a deep cherry-red wrapper."},
    {id="smores", name="S'mores", artwork="Smores", plainPrint=true,
        swatches={"6c534a","617c9b"},
        colors={"252029","3b333d","735a54","fff4e3","dfcbb8","f2c493","c6d7f3"},
        print={"fffaf0","fffdf3","fff8eb"}, description="Milk chocolate and toasted marshmallow on a graham cracker. Press a key to squash the marshmallow seam."},
    {id="honeycomb", name="Honeycomb Crunch", artwork="Honeycomb", plainPrint=true,
        swatches={"584e49","c29b5a"},
        colors={"272017","423222","856638","fff5de","dfcfb1","ffce79","f5e4aa"},
        print={"fff5dd","fffae9","fff4d8"}, description="Dark chocolate with a snapped corner revealing amber honeycomb pockets and a honey-gold wrapper."},
    {id="ruby", name="Ruby Chocolate", artwork="Ruby", plainPrint=true,
        swatches={"d4b4bc","98547c"},
        colors={"2b1c27","472f3c","81576d","fff0f1","e1c6d1","f8b8cc","f2dbb8"},
        print={"33162b","40152f","391b32"}, description="Faceted dusty-rose chocolate with a broad satin bevel, plum lettering and a mulberry wrapper."},
    {id="pistachio", name="Pistachio Praline", artwork="Pistachio", plainPrint=true,
        swatches={"c2caaf","979760"},
        colors={"24271c","373e2b","69764d","f5f3de","d5d8be","d4e7a2","f1d69f"},
        print={"212518","283019","252819"}, description="Smooth pistachio-green pralines with espresso lettering, a toasted nut rim and an olive wrapper."},
    {id="wafer", name="Chocolate Wafer", artwork="Wafer", plainPrint=true,
        swatches={"6b564e","768ea5"},
        colors={"20242b","333b45","607180","f6f2ec","cbd3db","b5d5ef","edcc9e"},
        print={"fffaf2","fffcf6","fff9ef"}, description="A cocoa top over two crisp wafer stripes. The Tartarus palm rest carries a waffle imprint, including on the wrapper."},
    {id="birthdaycake", name="Birthday Cake", artwork="BirthdayCake", plainPrint=true,
        swatches={"d9d5ce","9589ba"},
        colors={"292135","42334f","76638c","fff3ec","dfcce5","e2c1fa","abe4e0"},
        print={"302039","34213f","252c3b"}, description="Vanilla-frosted chocolate with colorful sprinkles on the key edges and lilac wrapper."},
    {id="redvelvet", name="Red Velvet", artwork="RedVelvet", plainPrint=true,
        swatches={"8c4a53","c5b7a9"},
        colors={"2c1920","452a32","845762","fff1e4","e2c9bc","f5b9b5","f5dfbe"},
        print={"fffbef","fffcf4","fff9ed"}, description="Crimson cocoa cake squares with cream-cheese frosting along the cut edge and an ivory wrapper."},
}
local roles = {"deep", "surface", "line", "ink", "muted", "accent", "secondary"}
for _, row in ipairs(presets) do
    local p = {name=row.name, id=row.id, artwork=row.artwork, bare=row.bare or row.artwork.."Bare",
        description=row.description, plainPrint=row.plainPrint or false, white={1,1,1}, hardware={1,1,1}}
    p.chocolateColor, p.wrapperColor = rgb(row.swatches[1]), rgb(row.swatches[2])
    for i, role in ipairs(roles) do p[role] = rgb(row.colors[i]) end
    p.hudInk = p.ink
    p.hudMuted = mix(p.muted, p.ink, .50)
    p.hudAccent = p.accent
    p.hudSecondary = p.secondary
    p.keyInk = row.print and rgb(row.print[1]) or p.hudMuted
    p.keyAccent = row.print and rgb(row.print[2]) or p.hudAccent
    p.keySecondary = row.print and rgb(row.print[3]) or p.hudSecondary
    p.rail = translucent(mix(p.deep, rgb("09090a"), .36), .92)
    p.plate = translucent(rgb("101012"), .90)
    p.highlight = translucent(p.hudAccent, .2)
    p.moveCap = mix(p.hardware, p.hudSecondary, .65)
    p.selected = mix(p.deep, p.accent, .13)
    p.hover = mix(p.surface, p.accent, .12)
    p.primary = p.accent
    p.primaryHover = mix(p.primary, p.white, .18)
    p.onPrimary = rgb("19191c")
    p.panel = mix(p.deep, p.surface, .45)
    p.quiet = mix(p.deep, p.surface, .23)
    p.scrim = translucent(rgb("0a0a0d"), .92)
    p.error = rgb("ffa085")
    ui.themes[p.id] = p
    ui.themeOrder[#ui.themeOrder+1] = p
end
local defaultPalette = ui.themes.chocolate
ui.palette = defaultPalette

-- Settings use the global palette. Each HUD root and the Controls diagram
-- own their decorative regions so different layers can render simultaneously.
local function themeGroup(palette,wrapped)
    return {palette=palette,wrapped=wrapped,art={},colors={}}
end
local global=themeGroup(defaultPalette,true)
local owners,devices={},{}
local function groupFor(region)
    if not region then return global end
    if not owners[region] then owners[region]=groupFor(region:GetParent()) end
    return owners[region]
end

function ui.registerDevice(root)
    local group=themeGroup(ui.palette,global.wrapped)
    owners[root]=group
    devices[#devices+1]=group
end

function ui.paletteFor(region)
    return groupFor(region).palette
end

function ui.paint(region,method,role)
    local group=groupFor(region)
    if not group.colors[method] then group.colors[method]={} end
    group.colors[method][region]=role
    region[method](region,unpack(group.palette[role]))
end

function ui.tintHardware(texture,role)
    ui.paint(texture,"SetVertexColor",role)
end

local function prefix(palette,wrapped,loose)
    return (loose or wrapped) and palette.artwork or palette.bare
end

function ui.setHardwareTexture(texture,name,kind)
    local group=groupFor(texture)
    local source=group.art[texture] or {}
    source.name,source.loose=name,kind=="keycaps"
    group.art[texture]=source
    texture:SetTexture(ui.media..prefix(group.palette,group.wrapped,source.loose)..name)
end

local function repaint(group,palette,wrapped)
    local changed=group.palette~=palette
    if not changed and group.wrapped==wrapped then return false end
    group.palette,group.wrapped=palette,wrapped
    for texture,source in pairs(group.art) do
        if changed or not source.loose then
            texture:SetTexture(ui.media..prefix(palette,wrapped,source.loose)..source.name)
        end
    end
    if changed then
        for method,widgets in pairs(group.colors) do
            for widget,role in pairs(widgets) do widget[method](widget,unpack(palette[role])) end
        end
    end
    return changed
end

local function repaintDevice(group)
    local layer=group.layer
    local palette=ui.themes[H.db.layerThemes[layer]] or ui.palette
    local wrapped=H.db.layerWrappers[layer]
    if wrapped==nil then wrapped=H.db.wrapped end
    return repaint(group,palette,wrapped)
end

function ui.showDeviceLayer(root,layer)
    local group=owners[root]
    group.layer=layer
    repaintDevice(group)
end

local function refreshThemes()
    local changed=repaint(global,ui.palette,H.db.wrapped)
    for _,group in ipairs(devices) do
        changed=repaintDevice(group) or changed
    end
    if changed and H.refreshKeyFonts then H.refreshKeyFonts() end
end

function H.selectTheme(id)
    ui.palette=ui.themes[id] or defaultPalette
    H.db.theme=ui.palette.id
    refreshThemes()
end

function H.selectLayerTheme(layer,id)
    if not H.layers[layer] or (id and not ui.themes[id]) then return end
    H.db.layerThemes[layer]=id
    refreshThemes()
end

function H.selectWrapper(wrapped,layer)
    if wrapped~=nil and type(wrapped)~="boolean" then return end
    if layer then
        if not H.layers[layer] then return end
        H.db.layerWrappers[layer]=wrapped
    elseif wrapped~=nil then
        H.db.wrapped=wrapped
    else
        return
    end
    refreshThemes()
end
