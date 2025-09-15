local RSGCore = exports['rsg-core']:GetCoreObject()

-- Combat system variables
local combatMode = false
local lastCombatTime = 0
local combatStats = {
    kills = 0,
    deaths = 0,
    accuracy = 0,
    shots_fired = 0,
    shots_hit = 0
}

-- Combat enhancement functions
local function EnhanceCombatAccuracy(ped, accuracy)
    if not DoesEntityExist(ped) then return end
    
    -- Apply accuracy modifiers based on conditions
    local finalAccuracy = accuracy
    
    -- Check if ped is moving
    if GetEntitySpeed(ped) > 1.0 then
        finalAccuracy = finalAccuracy * Config.AI.accuracy_modifiers.moving
    end
    
    -- Check if ped is in cover
    if IsPedInCover(ped, false) then
        finalAccuracy = finalAccuracy * Config.AI.accuracy_modifiers.cover
    end
    
    -- Check if ped is injured
    local health = GetEntityHealth(ped)
    local maxHealth = GetEntityMaxHealth(ped)
    if health / maxHealth < 0.5 then
        finalAccuracy = finalAccuracy * Config.AI.accuracy_modifiers.injured
    end
    
    -- Check time of day (night penalty)
    local hour = GetClockHours()
    if hour < 6 or hour > 20 then
        finalAccuracy = finalAccuracy * Config.AI.accuracy_modifiers.night
    end
    
    SetPedAccuracy(ped, math.floor(finalAccuracy * 100))
end

local function ApplyCombatModifiers(ped, outlawData)
    if not DoesEntityExist(ped) then return end
    
    -- Set combat attributes based on outlaw type
    local outlawConfig = Config.OutlawTypes[outlawData.type]
    if not outlawConfig then return end
    
    -- Enhanced accuracy
    EnhanceCombatAccuracy(ped, outlawConfig.accuracy)
    
    -- Set damage modifier
    SetPedDamageMultiplier(ped, outlawConfig.damage)
    
    -- Combat behavior based on type
    if outlawData.type == 'legendary' then
        -- Legendary outlaws are more aggressive and tactical
        SetPedCombatAttributes(ped, 5, true) -- Can fight armed peds when not armed
        SetPedCombatAttributes(ped, 46, true) -- Always use cover
        SetPedCombatAttributes(ped, 3, true) -- Can taunt in combat
        SetPedCombatAttributes(ped, 1, true) -- Can use dynamic strafe decisions
        SetPedCombatAttributes(ped, 2, true) -- Can investigate disturbances
        SetPedCombatAttributes(ped, 42, true) -- Will always fight upon getting threat response task
    elseif outlawData.type == 'veteran' then
        -- Veterans use cover and are tactical
        SetPedCombatAttributes(ped, 46, true) -- Use cover
        SetPedCombatAttributes(ped, 1, true) -- Dynamic strafe
        SetPedCombatAttributes(ped, 3, true) -- Can taunt
    elseif outlawData.type == 'experienced' then
        -- Experienced outlaws are somewhat tactical
        SetPedCombatAttributes(ped, 46, true) -- Use cover
        SetPedCombatAttributes(ped, 1, true) -- Dynamic strafe
    else
        -- Rookies are basic fighters
        SetPedCombatAttributes(ped, 5, true) -- Can fight armed when not armed
    end
    
    -- Set combat range
    SetPedCombatRange(ped, 2) -- Medium range combat
    
    -- Set movement clipset based on type
    if outlawData.type == 'legendary' or outlawData.type == 'veteran' then
        RequestAnimSet("move_m@confident")
        if HasAnimSetLoaded("move_m@confident") then
            SetPedMovementClipset(ped, "move_m@confident", 1.0)
        end
    end
end

