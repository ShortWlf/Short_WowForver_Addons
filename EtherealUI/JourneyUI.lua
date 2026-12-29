-- EtherealUI Journey UI section
EtherealUI=EtherealUI or {}
local panel, statusText, startBtn
local listContent,emptyText
local listRows,openInfo={},{}

-- Scrolling quest list with an Info button on each quest
local function RefreshList()
    if not listContent then return end
    local list=EtherealUI.journey.list
    local width=math.max(200,panel:GetWidth()-52)
    listContent:SetWidth(width)
    local y=0
    for i,q in ipairs(list) do
        local row=listRows[i]
        if not row then
            row=CreateFrame("Frame",nil,listContent)
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.label:SetPoint("TOPLEFT",row,"TOPLEFT",0,-5); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
            row.info=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
            row.info:SetSize(48,18); row.info:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,-1)
            row.info:SetScript("OnClick",function()
                openInfo[row.questID]=not openInfo[row.questID] or nil
                RefreshList()
            end)
            row.detail=row:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
            row.detail:SetPoint("TOPLEFT",row,"TOPLEFT",10,-22); row.detail:SetJustifyH("LEFT"); row.detail:SetWordWrap(true)
            listRows[i]=row
        end
        row.questID=q.questID
        row.label:SetWidth(width-54); row.detail:SetWidth(width-12)
        row.label:SetText(i..". "..q.title..(q.isComplete and " |cff00ff00[Turn In]|r" or "")..(q.pickedUp and " [new]" or ""))
        local open=openInfo[q.questID]
        row.info:SetText(open and "Close" or "Info")
        row.detail:SetText(open and EtherealUI.QuestDetails and EtherealUI:QuestDetails(q.questID,q.logIndex) or "")
        local h=open and (22+(row.detail:GetStringHeight() or 0)+6) or 22
        row:SetSize(width,h); row:ClearAllPoints(); row:SetPoint("TOPLEFT",listContent,"TOPLEFT",0,-y)
        row:Show(); y=y+h+2
    end
    for i=#list+1,#listRows do listRows[i]:Hide() end
    listContent:SetHeight(math.max(1,y))
    if #list==0 then emptyText:Show() else emptyText:Hide() end
end

function EtherealUI:RefreshJourneyUI()
    if not panel then return end
    local j=self.journey
    if statusText then
        if j.active and j.current then statusText:SetText("|cff00ff00Journey Active|r via "..tostring(j.via or "waypoint").."\nNext: "..j.current.title..(j.current.objective and ("\n"..j.current.objective) or ""))
        elseif j.active then statusText:SetText("|cff00ff00Journey Active|r\nNo tracked quest waypoint yet")
        else statusText:SetText("Journey not started\nTrack quests, then Start Journey") end
    end
    if startBtn then startBtn:SetText(j.active and "End Journey" or "Start Journey") end
    RefreshList()
end

local function SaveJourneyPanel()
    if not panel then return end
    local pt,_,rp,x,y=panel:GetPoint()
    EtherealUIDB.journeyPanel={shown=panel:IsShown(),point=pt,relPoint=rp,x=x,y=y,width=panel:GetWidth(),height=panel:GetHeight()}
    if EtherealUI.config then EtherealUI.config.showJourneyUI=panel:IsShown() end
end
EtherealUI.SaveJourneyPanel=SaveJourneyPanel
function EtherealUI:ShowJourneyUI() if panel then panel:Show(); SaveJourneyPanel(); self:RebuildJourney() end end
function EtherealUI:HideJourneyUI() if panel then panel:Hide(); SaveJourneyPanel() end end
function EtherealUI:ToggleJourneyUI() if panel then if panel:IsShown() then self:HideJourneyUI() else self:ShowJourneyUI() end end end

