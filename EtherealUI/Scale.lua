-- EtherealUI UI Scale: resize our windows (and everything in them) with sliders
EtherealUI=EtherealUI or {}
local window,sliders=nil,{}

-- {saved key, slider label, frame names}. New panels only need adding here.
local GROUPS={
    {"all","ALL EtherealUI"},
    {"main","Main window",{"EtherealUIFrame"}},
    {"journey","Journey and Path",{"EtherealUIJourneyPanel","EtherealUIPathPanel"}},
    {"quests","Quests",{"EtherealUIQuestsPanel","EtherealUIWaypointsPanel"}},
    {"team","Party and GPS",{"EtherealUIPartyPanel","EtherealUIGPSPanel"}},
    {"markers","Markers",{"EtherealUIMarkersPanel"}},
    {"combat","Combat windows",{"EtherealUICombatPanel","EtherealUITargetPanel","EtherealUIMarkingPanel"}},
    {"social","Social windows",{"EtherealUISocialPanel","EtherealUIFriendsList","EtherealUIGuildList","EtherealUIHotkeyPanel"}},
    {"hero","Hero windows",{"EtherealUIHeroCharacter","EtherealUIHeroLoadouts","EtherealUIHeroIdle","EtherealUITracker"}},
    {"settings","Settings and Button maker",{"EtherealUISettingsPanel","EtherealUIButtonsPanel"}},
    {"custom","Your on-screen buttons",{}},
}
local function DB() EtherealUIDB.scale=EtherealUIDB.scale or {}; return EtherealUIDB.scale end
local function Value(key) return DB()[key] or 1 end

local function Set(frame,scale)
    -- windows holding secure buttons can't change during combat
    if frame and not (InCombatLockdown() and frame.IsProtected and frame:IsProtected()) then frame:SetScale(scale) end
end

function EtherealUI:ApplyScale()
    if not EtherealUIDB then return end
    local all=Value("all")
    for i=2,#GROUPS do
        local key,names=GROUPS[i][1],GROUPS[i][3]
        for _,name in ipairs(names) do Set(_G[name],all*Value(key)) end
    end
    local i=1
    while _G["EtherealUIButton"..i] do Set(_G["EtherealUIButton"..i],all*Value("custom")); i=i+1 end
end

