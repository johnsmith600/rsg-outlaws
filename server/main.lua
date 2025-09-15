local RSGCore = exports['rsg-core']:GetCoreObject()

-- Global variables
local outlaws = {}
local gangs = {}
local playerBounties = {}
local playerReputation = {}

-- Initialize database tables
CreateThread(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `outlaw_reputation` (
            `citizenid` varchar(50) NOT NULL,
            `reputation` int(11) NOT NULL DEFAULT 0,
            `level` varchar(50) NOT NULL DEFAULT 'Unknown',
            PRIMARY KEY (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]])
    
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `outlaw_bounties` (
            `citizenid` varchar(50) NOT NULL,
            `bounty` int(11) NOT NULL DEFAULT 0,
            `last_updated` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]])
end)

-- Utility functions
local function GetPlayerByCitizenId(citizenid)
    return RSGCore.Functions.GetPlayerByCitizenId(citizenid)
end

local function GetRandomOutlawType()
    local types = {}
    for type, _ in pairs(Config.OutlawTypes) do
        table.insert(types, type)
    end
    return types[math.random(#types)]
end

local function GetRandomGang()
    local gangNames = {}
    for name, _ in pairs(Config.Gangs) do
        table.insert(gangNames, name)
    end
    return gangNames[math.random(#gangNames)]
end

local function GenerateOutlawId()
    return 'outlaw_' .. math.random(100000, 999999)
end

-- Player data management
local function LoadPlayerReputation(citizenid)
    MySQL.query('SELECT * FROM outlaw_reputation WHERE citizenid = ?', {citizenid}, function(result)
        if result[1] then
            playerReputation[citizenid] = {
                reputation = result[1].reputation,
                level = result[1].level
            }
        else
            playerReputation[citizenid] = {
                reputation = 0,
                level = 'Unknown'
            }
            MySQL.insert('INSERT INTO outlaw_reputation (citizenid, reputation, level) VALUES (?, ?, ?)', 
                {citizenid, 0, 'Unknown'})
        end
    end)
end

local function LoadPlayerBounty(citizenid)
    MySQL.query('SELECT * FROM outlaw_bounties WHERE citizenid = ?', {citizenid}, function(result)
        if result[1] then
            playerBounties[citizenid] = result[1].bounty
        else
            playerBounties[citizenid] = 0
            MySQL.insert('INSERT INTO outlaw_bounties (citizenid, bounty) VALUES (?, ?)', {citizenid, 0})
        end
    end)
end

local function SavePlayerReputation(citizenid)
    if playerReputation[citizenid] then
        MySQL.update('UPDATE outlaw_reputation SET reputation = ?, level = ? WHERE citizenid = ?', 
            {playerReputation[citizenid].reputation, playerReputation[citizenid].level, citizenid})
    end
end

local function SavePlayerBounty(citizenid)
    if playerBounties[citizenid] then
        MySQL.update('UPDATE outlaw_bounties SET bounty = ? WHERE citizenid = ?', 
            {playerBounties[citizenid], citizenid})
    end
end

-- Reputation system
local function UpdatePlayerReputation(citizenid, xp)
    if not playerReputation[citizenid] then
        LoadPlayerReputation(citizenid)
        Wait(100)
    end
    
    playerReputation[citizenid].reputation = playerReputation[citizenid].reputation + xp
    
    -- Check for level up
    local newLevel = nil
    for _, level in ipairs(Config.Reputation.levels) do
        if playerReputation[citizenid].reputation >= level.min and playerReputation[citizenid].reputation <= level.max then
            if playerReputation[citizenid].level ~= level.name then
                newLevel = level.name
                playerReputation[citizenid].level = level.name
            end
            break
        end
    end
    
    SavePlayerReputation(citizenid)
    
    local Player = GetPlayerByCitizenId(citizenid)
    if Player then
        TriggerClientEvent('rsg-outlaws:client:reputationGained', Player.PlayerData.source, xp)
        if newLevel then
            TriggerClientEvent('rsg-outlaws:client:levelUp', Player.PlayerData.source, newLevel)
        end
    end
end

-- Bounty system
local function UpdatePlayerBounty(citizenid, amount)
    if not playerBounties[citizenid] then
        LoadPlayerBounty(citizenid)
        Wait(100)
    end
    
    playerBounties[citizenid] = math.min(playerBounties[citizenid] + amount, Config.Bounties.max_bounty)
    SavePlayerBounty(citizenid)
    
    local Player = GetPlayerByCitizenId(citizenid)
    if Player then
        TriggerClientEvent('rsg-outlaws:client:bountyUpdated', Player.PlayerData.source, playerBounties[citizenid])
    end
end

-- Event handlers
RegisterNetEvent('RSGCore:Server:PlayerLoaded', function(Player)
    LoadPlayerReputation(Player.PlayerData.citizenid)
    LoadPlayerBounty(Player.PlayerData.citizenid)
end)

RegisterNetEvent('RSGCore:Server:OnPlayerUnload', function(src)
    local Player = RSGCore.Functions.GetPlayer(src)
    if Player then
        SavePlayerReputation(Player.PlayerData.citizenid)
        SavePlayerBounty(Player.PlayerData.citizenid)
    end
end)

RegisterNetEvent('rsg-outlaws:server:outlawKilled', function(outlawId, outlawType)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local outlaw = outlaws[outlawId]
    if not outlaw then return end
    
    local outlawConfig = Config.OutlawTypes[outlawType]
    if not outlawConfig then return end
    
    -- Calculate rewards
    local bountyReward = math.random(outlawConfig.bounty.min, outlawConfig.bounty.max)
    local xpReward = outlawConfig.xp
    
    -- Give money reward
    Player.Functions.AddMoney('cash', bountyReward)
    
    -- Update reputation
    UpdatePlayerReputation(Player.PlayerData.citizenid, xpReward)
    
    -- Notify player
    TriggerClientEvent('rsg-outlaws:client:outlawKilled', src, outlawConfig.name, bountyReward)
    
    -- Remove outlaw from tracking
    outlaws[outlawId] = nil
    
    -- Trigger loot drop
    TriggerEvent('rsg-outlaws:server:generateLoot', src, outlawType, outlaw.coords)
end)

RegisterNetEvent('rsg-outlaws:server:gangEliminated', function(gangName, memberCount)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local bonusXP = memberCount * 25
    UpdatePlayerReputation(Player.PlayerData.citizenid, bonusXP)
    
    TriggerClientEvent('rsg-outlaws:client:gangEliminated', src, bonusXP)
end)

-- Admin commands
RSGCore.Commands.Add('spawnoutlaw', Lang:t('commands.spawn_outlaw'), {{name = 'type', help = 'Outlaw type (rookie/experienced/veteran/legendary)'}}, false, function(source, args)
    local Player = RSGCore.Functions.GetPlayer(source)
    if not Player then return end
    
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local outlawType = args[1] or GetRandomOutlawType()
    if not Config.OutlawTypes[outlawType] then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.invalid_args'), 'error')
        return
    end
    
    TriggerClientEvent('rsg-outlaws:client:spawnOutlaw', source, outlawType)
    TriggerClientEvent('RSGCore:Notify', source, Lang:t('success.outlaw_spawned'), 'success')
end)

RSGCore.Commands.Add('spawngang', Lang:t('commands.spawn_gang'), {{name = 'gang', help = 'Gang name'}}, false, function(source, args)
    local Player = RSGCore.Functions.GetPlayer(source)
    if not Player then return end
    
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local gangName = args[1] or GetRandomGang()
    if not Config.Gangs[gangName] then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.gang_not_found'), 'error')
        return
    end
    
    TriggerClientEvent('rsg-outlaws:client:spawnGang', source, gangName)
    TriggerClientEvent('RSGCore:Notify', source, Lang:t('success.outlaw_spawned'), 'success')
end)

RSGCore.Commands.Add('clearoutlaws', Lang:t('commands.clear_outlaws'), {}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    TriggerClientEvent('rsg-outlaws:client:clearAllOutlaws', -1)
    outlaws = {}
    gangs = {}
    TriggerClientEvent('RSGCore:Notify', source, 'All outlaws cleared', 'success')
end)

-- Exports
exports('GetPlayerReputation', function(citizenid)
    return playerReputation[citizenid] or {reputation = 0, level = 'Unknown'}
end)

exports('GetPlayerBounty', function(citizenid)
    return playerBounties[citizenid] or 0
end)

exports('AddReputation', function(citizenid, xp)
    UpdatePlayerReputation(citizenid, xp)
end)

exports('AddBounty', function(citizenid, amount)
    UpdatePlayerBounty(citizenid, amount)
end)