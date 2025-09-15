local RSGCore = exports['rsg-core']:GetCoreObject()

-- Spawning system variables
local activeOutlaws = {}
local activeGangs = {}
local spawnCooldowns = {}

-- Utility functions
local function GetNearbyPlayers(coords, radius)
    local players = {}
    for _, playerId in ipairs(GetPlayers()) do
        local playerPed = GetPlayerPed(playerId)
        local playerCoords = GetEntityCoords(playerPed)
        local distance = #(coords - playerCoords)
        
        if distance <= radius then
            table.insert(players, {
                id = playerId,
                coords = playerCoords,
                distance = distance
            })
        end
    end
    return players
end

local function IsLocationSafe(coords, radius)
    local nearbyPlayers = GetNearbyPlayers(coords, radius or 100.0)
    return #nearbyPlayers == 0
end

local function GetRandomSpawnLocation(playerCoords, minDistance, maxDistance)
    local attempts = 0
    local maxAttempts = 20
    
    while attempts < maxAttempts do
        local angle = math.random() * 2 * math.pi
        local distance = math.random(minDistance, maxDistance)
        
        local x = playerCoords.x + math.cos(angle) * distance
        local y = playerCoords.y + math.sin(angle) * distance
        local z = playerCoords.z
        
        -- Get ground Z coordinate (RedM compatible)
        local groundZ, foundGround = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
        if foundGround and groundZ ~= 0 then
            z = groundZ
        end
        
        local spawnCoords = vector3(x, y, z)
        
        if IsLocationSafe(spawnCoords, 50.0) then
            return spawnCoords
        end
        
        attempts = attempts + 1
    end
    
    return nil
end

