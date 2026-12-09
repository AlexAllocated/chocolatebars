-- Optional source-level integration with an exported Blizzard SecureTemplates.lua.
local export=assert(arg[1],"Pass the path to the client's exported SecureTemplates.lua")
local env=dofile("tests/runtime.lua")
local H={}
for _,file in ipairs({"Layouts.lua","Model.lua","Actions.lua"}) do assert(loadfile(file))("HandCaster",H) end
local function lookup(f,prefix,name,suffix)
    if not name then return f.attrs[prefix] end
    for _,key in ipairs({prefix..name..suffix,"*"..name..suffix,prefix..name.."*","*"..name.."*",name}) do
        if f.attrs[key]~=nil then return f.attrs[key] end
    end
end
function GetFrameMetatable() return {__index={GetAttribute=lookup}} end
local keydown,modified=false,nil
function GetCVarBool(name) return name=="ActionButtonUseKeyDown" and keydown end
function IsModifiedClick(name) return name==modified end
function UnitCanAttack() return false end
function UnitCanAssist() return true end
function SpellCanTargetItem() return false end
function SpellCanTargetItemID() return false end
local results={}
function CastSpellByID(id,unit) results[#results+1]={kind="spell",id=id,unit=unit} end
function securecallfunction(fn,...) return fn(...) end
function RunMacro(name) results[#results+1]={kind="macro",id=name} end
function SecureCmdItemParse(name) return name end
C_Item.IsEquippableItem=function() return false end
function SecureCmdUseItem(name) results[#results+1]={kind="item",id=name} end
dofile(export)
H.reindexMacros()
local b=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate")
H.initSecureButton(b)
local cases={{kind="spell",id=42},{kind="spell",id=99},{kind="item",id=77},false,{kind="macro",id="Buff"},false,false,false}
for n,l in ipairs(H.layers) do H.setAction(b,l.prefix,cases[n] or nil) end
local count=0
for _,edge in ipairs({true,false}) do
    keydown=edge
    for n=1,8 do
        env.mods=n-1
        local expected=cases[n]
        for _,route in ipairs({"keyboard","mouse"}) do
            local prior=#results
            for _,down in ipairs({true,false}) do
                SecureActionButton_OnClick(b,"LeftButton",down,route=="keyboard",route=="mouse")
            end
            if expected then
                assert(#results==prior+1)
                assert(results[#results].kind==expected.kind)
                assert(results[#results].id==(expected.kind=="item" and "item:77" or expected.id))
            else assert(#results==prior) end
            count=count+1
        end
    end
end
env.mods=1
for _,case in ipairs({{"SELFCAST","player"},{"FOCUSCAST","focus"}}) do
    modified=case[1]; SecureActionButton_OnClick(b,"LeftButton",false,true)
    assert(results[#results].unit==case[2] and results[#results].id==99); count=count+1
end
modified=nil
for n,l in ipairs(H.layers) do H.setAction(b,l.prefix,cases[2]) end
for n=1,8 do
    env.mods=n-1; SecureActionButton_OnClick(b,"LeftButton",false,false,true)
    assert(results[#results].id==99); count=count+1
end
print(("Passed %d dispatch scenarios through exported secure template (%s)."):format(count,export))
