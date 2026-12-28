-- This module owns art only. Secure hit targets, cooldowns and bindings never
-- move during the opening sequence.
local _,H=...
local ui=H.ui
local media=ui.media
local function skin(parent,layer,index)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND",nil,index or 0)
    ui.smoothTexture(t)
    return t
end
local function rect(t,parent,x,y,w,h,u)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x*u,-y*u)
    t:SetSize(w*u,h*u)
    t:Show()
end
local function part(v,k,level)
    if not v.sculpture then v.sculpture={} end
    -- Printed trim, box cuffs and logos belong with the torn paper.
    local parent=level and level>=2 and v.paperPlane or v.deck
    local p=v.sculpture[k] or skin(parent,"BACKGROUND",level)
    v.sculpture[k]=p
    return p
end
-- The orthographic Blender projection fixes the tops of the buttons to the
-- secure grid. Draw the *whole* temper, including the visible wall below it.
-- The texture has a transparent margin for light spill and the cast edge.
-- The bottom row projects below its hit boxes. This is where the caps
-- clear the continuous front wall, in deck units for all three keyboards.
H.keyboardWallTop=4.32
-- Zero-based texture rows where the exposed top bevel first becomes solid.
-- The cracker and paperboard use shallower molds than the chocolate bars.
local keyboardTop={default=88,Smores=86,PeanutCups=85}
local projections={
    ansi={"Ansi",11.89,5.605,.47,-.75,top=keyboardTop,cardBottom=497},
    left={"Left",6.89,5.605,.47,-.75,top=keyboardTop,cardBottom=497},
    tartarus={"Tartarus",9.825,5.815,-.03,-.83,top={default=85,Smores=83,PeanutCups=82},cardBottom=500},
    tartarusV2Pro={"TartarusV2Pro",11.805,6.605,-.03,-.79,top={default=75,Smores=73,PeanutCups=73},cardBottom=501},
}
local function projection(d)
    return projections[d.hardware=="SamplerV2Pro" and "tartarusV2Pro" or d.artID]
end
-- Sample the texel center using the same vertical projection as the deck.
local function projectedRow(model,row)
    return model[5]+(row+.5)*model[3]/512
end
function H.moldTop(layout,palette)
    local model=projection(layout)
    return projectedRow(model,model.top[palette.artwork] or model.top.default)
end
function H.paperboardBottom(layout)
    -- Last covered row below the printed stripe, including the folded lip.
    local model=projection(layout)
    return projectedRow(model,model.cardBottom)
end
-- The folded card projects a little past the flat keyboard layout.
-- The header, torn corner and foil all end at that projected edge.
function H.paperboardEdges(layout)
    return layout.seam-.05,layout.width+.04
end
-- Keep the same edge light down the entire stepped silhouette. A single
-- feather across the key faces preserves the bevels and shadows from the cast.
local function edgeLight(t,light)
    if t.intensity==light then return end
    t.intensity=light
    t:SetGradient("HORIZONTAL",CreateColor(light,light,light,0),CreateColor(light,light,light,1))
end
-- Sample just the center groove before the fluted joystick rim begins.
-- The crown and the exposed tablet must use the same strip.
local function samplerGutter(pro) return pro and .105 or .075 end
-- Each keypad gets 64 columns of BreakBacking, with 24 for the bare
-- side and 40 for the sleeve. See refill_ends in jackets.py.
function H.refillEndColumn(d)
    return d.hardware=="SamplerV2Pro" and 192 or 128
end
-- Expanded keyboards and V2 Pro have a spare lower right corner.
-- Regular keyboards keep a strip of chocolate under one departing cuff.
H.biteStart=5.35
function H.biteSide(v,p)
    if not v.showArtwork or p.paperboard or not (v.deviceLive or H.db).bites then return nil end
    local d=v.layout
    if not d.rows and not (d.isRefill and d.hardware=="SamplerV2Pro") then return nil end
    if not v.joinRight and not v.wrappedRight then return "right" end
    if d.rows and not d.extended and not v.joinLeft and not v.wrappedLeft then
        -- A bare pair of ends always favors the right, even across snaps.
        local last=v
        while last.rightBar do last=last.rightBar end
        if last.wrappedRight then return "left" end
    end
    return nil
end
function H.hasBite(v,p)
    return H.biteSide(v,p)~=nil
end

-- One outside end per keyboard group. The bottom left cut is the
-- same with or without the decorative row. The upper right cut moves
-- up with that row so the chocolate still supports the paper tip.
local function keyboardEnd(v,p,side,whole)
    local right=side=="right"
    local index=0
    local function band(file,size,cell,w,h,y,bottom,length,skip)
        index=index+1
        local x=right and v.layout.wrapWidth-length or 0
        local t=part(v,"flank"..index,1)
        t:SetTexture(media..p.artwork..file..".blp")
        t:SetTexCoord((cell+.5)/size,(cell+w-.5)/size,((skip or 0)+.5)/512,(h-.5)/512)
        rect(t,v.deck,x,y,length,bottom-y,v.units)
    end
    local step=4.74/4
    if v.wrapped then
        -- The spare top band of TabletLeft holds the two whole shoulders
        -- and the bitten right shoulder, split into two higher-detail strips.
        local cut=right and not whole
        local count=cut and 2 or 1
        local cell=cut and 256 or right and 128 or 0
        local top=-H.wrapperHeaderHeight
        local height=step-top/count
        for i=1,count do
            band("TabletLeft",512,cell,128,64,top,top+height,right and 2.55 or 2.35)
            cell,top=cell+128,top+height
        end
    end
    if not whole and not (right and v.wrapped) then
        band("Jacket",1024,right and 896 or 768,128,256,v.wrapped and step or 0,4.74,3.4,v.wrapped and 64)
    else
        for i=index+1,4 do
            band("TabletAnsi",1024,(right and 640 or 256)+(i-1)*96,96,64,(i-1)*step,i*step,3.4)
        end
    end
end

-- The exposed left bevel slopes inward beyond the sleeve on the thick
-- keypads. Continue the solid face of the wall to the fold instead. The
-- thinner cracker and paperboard already fit inside the sleeve.
local function wrappedFoot(v,p)
    return v.wrappedLeft and not v.layout.isThumb and not p.paperboard and p.artwork~="Smores"
end
local wallStart,wallInset=.39,.52