local function GetPreferredGangForZone(coords)
    for _, zone in ipairs(Config.SpawnZones) do
        local distance = #(coords - zone.coords)
        if distance <= zone.radius then
            if zone.gang_preference and #zone.gang_preference > 0 then
                return zone.gang_preference[math.random(#zone.gang_preference)]
            end
        end
    end
    
    -- Return random gang if no preference found
    local gangs = {}
    for gangName, _ in pairs(Config.Gangs) do
        table.insert(gangs, gangName)
    end
    return gangs[math.random(#gangs)]
end

local function CanSpawnInZone(coords)
    for _, zone in ipairs(Config.SpawnZones) do
        local distance = #(coords - zone.coords)
        if distance <= zone.radius then
            return math.random() <= zone.spawn_chance
        end
    end
    return false
end

-- Spawning functions
local function SpawnSingleOutlaw(coords, outlawType, gangName)
    local outlawConfig = Config.OutlawTypes[outlawType]
    if not outlawConfig then return nil end
    
    local outlawId = 'outlaw_' .. math.random(100000, 999999)
    local model = outlawConfig.models[math.random(#outlawConfig.models)]
    
    local outlawData = {
        id = outlawId,
        type = outlawType,
        gang = gangName,
        coords = coords,
        model = model,
        health = outlawConfig.health,
        armor = outlawConfig.armor,
        weapons = outlawConfig.weapons,
        accuracy = outlawConfig.accuracy,
        damage = outlawConfig.damage,
        spawned = false
    }
    
    activeOutlaws[outlawId] = outlawData
    
    -- Notify all clients to spawn this outlaw
    TriggerClientEvent('rsg-outlaws:client:spawnOutlawEntity', -1, outlawData)
    
    return outlawId
end

local function SpawnGangGroup(coords, gangName, memberCount)
    local gang = Config.Gangs[gangName]
    if not gang then return nil end
    
    local gangId = 'gang_' .. math.random(100000, 999999)
    local gangData = {
        id = gangId,
        name = gangName,
        coords = coords,
        members = {},
        leader = nil,
        spawned = false
    }
    
    -- Spawn gang leader
    local leaderCoords = coords
    local leaderType = 'veteran' -- Gang leaders are always veteran or legendary
    if math.random() < 0.3 then
        leaderType = 'legendary'
    end
    
    local leaderId = SpawnSingleOutlaw(leaderCoords, leaderType, gangName)
    if leaderId then
        gangData.leader = leaderId
        activeOutlaws[leaderId].isLeader = true
        table.insert(gangData.members, leaderId)
    end
    
    -- Spawn gang members
    for i = 2, memberCount do
        local memberAngle = (i - 2) * (2 * math.pi / (memberCount - 1))
        local memberDistance = math.random(5, 15)
        
        local memberCoords = vector3(
            coords.x + math.cos(memberAngle) * memberDistance,
            coords.y + math.sin(memberAngle) * memberDistance,
            coords.z
        )
        
        local memberType = 'rookie'
        if math.random() < 0.4 then
            memberType = 'experienced'
        elseif math.random() < 0.1 then
            memberType = 'veteran'
        end
        
        local memberId = SpawnSingleOutlaw(memberCoords, memberType, gangName)
        if memberId then
            table.insert(gangData.members, memberId)
        end
    end
    
    activeGangs[gangId] = gangData
    
    -- Notify clients about the gang
    TriggerClientEvent('rsg-outlaws:client:gangSpawned', -1, gangData)
    
    return gangId
end

-- Automatic spawning system
CreateThread(function()
    while true do
        Wait(Config.UpdateInterval)
        
        if #activeOutlaws >= Config.MaxOutlaws then
            goto continue
        end
        
        local players = GetPlayers()
        for _, playerId in ipairs(players) do
            local playerPed = GetPlayerPed(playerId)
            local playerCoords = GetEntityCoords(playerPed)
            
            -- Check if we can spawn in this area
            if not CanSpawnInZone(playerCoords) then
                goto nextPlayer
            end
            
            -- Check cooldown for this player
            local playerCooldownKey = 'player_' .. playerId
            if spawnCooldowns[playerCooldownKey] and 
               GetGameTimer() - spawnCooldowns[playerCooldownKey] < 30000 then
                goto nextPlayer
            end
            
            -- Random chance to spawn
            if math.random() > 0.3 then
                goto nextPlayer
            end
            
            -- Find spawn location
            local spawnCoords = GetRandomSpawnLocation(playerCoords, Config.SpawnDistance, Config.SpawnDistance + 200)
            if not spawnCoords then
                goto nextPlayer
            end
            
            -- Decide what to spawn
            local spawnType = math.random()
            
            if spawnType < 0.7 then
                -- Spawn single outlaw
                local outlawType = 'rookie'
                local rand = math.random()
                if rand < 0.4 then
                    outlawType = 'experienced'
                elseif rand < 0.7 then
                    outlawType = 'veteran'
                elseif rand < 0.9 then
                    outlawType = 'legendary'
                end
                
                local gangName = GetPreferredGangForZone(spawnCoords)
                SpawnSingleOutlaw(spawnCoords, outlawType, gangName)
                
            else
                -- Spawn gang
                local gangName = GetPreferredGangForZone(spawnCoords)
                local gang = Config.Gangs[gangName]
                local memberCount = math.random(gang.min_members, gang.max_members)
                
                SpawnGangGroup(spawnCoords, gangName, memberCount)
            end
            
            spawnCooldowns[playerCooldownKey] = GetGameTimer()
            
            ::nextPlayer::
        end
        
        ::continue::
    end
end)

-- Cleanup system
CreateThread(function()
    while true do
        Wait(10000) -- Check every 10 seconds
        
        local players = GetPlayers()
        local playerCoords = {}
        
        -- Get all player positions
        for _, playerId in ipairs(players) do
            local playerPed = GetPlayerPed(playerId)
            table.insert(playerCoords, GetEntityCoords(playerPed))
        end
        
        -- Check outlaws for cleanup
        for outlawId, outlaw in pairs(activeOutlaws) do
            local shouldDespawn = true
            
            for _, coords in ipairs(playerCoords) do
                local distance = #(outlaw.coords - coords)
                if distance <= Config.DespawnDistance then
                    shouldDespawn = false
                    break
                end
            end
            
            if shouldDespawn then
                TriggerClientEvent('rsg-outlaws:client:despawnOutlaw', -1, outlawId)
                activeOutlaws[outlawId] = nil
            end
        end
        
        -- Check gangs for cleanup
        for gangId, gang in pairs(activeGangs) do
            local shouldDespawn = true
            
            for _, coords in ipairs(playerCoords) do
                local distance = #(gang.coords - coords)
                if distance <= Config.DespawnDistance then
                    shouldDespawn = false
                    break
                end
            end
            
            if shouldDespawn then
                -- Remove all gang members
                for _, memberId in ipairs(gang.members) do
                    if activeOutlaws[memberId] then
                        TriggerClientEvent('rsg-outlaws:client:despawnOutlaw', -1, memberId)
                        activeOutlaws[memberId] = nil
                    end
                end
                
                activeGangs[gangId] = nil
            end
        end
    end
end)

-- Event handlers
RegisterNetEvent('rsg-outlaws:server:requestSpawn', function(outlawType, coords)
    local src = source
    if not coords then
        local playerPed = GetPlayerPed(src)
        coords = GetEntityCoords(playerPed)
    end
    
    local spawnCoords = GetRandomSpawnLocation(coords, 50, 150)
    if spawnCoords then
        SpawnSingleOutlaw(spawnCoords, outlawType, GetPreferredGangForZone(spawnCoords))
    end
end)

RegisterNetEvent('rsg-outlaws:server:requestGangSpawn', function(gangName, coords)
    local src = source
    if not coords then
        local playerPed = GetPlayerPed(src)
        coords = GetEntityCoords(playerPed)
    end
    
    local gang = Config.Gangs[gangName]
    if gang then
        local spawnCoords = GetRandomSpawnLocation(coords, 100, 200)
        if spawnCoords then
            local memberCount = math.random(gang.min_members, gang.max_members)
            SpawnGangGroup(spawnCoords, gangName, memberCount)
        end
    end
end)

RegisterNetEvent('rsg-outlaws:server:outlawDied', function(outlawId)
    if activeOutlaws[outlawId] then
        local outlaw = activeOutlaws[outlawId]
        
        -- Check if this was part of a gang
        if outlaw.gang then
            for gangId, gang in pairs(activeGangs) do
                for i, memberId in ipairs(gang.members) do
                    if memberId == outlawId then
                        table.remove(gang.members, i)
                        
                        -- Check if gang is eliminated
                        if #gang.members == 0 then
                            TriggerEvent('rsg-outlaws:server:gangEliminated', gang.name, #gang.members)
                            activeGangs[gangId] = nil
                        end
                        break
                    end
                end
            end
        end
        
        activeOutlaws[outlawId] = nil
    end
end)

-- Exports
exports('GetActiveOutlaws', function()
    return activeOutlaws
end)

exports('GetActiveGangs', function()
    return activeGangs
end)

exports('ForceSpawnOutlaw', function(coords, outlawType, gangName)
    return SpawnSingleOutlaw(coords, outlawType, gangName)
end)

exports('ForceSpawnGang', function(coords, gangName, memberCount)
    local gang = Config.Gangs[gangName]
    if gang then
        memberCount = memberCount or math.random(gang.min_members, gang.max_members)
        return SpawnGangGroup(coords, gangName, memberCount)
    end
    return nil
end)