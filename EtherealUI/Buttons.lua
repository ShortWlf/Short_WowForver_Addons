-- EtherealUI Buttons: your own on-screen buttons that run a macro, spell or item
EtherealUI=EtherealUI or {}
local panel,nameBox,bodyBox,slotIcon,saveBtn,lockBox,listFrame
local resetIndex=0
local resetBtn
local editing,pickedIcon,pickedByHand -- index being edited, chosen icon, was it picked from the grid
local screen,rows={},{}
local QUESTION="Interface\\Icons\\INV_Misc_QuestionMark"
local function DB() EtherealUIDB.buttons=EtherealUIDB.buttons or {list={},locked=false}; return EtherealUIDB.buttons end
local function Say(msg) print("|cff9d7bff[EtherealUI Buttons]|r "..msg) end
local function InFight() if InCombatLockdown() then Say("Buttons can't be changed during combat."); return true end end

---------------------------------------------------------------- #showtooltip
local DEFAULT="#showtooltip\n"

-- Work out which spell or item a button is about. Returns kind, id, icon
local function Resolve(body)
    if not body or not body:find("#showtooltip",1,true) then return end
    local arg=body:match("#showtooltip[ \t]+([^\n]+)")
    if not arg then
        for line in body:gmatch("[^\n]+") do
            local cmd,rest=line:match("^/(%a+)%s+(.+)")
            if cmd=="cast" or cmd=="use" or cmd=="castsequence" then
                arg=rest
                if cmd=="castsequence" then
                    local seq=SecureCmdOptionParse and SecureCmdOptionParse(rest) or rest
                    local _,item,spell
                    if seq and QueryCastSequence then _,item,spell=QueryCastSequence(seq) end
                    arg=spell or item or (seq and seq:gsub("^reset=%S+%s*",""):match("^[^,]+"))
                end
                break
            end
        end
    end
    if arg and SecureCmdOptionParse then arg=SecureCmdOptionParse(arg) end
    if not arg or arg=="" then return end
    arg=strtrim(arg)
    local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(arg)
    if info then return "spell",info.spellID,info.iconID end
    if C_Item and C_Item.GetItemInfoInstant then
        local id,_,_,_,icon=C_Item.GetItemInfoInstant(arg)
        if id then return "item",id,icon end
    end
end

-- An icon you picked yourself always wins; otherwise follow #showtooltip
local function IconFor(e)
    if e.custom then return e.icon end
    local _,_,icon=Resolve(e.body)
    return icon or e.icon or QUESTION
end

local function ShowTooltip(b)
    local e=DB().list[b.index]; if not e then return end
    GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
    local kind,id=Resolve(e.body)
    if kind=="spell" then GameTooltip:SetSpellByID(id)
    elseif kind=="item" then GameTooltip:SetItemByID(id)
    else GameTooltip:SetText(e.name) end
    GameTooltip:Show()
end

-- Combo timer choices (seconds, or when to start over). Index 0 = off
local RESETS={"3","6","10","15","30","target","combat","combat/target"}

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
    b.index=i
    b:SetScript("OnEnter",ShowTooltip)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    screen[i]=b; return b
end

function EtherealUI:ApplyButtons()
    if InCombatLockdown() then return end
    local d=DB()
    for i,e in ipairs(d.list) do
        local b=ScreenButton(i)
        b.icon:SetTexture(IconFor(e)); b.name:SetText(e.name)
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
    editing,pickedIcon,pickedByHand=nil,nil,nil
    resetIndex=0; if resetBtn then resetBtn:SetText("Timer: off") end
    nameBox:SetText(""); bodyBox:SetText(DEFAULT); slotIcon:SetTexture(QUESTION); saveBtn:SetText("Create Button")
end

-- Action bars only take real game macros, so make one from the button and put it on the cursor
local function ToBar(e)
    if not e or InFight() then return end
    e.macro=e.macro or ("E:"..string.sub(e.name,1,14))
    local icon=e.custom and e.icon or "INV_MISC_QUESTIONMARK" -- the ? lets #showtooltip pick the icon
    local index=GetMacroIndexByName(e.macro)
    if index and index>0 then EditMacro(index,e.macro,icon,e.body)
    else
        local ok,new=pcall(CreateMacro,e.macro,icon,e.body)
        if not ok or not new then Say("Couldn't make the macro. Your macro list may be full."); return end
    end
    PickupMacro(e.macro)
    Say("Drop it on an action bar slot.")
end

