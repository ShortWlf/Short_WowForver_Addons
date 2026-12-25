-- EtherealUI Journey: tracked + recently picked up quests -> MapWise journey / waypoint
EtherealUI = EtherealUI or {}
EtherealUI.journey = { list={}, current=nil, skipped={}, active=false, focusQuestID=nil }
local rebuildQueued=false

local function PlayerPos()
    local mapID=C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local pos=C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID,"player")
    if pos then return mapID,pos.x,pos.y end
    return mapID,nil,nil
end
local function QuestWaypoint(qid)
    if C_QuestLog and C_QuestLog.GetNextWaypoint then
        local m,x,y=C_QuestLog.GetNextWaypoint(qid)
        if m and x and y then return m,x*100,y*100 end
    end
end
local function FirstObjective(qid)
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local o=C_QuestLog.GetQuestObjectives(qid)
        if o then for _,v in ipairs(o) do if v and not v.finished and v.text and v.text~="" then return v.text end end end
    end
end
local trackedSet={}
local function RefreshTrackedSet()
    trackedSet={}
    local num=(C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()) or (GetNumQuestWatches and GetNumQuestWatches()) or 0
    for i=1,num do
        local qid
        if C_QuestLog and C_QuestLog.GetQuestWatchInfo then qid=C_QuestLog.GetQuestWatchInfo(i) end
        if not qid and GetQuestWatchInfo then qid=GetQuestWatchInfo(i) end
        if qid and qid~=0 then trackedSet[qid]=true end
    end
end
local function IsTracked(qid)
    if trackedSet[qid] then return true end
    if C_QuestLog and C_QuestLog.GetQuestWatchType and C_QuestLog.GetQuestWatchType(qid)~=nil then return true end
    if C_QuestLog and C_QuestLog.IsQuestWatched and C_QuestLog.IsQuestWatched(qid) then return true end
    if IsQuestWatched and IsQuestWatched(qid) then return true end
    if GetQuestWatchIndex and GetQuestWatchIndex(qid) then return true end
    return false
end

-- Recently picked up quests are remembered until turned in / removed.
function EtherealUI:MarkQuestPickedUp(qid)
    if not qid or qid==0 then return end
    EtherealUIDB.journeyPickedUp=EtherealUIDB.journeyPickedUp or {}
    EtherealUIDB.journeyPickedUp[qid]=time and time() or 0
    if self:GetConfig("autoTrackQuests") and C_QuestLog and C_QuestLog.AddQuestWatch then pcall(C_QuestLog.AddQuestWatch,qid) end
    self.journey.focusQuestID=qid
    self.journey.skipped[qid]=nil
    if self:GetConfig("autoStartOnPickup") and self:GetConfig("autoJourney") then
        self.journey.active=true; self:SetConfig("journeyActive",true)
    end
    print("|cff9d7bff[EtherealUI Journey]|r Added picked up quest to journey: "..tostring(C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(qid) or qid))
end

-- Try MapWise's own journey/route API if it exposes one. Never guess beyond
-- clearly named functions, and always pcall so a bad call can't break the UI.
function EtherealUI:FindMapWiseQuestRouting()
    local roots={MapWiseAPI,MapWise,MapWiseAtlas,_G.MapWiseAddon}
    for _,root in ipairs(roots) do
        if type(root)=="table" then
            if type(root.QuestRouting)=="table" and type(root.QuestRouting.StartTour)=="function" then return root.QuestRouting,"QuestRouting" end
            if type(root.StartTour)=="function" then return root,"StartTour" end
            for k,v in pairs(root) do
                if type(v)=="table" and type(v.StartTour)=="function" then return v,tostring(k) end
            end
        end
    end
    return nil
end