local function HandleOutlawDeath(ped, killer, outlawData)
    if not DoesEntityExist(ped) then return end
    
    local pedCoords = GetEntityCoords(ped)
    
    -- Create death effects
    if outlawData.type == 'legendary' then
        -- Special effects for legendary outlaw death
        CreateThread(function()
            local particleDict = "scr_mp_lobby"
            local particleName = "scr_mp_lobby_confetti"
            
            RequestNamedPtfxAsset(particleDict)
            while not HasNamedPtfxAssetLoaded(particleDict) do
                Wait(1)
            end
            
            UseParticleFxAssetNextCall(particleDict)
            StartParticleFxLoopedAtCoord(particleName, pedCoords.x, pedCoords.y, pedCoords.z + 1.0, 0.0, 0.0, 0.0, 1.0, false, false, false, false)
        end)
    end
    
    -- Generate loot
    TriggerServerEvent('rsg-outlaws:server:generateLoot', GetPlayerServerId(PlayerId()), outlawData.type, pedCoords)
    
    -- Update combat stats if player killed the outlaw
    if killer == PlayerPedId() then
        combatStats.kills = combatStats.kills + 1
        
        -- Notify server
        TriggerServerEvent('rsg-outlaws:server:playerKilledOutlaw', outlawData.id, outlawData.type)
    end
    
    -- Play death sound
    PlaySoundFrontend("CHECKPOINT_PERFECT", "HUD_MINI_GAME_SOUNDSET", true, 1)
end

local function MonitorCombat()
    CreateThread(function()
        while true do
            Wait(1000)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            local inCombat = IsPedInCombat(playerPed, 0)
            
            if inCombat then
                if not combatMode then
                    combatMode = true
                    TriggerEvent('rsg-outlaws:client:combatStarted')
                end
                lastCombatTime = GetGameTimer()
            else
                if combatMode and GetGameTimer() - lastCombatTime > 5000 then
                    combatMode = false
                    TriggerEvent('rsg-outlaws:client:combatEnded')
                end
            end
            
            -- Monitor outlaw combat
            local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
            for outlawId, outlaw in pairs(spawnedOutlaws) do
                if outlaw.entity and DoesEntityExist(outlaw.entity) then
                    if IsEntityDead(outlaw.entity) and not outlaw.deathHandled then
                        outlaw.deathHandled = true
                        
                        -- Find who killed the outlaw
                        local killer = GetPedSourceOfDeath(outlaw.entity)
                        HandleOutlawDeath(outlaw.entity, killer, outlaw.data)
                    elseif IsPedInCombat(outlaw.entity, 0) then
                        -- Apply combat modifiers during combat
                        ApplyCombatModifiers(outlaw.entity, outlaw.data)
                    end
                end
            end
        end
    end)
end

-- Combat events
local function OnCombatStarted()
    -- Enhanced combat mode effects
    SetPlayerHealthRechargeMultiplier(PlayerId(), 0.5) -- Slower health regen in combat
    
    -- Show combat UI
    TriggerEvent('rsg-outlaws:client:showCombatUI', true)
end

local function OnCombatEnded()
    -- Reset combat effects
    SetPlayerHealthRechargeMultiplier(PlayerId(), 1.0)
    
    -- Hide combat UI
    TriggerEvent('rsg-outlaws:client:showCombatUI', false)
    
    -- Calculate accuracy
    if combatStats.shots_fired > 0 then
        combatStats.accuracy = (combatStats.shots_hit / combatStats.shots_fired) * 100
    end
end

-- Weapon damage modifiers
local function ApplyWeaponDamageModifiers()
    CreateThread(function()
        while true do
            Wait(100)
            
            local playerPed = PlayerPedId()
            -- Use RedM compatible weapon check
            local weapon = GetCurrentPedWeapon(playerPed, true, 0, true)
            
            if weapon ~= GetHashKey("WEAPON_UNARMED") then
                -- Apply damage modifiers based on weapon type and player stats
                if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetPlayerReputation then
                    local playerReputation = exports['rsg-outlaws']:GetPlayerReputation()
                    local reputationMultiplier = 1.0
                    
                    if playerReputation and playerReputation.level == 'Gunslinger' then
                        reputationMultiplier = 1.1
                    elseif playerReputation and playerReputation.level == 'Legendary' then
                        reputationMultiplier = 1.2
                    end
                    
                    -- Apply the multiplier (this would need to be implemented based on your framework)
                    -- SetPlayerWeaponDamageModifier(PlayerId(), reputationMultiplier)
                end
            end
        end
    end)
