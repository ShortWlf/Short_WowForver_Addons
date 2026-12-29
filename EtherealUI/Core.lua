-- EtherealUI Core - WoW Forever 16001
EtherealUI = EtherealUI or {}
EtherealUI.version = "2.7.8"
EtherealUI.modules = EtherealUI.modules or {}

function EtherealUI:RegisterModule(name, module)
    if self.modules[name] then return end
    module.name=name; module.enabled=true
    self.modules[name]=module
    print("|cff9d7bff[EtherealUI]|r Module loaded: "..name)
    self:DebugPrint("RegisterModule: "..name)
    if self.UpdateDebugText then self:UpdateDebugText() end
end

local frame, miniButton, debugText
local function SaveFrame()
    if not frame then return end
    local p,_,rp,x,y=frame:GetPoint()
    EtherealUIDB.frame={point=p,relPoint=rp,x=x,y=y,width=frame:GetWidth(),height=frame:GetHeight()}
end
local function SaveMini()
    if not miniButton then return end
    local p,_,rp,x,y=miniButton:GetPoint()
    EtherealUIDB.mini={point=p,relPoint=rp,x=x,y=y}
end

function EtherealUI:UpdateDebugText()
    if not debugText then return end
    if not self:GetConfig("debug") then debugText:Hide(); return end
    local count=0; for _ in pairs(self.modules) do count=count+1 end
    debugText:SetText("Debug: modules="..count.."  minimized="..tostring(EtherealUIDB.minimized==true))
    debugText:Show()
end

function EtherealUI:ApplyConfig()
    if not frame or not miniButton then return end
    -- the main window is never fully hidden (the - button still minimizes it)
    if EtherealUIDB.minimized == true then
        frame:Hide(); miniButton:SetFrameStrata("HIGH"); miniButton:EnableMouse(true); miniButton:Show()
    else
        miniButton:Hide(); frame:Show()
    end
    self:UpdateDebugText()
    -- Refresh markers only when a marker setting changes, never on Journey updates
    local markerState=tostring(self:GetConfig("enableMarkers"))..tostring(self:GetConfig("useTomTom"))
    if self.ApplyMarkersConfig and markerState~=self.markerState then
        self.markerState=markerState
        local ok,err=pcall(self.ApplyMarkersConfig,self)
        if not ok then print("|cffff0000[EtherealUI Markers]|r "..tostring(err)) end
    end
    if self.journeyButton then if self:GetConfig("enableJourney") then self.journeyButton:Enable() else self.journeyButton:Disable() end end
    if self.pathButton then if self:GetConfig("enablePath") then self.pathButton:Enable() else self.pathButton:Disable() end end
    if self.journeyPanel then local s=EtherealUIDB.journeyPanel; if s and s.shown then self.journeyPanel:Show() else self.journeyPanel:Hide() end end
end

function EtherealUI:Minimize() EtherealUIDB.minimized=true; self:ApplyConfig(); self:DebugPrint("Minimized") end
function EtherealUI:Restore() EtherealUIDB.minimized=false; self:ApplyConfig(); self:DebugPrint("Restored") end
function EtherealUI:Toggle()
    if not self:GetConfig("showVersionUI") then self:SetConfig("showVersionUI", true); self:Restore(); return end
    if frame and frame:IsShown() then self:Minimize() else self:Restore() end
end

