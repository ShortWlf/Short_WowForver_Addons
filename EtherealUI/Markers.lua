-- EtherealUI Map Markers: custom named locations, shareable with party
EtherealUI=EtherealUI or {}
local panel,listFrame,nameBox,coordBox
local rows={}
local function DB() EtherealUIDB.markers=EtherealUIDB.markers or {list={}}; return EtherealUIDB.markers end
local function Enabled() return EtherealUI:GetConfig("enableMarkers") end
local function PlayerPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local mapID=C_Map.GetBestMapForUnit("player"); if not mapID then return nil end
    local pos=C_Map.GetPlayerMapPosition(mapID,"player"); if not pos then return nil end
    local x,y=pos:GetXY(); if not x or x==0 then return nil end
    return mapID,math.floor(x*1000)/10,math.floor(y*1000)/10
end
local function ZoneName(mapID)
    if C_Map and C_Map.GetMapInfo then local i=C_Map.GetMapInfo(mapID); if i and i.name then return i.name end end
    return "Map "..tostring(mapID)
end
function EtherealUI:MarkerAdd(name,mapID,x,y,from)
    local list=DB().list
    for _,m in ipairs(list) do
        if m.mapID==mapID and math.abs(m.x-x)<0.2 and math.abs(m.y-y)<0.2 and m.name==name then return end
    end
    list[#list+1]={name=name,mapID=mapID,x=x,y=y,from=from}
    self:MarkersRefresh(); self:MarkersShowAll()
end
function EtherealUI:MarkerAddHere()
    local mapID,x,y=PlayerPos()
    if not mapID then print("|cff9d7bff[EtherealUI Markers]|r Can't get position here"); return end
    local name=nameBox and strtrim(nameBox:GetText() or "") or ""
    if name=="" then name="Marker "..(#DB().list+1) end
    name=string.gsub(name,"[:|]","")
    self:MarkerAdd(name,mapID,x,y,nil)
    if nameBox then nameBox:SetText("") end
    local note="[EtherealUI Marker] "..name.." - "..ZoneName(mapID).." "..string.format("%.1f, %.1f (map %d)",x,y,mapID)
    print(self.MarkerChatLink and self.MarkerChatLink(note) or note)
    if self:GetConfig("autoShareMarkers") then self:MarkerShare(#DB().list) end
end
-- Add a spot by typing coordinates, in the zone you are standing in
function EtherealUI:MarkerAddAt()
    local x,y=string.match(coordBox and coordBox:GetText() or "","^%s*(%d+%.?%d*)[%s,]+(%d+%.?%d*)%s*$")
    x,y=tonumber(x),tonumber(y)
    if not x or x>100 or y>100 then print("|cff9d7bff[EtherealUI Markers]|r Type coordinates like 45.2, 61.3"); return end
    local mapID=C_Map.GetBestMapForUnit("player")
    if not mapID then print("|cff9d7bff[EtherealUI Markers]|r Can't tell which zone you're in"); return end
    local name=nameBox and strtrim(nameBox:GetText() or "") or ""
    if name=="" then name="Marker "..(#DB().list+1) end
    name=string.gsub(name,"[:|]","")
    self:MarkerAdd(name,mapID,x,y,nil)
    nameBox:SetText(""); coordBox:SetText("")
end

function EtherealUI:MarkerRemove(i)
    local m=table.remove(DB().list,i)
    if m then print("|cff9d7bff[EtherealUI Markers]|r Removed '"..m.name.."'") end
    self:MarkersRefresh(); self:MarkersShowAll()
end
function EtherealUI:MarkersClear()
    DB().list={}; self:MarkersRefresh(); self:MarkersShowAll()
    print("|cff9d7bff[EtherealUI Markers]|r All markers cleared")
end
function EtherealUI:MarkerGo(i)
    local m=DB().list[i]; if not m then return end
    local t=self.markerTrail
    if t and t.mapID==m.mapID and t.x==m.x and t.y==m.y then
        self:StopTrail(); print("|cff9d7bff[EtherealUI Markers]|r Trail stopped"); return
    end
    self:SetWaypoint(m.mapID,m.x,m.y,m.name)
    if self.StartTrail then self:StartTrail(m.mapID,m.x,m.y,m.name) end
    print("|cff9d7bff[EtherealUI Markers]|r Waypoint: "..m.name.." ("..ZoneName(m.mapID).." "..m.x..", "..m.y..")")
end
function EtherealUI:MarkersShowAll()
    if not (TomTom and TomTom.AddWaypoint) then return end
    if self.markerUIDs then for _,u in ipairs(self.markerUIDs) do pcall(TomTom.RemoveWaypoint,TomTom,u) end end
    self.markerUIDs={}
    if not (Enabled() and self:GetConfig("useTomTom")) then return end
    for _,m in ipairs(DB().list) do
        local u=TomTom:AddWaypoint(m.mapID,m.x/100,m.y/100,{title="* "..m.name,source="EtherealUI Markers",persistent=false,minimap=true,world=true})
        if u then self.markerUIDs[#self.markerUIDs+1]=u end
    end
end
function EtherealUI:MarkerShare(i)
    local m=DB().list[i]; if not m then return end
    local payload="MARKER:"..m.name..":"..m.mapID..":"..m.x..":"..m.y
    local channel=IsInRaid() and "RAID" or (IsInGroup() and "PARTY" or nil)
    if channel and C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage("ETHUI",payload,channel)
    end
    -- plain chat GPS text anyone can read / paste
    local text="[EtherealUI Marker] "..m.name.." - "..ZoneName(m.mapID).." "..string.format("%.1f, %.1f (map %d)",m.x,m.y,m.mapID)
    -- Readable text goes to your own party only, never to public or raid chat
    if IsInGroup() then
        local chat=(LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY"
        local send=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
        send(text,chat)
    else
        print("|cff9d7bff[Only you can see this]|r "..(self.MarkerChatLink and self.MarkerChatLink(text) or text))
    end
end
local function SendMarker(m,channel)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage("ETHUI","MARKER:"..m.name..":"..m.mapID..":"..m.x..":"..m.y,channel)
    end
end
function EtherealUI:MarkersShareAll(channel)
    if not Enabled() then print("|cff9d7bff[EtherealUI Markers]|r Markers are turned off"); return end
    channel=channel or (IsInRaid() and "RAID" or (IsInGroup() and "PARTY" or nil))
    if not channel then print("|cff9d7bff[EtherealUI Markers]|r Not in a group"); return end
    local list=DB().list
    for i,m in ipairs(list) do
        local mm=m
        C_Timer.After(i*0.2,function() SendMarker(mm,channel) end) -- throttle, no spam kick
    end
    print("|cff9d7bff[EtherealUI Markers]|r Sharing "..#list.." markers to "..channel)
end
function EtherealUI:MarkersSyncGroup()
    if not Enabled() then print("|cff9d7bff[EtherealUI Markers]|r Markers are turned off"); return end
    local channel=IsInRaid() and "RAID" or (IsInGroup() and "PARTY" or nil)
    if not channel then print("|cff9d7bff[EtherealUI Markers]|r Join a group first, then Sync"); return end
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage("ETHUI","SYNC_REQ",channel)
    end
    self:MarkersShareAll(channel) -- send ours, theirs come back = merged collective map
    print("|cff9d7bff[EtherealUI Markers]|r Sync requested, merging group markers...")
end
function EtherealUI:MarkersRefresh()
    if self.MarkersDrawPins then self:MarkersDrawPins() end
    if not listFrame then return end
    for _,r in ipairs(rows) do r:Hide() end
    local list=DB().list
    for i,m in ipairs(list) do
        local row=rows[i]
        if not row then
            row=CreateFrame("Frame",nil,listFrame); row:SetSize(254,22); rows[i]=row
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(144); row.label:SetJustifyH("LEFT")
            local function RB(text,x,fn)
                local b=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
                b:SetSize(34,20); b:SetPoint("LEFT",row,"LEFT",x,0); b:SetText(text); b:SetScript("OnClick",fn); return b
            end
            row.go=RB("Go",150,function() EtherealUI:MarkerGo(row.index) end)
            row.share=RB("Share",186,function() EtherealUI:MarkerShare(row.index) end)
            row.share:SetWidth(44)
            row.del=RB("X",232,function() EtherealUI:MarkerRemove(row.index) end)
            row.del:SetWidth(22)
        end
        row.index=i
        row:SetPoint("TOPLEFT",listFrame,"TOPLEFT",0,-(i-1)*24)
        row.label:SetText(m.name.."  "..m.x..", "..m.y..(m.from and " ("..m.from..")" or ""))
        row:Show()
    end
    listFrame:SetHeight(math.max(1,#list*24))
    if panel and panel.countText then panel.countText:SetText(#list.." markers") end
end
function EtherealUI:ToggleMarkersUI()
    if not Enabled() then print("|cff9d7bff[EtherealUI Markers]|r Markers are turned off"); return end
    if not panel then self:CreateMarkersUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false
    else panel:Show(); DB().shown=true; self:MarkersRefresh() end
end
function EtherealUI:CreateMarkersUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIMarkersPanel",UIParent,"BackdropTemplate")
    panel:SetSize(300,440); panel:SetPoint("CENTER",UIParent,"CENTER",260,0)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffMap Markers|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() panel:Hide(); DB().shown=false end)
    panel.countText=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    panel.countText:SetPoint("TOP",title,"BOTTOM",0,-4)
    nameBox=CreateFrame("EditBox",nil,panel,"BackdropTemplate")
    nameBox:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    nameBox:SetFontObject("GameFontHighlightSmall"); nameBox:SetTextInsets(6,6,0,0)
    nameBox:SetSize(170,24); nameBox:SetPoint("TOPLEFT",panel,"TOPLEFT",22,-62); nameBox:SetAutoFocus(false)
    nameBox:SetScript("OnEnterPressed",function(s) EtherealUI:MarkerAddHere(); s:ClearFocus() end)
    nameBox:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
    local add=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    add:SetSize(80,24); add:SetPoint("LEFT",nameBox,"RIGHT",8,0); add:SetText("Add Here")
    add:SetScript("OnClick",function() EtherealUI:MarkerAddHere() end)
    coordBox=CreateFrame("EditBox",nil,panel,"InputBoxTemplate")
    coordBox:SetSize(160,20); coordBox:SetPoint("TOPLEFT",panel,"TOPLEFT",28,-92); coordBox:SetAutoFocus(false)
    coordBox:SetScript("OnEnterPressed",function(s) EtherealUI:MarkerAddAt(); s:ClearFocus() end)
    coordBox:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
    local addAt=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    addAt:SetSize(80,24); addAt:SetPoint("TOPLEFT",panel,"TOPLEFT",200,-90); addAt:SetText("Add X, Y")
    addAt:SetScript("OnClick",function() EtherealUI:MarkerAddAt() end)
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-124)
    scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-30,78)
    listFrame=CreateFrame("Frame",nil,scroll); listFrame:SetSize(254,1)
    scroll:SetScrollChild(listFrame)
    local shareAll=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    shareAll:SetSize(86,24); shareAll:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",14,46); shareAll:SetText("Share All")
    shareAll:SetScript("OnClick",function() EtherealUI:MarkersShareAll() end)
    local sync=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    sync:SetSize(86,24); sync:SetPoint("LEFT",shareAll,"RIGHT",6,0); sync:SetText("Sync Group")
    sync:SetScript("OnClick",function() EtherealUI:MarkersSyncGroup() end)
    local guild=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    guild:SetSize(86,24); guild:SetPoint("LEFT",sync,"RIGHT",6,0); guild:SetText("Share Guild")
    guild:SetScript("OnClick",function() EtherealUI:MarkersShareAll("GUILD") end)
    local clear=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    clear:SetSize(120,24); clear:SetPoint("BOTTOM",panel,"BOTTOM",0,14); clear:SetText("Clear All")
    clear:SetScript("OnClick",function() EtherealUI:MarkersClear() end)
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    if d.shown then panel:Show() else panel:Hide() end
    self.markersPanel=panel; self:MarkersRefresh(); self:MarkersShowAll()
end
function EtherealUI:InitMarkers()
    self:CreateMarkersUI()
    self:InitMapMarkersButton()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix,"ETHUI")
    end
    local f=CreateFrame("Frame"); f:RegisterEvent("CHAT_MSG_ADDON")
    f:SetScript("OnEvent",function(_,_,prefix,msg,_,sender)
        if prefix~="ETHUI" or not Enabled() then return end
        local me=UnitName("player")
        local senderName=string.match(sender or "","^[^%-]+") or sender
        if senderName==me then return end
        if msg=="SYNC_REQ" then
            local channel=IsInRaid() and "RAID" or "PARTY"
            for i,m in ipairs(DB().list) do
                local mm=m
                C_Timer.After(i*0.2+0.5,function() SendMarker(mm,channel) end)
            end
            return
        end
        local name,mapID,x,y=string.match(msg or "","^MARKER:(.+):(%d+):([%d%.%-]+):([%d%.%-]+)$")
        if name and mapID then
            EtherealUI:MarkerAdd(name,tonumber(mapID),tonumber(x),tonumber(y),senderName)
            EtherealUI:DebugPrint("|cff9d7bff[EtherealUI Markers]|r "..tostring(senderName).." shared marker '"..name.."'")
        end
    end)
end

-- Pins drawn directly on the world map canvas (MapWise uses native canvas)
local pins={}
local function MapCanvas()
    if not WorldMapFrame then return nil end
    if WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child then
        return WorldMapFrame.ScrollContainer.Child
    end
    if WorldMapFrame.GetCanvas then local ok,c=pcall(WorldMapFrame.GetCanvas,WorldMapFrame); if ok and c then return c end end
    return WorldMapFrame
end
local function CurrentMapID()
    if WorldMapFrame and WorldMapFrame.GetMapID then
        local ok,id=pcall(WorldMapFrame.GetMapID,WorldMapFrame); if ok and id then return id end
    end
    return nil
end
function EtherealUI:MarkersDrawPins()
    local canvas=MapCanvas(); if not canvas then return end
    local mapID=CurrentMapID()
    for _,pin in ipairs(pins) do pin:Hide() end
    if not mapID or not Enabled() then return end
    local i=0
    for idx,m in ipairs(DB().list) do
        if m.mapID==mapID then
            i=i+1
            local pin=pins[i]
            if not pin then
                pin=CreateFrame("Button",nil,canvas); pin:SetSize(20,20); pin:SetFrameStrata("HIGH")
                local tex=pin:CreateTexture(nil,"OVERLAY")
                tex:SetAllPoints(pin); tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
                pin.tex=tex; pins[i]=pin
                pin:RegisterForClicks("LeftButtonUp","RightButtonUp")
                pin:SetScript("OnEnter",function(s)
                    GameTooltip:SetOwner(s,"ANCHOR_RIGHT")
                    GameTooltip:SetText(s.markerName or "Marker")
                    GameTooltip:AddLine("Left-click: waypoint  Right-click: remove",0.8,0.8,0.8)
                    GameTooltip:Show() end)
                pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
                pin:SetScript("OnClick",function(s,btn)
                    if btn=="RightButton" then EtherealUI:MarkerRemove(s.markerIndex)
                    else EtherealUI:MarkerGo(s.markerIndex) end
                end)
            end
            pin:SetParent(canvas)
            pin.markerIndex=idx; pin.markerName=m.name
            pin:ClearAllPoints()
            pin:SetPoint("CENTER",canvas,"TOPLEFT",canvas:GetWidth()*(m.x/100),-canvas:GetHeight()*(m.y/100))
            pin:Show()
        end
    end
end
function EtherealUI:InitMapMarkersButton()
    if self.mapMarkersButton or not WorldMapFrame then return end
    local b=CreateFrame("Button","EtherealUIMapMarkersButton",WorldMapFrame,"UIPanelButtonTemplate")
    b:SetSize(86,24); b:SetPoint("TOPLEFT",WorldMapFrame,"TOPLEFT",70,-28)
    b:SetText("Markers"); b:SetFrameStrata("DIALOG")
    b:SetScript("OnClick",function() EtherealUI:ToggleMarkersUI() end)
    self.mapMarkersButton=b
    WorldMapFrame:HookScript("OnShow",function()
        C_Timer.After(0.1,function() EtherealUI:MarkersDrawPins() end)
    end)
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback,EventRegistry,"MapCanvas.MapSet",function()
            C_Timer.After(0.1,function() EtherealUI:MarkersDrawPins() end)
        end,EtherealUI)
    end
end

-- Turns everything marker-related on or off to match the setting
function EtherealUI:ApplyMarkersConfig()
    local on=Enabled()
    if self.mapMarkersButton then self.mapMarkersButton:SetShown(on and true or false) end
    if panel then panel:SetShown((on and DB().shown) and true or false) end
    self:MarkersShowAll()
    self:MarkersDrawPins()
end
