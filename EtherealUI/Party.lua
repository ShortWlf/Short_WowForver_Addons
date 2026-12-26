-- EtherealUI Party: lists your group members. Quest list and map tracking come later.
EtherealUI=EtherealUI or {}
local panel,emptyText
local rows={}
local locBtn,questBtn,questPanel,questTitle,questText
local PREFIX="ETHUIP"
local tracked,trackUID,trackTicker,lastSpot -- who we are tracking
local sendResult,echoed,answered -- used to explain a failed request
local waitingFor,parts,waitingGUID -- whose quest list we asked for
local mapPin
local function DB() EtherealUIDB.party=EtherealUIDB.party or {}; return EtherealUIDB.party end

local function Say(msg) print("|cff9d7bff[EtherealUI Party]|r "..msg) end
local function Short(name) return name and (string.match(name,"^[^%-]+") or name) end
local function UnitFor(name)
    for i=1,4 do local u="party"..i; if UnitExists(u) and UnitName(u)==name then return u end end
end
local function Send(msg)
    if not (IsInGroup() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local channel=(LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY"
    local result=C_ChatInfo.SendAddonMessage(PREFIX,msg,channel)
    if string.sub(msg,1,3)=="REQ" then sendResult=result end
    EtherealUI:DebugPrint("Party sent on "..channel.." result="..tostring(result).." : "..string.sub(msg,1,3))
end

local function RefreshButtons()
    if not locBtn then return end
    local name=EtherealUI.selectedMember
    if name or tracked then locBtn:Enable() else locBtn:Disable() end
    if name then questBtn:Enable() else questBtn:Disable() end
    locBtn:SetText(tracked and (not name or name==tracked) and "Stop Tracking" or "Show Location")
end

----------------------------------------------------------------- Location
local function RemovePin()
    if trackUID and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint,TomTom,trackUID) end
    trackUID=nil
end

function EtherealUI:StopTrackingMember()
    if trackTicker then trackTicker:Cancel(); trackTicker=nil end
    RemovePin(); tracked,lastSpot=nil,nil
    if mapPin then mapPin:Hide() end
    RefreshButtons()
end

-- Our own marker on the world map, with their name
local function DrawMapPin()
    if mapPin then mapPin:Hide() end
    local unit=tracked and UnitFor(tracked)
    if not (unit and WorldMapFrame and WorldMapFrame.GetMapID) then return end
    local canvas=WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    local mapID=WorldMapFrame:GetMapID()
    if not (canvas and mapID) then return end
    local pos=C_Map.GetPlayerMapPosition(mapID,unit)
    if not pos then return end
    local x,y=pos:GetXY()
    if not mapPin then
        mapPin=CreateFrame("Frame",nil,canvas); mapPin:SetSize(32,32); mapPin:SetFrameStrata("TOOLTIP")
        local tex=mapPin:CreateTexture(nil,"OVERLAY"); tex:SetAllPoints(mapPin)
        tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_4")
        mapPin.label=mapPin:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
        mapPin.label:SetPoint("TOP",mapPin,"BOTTOM",0,-2)
    end
    mapPin.label:SetText(tracked)
    mapPin:ClearAllPoints()
    mapPin:SetPoint("CENTER",canvas,"TOPLEFT",canvas:GetWidth()*x,-canvas:GetHeight()*y)
    mapPin:Show()
end

local function UpdatePin()
    local unit=tracked and UnitFor(tracked)
    if not unit then EtherealUI:StopTrackingMember(); return end
    DrawMapPin()
    local mapID=C_Map.GetBestMapForUnit(unit)
    local pos=mapID and C_Map.GetPlayerMapPosition(mapID,unit)
    if not pos then RemovePin(); lastSpot=nil; return false end
    local x,y=pos:GetXY()
    local spot=string.format("%d:%.3f:%.3f",mapID,x,y)
    if spot==lastSpot then return true end
    RemovePin(); lastSpot=spot
    if TomTom and TomTom.AddWaypoint and EtherealUI:GetConfig("useTomTom") then
        -- crazy=false leaves the Journey arrow alone
        trackUID=TomTom:AddWaypoint(mapID,x,y,{title=tracked,source="EtherealUI Party",persistent=false,minimap=true,world=true,crazy=false,silent=true})
    else
        EtherealUI:SetWaypoint(mapID,x*100,y*100,tracked)
    end
    return true
end

function EtherealUI:TrackMember(name)
    self:StopTrackingMember()
    tracked=name
    if UpdatePin()==false then Say("Can't get a location for "..name.." right now (common inside dungeons).") end
    if tracked then
        trackTicker=C_Timer.NewTicker(2,UpdatePin)
        Say("Tracking |cff00ccff|Haddon:EtherealUI:party:"..name.."|h["..name.."]|h|r on the map and minimap. Click the name to open the map.")
    end
    RefreshButtons()
end

-- Clicking the name in chat opens the world map on the zone they are in
function EtherealUI:ShowMemberOnMap(name)
    local unit=UnitFor(name)
    if not unit then Say(name.." is no longer in your party."); return end
    if tracked~=name then self:TrackMember(name) end
    local mapID=C_Map.GetBestMapForUnit(unit)
    if not mapID then Say("Can't get a location for "..name.." right now."); return end
    if InCombatLockdown and InCombatLockdown() then Say("Open the map after combat."); return end
    if OpenWorldMap then OpenWorldMap(mapID)
    elseif WorldMapFrame then ShowUIPanel(WorldMapFrame) end
    -- Map addons can jump back to your own zone while opening, so set his zone again
    C_Timer.After(0.2,function()
        if WorldMapFrame and WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(mapID) end
        DrawMapPin()
    end)
end

if hooksecurefunc and SetItemRef then
    hooksecurefunc("SetItemRef",function(link)
        local name=string.match(link or "","^addon:EtherealUI:party:(.+)$")
        if name then EtherealUI:ShowMemberOnMap(name) end
    end)
end

----------------------------------------------------------------- Quests
local function ShowQuestText(name,text)
    questTitle:SetText(name.."'s quests"); questText:SetText(text); questPanel:Show()
end

function EtherealUI:RequestMemberQuests(name)
    waitingFor,parts=name,{}
    ShowQuestText(name,"Asking...")
    local unit=UnitFor(name)
    if not unit then ShowQuestText(name,"They are no longer in your party."); return end
    waitingGUID=UnitGUID(unit)
    sendResult,echoed,answered=nil,false,false
    Send("REQ\t"..UnitGUID("player").."\t"..waitingGUID)
    local asked=parts
    C_Timer.After(5,function()
        if waitingFor==name and parts==asked then
            waitingFor=nil
            local why
            if answered then why="Their addon answered, but the list did not arrive.\nAsk them for any red error."
            elseif echoed then why="Your request went out, but their addon did not answer.\nSend them your whole EtherealUI folder and have them restart the game."
            else why="Your request did not go out (result="..tostring(sendResult)..")." end
            ShowQuestText(name,why)
        end
    end)
end

local function SendMyQuests(requester)
    local chunks,current={},""
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local q=C_QuestLog.GetInfo(i)
        if q and not q.isHeader and not q.isHidden and q.questID and q.questID~=0 then
            local title=string.sub((string.gsub(q.title or "?","[\t;~]"," ")),1,60)
            local done=C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID)
            local entry=(done and "1" or "0").."~"..title..";"
            if #current+#entry>200 then chunks[#chunks+1]=current; current="" end
            current=current..entry
        end
    end
    chunks[#chunks+1]=current
    for n,chunk in ipairs(chunks) do
        C_Timer.After((n-1)*0.3,function() Send("Q\t"..requester.."\t"..UnitGUID("player").."\t"..n.."\t"..#chunks.."\t"..chunk) end)
    end
end

-- Players are matched by character ID (GUID), so name and server formats don't matter
local function OnMessage(msg,sender)
    EtherealUI:DebugPrint("Party got from "..tostring(sender).." : "..string.sub(msg,1,3))
    local me=UnitGUID("player")
    local requester,target=string.match(msg,"^REQ\t([^\t]+)\t([^\t]+)$")
    if target then
        if requester==me then echoed=true end -- the game sends our own message back to us
        if target==me then Send("A\t"..requester.."\t"..me); SendMyQuests(requester) end
        return
    end
    local ackTo,ackFrom=string.match(msg,"^A\t([^\t]+)\t([^\t]+)$")
    if ackTo then
        if ackTo==me and ackFrom==waitingGUID then answered=true end
        return
    end
    local who,from,n,total,chunk=string.match(msg,"^Q\t([^\t]+)\t([^\t]+)\t(%d+)\t(%d+)\t(.*)$")
    if who~=me or not waitingFor or from~=waitingGUID then return end
    parts[tonumber(n)]=chunk
    for i=1,tonumber(total) do if not parts[i] then return end end
    local lines,count={},0
    for done,title in string.gmatch(table.concat(parts),"(%d)~([^;]*);") do
        count=count+1
        if count<=20 then lines[#lines+1]=title..(done=="1" and " |cff00ff00(done)|r" or "") end
    end
    if count>20 then lines[#lines+1]="... +"..(count-20).." more" end
    ShowQuestText(waitingFor,count>0 and table.concat(lines,"\n") or "No quests")
    waitingFor=nil
end

local function CreateQuestPanel()
    questPanel=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    questPanel:SetSize(270,330); questPanel:SetPoint("TOPLEFT",panel,"TOPRIGHT",4,0)
    questPanel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    questPanel:SetClampedToScreen(true); questPanel:EnableMouse(true)
    questTitle=questPanel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    questTitle:SetPoint("TOPLEFT",questPanel,"TOPLEFT",14,-14)
    local close=CreateFrame("Button",nil,questPanel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",questPanel,"TOPRIGHT",-4,-4)
    questText=questPanel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    questText:SetPoint("TOPLEFT",questPanel,"TOPLEFT",14,-40); questText:SetPoint("BOTTOMRIGHT",questPanel,"BOTTOMRIGHT",-14,14)
    questText:SetJustifyH("LEFT"); questText:SetJustifyV("TOP")
    questPanel:Hide()
end

----------------------------------------------------------------- List
function EtherealUI:RefreshPartyUI()
    if tracked and not UnitFor(tracked) then self:StopTrackingMember() end
    if not panel or not panel:IsShown() then return end
    local count,stillHere=0,false
    for i=1,4 do
        local unit="party"..i
        local row=rows[i]
        if UnitExists(unit) then
            local name=UnitName(unit) or "Unknown"
            local _,class=UnitClass(unit)
            local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            count=count+1
            row.unit,row.name=unit,name
            if UnitIsConnected(unit) then
                row.label:SetText(name); row.label:SetTextColor(c and c.r or 1,c and c.g or 1,c and c.b or 1)
            else
                row.label:SetText(name.." (offline)"); row.label:SetTextColor(0.5,0.5,0.5)
            end
            if self.selectedMember==name then stillHere=true; row:LockHighlight() else row:UnlockHighlight() end
            row:Show()
        else
            row.unit,row.name=nil,nil; row:Hide()
        end
    end
    if not stillHere then self.selectedMember=nil end
    if count==0 then emptyText:Show() else emptyText:Hide() end
    RefreshButtons()
end

function EtherealUI:CreatePartyUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIPartyPanel",UIParent,"BackdropTemplate")
    panel:SetSize(220,192); panel:SetPoint("CENTER",UIParent,"CENTER",0,-200)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffParty|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() panel:Hide(); DB().shown=false end)
    emptyText=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    emptyText:SetPoint("CENTER",panel,"CENTER",0,-10); emptyText:SetText("You're not in a party")
    for i=1,4 do
        local row=CreateFrame("Button",nil,panel)
        row:SetSize(188,24); row:SetPoint("TOP",panel,"TOP",0,-44-(i-1)*28)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.label=row:CreateFontString(nil,"OVERLAY","GameFontNormal")
        row.label:SetPoint("LEFT",row,"LEFT",6,0)
        -- Clicking selects a name; later actions will use EtherealUI.selectedMember
        row:SetScript("OnClick",function(s) EtherealUI.selectedMember=s.name; EtherealUI:RefreshPartyUI() end)
        row:Hide(); rows[i]=row
    end
    local function Btn(text,point,x,fn)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(98,24); b:SetPoint(point,panel,point,x,12); b:SetText(text); b:SetScript("OnClick",fn); return b
    end
    locBtn=Btn("Show Location","BOTTOMLEFT",10,function()
        local name=EtherealUI.selectedMember
        if tracked and (not name or name==tracked) then EtherealUI:StopTrackingMember()
        elseif name then EtherealUI:TrackMember(name) end
    end)
    questBtn=Btn("Show Quests","BOTTOMRIGHT",-10,function()
        if EtherealUI.selectedMember then EtherealUI:RequestMemberQuests(EtherealUI.selectedMember) end
    end)
    CreateQuestPanel(); RefreshButtons()
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    if d.shown then panel:Show() else panel:Hide() end
    self.partyPanel=panel
end

function EtherealUI:TogglePartyUI()
    if not panel then self:CreatePartyUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false
    else panel:Show(); DB().shown=true; self:RefreshPartyUI() end
end

function EtherealUI:InitParty()
    self:CreatePartyUI()
    local f=CreateFrame("Frame")
    for _,e in ipairs({"GROUP_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","UNIT_NAME_UPDATE","UNIT_CONNECTION"}) do pcall(f.RegisterEvent,f,e) end
    f:RegisterEvent("CHAT_MSG_ADDON")
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX) end
    f:SetScript("OnEvent",function(_,event,prefix,msg,_,sender)
        if event=="CHAT_MSG_ADDON" then
            if prefix==PREFIX then OnMessage(msg,sender) end
        else EtherealUI:RefreshPartyUI() end
    end)
    self:RefreshPartyUI()
end
