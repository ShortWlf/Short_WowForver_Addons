-- EtherealUI Buttons: your own on-screen buttons that run a macro, spell or item
EtherealUI=EtherealUI or {}
local panel,nameBox,bodyBox,slotIcon,saveBtn,lockBox,listFrame
local editing,pickedIcon -- index being edited, icon taken from a dragged spell
local screen,rows={},{}
local QUESTION="Interface\\Icons\\INV_Misc_QuestionMark"
local function DB() EtherealUIDB.buttons=EtherealUIDB.buttons or {list={},locked=false}; return EtherealUIDB.buttons end
local function Say(msg) print("|cff9d7bff[EtherealUI Buttons]|r "..msg) end
local function InFight() if InCombatLockdown() then Say("Buttons can't be changed during combat."); return true end end

---------------------------------------------------------------- Buttons on screen
-- Unlocked = drag to move (clicking does nothing). Locked = clicking runs the macro.
local function ScreenButton(i)
    if screen[i] then return screen[i] end
    local b=CreateFrame("Button","EtherealUIButton"..i,UIParent,"SecureActionButtonTemplate")
    b:SetSize(36,36); b:SetClampedToScreen(true); b:SetMovable(true)
    b:RegisterForClicks("AnyUp","AnyDown"); b:RegisterForDrag("LeftButton")
    b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetAllPoints(b)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
    b.name=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); b.name:SetPoint("TOP",b,"BOTTOM",0,-1)
    b:SetScript("OnDragStart",function(s) if not DB().locked and not InCombatLockdown() then s:StartMoving() end end)
    b:SetScript("OnDragStop",function(s)
        if InCombatLockdown() then return end
        s:StopMovingOrSizing()
        local e=DB().list[i]
        if e then local pt,_,rp,x,y=s:GetPoint(); e.point,e.relPoint,e.x,e.y=pt,rp,x,y end
    end)
    screen[i]=b; return b
end

function EtherealUI:ApplyButtons()
    if InCombatLockdown() then return end
    local d=DB()
    for i,e in ipairs(d.list) do
        local b=ScreenButton(i)
        b.icon:SetTexture(e.icon or QUESTION); b.name:SetText(e.name)
        b:SetAttribute("type",d.locked and "macro" or nil)
        b:SetAttribute("macrotext",e.body)
        b:ClearAllPoints()
        if e.point then b:SetPoint(e.point,UIParent,e.relPoint or e.point,e.x or 0,e.y or 0)
        else b:SetPoint("CENTER",UIParent,"CENTER",((i-1)%8)*44-150,-160-math.floor((i-1)/8)*54) end
        b:Show()
    end
    for i=#d.list+1,#screen do screen[i]:Hide() end
    if self.ApplyHotkeys then self:ApplyHotkeys() end
end

---------------------------------------------------------------- Editor
local RefreshList

local function ClearEditor()
    editing,pickedIcon=nil,nil
    nameBox:SetText(""); bodyBox:SetText(""); slotIcon:SetTexture(QUESTION); saveBtn:SetText("Create Button")
end

local function Save()
    if InFight() then return end
    local name=strtrim(nameBox:GetText() or "")
    local body=strtrim(bodyBox:GetText() or "")
    if name=="" or body=="" then Say("Give the button a name and a command."); return end
    local d=DB()
    local e=editing and d.list[editing] or {}
    e.name,e.body,e.icon=name,body,pickedIcon or e.icon
    if not editing then d.list[#d.list+1]=e end
    ClearEditor(); RefreshList(); EtherealUI:ApplyButtons()
end

-- Drag a spell, item or macro onto the square to fill in the editor
local function TakeCursor()
    local kind,a,b,c=GetCursorInfo()
    local name,body,icon
    if kind=="spell" then
        local id=c or a
        name=(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id))
        icon=(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)) or (GetSpellTexture and GetSpellTexture(id))
        body=name and ("/cast "..name)
    elseif kind=="item" then
        name=(C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(a)) or "Item"
        icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(a)
        body="/use item:"..a
    elseif kind=="macro" then
        name,icon,body=GetMacroInfo(a)
    end
    if not body then return end
    ClearCursor()
    pickedIcon=icon; slotIcon:SetTexture(icon or QUESTION)
    bodyBox:SetText(body)
    if strtrim(nameBox:GetText() or "")=="" then nameBox:SetText(name or "") end
