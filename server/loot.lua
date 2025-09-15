local RSGCore = exports['rsg-core']:GetCoreObject()

-- Loot system variables
local activeLootDrops = {}
local lootDropId = 0

-- Utility functions
local function GenerateLootDropId()
    lootDropId = lootDropId + 1
    return 'loot_' .. lootDropId
end

local function GetLootTableForOutlaw(outlawType)
    if outlawType == 'rookie' then
        return 'common'
    elseif outlawType == 'experienced' then
        return 'uncommon'
    elseif outlawType == 'veteran' then
        return 'rare'
    elseif outlawType == 'legendary' then
        return 'legendary'
    end
    return 'common'
end

local function RollForItem(itemData)
    return math.random() <= itemData.chance
end

local function GenerateLoot(lootTable)
    local loot = {
        money = 0,
        items = {}
    }
    
    local lootConfig = Config.LootTables[lootTable]
    if not lootConfig then
        return loot
    end
    
    -- Generate money
    if lootConfig.money then
        loot.money = math.random(lootConfig.money.min, lootConfig.money.max)
    end
    
    -- Generate items
    if lootConfig.items then
        for _, itemData in ipairs(lootConfig.items) do
            if RollForItem(itemData) then
                local amount = math.random(itemData.amount[1], itemData.amount[2])
                table.insert(loot.items, {
                    item = itemData.item,
                    amount = amount
                })
            end
        end
    end
    
    return loot
end

local function CreateLootDrop(coords, lootTable, outlawType)
    local dropId = GenerateLootDropId()
    local loot = GenerateLoot(lootTable)
    
    -- Add special items for legendary outlaws
    if outlawType == 'legendary' then
        -- Chance for rare weapons or special items
        if math.random() < 0.3 then
            table.insert(loot.items, {
                item = 'weapon_cattleman_revolver', -- Example rare weapon
                amount = 1
            })
        end
        
        if math.random() < 0.2 then
            table.insert(loot.items, {
                item = 'consumable_potent_medicine',
                amount = math.random(1, 3)
            })
        end
    end
    
    activeLootDrops[dropId] = {
        coords = coords,
        loot = loot,
        outlawType = outlawType,
        created_at = GetGameTimer(),
        claimed = false
    }
    
    -- Notify clients about the loot drop
    TriggerClientEvent('rsg-outlaws:client:lootDropCreated', -1, dropId, coords, outlawType)
    
    -- Auto-cleanup after 5 minutes
    SetTimeout(300000, function()
        if activeLootDrops[dropId] and not activeLootDrops[dropId].claimed then
            activeLootDrops[dropId] = nil
            TriggerClientEvent('rsg-outlaws:client:lootDropRemoved', -1, dropId)
        end
    end)
    
    return dropId
end

local function ClaimLootDrop(dropId, playerSrc)
    local drop = activeLootDrops[dropId]
    if not drop or drop.claimed then
        return false
    end
    
    local Player = RSGCore.Functions.GetPlayer(playerSrc)
    if not Player then
        return false
    end
    
    -- Give money
    if drop.loot.money > 0 then
        Player.Functions.AddMoney('cash', drop.loot.money)
    end
    
    -- Give items
    local itemsGiven = {}
    for _, itemData in ipairs(drop.loot.items) do
        local success = Player.Functions.AddItem(itemData.item, itemData.amount)
        if success then
            table.insert(itemsGiven, {
                item = itemData.item,
                amount = itemData.amount,
                label = RSGCore.Shared.Items[itemData.item] and RSGCore.Shared.Items[itemData.item].label or itemData.item
            })
        end
    end
    
    -- Mark as claimed
    drop.claimed = true
    drop.claimed_by = Player.PlayerData.citizenid
    drop.claimed_at = GetGameTimer()
    
    -- Notify player
    local lootMessage = "Loot collected:"
    if drop.loot.money > 0 then
        lootMessage = lootMessage .. "\n$" .. drop.loot.money
    end
    
    for _, item in ipairs(itemsGiven) do
        lootMessage = lootMessage .. "\n" .. item.amount .. "x " .. item.label
    end
    
    TriggerClientEvent('RSGCore:Notify', playerSrc, lootMessage, 'success')
    TriggerClientEvent('rsg-outlaws:client:lootDropClaimed', playerSrc, dropId)
    
    -- Remove from active drops after a delay
    SetTimeout(5000, function()
        activeLootDrops[dropId] = nil
        TriggerClientEvent('rsg-outlaws:client:lootDropRemoved', -1, dropId)
    end)
    
    return true
end

-- Special loot events
local function CreateTreasureCache(coords, cacheType)
    local dropId = GenerateLootDropId()
    local loot = {
        money = math.random(100, 300),
        items = {}
    }
    
    -- Add special treasure items
    if cacheType == 'gang_stash' then
        table.insert(loot.items, {item = 'consumable_medicine', amount = math.random(2, 5)})
        table.insert(loot.items, {item = 'consumable_herb_oregano', amount = math.random(3, 8)})
        if math.random() < 0.4 then
            table.insert(loot.items, {item = 'weapon_cattleman_revolver', amount = 1})
        end
    elseif cacheType == 'outlaw_hideout' then
        loot.money = math.random(200, 500)
        table.insert(loot.items, {item = 'consumable_potent_medicine', amount = math.random(1, 3)})
        if math.random() < 0.6 then
            table.insert(loot.items, {item = 'weapon_schofield_revolver', amount = 1})
        end
    end
    
    activeLootDrops[dropId] = {
        coords = coords,
        loot = loot,
        outlawType = 'treasure',
        cacheType = cacheType,
        created_at = GetGameTimer(),
        claimed = false
    }
    
    TriggerClientEvent('rsg-outlaws:client:treasureCacheFound', -1, dropId, coords, cacheType)
    
    -- Treasure caches last longer (10 minutes)
    SetTimeout(600000, function()
        if activeLootDrops[dropId] and not activeLootDrops[dropId].claimed then
            activeLootDrops[dropId] = nil
            TriggerClientEvent('rsg-outlaws:client:lootDropRemoved', -1, dropId)
        end
    end)
    
    return dropId
