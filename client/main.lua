local RSGCore = exports['rsg-core']:GetCoreObject()

-- Client-side variables
local spawnedOutlaws = {}
local spawnedGangs = {}
local playerBounty = 0
local playerReputation = {reputation = 0, level = 'Unknown'}
local isUIOpen = false

-- Utility functions
local function DrawText3D(coords, text)
    local onScreen, _x, _y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z + 1.0)
    if onScreen then
        SetTextScale(0.35, 0.35)
        SetTextFontForCurrentCommand(1)
        SetTextColor(255, 255, 255, 215)
        SetTextCentre(true)
        DisplayText(CreateVarString(10, "LITERAL_STRING", text), _x, _y)
    end
end

local function GetClosestOutlaw(coords, maxDistance)
    local closest = nil
    local closestDistance = maxDistance or 50.0
    
    for outlawId, outlaw in pairs(spawnedOutlaws) do
        if outlaw.entity and DoesEntityExist(outlaw.entity) then
            local outlawCoords = GetEntityCoords(outlaw.entity)
            local distance = #(coords - outlawCoords)
            
            if distance < closestDistance then
                closest = outlaw
                closestDistance = distance
            end
        end
    end
    
    return closest, closestDistance
end

local function ShowNotification(text, type)
    RSGCore.Functions.Notify(text, type or 'primary', 5000)
end

-- Outlaw management functions
local function CreateOutlawEntity(outlawData)
    local model = GetHashKey(outlawData.model)
    
    RequestModel(model)
    while not HasModelLoaded(model) do
        Wait(1)
    end
    
    local ped = CreatePed(model, outlawData.coords.x, outlawData.coords.y, outlawData.coords.z, 0.0, true, true, true, true)
    
    if not DoesEntityExist(ped) then
        return nil
    end
    
    -- Set ped properties
    SetEntityHealth(ped, outlawData.health)
    SetPedMaxHealth(ped, outlawData.health)
    
    if outlawData.armor > 0 then
        SetPedArmour(ped, outlawData.armor)
    end
    
    -- Give weapons
    if outlawData.weapons and #outlawData.weapons > 0 then
        for _, weapon in ipairs(outlawData.weapons) do
            GiveWeaponToPed(ped, GetHashKey(weapon), 100, true, true, 0, false, 0.5, 1.0, 1.0, true)
        end
        
        -- Set current weapon
        SetCurrentPedWeapon(ped, GetHashKey(outlawData.weapons[1]), true, 0, false, false)
    end
    
    -- Set ped attributes
    SetPedAccuracy(ped, math.floor(outlawData.accuracy * 100))
    SetPedCombatAttributes(ped, 46, true) -- Can use cover
    SetPedCombatAttributes(ped, 5, true) -- Can fight armed peds when not armed
    SetPedCombatAttributes(ped, 1, true) -- Can use dynamic strafe decisions
    SetPedCombatAttributes(ped, 3, true) -- Can taunt in combat
    
    -- Set relationship groups
    SetPedRelationshipGroupHash(ped, GetHashKey('OUTLAWS'))
    SetRelationshipBetweenGroups(5, GetHashKey('OUTLAWS'), GetHashKey('PLAYER'))
    SetRelationshipBetweenGroups(5, GetHashKey('PLAYER'), GetHashKey('OUTLAWS'))
    
    -- Set as mission entity
    SetEntityAsMissionEntity(ped, true, true)
    SetPedAsEnemy(ped, true)
    
    -- Add blip if legendary
    local blip = nil
    if outlawData.type == 'legendary' then
        blip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, outlawData.coords.x, outlawData.coords.y, outlawData.coords.z)
        SetBlipSprite(blip, -1282792512, true)
        SetBlipScale(blip, 0.8)
        Citizen.InvokeNative(0x9CB1A1623062F402, blip, 'Legendary Outlaw')
    end
    
    return ped, blip
end

local function SpawnOutlaw(outlawData)
    if spawnedOutlaws[outlawData.id] then
        return -- Already spawned
    end
    
    local entity, blip = CreateOutlawEntity(outlawData)
    if not entity then
        return
    end
    
    spawnedOutlaws[outlawData.id] = {
        entity = entity,
        blip = blip,
        data = outlawData,
        lastSeen = GetGameTimer(),
        state = 'patrol',
        target = nil,
        lastPosition = outlawData.coords,
        alertLevel = 0
    }
    
    -- Start AI behavior
    TriggerEvent('rsg-outlaws:client:startAI', outlawData.id)
    
    -- Show notification for legendary outlaws
    if outlawData.type == 'legendary' then
        ShowNotification(Lang:t('info.outlaw_spotted', {name = Config.OutlawTypes[outlawData.type].name}), 'error')
    end
end

local function DespawnOutlaw(outlawId)
    local outlaw = spawnedOutlaws[outlawId]
    if not outlaw then return end
    
    if outlaw.entity and DoesEntityExist(outlaw.entity) then
        DeleteEntity(outlaw.entity)
    end
    
    if outlaw.blip then
        RemoveBlip(outlaw.blip)
    end
    
    spawnedOutlaws[outlawId] = nil
