-- EtherealUI Waypoints: save spots, open them on the map, follow them and share them
EtherealUI=EtherealUI or {}
local PREFIX="ETHUIW"
local panel,content,nameBox,toBox,emptyText,pin,target
local rows={}
local function List() EtherealUIDB.waypoints=EtherealUIDB.waypoints or {}; return EtherealUIDB.waypoints end
local function Say(msg) print("|cff9d7bff[EtherealUI Waypoints]|r "..msg) end
local function Clean(text) return (strtrim(text or ""):gsub("[\t|\n]","")):sub(1,40) end
local function Zone(mapID) local i=C_Map.GetMapInfo(mapID); return i and i.name or "?" end

---------------------------------------------------------------- Pin on the world map
local function PlacePin()
    if not (pin and target) then return end
    local canvas=pin:GetParent()
    if WorldMapFrame:GetMapID()~=target.mapID then pin.art:Hide(); pin.label:Hide(); return end
    pin.art:ClearAllPoints()
    pin.art:SetPoint("CENTER",canvas,"TOPLEFT",canvas:GetWidth()*target.x/100,-canvas:GetHeight()*target.y/100)
    pin.art:Show(); pin.label:SetText(target.name); pin.label:Show()
end

local function ShowOnMap(w)
    if InCombatLockdown() then Say("Open the map after combat."); return end
    target=w
    if OpenWorldMap then OpenWorldMap(w.mapID) elseif WorldMapFrame then ShowUIPanel(WorldMapFrame) end
    local canvas=WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    if not canvas then return end
    if not pin then
        pin=CreateFrame("Frame",nil,canvas); pin:SetAllPoints(canvas); pin:SetFrameStrata("TOOLTIP")
        pin.art=pin:CreateTexture(nil,"OVERLAY"); pin.art:SetSize(30,30); pin.art:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        pin.label=pin:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); pin.label:SetPoint("TOP",pin.art,"BOTTOM",0,-2)
        local wait=0
        pin:SetScript("OnUpdate",function(_,dt) wait=wait+dt; if wait>0.2 then wait=0; PlacePin() end end) -- only runs while the map is open
    end
    C_Timer.After(0.1,PlacePin)
end