end

-- Random treasure spawning system
CreateThread(function()
    while true do
        Wait(math.random(300000, 600000)) -- 5-10 minutes
        
        -- Random chance to spawn treasure
        if math.random() < 0.3 then
            -- Find a random spawn zone
            local zone = Config.SpawnZones[math.random(#Config.SpawnZones)]
            
            -- Generate random coordinates within the zone
            local angle = math.random() * 2 * math.pi
            local distance = math.random(zone.radius * 0.3, zone.radius * 0.8)
            
            local treasureCoords = vector3(
                zone.coords.x + math.cos(angle) * distance,
                zone.coords.y + math.sin(angle) * distance,
                zone.coords.z
            )
            
            -- Get ground Z coordinate
            local groundZ = GetGroundZFor_3dCoord(treasureCoords.x, treasureCoords.y, treasureCoords.z + 50.0, false)
            if groundZ ~= 0 then
                treasureCoords = vector3(treasureCoords.x, treasureCoords.y, groundZ)
            end
            
            local cacheType = math.random() < 0.6 and 'gang_stash' or 'outlaw_hideout'
            CreateTreasureCache(treasureCoords, cacheType)
        end
    end
end)

-- Event handlers
RegisterNetEvent('rsg-outlaws:server:generateLoot', function(playerSrc, outlawType, coords)
    local lootTable = GetLootTableForOutlaw(outlawType)
    CreateLootDrop(coords, lootTable, outlawType)
end)

RegisterNetEvent('rsg-outlaws:server:claimLoot', function(dropId)
    local src = source
    local success = ClaimLootDrop(dropId, src)
    
    if not success then
        TriggerClientEvent('RSGCore:Notify', src, 'Unable to claim loot', 'error')
    end
end)

RegisterNetEvent('rsg-outlaws:server:gangLootBonus', function(gangName, memberCount)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    -- Calculate bonus based on gang size and type
    local bonusMoney = memberCount * math.random(10, 25)
    local bonusXP = memberCount * 5
    
    Player.Functions.AddMoney('cash', bonusMoney)
    TriggerEvent('rsg-outlaws:server:addReputation', Player.PlayerData.citizenid, bonusXP)
    
    TriggerClientEvent('RSGCore:Notify', src, 
        'Gang elimination bonus: $' .. bonusMoney .. ' + ' .. bonusXP .. ' XP', 'success')
end)

-- Admin commands for loot management
RSGCore.Commands.Add('spawntreaure', 'Spawn treasure cache', {{name = 'type', help = 'Cache type (gang_stash/outlaw_hideout)'}}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local cacheType = args[1] or 'gang_stash'
    if cacheType ~= 'gang_stash' and cacheType ~= 'outlaw_hideout' then
        TriggerClientEvent('RSGCore:Notify', source, 'Invalid cache type', 'error')
        return
    end
    
    local playerPed = GetPlayerPed(source)
    local coords = GetEntityCoords(playerPed)
    
    CreateTreasureCache(coords, cacheType)
    TriggerClientEvent('RSGCore:Notify', source, 'Treasure cache spawned', 'success')
end)

RSGCore.Commands.Add('clearloot', 'Clear all loot drops', {}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local count = 0
    for dropId, _ in pairs(activeLootDrops) do
        activeLootDrops[dropId] = nil
        count = count + 1
    end
    
    TriggerClientEvent('rsg-outlaws:client:clearAllLoot', -1)
    TriggerClientEvent('RSGCore:Notify', source, 'Cleared ' .. count .. ' loot drops', 'success')
end)

RSGCore.Commands.Add('lootinfo', 'Show loot drop information', {}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local info = "Active Loot Drops:\n"
    local count = 0
    
    for dropId, drop in pairs(activeLootDrops) do
        local status = drop.claimed and "Claimed" or "Available"
        local age = math.floor((GetGameTimer() - drop.created_at) / 1000)
        info = info .. string.format("%s: %s (%s, %ds old)\n", dropId, drop.outlawType, status, age)
        count = count + 1
    end
    
    if count == 0 then
        info = "No active loot drops"
    end
    
    TriggerClientEvent('RSGCore:Notify', source, info, 'primary')
end)

-- Loot statistics tracking
local lootStats = {
    total_drops_created = 0,
    total_drops_claimed = 0,
    total_money_distributed = 0,
    total_items_distributed = 0
}

-- Update stats when loot is created
AddEventHandler('rsg-outlaws:server:lootCreated', function()
    lootStats.total_drops_created = lootStats.total_drops_created + 1
end)

-- Update stats when loot is claimed
AddEventHandler('rsg-outlaws:server:lootClaimed', function(money, itemCount)
    lootStats.total_drops_claimed = lootStats.total_drops_claimed + 1
    lootStats.total_money_distributed = lootStats.total_money_distributed + money
    lootStats.total_items_distributed = lootStats.total_items_distributed + itemCount
end)

-- Exports
exports('GetActiveLootDrops', function()
    return activeLootDrops
end)

exports('CreateLootDrop', function(coords, lootTable, outlawType)
    return CreateLootDrop(coords, lootTable, outlawType)
end)

exports('CreateTreasureCache', function(coords, cacheType)
    return CreateTreasureCache(coords, cacheType)
end)

exports('GetLootStats', function()
    return lootStats
end)

exports('GenerateLoot', function(lootTable)
    return GenerateLoot(lootTable)
end)