-- MapWise QuestRouting.lua: Q:StartTour(ids, phases) starts the quest tour,
-- Q:Add(id) adds, Q:Stop() stops, Q:Choose(id) focuses. Saved in
-- A.db.questRoutingCharacters[guid] = {ids=..., active=true,...}
function EtherealUI:TryMapWiseJourney(questIDs)
    if not self:GetConfig("useMapWise") then return nil end
    local sig=table.concat(questIDs,",")
    if self.journey.mapwiseSig==sig and not self.journey.forceRestart then
        local Q0=self:FindMapWiseQuestRouting()
        if Q0 and Q0.active then return "MapWise tour active" end
    end
    self.journey.mapwiseSig=sig
    local Q,where=self:FindMapWiseQuestRouting()
    if Q then
        if not self.journey.forceRestart and Q.active and type(Q.ids)=="table" and #Q.ids>0 and type(Q.Add)=="function" then
            -- Tour already running: add any new tracked/picked-up quests, keep progress
            local have={}; for _,id in ipairs(Q.ids) do have[id]=true end
            local added=0
            for _,id in ipairs(questIDs) do if not have[id] then if pcall(Q.Add,Q,id) then added=added+1 end end end
            if Q.Queue then pcall(Q.Queue,Q,0) end
            return "MapWise tour active (+"..added.." quests)"
        end
        self.journey.forceRestart=nil
        local ok,result=pcall(Q.StartTour,Q,questIDs)
        self:DebugPrint("MapWise "..tostring(where)..":StartTour ok="..tostring(ok).." result="..tostring(result))
        if ok and result~=false then return "MapWise QuestRouting:StartTour" end
    end
    -- Fallback: write MapWise's own saved tour state. MapWise reads this in
    -- QuestRouting:Initialize() and auto-queues the tour if active.
    if type(MapWiseAtlasDB)=="table" then
        local guid=UnitGUID and UnitGUID("player")
        local function findDB(tbl,depth)
            if type(tbl)~="table" or depth>4 then return nil end
            if type(tbl.questRoutingCharacters)=="table" then return tbl end
            for _,v in pairs(tbl) do if type(v)=="table" then local r=findDB(v,depth+1); if r then return r end end end
        end
        local db=findDB(MapWiseAtlasDB,1) or MapWiseAtlasDB
        db.questRoutingCharacters=db.questRoutingCharacters or {}
        if guid then
            db.questRoutingCharacters[guid]={version=2,ids=questIDs,active=true,orderManual=false,phases={}}
            self.journey.mapwiseSaved=true
            return "MapWise saved tour (reload to activate)"
        end
    end
    return nil
end

function EtherealUI:MapWiseJourneyCandidates()
    local found={}
    for _,tblName in ipairs({"MapWiseAPI","MapWise"}) do
        local tbl=_G[tblName]
        if type(tbl)=="table" then
            for k,v in pairs(tbl) do
                local lk=string.lower(tostring(k))
                if string.find(lk,"journey") or string.find(lk,"route") or string.find(lk,"tour") or string.find(lk,"quest") then
                    table.insert(found,tblName.."."..tostring(k).."="..type(v))
                end
            end
        end
    end
    table.sort(found); return found
end

