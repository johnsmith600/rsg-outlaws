local RSGCore = exports['rsg-core']:GetCoreObject()

-- Gang system variables
local activeGangs = {}
local gangTerritories = {}
local gangWars = {}
local gangReputation = {}

-- Initialize gang territories
CreateThread(function()
    for gangName, gangData in pairs(Config.Gangs) do
        gangTerritories[gangName] = {
            name = gangName,
            center = gangData.territory.center,
            radius = gangData.territory.radius,
            controlled = true,
            lastActivity = GetGameTimer(),
            strength = math.random(50, 100)
        }
        
        gangReputation[gangName] = {
            kills = 0,
            territory_control = 100,
            fear_level = math.random(20, 80),
            last_seen = GetGameTimer()
        }
    end
end)

-- Utility functions
local function GetGangInTerritory(coords)
    for gangName, territory in pairs(gangTerritories) do
        local distance = #(coords - territory.center)
        if distance <= territory.radius then
            return gangName, territory
        end
    end
    return nil, nil
end

local function GetNearbyGangs(coords, radius)
    local nearbyGangs = {}
    for gangName, territory in pairs(gangTerritories) do
        local distance = #(coords - territory.center)
        if distance <= radius then
            table.insert(nearbyGangs, {
                name = gangName,
                territory = territory,
                distance = distance
            })
        end
    end
    return nearbyGangs
end

local function UpdateGangStrength(gangName, change)
    if gangTerritories[gangName] then
        gangTerritories[gangName].strength = math.max(0, math.min(100, gangTerritories[gangName].strength + change))
        
        -- Update territory control based on strength
        if gangTerritories[gangName].strength < 20 then
            gangTerritories[gangName].controlled = false
        elseif gangTerritories[gangName].strength > 60 then
            gangTerritories[gangName].controlled = true
        end
    end
end

local function UpdateGangReputation(gangName, type, amount)
    if not gangReputation[gangName] then return end
    
    if type == 'kills' then
        gangReputation[gangName].kills = gangReputation[gangName].kills + amount
        gangReputation[gangName].fear_level = math.min(100, gangReputation[gangName].fear_level + (amount * 2))
    elseif type == 'territory_lost' then
        gangReputation[gangName].territory_control = math.max(0, gangReputation[gangName].territory_control - amount)
        gangReputation[gangName].fear_level = math.max(0, gangReputation[gangName].fear_level - (amount * 0.5))
    elseif type == 'territory_gained' then
        gangReputation[gangName].territory_control = math.min(100, gangReputation[gangName].territory_control + amount)
        gangReputation[gangName].fear_level = math.min(100, gangReputation[gangName].fear_level + (amount * 0.3))
    end
    
    gangReputation[gangName].last_seen = GetGameTimer()
end

-- Gang warfare system
local function InitiateGangWar(gang1, gang2, reason)
    local warId = gang1 .. '_vs_' .. gang2 .. '_' .. GetGameTimer()
    
    gangWars[warId] = {
        gang1 = gang1,
        gang2 = gang2,
        reason = reason,
        start_time = GetGameTimer(),
        gang1_kills = 0,
        gang2_kills = 0,
        active = true,
        escalation_level = 1
    }
    
    -- Notify all players about the gang war
    TriggerClientEvent('rsg-outlaws:client:gangWarStarted', -1, gang1, gang2, reason)
    
    return warId
end

local function EndGangWar(warId, winner)
    local war = gangWars[warId]
    if not war then return end
    
    war.active = false
    war.end_time = GetGameTimer()
    war.winner = winner
    
    -- Update gang reputations
    if winner == war.gang1 then
        UpdateGangReputation(war.gang1, 'territory_gained', 20)
        UpdateGangReputation(war.gang2, 'territory_lost', 20)
        UpdateGangStrength(war.gang1, 15)
        UpdateGangStrength(war.gang2, -15)
    elseif winner == war.gang2 then
        UpdateGangReputation(war.gang2, 'territory_gained', 20)
        UpdateGangReputation(war.gang1, 'territory_lost', 20)
        UpdateGangStrength(war.gang2, 15)
        UpdateGangStrength(war.gang1, -15)
    end
    
    TriggerClientEvent('rsg-outlaws:client:gangWarEnded', -1, war.gang1, war.gang2, winner)
