-- EtherealUI Quests: every quest in your log, with + / - to track or untrack
EtherealUI=EtherealUI or {}
local panel,content,countText,queued
local rows={}
local confirmID -- quest waiting for a second click on Drop
local function DB() EtherealUIDB.quests=EtherealUIDB.quests or {}; return EtherealUIDB.quests end

local function Tracked(qid)
    if C_QuestLog.GetQuestWatchType then return C_QuestLog.GetQuestWatchType(qid)~=nil end
    return C_QuestLog.IsQuestWatched and C_QuestLog.IsQuestWatched(qid) or false
end

local function Toggle(qid)
    local q=EtherealUIDB.quests
    if q and q.hidden and not Tracked(qid) then q.hidden[qid]=nil end -- tracking a hidden quest unhides it
    if InCombatLockdown() then print("|cff9d7bff[EtherealUI Quests]|r Change tracking after combat."); return end
    if Tracked(qid) then
        C_QuestLog.RemoveQuestWatch(qid)
        if EtherealUI.ForgetQuest then EtherealUI:ForgetQuest(qid); EtherealUI:QueueJourneyRebuild() end
    elseif C_QuestLog.AddQuestWatch(qid)==false then
        print("|cff9d7bff[EtherealUI Quests]|r Couldn't track that quest. Your tracker may be full.")
    end
    EtherealUI:QueueQuestsRefresh()
end

-- Some game calls act on the "selected" quest, so select it and then put the old one back
local function WithSelected(qid,fn)
    local previous=C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
    C_QuestLog.SetSelectedQuest(qid)
    fn()
    if previous and previous~=0 then C_QuestLog.SetSelectedQuest(previous) end
end

local function CanShare(qid)
    return IsInGroup() and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(qid) or false
end

local function CanDrop(qid)
    if C_QuestLog.CanAbandonQuest then return C_QuestLog.CanAbandonQuest(qid) end
    return true
end

local function Share(qid)
    if not CanShare(qid) then return end
    WithSelected(qid,function() QuestLogPushQuest() end)
end

local function Drop(qid)
    if confirmID~=qid then -- first click only asks
        confirmID=qid
        C_Timer.After(4,function() if confirmID==qid then confirmID=nil; EtherealUI:RefreshQuestsUI() end end)
        EtherealUI:RefreshQuestsUI()
        return
    end
    confirmID=nil
    WithSelected(qid,function() C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest() end)
    EtherealUI:QueueQuestsRefresh()
end

-- Addons can't open a browser, so show the link in a box, ready to copy
local linkBox
local function ShowLink(qid)
    if not linkBox then
        linkBox=CreateFrame("Frame",nil,panel,"BackdropTemplate")
        linkBox:SetSize(380,104); linkBox:SetPoint("TOP",panel,"BOTTOM",0,-4)
        linkBox:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
        linkBox:EnableMouse(true); linkBox:SetClampedToScreen(true)
        local hint=linkBox:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        hint:SetPoint("TOP",linkBox,"TOP",0,-16); hint:SetText("Press Ctrl+C to copy, then paste into your browser")
        local edit=CreateFrame("EditBox",nil,linkBox,"InputBoxTemplate")
        edit:SetSize(340,20); edit:SetPoint("BOTTOM",linkBox,"BOTTOM",0,18); edit:SetAutoFocus(false)
        edit:SetScript("OnEscapePressed",function(s) s:ClearFocus(); linkBox:Hide() end)
        edit:SetScript("OnEnterPressed",function(s) s:ClearFocus(); linkBox:Hide() end)
        local close=CreateFrame("Button",nil,linkBox,"UIPanelCloseButton")
        close:SetPoint("TOPRIGHT",linkBox,"TOPRIGHT",-2,-2)
        linkBox.edit=edit
        linkBox.title=linkBox:CreateFontString(nil,"OVERLAY","GameFontNormal")
        linkBox.title:SetPoint("TOP",linkBox,"TOP",0,-34); linkBox.title:SetWidth(350); linkBox.title:SetWordWrap(false)
        -- close after copying, so an old link is never left sitting there
        edit:SetScript("OnKeyUp",function(_,key) if key=="C" and IsControlKeyDown() then edit:ClearFocus(); linkBox:Hide() end end)
    end
    linkBox:Show()
    local name=C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid) or "Quest"
    linkBox.title:SetText(name.." (ID "..qid..")")
    linkBox.edit:ClearFocus(); linkBox.edit:SetText("")
    linkBox.edit:SetText("https://www.wowhead.com/forever/quest="..qid)
    linkBox.edit:SetCursorPosition(0)
    linkBox.edit:SetFocus(); linkBox.edit:HighlightText()
