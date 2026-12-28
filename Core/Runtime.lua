-- Each loaded addon owns its scheduler, including the native timer handle.
local _, H = ...
local definitions = {}
function H.registerFeature(spec)
    definitions[#definitions+1]=spec
end

function H.startRuntime()
    if H.runtime then return end
    local runtime, timer, generation = nil, nil, 0
    local function wake(at)
        generation=generation+1
        if timer then timer:Cancel(); timer=nil end
        if not at then return end
        local current=generation
        local function drain()
            if generation~=current or H.runtime~=runtime then return end
            timer=nil
            runtime:Flush()
        end
        local delay=at-GetTime()
        if delay>0 then timer=C_Timer.NewTimer(delay,drain)
        else C_Timer.After(0,drain) end
    end
    runtime=H.LibChev.NewRuntime({
        now=GetTime, profile=debugprofilestop, budget=2,
        error=function(feature,err)
            H.debug:Append(H.LibChev.Text(err,feature),"RUNTIME")
            geterrorhandler()(err)
        end,
    },definitions,H)
    H.runtime=runtime
    runtime.policy.wake=wake
    wake(runtime:NextDue())
end

function H.stopRuntime()
    local rt=H.runtime
    if rt then rt:Stop(); H.runtime=nil end
end

function H.defer(owner,key,delay,effect)
    if H.runtime then H.runtime.features[owner]:After(key,delay,effect) end
end

function H.signal(owner,topic)
    if H.runtime then H.runtime.features[owner]:Changed(topic) end
end
