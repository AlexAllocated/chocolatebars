local addon,H=...
local lib=H.LibChev

local function buildReport()
    local report=H.debug:Header()
    report:Add("hud.enabled",H.db and H.db.enabled)
    report:Add("hud.ready",H.live~=nil)
    report:Add("hud.layout",H.db and H.db.layout)
    report:Add("hud.flavor",H.db and H.db.theme)
    report:Add("bindings.installed",H.boundCount or 0)
    report:Add("bindings.scope",H.char and H.char.mappingScope)
    report:Add("settings.pending",not not H.pending)
    if H.db and H.db.layout then
        local group=H.viewSettings(H.db.layout)
        report:Add("hud.bars",#group.widgets)
        for n,layer in ipairs(H.layers) do
            local bar=H.barForLayer(group,n)
            report:Add("layer."..(n==1 and "Base" or layer.prefix:sub(1,-2))..".bar",bar and bar.id)
        end
    end
    return report:Text()
end

local function checks()
    local cases=lib.SelfTests()
    cases[#cases+1]={name=H.L("Default Base inheritance"),run=function()
        local base={kind="spell",id=1}
        local record={[1]=base,stances={[2]=false}}
        assert(H.cellAction(record,1,1)==base and H.cellAction(record,1,2)==nil)
    end}
    cases[#cases+1]={name=H.L("Shared keyboard controls"),run=function()
        local full=H.familyLayouts.keyboard
        for _,device in ipairs({H.layouts.left,H.layouts.right}) do
            for _,key in ipairs(device.keys) do assert(full.byID[key.id]) end
        end
    end}
    return cases
end

local restrictionNames={"Combat","Encounter","ChallengeMode","PvPMatch","Map"}
function H.isUIRestricted()
    if InCombatLockdown() then return true end
    local types=Enum and Enum.AddOnRestrictionType
    if types and C_RestrictedActions and C_RestrictedActions.GetAddOnRestrictionState then
        for _,name in ipairs(restrictionNames) do
            if types[name] then
                local ok,state=pcall(C_RestrictedActions.GetAddOnRestrictionState,types[name])
                if not ok or lib.Number(state)~=0 then return true end
            end
        end
    end
    return false
end

H.debug=lib.NewDebugController({
    addonName="ChocolateBars",translate=H.L,
    getVersion=function() return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon,"Version") end,
    getEnvironment=function()
        local version,build,_,interface=GetBuildInfo()
        return {version=version,build=build,interface=interface,locale=GetLocale and GetLocale()}
    end,
    buildReport=buildReport, getTests=checks,
    openDiagnostics=function() return H.openDiagnosticWizard() end,
    testOptions=function() return {schedule=function(callback) H.defer("Diagnostics",callback,0,callback) end} end,
    clock=GetTime,
    limits={maxLines=180,maxChars=18000},
    print=function(text) DEFAULT_CHAT_FRAME:AddMessage(text) end,
    reload=ReloadUI,
    ui={parent=UIParent,createFrame=CreateFrame,restricted=H.isUIRestricted,canMutate=lib.CanMutateOwnedRegion},
})
