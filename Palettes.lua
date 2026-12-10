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
    {id="white", name="White Chocolate", artwork="WhiteChocolate",
        swatches={"cbbca6","5c9487"},
        colors={"1c2924","304037","607b69","fff4d8","d3d8c4","f5dda6","a6ddbc"},
        print={"392921","543617","234a3a"}, description="Ivory chocolate with dark lettering and a green wrapper."},
    {id="peanutbutter", name="Peanut Butter Chocolate", artwork="PeanutButter",
        swatches={"a36d42","c27048"},
        colors={"2c2017","493222","87623e","fff1d6","dfc5a4","ffbe78","f1dc94"},
        print={"29190e","38200d","382414"}, description="Toasted peanut butter swirled into the chocolate, with an orange wrapper."},
    {id="cookiescream", name="Cookies & Cream", artwork="CookiesCream",
        swatches={"c7c3bc","5485a5"},
        colors={"1d222a","303845","58697c","f5f1e9","c5cfd9","adcff2","ead6b8"},
        print={"252831","283f58","263d53"}, description="Cream-colored chocolate studded with dark cookie crumbs, with a blue wrapper."},
    {id="caramel", name="Caramel Chocolate", artwork="Caramel",
        swatches={"724424","bb8750"},
        colors={"2b1a16","473029","805a43","fff2db","dec0a6","f4bb64","ffc99b"},
        print={"fff6e3","ffedd0","ffe9c7"}, description="Golden caramel ribbons across the cocoa squares, with an amber wrapper."},
}
local roles = {"deep", "surface", "line", "ink", "muted", "accent", "secondary"}
for _, row in ipairs(presets) do
    local p = {name=row.name, id=row.id, artwork=row.artwork, bare=row.bare or row.artwork.."Bare",
        description=row.description, white={1,1,1}, hardware={1,1,1}}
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

-- Remember the current role of each decorative region, including hover and selected states.
-- A palette switch repaints existing widgets without rebuilding secure buttons or their bindings.
local regions = {SetTextColor = {}, SetVertexColor = {}, SetColorTexture = {}, SetBackdropColor = {}, SetBackdropBorderColor = {}}
function ui.paint(region, method, role)
    regions[method][region] = role
    region[method](region, unpack(ui.palette[role]))
end

function ui.tintHardware(texture, role)
    ui.paint(texture, "SetVertexColor", role)
end

-- Pressed sheets are cropped from the matching device. Loose caps depend only on flavor.
local artwork = {}
local devicePrefix = defaultPalette.artwork
function ui.setHardwareTexture(texture, name, kind)
    artwork[texture] = artwork[texture] or {}
    local source = artwork[texture]
    source.name, source.loose = name, kind == "keycaps"
    texture:SetTexture(ui.media..(source.loose and ui.palette.artwork or devicePrefix)..name)
end

function H.selectTheme(id)
    local palette = ui.themes[id] or defaultPalette
    local prefix = H.db.wrapped and palette.artwork or palette.bare
    local changed = palette ~= ui.palette
    H.db.theme = palette.id
    if not changed and prefix == devicePrefix then return end
    devicePrefix = prefix
    for texture, source in pairs(artwork) do
        if changed or not source.loose then
            texture:SetTexture(ui.media..(source.loose and palette.artwork or prefix)..source.name)
        end
    end
    ui.palette = palette
    if changed then
        for method, widgets in pairs(regions) do
            for widget, role in pairs(widgets) do
                widget[method](widget, unpack(palette[role]))
            end
        end
    end
end
