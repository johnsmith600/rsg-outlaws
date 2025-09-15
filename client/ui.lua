local RSGCore = exports['rsg-core']:GetCoreObject()

-- UI state variables
local uiOpen = false
local currentMenu = 'main'
local lootDrops = {}
local bountyTargets = {}

-- UI Management
local function ToggleUI(state)
    uiOpen = state
    SetNuiFocus(state, state)
    SendNUIMessage({
        type = 'toggleUI',
        show = state
    })
end

local function UpdateUI()
    if not uiOpen then return end
    
    local playerReputation = exports['rsg-outlaws']:GetPlayerReputation()
    local playerBounty = exports['rsg-outlaws']:GetPlayerBounty()
    local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
    local spawnedGangs = exports['rsg-outlaws']:GetSpawnedGangs()
    
    -- Prepare outlaw data
    local outlawData = {}
    for outlawId, outlaw in pairs(spawnedOutlaws) do
        if outlaw.entity and DoesEntityExist(outlaw.entity) then
            local outlawCoords = GetEntityCoords(outlaw.entity)
            local playerCoords = GetEntityCoords(PlayerPedId())
            local distance = #(outlawCoords - playerCoords)
            
            table.insert(outlawData, {
                id = outlawId,
                type = outlaw.data.type,
                name = Config.OutlawTypes[outlaw.data.type].name,
                gang = outlaw.data.gang,
                distance = math.floor(distance),
                health = GetEntityHealth(outlaw.entity),
                maxHealth = GetEntityMaxHealth(outlaw.entity),
                coords = outlawCoords
            })
        end
    end
    
    -- Prepare gang data
    local gangData = {}
    for gangId, gang in pairs(spawnedGangs) do
        local gangConfig = Config.Gangs[gang.name]
        if gangConfig then
            table.insert(gangData, {
                id = gangId,
                name = gangConfig.name,
                memberCount = #gang.members,
                coords = gang.coords,
                reputation = gangConfig.reputation
            })
        end
    end
    
    SendNUIMessage({
        type = 'updateData',
        data = {
            player = {
                reputation = playerReputation,
                bounty = playerBounty
            },
            outlaws = outlawData,
            gangs = gangData,
            lootDrops = lootDrops,
            bounties = bountyTargets
        }
    })
end

-- Loot drop management
local function CreateLootDropMarker(dropId, coords, outlawType)
    lootDrops[dropId] = {
        coords = coords,
        type = outlawType,
        marker = nil,
        blip = nil
    }
    
    -- Create blip for loot drop
    local blip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, coords.x, coords.y, coords.z)
    SetBlipSprite(blip, -2128054417, true) -- Loot bag icon
    SetBlipScale(blip, 0.6)
    Citizen.InvokeNative(0x9CB1A1623062F402, blip, 'Outlaw Loot')
    
    lootDrops[dropId].blip = blip
    
    -- Create interaction thread
    CreateThread(function()
        while lootDrops[dropId] do
            Wait(0)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            local distance = #(coords - playerCoords)
            
            if distance <= 50.0 then
                -- Draw marker
                DrawMarker(1, coords.x, coords.y, coords.z - 1.0, 
                          0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 
                          2.0, 2.0, 1.0, 
                          255, 215, 0, 200, false, true, 2, false, nil, nil, false)
                
                if distance <= 3.0 then
                    -- Show interaction prompt
                    local onScreen, _x, _y = GetScreenCoordFromWorldCoord(coords.x, coords.y, coords.z + 1.0)
                    if onScreen then
                        SetTextScale(0.4, 0.4)
                        SetTextFontForCurrentCommand(1)
                        SetTextColor(255, 255, 255, 255)
                        SetTextCentre(true)
                        DisplayText(CreateVarString(10, "LITERAL_STRING", "Press [E] to collect loot"), _x, _y)
                    end
                    
                    if IsControlJustPressed(0, 0xCEFD9220) then -- E key
                        TriggerServerEvent('rsg-outlaws:server:claimLoot', dropId)
                    end
                end
            end
        end
    end)
