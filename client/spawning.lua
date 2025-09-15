local RSGCore = exports['rsg-core']:GetCoreObject()

-- Client-side spawning management
local spawnRequests = {}
local lastSpawnTime = 0
local spawnCooldown = 30000 -- 30 seconds

-- Utility functions
local function CanRequestSpawn()
    return GetGameTimer() - lastSpawnTime > spawnCooldown
end

local function GetSafeSpawnLocation(playerCoords, minDistance, maxDistance)
    local attempts = 0
    local maxAttempts = 10
    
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
        
        -- Check if location is safe (no players nearby)
        local players = GetActivePlayers()
        local isSafe = true
        
        for _, playerId in ipairs(players) do
            local playerPed = GetPlayerPed(playerId)
            local otherPlayerCoords = GetEntityCoords(playerPed)
            local distance = #(spawnCoords - otherPlayerCoords)
            
            if distance < 50.0 then
                isSafe = false
                break
            end
        end
        
        if isSafe then
            return spawnCoords
        end
        
        attempts = attempts + 1
    end
    
    return nil
end

local function IsInSpawnZone(coords)
    for _, zone in ipairs(Config.SpawnZones) do
        local distance = #(coords - zone.coords)
        if distance <= zone.radius then
            return true, zone
        end
    end
    return false, nil
end

-- Manual spawn functions
local function RequestOutlawSpawn(outlawType, coords)
    if not CanRequestSpawn() then
        RSGCore.Functions.Notify('Please wait before spawning another outlaw', 'error', 3000)
        return false
    end
    
    if not Config.OutlawTypes[outlawType] then
        RSGCore.Functions.Notify('Invalid outlaw type', 'error', 3000)
        return false
    end
    
    local spawnCoords = coords
    if not spawnCoords then
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        spawnCoords = GetSafeSpawnLocation(playerCoords, 50, 150)
        
        if not spawnCoords then
            RSGCore.Functions.Notify('No safe spawn location found', 'error', 3000)
            return false
        end
    end
    
    TriggerServerEvent('rsg-outlaws:server:requestSpawn', outlawType, spawnCoords)
    lastSpawnTime = GetGameTimer()
    
    RSGCore.Functions.Notify('Spawning ' .. Config.OutlawTypes[outlawType].name, 'primary', 3000)
    return true
end

local function RequestGangSpawn(gangName, coords)
    if not CanRequestSpawn() then
        RSGCore.Functions.Notify('Please wait before spawning another gang', 'error', 3000)
        return false
    end
    
    if not Config.Gangs[gangName] then
        RSGCore.Functions.Notify('Invalid gang name', 'error', 3000)
        return false
    end
    
    local spawnCoords = coords
    if not spawnCoords then
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        spawnCoords = GetSafeSpawnLocation(playerCoords, 100, 200)
        
        if not spawnCoords then
            RSGCore.Functions.Notify('No safe spawn location found', 'error', 3000)
            return false
        end
    end
    
    TriggerServerEvent('rsg-outlaws:server:requestGangSpawn', gangName, spawnCoords)
    lastSpawnTime = GetGameTimer()
    
    RSGCore.Functions.Notify('Spawning ' .. Config.Gangs[gangName].name .. ' gang', 'primary', 3000)
    return true
end

-- Spawn zone indicators
local function DrawSpawnZones()
    if not Config.Debug then return end
    
    CreateThread(function()
        while true do
            Wait(0)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            for _, zone in ipairs(Config.SpawnZones) do
                local distance = #(playerCoords - zone.coords)
                
                if distance <= zone.radius + 100.0 then
                    -- Draw zone circle
                    DrawMarker(1, zone.coords.x, zone.coords.y, zone.coords.z - 1.0, 
                              0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 
                              zone.radius * 2, zone.radius * 2, 2.0, 
                              255, 0, 0, 50, false, true, 2, false, nil, nil, false)
                    
                    -- Draw zone name
                    if distance <= 50.0 then
                        local onScreen, _x, _y = GetScreenCoordFromWorldCoord(zone.coords.x, zone.coords.y, zone.coords.z + 5.0)
                        if onScreen then
                            SetTextScale(0.5, 0.5)
                            SetTextFontForCurrentCommand(1)
                            SetTextColor(255, 255, 255, 255)
                            SetTextCentre(true)
                            DisplayText(CreateVarString(10, "LITERAL_STRING", zone.name), _x, _y)
                        end
                    end
                end
            end
        end
    end)
end