end

-- Goal text plus progress for one quest
local function Details(qid,logIndex)
    local lines={}
    if GetQuestLogQuestText then
        local ok,_,goal=pcall(GetQuestLogQuestText,logIndex)
        if ok and goal and goal~="" then lines[1]=goal end
    end
    local objectives=C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid)
    for _,o in ipairs(objectives or {}) do
        if o.text and o.text~="" then
            lines[#lines+1]=(o.finished and "|cff00ff00- " or "|cffffffff- ")..o.text.."|r"
        end
    end
    return table.concat(lines,"\n")
end

-- Rows have different heights, so stack them one under another
local function Stack(count)
    local y=0
    for i=1,count do
        local row=rows[i]
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",content,"TOPLEFT",0,-y)
        local text=row.detail:GetText()
        local base=row.base or 24
        local h=(text and text~="") and (base+(row.detail:GetStringHeight() or 0)+6) or base
        row:SetHeight(h); y=y+h+2
    end
    content:SetHeight(math.max(1,y))
end

-- Stretch the rows to match the window width
local NARROW=420 -- below this, buttons move to a second line
local function LayoutRow(row,width)
    row:SetWidth(width)
    row.fold:SetWidth(width-60)
    row.detail:SetWidth(width-46)
    row.only:ClearAllPoints(); row.only:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,-1)
    local buttons={row.hide,row.info,row.web,row.share,row.drop}
    for _,b in ipairs(buttons) do b:ClearAllPoints() end
    if width<NARROW then
        local x=42
        for _,b in ipairs(buttons) do
            if not (b==row.hide and DB().simple) then
                b:SetPoint("TOPLEFT",row,"TOPLEFT",x,-23)
                x=x+(b:GetWidth() or 46)+3
            end
        end
    else
        row.drop:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,-1)
        row.share:SetPoint("TOPRIGHT",row,"TOPRIGHT",-42,-1)
        row.web:SetPoint("TOPRIGHT",row,"TOPRIGHT",-90,-1)
        row.info:SetPoint("TOPRIGHT",row,"TOPRIGHT",-130,-1)
        row.hide:SetPoint("TOPRIGHT",row,"TOPRIGHT",-186,-1)
    end
end

local function Layout()
    if not content then return end
    local width=panel:GetWidth()-56
    content:SetWidth(width)
    for _,row in ipairs(rows) do LayoutRow(row,width) end
    EtherealUI:QueueQuestsRefresh() -- text rewraps, so restack
end

