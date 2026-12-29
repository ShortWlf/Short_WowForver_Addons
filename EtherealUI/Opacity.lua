-- EtherealUI Opacity: a gear on our windows to make their background see-through
EtherealUI=EtherealUI or {}

-- add a frame name here to give another window a gear
local WINDOWS={"EtherealUIQuestsPanel","EtherealUIJourneyPanel","EtherealUIPartyPanel","EtherealUIGPSPanel","EtherealUIMarkersPanel","EtherealUIPathPanel","EtherealUITracker","EtherealUIWaypointsPanel"}
local done={}
local function DB() EtherealUIDB.opacity=EtherealUIDB.opacity or {}; return EtherealUIDB.opacity end

local function Apply(panel,name)
    local a=(DB()[name] or 100)/100
    panel:SetBackdropColor(1,1,1,a) -- only the background and border fade; text stays solid
    panel:SetBackdropBorderColor(1,1,1,math.max(a,0.3))
end

local function Attach(name)
    local panel=_G[name]
    if not panel or done[name] then return end
    done[name]=true
    local gear=CreateFrame("Button",nil,panel)
    gear:SetSize(18,18); gear:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-36,-11)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton","ADD")

    local box=CreateFrame("Frame",nil,panel,"BackdropTemplate")
    box:SetSize(180,62); box:SetPoint("BOTTOMRIGHT",panel,"TOPRIGHT",0,2)
    box:SetFrameStrata("DIALOG"); box:EnableMouse(true); box:SetClampedToScreen(true)
    box:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    local label=box:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); label:SetPoint("TOPLEFT",box,"TOPLEFT",14,-13)
    local close=CreateFrame("Button",nil,box,"UIPanelCloseButton"); close:SetSize(24,24); close:SetPoint("TOPRIGHT",box,"TOPRIGHT",-2,-2)
    local s=CreateFrame("Slider",nil,box,"BackdropTemplate")
    s:SetOrientation("HORIZONTAL"); s:SetSize(150,16); s:SetPoint("BOTTOM",box,"BOTTOM",0,12)
    s:SetBackdrop({bgFile="Interface\\Buttons\\UI-SliderBar-Background",edgeFile="Interface\\Buttons\\UI-SliderBar-Border",tile=true,tileSize=8,edgeSize=8,insets={left=3,right=3,top=6,bottom=6}})
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(0,100); s:SetValueStep(5); s:SetObeyStepOnDrag(true)
    s:SetScript("OnValueChanged",function(_,v)
        v=math.floor(v/5+0.5)*5
        DB()[name]=v; label:SetText("Background: "..v.."%"); Apply(panel,name)
    end)
    s:SetValue(DB()[name] or 100); label:SetText("Background: "..(DB()[name] or 100).."%")
    box:Hide()
    gear:SetScript("OnClick",function() if box:IsShown() then box:Hide() else box:Show() end end)
    Apply(panel,name)
end

local function AttachAll()
    for _,name in ipairs(WINDOWS) do Attach(name) end
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function()
    -- some windows are only built when first opened
    for _,fn in ipairs({"ToggleJourneyUI","TogglePathUI","ToggleQuestsUI","TogglePartyUI","ToggleGPSUI","ToggleMarkersUI","ToggleWaypointsUI"}) do
        if EtherealUI[fn] then hooksecurefunc(EtherealUI,fn,AttachAll) end
    end
    C_Timer.After(1,AttachAll)
end)