local function project(v,p)
    local d,u,root=v.layout,v.units,v.deck
    local side=H.biteSide(v,p)
    -- The exposed expanded corner in BreakBacking is permanently cut.
    -- Use the intact peel pose at rest too when bites are disabled.
    local whole=v.peeling and v.peeling.bite or
        (d.extended and not p.paperboard and not v.joinRight and not v.wrappedRight and not side)
    local bite=side and not whole
    local model=projection(d)
    local name,tw,th,x0,y0=unpack(model)
    local file=media..p.artwork.."Tablet"..name..".blp"
    local index=0
    local function slice(x,y,right,bottom,tx,tx2,ty,ty2,interior,fade)
        if right<=x or bottom<=y then return end
        local t
        if fade then
            t=part(v,"edgeLight",1)
            edgeLight(t,1)
        else
            index=index+1
            t=part(v,index==1 and "base" or "slice"..index,0)
        end
        -- Inner columns use the center of the full casting. No silhouette,
        -- cut side faces or raised end highlights belong inside a snap.
        local width=interior and projections.ansi[2] or tw
        t:SetTexture(interior and media..p.artwork.."TabletAnsi.blp" or file)
        t:SetTexCoord(((tx or x)-x0)/width,((tx2 or right)-x0)/width,((ty or y)-y0)/th,((ty2 or bottom)-y0)/th)
        rect(t,root,x,y,right-x,bottom-y,u)
    end
    local floor=math.min(H.moldHeight(d)+.025,y0+th)
    local flank=d.rows and not d.extended and side
    local left=v.joinLeft or v.wrappedLeft or flank=="left"
    local right=v.joinRight or v.wrappedRight or flank=="right"
    -- All snapped hand keyboards use one continuous section of the wide
    -- mold below the last row. Preserve the cast corners at native scale.
    local function frontWall(seam,edge,across,lead,tail,y)
        local last=H.keyboardMold.rows[#d.rows].last
        local finish=last.x+last.w+.0325
        local a,b=seam-lead,(v.joinRight and across or edge)+tail
        if not left then
            a=seam+1
            slice(x0,y,a,floor,nil,nil,nil,nil,true)
        end
        -- A tray's folded lip ends at the widest row. Use the same
        -- endpoints on every segment so the light runs through the joins.
        local margin=.45
        if p.paperboard then
            edge,finish,margin=d.width,H.keyboardMold.width,.25
        end
        if d.extended and (bite or whole) then
            -- Both poses include the front wall through the foot.
            b=edge-2.10
        elseif not right then
            b=edge-1
            slice(b,y,edge+margin,floor,finish-1,finish+margin,nil,nil,true)
        end
        local lo=seam-(v.wallBefore or 0)
        local hi=edge+(v.wallAfter or 0)
        if p.artwork=="Smores" or p.artwork=="CookiesCream" then
            -- Repeat the middle without stretching chips or perforations.
            -- Sample through clear cream or between cracker scores.
            local cut=p.artwork=="CookiesCream" and 7.44 or 5.73
            local pitch=1.5
            local extra=math.floor(((hi-lo)-(finish-seam))/pitch+.5)
            local scale=(finish-seam-2+extra*pitch)/(hi-lo-2)
            local start=lo+1
            local offset=0
            local function section(last)
                local x,r=math.max(a,start),math.min(b,last)
                local origin=seam+1-offset
                slice(x,y,r,floor,origin+(x-lo-1)*scale,origin+(r-lo-1)*scale,nil,nil,true)
                start=last
            end
            if a<start then slice(a,y,start,floor,seam+a-lo,seam+1,nil,nil,true) end
            if extra<0 then
                -- Two short right-hand bars use less than one full casting.
                section(lo+1+(cut+extra*pitch)/scale)
                offset=extra*pitch
            end
            while extra>0 and start<b do
                section(lo+1+(cut+offset)/scale)
                local count=math.min(3,extra)
                offset=offset+count*pitch
                extra=extra-count
            end
            section(hi-1)
            if b>hi-1 then slice(hi-1,y,b,floor,finish-1,finish+b-hi,nil,nil,true) end
            return
        end
        local function sample(pos)
            local t=math.max(0,math.min(1,(pos-lo-1)/(hi-lo-2)))
            return seam+1+(finish-seam-2)*t
        end
        slice(a,y,b,floor,sample(a),sample(b),nil,nil,true)
    end
    if d.extended then
        -- Repeat the center of the ANSI tablet at native key pitch. The
        -- free end and the interior of a snap have different lighting.
        local shift=d.dockPitch-H.keyboardMold.dockPitch
        local bleed=.55/(u*math.max(.1,root:GetEffectiveScale()))
        local lead,tail=v.joinLeft and bleed or 0,v.joinRight and bleed or 0
        local wall=(v.wallBefore or 0)+(v.wallAfter or 0)>0 and H.keyboardWallTop
        for i,row in ipairs(d.rows) do
            local seam=row.first.x-.0325
            local across=seam+d.dockPitch
            local y=i==1 and (v.wrapped and .58 or 0) or row.first.y-.0325
            local bottom=i==#d.rows and (wall or floor) or row.first.y+.9675
            local stop=row.last.x+row.last.w+.0325
            local finish=right and across+tail or x0+projections.ansi[2]+shift
            local x=seam-lead
            if not left then
                x=seam+2
                slice(x0,y,x,bottom,nil,nil,nil,nil,true)
            end
            local cut=across-4
            while x<cut-.001 do
                local src=seam+2+math.min(0,x-seam)
                local nextX=math.min(cut,x+(seam+7-src))
                slice(x,y,nextX,bottom,src,src+nextX-x,nil,nil,true)
                x=nextX
            end
            local blank=stop<across-.001
            -- Follow the outer bevel a little way onto the last real
            -- key so the sleeve shadow comes from the same casting.
            if blank then stop=stop-.10 end
            local edge=blank and stop or finish
            local offset=shift+(right and 3 or 0)
            slice(x,y,edge,bottom,x-offset,edge-offset,nil,nil,true)
            if blank then
                -- For the peel, both unbitten rows live above the ANSI mold.
                -- The permanent free and joined corners share BreakBacking.
                local t=part(v,"corner"..i,0)
                if (bite or whole) and i==#d.rows then bottom=floor end
                local function uv(at) return math.min(127.5/1024,(at-shift-9.76)*.125/2.6) end
                if whole then
                    local x=(i-3)*.125
                    t:SetTexture(media..p.artwork.."TabletAnsi.blp")
                    t:SetTexCoord(x+uv(stop),x+uv(finish),.5/512,63.5/512)
                else
                    local origin=right and .75 or .5
                    t:SetTexture(media..p.artwork.."BreakBacking.blp")
                    t:SetTexCoord(uv(stop),uv(finish),origin+(y-2.055)*.25/2.8,origin+(bottom-2.055)*.25/2.8)
                end
                rect(t,root,stop,y,finish-stop,bottom-y,u)
            end
            if i==#d.rows and wall then frontWall(seam,across,across,lead,tail,wall) end
        end
    elseif d.rows then
        if flank then keyboardEnd(v,p,flank,whole) end
        if not left and not right then
            slice(x0,0,x0+tw,floor)
        else
            local bleed=.55/(u*math.max(.1,root:GetEffectiveScale()))
            local wall=((v.wallBefore or 0)+(v.wallAfter or 0)>0 or flank) and H.keyboardWallTop
            local endOfBlend
            if not right then
                -- Keep the full casting from just inside the shortest row to
                -- the outer wall. Crossfade only where both molds are solid.
                local a,b=x0,x0+tw
                for _,row in ipairs(d.rows) do
                    a=math.max(a,row.first.x+.22)
                    b=math.min(b,row.last.x+row.last.w-.22)
                end
                endOfBlend=b
                local x=math.max(a,b-3.25)
                local y=v.wrapped and .58 or 0
                slice(x,y,b,wall or floor,nil,nil,nil,nil,false,true)
                slice(b,y,x0+tw,wall or floor)
            end
            for i,row in ipairs(d.rows) do
                local seam=row.first.x-.0325
                local across=seam+d.dockPitch
                local y=i==1 and (v.wrapped and .58 or 0) or row.first.y-.0325
                -- The retained chocolate uses the same continuous bottom
                -- lighting as a snapped group, including on a single bar.
                local bottom=i==#d.rows and (wall or floor) or row.first.y+.9675
                local edge=row.last.x+row.last.w+.0325
                local x,r=seam,across
                -- Keep the device-specific stagger at the exposed ends.
                if not left then
                    -- Keep the continuous paper and its baked shadows from
                    -- the free edge through the last molded cup on this row.
                    x=p.paperboard and edge or seam+1
                    local over=v.joinRight and x>=across-.001 and bleed or 0
                    slice(x0,y,x+over,bottom)
                end
                if v.wrappedRight or flank=="right" then
                    r=edge
                elseif not right then
                    r=endOfBlend
                end
                -- Include a half physical pixel on internal joints. Both piles
                -- sample the same gutter here, even at fractional UI scales.
                local lead=left and v.joinLeft and bleed or 0
                local tail=right and v.joinRight and bleed or 0
                if i==#d.rows and wall then frontWall(seam,edge,across,lead,tail,wall) end
                while x<r-.001 do
                    local length=math.min(5,r-x)
                    local mid=seam+3
                    local over=x+length>=r-.001 and tail or 0
                    slice(x-lead,y,x+length+over,bottom,mid-lead,mid+length+over,nil,nil,true)
                    x=x+length;lead=0
                end
            end
        end
    else
        local offset=d.atlasOffset or 0
        local split=d.atlasCut or d.width
        local skip=d.atlasSkip or 0
        local bleed=.55/(u*math.max(.1,root:GetEffectiveScale()))
        local x=v.joinLeft and -bleed or (offset==0 and x0 or 0)
        -- A wrapped refill continues into the adjoining sleeve. Leave the
        -- free-standing cast edge out of the composition in this case.
        if v.wrappedLeft and not d.isThumb then x=H.samplerLeftJoin-.01 end
        local r=d.width+(v.joinRight and bleed or not right and d.isThumb and .45 or 0)
        -- An attached thumb and the wheel-free keypad use the same camera
        -- projection. Skip just the wheel strip, leaving the thumb stationary.
        -- The front wall starts below the toe of the sloped key on Pro.
        local pro=d.hardware=="SamplerV2Pro"
        local last=pro and d.height+.10 or d.height-.09
        local joint=d.width+skip
        -- The full tablet has the thumb groove here. At a free finger
        -- end replace it with the actual bevel, or with the extension
        -- under the side paper supplied by samplerCuffs.
        if d.isRefill and not v.joinRight then
            r=d.width-H.samplerInset[2]
            if not v.wrappedRight then
                local left=H.refillEndColumn(d)
                local function wall(id,top,bottom,y0,y1)
                    local t=part(v,id,0)
                    t:SetTexture(media..p.artwork.."BreakBacking.blp")
                    t:SetTexCoord((left+.5)/1024,(left+23.5)/1024,y0/512,y1/512)
                    rect(t,root,r,top,d.width+H.refillOverhang-r,bottom-top,u)
                end
                local top=v.wrapped and .50 or 0
                if v.wrapped then wall("refillShoulder",-H.wrapperHeaderHeight,top,256.5,307.5) end
                local stop=bite and 4.125 or floor
                wall("refillWall",top,stop,308.5+203*top/floor,308.5+203*stop/floor)
                if bite then
                    -- Both bands include the projected side and front faces.
                    -- The rest of the mold must stop at the cut, even in a snap.
                    local h=(floor-stop)/2
                    -- Keep the entire sloped key on its original texture.
                    local gap=6-H.biteStart
                    local width=d.width+H.refillOverhang-H.biteStart
                    for j=0,1 do
                        local t=part(v,"bite"..j,0)
                        local trim=j==0 and gap or 0
                        t:SetTexture(file)
                        t:SetTexCoord((144*j+.5+143*trim/width)/1024,(144*j+143.5)/1024,.5/512,55.5/512)
                        rect(t,root,H.biteStart+trim,stop+j*h,width-trim,h,u)
                    end
                    local y=v.wrapped and .58 or 0
                    slice(H.biteStart,y,6,stop+h)
                    slice(6,y,r,stop)
                    r=H.biteStart
                end
            end
        end
        if p.paperboard then last=H.paperboardBottom(d)-.20 end
        local function face(a,y,b,h)
            if y==0 and v.wrapped then y=.58 end
            if a<split then
                local cut=math.min(split,b)
                slice(a,y,cut,h,offset+a,offset+cut)
            end
            if b>split then
                local start=math.max(a,split)
                slice(start,y,b,h,offset+start+skip,offset+b+skip)
            end
        end
        if v.joinLeft and offset==0 then
            -- Complete the actual molded gutter before the first cap.
            -- The exposed left bevel would otherwise repeat at every join.
            -- Stop short of the joystick rim and thumb keys, then use the
            -- narrow strip between the first key and the outside bevel.
            local gutter=samplerGutter(pro)
            local top=v.wrapped and .58 or 0
            slice(x,top,gutter,last,joint+x,joint+gutter)
            slice(gutter,top,.19,last,.16,.19)
            face(.19,0,r,last)
        else
            face(x,0,r,last)
        end
        -- Only change the front wall below the last key. Keep the same
        -- vertical sampling for layered flavors and the original bottom edge.
        if wrappedFoot(v,p) then
            slice(x,last,wallInset,floor,wallStart,wallInset)
            x=wallInset
        end
        -- One projection across the entire group, including the thumb.
        -- Restarting the cast at every refill puts a shaded left corner
        -- directly against a bright middle. Keep the two outside bevels
        -- at native scale, and give both sides of a join the same UV.
        if not (v.joinLeft or v.joinRight) then
            face(x,last,r,floor)
            return
        end
        if p.artwork=="Smores" or p.artwork=="CookiesCream" then
            -- Crumbs, chips and score marks continue over the lip. Keep
            -- the native casting intact except for the cut at the join.
            if v.joinLeft and offset==0 then
                local edge=p.artwork=="Smores" and (pro and .22 or .77) or (pro and .58 or .50)
                slice(x,last,edge,floor,joint+x,joint+edge)
                x=edge
            end
            face(x,last,r,floor)
            return
        end
        local before,after=v.wallBefore or 0,v.wallAfter or 0
        local span=before+d.width+after
        local source=v.wallThumb and d.atlasWidth or joint
        local a,b=x,r
        local inset=wallInset
        if not v.joinLeft then
            a=inset
            slice(x,last,a,floor)
        end
        if bite then
            b=r
        elseif not v.joinRight then
            b=d.width-inset
            slice(b,last,r,floor,source-inset,source+r-d.width)
        end
        local scale=(source-2*inset)/(span-2*inset)
        local function sample(x) return inset+(before+x-inset)*scale end
        slice(a,last,b,floor,sample(a),sample(b))
    end
end


-- Match the crimp and title band on both the resting bar and the pieces
-- of packaging that fly off when the selected finish has no wrapper.
function H.printEdges(v,p,frame,tabletTop)
    local d,u=v.layout,v.units
    local sampler=d.family=="tartarus"
    local function decoration(name,anchor,x,y,w,h,path,mirror,level)
        local t
        if frame then
            if not v[name] then
                v[name]=skin(frame,"BACKGROUND",level or 2)
                v.textures[#v.textures+1]=v[name]
            end
            t=v[name]
        else
            t=part(v,name,level or 2)
        end
        t:SetTexture(media..path..".blp")
        if name=="filigree" then t:SetVertexColor(unpack(p.foilColor)) end
        t:SetTexCoord(mirror and 1 or 0,mirror and 0 or 1,0,1)
        rect(t,anchor,x,y,w,h,u)
        return t
    end
    local function printTrim()
        local x=sampler and -H.samplerCuff or .021
        local edge=sampler and d.width+H.samplerCuff or d.wrapWidth-.021
        local top=-H.wrapperHeaderHeight
        if v.wrappedLeft then
            local anchor=v.leftAnchor or v.deck
            decoration("crimpLeft",anchor,x-.108,top,.48,H.moldHeight(d)-top,p.artwork.."GiltEnd",false,3)
            if frame and sampler and wrappedFoot(v,p) then
                -- The underlying tablet already has its exposed bevel during
                -- a peel. Take this short return away with the temporary cuff.
                local name,w,h,x0,y0=unpack(projection(d))
                local a,b=H.samplerLeftJoin-.01,H.moldHeight(d)
                local t=decoration("cuffFoot",anchor,a,b-.24,wallStart-a,.24,p.artwork.."Tablet"..name,false,0)
                t:SetTexCoord((wallStart-x0)/w,(wallInset-x0)/w,(b-.24-y0)/h,(b-y0)/h)
            end
        end
        if v.wrappedRight then
            decoration("crimpRight",v.rightAnchor or v.deck,edge-.372,top,.48,H.moldHeight(d)-top,p.artwork.."GiltEnd",true,3)
        end
        local left=v.wrappedLeft and x+.08 or (d.seam or 0)
        local right=v.wrappedRight and edge-.08 or (d.seam or 0)+d.dockPitch
        if v.tornLeft then left=left+1 end
        if v.tornRight then right=right-1 end
        if v.breakEnd=="right" then left=d.dockPitch+(d.seam or 0)
        elseif v.breakEnd=="left" then right=d.seam or 0 end
        if right-left>.25 then
            decoration("filigree",v.deck,left,top+.024,right-left,.543,"GiltBand")
        end
    end
    if v.breakEnd then printTrim();return end
    -- The upper shoulder and the first row share a Blender mold and
    -- camera. Only the paper above it is cut, so the pitched corners
    -- and the chocolate side wall survive a tear on either end.
    local model=projection(d)
    local pro=d.hardware=="SamplerV2Pro"
    local row=sampler and (pro and 2 or 1) or 0
    local width=sampler and model[2] or projections.ansi[2]
    local x0=model[4]
    -- A bare tablet has transparent padding above its bevel. Keep the
    -- departing crown over two solid texture rows until it breaks away.
    -- Flat backings start at zero and permanent crowns include the first row.
    local bottom=frame and .12 or 1.1675
    if tabletTop then bottom=tabletTop+2*model[3]/512 end
    local fraction=(bottom+.9)/2.0675
    local function shoulder(name,x,source,w,sourceWidth)
        if w<=0 then return end
        local t=decoration(name,v.deck,x,-.90,w,bottom+.90,p.artwork.."TabletCrown",false,0)
        local tx=(source-x0)/width
        t:SetTexCoord(math.max(0,tx),math.min(1,tx+(sourceWidth or w)/width),(168*row+.5)/512,(168*row+.5+167*fraction)/512)
    end
    if sampler then
        local offset,skip=d.atlasOffset or 0,d.atlasSkip or 0
        local split=d.atlasCut or d.width
        local outside=d.isThumb or d.atlasWidth and d.width+skip>=d.atlasWidth-.01
        local x=v.tornLeft and offset==0 and x0 or 0
        local r=d.width+(v.tornRight and outside and .45 or 0)
        if d.isRefill and not v.joinRight then r=d.width-H.samplerInset[2] end
        local first=d.isThumb and "thumbFill" or "keypadFill"
        if offset==0 and v.joinLeft then
            local gutter=samplerGutter(pro)
            local joint=d.width+skip-(v.smoothRight and d.thumbBar.width or 0)
            shoulder("joinedShoulder",0,joint,gutter)
            shoulder("joinFace",gutter,.16,.19-gutter,.03)
            x=.19
        elseif offset==0 and v.wrappedLeft then
            x=.21
        end
        if v.smoothRight then
            local fingers=r-d.thumbBar.width
            shoulder(first,x,x,fingers-x)
            shoulder("thumbFill",fingers,fingers,d.thumbBar.width)
        elseif split<r and skip>0 then
            shoulder(first,x,offset+x,split-x)
            shoulder("wheelCut",split,offset+split+skip,r-split)
        else
            shoulder(first,x,offset+x,r-x)
        end
    else
        local a,b=d.seam,d.seam+d.dockPitch
        -- A retained end includes its own corner and cast shadows.
        -- Only repeat the interior behind it, without a second bevel.
        local side=not frame and not d.extended and H.biteSide(v,p)
        if side=="left" then
            a=a+1
        elseif v.tornLeft then
            shoulder("leftCorner",x0,x0,a+1-x0)
            a=a+1
        end
        if v.tornRight and side~="right" then
            -- Continue the falloff across the crown and first playable row.
            local cols=math.min(4,math.floor(b-a))
            b=b-cols
            local full=H.keyboardMold
            local corner=full.seam+full.dockPitch
            if p.paperboard and not v.joinRight then
                -- Extend only the unprinted card beside the outside cup.
                -- The left hand needs more of it than the full keyboard.
                local start,source=b+cols+.12,corner+.12
                shoulder("rightCorner",b,corner-cols,cols+.12)
                local _,right=H.paperboardEdges(d)
                local _,sourceRight=H.paperboardEdges(full)
                shoulder("trayCorner",start,source,right-start,sourceRight-source)
            else
                shoulder("rightCorner",b,corner-cols,cols+.43)
            end
        end
        local bleed=.55/(u*math.max(.1,v.deck:GetEffectiveScale()))
        for x=0,b-a-.001,5 do
            local lead=x==0 and v.joinLeft and bleed or 0
            local tail=x+5>=b-a-.001 and v.joinRight and bleed or 0
            shoulder("rowFill"..x,a+x-lead,d.seam+3-lead,math.min(5,b-a-x)+lead+tail)
        end
    end
    printTrim()
end

-- The curved liner cutout reaches 21% into the cuff. Return enough board
-- past the tray edge to overlap it even at small scales and on the corners.
local cuffReturn=.32
-- The mouse side panel is printed on a 141 by 606 plate. The two rules
-- are at 13 and 109, with the opening in the center flourish at 219..385.
-- Keep the logo on that panel even while the cardboard turns away.
local function boxMark(t,deck,east,x,y,w,h,u)
    local size=(H.samplerCuff+cuffReturn)*84/141
    local width=w*84/141
    local center=x+w*(east and 80 or 61)/141
    rect(t,deck,center-width/2,y+h*302/606-size/2,width,size,u)
end
local function backing(t,p)
    local r,g,b=unpack(p.wrapperColor)
    t:SetColorTexture(r*.56,g*.56,b*.56)
end
function H.paintConfection(v,p)
    local d,u,root=v.layout,v.units,v.deck
    if v.sculpture then for _,t in pairs(v.sculpture) do t:Hide() end end
    if not d.mouse and v.carton then H.stopCarton(v) end
    if not v.showArtwork then return end
    if not d.mouse then
        project(v,p)
        if v.wrapped then H.printEdges(v,p) end
        return
    end
    if v.wrapped then
        local tray=part(v,"liner",-3)
        tray:SetTexture(media.."MouseTray.blp")
        tray:SetVertexColor(unpack(p.foilColor))
        rect(tray,root,0,-.14,d.width,5.12,u)
        local b=part(v,"carton",-5)
        backing(b,p)
        local start=v.wrappedLeft and -.22 or 0
        local finish=d.width+(v.wrappedRight and .22 or 0)
        rect(b,root,start,-.22,finish-start,d.height+.55,u)
        for i=1,2 do
            local right=i==2
            if (right and v.wrappedRight) or (not right and v.wrappedLeft) then
                local endcap=part(v,i,2)
                endcap:SetTexture(media..p.artwork.."Cuff.blp")
                endcap:SetTexCoord(right and 1 or 0,right and 0 or 1,0,1)
                local x=right and d.width-cuffReturn or -H.samplerCuff
                local width,height=H.samplerCuff+cuffReturn,d.height+H.wrapperHeaderHeight+.34
                rect(endcap,root,x,-H.wrapperHeaderHeight,width,height,u)
                local mark=part(v,"logo"..i,3)
                mark:SetTexture(media..H.brandStamp(p.artwork))
                boxMark(mark,root,right,x,-H.wrapperHeaderHeight,width,height,u)
            end
        end
    end
    if d.extras then
        local c=p.chocolateColor
        local wafer=part(v,"wafer",-2)
        wafer:SetTexture(media.."TabletWall.blp")
        wafer:SetVertexColor(c[1],c[2],c[3])
        rect(wafer,root,1.80,4.88,6,1.32,u)
    end
    local mouse=part(v,"mouse",-1)
    mouse:SetTexture(media..p.artwork.."Mouse"..d.mouse..".blp")
    mouse:SetTexCoord(d.mirror and 1 or 0,d.mirror and 0 or 1,0,1)
    rect(mouse,root,0,0,d.width,4.8,u)
end
-- Use the same lighting on the stationary casting and the pieces on either
-- side of a traveling matte edge. Preserve the falloff across a split bevel.
local function tintPart(v,id,t,strength,x0,x1)
    if not id then
        local p=ui.paletteFor(v.deck)
        t:SetVertexColor(unpack(strength>0 and p.matteHardware or p.hardware))
        if t.SetDesaturation then t:SetDesaturation(strength)
        else t:SetDesaturated(strength>=.5) end
        return
    end
    local light=1-strength*.34
    if id=="edgeLight" then
        if x0 then
            t:SetGradient("HORIZONTAL",CreateColor(light,light,light,x0),CreateColor(light,light,light,x1))
        else edgeLight(t,light) end
    elseif id=="liner" or id=="filigree" then
        local color=ui.paletteFor(v.deck).foilColor
        t:SetVertexColor(color[1]*light,color[2]*light,color[3]*light)
    elseif id=="wafer" then
        t:SetVertexColor(unpack(ui.paletteFor(v.deck).chocolateColor))
    else t:SetVertexColor(light,light,light) end
    if t.SetDesaturation then t:SetDesaturation(strength) end
end
function H.sculptureAlpha(v,alpha)
    if not v.sculpture then return end
    for id,t in pairs(v.sculpture) do
        t:SetAlpha(alpha)
        tintPart(v,id,t,v.matteStrength or 0)
    end
end

-- A molded tablet can contain an entire keyboard in a single texture.
-- Crop the original UVs at the moving contour, including mirrored art.
-- Reuse the same background regions on subsequent frames and slides.
local function segment(v,t,id,x,y,w,h,x0,y0,x1,y1,matte)
    if x1<=x0 or y1<=y0 then return end
    -- A moving matte split must stay on the same side of the light as
    -- the original surface, even when the title text is hidden.
    local parent=t:GetParent()
    local pool=parent==v.paperPlane and v.paperPieces or v.mattePieces
    local n=pool.used+1
    pool.used=n
    local layer,level=t:GetDrawLayer()
    local piece=pool[n]
    if not piece then
        piece=skin(parent,layer,level)
        pool[n]=piece
    else piece:SetDrawLayer(layer,level) end
    -- Keep the tear fixed to the full cuff when a matte edge splits it.
    -- A pooled piece may belong to a different surface on the next frame.
    if piece.cuffMask~=t.cuffMask then
        if piece.cuffMask then piece:RemoveMaskTexture(piece.cuffMask) end
        piece.cuffMask=t.cuffMask
        if piece.cuffMask then piece:AddMaskTexture(piece.cuffMask) end
    end
    if id=="carton" then
        backing(piece,ui.paletteFor(v.deck))
        piece.source=nil
    else
        local l,top,_,bottom,r=t:GetTexCoord()
        local source=t:GetTexture()
        if piece.source~=source then
            piece:SetTexture(source)
            piece.source=source
        end
        piece:SetTexCoord(l+(r-l)*x0,l+(r-l)*x1,top+(bottom-top)*y0,top+(bottom-top)*y1)
    end
    tintPart(v,id,piece,matte and H.live.matteIntensity or 0,x0,x1)
    piece:SetAlpha(1)
    rect(piece,v.deck,x+x0*w,y+y0*h,(x1-x0)*w,(y1-y0)*h,1)
end

local function splitSurface(v,t,id,bands,offset)
    if not t:IsShown() then return end
    local _,_,_,x,y=t:GetPoint(1)
    if not x then return end
    local w,h=t:GetWidth(),t:GetHeight()
    if w<=0 or h<=0 then return end
    y=-y
    local right=offset>0
    local y0=0
    for i=1,#bands,4 do
        -- The top row owns the wrapper and the bottom row owns the wall.
        local y1=i+3==#bands and 1 or math.min(1,(bands[i+3]*v.units-y)/h)
        if y1>y0 then
            local edge=bands[right and i or i+1]+offset
            local fraction=math.max(0,math.min(1,(edge*v.units-x)/w))
            -- Already sliced by the mold and entirely on one side of the
            -- edge? Keep the original region, including its layer ordering.
            if y0==0 and y1==1 and (fraction==0 or fraction==1) then
                local matte=(fraction==1)==right
                tintPart(v,id,t,matte and H.live.matteIntensity or 0)
                t:SetAlpha(1)
                return
            end
            t:SetAlpha(0)
            segment(v,t,id,x,y,w,h,0,y0,fraction,y1,right)
            segment(v,t,id,x,y,w,h,fraction,y0,1,y1,not right)
            if y1==1 then break end
            y0=y1
        end
    end
end

function H.slideMatteArt(v,regions,bands,offset)
    local pool=v.mattePieces or {}
    v.mattePieces=pool
    local paper=v.paperPieces or {}
    v.paperPieces=paper
    local previous,previousPaper=pool.used or 0,paper.used or 0
    pool.used,paper.used=0,0
    if v.sculpture then
        for id,t in pairs(v.sculpture) do splitSurface(v,t,id,bands,offset) end
    end
    for _,name in ipairs(regions) do splitSurface(v,v[name],nil,bands,offset) end
    for i=pool.used+1,previous do pool[i]:Hide() end
    for i=paper.used+1,previousPaper do paper[i]:Hide() end
end

local function clearParts(pool)
    if not pool then return end
    for i=1,pool.used do pool[i]:Hide() end
    pool.used=0
end
function H.clearMatteArt(v)
    clearParts(v.mattePieces)
    clearParts(v.paperPieces)
end

-- Snapped boxes share one clock and lift together. UVs cut away the interior
-- walls so each piece of the lid can be printed with its own flavor.
local driver=CreateFrame("Frame",nil,UIParent)
local active={}
-- Only the pieces that will leave the screen need temporary textures. Keep
-- the liner and the casting behind the actual keys, even through the window.
local function createCarton(v)
    local frame=CreateFrame("Frame",nil,v.deck)
    frame:EnableMouse(false)
    local c={frame=frame,loose={},sides={}}
    local function loose(level)
        local t=skin(v.deck,"BACKGROUND",level)
        c.loose[#c.loose+1]=t
        return t
    end
    c.board=loose(-5)
    c.foil=loose(-3)
    c.foil:SetTexture(media.."MouseTray.blp")
    c.preview=loose(-1)
    c.rail=loose(2)
    for i=1,2 do
        local side={cuff=loose(3),logo=loose(4),corner=loose(2),wing=loose(1),
            flap=skin(frame,"BACKGROUND"),tip=skin(frame,"BACKGROUND",1),
            trim=skin(frame,"BACKGROUND",2)}
        side.trim:SetTexture(media.."GiltBand.blp")
        c.sides[i]=side
    end
    c.tab=skin(frame,"BACKGROUND",3)
    c.cover=skin(frame,"ARTWORK")
    c.inside=skin(frame,"ARTWORK",1)
    c.lip=skin(frame,"ARTWORK",2)
    c.seal=skin(frame,"OVERLAY")
    c.name=frame:CreateFontString(nil,"OVERLAY","GameFontNormal")
    c.name:SetTextColor(1,.889,.60)
    c.name:SetWordWrap(false)
    return c
end
local fracture
local function stop(v)
    if active[v] then
        active[v]=nil
        H.holdOpeningTitle(v,v.carton,false)
        v.carton.frame:Hide()
        for _,t in ipairs(v.carton.loose) do t:Hide() end
    end
end
H.stopCarton=stop
function H.closeCartons()
    for v in pairs(active) do stop(v) end
    H.stopBarSound("unbox")
    if fracture then H.stopBarSound("fracture",fracture); fracture=nil end
    driver:SetScript("OnUpdate",nil)
end
function H.hasCartons()
    for v in pairs(active) do if not v.isSettingsPreview then return true end end
    return false
end
local function ease(t)
    t=math.max(0,math.min(1,t))
    return t*t*(3-2*t)
end
-- The opaque caption rail runs from 692 to 789 on the 816px lid.
-- Register the seal and caption together throughout the hinge rotation.
local sealSize,captionY=.78,.906
local function assemble(v,c,p)
    local d=v.layout
    -- Minimal layouts trim the negative space around the controls. Register
    -- the temporary casting against a real button, including mirrored plates.
    local mold=H.layouts[d.bank]
    if d.mirror then mold=mold.reverse end
    local ox,oy=d.keys[1].x-mold.keys[1].x,d.keys[1].y-mold.keys[1].y
    local a,b=v.joinLeft and 0 or ox,v.joinRight and d.width or ox+9.6
    local left,right=v.joinLeft and 0 or 1.26,v.joinRight and 0 or 1.26
    c.x,c.w=a-left,b-a+left+right
    c.top=oy-1.83
    c.baseY=d.extras and d.height or oy+4.8
    c.height=c.baseY+1.44-c.top
    c.a,c.b,c.oy=a,b,oy
    c.remove=not v.wrapped
    c.shed=not v.showArtwork
    c.breaks=c.remove
    local rail=media..p.artwork.."BoxRail.blp"
    local stamp=media..H.brandStamp(p.artwork)
    backing(c.board,p)
    c.board:SetShown(c.remove)
    c.rail:SetTexture(rail)
    c.rail:SetShown(c.remove)
    c.foil:SetVertexColor(unpack(p.foilColor))
    c.foil:SetShown(c.remove)
    local u1,u2=(a-ox)/9.6,(b-ox)/9.6
    c.foil:SetTexCoord(u1,u2,0,1)
    c.preview:SetShown(c.shed)
    if c.shed then
        c.preview:SetTexture(media..p.artwork.."Mouse"..d.mouse..".blp")
        c.preview:SetTexCoord(d.mirror and 1-u1 or u1,d.mirror and 1-u2 or u2,0,1)
    end
    c.cover:SetTexture(media..p.artwork.."Box.blp")
    c.cover:SetTexCoord((1.26-left)/12.12,1-(1.26-right)/12.12,0,1)
    c.tab:SetTexture(stamp)
    c.seal:SetTexture(stamp)
    c.inside:SetTexture(rail)
    c.inside:SetVertexColor(.68,.62,.58)
    c.lip:SetColorTexture(unpack(p.foilColor))
    for i,side in ipairs(c.sides) do
        local east=i==2
        side.release=east and right>0 and not v.wrappedRight or not east and left>0 and not v.wrappedLeft
        side.cuff:SetShown(side.release)
        side.logo:SetShown(side.release)
        side.corner:SetShown(side.release)
        side.wing:SetShown(side.release and c.remove)
        if side.release then
            c.breaks=true
            side.cuff:SetTexture(media..p.artwork.."Cuff.blp")
            side.cuff:SetTexCoord(east and 1 or 0,east and 0 or 1,0,1)
            side.logo:SetTexture(stamp)
            local sheet=media..p.artwork.."Jacket.blp"
            local cut=east and 768 or 512
            local offcut=east and 832 or 640
            side.wing:SetTexture(sheet)
            side.wing:SetTexCoord((cut+.5)/1024,(cut+255.5)/1024,256.5/512,383.5/512)
            side.corner:SetTexture(sheet)
            side.corner:SetTexCoord((offcut+.5)/1024,(offcut+191.5)/1024,384.5/512,511.5/512)
        end
        side.flap:SetTexture(rail)
        side.tip:SetTexture(media..p.artwork.."Jacket.blp")
        -- Opposing torn ends meet beneath the thumb seal.
        if east then side.tip:SetTexCoord(832.5/1024,1023.5/1024,384.5/512,511.5/512)
        else side.tip:SetTexCoord(768.5/1024,1023.5/1024,256.5/512,383.5/512) end
        side.trim:SetVertexColor(unpack(p.foilColor))
    end
    local frame,u=c.frame,v.units
    frame:SetFrameLevel(v.deck:GetFrameLevel()+14)
    frame:SetPoint("TOPLEFT",v.deck,"TOPLEFT",c.x*u,-c.top*u)
    frame:SetSize(c.w*u,c.height*u)
    c.cover:SetPoint("TOPLEFT",frame,"TOPLEFT",0,0)
    c.cover:SetWidth(c.w*u)
    c.inside:SetPoint("BOTTOMLEFT",frame,"TOPLEFT",0,0)
    c.inside:SetWidth(c.w*u)
    c.lip:SetWidth(c.w*u)
    c.name:SetShown(c.w>=5)
    c.name:SetText(p.name)
    c.sealX=left+.92
    local margin=c.sealX+sealSize+.14
    local space=math.max(.5,c.w-margin-right-.92)
    local width=math.min(space,math.max(4,c.w-2*margin))
    c.captionX=math.max(0,margin-(c.w-width)/2)
    c.name:SetWidth(width*u)
    c.name:SetFont(STANDARD_TEXT_FONT,math.max(8,u*.38),"OUTLINE")
    c.seal:SetWidth(sealSize*u)
    c.seal:SetShown(c.w>=5)
end
-- Fold the front of the carton down from the tray. The tabs pull in
-- opposing directions before the side walls spring free of the liner.
local function release(v,c,t)
    local u,f,deck=v.units,c.frame,v.deck
    local unlatch=ease((t-1.48)/.38)
    local split=ease((t-1.82)/.62)
    local fade=1-ease((t-2.02)/.42)
    local y=c.baseY-c.top+.06+.17*unlatch+.89*split*split
    local h=.94+.14*unlatch-.51*split
    local middle=c.a-c.x+(c.b-c.a)*.5
    local half=(c.b-c.a)*.5
    local tip=math.min(half*.39,.67)
    for i,side in ipairs(c.sides) do
        local east=i==2
        local dir=east and 1 or -1
        local x=middle+(east and tip*.5 or -half)+dir*(.055*unlatch+1.49*split)
        local w=half-tip*.5
        local dy=y+(east and .16*split or 0)
        local light=.78+.22*unlatch-.30*split
        rect(side.flap,f,x,dy,w,h,u)
        rect(side.tip,f,east and x-tip+.011 or x+w-.011,dy,tip,h,u)
        rect(side.trim,f,x,dy+h*.21,w,h*.58,u)
        side.flap:SetVertexColor(light,light,light)
        side.tip:SetVertexColor(light,light,light)
        side.flap:SetAlpha(fade)
        side.tip:SetAlpha(fade)
        side.trim:SetAlpha(fade)
        if side.release then
            local spring=ease((t-1.97)/.19)
            local exit=ease((t-2.1)/.57)
            local alpha=1-ease((t-2.2)/.47)
            local dx=dir*(.25*spring+1.46*exit)
            local top=c.oy-H.wrapperHeaderHeight-.15*spring+.61*exit*exit
            local span=H.samplerCuff*(1-.40*exit)
            local edge=(east and c.b or c.a)+dx
            local start=east and edge-cuffReturn or edge-span
            local width,height=span+cuffReturn,c.baseY-c.oy+H.wrapperHeaderHeight+.34
            rect(side.cuff,deck,start,top,width,height,u)
            boxMark(side.logo,deck,east,start,top,width,height,u)
            rect(side.corner,deck,east and edge-1 or edge,top,1,H.wrapperHeaderHeight+.01,u)
            side.corner:SetAlpha(alpha)
        end
    end
    rect(c.tab,f,middle-.55,y-.12+.6*unlatch,1.10,1.10,u)
    c.tab:SetAlpha(1-ease((t-1.54)/.36))
    if c.remove then
        local up=ease((t-2.01)/.58)
        local railY=c.oy-H.wrapperHeaderHeight-up*1.6
        local a,b=c.a,c.b
        for i,side in ipairs(c.sides) do
            if side.release then
                rect(side.wing,deck,i==1 and c.a or c.b-1,railY,1,H.wrapperHeaderHeight+.01,u)
                side.wing:SetAlpha(1-up)
                if i==1 then a=a+1 else b=b-1 end
            end
        end
        rect(c.rail,deck,a,railY,b-a,H.wrapperHeaderHeight+.01,u)
        c.rail:SetAlpha(1-up)
        local slide=ease((t-2.19)/.73)
        local height=c.baseY-c.oy+.32
        local y=c.oy-.14+slide*2.67
        local alpha=1-ease((t-2.33)/.59)
        local depth=1-.26*slide
        rect(c.board,deck,c.a,y-.08,c.b-c.a,(height+.23)*depth,u)
        rect(c.foil,deck,c.a,y,c.b-c.a,height*depth,u)
        c.board:SetAlpha(alpha)
        c.foil:SetAlpha(alpha)
        if c.shed then
            local drop=ease((t-2.49)/.61)
            rect(c.preview,deck,c.a,c.oy+drop*1.61,c.b-c.a,4.8,u)
            c.preview:SetAlpha(1-drop)
        end
    end
end
local function pose(v,c,t)
    local u=v.units
    -- The top of the box stays in place. In the orthographic HUD the
    -- visible depth is the projection of the lid rotating about that edge.
    local lift=ease((t-.97)/1.10)
    local angle=lift*math.rad(107)
    local depth=c.height*math.cos(angle)
    local h=math.max(.005,math.abs(depth))
    local f=c.frame
    local light=1-.34*math.sin(angle)
    local facing=depth>0
    c.cover:SetShown(facing)
    c.inside:SetShown(not facing)
    if facing then
        c.cover:SetHeight(h*u)
        c.cover:SetVertexColor(light,light,light)
    else
        c.inside:SetHeight(h*u)
        c.inside:SetAlpha(1-ease((lift-.88)/.12))
    end
    local lip=.105*math.sin(angle)
    c.lip:SetShown(lip>.002)
    if lip>.002 then
        c.lip:SetPoint("TOPLEFT",f,"TOPLEFT",0,(-depth+lip*.5)*u)
        c.lip:SetHeight(lip*u)
        c.lip:SetAlpha(1-ease((lift-.88)/.12))
    end
    c.name:SetPoint("CENTER",f,"TOP",c.captionX*u,-h*captionY*u)
    c.name:SetAlpha(1-ease((lift-.19)/.36))
    local sealHeight=sealSize*h/8.07
    c.seal:SetPoint("TOPLEFT",f,"TOPLEFT",c.sealX*u,(sealHeight/2-captionY*h)*u)
    c.seal:SetHeight(sealHeight*u)
    c.seal:SetAlpha(c.name:GetAlpha())
    release(v,c,t)
end
local function ready(v,c)
    local mouse=c.shed and c.preview or v.sculpture.mouse
    if not mouse:IsObjectLoaded() or not c.cover:IsObjectLoaded() or not c.tab:IsObjectLoaded() then return false end
    -- Both halves use the same three textures.
    local panel=c.sides[1]
    if not panel.flap:IsObjectLoaded() or not panel.tip:IsObjectLoaded() or not panel.trim:IsObjectLoaded() then return false end
    for _,t in ipairs(c.loose) do
        if t~=c.board and t:IsShown() and not t:IsObjectLoaded() then return false end
    end
    return true
end
local function update(_,delta)
    -- Wait for a new flavor to stream before timing the closed hold. A slow
    -- plate may delay its peers starting this tick, never a box in motion.
    local waiting=false
    for v,c in pairs(active) do
        if H.wrapperBlocked(v,c.reason) or not v.root:IsVisible() or c.bar~=v.settings or c.geometry~=v.layout
            or c.joinLeft~=v.joinLeft or c.joinRight~=v.joinRight then
            stop(v)
        elseif c.t==0 and not ready(v,c) then
            c.wait=c.wait+delta
            if c.wait<5 then waiting=true
            else
                H.debug:Append("Mouse box artwork did not load - "..v.boxKey,"HUD")
                stop(v)
            end
        end
    end
    local sound,crack=false,false
    for v,c in pairs(active) do
        if not waiting or c.t>0 then
            c.t=c.t+math.min(.1,delta)
            if c.t>=.98 and not c.heard then sound=true; c.heard=true end
            if c.t>=1.97 and c.breaks and not c.cracked then crack=true; c.cracked=true end
            if c.t>=c.duration then stop(v) else pose(v,c,c.t) end
        end
    end
    if sound then H.playBarSound("unbox") end
    if crack then fracture=H.playBarSound("fracture") end
    if not next(active) then driver:SetScript("OnUpdate",nil) end
    if not H.hasCartons() and not H.hasPaperAnimation() then H.setHUDPeeling(false) end
end
function H.carton(v,reason)
    if not v.layout.mouse or not v.root or not v.root:IsVisible() then stop(v); v.boxKey=nil; return end
    local p=ui.paletteFor(v.deck)
    local key=table.concat({v.layoutID,p.artwork,v.artworkMode,v.side or "left",v.layout.mirror and "m" or "r",v.layout.extras and "plus" or ""},"/")
    local change=v.boxKey and v.boxKey~=key
    if change and not reason and (v.boxMode~=v.artworkMode or v.boxSide~=v.side) then reason="style" end
    v.boxKey,v.boxMode,v.boxSide=key,v.artworkMode,v.side
    if not (reason=="replay" or reason=="device" or reason=="start" or change) then return end
    -- Explicit style changes and manual replays use the same edit-mode
    -- policy as paper peels. Passive changes stay suppressed while moving.
    if reason=="start" then reason=nil end
    if H.wrapperBlocked(v,reason) then stop(v);return end
    local c=v.carton or createCarton(v)
    v.carton=c
    c.bar,c.geometry,c.t,c.heard,c.cracked=v.settings,v.layout,0,false,false
    c.reason,c.joinLeft,c.joinRight,c.wait=reason,v.joinLeft,v.joinRight,0
    assemble(v,c,p)
    c.duration=c.shed and 3.1 or c.remove and 2.92 or c.breaks and 2.67 or 2.44
    c.frame:Show()
    active[v]=c
    H.holdOpeningTitle(v,c,true)
    pose(v,c,0)
    if not v.isSettingsPreview then H.setHUDPeeling(true) end
    driver:SetScript("OnUpdate",update)
end

