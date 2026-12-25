-- EtherealUI MapWise probe: find MapWise's real journey/route entry points
EtherealUI=EtherealUI or {}

function EtherealUI:DumpMapWise()
    local lines={}
    local function add(s) table.insert(lines,s) end
    add("=== EtherealUI MapWise Dump ===")
    -- Globals starting with MapWise
    local globals={}
    for k,v in pairs(_G) do if type(k)=="string" and string.sub(k,1,7)=="MapWise" then table.insert(globals,k.."="..type(v)) end end
    table.sort(globals); add("Globals: "..(#globals>0 and table.concat(globals,", ") or "none"))
    -- Slash commands
    if SlashCmdList then
        local cmds={}
        for k in pairs(SlashCmdList) do if string.find(string.upper(tostring(k)),"MAPWISE") then table.insert(cmds,tostring(k)) end end
        table.sort(cmds); add("SlashCmdList: "..(#cmds>0 and table.concat(cmds,", ") or "none"))
    end
    -- Deep scan MapWise tables, 2 levels, journey/route/tour/quest/checkpoint/waypoint
    local function scan(tbl,path,depth)
        if type(tbl)~="table" or depth>2 then return end
        local keys={}; for k in pairs(tbl) do table.insert(keys,k) end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        for _,k in ipairs(keys) do
            local v=tbl[k]; local lk=string.lower(tostring(k))
            if string.find(lk,"journey") or string.find(lk,"route") or string.find(lk,"tour") or string.find(lk,"checkpoint") or string.find(lk,"waypoint") or string.find(lk,"quest") or string.find(lk,"navigat") then
                add(path.."."..tostring(k).." = "..type(v))
            end
            if type(v)=="table" and depth<2 then scan(v,path.."."..tostring(k),depth+1) end
        end
    end
    for _,name in ipairs({"MapWiseAPI","MapWise","MapWiseDB"}) do if type(_G[name])=="table" then add("-- "..name.." --"); scan(_G[name],name,1) end end
    -- Named frames
    local frames={}
    for k,v in pairs(_G) do if type(k)=="string" and string.find(k,"MapWise") and type(v)=="table" and v.GetObjectType then table.insert(frames,k.."("..tostring(v:GetObjectType())..")") end end
    table.sort(frames); add("Frames: "..(#frames>0 and table.concat(frames,", ") or "none"))

    -- Buttons anywhere with route/tour/journey text (MapWise UI entry points)
    if EnumerateFrames then
        local btns={}; local f=EnumerateFrames(); local guard=0
        while f and guard<20000 do
            guard=guard+1
            local ok,txt=pcall(function() return f.GetText and f:GetText() end)
            if ok and type(txt)=="string" and txt~="" then
                local lt=string.lower(txt)
                if string.find(lt,"route") or string.find(lt,"tour") or string.find(lt,"journey") then
                    table.insert(btns,txt.." ["..tostring(f:GetName() or "unnamed").."] shown="..tostring(f:IsShown()))
                end
            end
            f=EnumerateFrames(f)
        end
        add("Route buttons: "..(#btns>0 and table.concat(btns," | ") or "none (open MapWise map, then /ethui mapwise again)"))
    end
    EtherealUIDB.mapwiseDump=lines
    for _,l in ipairs(lines) do print(l) end
    print("|cff9d7bff[EtherealUI]|r Dump saved to EtherealUIDB.mapwiseDump ("..#lines.." lines). Screenshot this.")
end
