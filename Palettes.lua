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

-- Palette columns describe the settings panel and the tint of the baked device art.
-- Gruvbox uses the original dark palette from morhetz/gruvbox.
local chocolateColors = {"291912", "472d22", "846046", "fff1d9", "ddc4ab", "f5bd80", "f39c9e", "ffffff"}
local presets = {
    -- Name          Panel     Control   Border    Text      Muted     Accent    Movement  Hardware
    {"Chocolate",   colors=chocolateColors, artwork="Chocolate", description="Molded milk-chocolate keys with dark snap grooves and a torn red wrapper. Cream legends and caramel highlights stand out against the cocoa panels."},
    {"Unwrapped",   colors=chocolateColors, artwork="Unwrapped", keycaps="Chocolate", description="A bare chocolate slab that follows the shape of the keys, with cocoa-colored Tartarus controls and palm rest. Uses the Chocolate theme's cream legends and caramel highlights."},
    {"Gruvbox",     "282828", "3c3836", "665c54", "ebdbb2", "bdae93", "fabd2f", "8ec07c", "ffcb83", description="Warm charcoal panels with cream text, gold highlights and sage green accents."},
    {"Gilded",      "16171b", "29292d", "47423d", "f2e8d6", "b3b0ad", "e6c285", "b3f0e8", "ffffff", id="classic", description="Charcoal panels with warm ivory text, muted gold highlights and pale aqua accents."},
    {"Fjord",       "1e2c3c", "2d4054", "536c80", "e7f1fb", "b8cad9", "88c9ff", "a4e3de", "95cfff", description="Slate blue panels with ice blue highlights and pale teal accents."},
    {"Ember",       "29201f", "42302d", "70534b", "ffe9d8", "d5b7a9", "ff9973", "ffd070", "ff9877", description="Dark brown panels with coral highlights and amber accents."},
    {"Orchid",      "292137", "3c2f4b", "69557d", "f3e8ff", "d0bedc", "dbabff", "ffb2cf", "d5a0ff", description="Deep violet panels with lavender highlights and soft pink accents."},
    {"Tidepool",    "142e30", "214347", "467170", "ddf5ed", "abd2c9", "64e3cb", "afdbff", "72ddd3", description="Dark teal panels with turquoise highlights and pale blue accents."},
    {"Rosewood",    "301d27", "4b2c3b", "7c4f62", "ffebf0", "dfbaca", "ff99ba", "f8cb98", "ff9abe", description="Burgundy panels with rose pink highlights and peach accents."},
    {"Moss",        "242b1c", "38412c", "616c46", "eff3d8", "c4cfac", "b5da73", "f5c87c", "bfdf85", description="Dark olive panels with leaf green highlights and golden accents."},
    {"Parchment",   "ede4cd", "f9f2dd", "aa9878", "332c25", "655745", "804024", "28645c", "e7ceaa", description="Light cream panels with dark brown text, copper highlights and deep teal accents."},
    {"Monochrome",  "191919", "323232", "616161", "ffffff", "bdbdbd", "f2f2f2", "cdcdcd", "d2d2d2", description="Black and gray panels with white text and silver highlights."},
}
local roles = {"deep", "surface", "line", "ink", "muted", "accent", "secondary", "hardware"}
for _, row in ipairs(presets) do
    local p = {name = row[1], id = row.id or row[1]:lower(), artwork = row.artwork or "", description = row.description, white = {1, 1, 1}}
    p.keycaps = row.keycaps or p.artwork
    for i, role in ipairs(roles) do p[role] = rgb(row.colors and row.colors[i] or row[i+1]) end
    local light = p.id == "parchment"
    -- Key legends always sit on dark hardware, including with the light settings panel.
    p.hudInk = light and rgb("f9f2dd") or p.ink
    p.hudMuted = light and rgb("dfd2b6") or mix(p.muted, p.hudInk, .50)
    p.hudAccent = light and rgb("ffbd82") or p.accent
    p.hudSecondary = light and rgb("9bdfcc") or p.secondary
    p.rail = translucent(light and rgb("322c26") or mix(p.deep, rgb("09090a"), .36), .92)
    p.plate = translucent(rgb("101012"), .90)
    p.highlight = translucent(p.hudAccent, .2)
    p.moveCap = mix(p.hardware, p.hudSecondary, .65)
    p.selected = mix(p.deep, p.accent, .13)
    p.hover = mix(p.surface, p.accent, .12)
    p.primary = p.id == "classic" and rgb("ba9663") or p.accent
    p.primaryHover = light and mix(p.primary, rgb("000000"), .18) or mix(p.primary, p.white, .18)
    p.onPrimary = light and rgb("fff9ed") or rgb("19191c")
    p.panel = mix(p.deep, p.surface, .45)
    p.quiet = mix(p.deep, p.surface, .23)
    p.scrim = translucent(rgb("0a0a0d"), .92)
    p.error = light and rgb("942a24") or rgb("ffa085")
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

local hardware = {}
function ui.tintHardware(texture, role)
    if not hardware[texture] then
        hardware[texture] = true
        texture:SetDesaturated(ui.palette.id == "monochrome")
    end
    ui.paint(texture, "SetVertexColor", role)
end

-- Keep the basename alongside the texture so a theme change also updates
-- baked press frames, including a key that is currently held down.
local artwork = {}
function ui.setHardwareTexture(texture, name, kind)
    kind = kind or "artwork"
    local source = artwork[texture] or {}
    source.name, source.kind = name, kind
    artwork[texture] = source
    texture:SetTexture(ui.media..ui.palette[kind]..name)
end

function H.selectTheme(id)
    local palette = ui.themes[id] or defaultPalette
    H.db.theme = palette.id
    if ui.palette == palette then return end
    for texture, source in pairs(artwork) do
        if palette[source.kind] ~= ui.palette[source.kind] then
            texture:SetTexture(ui.media..palette[source.kind]..source.name)
        end
    end
    ui.palette = palette
    for texture in pairs(hardware) do texture:SetDesaturated(palette.id == "monochrome") end
    for method, widgets in pairs(regions) do
        for widget, role in pairs(widgets) do
            widget[method](widget, unpack(palette[role]))
        end
    end
end