end

RefreshList=function()
    local list=DB().list
    for i,e in ipairs(list) do
        local row=rows[i]
        if not row then
            row=CreateFrame("Frame",nil,listFrame); row:SetSize(286,22)
            row:SetPoint("TOPLEFT",listFrame,"TOPLEFT",0,-(i-1)*24)
            row.label=row:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(170)
            row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
            local function Small(text,x,w,fn)
                local s=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
                s:SetSize(w,20); s:SetPoint("LEFT",row,"LEFT",x,0); s:SetText(text); s:SetScript("OnClick",fn)
            end
            Small("Edit",178,48,function()
                local item=DB().list[i]; if not item then return end
                editing,pickedIcon=i,item.icon
                nameBox:SetText(item.name); bodyBox:SetText(item.body); slotIcon:SetTexture(item.icon or QUESTION)
                saveBtn:SetText("Save Changes")
            end)
            Small("Delete",230,56,function()
                if InFight() then return end
                table.remove(DB().list,i); ClearEditor(); RefreshList(); EtherealUI:ApplyButtons()
            end)
            rows[i]=row
        end
        row.label:SetText(e.name); row:Show()
    end
    for i=#list+1,#rows do rows[i]:Hide() end
    listFrame:SetHeight(math.max(1,#list*24))
end

local function Box(parent,x,y,w,h,multi)
    local frame=CreateFrame("Frame",nil,parent,"BackdropTemplate")
    frame:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); frame:SetSize(w,h)
    frame:SetBackdrop({bgFile="Interface\\Tooltips\\UI-Tooltip-Background",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
    frame:SetBackdropColor(0,0,0,0.8)
    local e=CreateFrame("EditBox",nil,frame)
    e:SetPoint("TOPLEFT",frame,"TOPLEFT",8,-6); e:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT",-8,6)
    e:SetFontObject("ChatFontNormal"); e:SetAutoFocus(false); e:SetMultiLine(multi)
    e:SetMaxLetters(multi and 255 or 20)
    e:SetScript("OnEscapePressed",function(s) s:ClearFocus() end)
    frame:EnableMouse(true); frame:SetScript("OnMouseDown",function() e:SetFocus() end)
    return e
end

-- Grid of the game's macro icons
local picker,icons,iconPage=nil,{},1
local function ShowIcons()
    if not picker then
        picker=CreateFrame("Frame",nil,panel,"BackdropTemplate")
        picker:SetSize(264,300); picker:SetPoint("TOPLEFT",panel,"TOPRIGHT",4,0)
        picker:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
        picker:EnableMouse(true)
        if GetMacroIcons then GetMacroIcons(icons) end
        if GetMacroItemIcons then GetMacroItemIcons(icons) end
        local cells={}
        local function Fill()
            local pages=math.max(1,math.ceil(#icons/36))
            iconPage=(iconPage-1)%pages+1
            for i,cell in ipairs(cells) do
                local icon=icons[(iconPage-1)*36+i]
                if type(icon)=="string" and not icon:find("\\") then icon="Interface\\Icons\\"..icon end
                cell.value=icon; cell.tex:SetTexture(icon)
                if icon then cell:Show() else cell:Hide() end
            end
        end
        for i=1,36 do
            local c=CreateFrame("Button",nil,picker); c:SetSize(38,38)
            c:SetPoint("TOPLEFT",picker,"TOPLEFT",12+((i-1)%6)*40,-12-math.floor((i-1)/6)*40)
            c.tex=c:CreateTexture(nil,"ARTWORK"); c.tex:SetAllPoints(c)
            c:SetScript("OnClick",function(s) pickedIcon=s.value; slotIcon:SetTexture(s.value); picker:Hide() end)
            cells[i]=c
        end
        local function Turn(text,point,x,step)
            local b=CreateFrame("Button",nil,picker,"UIPanelButtonTemplate"); b:SetSize(80,22)
            b:SetPoint(point,picker,point,x,12); b:SetText(text); b:SetScript("OnClick",function() iconPage=iconPage+step; Fill() end)
        end
        Turn("< Prev","BOTTOMLEFT",12,-1); Turn("Next >","BOTTOMRIGHT",-12,1)
        Fill(); picker:Hide()
    end
    if picker:IsShown() then picker:Hide() else picker:Show() end
end

local function CreatePanel()
    panel=CreateFrame("Frame","EtherealUIButtonsPanel",UIParent,"BackdropTemplate")
    panel:SetSize(340,470); panel:SetPoint("CENTER",UIParent,"CENTER",240,20); panel:SetFrameStrata("HIGH")
    panel:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
    panel:SetMovable(true); panel:EnableMouse(true); panel:RegisterForDrag("LeftButton"); panel:SetClampedToScreen(true)
    panel:SetScript("OnDragStart",function(s) s:StartMoving() end)
    panel:SetScript("OnDragStop",function(s) s:StopMovingOrSizing() end)
    local function Text(text,x,y,font)
        local t=panel:CreateFontString(nil,"OVERLAY",font or "GameFontNormalSmall")
        t:SetPoint("TOPLEFT",panel,"TOPLEFT",x,y); t:SetText(text); return t
    end
    local title=panel:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOP",panel,"TOP",0,-14); title:SetText("|cff9d7bffButtons|r")
    local close=CreateFrame("Button",nil,panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-4,-4)

    Text("Name",18,-40); nameBox=Box(panel,16,-54,250,30,false)
    local slot=CreateFrame("Button",nil,panel)
    slot:SetSize(36,36); slot:SetPoint("TOPLEFT",panel,"TOPLEFT",286,-51)
    slotIcon=slot:CreateTexture(nil,"ARTWORK"); slotIcon:SetAllPoints(slot); slotIcon:SetTexture(QUESTION)
    slot:SetScript("OnReceiveDrag",TakeCursor); slot:SetScript("OnClick",function() if GetCursorInfo() then TakeCursor() else ShowIcons() end end)
    Text("Command. Click the square for icons, or drag onto it.",18,-92)
    bodyBox=Box(panel,16,-106,308,96,true)

    saveBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    saveBtn:SetSize(130,24); saveBtn:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-208); saveBtn:SetScript("OnClick",Save)
    local clear=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    clear:SetSize(70,24); clear:SetPoint("LEFT",saveBtn,"RIGHT",6,0); clear:SetText("Clear"); clear:SetScript("OnClick",ClearEditor)

    -- quick starts for common emotes
    local quick={{"Sit","/sit"},{"Lie","/lay"},{"Dance","/dance"},{"Wave","/wave"}}
    for i,q in ipairs(quick) do
        local s=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        s:SetSize(74,22); s:SetPoint("TOPLEFT",panel,"TOPLEFT",16+(i-1)*78,-238); s:SetText(q[1])
        s:SetScript("OnClick",function() ClearEditor(); nameBox:SetText(q[1]); bodyBox:SetText(q[2]) end)
    end

    lockBox=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate")
    lockBox:SetPoint("TOPLEFT",panel,"TOPLEFT",14,-266); lockBox:SetChecked(DB().locked and true or false)
    lockBox:SetScript("OnClick",function(s)
        if InFight() then s:SetChecked(DB().locked and true or false); return end
        DB().locked=s:GetChecked() and true or false; EtherealUI:ApplyButtons()
    end)
    Text("Lock buttons (lock to use, unlock to drag)",46,-276,"GameFontHighlightSmall")

    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-300); scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-34,14)
    listFrame=CreateFrame("Frame",nil,scroll); listFrame:SetSize(286,1); scroll:SetScrollChild(listFrame)
    ClearEditor(); RefreshList(); panel:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames,"EtherealUIButtonsPanel") end
end

function EtherealUI:ToggleButtonsUI()
    if not panel then CreatePanel() end
    if panel:IsShown() then panel:Hide() else panel:Show(); RefreshList() end
end

local f=CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN"); f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent",function() if EtherealUIDB then EtherealUI:ApplyButtons() end end)