local function CreateMiniButton()
    miniButton=CreateFrame("Button","EtherealUIMiniButton",UIParent,"BackdropTemplate")
    miniButton:SetSize(110,28); miniButton:SetPoint("CENTER",UIParent,"CENTER",0,120)
    miniButton:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=12,insets={left=4,right=4,top=4,bottom=4}})
    miniButton:SetMovable(true); miniButton:EnableMouse(true); miniButton:RegisterForDrag("LeftButton"); miniButton:SetClampedToScreen(true)
    miniButton:SetScript("OnDragStart",function(self) local x,y=GetCursorPosition(); self.dragX,self.dragY=x,y; self:StartMoving() end)
    miniButton:SetScript("OnDragStop",function(self) self:StopMovingOrSizing(); SaveMini(); local x,y=GetCursorPosition(); self.justDragged=self.dragX and (math.abs(x-self.dragX)>4 or math.abs(y-self.dragY)>4) or false end)
    miniButton:SetScript("OnClick",function(self) if self.justDragged then self.justDragged=false; return end; EtherealUI:Restore() end)
    local icon=miniButton:CreateTexture(nil,"ARTWORK"); icon:SetSize(18,18); icon:SetPoint("LEFT",miniButton,"LEFT",6,0); icon:SetTexture("Interface\\Icons\\Spell_Arcane_TeleportStormwind")
    local text=miniButton:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); text:SetPoint("LEFT",icon,"RIGHT",4,0); text:SetText("|cff9d7bffEtherealUI|r +")
    miniButton:Hide(); EtherealUI.miniButton=miniButton
end

local function CreateMainFrame()
    frame=CreateFrame("Frame","EtherealUIFrame",UIParent,"BackdropTemplate")
    frame:SetSize(260,70); frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
    frame:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    frame:SetMovable(true); frame:SetResizable(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(260,70,500,300) end
    frame:EnableMouse(true); frame:RegisterForDrag("LeftButton"); frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing(); SaveFrame() end)
    local title=frame:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",frame,"TOP",0,-8); title:SetText("|cff9d7bffEtherealUI|r")
    local version=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); version:SetPoint("TOP",title,"BOTTOM",0,0); version:SetText("Version "..EtherealUI.version)
    debugText=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); debugText:SetPoint("TOP",frame,"BOTTOM",0,-2); debugText:SetTextColor(1,0.8,0); debugText:Hide()
    local minBtn=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate"); minBtn:SetSize(22,22); minBtn:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-6,-6); minBtn:SetText("-"); minBtn:SetScript("OnClick",function() EtherealUI:Minimize() end)
    local grip=CreateFrame("Button",nil,frame); grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-2,2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown",function() frame:StartSizing("BOTTOMRIGHT") end); grip:SetScript("OnMouseUp",function() frame:StopMovingOrSizing(); SaveFrame() end)
    EtherealUI.frame=frame
end

local loader=CreateFrame("Frame"); loader:RegisterEvent("ADDON_LOADED"); loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent",function(self,event,arg1)
    if event=="ADDON_LOADED" and arg1=="EtherealUI" then EtherealUI:InitConfig()
    elseif event=="PLAYER_LOGIN" then
        EtherealUI:InitConfig(); CreateMainFrame(); CreateMiniButton()
        if EtherealUIDB.frame then local s=EtherealUIDB.frame; frame:ClearAllPoints(); frame:SetPoint(s.point or "CENTER",UIParent,s.relPoint or "CENTER",s.x or 0,s.y or 0); if s.width and s.height then frame:SetSize(math.max(260,s.width),math.max(70,s.height)) end end
        if EtherealUIDB.mini then local s=EtherealUIDB.mini; miniButton:ClearAllPoints(); miniButton:SetPoint(s.point or "CENTER",UIParent,s.relPoint or "CENTER",s.x or 0,s.y or 120) end
        if EtherealUI.CreateSettings then EtherealUI:CreateSettings() end
        if EtherealUI.InitIntegrations then EtherealUI:InitIntegrations() end
        if EtherealUI.InitJourney then EtherealUI:InitJourney() end
        if EtherealUI.InitPath then EtherealUI:InitPath() end
        if EtherealUI.InitMarkers then EtherealUI:InitMarkers() end
        if EtherealUI.InitParty then EtherealUI:InitParty() end
        if EtherealUI.InitQuests then EtherealUI:InitQuests() end
        if EtherealUI.InitGPS then EtherealUI:InitGPS() end
        if EtherealUI.InitCombat then EtherealUI:InitCombat() end
        if EtherealUI.InitSocial then EtherealUI:InitSocial() end
        EtherealUI:ApplyConfig()
        print("|cff9d7bff[EtherealUI]|r v"..EtherealUI.version.." loaded. /ethui config")
    end
end)

