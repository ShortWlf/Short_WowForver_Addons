-- EtherealUI Hero: character info, action bar loadouts and idle emotes
EtherealUI=EtherealUI or {}
local panels={}
local function DB() EtherealUIDB.hero=EtherealUIDB.hero or {emotes={SIT=true,DANCE=true},delay=60}; return EtherealUIDB.hero end
local function Say(msg) print("|cff9d7bff[EtherealUI Hero]|r "..msg) end

local function Panel(key,title,w,h,x)
    local p=CreateFrame("Frame","EtherealUIHero"..key,UIParent,"BackdropTemplate")
    p:SetSize(w,h); p:SetPoint("CENTER",UIParent,"CENTER",x,40)
    p:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    p:SetMovable(true); p:EnableMouse(true); p:RegisterForDrag("LeftButton"); p:SetClampedToScreen(true)
    p:SetScript("OnDragStart",function(s) s:StartMoving() end)
    p:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local t=p:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    t:SetPoint("TOP",p,"TOP",0,-14); t:SetText("|cff9d7bff"..title.."|r")
    local close=CreateFrame("Button",nil,p,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",p,"TOPRIGHT",-4,-4)
    p:Hide(); panels[key]=p; return p
end
local function Button(parent,text,w,x,y,fn)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,22); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",fn); return b
end
local function Toggle(p) if p:IsShown() then p:Hide() else p:Show() end end

