-- EtherealUI GPS: share your location in party chat, or ask where others are
EtherealUI=EtherealUI or {}
local panel
local function DB() EtherealUIDB.gps=EtherealUIDB.gps or {}; return EtherealUIDB.gps end
local function Say(msg) print("|cff9d7bff[EtherealUI GPS]|r "..msg) end
local ASK="[EtherealUI] Where are you? Share with GPS."

local function GroupChat(msg)
    if not IsInGroup() then Say("You're not in a party."); return end
    local channel=(LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY"
    local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(msg,channel)
end

function EtherealUI:GPSShare()
    local mapID=C_Map.GetBestMapForUnit("player")
    local pos=mapID and C_Map.GetPlayerMapPosition(mapID,"player")
    if not pos then Say("Can't get your location here."); return end
    local x,y=pos:GetXY()
    local info=C_Map.GetMapInfo(mapID)
    GroupChat(string.format("[EtherealUI] I'm at %s %.1f, %.1f (map %d)",info and info.name or "?",x*100,y*100,mapID))
end

function EtherealUI:GPSAsk() GroupChat(ASK) end

-- Turn our chat messages into clickable links for anyone running EtherealUI
local function Link(msg)
    if msg==ASK then return msg.." |cff00ccff|Haddon:EtherealUI:share|h[Share my location]|h|r" end
    local x,y,mapID=string.match(msg,"^%[EtherealUI%] I'm at .- (%d+%.%d), (%d+%.%d) %(map (%d+)%)$")
    if mapID then return msg.." |cff00ccff|Haddon:EtherealUI:gps:"..mapID..":"..x..":"..y.."|h[Show on map]|h|r" end
end

-- Same kind of link for marker messages
local function MarkerLink(msg)
    local x,y,mapID=string.match(msg,"^%[EtherealUI Marker%] .+ (%d+%.%d), (%d+%.%d) %(map (%d+)%)$")
    if mapID then return msg.." |cff00ccff|Haddon:EtherealUI:gps:"..mapID..":"..x..":"..y.."|h[Show on map]|h|r" end
end
EtherealUI.MarkerChatLink=MarkerLink

local function Filter(_,_,msg,...)
    local ok,linked=pcall(function() return Link(msg) or MarkerLink(msg) end)
    if ok and linked then return false,linked,... end
    return false
end

local function OnLink(link)
    if link=="addon:EtherealUI:share" then EtherealUI:GPSShare(); return end
    local mapID,x,y=string.match(link or "","^addon:EtherealUI:gps:(%d+):([%d%.]+):([%d%.]+)$")
    if not mapID then return end
    mapID=tonumber(mapID)
    EtherealUI:SetWaypoint(mapID,tonumber(x),tonumber(y),"Party location")
    if InCombatLockdown and InCombatLockdown() then Say("Waypoint set. Open the map after combat."); return end
    if OpenWorldMap then OpenWorldMap(mapID) elseif WorldMapFrame then ShowUIPanel(WorldMapFrame) end
    -- Map addons can jump back to your own zone while opening, so set the zone again
    C_Timer.After(0.2,function() if WorldMapFrame and WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(mapID) end end)
end

function EtherealUI:CreateGPSUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIGPSPanel",UIParent,"BackdropTemplate")
    panel:SetSize(220,150); panel:SetPoint("CENTER",UIParent,"CENTER",0,200)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffGPS|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() panel:Hide(); DB().shown=false end)
    local function Btn(text,y,fn)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(180,24); b:SetPoint("TOP",panel,"TOP",0,y); b:SetText(text); b:SetScript("OnClick",fn)
    end
    Btn("Share My Location",-44,function() EtherealUI:GPSShare() end)
    Btn("Ask Where Party Is",-74,function() EtherealUI:GPSAsk() end)
    Btn("My Saved Spots",-104,function() if EtherealUI.ToggleMarkersUI then EtherealUI:ToggleMarkersUI() end end)
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    if d.shown then panel:Show() else panel:Hide() end
end

function EtherealUI:ToggleGPSUI()
    if not panel then self:CreateGPSUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false else panel:Show(); DB().shown=true end
end

function EtherealUI:InitGPS()
    self:CreateGPSUI()
    local add=(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then
        for _,e in ipairs({"PARTY","PARTY_LEADER","RAID","RAID_LEADER","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}) do add("CHAT_MSG_"..e,Filter) end
    end
    if hooksecurefunc and SetItemRef then hooksecurefunc("SetItemRef",OnLink) end
end