end

-- Gang hierarchy system
local function CreateGangHierarchy(gangName, memberCount)
    local gang = Config.Gangs[gangName]
    if not gang then return nil end
    
    local hierarchy = {
        leader = nil,
        lieutenants = {},
        members = {},
        total_members = memberCount
    }
    
    -- Always have a leader
    hierarchy.leader = {
        type = 'legendary',
        role = 'leader',
        authority = 100,
        loyalty = 95
    }
    
    -- Add lieutenants (1 per 4-5 members)
    local lieutenantCount = math.floor(memberCount / 4)
    for i = 1, lieutenantCount do
        table.insert(hierarchy.lieutenants, {
            type = 'veteran',
            role = 'lieutenant',
            authority = 75,
            loyalty = math.random(70, 90)
        })
    end
    
    -- Add regular members
    local regularMembers = memberCount - 1 - lieutenantCount
    for i = 1, regularMembers do
        local memberType = 'rookie'
        if math.random() < 0.4 then
            memberType = 'experienced'
        elseif math.random() < 0.1 then
            memberType = 'veteran'
        end
        
        table.insert(hierarchy.members, {
            type = memberType,
            role = 'member',
            authority = math.random(10, 30),
            loyalty = math.random(40, 80)
        })
    end
    
    return hierarchy
end