function EtherealUI:RebuildJourney(forcePrint)
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return end
    EtherealUIDB.journeyPickedUp=EtherealUIDB.journeyPickedUp or {}
    RefreshTrackedSet()
    local playerMap,px,py=PlayerPos(); local list={}
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local info=C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID~=0 then
            local qid=info.questID
            local tracked=IsTracked(qid)
            local pickedUp=EtherealUIDB.journeyPickedUp[qid]~=nil
            -- Journey = tracked quests + recently picked up quests only.
            if tracked or pickedUp then
                local mapID,x,y=QuestWaypoint(qid)
                local dbRef,spawnRef
                if self.GetQuestDBRef then dbRef=self:GetQuestDBRef(qid) end
                local complete=(C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid)) or info.isComplete or false
                if not mapID and dbRef then
                    if complete and dbRef.finishedBy and dbRef.finishedBy[1] and dbRef.finishedBy[1][1] then
                        spawnRef=self:GetSpawnRef("npc",dbRef.finishedBy[1][1])
                    elseif dbRef.objectives then
                        local function firstId(g) if type(g)=="table" then for _,v in ipairs(g) do if type(v)=="number" then return v end if type(v)=="table" and type(v[1])=="number" then return v[1] end end end end
                        local cid=firstId(dbRef.objectives[1]); if cid then spawnRef=self:GetSpawnRef("npc",cid) end
                        if not spawnRef then local oid=firstId(dbRef.objectives[2]); if oid then spawnRef=self:GetSpawnRef("object",oid) end end
                    end
                    if spawnRef and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(spawnRef.zoneID) then mapID,x,y=spawnRef.zoneID,spawnRef.x,spawnRef.y end
                end
                local dist=999999
                if mapID and playerMap and mapID==playerMap and px and x then local dx,dy=(x/100)-px,(y/100)-py; dist=math.sqrt(dx*dx+dy*dy)
                elseif mapID and playerMap and mapID~=playerMap then dist=10000 end
                table.insert(list,{questID=qid,title=info.title or ("Quest "..qid),isComplete=complete,mapID=mapID,x=x,y=y,dist=dist,objective=FirstObjective(qid),dbRef=dbRef,spawnRef=spawnRef,tracked=tracked,pickedUp=pickedUp,skipped=self.journey.skipped[qid] and true or false})
            end
        end
    end
    table.sort(list,function(a,b) local fa=(a.questID==EtherealUI.journey.focusQuestID); local fb=(b.questID==EtherealUI.journey.focusQuestID); if fa~=fb then return fa end if a.skipped~=b.skipped then return not a.skipped end if (a.mapID~=nil)~=(b.mapID~=nil) then return a.mapID~=nil end return a.dist<b.dist end)
    self.journey.list=list; local current=list[1]; local old=self.journey.current; self.journey.current=current

    if self.journey.active then
        local ids={}; for _,q in ipairs(list) do table.insert(ids,q.questID) end
        local viaMapWise=self:TryMapWiseJourney(ids)
        self.journey.via=viaMapWise
        if current and current.mapID and current.x then
            local changed=not old or old.questID~=current.questID or math.abs((old.x or 0)-current.x)>0.5 or math.abs((old.y or 0)-current.y)>0.5 or forcePrint
            if changed then
                -- Clear old trail
                if TomTom and TomTom.RemoveWaypoint then
                    if self.journey.waypointUID then pcall(TomTom.RemoveWaypoint,TomTom,self.journey.waypointUID) end
                    for _,uid in ipairs(self.journey.waypointUIDs or {}) do pcall(TomTom.RemoveWaypoint,TomTom,uid) end
                end
                self.journey.waypointUIDs={}
                local label=current.title; if current.isComplete then label=label.." (Turn In)" elseif current.objective then label=label..": "..current.objective end
                local uid,via=self:SetWaypoint(current.mapID,current.x,current.y,label)
                self.journey.waypointUID=uid; self.journey.via=viaMapWise or via
                -- Minimap trail: waypoint for EVERY journey quest
                if self:GetConfig("showAllJourneyWaypoints") and TomTom and TomTom.AddWaypoint then
                    for i,q in ipairs(list) do
                        if q.mapID and q.x and q.questID~=current.questID then
                            local u=TomTom:AddWaypoint(q.mapID,q.x/100,q.y/100,{title=i..". "..q.title,source="EtherealUI Journey",persistent=false,minimap=true,world=true})
                            if u then table.insert(self.journey.waypointUIDs,u) end
                        end
                    end
                end
                print("|cff9d7bff[EtherealUI Journey]|r Next: "..label.." via "..tostring(self.journey.via).." | minimap trail: "..(#self.journey.waypointUIDs+1).." waypoints")
            end
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID,current.questID) end
        elseif forcePrint then print("|cff9d7bff[EtherealUI Journey]|r No tracked/picked up quest waypoint. Journey quests: "..#list) end
        if forcePrint then
            local trackedCount=0; for _,q in ipairs(list) do if q.tracked then trackedCount=trackedCount+1 end end
            print("|cff9d7bff[EtherealUI Journey]|r Synced "..#list.." journey quests ("..trackedCount.." tracked) -> MapWise via "..tostring(self.journey.via or "minimap waypoint"))
        end
    end
    if self.RefreshJourneyUI then self:RefreshJourneyUI() end
    if self.UpdateDebugText then self:UpdateDebugText() end
end

function EtherealUI:StartJourney()
    self.journey.active=true; self:SetConfig("journeyActive",true); self.journey.skipped={}
    print("|cff9d7bff[EtherealUI Journey]|r Starting journey from tracked + picked up quests...")
    self:RebuildJourney(true)
    if self.ShowJourneyUI then self:ShowJourneyUI() end
end
function EtherealUI:StopJourney() self:EndJourney(false) end

-- End journey completely: MapWise tour + trail + EtherealUI state.
-- clearTracked=true also untracks every watched quest (fresh slate).
function EtherealUI:EndJourney(clearTracked)
    local Q=self:FindMapWiseQuestRouting()
    if Q then
        if Q.Detach then pcall(Q.Detach,Q,true) end
        if Q.ClearLeg then pcall(Q.ClearLeg,Q) end
        if Q.Notify then pcall(Q.Notify,Q) end
        if not Q.Detach and Q.Stop then pcall(Q.Stop,Q) end
    end
    -- Clear MapWise saved tour so it doesn't resume on reload
    if type(MapWiseAtlasDB)=="table" then
        local guid=UnitGUID and UnitGUID("player")
        local function scrub(tbl,depth)
            if type(tbl)~="table" or depth>4 then return end
            if type(tbl.questRoutingCharacters)=="table" and guid and tbl.questRoutingCharacters[guid] then
                tbl.questRoutingCharacters[guid]={version=2,ids={},active=false,orderManual=false,phases={}}
            end
            for _,v in pairs(tbl) do if type(v)=="table" then scrub(v,depth+1) end end
        end
        scrub(MapWiseAtlasDB,1)
    end
    if TomTom and TomTom.RemoveWaypoint then
        if self.journey.waypointUID then pcall(TomTom.RemoveWaypoint,TomTom,self.journey.waypointUID) end
        for _,uid in ipairs(self.journey.waypointUIDs or {}) do pcall(TomTom.RemoveWaypoint,TomTom,uid) end
    end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID,0) end
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    local untracked=0
    if clearTracked then
        local function WatchCount()
            return (C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()) or (GetNumQuestWatches and GetNumQuestWatches()) or 0
        end
        local before=WatchCount()
        print("|cff9d7bff[EtherealUI]|r Untrack: watches="..before
            .." RemoveQuestWatch="..tostring(RemoveQuestWatch~=nil)
            .." C_QuestLog.RemoveQuestWatch="..tostring(C_QuestLog and C_QuestLog.RemoveQuestWatch~=nil))
        -- 1) Remove by watch index, descending (vanilla form)
        for i=before,1,-1 do
            local qid,wtype
            if C_QuestLog and C_QuestLog.GetQuestWatchInfo then qid,wtype=C_QuestLog.GetQuestWatchInfo(i) end
            if not qid and GetQuestWatchInfo then qid=GetQuestWatchInfo(i) end
            print("  watch "..i.." -> "..tostring(qid).." type "..tostring(wtype))
            if RemoveQuestWatch then pcall(RemoveQuestWatch,i) end
            if qid and C_QuestLog and C_QuestLog.RemoveQuestWatch then
                pcall(C_QuestLog.RemoveQuestWatch,qid,0)
                pcall(C_QuestLog.RemoveQuestWatch,qid,1)
                pcall(C_QuestLog.RemoveQuestWatch,qid,wtype)
                pcall(C_QuestLog.RemoveQuestWatch,qid)
            end
            if qid and RemoveQuestWatch then pcall(RemoveQuestWatch,qid) end
        end
        -- 2) Brute force every quest log entry: remove by log index AND questID
        local entries=0
        if GetNumQuestLogEntries then entries=GetNumQuestLogEntries() or 0 end
        if entries==0 and C_QuestLog and C_QuestLog.GetNumQuestLogEntries then entries=C_QuestLog.GetNumQuestLogEntries() or 0 end
        for i=entries,1,-1 do
            local qid
            if C_QuestLog and C_QuestLog.GetInfo then local info=C_QuestLog.GetInfo(i); qid=info and info.questID end
            if not qid and GetQuestLogTitle then local _,_,_,_,_,_,_,id=GetQuestLogTitle(i); qid=id end
            if RemoveQuestWatch then pcall(RemoveQuestWatch,i) end
            if qid and qid~=0 then
                if C_QuestLog and C_QuestLog.RemoveQuestWatch then
                    pcall(C_QuestLog.RemoveQuestWatch,qid,0); pcall(C_QuestLog.RemoveQuestWatch,qid,1); pcall(C_QuestLog.RemoveQuestWatch,qid)
                end
                if RemoveQuestWatch then pcall(RemoveQuestWatch,qid) end
            end
        end
        local after=WatchCount()
        untracked=math.max(0,before-after)
        print("|cff9d7bff[EtherealUI Journey]|r Clear Tracks: was "..before.." tracked, now "..after.." tracked (log entries scanned "..entries..")")
    end
    self.journey.active=false; self:SetConfig("journeyActive",false)
    self.journey.list={}; self.journey.current=nil; self.journey.skipped={}
    self.journey.focusQuestID=nil; self.journey.waypointUID=nil; self.journey.waypointUIDs={}
    self.journey.via=nil; self.journey.mapwiseSig=nil
    EtherealUIDB.journeyPickedUp={}
    print("|cff9d7bff[EtherealUI Journey]|r Journey ended, trail cleared"..(clearTracked and (", untracked "..untracked.." quests. Track new quests, then Start Journey.") or "."))
    if self.RefreshJourneyUI then self:RefreshJourneyUI() end
    -- Refresh list display (now empty if tracks cleared)
    if C_Timer and C_Timer.After then C_Timer.After(0.3,function() EtherealUI:RebuildJourney() end) end
