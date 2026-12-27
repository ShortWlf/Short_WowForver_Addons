-- EtherealUI Combat: menu, plus a party list whose Target buttons pick up that member's target
EtherealUI=EtherealUI or {}
local menu,list,emptyText
local rows={}
local function DB() EtherealUIDB.combat=EtherealUIDB.combat or {roles={}}; return EtherealUIDB.combat end
local function Say(msg) print("|cff9d7bff[EtherealUI Combat]|r "..msg) end

-- Cut-outs from the game's role icon sheet
local ROLE={TANK={0,19/64,22/64,41/64},HEALER={20/64,39/64,1/64,20/64},DAMAGER={20/64,39/64,22/64,41/64}}
local NEXT={TANK="HEALER",HEALER="DAMAGER",DAMAGER="AUTO",AUTO="TANK"}

local function RoleFor(unit,name)
    local manual=DB().roles[name]
    if manual then return manual end
    return UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit) or "NONE"
end

-- Only changes text and icons, so it is safe to run during combat
function EtherealUI:RefreshTargetUI()
    if not list then return end
    local count=0
    for i,row in ipairs(rows) do
        local unit="party"..i
        if UnitExists(unit) then
            count=count+1
            local name=UnitName(unit) or "Unknown"
            local _,class=UnitClass(unit)
            row.name=name
            local coords=class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
            if coords then row.classIcon:SetTexCoord(coords[1],coords[2],coords[3],coords[4]); row.classIcon:Show() else row.classIcon:Hide() end
            local role=ROLE[RoleFor(unit,name)]
            if role then row.roleIcon:SetTexCoord(role[1],role[2],role[3],role[4]); row.roleIcon:Show() else row.roleIcon:Hide() end
            local c=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            row.label:SetText(name); row.label:SetTextColor(c and c.r or 1,c and c.g or 1,c and c.b or 1)
        end
    end
    if count==0 then emptyText:Show() else emptyText:Hide() end
end

