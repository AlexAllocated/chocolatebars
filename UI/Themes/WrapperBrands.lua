local _, H = ...

-- Coordinates in the 1024-square printing plate. Four clear pixels surround
-- each impression so cropping the ink during a peel cannot sample its neighbor.
local cells = {
    Full={0,0,512,224}, Half={512,0,256,224}, Right={768,0,256,224},
    Panorama={0,224,1024,160}, Wide={0,384,1024,160}, Banner={0,544,1024,160},
    Refill={0,704,384,256}, Kit={384,704,512,256}, Thumb={896,704,128,256},
}
H.brandCells = {}
for edition, rect in pairs(cells) do
    local x,y,w,h = unpack(rect)
    H.brandCells[edition] = {(x+4)/1024,(x+w-4)/1024,(y+4)/1024,(y+h-4)/1024}
end

local catalogs = {deDE=true,esES=true,esMX=true,frFR=true,itIT=true,
    koKR=true,ptBR=true,ruRU=true,zhCN=true,zhTW=true}
local directory = catalogs[H.locale] and ("Brands\\"..H.locale.."\\")
H.localizedBrands = directory ~= nil

function H.brandStamp(flavor)
    if directory then return directory..flavor.."Stamp.blp" end
    return flavor.."WrapperStamp"
end

function H.brandPrint(flavor, edition)
    if directory then return H.ui.media..directory..flavor..".blp", assert(H.brandCells[edition]) end
    return H.ui.compactMedia..flavor.."Cover.blp", assert(H.brandCells[edition])
end
