-- EtherealUI Hotkeys: keys for your custom buttons and for raid marks
EtherealUI=EtherealUI or {}
local panel,waiting,catcher
local rows,secure={},{}
local page=1
local MARKS={{"mine","Mark my target (Diamond)",3},{"skull","Mark Kill (Skull)",8},{"cross","Mark Kill 2 (Cross)",7},{"moon","Mark Sleep (Moon)",5},{"square","Mark Trap (Square)",6}}
local function DB() EtherealUIDB.hotkeys=EtherealUIDB.hotkeys or {marks={}}; return EtherealUIDB.hotkeys end
local function Say(msg) print("|cff9d7bff[EtherealUI Hotkeys]|r "..msg) end

-- A hidden secure button that a key (or /click) can press
local function Secure(name,body)
    local b=secure[name]
    if not b then
        b=CreateFrame("Button",name,UIParent,"SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp","AnyDown"); b:SetAttribute("useOnKeyDown",false)
        secure[name]=b
    end
    b:SetAttribute("type","macro"); b:SetAttribute("macrotext",body)
    return name
end

local function Actions()
    local out={}
    for _,m in ipairs(MARKS) do
        out[#out+1]={label=m[2],button="EtherealUIMark_"..m[1],body="/tm [@softenemy,harm,nodead][] "..m[3],
            get=function() return DB().marks[m[1]] end,set=function(k) DB().marks[m[1]]=k end}
    end
    local custom=EtherealUIDB.buttons and EtherealUIDB.buttons.list or {}
    for i,e in ipairs(custom) do
        out[#out+1]={label="Button: "..e.name,button="EtherealUIKey_"..i,body=e.body,
            get=function() return e.key end,set=function(k) e.key=k end}
    end
    return out
end

local owner=CreateFrame("Frame","EtherealUIHotkeyOwner")
function EtherealUI:ApplyHotkeys()
    if InCombatLockdown() then return end
    ClearOverrideBindings(owner)
    for _,a in ipairs(Actions()) do
        Secure(a.button,a.body)
        if a.get() then SetOverrideBindingClick(owner,true,a.get(),a.button,"LeftButton") end
    end
end

local function Refresh()
    if not panel or not panel:IsShown() then return end
    local list=Actions()
    local pages=math.max(1,math.ceil(#list/10))
    page=math.min(page,pages)
    for i=1,10 do
        local row,a=rows[i],list[(page-1)*10+i]
        row.action=a
        if a then
            row.label:SetText(a.label); row.key:SetText(a==nil and "" or (a.get() or "Set key")); row:Show()
        else row:Hide() end
    end
    panel.count:SetText("Page "..page.." of "..pages)
end

local function Assign(action,key)
    -- one key, one action
    for _,a in ipairs(Actions()) do if a.get()==key then a.set(nil) end end
    action.set(key); EtherealUI:ApplyHotkeys()
end

local MODIFIER={LSHIFT=1,RSHIFT=1,LCTRL=1,RCTRL=1,LALT=1,RALT=1}
local function Finish(key)
    if not waiting or MODIFIER[key] then return end
    local action=waiting; waiting=nil; catcher:Hide()
    if key=="ESCAPE" then Refresh(); return end
    if InCombatLockdown() then Say("Change hotkeys after combat."); return end
    if IsShiftKeyDown() then key="SHIFT-"..key end
    if IsControlKeyDown() then key="CTRL-"..key end
    if IsAltKeyDown() then key="ALT-"..key end
    Assign(action,key); Refresh()
end

local function Create()
    panel=CreateFrame("Frame","EtherealUIHotkeyPanel",UIParent,"BackdropTemplate")
    panel:SetSize(400,360); panel:SetPoint("CENTER",UIParent,"CENTER",0,0); panel:SetFrameStrata("HIGH")
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local t=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); t:SetPoint("TOP",panel,"TOP",0,-14); t:SetText("|cff9d7bffHotkeys|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton"); close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)
    local function Btn(parent,text,w,fn)
        local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"); b:SetSize(w,22); b:SetText(text); b:SetScript("OnClick",fn); return b
    end
    for i=1,10 do
        local row=CreateFrame("Frame",nil,panel); row:SetSize(372,22); row:SetPoint("TOPLEFT",panel,"TOPLEFT",14,-42-(i-1)*26)
        row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(194); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
        row.key=Btn(row,"Set key",120,function()
            if InCombatLockdown() then Say("Change hotkeys after combat."); return end
            waiting=row.action; row.key:SetText("Press a key..."); catcher:Show()
        end)
        row.key:SetPoint("LEFT",row,"LEFT",200,0)
        Btn(row,"Clear",48,function()
            if InCombatLockdown() then return end
            row.action.set(nil); EtherealUI:ApplyHotkeys(); Refresh()
        end):SetPoint("LEFT",row,"LEFT",322,0)
        rows[i]=row
    end
    Btn(panel,"< Prev",70,function() page=math.max(1,page-1); Refresh() end):SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",14,12)
    Btn(panel,"Next >",70,function() page=page+1; Refresh() end):SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-14,12)
    panel.count=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); panel.count:SetPoint("BOTTOM",panel,"BOTTOM",0,18)
    catcher=CreateFrame("Frame",nil,panel); catcher:SetAllPoints(panel); catcher:Hide()
    catcher:EnableKeyboard(true); catcher:SetScript("OnKeyDown",function(_,key) Finish(key) end)
    if catcher.EnableGamePadButton then catcher:EnableGamePadButton(true); catcher:SetScript("OnGamePadButtonDown",function(_,key) Finish(key) end) end
    panel:SetScript("OnHide",function() waiting=nil; catcher:Hide() end)
    panel:Hide()
end

function EtherealUI:ToggleHotkeysUI()
    if not panel then Create() end
    if panel:IsShown() then panel:Hide() else panel:Show(); self:ApplyHotkeys(); Refresh() end
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function() if EtherealUIDB then EtherealUI:ApplyHotkeys() end end)