end
function EtherealUI:ClearTracks() self:EndJourney(true) end
-- Fresh journey from whatever is tracked right now (forces new MapWise tour)
function EtherealUI:NewJourney()
    self:EndJourney(false)
    self.journey.forceRestart=true
    if C_Timer and C_Timer.After then C_Timer.After(0.3,function() EtherealUI:StartJourney() end)
    else self:StartJourney() end
end

function EtherealUI:QueueJourneyRebuild()
    -- Low lag: no work at all when journey is off and panel is hidden.
    -- Opening the panel rebuilds fresh, pickup/start rebuild directly.
    if not self.journey.active and not (self.journeyPanel and self.journeyPanel:IsShown()) then return end
    if rebuildQueued then return end; rebuildQueued=true
    if C_Timer and C_Timer.After then C_Timer.After(0.6,function() rebuildQueued=false; EtherealUI:RebuildJourney() end)
    else rebuildQueued=false; self:RebuildJourney() end
end
function EtherealUI:JourneyNext()
    local cur=self.journey.current
    if cur then self.journey.skipped[cur.questID]=true; if self.journey.focusQuestID==cur.questID then self.journey.focusQuestID=nil end; print("|cff9d7bff[EtherealUI Journey]|r Skipped: "..cur.title) end
    if not self.journey.active then self:StartJourney() else self:RebuildJourney(true) end
