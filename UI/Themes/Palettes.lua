local _, H = ...
local L=H.L or function(source) return source end -- Offline artwork tools load this file directly.
local ui = {themes = {}, themeOrder = {}}
H.ui = ui

local function rgb(hex)
    return {tonumber(hex:sub(1, 2), 16)/255, tonumber(hex:sub(3, 4), 16)/255, tonumber(hex:sub(5, 6), 16)/255}
end

local function mix(a, b, weight)
    return {a[1] + (b[1]-a[1])*weight, a[2] + (b[2]-a[2])*weight, a[3] + (b[3]-a[3])*weight}
end

-- Choose one printing ink for the layer title and wrapper controls.
local darkInk,lightInk=rgb("070403"),rgb("fff8e5")

local function translucent(color, alpha)
    return {color[1], color[2], color[3], alpha}
end

-- Each flavor supplies the ink for legends printed directly on the chocolate.
local presets = {
    {id="chocolate", lightWrapperInk=true, name=L("Milk Chocolate"), artwork="Chocolate", foil="ffcb7c", lettering="bounce", bare="Unwrapped",
        swatches={"4d2b20","b45254"}, cues={"ffb8ae","ffdc8d"},
        colors={"291912","472d22","846046","fff1d9","ddc4ab","f5bd80","f39c9e"},
        print={"fff0d8","ffd5a4","f7bbbb"}, description=L("Smooth milk-chocolate squares with a red foil-lined wrapper.")},
    {id="dark", lightWrapperInk=true, name=L("Dark Chocolate"), artwork="DarkChocolate", foil="e3c3ff", lettering="crest",
        swatches={"2b1e1c","744563"}, cues={"ebbbfb","ffe3a4"},
        colors={"1d1519","33252a","765465","fff1e4","d7bec9","e6adc2","f2c88b"},
        description=L("Deep bittersweet chocolate with a berry-colored wrapper.")},
    {id="white", name=L("White Chocolate"), artwork="WhiteChocolate", foil="bddfe6", lettering="crest", plainPrint=true,
        swatches={"d8d4cd","5c9486"}, cues={"b7f9d9","fff1b0"},
        colors={"1c2924","304037","607b69","fff4d8","d3d8c4","f5dda6","a6ddbc"},
        print={"2e2118","332316","19372c"}, description=L("Ivory tiles with one hand-cut corner, golden bevels and cocoa lettering. The wrapper is green.")},
    {id="peanutbuttercups", name=L("Peanut Butter Cups"), artwork="PeanutCups", foil="c4d2e1", paperboard=true, lettering="punch", plainPrint=true,
        swatches={"e2caaa","e44c1c"}, cues={"fff0b2","ffab62"},
        colors={"281a14","40271c","8b5d38","fff5d9","ecd3b9","dfebfa","a7e3cf"},
        print={"fff5d9","fff6df","fff9eb"}, description=L("Smooth peanut butter centers in fluted chocolate cups, with an orange wrapper.")},
    {id="peanutbutter", name=L("Peanut Butter Chocolate"), artwork="PeanutButter", foil="ffda78", lettering="punch", plainPrint=true,
        swatches={"cfad8b","c37047"}, cues={"ffdd9b","ffb895"},
        colors={"2c2017","493222","87623e","fff1d6","dfc5a4","ffbe78","f1dc94"},
        print={"281710","301d0f","332011"}, description=L("Peanut butter squares on a milk chocolate bar, wrapped in an orange space adventure.")},
    {id="cookiescream", name=L("Cookies & Cream"), artwork="CookiesCream", foil="c8e8ff", lettering="punch", plainPrint=true,
        swatches={"c0bab3","5485a5"}, cues={"b3e8ff","ffddb4"},
        colors={"1d222a","303845","58697c","f5f1e9","c5cfd9","adcff2","ead6b8"},
        print={"302326","382129","28262c"}, description=L("Smooth vanilla keytops with cocoa lettering and a thin biscuit layer along each bevel. The blue wrapper carries a cookie stamp and silver foil.")},
    {id="caramel", name=L("Caramel Chocolate"), artwork="Caramel", foil="ffb661", lettering="swing",
        swatches={"724424","bb8750"}, cues={"ffda7b","ffbca9"},
        colors={"2b1a16","473029","805a43","fff2db","dec0a6","f4bb64","ffc99b"},
        print={"fff6e3","ffedd0","ffe9c7"}, description=L("Golden caramel ribbons across the cocoa squares, with an amber wrapper.")},
    {id="mint", lightWrapperInk=true, name=L("Mint Chocolate"), artwork="MintChocolate", foil="9ef3dc", lettering="punch", plainPrint=true,
        swatches={"514846","397c67"}, cues={"a5ffcf","c1efff"},
        colors={"182722","293c34","547663","f0f6e9","bfd6c6","b0e9c4","a6e3d5"},
        print={"ebffed","f4ffea","d5ffea"}, description=L("Dark chocolate layered over a cool mint filling, with a peppermint-green wrapper.")},
    {id="orange", name=L("Chocolate Orange"), artwork="ChocolateOrange", foil="ffb878", lettering="punch", plainPrint=true,
        swatches={"705248","ce7843"}, cues={"ffcc87","fff09e"},
        colors={"291d19","433029","80573d","fff2e3","dec5b2","ffbd80","ffdc9c"},
        print={"fffcf2","fffef7","fffcf0"}, description=L("Chocolate segments with curved edges of candied orange peel and a tangerine wrapper.")},
    {id="cherry", lightWrapperInk=true, name=L("Chocolate Cherry Float"), artwork="ChocolateCherry", foil="ff9c99", lettering="bounce", plainPrint=true,
        swatches={"6f4f55","ae4053"}, cues={"ffb1cb","ffdfb6"},
        colors={"2a1920","432a34","805263","fff0e9","dec0c7","ffbbc7","ffdbcd"},
        print={"fff9f8","fffaf5","fff8fc"}, description=L("Heart-shaped chocolate bonbons with a ruby cherry filling and a deep cherry-red wrapper.")},
    {id="smores", lightWrapperInk=true, name=L("S'mores"), artwork="Smores", foil="fffaf0", lettering="punch", plainPrint=true,
        swatches={"6c534a","617c9b"}, cues={"ffdcab","bcdfff"},
        colors={"252029","3b333d","735a54","fff4e3","dfcbb8","f2c493","c6d7f3"},
        print={"fffaf0","fffdf3","fff8eb"}, description=L("Milk chocolate and toasted marshmallow on a graham cracker. Press a key to squash the marshmallow seam.")},
    {id="honeycomb", name=L("Honeycomb Crunch"), artwork="Honeycomb", foil="ffdd70", lettering="bounce", plainPrint=true,
        swatches={"584e49","c29b5a"}, cues={"ffe486","ffd1a4"},
        colors={"272017","423222","856638","fff5de","dfcfb1","ffce79","f5e4aa"},
        print={"fff5dd","fffae9","fff4d8"}, description=L("Dark chocolate with a snapped corner revealing amber honeycomb pockets and a honey-gold wrapper.")},
    {id="ruby", lightWrapperInk=true, name=L("Ruby Chocolate"), artwork="Ruby", foil="ffc2d7", lettering="crest", plainPrint=true,
        swatches={"d4b4bc","98547c"}, cues={"ffbed9","ffdda6"},
        colors={"2b1c27","472f3c","81576d","fff0f1","e1c6d1","f8b8cc","f2dbb8"},
        print={"33162b","40152f","391b32"}, description=L("Faceted dusty-rose chocolate with a broad satin bevel, plum lettering and a mulberry wrapper.")},
    {id="pistachio", name=L("Pistachio Praline"), artwork="Pistachio", foil="e1ed9c", lettering="punch", plainPrint=true,
        swatches={"c2caaf","979760"}, cues={"daf397","ffe0a8"},
        colors={"24271c","373e2b","69764d","f5f3de","d5d8be","d4e7a2","f1d69f"},
        print={"212518","283019","252819"}, description=L("Smooth pistachio-green pralines with espresso lettering, a toasted nut rim and an olive wrapper.")},
    {id="wafer", name=L("Chocolate Wafer"), artwork="Wafer", foil="ffe0a9", lettering="punch", plainPrint=true,
        swatches={"6b564e","768ea5"}, cues={"b5e0ff","ffd59e"},
        colors={"20242b","333b45","607180","f6f2ec","cbd3db","b5d5ef","edcc9e"},
        print={"fffaf2","fffcf6","fff9ef"}, description=L("A cocoa top over two crisp wafer stripes with a blue wrapper.")},
    {id="birthdaycake", name=L("Birthday Cake"), artwork="BirthdayCake", foil="e2c1ff", lettering="bounce", plainPrint=true,
        swatches={"d9d5ce","9589ba"}, cues={"dfc8ff","aaf9e1"},
        colors={"292135","42334f","76638c","fff3ec","dfcce5","e2c1fa","abe4e0"},
        print={"302039","34213f","252c3b"}, description=L("Vanilla-frosted chocolate with colorful sprinkles on the key edges and lilac wrapper.")},
    {id="redvelvet", name=L("Red Velvet"), artwork="RedVelvet", foil="eea979", lettering="crest", plainPrint=true,
        swatches={"8c4a53","c5b7a9"}, cues={"ffb5b3","ffeac5"},
        colors={"2c1920","452a32","845762","fff1e4","e2c9bc","f5b9b5","f5dfbe"},
        print={"fffbef","fffcf4","fff9ed"}, description=L("Crimson cocoa cake squares with cream-cheese frosting along the cut edge and an ivory wrapper.")},
    {id="ube", name=L("Ube White Chocolate"), artwork="Ube", foil="deb6ff", lettering="swing", plainPrint=true,
        swatches={"66508f","b9babe"}, cues={"dfc2ff","ffe3a6"},
        colors={"251c31","3c2d4c","755987","fff4ef","e4cedf","e2b8ff","fce3bf"},
        print={"fff8ed","fffaf2","fff6ef"}, description=L("Deep violet ube squares with a shaved lavender corner, ivory lettering and brushed silver paper.")},
    {id="pretzel", name=L("Chocolate-Dipped Pretzel"), artwork="Pretzel", foil="ffd694", lettering="swing", plainPrint=true,
        swatches={"6b5148","c0a480"}, cues={"ffdc96","ffbea0"},
        colors={"29211b","413328","796149","fff4dc","decab0","f6ca85","f2d7ae"},
        print={"fffff8","ffffff","fffef9"}, description=L("Rounded pretzel bites dipped in milk chocolate, with flake salt on the toasted corner and a twisted bakery stamp on parchment.")},
    {id="neapolitan", name=L("Neapolitan"), artwork="Neapolitan", foil="ffced1", lettering="bounce", plainPrint=true, bandedKeys=true,
        swatches={"d8b1b9","8caba8"}, cues={"ffbfd3","bdffdf"},
        colors={"292028","43343b","7a6570","fff4e8","dfced2","ffc4cf","c9eadb"},
        print={"fff9eb","fffcf1","fff7e9"}, description=L("Strawberry on top, two vanilla rows in the middle and cocoa on the bottom. The lettering changes with each band, even on loose keys.")},
    {id="espresso", lightWrapperInk=true, name=L("Espresso Truffle"), artwork="Espresso", foil="e0b088", lettering="punch", plainPrint=true,
        swatches={"52504b","794e32"}, cues={"ffe0a1","ffb18a"},
        colors={"211b1c","382b29","6b5145","fff2df","dbc5ae","edb88d","f5d7a8"},
        print={"fff5e3","fff9ee","fff5e7"}, description=L("Bittersweet espresso domes in copper foil. Press a key to expose more of the crema crescent.")},
    {id="peppermintbark", name=L("Peppermint Bark"), artwork="PeppermintBark", foil="e6f5ff", lettering="swing", plainPrint=true,
        swatches={"d9d6d2","c34a50"}, cues={"ffbbc1","bdffdd"},
        colors={"2c2024","493038","7d5863","fff6e9","e2cdd1","ffbdc3","cfecda"},
        print={"321924","3c1724","262129"}, description=L("Ivory bark over bittersweet chocolate with candy-cane chips on the snapped edge and striped peppermint paper.")},
    {id="coconut", name=L("Toasted Coconut"), artwork="Coconut", foil="c3ebf3", lettering="swing", plainPrint=true,
        swatches={"685650","789a83"}, cues={"def5b4","ffddb3"},
        colors={"21271f","343d32","63765d","fff4dd","d6dbca","d3e8ad","f5d6a0"},
        print={"fff9e9","fffcf3","fff9ed"}, description=L("Rounded dark chocolate shells with a snowy coconut center and toasted fibers along the cut edge. The wrapper is sage green.")},
    {id="brownie", name=L("Brownie"), artwork="Brownie", foil="e1ad82", lettering="punch", plainPrint=true, lightWrapperInk=true,
        swatches={"40261e","813c50"}, cues={"ffd2a4","ffb6d0"},
        colors={"261b1b","40272b","78514e","fff2df","e3cbbb","f6c39c","efa5ae"},
        print={"fff9ef","fffcf2","fff8ee"}, description=L("Dark fudge brownie squares with a baked-in cheesecake swirl, a cut crumb edge and a mulberry bakery wrapper.")},
    {id="macadamia", name=L("Macadamia"), artwork="Macadamia", foil="ffc68c", lettering="crest", plainPrint=true,
        swatches={"e5c99e","77abb0"}, cues={"aeeff1","ffe7a8"},
        colors={"222824","33403a","667a68","fff4db","d6deca","f4d8a4","a8ddcf"},
        print={"332419","35241a","292921"}, description=L("Round macadamia pralines with an ivory white-chocolate face and a toasted nut rim. The sea-glass wrapper carries a nut and leaf stamp.")},
    {id="icecream", name=L("Ice Cream Sandwich"), artwork="IceCream", foil="b8eaff", lettering="punch", plainPrint=true,
        swatches={"512f25","7acfea"}, cues={"a5efff","fff0c6"},
        colors={"101e31","243b54","4d7892","fff7e8","b7d8eb","89ddfa","ffad9d"},
        print={"fff8e7","fcfaff","fff3d9"}, description=L("Vanilla ice cream between two cocoa wafers. Press a key to squeeze the filling.")},
}
local roles = {"deep", "surface", "line", "ink", "muted", "accent", "secondary"}
for _, row in ipairs(presets) do
    local p = {name=row.name, id=row.id, artwork=row.artwork, bare=row.bare or row.artwork.."Bare",
        description=row.description, lettering=row.lettering, plainPrint=row.plainPrint or false, white={1,1,1}, hardware={1,1,1}}
    p.foilColor=rgb(row.foil)
    p.paperboard=row.paperboard
    p.chocolateColor, p.wrapperColor = rgb(row.swatches[1]), rgb(row.swatches[2])
    for i, role in ipairs(roles) do p[role] = rgb(row.colors[i]) end
    -- The two bright inks are chosen for each confection's filling and wrapper.
    -- A warning keeps a warm bias and a resource cue a cool bias across flavors.
    p.queueInk,p.procInk=rgb(row.cues[1]),rgb(row.cues[2])
    p.rankInk=mix(rgb("f5f0ff"),p.queueInk,.44)
    p.rankMaxInk=mix(rgb("ffd24e"),p.procInk,.23)
    p.warningInk=mix(rgb("ff9785"),p.procInk,.35)
    p.resourceInk=mix(rgb("8ac6ff"),p.queueInk,.35)
    p.lowTint=mix(rgb("5286ff"),p.queueInk,.24)
    p.farTint=mix(rgb("ff5548"),p.procInk,.24)
    p.unusableTint=mix(p.deep,p.muted,.44)
    p.cooldownSwipe=translucent(mix(p.deep,darkInk,.60),.8)
    p.lockoutSwipe=translucent(mix(p.deep,p.farTint,.52),.86)
    p.castGround=translucent(mix(p.deep,darkInk,.55),.96)
    p.wrapperInk=row.lightWrapperInk and lightInk or darkInk
    p.wrapperShadow=mix(p.wrapperColor,row.lightWrapperInk and darkInk or lightInk,
        row.lightWrapperInk and .57 or .77)
    p.hotkeyInk = rgb("dedede")
    p.hudInk = p.ink
    p.hudMuted = mix(p.muted, p.ink, .50)
    p.hudAccent = p.accent
    p.hudSecondary = p.secondary
    p.keyInk = row.print and rgb(row.print[1]) or p.hudMuted
    p.keyAccent = row.print and rgb(row.print[2]) or p.hudAccent
    p.keySecondary = row.print and rgb(row.print[3]) or p.hudSecondary
    p.bandedKeys=row.bandedKeys
    p.lightKeyInk=row.bandedKeys and rgb("30172a") or p.keyInk
    p.lightKeyAccent=row.bandedKeys and rgb("3a1429") or p.keyAccent
    p.lightKeySecondary=row.bandedKeys and rgb("302020") or p.keySecondary
    p.rail = translucent(mix(p.deep, rgb("09090a"), .36), .92)
    p.plate = translucent(rgb("101012"), .90)
    p.highlight = translucent(p.hudAccent, .2)
    p.matteHardware={}
    p.selected = mix(p.deep, p.accent, .13)
    p.hover = mix(p.surface, p.accent, .12)
    p.primary = p.accent
    p.primaryHover = mix(p.primary, p.white, .18)
    p.onPrimary = rgb("19191c")
    p.panel = mix(p.deep, p.surface, .45)
    p.quiet = mix(p.deep, p.surface, .23)
    p.scrim = translucent(rgb("0a0a0d"), .92)
    p.error = rgb("ffa085")
    p.video = {frame=p.deep, button=p.surface, accent=p.accent, text=p.ink, muted=p.muted, track=p.line}
    ui.themes[p.id] = p
    ui.themeOrder[#ui.themeOrder+1] = p
end
-- Shared by the renderer, loose keycaps and legends. Unlisted controls are cocoa.
local iceCreamBands={THUMB="Vanilla"}
for key in ("1234567890-="):gmatch(".") do iceCreamBands[key]="Strawberry" end
for key in ("QWERTYUIOP[]ASDFGHJKL;'"):gmatch(".") do iceCreamBands[key]="Vanilla" end
for i=1,15 do iceCreamBands["K"..i]=i<=5 and "Strawberry" or "Vanilla" end
function ui.keyBand(id,row)
    if row then
        if row==1 then return "Strawberry" end
        if row==2 or row==3 then return "Vanilla" end
        return nil
    end
    return iceCreamBands[id]
end

local defaultPalette = ui.themes.chocolate
ui.palette = defaultPalette

local randomChoice={id="random",name=L("Random flavor"),description=L("All bars and layers set to Random flavor share one pick. Choose when to reroll in Global > Appearance.")}
local favoriteChoice={id="randomFavorite",name=L("Random favorite"),description=L("All bars and layers set to Random favorite share one of your favorites. Choose when to reroll in Global > Appearance.")}
local favorites={}
local sessionFlavor,sessionFavorite
ui.flavorChoices={randomChoice}
for _,p in ipairs(ui.themeOrder) do ui.flavorChoices[#ui.flavorChoices+1]=p end

local function updateFavorites(saved)
    wipe(favorites)
    for _,p in ipairs(ui.themeOrder) do
        if saved[p.id] then favorites[#favorites+1]=p end
    end
    if #favorites>0 and ui.flavorChoices[2]~=favoriteChoice then
        table.insert(ui.flavorChoices,2,favoriteChoice)
    elseif #favorites==0 and ui.flavorChoices[2]==favoriteChoice then
        table.remove(ui.flavorChoices,2)
    end
end

function H.loadFlavorFavorites(account)
    local saved=type(account.favoriteFlavors)=="table" and account.favoriteFlavors or {}
    for id,value in pairs(saved) do
        if not ui.themes[id] or value~=true then saved[id]=nil end
    end
    account.favoriteFlavors=saved
    updateFavorites(saved)
    if #favorites==0 or account.favoriteOnLoad~=true then account.favoriteOnLoad=nil end
    sessionFlavor,sessionFavorite=nil,nil
    if not account.rerollTriggers.login then
        sessionFlavor=ui.themes[account.lastRandomFlavor]
        if saved[account.lastRandomFavorite] then sessionFavorite=ui.themes[account.lastRandomFavorite] end
    end
end

function ui.isFlavorChoice(id)
    return id==randomChoice.id or (id==favoriteChoice.id and #favorites>0) or ui.themes[id]~=nil
end

-- A manual roll can switch modes. Avoid both the flavor in front of the
-- player and the previous shared pick whenever the pool allows it.
local function draw(pool,lastKey,visible)
    local previous=ui.themes[H.db[lastKey]] or ui.palette
    local choices={}
    for _,p in ipairs(pool) do
        if p~=visible and p~=previous then choices[#choices+1]=p end
    end
    -- A single favorite always wins. With two excluded favorites, the
    -- previous shared pick is the only way to change the visible flavor.
    local pick
    if #pool==1 then pick=pool[1]
    elseif #choices==0 then pick=previous
    else pick=choices[math.random(#choices)] end
    H.db[lastKey]=pick.id
    return pick
end

function ui.flavorPalette(id)
    if id==favoriteChoice.id and #favorites>0 then
        sessionFavorite=sessionFavorite or draw(favorites,"lastRandomFavorite")
        return sessionFavorite
    end
    if id~=randomChoice.id then return ui.themes[id] end
    sessionFlavor=sessionFlavor or draw(ui.themeOrder,"lastRandomFlavor")
    return sessionFlavor
end

function ui.canRerollFavorite() return #favorites>1 end

function ui.rerollTip(choice)
    if choice==randomChoice then return L("Roll a new flavor") end
    if #favorites==1 then return L("Add a second favorite to roll a different one.") end
    return L("Roll a new favorite")
end

function ui.flavorName(id)
    local palette=ui.flavorPalette(id) or ui.palette
    local choice=id==randomChoice.id and randomChoice or id==favoriteChoice.id and favoriteChoice
    if choice then return choice.name.." ("..palette.name..")" end
    return palette.name
end

function H.sharedFlavor()
    return H.db.favoriteOnLoad and favoriteChoice.id or H.db.theme
end

-- Settings use the global palette. Each HUD root and the Controls diagram
-- own their decorative regions so different layers can render simultaneously.
local function themeGroup(palette,wrapped)
    return {palette=palette,wrapped=wrapped,art={},colors={}}
end
local global=themeGroup(defaultPalette,true)
local owners,devices={},{}
local matteIntensity
function ui.setMatteIntensity(strength)
    if strength==matteIntensity then return end
    matteIntensity=strength
    -- The original matte desaturated by .67 and reduced the gloss tint by .16.
    local light=1-(.16/.67)*strength
    for _,p in ipairs(ui.themeOrder) do
        for i=1,3 do
            p.matteHardware[i]=p.hardware[i]*light
        end
    end
end
ui.setMatteIntensity(.67)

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

function ui.paint(region,method,role,custom)
    local group=groupFor(region)
    if not group.colors[method] then group.colors[method]={} end
    -- Explicit button colors stay fixed across flavor changes. Resetting a
    -- color registers the palette role again on the next paint.
    if custom then role=nil end
    group.colors[method][region]=role
    region[method](region,unpack(custom or group.palette[role]))
end

function ui.tintHardware(texture,role)
    ui.paint(texture,"SetVertexColor",role)
end

-- The packager compares both source files before omitting a duplicate.
local distinctSampler={CookiesCream=true,MintChocolate=true,Smores=true}
function ui.bareMold(palette,name)
    if name=="SamplerDown" or (name=="Sampler" and not distinctSampler[palette.artwork])
        or ((palette.artwork=="PeanutCups" or palette.artwork=="Smores" or palette.artwork=="IceCream") and name:match("^TypingKeys%a+Down$")) then
        return palette.artwork
    end
    return palette.bare
end

local function hardwarePath(palette,wrapped,source)
    local prefix=(source.loose or wrapped) and palette.artwork or ui.bareMold(palette,source.name)
    if source.name:match("^TypingKeys") then
        return ui.compactMedia..prefix..source.name..".blp"
    end
    local band=source.loose and palette.bandedKeys and source.band
    local extension=source.name:match("^Sampler") and ".blp" or ""
    return ui.media..prefix..(band or "")..source.name..extension
end

function ui.setHardwareTexture(texture,name,kind,band)
    local group=groupFor(texture)
    local source=group.art[texture] or {}
    source.name,source.loose,source.band=name,kind=="keycaps" or kind=="print",band
    group.art[texture]=source
    texture:SetTexture(hardwarePath(group.palette,group.wrapped,source))
end

local function repaint(group,palette,wrapped)
    local changed=group.palette~=palette
    if not changed and group.wrapped==wrapped then return false end
    group.palette,group.wrapped=palette,wrapped
    for texture,source in pairs(group.art) do
        if changed or not source.loose then
            texture:SetTexture(hardwarePath(palette,wrapped,source))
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
    local art=group.ends
    local bar=art and art.styleBar
    local globalPreview=art and art.previewDefaults
    local devicePreview=art and art.previewDeviceDefaults and art.layoutID
    if devicePreview then bar,layer=nil,nil end
    -- A style sample owns its preview color, even while the live HUD repaints.
    local palette=art and art.previewPalette or globalPreview and ui.palette
        or ui.flavorPalette(H.flavorValue(bar,layer,devicePreview)) or ui.palette
    if not art then return repaint(group,palette,H.db.barArtwork=="wrapped") end
    -- The HUD uses the settings captured when the secure keys were built.
    -- Settings previews can show edits waiting for combat to finish.
    local mode,side
    if art.styles then
        local style=art.styles[layer] or art.styles[0]
        mode,side=style.mode,style.side
    elseif globalPreview then
        mode,side=H.presentation()
    else
        mode,side=H.presentation(art.layoutID,bar,layer)
    end
    local wrapped=mode=="wrapped"
    if art.artworkMode~=mode then
        art.artworkMode=mode
        art.showArtwork=H.hasChocolateArtwork(mode)
        group.endsDirty=true
    end
    local sideChanged=art.side~=side
    art.side=side
    local left=wrapped and side~="right" and not art.joinLeft
    local right=wrapped and side~="left" and not art.joinRight
    local changed=repaint(group,palette,art.layout.family=="tartarus" and wrapped or left)
    if changed or sideChanged or group.endsDirty or art.paintedBiteSide~=H.biteSide(art,palette) or art.wrapped~=wrapped or art.wrappedLeft~=left or art.wrappedRight~=right then
        art.wrapped,art.wrappedLeft,art.wrappedRight=wrapped,left,right
        group.endsDirty=nil
        H.paintBarEnds(art,palette)
    end
    return changed
end

function ui.setBarEnds(deck,art,bar,joinLeft,joinRight)
    local group=groupFor(deck)
    group.endsDirty=group.ends~=art or art.styleBar~=bar or art.joinLeft~=joinLeft or art.joinRight~=joinRight
    group.ends=art
    art.styleBar,art.joinLeft,art.joinRight=bar,joinLeft,joinRight
    repaintDevice(group)
end
function ui.showDeviceLayer(root,layer)
    local group=owners[root]
    group.layer=layer
    repaintDevice(group)
end

-- The player follows the shared session flavor, never a device or preview.
local videoPalette
local function refreshThemes()
    if H.LibChev and H.LibChev.SetVideoSkin and videoPalette~=ui.palette then
        H.LibChev.SetVideoSkin(ui.palette.video)
        videoPalette=ui.palette
    end
    local changed=repaint(global,ui.palette,H.db.barArtwork=="wrapped")
    for _,group in ipairs(devices) do
        changed=repaintDevice(group) or changed
    end
    if H.updateWrapHems then H.updateWrapHems() end
    if H.refreshHUDPeels then H.refreshHUDPeels("style") end
    if changed and H.refreshKeyFonts then H.refreshKeyFonts() end
    if changed and H.refreshRankPanel then H.refreshRankPanel() end
end

function H.selectTheme(id)
    if not ui.isFlavorChoice(id) then id=defaultPalette.id end
    ui.palette=ui.flavorPalette(id)
    -- QuestTogether reads the global theme directly. Give it the actual
    -- flavor while retaining the favorite picker mode across reloads.
    H.db.favoriteOnLoad=id==favoriteChoice.id or nil
    H.db.theme=H.db.favoriteOnLoad and ui.palette.id or id
    refreshThemes()
    if H.flavorRerolls then H.flavorRerolls.sync() end
end

-- Change the two session picks together. The normal theme repaint runs
-- once, preserving all inheritance and the shared peel clock.
function H.rollSessionFlavors(all,marked)
    local changed=false
    if all then
        sessionFlavor=draw(ui.themeOrder,"lastRandomFlavor",sessionFlavor)
        changed=true
    end
    if marked and #favorites>1 then
        sessionFavorite=draw(favorites,"lastRandomFavorite",sessionFavorite)
        changed=true
    end
    if changed then
        H.selectTheme(H.sharedFlavor())
        H.refreshEditor("style")
    end
    return changed
end

function H.toggleFlavorFavorite(id)
    if not ui.themes[id] then return end
    H.resetArrangeTimeout()
    local saved=H.db.favoriteFlavors
    saved[id]=not saved[id] or nil
    updateFavorites(saved)
    if #favorites==0 then
        -- Preserve the look of every explicit choice, including hidden layers.
        H.pinFavoriteFlavors(favoriteChoice.id,id)
        H.db.favoriteOnLoad=nil
        sessionFavorite=nil
        H.refreshEditor("style")
    elseif sessionFavorite and not saved[sessionFavorite.id] then
        sessionFavorite=nil
        H.selectTheme(H.sharedFlavor())
        H.refreshEditor("style")
    end
    if H.flavorRerolls then H.flavorRerolls.sync() end
    return saved[id]==true
end

function H.setFlavor(bar,layer,value,id)
    if value and not ui.isFlavorChoice(value) then return end
    H.resetArrangeTimeout()
    if not (bar or layer or id) then H.selectTheme(value); return end
    H.writeStyle(bar,layer,id,"theme","flavors",value)
    refreshThemes()
    if H.flavorRerolls then H.flavorRerolls.sync() end
end

function H.rerollFlavor(value,bar,layer,id)
    local current=H.flavorValue(bar,layer,id)
    local visible=ui.flavorPalette(current)
    if value==randomChoice.id then
        sessionFlavor=draw(ui.themeOrder,"lastRandomFlavor",visible)
    elseif value==favoriteChoice.id and #favorites>0 then
        sessionFavorite=draw(favorites,"lastRandomFavorite",visible)
    else return end

    H.resetArrangeTimeout()
    -- Rerolling the inherited mode should leave inheritance intact.
    if bar or layer or id then
        if current~=value then H.writeStyle(bar,layer,id,"theme","flavors",value) end
        value=H.sharedFlavor()
    end
    -- Even a local roll can change the shared palette and QuestTogether's
    -- resolved favorite. Repaint all consumers once, including the preview.
    H.selectTheme(value)
    if H.flavorRerolls then H.flavorRerolls.manual() end
    H.refreshEditor("style")
end

function H.selectLayerTheme(layer,id)
    if H.layers[layer] and (id==nil or ui.isFlavorChoice(id)) then H.setFlavor(nil,layer,id) end
end