-- Gang activity simulation
CreateThread(function()
    while true do
        Wait(60000) -- Check every minute
        
        for gangName, territory in pairs(gangTerritories) do
            -- Simulate gang activity
            if territory.controlled then
                -- Gang gains strength over time in their territory
                UpdateGangStrength(gangName, math.random(1, 3))
                
                -- Random events
                local eventChance = math.random()
                
                if eventChance < 0.05 then
                    -- Gang raid on another territory
                    local nearbyGangs = GetNearbyGangs(territory.center, territory.radius * 2)
                    if #nearbyGangs > 1 then
                        local targetGang = nearbyGangs[math.random(2, #nearbyGangs)]
                        if not gangWars[gangName .. '_vs_' .. targetGang.name] and 
                           not gangWars[targetGang.name .. '_vs_' .. gangName] then
                            InitiateGangWar(gangName, targetGang.name, 'territory_dispute')
                        end
                    end
                elseif eventChance < 0.1 then
                    -- Internal gang conflict
                    UpdateGangStrength(gangName, -math.random(5, 10))
                elseif eventChance < 0.15 then
                    -- Successful heist/robbery
                    UpdateGangReputation(gangName, 'kills', math.random(1, 3))
                end
            else
                -- Gang loses strength when not in control
                UpdateGangStrength(gangName, -math.random(1, 2))
            end
        end
        
        -- Update active gang wars
        for warId, war in pairs(gangWars) do
            if war.active then
                local duration = GetGameTimer() - war.start_time
                
                -- Auto-resolve wars after 30 minutes
                if duration > 1800000 then
                    local winner = nil
                    if war.gang1_kills > war.gang2_kills then
                        winner = war.gang1
                    elseif war.gang2_kills > war.gang1_kills then
                        winner = war.gang2
                    end
                    EndGangWar(warId, winner)
                end
            end
        end
    end
end)

-- Event handlers
RegisterNetEvent('rsg-outlaws:server:gangMemberKilled', function(gangName, killerCitizenId, victimType)
    local Player = RSGCore.Functions.GetPlayerByCitizenId(killerCitizenId)
    if not Player then return end
    
    -- Update gang strength
    UpdateGangStrength(gangName, -5)
    
    -- Check for gang wars
    for warId, war in pairs(gangWars) do
        if war.active and (war.gang1 == gangName or war.gang2 == gangName) then
            if war.gang1 == gangName then
                war.gang2_kills = war.gang2_kills + 1
            else
                war.gang1_kills = war.gang1_kills + 1
            end
            
            -- Check for war escalation
            local totalKills = war.gang1_kills + war.gang2_kills
            if totalKills > 0 and totalKills % 5 == 0 then
                war.escalation_level = war.escalation_level + 1
                TriggerClientEvent('rsg-outlaws:client:gangWarEscalated', -1, war.gang1, war.gang2, war.escalation_level)
            end
        end
    end
    
    -- Bonus rewards for gang leader kills
    if victimType == 'legendary' then
        local bonusReward = math.random(50, 100)
        Player.Functions.AddMoney('cash', bonusReward)
        TriggerClientEvent('RSGCore:Notify', Player.PlayerData.source, 
            'Gang leader eliminated! Bonus: $' .. bonusReward, 'success')
    end
end)

RegisterNetEvent('rsg-outlaws:server:gangEliminated', function(gangName, killerCitizenId)
    local Player = RSGCore.Functions.GetPlayerByCitizenId(killerCitizenId)
    if not Player then return end
    
    -- Major impact on gang strength and reputation
    UpdateGangStrength(gangName, -25)
    UpdateGangReputation(gangName, 'territory_lost', 30)
    
    -- Big bonus for eliminating entire gang
    local bonusReward = math.random(100, 200)
    local bonusXP = math.random(75, 150)
    
    Player.Functions.AddMoney('cash', bonusReward)
    TriggerEvent('rsg-outlaws:server:addReputation', Player.PlayerData.citizenid, bonusXP)
    
    TriggerClientEvent('RSGCore:Notify', Player.PlayerData.source, 
        'Gang eliminated! Bonus: $' .. bonusReward .. ' + ' .. bonusXP .. ' XP', 'success')
end)

-- Admin commands for gang management
RSGCore.Commands.Add('ganginfo', 'Get gang information', {{name = 'gang', help = 'Gang name (optional)'}}, false, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local gangName = args[1]
    
    if gangName then
        if Config.Gangs[gangName] then
            local territory = gangTerritories[gangName]
            local reputation = gangReputation[gangName]
            
            local info = string.format(
                "Gang: %s\nStrength: %d\nControlled: %s\nKills: %d\nFear Level: %d\nTerritory Control: %d",
                gangName,
                territory.strength,
                territory.controlled and "Yes" or "No",
                reputation.kills,
                reputation.fear_level,
                reputation.territory_control
            )
            
            TriggerClientEvent('RSGCore:Notify', source, info, 'primary')
        else
            TriggerClientEvent('RSGCore:Notify', source, 'Gang not found', 'error')
        end
    else
        -- Show all gangs
        local info = "Active Gangs:\n"
        for name, territory in pairs(gangTerritories) do
            info = info .. string.format("%s (Strength: %d)\n", name, territory.strength)
        end
        TriggerClientEvent('RSGCore:Notify', source, info, 'primary')
    end
end)

RSGCore.Commands.Add('gangwar', 'Start a gang war', {{name = 'gang1', help = 'First gang'}, {name = 'gang2', help = 'Second gang'}}, true, function(source, args)
    if not RSGCore.Functions.HasPermission(source, 'admin') then
        TriggerClientEvent('RSGCore:Notify', source, Lang:t('error.no_permission'), 'error')
        return
    end
    
    local gang1 = args[1]
    local gang2 = args[2]
    
    if not Config.Gangs[gang1] or not Config.Gangs[gang2] then
        TriggerClientEvent('RSGCore:Notify', source, 'Invalid gang names', 'error')
        return
    end
    
    if gang1 == gang2 then
        TriggerClientEvent('RSGCore:Notify', source, 'Cannot start war between same gang', 'error')
        return
    end
    
    local warId = InitiateGangWar(gang1, gang2, 'admin_initiated')
    TriggerClientEvent('RSGCore:Notify', source, 'Gang war started: ' .. gang1 .. ' vs ' .. gang2, 'success')
end)

-- Exports
exports('GetGangTerritories', function()
    return gangTerritories
end)

exports('GetGangReputation', function(gangName)
    return gangReputation[gangName]
end)

exports('GetActiveGangWars', function()
    return gangWars
end)

exports('GetGangInTerritory', function(coords)
    return GetGangInTerritory(coords)
end)

exports('CreateGangHierarchy', function(gangName, memberCount)
    return CreateGangHierarchy(gangName, memberCount)
end)