local function MakePanel(name,title,w,h,x,y,key,protected)
    local p=CreateFrame("Frame",name,UIParent,"BackdropTemplate")
    p:SetSize(w,h); p:SetPoint("CENTER",UIParent,"CENTER",x,y)
    p:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    p:SetMovable(true); p:EnableMouse(true); p:RegisterForDrag("LeftButton"); p:SetClampedToScreen(true)
    -- the game locks panels holding secure buttons during combat
    p:SetScript("OnDragStart",function(s) if not (protected and InCombatLockdown()) then s:StartMoving() end end)
    p:SetScript("OnDragStop",function(s)
        if protected and InCombatLockdown() then return end
        s:StopMovingOrSizing()
        local pt,_,rp,px,py=s:GetPoint(); DB()[key]={pt,rp,px,py} end)
    local t=p:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    t:SetPoint("TOP",p,"TOP",0,-14); t:SetText("|cff9d7bff"..title.."|r")
    local close=CreateFrame("Button",nil,p,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",p,"TOPRIGHT",-4,-4)
    close:SetScript("OnClick",function()
        if protected and InCombatLockdown() then Say("This window can be closed after combat."); return end
        p:Hide(); DB()[key.."Shown"]=false end)
    local pos=DB()[key]
    if pos then p:ClearAllPoints(); p:SetPoint(pos[1],UIParent,pos[2] or pos[1],pos[3] or 0,pos[4] or 0) end
    if DB()[key.."Shown"] then p:Show() else p:Hide() end
    return p
end

local function CreateTargetList()
    list=MakePanel("EtherealUITargetPanel","Target",290,180,260,-120,"list",true)
    emptyText=list:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    emptyText:SetPoint("CENTER",list,"CENTER",0,-10); emptyText:SetText("You're not in a party")
    for i=1,4 do
        local b=CreateFrame("Button",nil,list,"SecureActionButtonTemplate,UIPanelButtonTemplate")
        b:SetSize(70,24); b:SetPoint("TOPRIGHT",list,"TOPRIGHT",-14,-44-(i-1)*30); b:SetText("Target")
        b:RegisterForClicks("AnyUp","AnyDown")
        b:SetAttribute("type1","assist"); b:SetAttribute("unit","party"..i)
        b.roleIcon=b:CreateTexture(nil,"OVERLAY"); b.roleIcon:SetSize(18,18)
        b.roleIcon:SetPoint("RIGHT",b,"LEFT",-166,0); b.roleIcon:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
        b.classIcon=b:CreateTexture(nil,"OVERLAY"); b.classIcon:SetSize(18,18)
        b.classIcon:SetPoint("RIGHT",b,"LEFT",-146,0); b.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        b.label=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
        b.label:SetPoint("LEFT",b,"LEFT",-142,0); b.label:SetWidth(134); b.label:SetJustifyH("LEFT"); b.label:SetWordWrap(false)
        -- Right-click sets the role by hand: tank, healer, damage, then back to automatic
        b:HookScript("OnClick",function(s,button,down)
            if button~="RightButton" or down or not s.name then return end
            local nextRole=NEXT[DB().roles[s.name] or "AUTO"]
            DB().roles[s.name]=nextRole~="AUTO" and nextRole or nil
            EtherealUI:RefreshTargetUI()
        end)
        RegisterUnitWatch(b) -- shows the row only while that party member exists, even in combat
        rows[i]=b
    end
    EtherealUI:RefreshTargetUI()
end

function EtherealUI:ToggleTargetUI()
    if InCombatLockdown() then Say("Open this before the fight. The buttons keep working in combat."); return end
    if not list then CreateTargetList() end
    local show=not list:IsShown()
    if show then list:Show() else list:Hide() end
    DB().listShown=show; self:RefreshTargetUI()
end

-- Marking: label, raid icon number (0 clears)
local MARKS={{"Boss",1},{"Kill",8},{"Kill 2",7},{"Sleep",5},{"Trap",6},{"Clear",0},{"My Target",3}}
local CONTROL={Humanoid="Polymorph, Sap or Seduce",Beast="Polymorph, Hibernate or Freezing Trap",Undead="Shackle Undead",
    Demon="Banish",Elemental="Banish",Dragonkin="Hibernate"}
local RANK={worldboss="Boss",rareelite="Rare elite",elite="Elite",rare="Rare",normal="Normal",trivial="Trivial",minus="Minor"}
local marks,infoText

local function Describe()
    if not UnitExists("target") then return "No target" end
    local rank=UnitClassification and UnitClassification("target")
    local kind=UnitCreatureType and UnitCreatureType("target") or "Unknown type"
    local boss=rank=="worldboss" or (UnitLevel and UnitLevel("target")==-1)
    local mana=UnitPowerMax and UnitPowerMax("target",0) or 0
    local text=(UnitName("target") or "?").."\n"..(boss and "Boss" or RANK[rank] or "Normal").." "..kind
    text=text.."\n"..(mana>0 and "|cff66ccffHas mana: likely a caster or healer|r" or "No mana: likely melee")
    if not boss and CONTROL[kind] then text=text.."\nControl: "..CONTROL[kind] end
    return text
end

function EtherealUI:RefreshMarkInfo()
    if not infoText or not marks:IsShown() then return end
    -- the game can hide enemy details inside some instances
    local ok,text=pcall(Describe)
    infoText:SetText(ok and text or "The game is hiding this target's details")
end

-- Create (or update) the attack-and-mark macro and put it on the cursor
-- softenemy is the mob you're facing (action targeting); otherwise your selected target
local MACRO,BODY="EtherealMark","/startattack [@softenemy,harm,nodead][]\n/tm [@softenemy,harm,nodead][] 3"
function EtherealUI:MakeMarkMacro()
    if InCombatLockdown() then Say("Make the macro after combat."); return end
    local index=GetMacroIndexByName(MACRO)
    if index and index>0 then
        EditMacro(index,MACRO,nil,BODY)
    else
        local ok,new=pcall(CreateMacro,MACRO,"INV_MISC_QUESTIONMARK",BODY)
        if not ok or not new then Say("Couldn't create the macro. Your macro list may be full."); return end
    end
    PickupMacro(MACRO)
    Say("Drop the "..MACRO.." macro onto your action bar.")
end

local function CreateMarkList()
    marks=MakePanel("EtherealUIMarkingPanel","Marking",240,290,-260,-120,"marks",true)
    infoText=marks:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    infoText:SetPoint("TOP",marks,"TOP",0,-40); infoText:SetWidth(212); infoText:SetHeight(80); infoText:SetJustifyV("TOP")
    for i,m in ipairs(MARKS) do
        local b=CreateFrame("Button",nil,marks,"SecureActionButtonTemplate,UIPanelButtonTemplate")
        b:SetSize(102,30)
        b:SetPoint("TOPLEFT",marks,"TOPLEFT",14+((i-1)%2)*110,-130-math.floor((i-1)/2)*36)
        local icon=m[2]>0 and ("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_"..m[2]..":16|t ") or ""
        b:SetText(icon..m[1])
        b:RegisterForClicks("AnyUp","AnyDown")
        b:SetAttribute("type","macro"); b:SetAttribute("macrotext","/tm "..m[2])
    end
    local make=CreateFrame("Button",nil,marks,"UIPanelButtonTemplate")
    make:SetSize(102,30); make:SetPoint("TOPLEFT",marks,"TOPLEFT",124,-238); make:SetText("Make Macro")
    make:SetScript("OnClick",function() EtherealUI:MakeMarkMacro() end)
end

function EtherealUI:ToggleMarkingUI()
    if InCombatLockdown() then Say("Open this before the fight. The buttons keep working in combat."); return end
    if not marks then CreateMarkList() end
    local show=not marks:IsShown()
    if show then marks:Show() else marks:Hide() end
    DB().marksShown=show; self:RefreshMarkInfo()
end

function EtherealUI:ToggleCombatUI()
    if not menu then return end
    if menu:IsShown() then menu:Hide(); DB().menuShown=false else menu:Show(); DB().menuShown=true end
end

function EtherealUI:InitCombat()
    menu=MakePanel("EtherealUICombatPanel","Combat",180,150,260,40,"menu",false)
    local b=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
    b:SetSize(140,24); b:SetPoint("TOP",menu,"TOP",0,-44); b:SetText("Target")
    b:SetScript("OnClick",function() EtherealUI:ToggleTargetUI() end)
    local mb=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
    mb:SetSize(140,24); mb:SetPoint("TOP",menu,"TOP",0,-74); mb:SetText("Marking")
    mb:SetScript("OnClick",function() EtherealUI:ToggleMarkingUI() end)
    local hk=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate")
    hk:SetSize(140,24); hk:SetPoint("TOP",menu,"TOP",0,-104); hk:SetText("AutoMark Keys")
    hk:SetScript("OnClick",function() EtherealUI:ToggleHotkeysUI() end)
    local t=CreateFrame("Frame")
    t:RegisterEvent("PLAYER_TARGET_CHANGED")
    t:SetScript("OnEvent",function() EtherealUI:RefreshMarkInfo() end)
    if not InCombatLockdown() then CreateMarkList() end
    local f=CreateFrame("Frame")
    for _,e in ipairs({"GROUP_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED","UNIT_NAME_UPDATE","PLAYER_ROLES_ASSIGNED"}) do pcall(f.RegisterEvent,f,e) end
    f:SetScript("OnEvent",function()
        if not list and not InCombatLockdown() then CreateTargetList() end
        if not marks and not InCombatLockdown() then CreateMarkList() end
        EtherealUI:RefreshMarkInfo()
        EtherealUI:RefreshTargetUI()
    end)
    if not InCombatLockdown() then CreateTargetList() end
end
