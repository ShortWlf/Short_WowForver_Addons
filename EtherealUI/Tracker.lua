-- EtherealUI Tracker: character stats, and a floating window with the ones you press + on
EtherealUI=EtherealUI or {}
local character,float
local rows,lines={},{}
local session={start=0,xp=0,gold=0,lastXP=0,lastMax=1}
local function DB() EtherealUIDB.tracker=EtherealUIDB.tracker or {pins={}}; return EtherealUIDB.tracker end

local function Money(c)
    local sign=c<0 and "-" or ""; c=math.abs(c)
    return string.format("%s%dg %ds %dc",sign,math.floor(c/10000),math.floor(c/100)%100,c%100)
end
local function Time(s) s=math.floor(s); return string.format("%dh %02dm",math.floor(s/3600),math.floor(s/60)%60) end
local function PerHour() return session.xp/math.max(60,GetTime()-session.start)*3600 end

-- The game's own damage meter. In combat its numbers are "secret": they can be shown but not calculated with.
local function Meter(fs,label,which)
    local meter,types,sessions=C_DamageMeter,Enum and Enum.DamageMeterType,Enum and Enum.DamageMeterSessionType
    if not (meter and meter.GetCombatSessionFromType and types and sessions) then fs:SetText(label..": not available"); return end
    local data=meter.GetCombatSessionFromType(sessions[which],types.Dps)
    for _,source in ipairs(data and data.combatSources or {}) do
        if source.isLocalPlayer then fs:SetFormattedText(label..": %.0f",source.amountPerSecond); return end
    end
    fs:SetText(label..": 0")
end

local STATS={
    {"dps","DPS this fight",function(fs,l) Meter(fs,l,"Current") end},
    {"dpsAll","DPS overall",function(fs,l) Meter(fs,l,"Overall") end},
    {"melee","Melee auto-attack DPS",function(fs,l)
        local lo,hi=UnitDamage("player"); local speed=UnitAttackSpeed("player")
        fs:SetFormattedText(l..": %.1f",(lo+hi)/2/speed) end},
    {"ranged","Ranged auto-attack DPS",function(fs,l)
        local speed,lo,hi=UnitRangedDamage("player")
        if speed and speed>0 then fs:SetFormattedText(l..": %.1f",(lo+hi)/2/speed) else fs:SetText(l..": none") end end},
    {"xp","Experience",function(fs,l) local c,m=UnitXP("player"),UnitXPMax("player")
        fs:SetText(m>0 and string.format("%s: %d / %d (%.1f%%)",l,c,m,c/m*100) or l..": max level") end},
    {"xpLeft","XP to next level",function(fs,l) fs:SetText(l..": "..math.max(0,UnitXPMax("player")-UnitXP("player"))) end},
    {"rested","Rested XP",function(fs,l) fs:SetText(l..": "..(GetXPExhaustion and GetXPExhaustion() or 0)) end},
    {"gained","XP gained",function(fs,l) fs:SetText(l..": "..session.xp) end},
    {"rate","XP per hour",function(fs,l) fs:SetText(string.format("%s: %.0f",l,PerHour())) end},
    {"eta","Time to level",function(fs,l) local rate=PerHour()
        fs:SetText(l..": "..(rate>0 and Time((UnitXPMax("player")-UnitXP("player"))/rate*3600) or "-")) end},
    {"gold","Money",function(fs,l) fs:SetText(l..": "..Money(GetMoney())) end},
    {"goldGain","Money gained",function(fs,l) fs:SetText(l..": "..Money(GetMoney()-session.gold)) end},
    {"ilvl","Item level",function(fs,l) local total,equipped=GetAverageItemLevel(); fs:SetFormattedText(l..": %.1f",equipped or total) end},
    {"repair","Durability",function(fs,l) local cur,max=0,0
        for slot=1,18 do local c,m=GetInventoryItemDurability(slot); if c then cur,max=cur+c,max+m end end
        fs:SetText(l..": "..(max>0 and math.floor(cur/max*100+0.5).."%" or "-")) end},
    {"bags","Free bag slots",function(fs,l) local free=0
        for bag=0,4 do free=free+(C_Container.GetContainerNumFreeSlots(bag) or 0) end
        fs:SetText(l..": "..free) end},
    {"time","Session time",function(fs,l) fs:SetText(l..": "..Time(GetTime()-session.start)) end},
    {"net","FPS / latency",function(fs,l) local _,_,_,world=GetNetStats()
        fs:SetFormattedText(l..": %.0f fps / %d ms",GetFramerate(),world or 0) end},
}

