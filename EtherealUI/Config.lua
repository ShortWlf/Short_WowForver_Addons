-- EtherealUI Config
-- Saved in EtherealUIDB.config, changed from Esc > Options > AddOns > EtherealUI
EtherealUI = EtherealUI or {}
EtherealUI.defaults = {
    showVersionUI = true,  -- main EtherealUI version box / mini button
    debug = false,         -- debug menu / debug prints
    useTomTom = true,
    useMapWise = true,
    useQuestieDB = true,
    autoJourney = true,    -- auto build journey from tracked quests
    autoTrackQuests = true, -- auto track newly picked up quests
    showJourneyUI = false, -- Journey menu hidden by default, remembered once opened
    journeyActive = false,
    autoStartOnPickup = true, -- picking up a quest starts/updates Journey + minimap
    showAllJourneyWaypoints = true, -- minimap trail: waypoint for every journey quest
    enableJourney = true,  -- Journey feature/button on/off
    enablePath = true,
    enableMarkers = true,
    autoShareMarkers = false, -- share new markers to party automatically
    enableGPS = false,     -- coming soon
    enableTarget = false,  -- coming soon
}

function EtherealUI:InitConfig()
    EtherealUIDB = EtherealUIDB or {}
    EtherealUIDB.config = EtherealUIDB.config or {}
    for k, v in pairs(self.defaults) do
        if EtherealUIDB.config[k] == nil then EtherealUIDB.config[k] = v end
    end
    self.config = EtherealUIDB.config
end

function EtherealUI:GetConfig(key)
    if not self.config then self:InitConfig() end
    return self.config[key]
end

function EtherealUI:SetConfig(key, value)
    if not self.config then self:InitConfig() end
    self.config[key] = value
    self:DebugPrint("Config "..key.." = "..tostring(value))
    if self.ApplyConfig then self:ApplyConfig() end
    if self.RefreshSettings then self:RefreshSettings() end
end

function EtherealUI:DebugPrint(msg)
    if self.config and self.config.debug then
        print("|cffffcc00[EtherealUI Debug]|r "..tostring(msg))
    end
end

function EtherealUI:ResetConfig()
    EtherealUIDB.config={}
    for k,v in pairs(self.defaults) do EtherealUIDB.config[k]=v end
    self.config=EtherealUIDB.config
    if self.ApplyConfig then self:ApplyConfig() end
    if self.RefreshSettings then self:RefreshSettings() end
    print("|cff9d7bff[EtherealUI]|r Settings reset to defaults")
end
function EtherealUI:ResetUIPositions()
    EtherealUIDB.frame=nil; EtherealUIDB.mini=nil; EtherealUIDB.journeyPanel={shown=false}
    EtherealUIDB.minimized=false
    if self.frame then self.frame:ClearAllPoints(); self.frame:SetSize(350,100); self.frame:SetPoint("CENTER",UIParent,"CENTER",0,0); self.frame:Show() end
    if self.miniButton then self.miniButton:ClearAllPoints(); self.miniButton:SetPoint("CENTER",UIParent,"CENTER",0,120) end
    if self.journeyPanel then self.journeyPanel:ClearAllPoints(); self.journeyPanel:SetSize(300,360); self.journeyPanel:SetPoint("CENTER",UIParent,"CENTER",260,0); self.journeyPanel:Hide() end
    if self.LayoutMainButtons then self.LayoutMainButtons() end
    print("|cff9d7bff[EtherealUI]|r UI positions reset")
end