local function Row(i)
    if rows[i] then return rows[i] end
    local row=CreateFrame("Frame",nil,content); row:SetSize(344,22)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(i-1)*24)
    row.btn=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
    row.btn:SetSize(22,22); row.btn:SetPoint("TOPLEFT",row,"TOPLEFT",16,0)
    row.bar=row:CreateTexture(nil,"BACKGROUND"); row.bar:SetAllPoints(row) -- shading behind section titles
    row.icon=row:CreateTexture(nil,"ARTWORK"); row.icon:SetSize(14,14)
    row.btn:SetScript("OnClick",function(s) if s.questID then Toggle(s.questID) end end)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.label:SetPoint("TOPLEFT",row,"TOPLEFT",28,-5)
    row.detail=row:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    row.detail:SetPoint("TOPLEFT",row,"TOPLEFT",42,-24); row.detail:SetJustifyH("LEFT"); row.detail:SetWordWrap(true); row.label:SetWidth(186)
    row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
    local function Small(text,x,w,fn)
        local b=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
        b:SetSize(w,20); b:SetPoint("LEFT",row,"LEFT",x,0); b:SetText(text)
        b:SetScript("OnClick",function() if row.btn.questID then fn(row.btn.questID) end end)
        return b
    end
    row.web=Small("Web",216,38,ShowLink)
    row.info=Small("Details",0,54,function(qid)
        local d=DB(); d.details=d.details or {}
        d.details[qid]=not d.details[qid] or nil
        EtherealUI:RefreshQuestsUI()
    end)
    row.hide=Small("Hide",0,52,function(qid)
        if InCombatLockdown() then print("|cff9d7bff[EtherealUI Quests]|r Change tracking after combat."); return end
        local d=DB(); d.hidden=d.hidden or {}
        local was=d.hidden[qid]
        if was then -- unhide, and track again if it was tracked before
            d.hidden[qid]=nil
            if was=="tracked" then C_QuestLog.AddQuestWatch(qid) end
            EtherealUI:QueueQuestsRefresh()
        else
            d.hidden[qid]=Tracked(qid) and "tracked" or "untracked"
            if Tracked(qid) then Toggle(qid) else EtherealUI:QueueQuestsRefresh() end
        end
    end)
    row.share=Small("Share",256,46,Share)
    row.drop=Small("Drop",304,40,Drop)
    -- zone header controls: click the name to fold it, "Only" folds every other zone
    row.fold=CreateFrame("Button",nil,row); row.fold:SetSize(260,20); row.fold:SetPoint("TOPLEFT",row,"TOPLEFT",0,0)
    row.fold:SetScript("OnClick",function(s) DB().focus=nil; local c=DB().collapsed; c[s.zone]=not c[s.zone] or nil; EtherealUI:RefreshQuestsUI() end)
    row.only=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
    row.only:SetSize(52,20); row.only:SetText("Only")
    row.only:SetPoint("TOPRIGHT",row,"TOPRIGHT",0,-1)
    row.only:SetScript("OnClick",function(s)
        local c=DB().collapsed
        local area=s.zone:match("|(.+)$")
        if not area then return end
        local d=DB()
        if d.focus==area then -- "Show All": back to normal (Hidden stays folded)
            d.focus=nil; d.collapsed={["s:hidden"]=true}
        else
            d.focus=area; d.collapsed={}
            c=d.collapsed
            local has={} -- sections that contain this area
            for _,key in ipairs(EtherealUI.questAreas or {}) do
                local section,name=key:match("^(.-)|(.+)$")
                if name==area then has[section]=true else c[key]=true end
            end
            -- fold every section that has nothing from this area
            for _,section in ipairs(EtherealUI.questZones or {}) do
                if not section:find("|",1,true) and not has[section] then c[section]=true end
            end
        end
        EtherealUI:RefreshQuestsUI()
    end)
    row.fold:Hide(); row.only:Hide()
    rows[i]=row; LayoutRow(row,panel:GetWidth()-56); return row
end

-- Fill one quest line
local function QuestRow(n,q,isHidden)
    local d=DB()
    local row=Row(n); row.fold:Hide(); row.only:Hide()
    local on=Tracked(q.questID)
    local open=d.details and d.details[q.questID]
    row.label:SetFontObject("GameFontHighlightSmall") -- rows are reused, so reset the size
    local w=panel:GetWidth()-56
    row.label:SetWidth(w<NARROW and w-46 or w-(d.simple and 232 or 284))
    row.info:SetText(open and "Close" or "Info"); row.info:Show()
    local text=open and Details(q.questID,q.index) or ""
    if open and q.zone then text="|cff9d7bff"..q.zone.."|r\n"..text end
    row.detail:SetText(text)
    row.btn.questID=q.questID; row.btn:SetChecked(on)
    row.bar:Hide(); row.icon:Hide()
    local width=panel:GetWidth()-56
    LayoutRow(row,width)
    row.base=width<NARROW and 48 or 24
    row.detail:ClearAllPoints(); row.detail:SetPoint("TOPLEFT",row,"TOPLEFT",42,-row.base)
    row.label:ClearAllPoints(); row.label:SetPoint("TOPLEFT",row,"TOPLEFT",isHidden and 24 or 42,-6)
    if isHidden then row.btn:Hide() else row.btn:Show() end
    row.hide:SetText(isHidden and "Unhide" or "Hide"); if d.simple then row.hide:Hide() else row.hide:Show() end
    row.web:Show()
    row.share:Show(); if CanShare(q.questID) then row.share:Enable() else row.share:Disable() end
    row.drop:Show(); if CanDrop(q.questID) then row.drop:Enable() else row.drop:Disable() end
    row.drop:SetText(confirmID==q.questID and "Sure?" or "Drop")
    row.label:SetText((on and "|cffffd100" or "")..q.title..(on and "|r" or "")..(q.done and " |cff00ff00(done)|r" or ""))
    row:Show()
end

