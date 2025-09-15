local RSGCore = exports['rsg-core']:GetCoreObject()

-- AI State Management
local outlawAI = {}
local aiUpdateInterval = 2000 -- 2 seconds

-- AI States
local AI_STATES = {
    PATROL = 'patrol',
    ALERT = 'alert',
    COMBAT = 'combat',
    SEARCH = 'search',
    FLEE = 'flee',
    DEAD = 'dead'
}

-- Utility functions
local function GetRandomPatrolPoint(centerCoords, radius)
    local angle = math.random() * 2 * math.pi
    local distance = math.random(radius * 0.3, radius)
    
    local x = centerCoords.x + math.cos(angle) * distance
    local y = centerCoords.y + math.sin(angle) * distance
    local z = centerCoords.z
    
    -- Get ground Z coordinate
    local groundZ = GetGroundZFor_3dCoord(x, y, z + 50.0, false)
    if groundZ ~= 0 then
        z = groundZ
    end
    
    return vector3(x, y, z)
end

local function GetNearbyPlayers(coords, radius)
    local players = {}
    local allPlayers = GetActivePlayers()
    
    for _, playerId in ipairs(allPlayers) do
        local playerPed = GetPlayerPed(playerId)
        local playerCoords = GetEntityCoords(playerPed)
        local distance = #(coords - playerCoords)
        
        if distance <= radius then
            table.insert(players, {
                id = playerId,
                ped = playerPed,
                coords = playerCoords,
                distance = distance
            })
        end
    end
    
    return players
end

local function CanSeeTarget(ped, target)
    if not DoesEntityExist(ped) or not DoesEntityExist(target) then
        return false
    end
    
    local pedCoords = GetEntityCoords(ped)
    local targetCoords = GetEntityCoords(target)
    
    -- Check line of sight
    local raycast = StartShapeTestRay(pedCoords.x, pedCoords.y, pedCoords.z + 1.0,
                                     targetCoords.x, targetCoords.y, targetCoords.z + 1.0,
                                     -1, ped, 0)
    local _, hit, _, _, hitEntity = GetShapeTestResult(raycast)
    
    return not hit or hitEntity == target
end