local function Create()
    window=CreateFrame("Frame","EtherealUIScalePanel",UIParent,"BackdropTemplate")
    window:SetSize(380,90+(#GROUPS+2)*30); window:SetPoint("CENTER",UIParent,"CENTER",-260,0); window:SetFrameStrata("DIALOG")
    window:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    window:SetMovable(true); window:EnableMouse(true); window:RegisterForDrag("LeftButton"); window:SetClampedToScreen(true)
    window:SetScript("OnDragStart",function(s) s:StartMoving() end)
    window:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local title=window:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",window,"TOP",0,-14); title:SetText("|cff9d7bffUI Scale|r")
    local close=CreateFrame("Button",nil,window,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",window,"TOPRIGHT",-4,-4)
    for i,g in ipairs(GROUPS) do
        local key,y=g[1],-46-(i-1)*30
        local label=window:CreateFontString(nil,"OVERLAY",i==1 and "GameFontNormalSmall" or "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT",window,"TOPLEFT",16,y); label:SetText(g[2])
        local percent=window:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        percent:SetPoint("TOPRIGHT",window,"TOPRIGHT",-16,y)
        local s=CreateFrame("Slider",nil,window,"BackdropTemplate")
        s:SetOrientation("HORIZONTAL"); s:SetSize(150,16); s:SetPoint("TOPLEFT",window,"TOPLEFT",170,y+2)
        s:SetBackdrop({bgFile="Interface\\Buttons\\UI-SliderBar-Background",edgeFile="Interface\\Buttons\\UI-SliderBar-Border",tile=true,tileSize=8,edgeSize=8,insets={left=3,right=3,top=6,bottom=6}})
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        s:SetMinMaxValues(60,150); s:SetValueStep(5); s:SetObeyStepOnDrag(true)
        s:SetScript("OnValueChanged",function(_,v)
            v=math.floor(v/5+0.5)*5
            DB()[key]=v/100; percent:SetText(v.."%"); EtherealUI:ApplyScale()
        end)
        s:SetValue(Value(key)*100); percent:SetText(math.floor(Value(key)*100+0.5).."%")
        sliders[key]=s
    end
    -- width and height on their own, for windows whose contents can stretch
    local function SizeSlider(n,text,low,high,get,set,default)
        local y=-46-(#GROUPS+n-1)*30
        local label=window:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        label:SetPoint("TOPLEFT",window,"TOPLEFT",16,y); label:SetText(text)
        local amount=window:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        amount:SetPoint("TOPRIGHT",window,"TOPRIGHT",-16,y)
        local s=CreateFrame("Slider",nil,window,"BackdropTemplate")
        s:SetOrientation("HORIZONTAL"); s:SetSize(150,16); s:SetPoint("TOPLEFT",window,"TOPLEFT",170,y+2)
        s:SetBackdrop({bgFile="Interface\\Buttons\\UI-SliderBar-Background",edgeFile="Interface\\Buttons\\UI-SliderBar-Border",tile=true,tileSize=8,edgeSize=8,insets={left=3,right=3,top=6,bottom=6}})
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        s:SetMinMaxValues(low,high); s:SetValueStep(10); s:SetObeyStepOnDrag(true)
        local function show() local v=math.floor(get()+0.5); amount:SetText(v) end
        s:SetValue(get()); show()
        s:SetScript("OnValueChanged",function(_,v,byUser) if byUser then set(math.floor(v/10+0.5)*10); show() end end)
        window:HookScript("OnShow",function() s:SetValue(get()); show() end) -- follow corner dragging
        sliders["size"..n]={SetValue=function() set(default); s:SetValue(default); show() end}
    end
    if EtherealUI.GetQuestsSize then
        SizeSlider(1,"Quests width",360,760,function() return (EtherealUI:GetQuestsSize()) end,function(v) EtherealUI:SetQuestsSize(v,nil) end,500)
        SizeSlider(2,"Quests height",250,700,function() return (select(2,EtherealUI:GetQuestsSize())) end,function(v) EtherealUI:SetQuestsSize(nil,v) end,400)
    end
    local reset=CreateFrame("Button",nil,window,"UIPanelButtonTemplate")
    reset:SetSize(130,24); reset:SetPoint("BOTTOM",window,"BOTTOM",0,12); reset:SetText("Reset sizes")
    reset:SetScript("OnClick",function() for _,s in pairs(sliders) do s:SetValue(100) end end)
    window:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames,"EtherealUIScalePanel") end
end

function EtherealUI:ToggleScaleUI()
    if not window then Create() end
    if window:IsShown() then window:Hide() else window:Show() end
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        -- windows are built the first time they open, so rescale after any of these run
        for _,name in ipairs({"ToggleJourneyUI","TogglePathUI","ToggleQuestsUI","TogglePartyUI","ToggleGPSUI","ToggleMarkersUI","ToggleCombatUI",
            "ToggleTargetUI","ToggleMarkingUI","ToggleSocialUI","ToggleFriendsUI","ToggleGuildUI","ToggleHotkeysUI","ToggleCharacterUI",
            "ToggleLoadoutsUI","ToggleIdleUI","ToggleWaypointsUI","ToggleButtonsUI","OpenSettings","ApplyButtons"}) do
            if EtherealUI[name] then hooksecurefunc(EtherealUI,name,function() EtherealUI:ApplyScale() end) end
        end
        C_Timer.After(1,function() EtherealUI:ApplyScale() end)
    else
        EtherealUI:ApplyScale()
    end
end)
