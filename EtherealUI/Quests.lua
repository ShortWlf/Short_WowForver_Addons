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

local function Row(i)
    if rows[i] then return rows[i] end
    local row=CreateFrame("Frame",nil,content); row:SetSize(344,22)
    row:SetPoint("TOPLEFT",content,"TOPLEFT",0,-(i-1)*24)
    row.btn=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
    row.btn:SetSize(22,20); row.btn:SetPoint("LEFT",row,"LEFT",0,0)
    row.btn:SetScript("OnClick",function(s) if s.questID then Toggle(s.questID) end end)
    row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    row.label:SetPoint("LEFT",row,"LEFT",28,0); row.label:SetWidth(186)
    row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
    local function Small(text,x,w,fn)
        local b=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
        b:SetSize(w,20); b:SetPoint("LEFT",row,"LEFT",x,0); b:SetText(text)
        b:SetScript("OnClick",function() if row.btn.questID then fn(row.btn.questID) end end)
        return b
    end
    row.web=Small("Web",216,38,ShowLink)
    row.share=Small("Share",256,46,Share)
    row.drop=Small("Drop",304,40,Drop)
    rows[i]=row; return row
end

function EtherealUI:RefreshQuestsUI()
    if not panel or not panel:IsShown() then return end
    local n,total,tracked,header=0,0,0,nil
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local q=C_QuestLog.GetInfo(i)
        if q and q.isHeader then
            header=q.title
        elseif q and not q.isHidden and q.questID and q.questID~=0 then
            if header then -- zone name above its quests
                n=n+1; local h=Row(n); h.btn.questID=nil; h.btn:Hide(); h.web:Hide(); h.share:Hide(); h.drop:Hide()
                h.label:SetText("|cff9d7bff"..header.."|r"); h:Show(); header=nil
            end
            n=n+1; total=total+1
            local row=Row(n); local on=Tracked(q.questID)
            if on then tracked=tracked+1 end
            row.btn.questID=q.questID; row.btn:SetText(on and "-" or "+"); row.btn:Show()
            row.web:Show()
            row.share:Show(); if CanShare(q.questID) then row.share:Enable() else row.share:Disable() end
            row.drop:Show(); if CanDrop(q.questID) then row.drop:Enable() else row.drop:Disable() end
            row.drop:SetText(confirmID==q.questID and "Sure?" or "Drop")
            local done=C_QuestLog.IsComplete and C_QuestLog.IsComplete(q.questID)
            row.label:SetText((on and "|cffffd100" or "")..(q.title or "?")..(on and "|r" or "")..(done and " |cff00ff00(done)|r" or ""))
            row:Show()
        end
    end
    for i=n+1,#rows do rows[i]:Hide() end
    content:SetHeight(math.max(1,n*24))
    countText:SetText(total.." quests, "..tracked.." tracked")
end

function EtherealUI:QueueQuestsRefresh()
    if queued then return end
    queued=true
    C_Timer.After(0.2,function() queued=false; EtherealUI:RefreshQuestsUI() end)
end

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
    content=CreateFrame("Frame",nil,scroll); content:SetSize(344,1); scroll:SetScrollChild(content)
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    if d.shown then panel:Show() else panel:Hide() end
    self.questsPanel=panel
end

function EtherealUI:ToggleQuestsUI()
    if not panel then self:CreateQuestsUI() end
    if panel:IsShown() then panel:Hide(); DB().shown=false
    else panel:Show(); DB().shown=true; self:RefreshQuestsUI() end
end

function EtherealUI:InitQuests()
    self:CreateQuestsUI()
    local f=CreateFrame("Frame")
    for _,e in ipairs({"QUEST_LOG_UPDATE","QUEST_WATCH_LIST_CHANGED","QUEST_ACCEPTED","QUEST_REMOVED","GROUP_ROSTER_UPDATE"}) do pcall(f.RegisterEvent,f,e) end
    f:SetScript("OnEvent",function() EtherealUI:QueueQuestsRefresh() end)
    self:RefreshQuestsUI()
end
