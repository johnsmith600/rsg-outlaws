local Translations = {
    error = {
        no_permission = 'You do not have permission to use this command',
        invalid_args = 'Invalid arguments provided',
        outlaw_not_found = 'Outlaw not found',
        gang_not_found = 'Gang not found'
    },
    success = {
        outlaw_spawned = 'Outlaw spawned successfully',
        outlaw_killed = 'You killed %{name} and earned $%{bounty}',
        gang_eliminated = 'Gang eliminated! Bonus XP: %{xp}',
        bounty_collected = 'Bounty collected: $%{amount}'
    },
    info = {
        outlaw_spotted = 'Outlaw spotted: %{name}',
        gang_nearby = '%{gang} gang spotted nearby',
        bounty_increased = 'Your bounty has increased to $%{amount}',
        reputation_gained = 'Reputation gained: %{xp} XP',
        level_up = 'Reputation level up! You are now %{level}',
        outlaw_fleeing = 'The outlaw is fleeing!',
        backup_called = 'The outlaw has called for backup!'
    },
    ui = {
        bounty_title = 'Current Bounty',
        reputation_title = 'Reputation',
        gang_info = 'Gang Information',
        close = 'Close',
        track = 'Track',
        eliminate = 'Eliminate'
    },
    commands = {
        spawn_outlaw = 'Spawn an outlaw',
        spawn_gang = 'Spawn a gang',
        clear_outlaws = 'Clear all outlaws',
        set_bounty = 'Set player bounty',
        get_reputation = 'Get player reputation'
    }
}

Lang = Locale:new({
    phrases = Translations,
    warnOnMissing = true
})