local function Save()
    if InFight() then return end
    local name=strtrim(nameBox:GetText() or "")
    local body=strtrim(bodyBox:GetText() or "")
    if name=="" or body=="" or body=="#showtooltip" then Say("Give the button a name and a command."); return end
    local d=DB()
    local e=editing and d.list[editing] or {}
    e.name,e.body,e.icon=name,body,pickedIcon or e.icon
    if pickedByHand then e.custom=true end
    e.timer=nil
    if not editing then d.list[#d.list+1]=e end
    -- keep the action bar copy up to date
    if e.macro and (GetMacroIndexByName(e.macro) or 0)>0 then
        EditMacro(GetMacroIndexByName(e.macro),e.macro,e.custom and e.icon or "INV_MISC_QUESTIONMARK",e.body)
    end
    ClearEditor(); RefreshList(); EtherealUI:ApplyButtons()
end

local PLACEHOLDER="Spell Name"
local lastSkill -- the last spell or item dragged in
local function Plain(text) return (text:gsub("%%","%%%%")) end

-- Drag a spell, item or macro onto the square or the command box
local function TakeCursor(toBox)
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
    pickedIcon,pickedByHand=icon,nil; slotIcon:SetTexture(icon or QUESTION)
    local current=bodyBox:GetText() or ""
    if kind~="macro" and name then
        lastSkill=name
        if current:find(PLACEHOLDER,1,true) then -- fill in a template
            body=current:gsub(PLACEHOLDER,Plain(name))
        elseif toBox==true and strtrim(current)~="" and strtrim(current)~="#showtooltip" then
            body=strtrim(current).."\n"..body -- add it under what you already typed
        end
    end
    if not body:find("#showtooltip",1,true) then body=DEFAULT..body end
    if #body>255 then print("|cff9d7bff[EtherealUI Buttons]|r That would pass the 255 character limit."); return end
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
            row.label:SetPoint("LEFT",row,"LEFT",2,0); row.label:SetWidth(116)
            -- drag the name straight onto a bar, or use the To Bar button
            row:EnableMouse(true); row:RegisterForDrag("LeftButton")
            row:SetScript("OnDragStart",function() ToBar(DB().list[i]) end)
            row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
            local function Small(text,x,w,fn)
                local s=CreateFrame("Button",nil,row,"UIPanelButtonTemplate")
                s:SetSize(w,20); s:SetPoint("LEFT",row,"LEFT",x,0); s:SetText(text); s:SetScript("OnClick",fn)
            end
            Small("To Bar",122,54,function() ToBar(DB().list[i]) end)
            Small("Edit",178,48,function()
                local item=DB().list[i]; if not item then return end
                editing,pickedIcon=i,item.icon
                local r=item.body:match("/castsequence%s+reset=(%S+)")
                resetIndex=0
                for n,v in ipairs(RESETS) do if v==r then resetIndex=n end end
                resetBtn:SetText("Timer: "..(r and (tonumber(r) and r.."s" or r) or "off"))
                nameBox:SetText(item.name); bodyBox:SetText(item.body); slotIcon:SetTexture(item.icon or QUESTION)
                saveBtn:SetText("Save Changes")
            end)
            Small("Delete",230,56,function()
                if InFight() then return end
                table.remove(DB().list,i); ClearEditor(); RefreshList(); EtherealUI:ApplyButtons()
            end)
            rows[i]=row
        end
        row.label:SetText("|T"..tostring(e.icon or QUESTION)..":16|t "..e.name); row:Show()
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

-- Ready-made commands. %s is replaced with your skill.
local TEMPLATES={
    {"Cast skill","/cast %s"},
    {"Attack + cast","/startattack\n/cast %s"},
    {"Cast on mouseover","/cast [@mouseover,help,nodead][] %s"},
    {"Cast on yourself","/cast [@player] %s"},
    {"Shift casts on self","/cast [mod:shift,@player][] %s"},
    {"Stop casting, then cast","/stopcasting\n/cast %s"},
    {"Skill sequence","/castsequence reset=target %s, %s"},
    {"Auto attack on","/startattack"},
    {"Auto attack off","/stopattack"},
    {"Hunter: Auto Shot","/cast !Auto Shot"},
    {"Pet attack","/petattack"},
    {"Pet: toggle autocast","/petautocasttoggle %s"},
    {"Use top trinket","/use 13"},
    {"Next enemy","/targetenemy"},
    {"Help party member 1","/assist party1"},
    {"Dismount","/dismount"},
}
local templates
local function ShowTemplates()
    if not templates then
        templates=CreateFrame("Frame",nil,panel,"BackdropTemplate")
        templates:SetSize(200,44+#TEMPLATES*24); templates:SetPoint("TOPRIGHT",panel,"TOPLEFT",-4,0)
        templates:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
        templates:EnableMouse(true); templates:SetClampedToScreen(true)
        local x=CreateFrame("Button",nil,templates,"UIPanelCloseButton"); x:SetPoint("TOPRIGHT",templates,"TOPRIGHT",-2,-2)
        x:SetScript("OnClick",function() templates:Hide() end)
        for i,t in ipairs(TEMPLATES) do
            local b=CreateFrame("Button",nil,templates,"UIPanelButtonTemplate")
            b:SetSize(174,22); b:SetPoint("TOP",templates,"TOP",0,-32-(i-1)*24); b:SetText(t[1])
            b:SetScript("OnClick",function()
                -- use the dragged skill, or the one already in the box
                local skill=lastSkill or (bodyBox:GetText() or ""):match("/cast%s+([^%[!\n][^\n;]*)") or PLACEHOLDER
                bodyBox:SetText(DEFAULT..t[2]:gsub("%%s",Plain(skill)))
                if strtrim(nameBox:GetText() or "")=="" then nameBox:SetText(string.sub(t[1],1,20)) end
                templates:Hide()
            end)
        end
        templates:Hide()
    end
    if templates:IsShown() then templates:Hide() else templates:Show() end
end

-- Grid of the game's macro icons
local picker,icons,iconPage=nil,{},1
local function ShowIcons()
    if not picker then
        picker=CreateFrame("Frame",nil,panel,"BackdropTemplate")
        picker:SetSize(264,324); picker:SetPoint("TOPLEFT",panel,"TOPRIGHT",4,0)
        picker:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=16,insets={left=5,right=5,top=5,bottom=5}})
        picker:EnableMouse(true)
        if GetMacroIcons then GetMacroIcons(icons) end
        if GetMacroItemIcons then GetMacroItemIcons(icons) end
        if #icons==0 then -- backup set if the game gives no icon list
            for _,n in ipairs({"INV_Misc_QuestionMark","INV_Misc_Food_14","INV_Misc_Bag_08","INV_Misc_Rune_01","Ability_Mount_RidingHorse",
                "Spell_Nature_Sleep","Spell_Holy_HolyBolt","Ability_Warrior_Charge","Spell_Fire_FireBolt02","Spell_Frost_FrostBolt02",
                "Ability_Stealth","INV_Sword_04","INV_Shield_04","INV_Potion_54","INV_Misc_Map_01","Ability_Hunter_SniperShot"}) do icons[#icons+1]=n end
        end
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
            c:SetPoint("TOPLEFT",picker,"TOPLEFT",12+((i-1)%6)*40,-36-math.floor((i-1)/6)*40)
            c.tex=c:CreateTexture(nil,"ARTWORK"); c.tex:SetAllPoints(c)
            c:SetScript("OnClick",function(s) pickedIcon,pickedByHand=s.value,true; slotIcon:SetTexture(s.value); picker:Hide() end)
            cells[i]=c
        end
        local function Turn(text,point,x,step)
            local b=CreateFrame("Button",nil,picker,"UIPanelButtonTemplate"); b:SetSize(80,22)
            b:SetPoint(point,picker,point,x,12); b:SetText(text); b:SetScript("OnClick",function() iconPage=iconPage+step; Fill() end)
        end
        local x=CreateFrame("Button",nil,picker,"UIPanelCloseButton"); x:SetPoint("TOPRIGHT",picker,"TOPRIGHT",-2,-2)
        x:SetScript("OnClick",function() picker:Hide() end)
        Turn("< Prev","BOTTOMLEFT",12,-1); Turn("Next >","BOTTOMRIGHT",-12,1)
        Fill(); picker:Hide()
    end
    if picker:IsShown() then picker:Hide() else picker:Show() end
end

local function CreatePanel()
    panel=CreateFrame("Frame","EtherealUIButtonsPanel",UIParent,"BackdropTemplate")
    panel:SetSize(340,496); panel:SetPoint("CENTER",UIParent,"CENTER",240,20); panel:SetFrameStrata("HIGH")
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
    Text("Command (drag a skill or item into the box)",18,-92)
    bodyBox=Box(panel,16,-106,308,96,true)
    -- the command box accepts drags too
    local function Dropped() if GetCursorInfo() then TakeCursor(true) end end
    local holder=bodyBox:GetParent()
    holder:SetScript("OnReceiveDrag",Dropped)
    holder:SetScript("OnMouseDown",function() if GetCursorInfo() then TakeCursor(true) else bodyBox:SetFocus() end end)
    bodyBox:SetScript("OnReceiveDrag",Dropped)
    bodyBox:HookScript("OnMouseDown",Dropped)

    saveBtn=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    saveBtn:SetSize(130,24); saveBtn:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-208); saveBtn:SetScript("OnClick",Save)
    local clear=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    clear:SetSize(70,24); clear:SetPoint("LEFT",saveBtn,"RIGHT",6,0); clear:SetText("Clear"); clear:SetScript("OnClick",ClearEditor)
    local choose=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    choose:SetSize(102,24); choose:SetPoint("LEFT",clear,"RIGHT",6,0); choose:SetText("Choose Icon"); choose:SetScript("OnClick",ShowIcons)

    -- quick starts for common emotes
    local quick={{"Sit","/sit"},{"Lie","/lay"},{"Dance","/dance"},{"Wave","/wave"}}
    for i,q in ipairs(quick) do
        local s=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        s:SetSize(56,22); s:SetPoint("TOPLEFT",panel,"TOPLEFT",16+(i-1)*59,-238); s:SetText(q[1])
        s:SetScript("OnClick",function() ClearEditor(); nameBox:SetText(q[1]); bodyBox:SetText(DEFAULT..q[2]) end)
    end

    local pre=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    pre:SetSize(72,22); pre:SetPoint("TOPLEFT",panel,"TOPLEFT",252,-238); pre:SetText("Templates"); pre:SetScript("OnClick",ShowTemplates)

    -- combo maker: turns your /cast lines into one button that steps through them
    local function Row2(text,x,w,fn)
        local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
        b:SetSize(w,22); b:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-264); b:SetText(text); b:SetScript("OnClick",fn); return b
    end
    local function MakeCombo()
        local keep,skills,at={},{},nil
        for line in (bodyBox:GetText() or ""):gmatch("[^\n]+") do
            local skill=line:match("^/cast%s+(.+)$")
            if skill then
                skills[#skills+1]=strtrim((skill:gsub("%b[]","")))
                at=at or #keep+1
            else keep[#keep+1]=line end
        end
        if #skills<2 then Say("Drag at least two skills into the box first."); return end
        table.insert(keep,at,"/castsequence "..(RESETS[resetIndex] and ("reset="..RESETS[resetIndex].." ") or "")..table.concat(skills,", "))
        local body=table.concat(keep,"\n")
        if #body>255 then Say("That combo is over 255 characters."); return end
        bodyBox:SetText(body)
    end
    Row2("Make Combo",16,94,MakeCombo)
    resetBtn=Row2("Timer: off",114,116,function()
        resetIndex=(resetIndex+1)%(#RESETS+1) -- 0 is off
        local r=RESETS[resetIndex]
        resetBtn:SetText("Timer: "..(r and (tonumber(r) and r.."s" or r) or "off"))
        local body=bodyBox:GetText() or ""
        if body:find("/castsequence",1,true) then
            body=body:gsub("(/castsequence%s+)reset=%S+%s+","%1") -- drop the old timer
            if r then body=body:gsub("/castsequence%s+","/castsequence reset="..r.." ",1) end
            bodyBox:SetText((body))
        elseif r then
            Say("Timer only applies to combos. Press Make Combo if you want one.")
        end
    end)

    lockBox=CreateFrame("CheckButton",nil,panel,"UICheckButtonTemplate")
    lockBox:SetPoint("TOPLEFT",panel,"TOPLEFT",14,-292); lockBox:SetChecked(DB().locked and true or false)
    lockBox:SetScript("OnClick",function(s)
        if InFight() then s:SetChecked(DB().locked and true or false); return end
        DB().locked=s:GetChecked() and true or false; EtherealUI:ApplyButtons()
    end)
    Text("Lock buttons (lock to use, unlock to drag)",46,-302,"GameFontHighlightSmall")

    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-326); scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-34,14)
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
for _,e in ipairs({"MODIFIER_STATE_CHANGED","PLAYER_TARGET_CHANGED","SPELLS_CHANGED","UNIT_SPELLCAST_SUCCEEDED"}) do pcall(f.RegisterEvent,f,e) end
local queued
f:SetScript("OnEvent",function(_,event,unit)
    if not EtherealUIDB then return end
    if event=="PLAYER_LOGIN" or event=="PLAYER_REGEN_ENABLED" then EtherealUI:ApplyButtons(); return end
    if queued or (event=="UNIT_SPELLCAST_SUCCEEDED" and unit~="player") then return end
    queued=true
    C_Timer.After(0.2,function() -- only swaps pictures, so it is safe in combat
        queued=false
        for i,e in ipairs(DB().list) do if screen[i] then screen[i].icon:SetTexture(IconFor(e)) end end
    end)
end)