function EtherealUI:CreateJourneyUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIJourneyPanel",UIParent,"BackdropTemplate")
    panel:SetSize(300,360); panel:SetPoint("CENTER",UIParent,"CENTER",260,0)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end); panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing(); SaveJourneyPanel() end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffEtherealUI Journey|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() EtherealUI:HideJourneyUI() end)
    statusText=panel:CreateFontString(nil,"OVERLAY","GameFontNormalSmall"); statusText:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-46); statusText:SetWidth(268); statusText:SetJustifyH("LEFT")
    startBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); startBtn:SetSize(130,26); startBtn:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-105); startBtn:SetText("Start Journey")
    startBtn:SetScript("OnClick",function() if EtherealUI.journey.active then EtherealUI:StopJourney() else EtherealUI:StartJourney() end end)
    local nextBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); nextBtn:SetSize(110,26); nextBtn:SetPoint("LEFT",startBtn,"RIGHT",8,0); nextBtn:SetText("Next Quest")
    nextBtn:SetScript("OnClick",function() EtherealUI:JourneyNext() end)
    local clearBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); clearBtn:SetSize(130,26); clearBtn:SetPoint("TOPLEFT",startBtn,"BOTTOMLEFT",0,-6); clearBtn:SetText("Clear Tracks")
    clearBtn:SetScript("OnClick",function() EtherealUI:ClearTracks() end)
    local newBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); newBtn:SetSize(110,26); newBtn:SetPoint("LEFT",clearBtn,"RIGHT",8,0); newBtn:SetText("New Journey")
    newBtn:SetScript("OnClick",function() EtherealUI:NewJourney() end)
    local rebuildBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate"); rebuildBtn:SetSize(130,24); rebuildBtn:SetPoint("TOPLEFT",clearBtn,"BOTTOMLEFT",0,-6); rebuildBtn:SetText("Rebuild Journey")
    rebuildBtn:SetScript("OnClick",function() EtherealUI:RebuildJourney(true) end)
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-203)
    scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-34,22)
    listContent=CreateFrame("Frame",nil,scroll); listContent:SetSize(248,1); scroll:SetScrollChild(listContent)
    emptyText=panel:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    emptyText:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-207); emptyText:SetText("No tracked / picked up quests")
    panel:SetResizable(true)
    if panel.SetResizeBounds then panel:SetResizeBounds(280,360,600,700) end
    local grip=CreateFrame("Button",nil,panel); grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-2,2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight"); grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown",function() panel:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp",function() panel:StopMovingOrSizing(); SaveJourneyPanel() end)
    panel:SetScript("OnSizeChanged",function(s,w,h)
        if statusText then statusText:SetWidth(math.max(100,w-32)) end
        RefreshList()
    end)
    -- Restore remembered position/size/shown. No save yet = hidden by default.
    local s=EtherealUIDB.journeyPanel
    if s then
        if s.width and s.height then panel:SetSize(math.max(280,s.width),math.max(360,s.height)) end
        if s.point then panel:ClearAllPoints(); panel:SetPoint(s.point,UIParent,s.relPoint or s.point,s.x or 0,s.y or 0) end
        if s.shown then panel:Show() else panel:Hide() end
    else
        panel:Hide()
        EtherealUIDB.journeyPanel={shown=false}
        if self.config then self.config.showJourneyUI=false end
    end
    self.journeyPanel=panel
    -- Main buttons: Journey (active), Path + GPS + Target (grayed out)
    -- Row is laid out from frame width so buttons never fall outside the UI.
    if self.frame and not self.journeyButton then
        local function MainBtn(text,enabled)
            local b=CreateFrame("Button",nil,self.frame,"UIPanelButtonTemplate")
            b:SetSize(52,20); b:SetText(text)
            if not enabled then b:Disable() end
            return b
        end
        local b=MainBtn("Journey",true)
        b:SetScript("OnClick",function() EtherealUI:ToggleJourneyUI() end); self.journeyButton=b
        self.pathButton=MainBtn("Path",true)
        self.pathButton:SetScript("OnClick",function() EtherealUI:TogglePathUI() end)
        self.partyButton=MainBtn("Party",true)
        self.partyButton:SetScript("OnClick",function() EtherealUI:TogglePartyUI() end)
        self.questsButton=MainBtn("Quests",true)
        self.questsButton:SetScript("OnClick",function() EtherealUI:ToggleQuestsUI() end)
        self.gpsButton=MainBtn("GPS",true)
        self.gpsButton:SetScript("OnClick",function() EtherealUI:ToggleGPSUI() end)
        self.targetButton=MainBtn("Combat",true)
        self.targetButton:SetScript("OnClick",function() EtherealUI:ToggleCombatUI() end)
        self.socialButton=MainBtn("Social",true)
        self.socialButton:SetScript("OnClick",function() EtherealUI:ToggleSocialUI() end)
        local function HeroBtn(text,fn)
            local b=MainBtn(text,true); b:SetScript("OnClick",function() EtherealUI[fn](EtherealUI) end); return b
        end
        self.friendsButton=HeroBtn("Friends","ToggleFriendsUI")
        self.guildButton=HeroBtn("Guild","ToggleGuildUI")
        self.hotkeysButton=HeroBtn("Hotkeys","ToggleHotkeysUI")
        self.waypointsButton=HeroBtn("Waypoints","ToggleWaypointsUI")
        self.characterButton=HeroBtn("Character","ToggleCharacterUI")
        self.loadoutsButton=HeroBtn("Loadouts","ToggleLoadoutsUI")
        self.idleButton=HeroBtn("Idle","ToggleIdleUI")
        -- To add a feature later, put its button in a category. Its menu grows to fit.
        local groups={
            {"Adventure",{self.journeyButton,self.questsButton,self.pathButton,self.waypointsButton}},
            {"Team",{self.partyButton,self.gpsButton,self.targetButton}},
            {"Social",{self.friendsButton,self.guildButton,self.socialButton,self.hotkeysButton}},
            {"Hero",{self.characterButton,self.loadoutsButton,self.idleButton}},
        }
        self.socialButton:SetText("Invites")
        local main=self.frame
        local function CloseMenus()
            for _,g in ipairs(groups) do g.menu:Hide() end
        end
        for _,g in ipairs(groups) do
            local menu=CreateFrame("Frame",nil,main,"BackdropTemplate")
            menu:SetFrameStrata("DIALOG"); menu:EnableMouse(true); menu:SetClampedToScreen(true)
            menu:SetSize(136,#g[2]*26+36)
            menu:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
            menu:Hide(); g.menu=menu
            for i,btn in ipairs(g[2]) do
                btn:SetParent(menu); btn:ClearAllPoints(); btn:SetSize(116,22)
                btn:SetPoint("TOP",menu,"TOP",0,-29-(i-1)*26)
                btn:HookScript("OnClick",CloseMenus)
            end
            local x=CreateFrame("Button",nil,menu,"UIPanelCloseButton")
            x:SetSize(24,24); x:SetPoint("TOPRIGHT",menu,"TOPRIGHT",-2,-2)
            x:SetScript("OnClick",function() menu:Hide() end)
            g.button=MainBtn(g[1],true)
            g.button:SetScript("OnClick",function()
                local show=not menu:IsShown()
                CloseMenus()
                if show then menu:Show() end
            end)
        end
        -- red button matching the minimize button, with a gear on it
        self.settingsButton=CreateFrame("Button",nil,main,"UIPanelButtonTemplate")
        self.settingsButton:SetSize(22,22); self.settingsButton:SetPoint("TOPLEFT",main,"TOPLEFT",6,-6)
        local gear=self.settingsButton:CreateTexture(nil,"OVERLAY")
        gear:SetSize(14,14); gear:SetPoint("CENTER",self.settingsButton,"CENTER",0,0)
        gear:SetTexture("Interface\\Buttons\\UI-OptionsButton")
        gear:SetDesaturated(true) -- silver gear; remove this line for gold
        self.settingsButton:SetScript("OnClick",function() CloseMenus(); EtherealUI:OpenSettings() end)
        -- small text so four buttons fit on one row
        local row={}
        for _,g in ipairs(groups) do row[#row+1]=g.button end
        for _,btn in ipairs(row) do
            btn:SetNormalFontObject("GameFontNormalSmall"); btn:SetHighlightFontObject("GameFontHighlightSmall")
        end
        local function LayoutButtons()
            local inset,gap=8,3
            local bw=math.floor((main:GetWidth()-inset*2-gap*(#row-1))/#row)
            for i,btn in ipairs(row) do
                btn:ClearAllPoints(); btn:SetSize(bw,20)
                btn:SetPoint("BOTTOMLEFT",main,"BOTTOMLEFT",inset+(i-1)*(bw+gap),7)
            end
            -- each menu sits above the whole main window, centered on its button
            for i,g in ipairs(groups) do
                g.menu:ClearAllPoints()
                g.menu:SetPoint("BOTTOM",main,"TOPLEFT",inset+(i-1)*(bw+gap)+bw/2,4)
            end
        end
        if main.SetResizeBounds then main:SetResizeBounds(260,70,500,300) end
        main:SetHeight(70) -- compact size
        if not EtherealUIDB.compactMain then EtherealUIDB.compactMain=true; main:SetWidth(260) end -- narrow once, then keep your width
        main:HookScript("OnHide",CloseMenus)
        EtherealUI.LayoutMainButtons=LayoutButtons
        self.frame:SetScript("OnSizeChanged",function() LayoutButtons() end)
        LayoutButtons()
    end
    self:RefreshJourneyUI()
end