end

local function RemoveLootDropMarker(dropId)
    local drop = lootDrops[dropId]
    if not drop then return end
    
    if drop.blip then
        RemoveBlip(drop.blip)
    end
    
    lootDrops[dropId] = nil
end

-- Bounty tracking
local function TrackBountyTarget(citizenid, amount, reason)
    bountyTargets[citizenid] = {
        amount = amount,
        reason = reason,
        tracked = false
    }
    
    UpdateUI()
end

local function RemoveBountyTarget(citizenid)
    bountyTargets[citizenid] = nil
    UpdateUI()
end

-- Gang territory visualization
local function DrawGangTerritories()
    if not Config.Debug then return end
    
    CreateThread(function()
        while true do
            Wait(0)
            
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            
            for gangName, gangData in pairs(Config.Gangs) do
                local territory = gangData.territory
                local distance = #(playerCoords - territory.center)
                
                if distance <= territory.radius + 100.0 then
                    -- Draw territory boundary
                    DrawMarker(1, territory.center.x, territory.center.y, territory.center.z - 1.0, 
                              0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 
                              territory.radius * 2, territory.radius * 2, 5.0, 
                              255, 0, 0, 30, false, true, 2, false, nil, nil, false)
                    
                    -- Draw gang name
                    if distance <= territory.radius then
                        local onScreen, _x, _y = GetScreenCoordFromWorldCoord(territory.center.x, territory.center.y, territory.center.z + 10.0)
                        if onScreen then
                            SetTextScale(0.6, 0.6)
                            SetTextFontForCurrentCommand(1)
                            SetTextColor(255, 0, 0, 255)
                            SetTextCentre(true)
                            DisplayText(CreateVarString(10, "LITERAL_STRING", gangData.name .. " Territory"), _x, _y)
                        end
                    end
                end
            end
        end
    end)
end

-- Combat UI
local combatUIActive = false

local function ShowCombatUI(show)
    combatUIActive = show
    
    SendNUIMessage({
        type = 'toggleCombatUI',
        show = show
    })
    
    if show then
        CreateThread(function()
            while combatUIActive do
                Wait(100)
                
                local combatStats = exports['rsg-outlaws']:GetCombatStats()
                local playerPed = PlayerPedId()
                local health = GetEntityHealth(playerPed)
                local maxHealth = GetEntityMaxHealth(playerPed)
                
                SendNUIMessage({
                    type = 'updateCombatUI',
                    data = {
                        health = health,
                        maxHealth = maxHealth,
                        accuracy = combatStats.accuracy,
                        kills = combatStats.kills
                    }
                })
            end
        end)
    end
end

-- Notification system
local function ShowAdvancedNotification(title, message, type, duration)
    SendNUIMessage({
        type = 'showNotification',
        data = {
            title = title,
            message = message,
            type = type or 'info',
            duration = duration or 5000
        }
    })
end

-- Event handlers
RegisterNetEvent('rsg-outlaws:client:lootDropCreated', function(dropId, coords, outlawType)
    CreateLootDropMarker(dropId, coords, outlawType)
    ShowAdvancedNotification('Loot Drop', 'Outlaw loot available nearby', 'success', 3000)
end)

RegisterNetEvent('rsg-outlaws:client:lootDropRemoved', function(dropId)
    RemoveLootDropMarker(dropId)
end)

RegisterNetEvent('rsg-outlaws:client:lootDropClaimed', function(dropId)
    RemoveLootDropMarker(dropId)
    ShowAdvancedNotification('Loot Claimed', 'You collected the outlaw loot', 'success', 3000)
end)

RegisterNetEvent('rsg-outlaws:client:treasureCacheFound', function(dropId, coords, cacheType)
    CreateLootDropMarker(dropId, coords, 'treasure')
    ShowAdvancedNotification('Treasure Found!', 'A hidden cache has been discovered', 'legendary', 5000)
end)

