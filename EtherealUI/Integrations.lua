-- EtherealUI Integrations: MapWise, TomTom, QuestieDB (all optional)
EtherealUI = EtherealUI or {}
EtherealUI.integrations = {}

local function IsLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    if IsAddOnLoaded then return IsAddOnLoaded(name) end
    return false
end

function EtherealUI:InitIntegrations()
    local i = self.integrations
    i.tomtom = IsLoaded("TomTom") and TomTom ~= nil
    i.mapwise = IsLoaded("MapWise") and (MapWiseAPI ~= nil or MapWise ~= nil)
    i.questie = IsLoaded("Questie") -- NOT used. Only warned about.
    i.questieDB = false
    self.LibQuestieDB = nil
    if self:GetConfig("useQuestieDB") and GetLibQuestieDB then
        -- Try newest contract first, fall back if their QuestieDB is older.
        for _, contract in ipairs({7, 6, 1}) do
            local ok, lib = pcall(GetLibQuestieDB, contract, "EtherealUI", function() end)
            if ok and lib then
                self.LibQuestieDB = lib
                i.questieDB = true
                i.questieDBContract = contract
                break
            end
        end
    end
    self:DebugPrint("TomTom="..tostring(i.tomtom).." MapWise="..tostring(i.mapwise).." Questie="..tostring(i.questie).." QuestieDB="..tostring(i.questieDB))
    if self.UpdateDebugText then self:UpdateDebugText() end
end

function EtherealUI:PrintIntegrations()
    self:InitIntegrations()
    local i=self.integrations
    local function yn(v) return v and "|cff00ff00found|r" or "|cffff0000not found|r" end
    print("|cff9d7bff[EtherealUI]|r Integrations:")
    print("  TomTom Forever: "..yn(i.tomtom).."  (enabled="..tostring(self:GetConfig("useTomTom"))..")")
    print("  MapWise Forever: "..yn(i.mapwise).."  (enabled="..tostring(self:GetConfig("useMapWise"))..")")
    if i.questie then print("  Questie: |cffff0000LOADED - disable it, EtherealUI does not need it (lag/bloat)|r") else print("  Questie: |cff00ff00not loaded (good)|r") end
    print("  QuestieDB: "..yn(i.questieDB)..(i.questieDBContract and (" contract "..i.questieDBContract) or ""))
    if self:GetConfig("debug") and MapWiseAPI then
        print("  MapWiseAPI keys:")
        for k,v in pairs(MapWiseAPI) do print("    "..tostring(k).." = "..type(v)) end
    end
end

-- x,y are 0-100 map coords like players type. Converts for TomTom (0-1).
-- Changing map pins in combat gets "action blocked", so wait until combat ends
local pending
local waiter=CreateFrame("Frame"); waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
waiter:SetScript("OnEvent",function()
    if pending then local p=pending; pending=nil; EtherealUI:SetWaypoint(p[1],p[2],p[3],p[4]) end
    if EtherealUI.rebuildAfterCombat then EtherealUI.rebuildAfterCombat=nil; EtherealUI:QueueJourneyRebuild() end
end)

function EtherealUI:SetWaypoint(mapID, x, y, title)
    if InCombatLockdown and InCombatLockdown() then pending={mapID,x,y,title}; return true, "after combat" end
    title = title or "EtherealUI Waypoint"
    -- Always set native super-tracked pin too: this is what shows on minimap
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(mapID, x/100, y/100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint,true) end
    end
    if self:GetConfig("useTomTom") and TomTom and TomTom.AddWaypoint then
        local uid = TomTom:AddWaypoint(mapID, x/100, y/100, { title=title, source="EtherealUI", persistent=false, minimap=true, world=true })
        self:DebugPrint("TomTom waypoint "..tostring(uid).." "..title)
        return uid, "TomTom"
    end
    -- MapWise: no public waypoint API documented yet, so don't guess-call it.
    -- Fall back to Blizzard native pin, which MapWise/TomTom can both display.
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x/100, y/100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
        self:DebugPrint("Native waypoint "..title)
        return true, "Native"
    end
    print("|cff9d7bff[EtherealUI]|r No waypoint addon found (TomTom/MapWise)")
    return nil
end

function EtherealUI:SetWaypointHere(x, y, title)
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID then print("[EtherealUI] No mapID here"); return end
    local _, via = self:SetWaypoint(mapID, x, y, title)
    print("|cff9d7bff[EtherealUI]|r Waypoint "..x..", "..y.." via "..tostring(via))
end

function EtherealUI:GetQuest(questID)
    if not self.LibQuestieDB then self:InitIntegrations() end
    local db = self.LibQuestieDB
    if not db or not questID then return nil end
    local name = db.Quest and db.Quest.name and db.Quest.name(questID)
    if not name or name == "" then return nil end
    return {
        id = questID,
        name = name,
        requiredLevel = db.Quest.requiredLevel and db.Quest.requiredLevel(questID) or 0,
    }
end


-- QuestieDB reference data only. Cached so Journey rebuilds stay cheap.
EtherealUI.questDBCache = {}
function EtherealUI:GetQuestDBRef(questID)
    if self.questDBCache[questID] then return self.questDBCache[questID] end
    if not self.LibQuestieDB then self:InitIntegrations() end
    local db=self.LibQuestieDB; if not db then return nil end
    local function safe(fn,...) if fn then local ok,v=pcall(fn,...); if ok then return v end end end
    local ref={
        id=questID,
        name=safe(db.Quest.name,questID),
        questLevel=safe(db.Quest.questLevel,questID),
        zoneOrSort=safe(db.Quest.zoneOrSort,questID),
        startedBy=safe(db.Quest.startedBy,questID),
        finishedBy=safe(db.Quest.finishedBy,questID),
        objectives=safe(db.Quest.objectives,questID),
        objectivesText=safe(db.Quest.objectivesText,questID),
        nextQuestInChain=safe(db.Quest.nextQuestInChain,questID),
    }
    self.questDBCache[questID]=ref
    return ref
end

-- First spawn for an NPC/Object id from QuestieDB: zoneID, x, y (0-100)
function EtherealUI:GetSpawnRef(kind, id)
    if not self.LibQuestieDB then self:InitIntegrations() end
    local db=self.LibQuestieDB; if not db or not id then return nil end
    local entity = (kind=="object") and db.Object or db.Npc
    if not entity then return nil end
    local ok, spawns = pcall(entity.spawns, id)
    local name
    if entity.name then local ok2,n=pcall(entity.name,id); if ok2 then name=n end end
    if not ok or type(spawns)~="table" then return nil end
    for zoneID, list in pairs(spawns) do
        if type(list)=="table" and list[1] then
            return { zoneID=zoneID, x=list[1][1], y=list[1][2], name=name, id=id, kind=kind }
        end
    end
    return nil
end

function EtherealUI:PrintQuest(questID)
    local q = self:GetQuest(questID)
    if q then print("|cff9d7bff[EtherealUI]|r Quest "..q.id..": "..q.name.." (req lvl "..tostring(q.requiredLevel)..")")
    else print("|cff9d7bff[EtherealUI]|r Quest "..tostring(questID).." not found. QuestieDB loaded? "..tostring(self.integrations.questieDB)) end
end