local function Professions()
    local out={}
    local function add(name,rank,max) out[#out+1]={"prof:"..name,name,function(fs,l) fs:SetText(l..": "..rank.." / "..max) end} end
    if GetProfessions then
        local ids={GetProfessions()}
        for i=1,6 do if ids[i] then local n,_,r,m=GetProfessionInfo(ids[i]); add(n,r,m) end end
    elseif GetNumSkillLines then
        local wanted
        for i=1,GetNumSkillLines() do
            local n,header,_,r,_,_,m=GetSkillLineInfo(i)
            if header then wanted=n==TRADE_SKILLS or n=="Professions" or n=="Secondary Skills" elseif wanted then add(n,r,m) end
        end
    end
    return out
end
local function AllStats()
    local all={}
    for _,s in ipairs(STATS) do all[#all+1]=s end
    for _,s in ipairs(Professions()) do all[#all+1]=s end
    return all
end
local function Write(fs,stat) if not pcall(stat[3],fs,stat[2]) then fs:SetText(stat[2]..": unavailable") end end

local function Window(name,title,w,x,y)
    local p=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    p:SetSize(w,100); p:SetPoint("CENTER",UIParent,"CENTER",x,y)
    p:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    p:SetMovable(true); p:EnableMouse(true); p:RegisterForDrag("LeftButton"); p:SetClampedToScreen(true)
    p:SetScript("OnDragStart",function(s) s:StartMoving() end)
    local t=p:CreateFontString(nil,"OVERLAY","GameFontNormal"); t:SetPoint("TOP",p,"TOP",0,-14); t:SetText("|cff9d7bff"..title.."|r")
    local close=CreateFrame("Button",nil,p,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",p,"TOPRIGHT",-4,-4)
    return p,close
end

local function Update()
    if float and float:IsShown() then
        local n=0
        for _,stat in ipairs(AllStats()) do
            if DB().pins[stat[1]] then
                n=n+1
                local fs=lines[n]
                if not fs then
                    fs=float:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
                    fs:SetPoint("TOPLEFT",float,"TOPLEFT",14,-36-(n-1)*16); lines[n]=fs
                end
                Write(fs,stat); fs:Show()
            end
        end
        for i=n+1,#lines do lines[i]:Hide() end
        float:SetHeight(48+n*16)
    end
    if character and character:IsShown() then
        local all=AllStats()
        for i,stat in ipairs(all) do
            local row=rows[i]
            if not row then
                row=CreateFrame("Button",nil,character,"UIPanelButtonTemplate")
                row:SetSize(22,18); row:SetPoint("TOPLEFT",character,"TOPLEFT",14,-38-(i-1)*19)
                row.info=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); row.info:SetPoint("LEFT",row,"RIGHT",6,0)
                row:SetScript("OnClick",function(s)
                    local pins=DB().pins
                    pins[s.key]=not pins[s.key] or nil
                    float:SetShown(next(pins)~=nil); DB().hidden=nil; Update()
                end)
                rows[i]=row
            end
            row.key=stat[1]; row:SetText(DB().pins[stat[1]] and "-" or "+"); Write(row.info,stat); row:Show()
        end
        for i=#all+1,#rows do rows[i]:Hide() end
        character:SetHeight(78+#all*19)
    end
end

local function CreateFloat()
    local close
    float,close=Window("EtherealUITracker","Tracker",250,320,180)
    float:SetScript("OnDragStop",function(s) s:StopMovingOrSizing(); local p,_,rp,x,y=s:GetPoint(); DB().pos={p,rp,x,y} end)
    close:SetScript("OnClick",function() float:Hide(); DB().hidden=true end)
    local pos=DB().pos
    if pos then float:ClearAllPoints(); float:SetPoint(pos[1],UIParent,pos[2],pos[3],pos[4]) end
    float:SetShown(not DB().hidden and next(DB().pins)~=nil)
end

-- replaces the plain Character window
function EtherealUI:ToggleCharacterUI()
    if not character then
        character=Window("EtherealUIHeroCharacter","Character - press + to float",320,-200,40)
        character:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
        local function Btn(text,x,fn)
            local b=CreateFrame("Button",nil,character,"UIPanelButtonTemplate"); b:SetSize(130,22)
            b:SetPoint("BOTTOMLEFT",character,"BOTTOMLEFT",x,12); b:SetText(text); b:SetScript("OnClick",fn)
        end
        Btn("Show Tracker",14,function() DB().hidden=nil; float:Show(); Update() end)
        Btn("Reset Session",176,function() session.start,session.xp,session.gold=GetTime(),0,GetMoney(); Update() end)
        character:Hide()
    end
    if character:IsShown() then character:Hide() else character:Show(); Update() end
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("PLAYER_XP_UPDATE"); f:RegisterEvent("PLAYER_LEVEL_UP")
f:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        session.start,session.gold=GetTime(),GetMoney()
        session.lastXP,session.lastMax=UnitXP("player"),UnitXPMax("player")
        CreateFloat(); C_Timer.NewTicker(1,Update)
    elseif event=="PLAYER_XP_UPDATE" then
        local cur,max=UnitXP("player"),UnitXPMax("player")
        local gain=cur-session.lastXP
        if max~=session.lastMax or gain<0 then gain=(session.lastMax-session.lastXP)+cur end -- levelled up
        session.xp=session.xp+gain; session.lastXP,session.lastMax=cur,max
    end
end)
