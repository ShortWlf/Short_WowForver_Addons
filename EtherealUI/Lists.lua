-- EtherealUI Lists: your own Friends and Guild windows
EtherealUI=EtherealUI or {}
local windows={}
local function invite(name) if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(name) else InviteUnit(name) end end

local function FriendData()
    local out={}
    for i=1,(C_FriendList.GetNumFriends() or 0) do
        local f=C_FriendList.GetFriendInfoByIndex(i)
        if f then out[#out+1]={name=f.name,online=f.connected,info=f.connected and ((f.level or "?").." "..(f.className or "")) or "offline"} end
    end
    -- Battle.net friends (Forever often adds friends this way)
    local have={} for _,e in ipairs(out) do have[e.name]=true end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i=1,(BNGetNumFriends() or 0) do
            local a=C_BattleNet.GetFriendAccountInfo(i)
            if a then
                local g=a.gameAccountInfo or {}
                local who=g.characterName
                if who=="" then who=nil end
                local name=who or a.accountName or a.battleTag or "?"
                if not have[name] then
                    out[#out+1]={name=name,online=g.isOnline and true or false,bnet=true,noChar=not who,
                        info=g.isOnline and ((g.characterLevel or "").." "..(g.className or "").." (Battle.net)") or "offline (Battle.net)"}
                end
            end
        end
    end
    return out
end
local function GuildData()
    local out={}
    if not (IsInGuild and IsInGuild()) then return out end
    for i=1,(GetNumGuildMembers() or 0) do
        local name,rank,_,level,class,zone,_,_,online=GetGuildRosterInfo(i)
        if name then out[#out+1]={name=name,online=online,info=level.." "..(class or "").." - "..(online and (zone or "") or "offline")} end
    end
    return out
end

local function Refresh(w)
    if not w:IsShown() then return end
    local list={}
    for _,e in ipairs(w.data()) do if e.online or not w.onlineOnly:GetChecked() then list[#list+1]=e end end
    table.sort(list,function(a,b) if not a.online~=not b.online then return a.online and true or false end return a.name<b.name end)
    local per=10
    local pages=math.max(1,math.ceil(#list/per))
    w.page=math.min(w.page,pages)
    for i=1,per do
        local row,e=w.rows[i],list[(w.page-1)*per+i]
        if e then
            row.who=e.name
            row.label:SetText((e.online and "|cffffffff" or "|cff808080")..e.name.."|r  |cffaaaaaa"..e.info.."|r")
            if e.online and not e.noChar then row.inv:Enable() else row.inv:Disable() end
            if row.del then row.del:SetShown(not e.bnet) end -- remove Battle.net friends in the game's own window
            row:Show()
        else row:Hide() end
    end
    w.count:SetText(#list.." shown - page "..w.page.." of "..pages)
end

local function Window(kind,title,data,isFriends)
    local w=CreateFrame("Frame","EtherealUI"..kind.."List",UIParent,"BackdropTemplate")
    windows[kind]=w; w.data,w.page,w.rows=data,1,{}
    w:SetSize(440,370); w:SetPoint("CENTER",UIParent,"CENTER",0,20); w:SetFrameStrata("HIGH")
    w:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    w:SetMovable(true); w:EnableMouse(true); w:RegisterForDrag("LeftButton"); w:SetClampedToScreen(true)
    w:SetScript("OnDragStart",function(s) s:StartMoving() end)
    w:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local t=w:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); t:SetPoint("TOP",w,"TOP",0,-14); t:SetText("|cff9d7bff"..title.."|r")
    local close=CreateFrame("Button",nil,w,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",w,"TOPRIGHT",-4,-4)
    local function Btn(parent,text,wide,fn)
        local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"); b:SetSize(wide,20); b:SetText(text); b:SetScript("OnClick",fn); return b
    end
    w.onlineOnly=CreateFrame("CheckButton",nil,w,"UICheckButtonTemplate")
    w.onlineOnly:SetPoint("TOPLEFT",w,"TOPLEFT",12,-36); w.onlineOnly:SetChecked(true)
    w.onlineOnly:SetScript("OnClick",function() w.page=1; Refresh(w) end)
    local ol=w:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); ol:SetPoint("LEFT",w.onlineOnly,"RIGHT",2,0); ol:SetText("Online only")
    if isFriends then
        local box=CreateFrame("EditBox",nil,w,"InputBoxTemplate")
        box:SetSize(150,20); box:SetPoint("TOPLEFT",w,"TOPLEFT",190,-42); box:SetAutoFocus(false)
        local function Add()
            local n=strtrim(box:GetText() or ""); box:ClearFocus()
            if n=="" then return end
            local say="|cff9d7bff[EtherealUI Friends]|r "
            if n:find("#") then
                if BNSendFriendInvite then BNSendFriendInvite(n); print(say.."Battle.net request sent to "..n) end
                box:SetText(""); return
            end
            if not n:find("[ %-]") then print(say.."Type the full name, first and last (or a BattleTag like Name#1234)."); return end
            C_FriendList.AddFriend(n); box:SetText("")
            C_Timer.After(3,function()
                C_FriendList.ShowFriends()
                if not C_FriendList.GetFriendInfo(n) then print(say..n.." isn't on your list yet. If the game sent a request, they need to accept it. Otherwise use 'Blizzard Add'.") end
            end)
        end
        box:SetScript("OnEnterPressed",Add); box:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
        Btn(w,"Add",60,Add):SetPoint("TOPLEFT",w,"TOPLEFT",350,-42)
        -- fallback: the game's own friends window
        Btn(w,"Blizzard Add",100,function()
            if InCombatLockdown() then return end
            if ToggleFriendsFrame then ToggleFriendsFrame(1) end
        end):SetPoint("TOPLEFT",w,"TOPLEFT",40,-12)
    end
    for i=1,10 do
        local row=CreateFrame("Frame",nil,w); row:SetSize(412,22); row:SetPoint("TOPLEFT",w,"TOPLEFT",14,-72-(i-1)*25)
        row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(248); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
        row.inv=Btn(row,"Invite",50,function() invite(row.who) end); row.inv:SetPoint("LEFT",row,"LEFT",252,0)
        Btn(row,"Whisper",62,function()
            local send=(ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
            if send then send(row.who) end
        end):SetPoint("LEFT",row,"LEFT",304,0)
        if isFriends then
            local del
            del=Btn(row,"X",44,function()
                if del.sure==row.who then C_FriendList.RemoveFriend(row.who); del.sure=nil; del:SetText("X")
                else del.sure=row.who; del:SetText("Sure?"); C_Timer.After(4,function() del.sure=nil; del:SetText("X") end) end
            end)
            del:SetPoint("LEFT",row,"LEFT",368,0); row.del=del
        end
        w.rows[i]=row
    end
    Btn(w,"< Prev",70,function() w.page=math.max(1,w.page-1); Refresh(w) end):SetPoint("BOTTOMLEFT",w,"BOTTOMLEFT",14,12)
    Btn(w,"Next >",70,function() w.page=w.page+1; Refresh(w) end):SetPoint("BOTTOMRIGHT",w,"BOTTOMRIGHT",-14,12)
    w.count=w:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); w.count:SetPoint("BOTTOM",w,"BOTTOM",0,18)
    -- only listens while open, so it costs nothing the rest of the time
    w:SetScript("OnEvent",function(s)
        if s.queued then return end; s.queued=true
        C_Timer.After(0.5,function() s.queued=false; Refresh(s) end)
    end)
    w:SetScript("OnShow",function(s)
        s:RegisterEvent(isFriends and "FRIENDLIST_UPDATE" or "GUILD_ROSTER_UPDATE")
        if isFriends then C_FriendList.ShowFriends() elseif C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        if isFriends then pcall(s.RegisterEvent,s,"BN_FRIEND_INFO_CHANGED") end
        Refresh(s)
    end)
    w:SetScript("OnHide",function(s) s:UnregisterAllEvents() end)
    w:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames,"EtherealUI"..kind.."List") end
    return w
end

local function Toggle(kind,title,data,isFriends)
    local w=windows[kind] or Window(kind,title,data,isFriends)
    if w:IsShown() then w:Hide() else w:Show() end
end
function EtherealUI:ToggleFriendsUI() Toggle("Friends","Friends",FriendData,true) end
function EtherealUI:ToggleGuildUI() Toggle("Guild","Guild",GuildData,false) end