---------------------------------------------------------------- Character
local function CharacterText()
    local lines={}
    local function add(s) lines[#lines+1]=s end
    if GetAverageItemLevel then
        local total,equipped=GetAverageItemLevel()
        add(string.format("Item level: %.1f equipped (%.1f with bags)",equipped or total,total))
    end
    local cur,max=0,0
    for slot=1,18 do
        local c,m=GetInventoryItemDurability(slot)
        if c and m then cur,max=cur+c,max+m end
    end
    add(max>0 and string.format("Durability: %d%%",math.floor(cur/max*100+0.5)) or "Durability: nothing to repair")
    local low,high=UnitDamage("player"); local speed=UnitAttackSpeed("player")
    if low and speed and speed>0 then add(string.format("Melee auto-attack: %.1f damage per second",(low+high)/2/speed)) end
    if UnitRangedDamage then
        local rs,rl,rh=UnitRangedDamage("player")
        if rs and rs>0 and rl and rl>0 then add(string.format("Ranged auto-attack: %.1f damage per second",(rl+rh)/2/rs)) end
    end
    add(" "); add("|cff9d7bffProfessions|r")
    local found=0
    if GetProfessions then
        local ids={GetProfessions()}
        for i=1,6 do
            if ids[i] then
                local name,_,rank,maxRank=GetProfessionInfo(ids[i])
                add(name..": "..rank.." / "..maxRank); found=found+1
            end
        end
    elseif GetNumSkillLines then
        local wanted=false
        for i=1,GetNumSkillLines() do
            local name,isHeader,_,rank,_,_,maxRank=GetSkillLineInfo(i)
            if isHeader then wanted=name==TRADE_SKILLS or name=="Professions" or name=="Secondary Skills"
            elseif wanted then add(name..": "..rank.." / "..maxRank); found=found+1 end
        end
    end
    if found==0 then add("None found") end
    return table.concat(lines,"\n")
end

function EtherealUI:ToggleCharacterUI()
    local p=panels.Character
    if not p then
        p=Panel("Character","Character",320,300,-200)
        p.text=p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        p.text:SetPoint("TOPLEFT",p,"TOPLEFT",18,-42); p.text:SetWidth(284); p.text:SetJustifyH("LEFT"); p.text:SetSpacing(3)
        p:SetScript("OnShow",function()
            local ok,text=pcall(CharacterText)
            p.text:SetText(ok and text or ("Couldn't read your stats: "..tostring(text)))
        end)
    end
    Toggle(p)
end

---------------------------------------------------------------- Loadouts (action bars, not talents)
local SLOTS=120
local function Loadouts()
    local d=DB(); d.loadouts=d.loadouts or {}
    local who=(UnitName("player") or "?").."-"..(GetRealmName and GetRealmName() or "")
    d.loadouts[who]=d.loadouts[who] or {}
    return d.loadouts[who]
end
local function Read(slot)
    local kind,id=GetActionInfo(slot)
    if not kind then return nil end
    if kind=="spell" or kind=="item" then return {kind,id} end
    if kind=="macro" then return {kind,GetActionText(slot)} end
    return {"other"}
end
local function Snapshot()
    local set={}
    for slot=1,SLOTS do set[slot]=Read(slot) end
    return set
end
local function Apply(set)
    local failed=0
    for slot=1,SLOTS do
        local want,have=set[slot],Read(slot)
        local same=want and have and want[1]==have[1] and want[2]==have[2]
        if not same and not (want and want[1]=="other") and not (have and have[1]=="other") then
            ClearCursor()
            if not want then
                if have then PickupAction(slot) end
            else
                if want[1]=="spell" then
                    if C_Spell and C_Spell.PickupSpell then C_Spell.PickupSpell(want[2]) else PickupSpell(want[2]) end
                elseif want[1]=="item" then PickupItem(want[2])
                else PickupMacro(want[2]) end
                if GetCursorInfo() then PlaceAction(slot) else failed=failed+1 end
            end
            ClearCursor()
        end
    end
    return failed
end

function EtherealUI:ToggleLoadoutsUI()
    local p=panels.Loadouts
    if not p then
        p=Panel("Loadouts","Loadouts",320,330,0)
        local rows={}
        local name=CreateFrame("EditBox",nil,p,"InputBoxTemplate")
        name:SetSize(190,20); name:SetPoint("TOPLEFT",p,"TOPLEFT",24,-42); name:SetAutoFocus(false); name:SetMaxLetters(24)
        local function Refresh()
            local names={}
            for n in pairs(Loadouts()) do names[#names+1]=n end
            table.sort(names)
            for i=1,8 do
                local row=rows[i]
                if names[i] then
                    row.name=names[i]; row.label:SetText(names[i]); row:Show()
                else row:Hide() end
            end
        end
        local function Load(set)
            if InCombatLockdown() then Say("Swap loadouts out of combat."); return end
            DB().undo=Snapshot()
            local failed=Apply(set)
            Say(failed==0 and "Action bars updated." or ("Updated, but "..failed.." slot(s) couldn't be filled."))
        end
        Button(p,"Save",70,230,-41,function()
            local n=strtrim(name:GetText() or "")
            if n=="" then Say("Type a loadout name first."); return end
            local list=Loadouts()
            if not list[n] then
                local count=0 for _ in pairs(list) do count=count+1 end
                if count>=8 then Say("Delete a loadout first (8 maximum)."); return end
            end
            list[n]=Snapshot(); name:SetText(""); name:ClearFocus(); Refresh()
        end)
        for i=1,8 do
            local row=CreateFrame("Frame",nil,p); row:SetSize(288,22); row:SetPoint("TOPLEFT",p,"TOPLEFT",16,-72-(i-1)*26)
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(160); row.label:SetJustifyH("LEFT")
            Button(row,"Load",54,170,0,function() local set=Loadouts()[row.name]; if set then Load(set) end end)
            Button(row,"Delete",58,228,0,function() Loadouts()[row.name]=nil; Refresh() end)
            rows[i]=row
        end
        Button(p,"Undo Last Load",130,16,-288,function() if DB().undo then Load(DB().undo) else Say("Nothing to undo.") end end)
        p:SetScript("OnShow",Refresh); Refresh()
    end
    Toggle(p)
end

---------------------------------------------------------------- Idle emotes
local EMOTES={{"SIT","Sit"},{"SLEEP","Sleep"},{"DANCE","Dance"},{"KNEEL","Kneel"},{"WAVE","Wave"},{"CHEER","Cheer"},{"FLEX","Flex"},{"LAUGH","Laugh"}}
local DELAYS={30,60,120,300}
local idleSince

local function PlayRandom()
    local picks={}
    for _,e in ipairs(EMOTES) do if DB().emotes[e[1]] then picks[#picks+1]=e[1] end end
    if #picks>0 then DoEmote(picks[math.random(#picks)]) end
end

local function Busy()
    return InCombatLockdown() or (GetUnitSpeed and GetUnitSpeed("player")>0) or UnitIsDeadOrGhost("player")
        or (IsMounted and IsMounted()) or (UnitOnTaxi and UnitOnTaxi("player"))
        or (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
end

local function Tick()
    if not DB().idle or Busy() then idleSince=nil; return end
    idleSince=idleSince or GetTime()
    if GetTime()-idleSince>=DB().delay then idleSince=GetTime(); PlayRandom() end
end

function EtherealUI:ToggleIdleUI()
    local p=panels.Idle
    if not p then
        p=Panel("Idle","Idle Animations",260,300,200)
        local function Check(label,x,y,get,set)
            local c=CreateFrame("CheckButton",nil,p,"UICheckButtonTemplate")
            c:SetPoint("TOPLEFT",p,"TOPLEFT",x,y); c:SetChecked(get() and true or false)
            c:SetScript("OnClick",function(s) set(s:GetChecked() and true or false) end)
            local t=p:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); t:SetPoint("LEFT",c,"RIGHT",4,0); t:SetText(label)
        end
        Check("Play emotes while idle",14,-40,function() return DB().idle end,function(v) DB().idle=v; idleSince=nil end)
        for i,e in ipairs(EMOTES) do
            Check(e[2],14+((i-1)%2)*120,-78-math.floor((i-1)/2)*30,
                function() return DB().emotes[e[1]] end,function(v) DB().emotes[e[1]]=v or nil end)
        end
        local delay
        delay=Button(p,"",228,16,-212,function()
            local nextIndex=1
            for i,d in ipairs(DELAYS) do if d==DB().delay then nextIndex=i%#DELAYS+1 end end
            DB().delay=DELAYS[nextIndex]; idleSince=nil; delay:SetText("Every "..DB().delay.." seconds idle")
        end)
        delay:SetText("Every "..DB().delay.." seconds idle")
        Button(p,"Test Now",110,75,-244,PlayRandom)
    end
    Toggle(p)
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function() C_Timer.NewTicker(2,Tick) end)
