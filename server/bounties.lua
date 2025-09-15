local RSGCore = exports['rsg-core']:GetCoreObject()

-- Bounty system variables
local activeBounties = {}
local bountyHunters = {}
local witnessReports = {}

-- Initialize bounty system
CreateThread(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `outlaw_bounty_history` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `citizenid` varchar(50) NOT NULL,
            `reason` varchar(255) NOT NULL,
            `amount` int(11) NOT NULL,
            `issued_by` varchar(50) DEFAULT NULL,
            `claimed_by` varchar(50) DEFAULT NULL,
            `status` enum('active','claimed','expired') DEFAULT 'active',
            `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
            `claimed_at` timestamp NULL DEFAULT NULL,
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]])
end)

-- Utility functions
local function GetPlayerBounty(citizenid)
    local result = MySQL.query.await('SELECT bounty FROM outlaw_bounties WHERE citizenid = ?', {citizenid})
    if result[1] then
        return result[1].bounty
    end
    return 0
end

local function SetPlayerBounty(citizenid, amount, reason, issuedBy)
    reason = reason or 'Criminal activity'
    
    -- Update or insert bounty
    MySQL.query('INSERT INTO outlaw_bounties (citizenid, bounty) VALUES (?, ?) ON DUPLICATE KEY UPDATE bounty = ?', 
        {citizenid, amount, amount})
    
    -- Add to bounty history
    MySQL.insert('INSERT INTO outlaw_bounty_history (citizenid, reason, amount, issued_by, status) VALUES (?, ?, ?, ?, ?)',
        {citizenid, reason, amount, issuedBy, 'active'})
    
    -- Update active bounties
    activeBounties[citizenid] = {
        amount = amount,
        reason = reason,
        issued_by = issuedBy,
        issued_at = GetGameTimer(),
        witnesses = 0
    }
    
    -- Notify player
    local Player = RSGCore.Functions.GetPlayerByCitizenId(citizenid)
    if Player then
        TriggerClientEvent('rsg-outlaws:client:bountyIssued', Player.PlayerData.source, amount, reason)
    end
    
    -- Notify all bounty hunters
    TriggerClientEvent('rsg-outlaws:client:newBountyAvailable', -1, citizenid, amount, reason)
end

local function AddToBounty(citizenid, amount, reason)
    local currentBounty = GetPlayerBounty(citizenid)
    local newBounty = math.min(currentBounty + amount, Config.Bounties.max_bounty)
    
    SetPlayerBounty(citizenid, newBounty, reason)
end

local function ClaimBounty(hunterCitizenId, targetCitizenId)
    local bounty = activeBounties[targetCitizenId]
    if not bounty then return false end
    
    local Hunter = RSGCore.Functions.GetPlayerByCitizenId(hunterCitizenId)
    if not Hunter then return false end
    
    -- Give reward to hunter
    Hunter.Functions.AddMoney('cash', bounty.amount)
    
    -- Update database
    MySQL.update('UPDATE outlaw_bounty_history SET claimed_by = ?, status = ?, claimed_at = NOW() WHERE citizenid = ? AND status = ?',
        {hunterCitizenId, 'claimed', targetCitizenId, 'active'})
    
    MySQL.update('UPDATE outlaw_bounties SET bounty = 0 WHERE citizenid = ?', {targetCitizenId})
    
    -- Remove from active bounties
    activeBounties[targetCitizenId] = nil
    
    -- Notify hunter
    TriggerClientEvent('rsg-outlaws:client:bountyClaimed', Hunter.PlayerData.source, bounty.amount)
    
    -- Notify all players
    TriggerClientEvent('rsg-outlaws:client:bountyCollected', -1, targetCitizenId, bounty.amount)
    
    return true
end

-- Witness system
local function AddWitness(coords, crimeType, suspectCitizenId)
    local witnessId = 'witness_' .. math.random(100000, 999999)
    
    witnessReports[witnessId] = {
        coords = coords,
        crime_type = crimeType,
        suspect = suspectCitizenId,
        reported_at = GetGameTimer(),
        investigated = false
    }
    
    -- Increase bounty based on witnesses
    if activeBounties[suspectCitizenId] then
        activeBounties[suspectCitizenId].witnesses = activeBounties[suspectCitizenId].witnesses + 1
        
        -- More witnesses = higher bounty
        local witnessBonus = activeBounties[suspectCitizenId].witnesses * 5
        AddToBounty(suspectCitizenId, witnessBonus, 'Witness reports')
    end
    
    return witnessId
end

local function GetNearbyWitnesses(coords, radius)
    local witnesses = {}
    local players = GetPlayers()
    
    for _, playerId in ipairs(players) do
        local playerPed = GetPlayerPed(playerId)
        local playerCoords = GetEntityCoords(playerPed)
        local distance = #(coords - playerCoords)
        
        if distance <= radius then
            local Player = RSGCore.Functions.GetPlayer(playerId)
            if Player then
                table.insert(witnesses, {
                    citizenid = Player.PlayerData.citizenid,
                    coords = playerCoords,
                    distance = distance
                })
            end
        end
    end
    
    return witnesses
end

-- Bounty decay system
CreateThread(function()
    while true do
        Wait(Config.Bounties.decay_time)
        
        for citizenid, bounty in pairs(activeBounties) do
            local timeSinceIssued = GetGameTimer() - bounty.issued_at
            
            -- Decay bounty over time
            if timeSinceIssued > Config.Bounties.decay_time then
                local decayAmount = math.floor(bounty.amount * 0.1) -- 10% decay
                local newAmount = math.max(0, bounty.amount - decayAmount)
                
                if newAmount <= 0 then
                    -- Remove bounty
                    activeBounties[citizenid] = nil
                    MySQL.update('UPDATE outlaw_bounties SET bounty = 0 WHERE citizenid = ?', {citizenid})
                    MySQL.update('UPDATE outlaw_bounty_history SET status = ? WHERE citizenid = ? AND status = ?',
                        {'expired', citizenid, 'active'})
                    
                    -- Notify player
                    local Player = RSGCore.Functions.GetPlayerByCitizenId(citizenid)
                    if Player then
                        TriggerClientEvent('rsg-outlaws:client:bountyExpired', Player.PlayerData.source)
                    end
                else
                    -- Update bounty
                    bounty.amount = newAmount
                    MySQL.update('UPDATE outlaw_bounties SET bounty = ? WHERE citizenid = ?', {newAmount, citizenid})
                end
            end
        end
    end
end)

-- Law enforcement response system
local function TriggerLawResponse(coords, crimeLevel, suspectCitizenId)
    -- Add witnesses
    local witnesses = GetNearbyWitnesses(coords, Config.Bounties.witness_range)
    
    for _, witness in ipairs(witnesses) do
        if witness.citizenid ~= suspectCitizenId then
            AddWitness(coords, 'outlaw_activity', suspectCitizenId)
        end
    end
    
    -- Calculate bounty increase based on crime level
    local bountyIncrease = 0
    if crimeLevel == 'minor' then
        bountyIncrease = math.random(5, 15)
    elseif crimeLevel == 'major' then
        bountyIncrease = math.random(15, 35)
    elseif crimeLevel == 'severe' then
        bountyIncrease = math.random(35, 75)
    end
    
    if bountyIncrease > 0 then
        AddToBounty(suspectCitizenId, bountyIncrease, 'Criminal activity')
    end
    
    -- Spawn law enforcement after delay
    SetTimeout(Config.Bounties.law_response_time, function()
        TriggerClientEvent('rsg-outlaws:client:lawResponse', -1, coords, crimeLevel)
    end)
end

-- Event handlers
RegisterNetEvent('rsg-outlaws:server:outlawKilledByPlayer', function(outlawType, coords)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    -- Determine crime level based on outlaw type
    local crimeLevel = 'minor'
    if outlawType == 'experienced' then
        crimeLevel = 'minor'
    elseif outlawType == 'veteran' then
        crimeLevel = 'major'
    elseif outlawType == 'legendary' then
        crimeLevel = 'severe'
    end
    
    -- Trigger law response
    TriggerLawResponse(coords, crimeLevel, Player.PlayerData.citizenid)
end)

RegisterNetEvent('rsg-outlaws:server:playerKilledOutlaw', function(outlawId, outlawType)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local playerCoords = GetEntityCoords(GetPlayerPed(src))
    TriggerEvent('rsg-outlaws:server:outlawKilledByPlayer', outlawType, playerCoords)
end)

RegisterNetEvent('rsg-outlaws:server:claimBounty', function(targetCitizenId)
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    local success = ClaimBounty(Player.PlayerData.citizenid, targetCitizenId)
    if not success then
        TriggerClientEvent('RSGCore:Notify', src, 'No active bounty found for this target', 'error')
    end
end)

RegisterNetEvent('rsg-outlaws:server:registerBountyHunter', function()
    local src = source
    local Player = RSGCore.Functions.GetPlayer(src)
    if not Player then return end
    
    bountyHunters[Player.PlayerData.citizenid] = {
        registered_at = GetGameTimer(),
        bounties_claimed = 0,
        total_earned = 0
    }
    
    TriggerClientEvent('RSGCore:Notify', src, 'You are now registered as a bounty hunter', 'success')
    
    -- Send current active bounties
    for citizenid, bounty in pairs(activeBounties) do
        TriggerClientEvent('rsg-outlaws:client:newBountyAvailable', src, citizenid, bounty.amount, bounty.reason)
    end
end)

-- Admin commands
RSGCore.Commands.Add('setbounty', 'Set player bounty', {{name = 'id', help = 'Player ID'}, {name = 'amount', help = 'Bounty amount'}}, true, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local playerId = tonumber(args[1])
    local amount = tonumber(args[2])
    
    if not playerId or not amount then
        TriggerClientEvent('RSGCore:Notify', source, 'Invalid arguments', 'error')
        return
    end
    
    local Player = RSGCore.Functions.GetPlayer(playerId)
    if not Player then
        TriggerClientEvent('RSGCore:Notify', source, 'Player not found', 'error')
        return
    end
    
    SetPlayerBounty(Player.PlayerData.citizenid, amount, 'Admin issued', 'admin')
    TriggerClientEvent('RSGCore:Notify', source, 'Bounty set: $' .. amount, 'success')
end)

RSGCore.Commands.Add('clearbounty', 'Clear player bounty', {{name = 'id', help = 'Player ID'}}, true, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local playerId = tonumber(args[1])
    if not playerId then
        TriggerClientEvent('RSGCore:Notify', source, 'Invalid player ID', 'error')
        return
    end
    
    local Player = RSGCore.Functions.GetPlayer(playerId)
    if not Player then
        TriggerClientEvent('RSGCore:Notify', source, 'Player not found', 'error')
        return
    end
    
    activeBounties[Player.PlayerData.citizenid] = nil
    MySQL.update('UPDATE outlaw_bounties SET bounty = 0 WHERE citizenid = ?', {Player.PlayerData.citizenid})
    
    TriggerClientEvent('RSGCore:Notify', source, 'Bounty cleared', 'success')
    TriggerClientEvent('rsg-outlaws:client:bountyCleared', Player.PlayerData.source)
end)

RSGCore.Commands.Add('bountylist', 'List active bounties', {}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local bountyList = "Active Bounties:\n"
    local count = 0
    
    for citizenid, bounty in pairs(activeBounties) do
        local Player = RSGCore.Functions.GetPlayerByCitizenId(citizenid)
        local name = Player and Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname or 'Unknown'
        bountyList = bountyList .. string.format("%s: $%d (%s)\n", name, bounty.amount, bounty.reason)
        count = count + 1
    end
    
    if count == 0 then
        bountyList = "No active bounties"
    end
    
    TriggerClientEvent('RSGCore:Notify', source, bountyList, 'primary')
end)

-- Exports
exports('GetActiveBounties', function()
    return activeBounties
end)

exports('GetPlayerBounty', function(citizenid)
    return activeBounties[citizenid] and activeBounties[citizenid].amount or 0
end)

exports('SetPlayerBounty', function(citizenid, amount, reason, issuedBy)
    SetPlayerBounty(citizenid, amount, reason, issuedBy)
end)

exports('AddToBounty', function(citizenid, amount, reason)
    AddToBounty(citizenid, amount, reason)
end)

exports('ClaimBounty', function(hunterCitizenId, targetCitizenId)
    return ClaimBounty(hunterCitizenId, targetCitizenId)
end)

exports('IsBountyHunter', function(citizenid)
    return bountyHunters[citizenid] ~= nil
end)