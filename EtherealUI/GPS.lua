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
end

-- Dotted trail from you to a spot (x and y are 0-100), redrawn as you move
local ticker,dots,uids,lastSpot={},{},{},nil
ticker=nil
local function Clear()
    for _,d in ipairs(dots) do d:Hide() end
    if TomTom and TomTom.RemoveWaypoint then for _,u in ipairs(uids) do pcall(TomTom.RemoveWaypoint,TomTom,u) end end
    uids={}
end

function EtherealUI:StopTrail()
    if ticker then ticker:Cancel(); ticker=nil end
    Clear(); lastSpot=nil
    if self.markerTrail then
        self.markerTrail=nil
        -- give the arrow back to the Journey
        if self.journey and self.journey.active then self.journey.seq=nil; self:QueueJourneyRebuild() end
    end
end

local function Draw()
    local t=EtherealUI.markerTrail; if not t then return end
    local pos=C_Map.GetPlayerMapPosition(t.mapID,"player")
    if not pos then Clear(); lastSpot=nil; return end -- different zone
    local px,py=pos:GetXY(); px,py=px*100,py*100
    local dx,dy=t.x-px,t.y-py
    local dist=math.sqrt(dx*dx+dy*dy)
    if dist<1 then Say("You've arrived at "..t.name.."."); EtherealUI:StopTrail(); return end
    local canvas=WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    local shown=WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()==t.mapID
    local spot=string.format("%.0f:%.0f:%s",px,py,tostring(shown))
    if spot==lastSpot then return end
    lastSpot=spot; Clear()
    local count=math.min(10,math.max(1,math.floor(dist/4)))
    for i=1,count do
        local x,y=px+dx*i/(count+1),py+dy*i/(count+1)
        if TomTom and TomTom.AddWaypoint then
            uids[#uids+1]=TomTom:AddWaypoint(t.mapID,x/100,y/100,{title="Trail to "..t.name,source="EtherealUI Trail",persistent=false,minimap=true,world=false,crazy=false,silent=true})
        end
        if canvas and shown then
            local d=dots[i]
            if not d then
                d=canvas:CreateTexture(nil,"OVERLAY"); d:SetSize(8,8); d:SetColorTexture(0.6,0.48,1,1); dots[i]=d
            end
            d:ClearAllPoints()
            d:SetPoint("CENTER",canvas,"TOPLEFT",canvas:GetWidth()*x/100,-canvas:GetHeight()*y/100)
            d:Show()
        end
    end
end

function EtherealUI:StartTrail(mapID,x,y,name)
    self:StopTrail()
    self.markerTrail={mapID=mapID,x=x,y=y,name=name or "your marker"}
    ticker=C_Timer.NewTicker(1,Draw)
    Draw()
end

-- Every pin we know about, as {mapID, x, y (0-100), name, source}
local function AllPins()
    local pins={}
    local function add(mapID,x,y,name,source)
        mapID,x,y=tonumber(mapID),tonumber(x),tonumber(y)
        if mapID and x and y then pins[#pins+1]={mapID=mapID,x=x,y=y,name=name,source=source} end
    end
    local mw=MapWiseAPI
    local t=mw and mw.db and mw.db.target
    if t and t.x and t.y then add(t.zone,t.x*100,t.y*100,t.name or "Target","MapWise target") end
    local g=mw and mw.RouteUI and mw.RouteUI.goal
    if g and g.mx and g.my then add(g.zone,g.mx*100,g.my*100,g.n or "Destination","MapWise route") end
    local notes=mw and mw.db and mw.db.mapAnnotations and mw.db.mapAnnotations.items
    for _,n in ipairs(notes or {}) do
        if n.kind=="note" and n.x and n.y then add(n.mapID,n.x*100,n.y*100,(n.text or "Note"):gsub("[\n|]"," "),"MapWise note") end
    end
    local p=C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    if p and p.position then
        local x,y=p.position:GetXY()
        add(p.uiMapID,x*100,y*100,"Map pin","Game pin")
    end
    local marks=EtherealUIDB.markers and EtherealUIDB.markers.list
    for _,m in ipairs(marks or {}) do add(m.mapID,m.x,m.y,m.name,"EtherealUI marker") end
    return pins
end

local function FollowPin(pin)
    local t=EtherealUI.markerTrail
    if t and t.mapID==pin.mapID and t.x==pin.x and t.y==pin.y then EtherealUI:StopTrail(); Say("Trail stopped."); return end
    EtherealUI:SetWaypoint(pin.mapID,pin.x,pin.y,pin.name)
    EtherealUI:StartTrail(pin.mapID,pin.x,pin.y,pin.name)
    if not C_Map.GetPlayerMapPosition(pin.mapID,"player") then
        Say("Waypoint set to "..pin.name..". The dotted trail appears once you're in that zone.")
    else
        Say("Trail to "..pin.name.." started.")
    end
end

-- List beside the GPS panel; click a pin to follow it, click it again to stop
local picker,content,empty
local choices={}
local function RefreshPicker()
    local pins=AllPins()
    for i,pin in ipairs(pins) do
        local b=choices[i]
        if not b then
            b=CreateFrame("Button",nil,content,"UIPanelButtonTemplate")
            b:SetSize(236,22); b:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(i-1)*38)
            b.info=content:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
            b.info:SetPoint("TOP",b,"BOTTOM",0,-1)
            b:SetScript("OnClick",function(s) FollowPin(s.pin) end)
            choices[i]=b
        end
        b.pin=pin; b:SetText(string.sub(pin.name,1,32)); b:Show()
        local zone=C_Map.GetMapInfo(pin.mapID)
        b.info:SetText(pin.source.." - "..(zone and zone.name or "?")); b.info:Show()
    end
    for i=#pins+1,#choices do choices[i]:Hide(); choices[i].info:Hide() end
    content:SetHeight(math.max(1,#pins*38))
    if #pins==0 then empty:Show() else empty:Hide() end
end

function EtherealUI:TogglePinPicker()
    if not picker then
        picker=CreateFrame("Frame",nil,panel,"BackdropTemplate")
        picker:SetSize(290,300); picker:SetPoint("TOPLEFT",panel,"TOPRIGHT",4,0)
        picker:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
        picker:EnableMouse(true); picker:SetClampedToScreen(true)
        local scroll=CreateFrame("ScrollFrame",nil,picker,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",picker,"TOPLEFT",14,-14); scroll:SetPoint("BOTTOMRIGHT",picker,"BOTTOMRIGHT",-34,14)
        scroll:SetPoint("TOPLEFT",picker,"TOPLEFT",14,-30)
        local x=CreateFrame("Button",nil,picker,"UIPanelCloseButton"); x:SetPoint("TOPRIGHT",picker,"TOPRIGHT",-2,-2)
        x:SetScript("OnClick",function() picker:Hide() end)
        content=CreateFrame("Frame",nil,scroll); content:SetSize(236,1); scroll:SetScrollChild(content)
        empty=picker:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        empty:SetPoint("CENTER",picker,"CENTER",0,0); empty:SetText("No pins found")
        picker:Hide()
    end
    if picker:IsShown() then picker:Hide() else picker:Show(); RefreshPicker() end
end

function EtherealUI:CreateGPSUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIGPSPanel",UIParent,"BackdropTemplate")
    panel:SetSize(220,180); panel:SetPoint("CENTER",UIParent,"CENTER",0,200)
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
    Btn("Trail To Pin",-134,function() EtherealUI:TogglePinPicker() end)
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