local function GetCoverPosition(ped, targetCoords)
    local pedCoords = GetEntityCoords(ped)
    local coverPositions = {}
    
    -- Generate potential cover positions
    for i = 1, 8 do
        local angle = (i - 1) * (2 * math.pi / 8)
        local distance = math.random(5, 15)
        
        local coverCoords = vector3(
            pedCoords.x + math.cos(angle) * distance,
            pedCoords.y + math.sin(angle) * distance,
            pedCoords.z
        )
        
        -- Check if position provides cover from target
        local raycast = StartShapeTestRay(coverCoords.x, coverCoords.y, coverCoords.z + 1.0,
                                         targetCoords.x, targetCoords.y, targetCoords.z + 1.0,
                                         -1, ped, 0)
        local _, hit, _, _, _ = GetShapeTestResult(raycast)
        
        if hit then
            table.insert(coverPositions, coverCoords)
        end
    end
    
    if #coverPositions > 0 then
        return coverPositions[math.random(#coverPositions)]
    end
    
    return nil
end

-- AI Behavior Functions
local function PatrolBehavior(outlawId, outlaw)
    local ped = outlaw.entity
    if not DoesEntityExist(ped) then return end
    
    -- Check for nearby players
    local pedCoords = GetEntityCoords(ped)
    local nearbyPlayers = GetNearbyPlayers(pedCoords, Config.AI.alert_radius)
    
    if #nearbyPlayers > 0 then
        -- Switch to alert state
        outlawAI[outlawId].state = AI_STATES.ALERT
        outlawAI[outlawId].target = nearbyPlayers[1].ped
        outlawAI[outlawId].alertTime = GetGameTimer()
        return
    end
    
    -- Continue patrol
    if not outlawAI[outlawId].patrolTarget or 
       #(pedCoords - outlawAI[outlawId].patrolTarget) < 5.0 then
        -- Get new patrol point
        outlawAI[outlawId].patrolTarget = GetRandomPatrolPoint(outlaw.data.coords, Config.AI.patrol_radius)
    end
    
    if outlawAI[outlawId].patrolTarget then
        TaskGoToCoordAnyMeans(ped, outlawAI[outlawId].patrolTarget.x, 
                             outlawAI[outlawId].patrolTarget.y, 
                             outlawAI[outlawId].patrolTarget.z, 1.0, 0, false, 786603, 0xbf800000)
    end
end

local function AlertBehavior(outlawId, outlaw)
    local ped = outlaw.entity
    if not DoesEntityExist(ped) then return end
    
    local target = outlawAI[outlawId].target
    if not DoesEntityExist(target) then
        -- Target lost, return to patrol
        outlawAI[outlawId].state = AI_STATES.PATROL
        outlawAI[outlawId].target = nil
        return
    end
    
    local pedCoords = GetEntityCoords(ped)
    local targetCoords = GetEntityCoords(target)
    local distance = #(pedCoords - targetCoords)
    
    -- Check if target is in combat range
    if distance <= Config.AI.combat_range and CanSeeTarget(ped, target) then
        outlawAI[outlawId].state = AI_STATES.COMBAT
        outlawAI[outlawId].combatStartTime = GetGameTimer()
        
        -- Add reaction time delay
        local reactionDelay = math.random(Config.AI.reaction_time.min, Config.AI.reaction_time.max)
        outlawAI[outlawId].reactionTime = GetGameTimer() + reactionDelay
        
        return
    end
    
    -- Move towards target
    if distance > 10.0 then
        TaskGoToEntity(ped, target, -1, 10.0, 2.0, 1073741824, 0)
    else
        -- Look at target
        TaskTurnPedToFaceEntity(ped, target, 2000)
    end
    
    -- Alert timeout
    if GetGameTimer() - outlawAI[outlawId].alertTime > 10000 then
        outlawAI[outlawId].state = AI_STATES.SEARCH
        outlawAI[outlawId].searchTime = GetGameTimer()
    end
end

local function CombatBehavior(outlawId, outlaw)
    local ped = outlaw.entity
    if not DoesEntityExist(ped) then return end
    
    local target = outlawAI[outlawId].target
    if not DoesEntityExist(target) then
        outlawAI[outlawId].state = AI_STATES.SEARCH
        outlawAI[outlawId].searchTime = GetGameTimer()
        return
    end
    
    local pedCoords = GetEntityCoords(ped)
    local targetCoords = GetEntityCoords(target)
    local distance = #(pedCoords - targetCoords)
    local health = GetEntityHealth(ped)
    local maxHealth = GetEntityMaxHealth(ped)
    
    -- Check if should flee
    if health / maxHealth < Config.AI.flee_health_threshold then
        outlawAI[outlawId].state = AI_STATES.FLEE
        outlawAI[outlawId].fleeTime = GetGameTimer()
        return
    end
    
    -- Wait for reaction time
    if outlawAI[outlawId].reactionTime and GetGameTimer() < outlawAI[outlawId].reactionTime then
        return
    end
    
    -- Combat logic
    if distance <= Config.AI.combat_range then
        if CanSeeTarget(ped, target) then
            -- Engage in combat
            TaskCombatPed(ped, target, 0, 16)
            
            -- Occasionally seek cover
            if math.random() < 0.3 and not outlawAI[outlawId].seekingCover then
                local coverPos = GetCoverPosition(ped, targetCoords)
                if coverPos then
                    TaskGoToCoordAnyMeans(ped, coverPos.x, coverPos.y, coverPos.z, 2.0, 0, false, 786603, 0xbf800000)
                    outlawAI[outlawId].seekingCover = true
                    
                    -- Reset cover seeking after a delay
                    SetTimeout(5000, function()
                        if outlawAI[outlawId] then
                            outlawAI[outlawId].seekingCover = false
                        end
                    end)
                end
            end
            
            -- Call for backup occasionally
            if math.random() < 0.1 and not outlawAI[outlawId].calledBackup then
                outlawAI[outlawId].calledBackup = true
                TriggerEvent('rsg-outlaws:client:callBackup', outlawId, pedCoords)
            end
        else
            -- Move to get line of sight
            TaskGoToEntity(ped, target, -1, 15.0, 2.0, 1073741824, 0)
        end
    else
        -- Move closer to target
        TaskGoToEntity(ped, target, -1, Config.AI.combat_range * 0.8, 2.0, 1073741824, 0)
    end
end

local function SearchBehavior(outlawId, outlaw)
    local ped = outlaw.entity
    if not DoesEntityExist(ped) then return end
    
    -- Look for players
    local pedCoords = GetEntityCoords(ped)
    local nearbyPlayers = GetNearbyPlayers(pedCoords, Config.AI.alert_radius * 1.5)
    
    if #nearbyPlayers > 0 then
        outlawAI[outlawId].state = AI_STATES.ALERT
        outlawAI[outlawId].target = nearbyPlayers[1].ped
        outlawAI[outlawId].alertTime = GetGameTimer()
        return
    end
    
    -- Search behavior - move to random positions
    if not outlawAI[outlawId].searchTarget or 
       #(pedCoords - outlawAI[outlawId].searchTarget) < 3.0 then
        outlawAI[outlawId].searchTarget = GetRandomPatrolPoint(pedCoords, 30.0)
    end
    
    if outlawAI[outlawId].searchTarget then
        TaskGoToCoordAnyMeans(ped, outlawAI[outlawId].searchTarget.x,
                             outlawAI[outlawId].searchTarget.y,
                             outlawAI[outlawId].searchTarget.z, 1.5, 0, false, 786603, 0xbf800000)
    end
    
    -- Search timeout
    if GetGameTimer() - outlawAI[outlawId].searchTime > 15000 then
        outlawAI[outlawId].state = AI_STATES.PATROL
    end
end

local function FleeBehavior(outlawId, outlaw)
    local ped = outlaw.entity
    if not DoesEntityExist(ped) then return end
    
    local pedCoords = GetEntityCoords(ped)
    
    -- Find flee direction (away from players)
    local nearbyPlayers = GetNearbyPlayers(pedCoords, 100.0)
    local fleeDirection = vector3(0, 0, 0)
    
    for _, player in ipairs(nearbyPlayers) do
        local directionAway = pedCoords - player.coords
        fleeDirection = fleeDirection + directionAway
    end
    
    if #nearbyPlayers > 0 then
        fleeDirection = fleeDirection / #nearbyPlayers
        local fleeTarget = pedCoords + (fleeDirection * 50.0)
        
        TaskGoToCoordAnyMeans(ped, fleeTarget.x, fleeTarget.y, fleeTarget.z, 3.0, 0, false, 786603, 0xbf800000)
        
        -- Show flee notification
        if not outlawAI[outlawId].fleeNotified then
            outlawAI[outlawId].fleeNotified = true
            RSGCore.Functions.Notify(Lang:t('info.outlaw_fleeing'), 'primary', 3000)
        end
    end
    
    -- Stop fleeing after some time or if health recovers
    local health = GetEntityHealth(ped)
    local maxHealth = GetEntityMaxHealth(ped)
    
    if GetGameTimer() - outlawAI[outlawId].fleeTime > 10000 or 
       health / maxHealth > Config.AI.flee_health_threshold + 0.2 then
        outlawAI[outlawId].state = AI_STATES.PATROL
        outlawAI[outlawId].fleeNotified = false
    end
end

-- Main AI Update Function
local function UpdateOutlawAI(outlawId, outlaw)
    if not outlawAI[outlawId] then
        -- Initialize AI state
        outlawAI[outlawId] = {
            state = AI_STATES.PATROL,
            target = nil,
            patrolTarget = nil,
            alertTime = 0,
            combatStartTime = 0,
            searchTime = 0,
            fleeTime = 0,
            reactionTime = nil,
            seekingCover = false,
            calledBackup = false,
            fleeNotified = false
        }
    end
    
    local currentState = outlawAI[outlawId].state
    
    -- Update AI based on current state
    if currentState == AI_STATES.PATROL then
        PatrolBehavior(outlawId, outlaw)
    elseif currentState == AI_STATES.ALERT then
        AlertBehavior(outlawId, outlaw)
    elseif currentState == AI_STATES.COMBAT then
        CombatBehavior(outlawId, outlaw)
    elseif currentState == AI_STATES.SEARCH then
        SearchBehavior(outlawId, outlaw)
    elseif currentState == AI_STATES.FLEE then
        FleeBehavior(outlawId, outlaw)
    end
end

-- AI Update Thread
CreateThread(function()
    while true do
        Wait(aiUpdateInterval)
        
        if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetSpawnedOutlaws then
            local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
            
                for outlawId, outlaw in pairs(spawnedOutlaws) do
                    if outlaw.entity and DoesEntityExist(outlaw.entity) and not IsEntityDead(outlaw.entity) then
                        UpdateOutlawAI(outlawId, outlaw)
                    else
                        -- Clean up AI state for dead/missing outlaws
                        outlawAI[outlawId] = nil
                    end
                end
            end
    end
end)

-- Event Handlers
RegisterNetEvent('rsg-outlaws:client:startAI', function(outlawId)
    -- AI will be initialized on first update
end)

RegisterNetEvent('rsg-outlaws:client:callBackup', function(outlawId, coords)
    -- Find nearby outlaws and alert them
    if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetSpawnedOutlaws then
        local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
        
            for id, outlaw in pairs(spawnedOutlaws) do
                if id ~= outlawId and outlaw.entity and DoesEntityExist(outlaw.entity) then
                    local outlawCoords = GetEntityCoords(outlaw.entity)
                    local distance = #(coords - outlawCoords)
                    
                    if distance <= 100.0 and outlawAI[id] then
                        -- Alert this outlaw
                        outlawAI[id].state = AI_STATES.ALERT
                        outlawAI[id].alertTime = GetGameTimer()
                        
                        -- Find the target that called for backup
                        if outlawAI[outlawId] and outlawAI[outlawId].target then
                            outlawAI[id].target = outlawAI[outlawId].target
                        end
                    end
                end
            end
        end
    
    RSGCore.Functions.Notify(Lang:t('info.backup_called'), 'error', 3000)
end)

-- Cleanup when outlaw is despawned
AddEventHandler('rsg-outlaws:client:outlawDespawned', function(outlawId)
    outlawAI[outlawId] = nil
end)

-- Exports
exports('GetOutlawAIState', function(outlawId)
    return outlawAI[outlawId]
end)

exports('SetOutlawAIState', function(outlawId, state)
    if outlawAI[outlawId] then
        outlawAI[outlawId].state = state
    end
end)