end

-- Shooting accuracy tracking
local function TrackShooting()
    CreateThread(function()
        while true do
            Wait(0)
            
            local playerPed = PlayerPedId()
            
            if IsPedShooting(playerPed) then
                combatStats.shots_fired = combatStats.shots_fired + 1
                
                -- Check if shot hit a target (simplified)
                if exports['rsg-outlaws'] and exports['rsg-outlaws'].GetSpawnedOutlaws then
                    local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
                    for _, outlaw in pairs(spawnedOutlaws) do
                        if outlaw.entity and DoesEntityExist(outlaw.entity) then
                            if HasEntityBeenDamagedByEntity(outlaw.entity, playerPed, 1) then
                                combatStats.shots_hit = combatStats.shots_hit + 1
                                ClearEntityLastDamageEntity(outlaw.entity)
                                break
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- Dueling system
local duelInProgress = false
local duelTarget = nil
local duelCountdown = 0

local function StartDuel(targetPed)
    if duelInProgress then return end
    
    duelInProgress = true
    duelTarget = targetPed
    duelCountdown = 3
    
    local playerPed = PlayerPedId()
    
    -- Position players for duel
    local playerCoords = GetEntityCoords(playerPed)
    local targetCoords = GetEntityCoords(targetPed)
    local midpoint = (playerCoords + targetCoords) / 2
    
    -- Face each other
    TaskTurnPedToFaceEntity(playerPed, targetPed, 2000)
    TaskTurnPedToFaceEntity(targetPed, playerPed, 2000)
    
    -- Countdown
    CreateThread(function()
        while duelCountdown > 0 do
            RSGCore.Functions.Notify("Duel starts in: " .. duelCountdown, 'error', 1000)
            Wait(1000)
            duelCountdown = duelCountdown - 1
        end
        
        RSGCore.Functions.Notify("DRAW!", 'error', 2000)
        
        -- Enable combat
        TaskCombatPed(targetPed, playerPed, 0, 16)
        
        -- Monitor duel outcome
        CreateThread(function()
            while duelInProgress do
                Wait(100)
                
                if IsEntityDead(playerPed) or IsEntityDead(targetPed) then
                    duelInProgress = false
                    
                    if IsEntityDead(targetPed) then
                        RSGCore.Functions.Notify("You won the duel!", 'success', 3000)
                        -- Bonus rewards for winning duel
                        TriggerServerEvent('rsg-outlaws:server:duelWon', GetPlayerServerId(PlayerId()))
                    else
                        RSGCore.Functions.Notify("You lost the duel!", 'error', 3000)
                    end
                    
                    duelTarget = nil
                    break
                end
            end
        end)
    end)
end

-- Event handlers
RegisterNetEvent('rsg-outlaws:client:combatStarted', function()
    OnCombatStarted()
end)

RegisterNetEvent('rsg-outlaws:client:combatEnded', function()
    OnCombatEnded()
end)

RegisterNetEvent('rsg-outlaws:client:challengeToDuel', function(targetId)
    local targetPed = GetPlayerPed(GetPlayerFromServerId(targetId))
    if DoesEntityExist(targetPed) then
        StartDuel(targetPed)
    end
end)

-- Initialize combat system
CreateThread(function()
    MonitorCombat()
    ApplyWeaponDamageModifiers()
    TrackShooting()
end)

-- Exports
exports('GetCombatStats', function()
    return combatStats
end)

exports('IsInCombat', function()
    return combatMode
end)

exports('StartDuel', function(targetPed)
    StartDuel(targetPed)
end)

exports('GetCombatMode', function()
    return combatMode
end)