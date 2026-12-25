-- EtherealUI Path: breadcrumb trail. Record points as you move, show on minimap.
EtherealUI=EtherealUI or {}
local panel,statusText,recordBtn
local ticker=nil
local function DB() EtherealUIDB.path=EtherealUIDB.path or {points={}}; return EtherealUIDB.path end
local function PlayerPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local mapID=C_Map.GetBestMapForUnit("player"); if not mapID then return nil end
    local pos=C_Map.GetPlayerMapPosition(mapID,"player"); if not pos then return nil end
    local x,y=pos:GetXY(); if not x or x==0 then return nil end
    return mapID,x*100,y*100
end
local function Refresh()
    if not statusText then return end
    local n=#DB().points
    statusText:SetText((EtherealUI.pathRecording and "|cff00ff00Recording...|r\n" or "Not recording\n")..n.." points saved")
    if recordBtn then recordBtn:SetText(EtherealUI.pathRecording and "Stop Recording" or "Start Recording") end
end
function EtherealUI:PathDropPoint(manual)
    local mapID,x,y=PlayerPos(); if not mapID then return end
    local pts=DB().points; local last=pts[#pts]
    if last and last.mapID==mapID and not manual then
        local dx,dy=x-last.x,y-last.y
        if (dx*dx+dy*dy) < 2.25 then return end -- ~1.5 map % apart, low lag
    end
    pts[#pts+1]={mapID=mapID,x=x,y=y}
    if #pts>300 then table.remove(pts,1) end
    Refresh()
end
function EtherealUI:PathStartRecording()
    if self.pathRecording then return end
    self.pathRecording=true; self:PathDropPoint(true)
    if not ticker then
        ticker=C_Timer.NewTicker(0.5,function() if EtherealUI.pathRecording then EtherealUI:PathDropPoint(false) end end)
    end
    print("|cff9d7bff[EtherealUI Path]|r Recording breadcrumbs")
    Refresh()
end
function EtherealUI:PathStopRecording()
    self.pathRecording=false
    print("|cff9d7bff[EtherealUI Path]|r Stopped, "..#DB().points.." points")
    Refresh()
end
function EtherealUI:PathClear()
    self:PathStopRecording(); DB().points={}
    if TomTom and TomTom.RemoveWaypoint and self.pathUIDs then
        for _,u in ipairs(self.pathUIDs) do pcall(TomTom.RemoveWaypoint,TomTom,u) end
    end
    self.pathUIDs={}
    print("|cff9d7bff[EtherealUI Path]|r Cleared"); Refresh()
end
function EtherealUI:PathShowTrail()
    local pts=DB().points
    if #pts==0 then print("|cff9d7bff[EtherealUI Path]|r No points yet, record first"); return end
    if TomTom and TomTom.AddWaypoint and self:GetConfig("useTomTom") then
        if self.pathUIDs then for _,u in ipairs(self.pathUIDs) do pcall(TomTom.RemoveWaypoint,TomTom,u) end end
        self.pathUIDs={}
        for i,p in ipairs(pts) do
            local u=TomTom:AddWaypoint(p.mapID,p.x/100,p.y/100,{title="Path "..i,source="EtherealUI Path",persistent=false,minimap=true,world=true})
            if u then self.pathUIDs[#self.pathUIDs+1]=u end
        end
        print("|cff9d7bff[EtherealUI Path]|r Trail shown: "..#pts.." waypoints")
    else
        local p=pts[1]; self:SetWaypoint(p.mapID,p.x,p.y,"Path start")
        print("|cff9d7bff[EtherealUI Path]|r No TomTom, pinned path start only")
    end
end
function EtherealUI:TogglePathUI()
    if not panel then self:CreatePathUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false
    else panel:Show(); DB().shown=true; Refresh() end
end
function EtherealUI:CreatePathUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIPathPanel",UIParent,"BackdropTemplate")
    panel:SetSize(240,210); panel:SetPoint("CENTER",UIParent,"CENTER",-260,0)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffMy Path|r")
    statusText=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    statusText:SetPoint("TOP",title,"BOTTOM",0,-8); statusText:SetJustifyH("CENTER")
    local function Btn(text,y,fn)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(180,24); b:SetPoint("TOP",panel,"TOP",0,y); b:SetText(text); b:SetScript("OnClick",fn); return b
    end
    recordBtn=Btn("Start Recording",-72,function()
        if EtherealUI.pathRecording then EtherealUI:PathStopRecording() else EtherealUI:PathStartRecording() end end)
    Btn("Drop Point Here",-102,function() EtherealUI:PathDropPoint(true) end)
    Btn("Show Trail on Minimap",-132,function() EtherealUI:PathShowTrail() end)
    Btn("Clear Path",-162,function() EtherealUI:PathClear() end)
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    if d.shown then panel:Show() else panel:Hide() end
    self.pathPanel=panel; Refresh()
end
function EtherealUI:InitPath() self:CreatePathUI() end