local function HeaderRow(n,key,text,hasOnly)
    local h=Row(n); h.btn.questID=nil; h.btn:Hide(); h.detail:SetText(""); h.info:Hide(); h.hide:Hide(); h.web:Hide(); h.share:Hide(); h.drop:Hide()
    local x=hasOnly and 4 or 16
    h.icon:ClearAllPoints(); h.icon:SetPoint("TOPLEFT",h,"TOPLEFT",x,hasOnly and -6 or -4); h.icon:Show()
    h.icon:SetTexture(DB().collapsed[key] and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    h.label:SetFontObject(hasOnly and "GameFontNormalLarge" or "GameFontNormal")
    h.label:ClearAllPoints(); h.label:SetPoint("TOPLEFT",h,"TOPLEFT",x+20,hasOnly and -5 or -4)
    h.label:SetWidth((panel:GetWidth()-56)-x-80); h.label:SetText(text)
    if hasOnly then h.bar:SetColorTexture(1,0.82,0,0.14); h.bar:Show() else h.bar:Hide() end
    h.base=hasOnly and 26 or 20
    h.fold.zone=key; h.fold:Show()
    h.only.zone=key; if hasOnly then h.only:Hide() else h.only:Show() end -- Only is for areas
    h.only:SetText(DB().focus==key:match("|(.+)$") and "Show All" or "Only")
    h.only:SetWidth(68)
    h:Show()
end

local SECTIONS={{"tracked","Tracked"},{"open","Not Tracked"},{"complete","Ready to Turn In"},{"hidden","Hidden"}}

function EtherealUI:RefreshQuestsUI()
    if not panel or not panel:IsShown() then return end
    local d=DB(); d.collapsed=d.collapsed or {}; d.hidden=d.hidden or {}
    if not d.sectionsStarted then d.sectionsStarted=true; d.collapsed["s:hidden"]=true end
    local lists={tracked={},open={},complete={},hidden={},all={}}
    local zone,total=nil,0
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local q=C_QuestLog.GetInfo(i)
        if q and q.isHeader then zone=q.title
        elseif q and not q.isHidden and q.questID and q.questID~=0 then
            total=total+1
            local done=C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID)
            local key=d.simple and "all" or (d.hidden[q.questID] and "hidden") or (done and "complete") or (Tracked(q.questID) and "tracked") or "open"
            table.insert(lists[key],{questID=q.questID,index=i,title=q.title or "?",zone=zone,done=done})
        end
    end
    local n,keys=0,{}
    local areas={} -- every area, including ones inside folded sections
    for id,list in pairs(lists) do
        for _,q in ipairs(list) do areas[#areas+1]="s:"..id.."|"..(q.zone or "Other") end
    end
    self.questAreas=areas
    if d.simple then -- one plain list by zone
        local last
        for _,q in ipairs(lists.all) do
            local sub="s:all|"..(q.zone or "Other")
            if q.zone~=last then
                last=q.zone; keys[#keys+1]=sub
                n=n+1; HeaderRow(n,sub,"|cffd8c690"..(q.zone or "Other").."|r",false)
            end
            if not d.collapsed[sub] then n=n+1; QuestRow(n,q,false) end
        end
    else
    for _,section in ipairs(SECTIONS) do
        local id,name=section[1],section[2]
        local key,list="s:"..id,lists[id]
        keys[#keys+1]=key
        if #list>0 then n=n+1; HeaderRow(n,key,"|cffffd100"..name.." ("..#list..")|r",true) end
        if #list>0 and not d.collapsed[key] then
            local last
            for _,q in ipairs(list) do
                local sub=key.."|"..(q.zone or "Other")
                if q.zone~=last then
                    last=q.zone
                    n=n+1; HeaderRow(n,sub,"|cffd8c690"..(q.zone or "Other").."|r",false)
                end
                if not d.collapsed[sub] then n=n+1; QuestRow(n,q,id=="hidden") end
            end
        end
    end
    end
    self.questZones=keys
    for i=n+1,#rows do rows[i]:Hide() end
    Stack(n)
    countText:SetText("Tick a quest to track it  -  "..total.." in your log")
end

function EtherealUI:QueueQuestsRefresh()
    if queued then return end
    queued=true
    C_Timer.After(0.2,function() queued=false; EtherealUI:RefreshQuestsUI() end)
end

-- Hide the game's own quest tracker section. It is only made see-through, because
-- calling Hide() on Blizzard frames can cause "action blocked" errors. Tracking still works.
local hiddenByUs
function EtherealUI:ApplyTrackerVisibility()
    local hide=self:GetConfig("hideQuestTracker") and true or false
    if not hide and not hiddenByUs then return end -- never touch it unless asked
    hiddenByUs=hide
    for _,name in ipairs({"QuestObjectiveTracker","QuestWatchFrame","WatchFrame"}) do
        local frame=_G[name]
        if frame then frame:SetAlpha(hide and 0 or 1) end
    end
end

local watcher=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","QUEST_WATCH_LIST_CHANGED","QUEST_LOG_UPDATE"}) do pcall(watcher.RegisterEvent,watcher,e) end
local hooked,waiting
watcher:SetScript("OnEvent",function()
    if not EtherealUIDB then return end
    if not hooked and hooksecurefunc and EtherealUI.ApplyConfig then
        hooked=true
        hooksecurefunc(EtherealUI,"ApplyConfig",function() EtherealUI:ApplyTrackerVisibility() end)
    end
    local hidden=EtherealUIDB.quests and EtherealUIDB.quests.hidden
    if hidden and not (InCombatLockdown and InCombatLockdown()) then
        for qid in pairs(hidden) do
            if Tracked(qid) then
                C_QuestLog.RemoveQuestWatch(qid)
                if EtherealUI.ForgetQuest then EtherealUI:ForgetQuest(qid) end
            end
        end
    end
    if waiting then return end
    waiting=true
    C_Timer.After(0.5,function() waiting=false; EtherealUI:ApplyTrackerVisibility() end)
end)

-- also used by the Journey panel
function EtherealUI:QuestDetails(qid,logIndex) return Details(qid,logIndex) end

function EtherealUI:CreateQuestsUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUIQuestsPanel",UIParent,"BackdropTemplate")
    panel:SetSize(400,400); panel:SetPoint("CENTER",UIParent,"CENTER",-280,60)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffQuests|r")
    countText=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    countText:SetPoint("TOP",panel,"TOP",0,-36)
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() panel:Hide(); DB().shown=false end)
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-56)
    scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-34,14)
    local function All(text,x,folded)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(64,20); b:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-12); b:SetText(text)
        b:SetScript("OnClick",function()
            DB().collapsed=DB().collapsed or {}
            DB().focus=nil
            if not folded then DB().collapsed={} end
            for _,z in ipairs(EtherealUI.questZones or {}) do DB().collapsed[z]=folded or nil end
            EtherealUI:RefreshQuestsUI()
        end)
    end
    All("Open All",14,false); All("Fold All",80,true)
    content=CreateFrame("Frame",nil,scroll); content:SetSize(344,1); scroll:SetScrollChild(content)
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    -- drag either bottom corner to resize
    panel:SetResizable(true)
    if panel.SetResizeBounds then panel:SetResizeBounds(360,250,760,700) end
    panel:SetSize(math.max(360,d.width or 500),d.height or 450)
    panel:SetScript("OnSizeChanged",Layout)
    for _,corner in ipairs({"BOTTOMLEFT","BOTTOMRIGHT"}) do
        local grip=CreateFrame("Button",nil,panel)
        grip:SetSize(16,16); grip:SetPoint(corner,panel,corner,corner=="BOTTOMLEFT" and 4 or -4,4)
        grip:SetFrameLevel(panel:GetFrameLevel()+10)
        local tex=grip:CreateTexture(nil,"OVERLAY"); tex:SetAllPoints(grip)
        tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        if corner=="BOTTOMLEFT" then tex:SetTexCoord(1,0,0,1) end -- mirror it for the left side
        grip:SetScript("OnMouseDown",function() panel:StartSizing(corner) end)
        grip:SetScript("OnMouseUp",function()
            panel:StopMovingOrSizing()
            d.width,d.height=panel:GetWidth(),panel:GetHeight()
            local pt,_,rp,x,y=panel:GetPoint(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y
        end)
    end
    Layout()
    if d.shown then panel:Show() else panel:Hide() end
    self.questsPanel=panel
end

-- used by the UI Scale sliders
function EtherealUI:GetQuestsSize() local d=DB(); return math.max(360,d.width or 500),d.height or 450 end
function EtherealUI:SetQuestsSize(w,h)
    local d=DB()
    if w then d.width=w end
    if h then d.height=h end
    if panel then panel:SetSize(math.max(360,d.width or 500),d.height or 450); Layout() end
end

function EtherealUI:ToggleQuestsUI()
    if not panel then self:CreateQuestsUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false
    else panel:Show(); DB().shown=true; self:RefreshQuestsUI() end
end

function EtherealUI:InitQuests()
    self:CreateQuestsUI()
    local f=CreateFrame("Frame")
    for _,e in ipairs({"QUEST_LOG_UPDATE","QUEST_WATCH_LIST_CHANGED","QUEST_ACCEPTED","QUEST_REMOVED","QUEST_WATCH_UPDATE","GROUP_ROSTER_UPDATE"}) do pcall(f.RegisterEvent,f,e) end
    f:SetScript("OnEvent",function() EtherealUI:QueueQuestsRefresh() end)
    self:RefreshQuestsUI()
end