SLASH_ETHEREALUI1="/ethui"; SLASH_ETHEREALUI2="/etherealui"
SlashCmdList["ETHEREALUI"]=function(msg)
    msg=strlower(strtrim(msg or ""))
    if msg=="config" or msg=="options" or msg=="settings" then
        if EtherealUI.OpenSettings then EtherealUI:OpenSettings() end
    elseif msg=="journey start" then if EtherealUI.StartJourney then EtherealUI:StartJourney() end
    elseif msg=="journey stop" or msg=="journey end" then if EtherealUI.EndJourney then EtherealUI:EndJourney(false) end
    elseif msg=="journey clear" or msg=="clear tracks" then if EtherealUI.ClearTracks then EtherealUI:ClearTracks() end
    elseif msg=="journey new" or msg=="journey reset" then if EtherealUI.NewJourney then EtherealUI:NewJourney() end
    elseif msg=="journey ui" then if EtherealUI.ToggleJourneyUI then EtherealUI:ToggleJourneyUI() end
    elseif msg=="journey" then if EtherealUI.PrintJourney then EtherealUI:PrintJourney() end
    elseif msg=="journey next" then if EtherealUI.JourneyNext then EtherealUI:JourneyNext() end
    elseif msg=="journey rebuild" then if EtherealUI.RebuildJourney then EtherealUI:RebuildJourney(true) end
    elseif msg=="mapwise" or msg=="mapwise dump" then if EtherealUI.DumpMapWise then EtherealUI:DumpMapWise() end
    elseif msg=="integrations" or msg=="addons" then if EtherealUI.PrintIntegrations then EtherealUI:PrintIntegrations() end
    elseif string.sub(msg,1,6)=="quest " then if EtherealUI.PrintQuest then EtherealUI:PrintQuest(tonumber(string.sub(msg,7))) end
    elseif string.sub(msg,1,4)=="way " then
        local x,y = string.match(msg,"way%s+([%d%.]+)%s+([%d%.]+)")
        if x and EtherealUI.SetWaypointHere then EtherealUI:SetWaypointHere(tonumber(x),tonumber(y),"EtherealUI Waypoint") end
    elseif msg=="path" then if EtherealUI.TogglePathUI then EtherealUI:TogglePathUI() end
    elseif msg=="path record" then if EtherealUI.PathStartRecording then EtherealUI:PathStartRecording() end
    elseif msg=="path stop" then if EtherealUI.PathStopRecording then EtherealUI:PathStopRecording() end
    elseif msg=="path show" then if EtherealUI.PathShowTrail then EtherealUI:PathShowTrail() end
    elseif msg=="path clear" then if EtherealUI.PathClear then EtherealUI:PathClear() end
    elseif msg=="social" then if EtherealUI.ToggleSocialUI then EtherealUI:ToggleSocialUI() end
    elseif msg=="combat" then if EtherealUI.ToggleCombatUI then EtherealUI:ToggleCombatUI() end
    elseif msg=="gps" then if EtherealUI.ToggleGPSUI then EtherealUI:ToggleGPSUI() end
    elseif msg=="quests" then if EtherealUI.ToggleQuestsUI then EtherealUI:ToggleQuestsUI() end
    elseif msg=="party" then if EtherealUI.TogglePartyUI then EtherealUI:TogglePartyUI() end
    elseif msg=="markers" or msg=="marker" then if EtherealUI.ToggleMarkersUI then EtherealUI:ToggleMarkersUI() end
    elseif msg=="markers sync" then if EtherealUI.MarkersSyncGroup then EtherealUI:MarkersSyncGroup() end
    elseif msg=="markers share" then if EtherealUI.MarkersShareAll then EtherealUI:MarkersShareAll() end
    elseif msg=="restore" or msg=="show" then EtherealUI:Restore()
    elseif msg=="minimize" or msg=="hide" then EtherealUI:Minimize()
    elseif msg=="debug" then EtherealUI:SetConfig("debug", not EtherealUI:GetConfig("debug")); print("[EtherealUI] Debug = "..tostring(EtherealUI:GetConfig("debug")))
    else EtherealUI:Toggle() end
end