-- Spawn prediction system
local function PredictSpawnLocations()
    CreateThread(function()
        while true do
            Wait(5000) -- Check every 5 seconds
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            -- Check if player is in a spawn zone
            local inZone, zone = IsInSpawnZone(playerCoords)
            
            if inZone then
                -- Calculate spawn probability
                local spawnChance = zone.spawn_chance
                
                -- Modify based on time of day
                local hour = GetClockHours()
                if hour >= 20 or hour <= 6 then
                    spawnChance = spawnChance * 1.5 -- Higher chance at night
                end
                
                -- Modify based on player reputation
                if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetPlayerReputation then
                    local playerReputation = exports['rsg-outlaws']:GetPlayerReputation()
                    if playerReputation and (playerReputation.level == 'Gunslinger' or playerReputation.level == 'Legendary') then
                        spawnChance = spawnChance * 1.3 -- Higher chance for notorious players
                    end
                end
                
                -- Show prediction to player
                if Config.Debug then
                    local predictionText = string.format("Spawn Chance: %.1f%%\nZone: %s", spawnChance * 100, zone.name)
                    
                    local onScreen, _x, _y = GetScreenCoordFromWorldCoord(playerCoords.x, playerCoords.y, playerCoords.z + 2.0)
                    if onScreen then
                        SetTextScale(0.3, 0.3)
                        SetTextFontForCurrentCommand(1)
                        SetTextColor(255, 255, 0, 255)
                        SetTextCentre(true)
                        DisplayText(CreateVarString(10, "LITERAL_STRING", predictionText), _x, _y)
                    end
                end
            end
        end
    end)
end

-- Spawn notification system
local function ShowSpawnNotifications()
    CreateThread(function()
        while true do
            Wait(1000)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetSpawnedOutlaws then
                local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
                
                    for outlawId, outlaw in pairs(spawnedOutlaws) do
                        if outlaw.entity and DoesEntityExist(outlaw.entity) then
                            local outlawCoords = GetEntityCoords(outlaw.entity)
                            local distance = #(playerCoords - outlawCoords)
                            
                            -- Show notification when outlaw is nearby
                            if distance <= 100.0 and not outlaw.notified then
                                outlaw.notified = true
                                
                                local outlawConfig = Config.OutlawTypes[outlaw.data.type]
                                if outlawConfig then
                                    RSGCore.Functions.Notify(
                                        Lang:t('info.outlaw_spotted', {name = outlawConfig.name}), 
                                        'error', 
                                        3000
                                    )
                                end
                                
                                -- Reset notification after some time
                                SetTimeout(30000, function()
                                    if outlaw then
                                        outlaw.notified = false
                                    end
                                end)
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- Event handlers
RegisterNetEvent('rsg-outlaws:client:requestOutlawSpawn', function(outlawType, coords)
    RequestOutlawSpawn(outlawType, coords)
end)

RegisterNetEvent('rsg-outlaws:client:requestGangSpawn', function(gangName, coords)
    RequestGangSpawn(gangName, coords)
end)

-- Commands for manual spawning (admin only)
RegisterCommand('spawnoutlaw', function(source, args)
    local outlawType = args[1] or 'rookie'
    RequestOutlawSpawn(outlawType)
end)

RegisterCommand('spawngang', function(source, args)
    local gangName = args[1] or 'odriscoll'
    RequestGangSpawn(gangName)
end)

-- Key bindings for quick spawning (debug mode only)
if Config.Debug then
    RegisterCommand('+quickspawn', function()
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        
        -- Spawn random outlaw type
        local outlawTypes = {'rookie', 'experienced', 'veteran', 'legendary'}
        local randomType = outlawTypes[math.random(#outlawTypes)]
        
        RequestOutlawSpawn(randomType)
    end)
    
    RegisterCommand('-quickspawn', function() end)
    
    -- Only register key mapping if function exists
    if RegisterKeyMapping then
        RegisterKeyMapping('+quickspawn', 'Quick Spawn Outlaw (Debug)', 'keyboard', 'F9')
    end
end

-- Initialize spawning system
CreateThread(function()
    DrawSpawnZones()
    PredictSpawnLocations()
    ShowSpawnNotifications()
end)

-- Exports
exports('RequestOutlawSpawn', function(outlawType, coords)
    return RequestOutlawSpawn(outlawType, coords)
end)

exports('RequestGangSpawn', function(gangName, coords)
    return RequestGangSpawn(gangName, coords)
end)

exports('CanRequestSpawn', function()
    return CanRequestSpawn()
end)

exports('IsInSpawnZone', function(coords)
    return IsInSpawnZone(coords or GetEntityCoords(PlayerPedId()))
end)