---------------------------------------------------------------- List
local function Refresh()
    if not panel or not panel:IsShown() then return end
    local list=List()
    for i,w in ipairs(list) do
        local row=rows[i]
        if not row then
            row=CreateFrame("Frame",nil,content); row:SetSize(386,30)
            row:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(i-1)*32)
            row.map=CreateFrame("Button",nil,row); row.map:SetSize(24,24); row.map:SetPoint("LEFT",row,"LEFT",0,0)
            row.map:SetNormalTexture("Interface\\Icons\\INV_Misc_Map_01")
            row.map:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
            row.map:SetScript("OnClick",function() if List()[i] then ShowOnMap(List()[i]) end end)
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.label:SetPoint("LEFT",row,"LEFT",30,0); row.label:SetWidth(196); row.label:SetJustifyH("LEFT")
            local function Small(text,x,width,fn)
                local b=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
                b:SetSize(width,22); b:SetPoint("LEFT",row,"LEFT",x,0); b:SetText(text); b:SetScript("OnClick",fn)
            end
            Small("Load",232,50,function()
                local w2=List()[i]; if not w2 then return end
                EtherealUI:SetWaypoint(w2.mapID,w2.x,w2.y,w2.name)
                if EtherealUI.StartTrail then EtherealUI:StartTrail(w2.mapID,w2.x,w2.y,w2.name) end
                Say("Heading to "..w2.name)
            end)
            Small("Share",286,56,function() EtherealUI:ShareWaypoint(i) end)
            Small("X",346,28,function()
                if target==List()[i] then target=nil; if pin then pin.art:Hide(); pin.label:Hide() end end
                table.remove(List(),i); Refresh()
            end)
            rows[i]=row
        end
        row.label:SetText(w.name..(w.from and (" |cff00ccff(from "..w.from..")|r") or "")..
            "\n|cffaaaaaa"..Zone(w.mapID)..string.format(" %.1f, %.1f|r",w.x,w.y))
        row:Show()
    end
    for i=#list+1,#rows do rows[i]:Hide() end
    content:SetHeight(math.max(1,#list*32))
    if #list==0 then emptyText:Show() else emptyText:Hide() end
end

function EtherealUI:DropWaypoint()
    local mapID=C_Map.GetBestMapForUnit("player")
    local pos=mapID and C_Map.GetPlayerMapPosition(mapID,"player")
    if not pos then Say("Can't read your position here."); return end
    local x,y=pos:GetXY()
    local name=Clean(nameBox and nameBox:GetText())
    if name=="" then name=Zone(mapID).." "..(#List()+1) end
    table.insert(List(),{name=name,mapID=mapID,x=x*100,y=y*100})
    if nameBox then nameBox:SetText(""); nameBox:ClearFocus() end
    Say("Saved "..name); Refresh()
end

---------------------------------------------------------------- Sharing
function EtherealUI:ShareWaypoint(i)
    local w=List()[i]; if not w then return end
    local to=Clean(toBox and toBox:GetText())
    local channel
    if to~="" then channel="WHISPER"
    elseif IsInGroup() then channel=(LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) and "INSTANCE_CHAT" or "PARTY"
    else Say("Type a player's name in 'Share to', or join a party."); return end
    local msg=string.format("W\t%d\t%.2f\t%.2f\t%s",w.mapID,w.x,w.y,w.name)
    local result=C_ChatInfo.SendAddonMessage(PREFIX,msg,channel,to~="" and to or nil)
    if result==nil or result==true or result==0 then Say("Sent "..w.name.." to "..(to~="" and to or "your party"))
    else Say("The game didn't send it (result "..tostring(result)..").") end
end

local function Receive(msg,sender)
    local me=UnitName("player")
    local from=Clean((sender or "?"):match("^[^%-]+"))
    local mapID,x,y,name=msg:match("^W\t(%d+)\t([%d%.]+)\t([%d%.]+)\t(.+)$")
    mapID,x,y=tonumber(mapID),tonumber(x),tonumber(y)
    if not (mapID and x and y) or x>100 or y>100 or from==me then return end
    name=Clean(name)
    local count=0
    for _,w in ipairs(List()) do
        if w.from==from then
            count=count+1
            if w.name==name and w.mapID==mapID then w.x,w.y=x,y; Refresh(); return end
        end
    end
    if count>=20 then return end -- stops one person flooding your list
    table.insert(List(),{name=name,mapID=mapID,x=x,y=y,from=from})
    Say(from.." shared a waypoint: "..name.." ("..Zone(mapID)..")"); Refresh()
end

---------------------------------------------------------------- Window
local function Create()
    panel=CreateFrame("Frame","EtherealUIWaypointsPanel",UIParent,"BackdropTemplate")
    panel:SetSize(440,390); panel:SetPoint("CENTER",UIParent,"CENTER",-220,0)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffWaypoints|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    local function Box(label,y)
        local t=panel:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); t:SetPoint("TOPLEFT",panel,"TOPLEFT",18,y-4); t:SetText(label)
        local e=CreateFrame("EditBox",nil,panel,"InputBoxTemplate"); e:SetSize(190,20); e:SetPoint("TOPLEFT",panel,"TOPLEFT",100,y)
        e:SetAutoFocus(false); e:SetMaxLetters(40); e:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
        return e
    end
    nameBox=Box("Name",-42); nameBox:SetScript("OnEnterPressed",function() EtherealUI:DropWaypoint() end)
    toBox=Box("Share to",-68); toBox:SetScript("OnEnterPressed",function(s) s:ClearFocus() end)
    local drop=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); drop:SetSize(124,22); drop:SetPoint("TOPLEFT",panel,"TOPLEFT",300,-41)
    drop:SetText("Drop Here"); drop:SetScript("OnClick",function() EtherealUI:DropWaypoint() end)
    local hint=panel:CreateFontString(nil,"OVERLAY","GameFontDisableSmall"); hint:SetPoint("TOPLEFT",panel,"TOPLEFT",300,-72); hint:SetText("Blank = your party")
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-100); scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-34,14)
    content=CreateFrame("Frame",nil,scroll); content:SetSize(386,1); scroll:SetScrollChild(content)
    emptyText=panel:CreateFontString(nil,"OVERLAY","GameFontDisableSmall"); emptyText:SetPoint("CENTER",panel,"CENTER",0,-30); emptyText:SetText("No waypoints saved yet")
    panel:Hide()
end

function EtherealUI:ToggleWaypointsUI()
    if not panel then Create() end
    if panel:IsShown() then panel:Hide() else panel:Show(); Refresh() end
end

local f=CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_ADDON")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
f:SetScript("OnEvent",function(_,_,prefix,msg,_,sender)
    if prefix==PREFIX and EtherealUIDB then Receive(msg,sender) end
end)