end

-- Gang management
local function SpawnGang(gangData)
    if spawnedGangs[gangData.id] then
        return -- Already spawned
    end
    
    spawnedGangs[gangData.id] = gangData
    
    -- Show notification
    local gangConfig = Config.Gangs[gangData.name]
    if gangConfig then
        ShowNotification(Lang:t('info.gang_nearby', {gang = gangConfig.name}), 'error')
    end
end

-- Event handlers
RegisterNetEvent('rsg-outlaws:client:spawnOutlawEntity', function(outlawData)
    SpawnOutlaw(outlawData)
end)

RegisterNetEvent('rsg-outlaws:client:despawnOutlaw', function(outlawId)
    DespawnOutlaw(outlawId)
end)

RegisterNetEvent('rsg-outlaws:client:gangSpawned', function(gangData)
    SpawnGang(gangData)
end)

RegisterNetEvent('rsg-outlaws:client:spawnOutlaw', function(outlawType)
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    TriggerServerEvent('rsg-outlaws:server:requestSpawn', outlawType, coords)
end)

RegisterNetEvent('rsg-outlaws:client:spawnGang', function(gangName)
    local playerPed = PlayerPedId()
    local coords = GetEntityCoords(playerPed)
    TriggerServerEvent('rsg-outlaws:server:requestGangSpawn', gangName, coords)
end)

RegisterNetEvent('rsg-outlaws:client:clearAllOutlaws', function()
    for outlawId, _ in pairs(spawnedOutlaws) do
        DespawnOutlaw(outlawId)
    end
    spawnedGangs = {}
end)

RegisterNetEvent('rsg-outlaws:client:outlawKilled', function(name, bounty)
    ShowNotification(Lang:t('success.outlaw_killed', {name = name, bounty = bounty}), 'success')
end)

RegisterNetEvent('rsg-outlaws:client:gangEliminated', function(xp)
    ShowNotification(Lang:t('success.gang_eliminated', {xp = xp}), 'success')
end)

RegisterNetEvent('rsg-outlaws:client:reputationGained', function(xp)
    ShowNotification(Lang:t('info.reputation_gained', {xp = xp}), 'primary')
end)

RegisterNetEvent('rsg-outlaws:client:levelUp', function(level)
    ShowNotification(Lang:t('info.level_up', {level = level}), 'success')
    playerReputation.level = level
end)

RegisterNetEvent('rsg-outlaws:client:bountyUpdated', function(bounty)
    playerBounty = bounty
    ShowNotification(Lang:t('info.bounty_increased', {amount = bounty}), 'error')
end)

-- Main thread
CreateThread(function()
    while true do
        Wait(1000)
        
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        
        -- Check for dead outlaws
        for outlawId, outlaw in pairs(spawnedOutlaws) do
            if outlaw.entity and DoesEntityExist(outlaw.entity) then
                if IsEntityDead(outlaw.entity) then
                    -- Notify server about kill
                    TriggerServerEvent('rsg-outlaws:server:outlawKilled', outlawId, outlaw.data.type)
                    TriggerServerEvent('rsg-outlaws:server:outlawDied', outlawId)
                    
                    -- Clean up locally
                    DespawnOutlaw(outlawId)
                end
            else
                -- Entity doesn't exist, clean up
                spawnedOutlaws[outlawId] = nil
            end
        end
        
        -- Update outlaw positions and states
        for outlawId, outlaw in pairs(spawnedOutlaws) do
            if outlaw.entity and DoesEntityExist(outlaw.entity) then
                outlaw.lastPosition = GetEntityCoords(outlaw.entity)
                outlaw.lastSeen = GetGameTimer()
            end
        end
    end
end)

-- Debug thread (only if debug is enabled)
if Config.Debug then
    CreateThread(function()
        while true do
            Wait(0)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            -- Draw debug info for nearby outlaws
            for outlawId, outlaw in pairs(spawnedOutlaws) do
                if outlaw.entity and DoesEntityExist(outlaw.entity) then
                    local outlawCoords = GetEntityCoords(outlaw.entity)
                    local distance = #(playerCoords - outlawCoords)
                    
                    if distance <= 50.0 then
                        local text = string.format("%s\nID: %s\nState: %s\nHealth: %d",
                            Config.OutlawTypes[outlaw.data.type].name,
                            outlawId,
                            outlaw.state,
                            GetEntityHealth(outlaw.entity)
                        )
                        DrawText3D(outlawCoords, text)
                    end
                end
            end
        end
    end)
end

-- Exports
exports('GetSpawnedOutlaws', function()
    return spawnedOutlaws
end)

exports('GetSpawnedGangs', function()
    return spawnedGangs
end)

exports('GetPlayerBounty', function()
    return playerBounty
end)

exports('GetPlayerReputation', function()
    return playerReputation
end)