local _,H=...
local targets={}
local function target(index)
    if not targets[index] then
        local b = CreateFrame("Button","ChocolateBarsInput"..index,UIParent,"SecureActionButtonTemplate")
        b:SetSize(1,1)
        b:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",0,0)
        b:EnableMouse(false)
        H.initSecureButton(b)
        b:HookScript("OnClick",function(self)
            if self.wheelKey then H.flashWheelKey(self.wheelKey,self.wheelLayer,self.wheelDevice) end
        end)
        targets[index] = b
    end
    return targets[index]
end
function H.rebind(layout,inputs,records,enabled,plan)
    H.bindingOwner = H.bindingOwner or CreateFrame("Frame",nil,UIParent)
    ClearOverrideBindings(H.bindingOwner)
    H.boundCount = 0
    H.clearNativeRoutes()
    H.syncBarReferences()
    if not plan then
        plan=enabled and H.bindingPlan(layout,inputs,records) or {}
        H.prepareNativeSlots(plan,enabled and layout,records)
    end
    if not enabled then return end
    local empty = target(0)
    H.setAction(empty,"*",nil)
    local active = 0
    for index,binding in ipairs(plan) do
        local b = empty
        if binding.move then
            SetOverrideBinding(H.bindingOwner,false,binding.key,binding.move)
        else
            local input=binding.token or inputs[binding.id]
            local wheel=input=="MOUSEWHEELUP" or input=="MOUSEWHEELDOWN" or binding.id=="WU" or binding.id=="WD"
            if binding.action or binding.stances or wheel then
                active = active + 1
                b = target(active)
                b.wheelKey=wheel and binding.id or nil
                b.wheelLayer,b.wheelDevice=binding.layer,binding.device
                b.flyoutAnchor=H.hudAnchor(binding.id,binding.layer,binding.device)
                H.setAction(b,"*",binding.action)
                H.setStanceActions(b,binding.stances)
            end
            SetOverrideBindingClick(H.bindingOwner,false,binding.key,b:GetName(),"LeftButton")
            H.routeKey(index,binding)
        end
        H.boundCount = H.boundCount + 1
    end
end