RegisterNetEvent('rsg-outlaws:client:clearAllLoot', function()
    for dropId, _ in pairs(lootDrops) do
        RemoveLootDropMarker(dropId)
    end
end)

RegisterNetEvent('rsg-outlaws:client:newBountyAvailable', function(citizenid, amount, reason)
    TrackBountyTarget(citizenid, amount, reason)
    ShowAdvancedNotification('New Bounty', 'A new bounty is available: $' .. amount, 'error', 5000)
end)

RegisterNetEvent('rsg-outlaws:client:bountyCollected', function(citizenid, amount)
    RemoveBountyTarget(citizenid)
    ShowAdvancedNotification('Bounty Collected', 'Bounty of $' .. amount .. ' was claimed', 'success', 5000)
end)

RegisterNetEvent('rsg-outlaws:client:gangWarStarted', function(gang1, gang2, reason)
    ShowAdvancedNotification('Gang War!', gang1 .. ' vs ' .. gang2 .. ' - ' .. reason, 'error', 8000)
end)

RegisterNetEvent('rsg-outlaws:client:gangWarEnded', function(gang1, gang2, winner)
    local message = winner and (winner .. ' won the war!') or 'The war ended in a stalemate'
    ShowAdvancedNotification('Gang War Over', message, 'info', 6000)
end)

RegisterNetEvent('rsg-outlaws:client:showCombatUI', function(show)
    ShowCombatUI(show)
end)

-- NUI Callbacks
RegisterNUICallback('closeUI', function(data, cb)
    ToggleUI(false)
    cb('ok')
end)

RegisterNUICallback('trackOutlaw', function(data, cb)
    local outlawId = data.outlawId
    local spawnedOutlaws = exports['rsg-outlaws']:GetSpawnedOutlaws()
    local outlaw = spawnedOutlaws[outlawId]
    
    if outlaw and outlaw.entity and DoesEntityExist(outlaw.entity) then
        local coords = GetEntityCoords(outlaw.entity)
        SetNewWaypoint(coords.x, coords.y)
        ShowAdvancedNotification('Tracking', 'Waypoint set to outlaw location', 'info', 3000)
    end
    
    cb('ok')
end)

RegisterNUICallback('spawnOutlaw', function(data, cb)
    local outlawType = data.outlawType
    if exports['rsg-outlaws']:CanRequestSpawn() then
        exports['rsg-outlaws']:RequestOutlawSpawn(outlawType)
    else
        ShowAdvancedNotification('Error', 'Please wait before spawning another outlaw', 'error', 3000)
    end
    cb('ok')
end)

RegisterNUICallback('spawnGang', function(data, cb)
    local gangName = data.gangName
    if exports['rsg-outlaws']:CanRequestSpawn() then
        exports['rsg-outlaws']:RequestGangSpawn(gangName)
    else
        ShowAdvancedNotification('Error', 'Please wait before spawning another gang', 'error', 3000)
    end
    cb('ok')
end)

-- Commands
RegisterCommand('outlaws', function()
    ToggleUI(not uiOpen)
end)

-- Key mapping for RedM (if supported)
if RegisterKeyMapping then
    RegisterKeyMapping('outlaws', 'Toggle Outlaws UI', 'keyboard', 'F6')
end

-- Main UI update thread
CreateThread(function()
    while true do
        Wait(2000) -- Update every 2 seconds
        
        if uiOpen then
            UpdateUI()
        end
    end
end)

-- Initialize UI system
CreateThread(function()
    DrawGangTerritories()
end)

-- Exports
exports('ToggleUI', function(state)
    ToggleUI(state)
end)

exports('ShowAdvancedNotification', function(title, message, type, duration)
    ShowAdvancedNotification(title, message, type, duration)
end)

exports('IsUIOpen', function()
    return uiOpen
end)