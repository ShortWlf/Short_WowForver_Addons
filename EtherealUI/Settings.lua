-- EtherealUI Settings: custom tabbed window. Open with the Settings button or /ethui settings
EtherealUI=EtherealUI or {}
local panel
local checks,pages,tabs={},{},{}

-- To add an option later, add {key,label} to a tab (or add a whole new tab).
-- store="social" options are saved with the Social features instead of the main config.
local TABS={
    {"General",{{"simple","Quests panel: Simple Mode","quests"},{"hideQuestTracker","Hide the game's quest tracker (Quests section)"},{"debug","Debug mode"},{"useTomTom","Use TomTom"},
        -- Journey options
        {"enableJourney","Enable Journey"},{"autoJourney","Auto Journey"},{"autoTrackQuests","Auto-track picked up quests"},
        {"autoStartOnPickup","Picking up a quest starts the Journey"},{"showAllJourneyWaypoints","Minimap trail waypoints"},
        {"useMapWise","Use MapWise"},{"useQuestieDB","Use QuestieDB"},{"enablePath","Enable Path"}}},
    {"Map",{{"enableMarkers","Enable map markers"},{"autoShareMarkers","Auto-share new markers to party"}}},
    {"Social",{{"acceptFriends","Auto-accept invites: friends"},{"acceptGuild","Auto-accept invites: guild"},
        {"noParty","Decline party invites from strangers"},{"noGuild","Decline guild invites from strangers"},
        {"noDuel","Decline duels from strangers"},{"noTrade","Decline trades from strangers"},
        {"noWhisper","Hide whispers from strangers"}},store="social"},
}

local function Quests() EtherealUIDB.quests=EtherealUIDB.quests or {}; return EtherealUIDB.quests end
local function Social() EtherealUIDB.social=EtherealUIDB.social or {}; return EtherealUIDB.social end

function EtherealUI:RefreshSettings()
    for _,c in ipairs(checks) do
        local value
        if c.store=="social" then value=Social()[c.key] elseif c.store=="quests" then value=Quests()[c.key] else value=self:GetConfig(c.key) end
        c.box:SetChecked(value and true or false)
    end
end

local function ShowTab(n)
    for i,page in ipairs(pages) do
        if i==n then page:Show(); tabs[i]:LockHighlight() else page:Hide(); tabs[i]:UnlockHighlight() end
    end
end

local function Button(parent,text,w,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,24); b:SetText(text); b:SetScript("OnClick",fn); return b
end

local function CreatePanel()
    panel=CreateFrame("Frame","EtherealUISettingsPanel",UIParent,"BackdropTemplate")
    panel:SetSize(420,500); panel:SetPoint("CENTER",UIParent,"CENTER",0,40); panel:SetFrameStrata("HIGH")
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    panel:SetScript("OnShow",function() EtherealUI:RefreshSettings() end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffEtherealUI Settings|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    local width=math.floor((420-28-4*#TABS)/(#TABS+1)) -- room for UI Scale in the row
    for i,tab in ipairs(TABS) do
        tabs[i]=Button(panel,tab[1],width,function() ShowTab(i) end)
        tabs[i]:SetPoint("TOPLEFT",panel,"TOPLEFT",14+(i-1)*(width+4),-40)
        local page=CreateFrame("Frame",nil,panel)
        page:SetPoint("TOPLEFT",panel,"TOPLEFT",14,-72); page:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-14,48)
        pages[i]=page
        for row,option in ipairs(tab[2]) do
            local key,label,store=option[1],option[2],option[3] or tab.store
            local box=CreateFrame("CheckButton",nil,page,"UICheckButtonTemplate")
            box:SetPoint("TOPLEFT",page,"TOPLEFT",6,-(row-1)*30)
            local text=page:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            text:SetPoint("LEFT",box,"RIGHT",4,0); text:SetText(label)
            box:SetScript("OnClick",function(s)
                local on=s:GetChecked() and true or false
                if store=="social" then Social()[key]=on; return end
                if store=="quests" then
                    Quests()[key]=on or nil
                    if EtherealUI.RefreshQuestsUI then EtherealUI:RefreshQuestsUI() end
                    return
                end
                EtherealUI:SetConfig(key,on)
                if key=="enableJourney" and not on and EtherealUI.EndJourney then EtherealUI:EndJourney(false) end
            end)
            checks[#checks+1]={box=box,key=key,store=store}
        end
    end
    local reset=Button(panel,"Reset Defaults",130,function()
        for _,o in ipairs(TABS[3][2]) do Social()[o[1]]=nil end
        Quests().simple=nil
        EtherealUI:ResetConfig()
    end)
    reset:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",14,14)
    local positions=Button(panel,"Reset UI Positions",150,function() EtherealUI:ResetUIPositions() end)
    positions:SetPoint("LEFT",reset,"RIGHT",8,0)
    local custom=Button(panel,"Buttons",96,function() if EtherealUI.ToggleButtonsUI then EtherealUI:ToggleButtonsUI() end end)
    custom:SetPoint("LEFT",positions,"RIGHT",8,0)
    local scale=Button(panel,"UI Scale",width,function() if EtherealUI.ToggleScaleUI then EtherealUI:ToggleScaleUI() end end)
    scale:SetPoint("TOPLEFT",panel,"TOPLEFT",14+#TABS*(width+4),-40)
    -- same as typing /reload
    local reload=Button(panel,"Reload UI",90,function()
        if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
    end)
    reload:SetPoint("TOPLEFT",panel,"TOPLEFT",10,-10)
    ShowTab(1); panel:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames,"EtherealUISettingsPanel") end -- Esc closes it
    EtherealUI.optionsPanel=panel
end

function EtherealUI:OpenSettings()
    if not panel then CreatePanel() end
    if panel:IsShown() then panel:Hide() else panel:Show(); self:RefreshSettings() end
end
EtherealUI.ToggleSettings=function(self) self:OpenSettings() end

function EtherealUI:CreateSettings()
    if not panel then CreatePanel() end
end
