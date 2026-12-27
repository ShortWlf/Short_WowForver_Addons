-- EtherealUI Social: auto-accept invites from friends/guild, ignore strangers. Everything starts off.
EtherealUI=EtherealUI or {}
local panel
local OPTIONS={
    {"acceptFriends","Auto-accept invites: friends"},
    {"acceptGuild","Auto-accept invites: guild"},
    {"noParty","Decline party invites from strangers"},
    {"noGuild","Decline guild invites from strangers"},
    {"noDuel","Decline duels from strangers"},
    {"noTrade","Decline trades from strangers"},
    {"noWhisper","Hide whispers from strangers"},
}
local function DB() EtherealUIDB.social=EtherealUIDB.social or {}; return EtherealUIDB.social end
local function Say(msg) print("|cff9d7bff[EtherealUI Social]|r "..msg) end
local function Short(name) return name and (string.match(name,"^[^%-]+") or name) end

-- "First Last-Realm", "First-Last" and "first last" should all match
local function Key(name)
    if not name then return nil end
    name=name:lower():gsub("[%s%-']","")
    return name
end
local function SameName(a,b)
    a,b=Key(a),Key(b)
    if not (a and b) then return false end
    return a==b or a:find(b,1,true)==1 or b:find(a,1,true)==1
end

local function IsFriend(guid,name)
    local C=C_FriendList
    if guid and C and C.IsFriend and C.IsFriend(guid) then return true end
    if C and C.GetNumFriends then
        for i=1,C.GetNumFriends() do
            local f=C.GetFriendInfoByIndex(i)
            if f and ((guid and f.guid==guid) or SameName(f.name,name)) then return true end
        end
    end
    if guid and C_BattleNet and C_BattleNet.GetAccountInfoByGUID then
        local info=C_BattleNet.GetAccountInfoByGUID(guid)
        if info and info.isFriend then return true end
    end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i=1,(BNGetNumFriends() or 0) do
            local a=C_BattleNet.GetFriendAccountInfo(i)
            local g=a and a.gameAccountInfo
            if g and ((guid and g.playerGuid==guid) or SameName(g.characterName,name)) then return true end
        end
    end
    return false
end

local function IsGuildie(guid,name)
    if guid and IsGuildMember and IsGuildMember(guid) then return true end
    if not (name and IsInGuild and IsInGuild()) then return false end
    for i=1,(GetNumGuildMembers() or 0) do
        if Short(GetGuildRosterInfo(i))==Short(name) then return true end
    end
    return false
end

-- A stranger is neither a friend nor a guildmate
local function Stranger(guid,name)
    if not (guid or name) then return false end -- can't tell, so leave it alone
    local friend,guild=IsFriend(guid,name),IsGuildie(guid,name)
    EtherealUI:DebugPrint("Social check "..tostring(name).." guid="..tostring(guid).." friend="..tostring(friend).." guild="..tostring(guild))
    return not friend and not guild
end

local function OnEvent(_,event,...)
    local d=DB()
    if event=="PARTY_INVITE_REQUEST" then
        local name,guid=(...),select(7,...)
        if (d.acceptFriends and IsFriend(guid,name)) or (d.acceptGuild and IsGuildie(guid,name)) then
            AcceptGroup(); StaticPopup_Hide("PARTY_INVITE"); Say("Accepted invite from "..name)
        elseif d.noParty and Stranger(guid,name) then
            DeclineGroup(); StaticPopup_Hide("PARTY_INVITE"); Say("Declined party invite from "..name)
        end
    elseif event=="GUILD_INVITE_REQUEST" then
        local name=...
        if d.noGuild and Stranger(nil,name) then
            DeclineGuild(); StaticPopup_Hide("GUILD_INVITE")
            if GuildInviteFrame then GuildInviteFrame:Hide() end
            Say("Declined guild invite from "..name)
        end
    elseif event=="DUEL_REQUESTED" then
        local name=...
        if d.noDuel and Stranger(nil,name) then CancelDuel(); StaticPopup_Hide("DUEL_REQUESTED"); Say("Declined duel from "..name) end
    elseif event=="TRADE_SHOW" then
        local name,guid=UnitName("NPC"),UnitGUID("NPC")
        -- never close a trade with someone in your own group
        if d.noTrade and name and Stranger(guid,name) and not (UnitInParty("NPC") or UnitInRaid("NPC")) then CancelTrade(); Say("Declined trade from "..name) end
    end
end

local function HideWhisper(_,_,_,sender,...)
    local flag,guid=select(5,...),select(11,...)
    if not DB().noWhisper or flag=="GM" or flag=="DEV" or not guid then return false end
    if guid==UnitGUID("player") or (IsGUIDInGroup and IsGUIDInGroup(guid)) then return false end
    return Stranger(guid,sender)
end

function EtherealUI:CreateSocialUI()
    if panel then return end
    panel=CreateFrame("Frame","EtherealUISocialPanel",UIParent,"BackdropTemplate")
    panel:SetSize(300,60+#OPTIONS*28); panel:SetPoint("CENTER",UIParent,"CENTER",-260,0)
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing()
        local pt,_,rp,x,y=s:GetPoint(); local d=DB(); d.point,d.relPoint,d.x,d.y=pt,rp,x,y end)
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffSocial|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function() panel:Hide() end)
    local boxes={}
    for i,o in ipairs(OPTIONS) do
        local box=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate")
        box:SetPoint("TOPLEFT",panel,"TOPLEFT",14,-40-(i-1)*28); box:SetChecked(DB()[o[1]] and true or false)
        boxes[o[1]]=box
        box:SetScript("OnClick",function(s) DB()[o[1]]=s:GetChecked() and true or false end)
        local label=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        label:SetPoint("LEFT",box,"RIGHT",4,0); label:SetText(o[2])
    end
    local d=DB()
    if d.point then panel:ClearAllPoints(); panel:SetPoint(d.point,UIParent,d.relPoint or d.point,d.x or 0,d.y or 0) end
    panel:Hide()
    -- show changes made in the Settings window
    panel:SetScript("OnShow",function() for key,box in pairs(boxes) do box:SetChecked(DB()[key] and true or false) end end)
end

function EtherealUI:ToggleSocialUI()
    if not panel then self:CreateSocialUI() end
    if panel:IsShown() then panel:Hide() else panel:Show() end
end

function EtherealUI:InitSocial()
    self:CreateSocialUI()
    local f=CreateFrame("Frame")
    for _,e in ipairs({"PARTY_INVITE_REQUEST","GUILD_INVITE_REQUEST","DUEL_REQUESTED","TRADE_SHOW"}) do pcall(f.RegisterEvent,f,e) end
    f:SetScript("OnEvent",OnEvent)
    if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end -- load the friends list
    local add=(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if add then add("CHAT_MSG_WHISPER",HideWhisper) end
    if C_GuildInfo and C_GuildInfo.GuildRoster and IsInGuild and IsInGuild() then C_GuildInfo.GuildRoster() end
end