end
function EtherealUI:PrintJourney()
    self:RebuildJourney()
    print("|cff9d7bff[EtherealUI Journey]|r "..(self.journey.active and "ACTIVE" or "not started").." - "..#self.journey.list.." quests (tracked + picked up):")
    for i,q in ipairs(self.journey.list) do
        print("  "..i..". "..q.title..(q.isComplete and " [Turn In]" or "")..(q.pickedUp and " [picked up]" or "")..(q.x and string.format(" %.1f, %.1f",q.x,q.y) or " [no waypoint]")..(q.objective and (" - "..q.objective) or ""))
        if i>=15 then print("  ..."); break end
    end
    if self:GetConfig("debug") then
        local c=self:MapWiseJourneyCandidates()
        print("  MapWise journey/route candidates: "..(#c>0 and table.concat(c,", ") or "none found"))
    end
end
function EtherealUI:InitJourney()
    self.journey.active=self:GetConfig("journeyActive") and true or false
    if self.CreateJourneyUI then self:CreateJourneyUI() end
    if not self.journey.frame then
        local f=CreateFrame("Frame"); self.journey.frame=f
        for _,e in ipairs({"QUEST_LOG_UPDATE","QUEST_ACCEPTED","QUEST_TURNED_IN","QUEST_REMOVED","QUEST_WATCH_LIST_CHANGED","ZONE_CHANGED_NEW_AREA","PLAYER_ENTERING_WORLD"}) do pcall(f.RegisterEvent,f,e) end
        f:SetScript("OnEvent",function(_,event,arg1,arg2)
            if event=="QUEST_ACCEPTED" then
                local qid=arg2 or arg1
                -- QUEST_ACCEPTED args vary by client: (questLogIndex, questID) or (questID)
                if qid and C_QuestLog.GetLogIndexForQuestID and not C_QuestLog.GetLogIndexForQuestID(qid) and arg1 then
                    qid=C_QuestLog.GetQuestIDForLogIndex and C_QuestLog.GetQuestIDForLogIndex(arg1) or qid
                end
                EtherealUI:MarkQuestPickedUp(qid)
                -- Force immediate MapWise/minimap update, don't wait for debounce.
                if C_Timer and C_Timer.After then C_Timer.After(0.2,function() EtherealUI:RebuildJourney(true) end) else EtherealUI:RebuildJourney(true) end
                return
            elseif (event=="QUEST_TURNED_IN" or event=="QUEST_REMOVED") and arg1 then
                if EtherealUIDB.journeyPickedUp then EtherealUIDB.journeyPickedUp[arg1]=nil end
                EtherealUI.journey.skipped[arg1]=nil
            end
            EtherealUI:QueueJourneyRebuild()
        end)
    end
    self:QueueJourneyRebuild()
end
