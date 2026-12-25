-- EtherealUI Options: Esc > Options > AddOns > EtherealUI (only place)
EtherealUI=EtherealUI or {}
local panel, checks = nil, {}
local OPTIONS={
 {"showVersionUI","Show Main UI"},
 {"debug","Debug Mode"},
 {"enableJourney","Enable Journey"},
 {"autoJourney","Auto Journey"},
 {"autoTrackQuests","Auto Track Picked Up Quests"},
 {"autoStartOnPickup","Pickup Starts Journey"},
 {"showAllJourneyWaypoints","Minimap Trail Waypoints"},
 {"useMapWise","Use MapWise"},
 {"useTomTom","Use TomTom"},
 {"useQuestieDB","Use QuestieDB"},
 {"enablePath","Enable Path"},
 {"enableMarkers","Enable Map Markers"},
 {"autoShareMarkers","Auto Share Markers to Party"},
 {"enableGPS","Enable GPS (coming soon)",true},
 {"enableTarget","Enable Target (coming soon)",true},
}
function EtherealUI:RefreshSettings()
    for key,cb in pairs(checks) do cb:SetChecked(self:GetConfig(key) and true or false) end
end
function EtherealUI:CreateSettings()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIOptionsPanel")
    panel.name="EtherealUI"
    local title=panel:CreateFontString(nil,"ARTWORK","GameFontNormalLarge")
    title:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-16)
    title:SetText("EtherealUI")
    local sub=panel:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-6)
    sub:SetText("Version "..self.version.." - changes save automatically")
    local y=-70
    for _,opt in ipairs(OPTIONS) do
        local key,label,soon=opt[1],opt[2],opt[3]
        local cb=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT",panel,"TOPLEFT",24,y)
        local txt=panel:CreateFontString(nil,"ARTWORK","GameFontHighlightSmall")
        txt:SetPoint("LEFT",cb,"RIGHT",4,0); txt:SetText(label)
        if soon then cb:Disable(); txt:SetTextColor(0.5,0.5,0.5) end
        cb:SetScript("OnClick",function(s)
            EtherealUI:SetConfig(key,s:GetChecked() and true or false)
            if key=="enableJourney" and not s:GetChecked() and EtherealUI.EndJourney then EtherealUI:EndJourney(false) end
        end)
        checks[key]=cb
        y=y-28
    end
    local reset=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    reset:SetSize(140,24); reset:SetPoint("TOPLEFT",panel,"TOPLEFT",24,y-6); reset:SetText("Reset Defaults")
    reset:SetScript("OnClick",function() EtherealUI:ResetConfig() end)
    local pos=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    pos:SetSize(150,24); pos:SetPoint("LEFT",reset,"RIGHT",8,0); pos:SetText("Reset UI Positions")
    pos:SetScript("OnClick",function() EtherealUI:ResetUIPositions() end)
    panel:SetScript("OnShow",function() EtherealUI:RefreshSettings() end)
    panel.okay=function() end
    panel.cancel=function() end
    panel.default=function() EtherealUI:ResetConfig() end
    -- ONE registration only. Forever/classic addons use InterfaceOptions.
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    elseif Settings and Settings.RegisterCanvasLayoutCategory then
        local category=Settings.RegisterCanvasLayoutCategory(panel,"EtherealUI")
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory=category
    end
    self.optionsPanel=panel
    self:RefreshSettings()
end
function EtherealUI:OpenSettings()
    if InterfaceOptionsFrame_OpenToCategory and panel then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel) -- classic first-open workaround
    elseif Settings and Settings.OpenToCategory and self.settingsCategory then
        Settings.OpenToCategory(self.settingsCategory:GetID())
    end
end
EtherealUI.ToggleSettings=EtherealUI.OpenSettings
