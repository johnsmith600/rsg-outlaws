Config = {}

-- General Settings
Config.Debug = false
Config.MaxOutlaws = 50 -- Maximum outlaws that can be spawned at once
Config.SpawnDistance = 500.0 -- Distance from players to spawn outlaws
Config.DespawnDistance = 800.0 -- Distance to despawn outlaws
Config.UpdateInterval = 5000 -- Update interval in milliseconds

-- Outlaw Types and Difficulty
Config.OutlawTypes = {
    ['rookie'] = {
        name = 'Rookie Outlaw',
        health = 100,
        accuracy = 0.3,
        damage = 0.8,
        armor = 0,
        weapons = {'WEAPON_CATTLEMAN_REVOLVER', 'WEAPON_CARBINE_REPEATER'},
        models = {'A_M_M_UNIRANCHERS_01', 'A_M_M_UNIEXOTICDANCER_01'},
        bounty = {min = 5, max = 15},
        xp = 10
    },
    ['experienced'] = {
        name = 'Experienced Outlaw',
        health = 150,
        accuracy = 0.5,
        damage = 1.0,
        armor = 25,
        weapons = {'WEAPON_SCHOFIELD_REVOLVER', 'WEAPON_LANCASTER_REPEATER', 'WEAPON_PUMP_ACTION_SHOTGUN'},
        models = {'A_M_M_UNIGUNSLINGER_01', 'A_M_M_UNIBANDITO_01'},
        bounty = {min = 15, max = 35},
        xp = 25
    },
    ['veteran'] = {
        name = 'Veteran Outlaw',
        health = 200,
        accuracy = 0.7,
        damage = 1.2,
        armor = 50,
        weapons = {'WEAPON_MAUSER_PISTOL', 'WEAPON_BOLT_ACTION_RIFLE', 'WEAPON_SEMI_AUTO_SHOTGUN'},
        models = {'A_M_M_UNIMOUNTAINMAN_01', 'A_M_M_UNIRANCHERS_01'},
        bounty = {min = 35, max = 60},
        xp = 50
    },
    ['legendary'] = {
        name = 'Legendary Outlaw',
        health = 300,
        accuracy = 0.9,
        damage = 1.5,
        armor = 75,
        weapons = {'WEAPON_VOLCANIC_PISTOL', 'WEAPON_CARCANO_RIFLE', 'WEAPON_SEMI_AUTO_SHOTGUN'},
        models = {'A_M_M_UNIGUNSLINGER_01'},
        bounty = {min = 75, max = 150},
        xp = 100
    }
}

-- Gang System
Config.Gangs = {
    ['odriscoll'] = {
        name = "O'Driscoll Boys",
        territory = {
            center = vector3(-1678.0, -335.0, 172.0),
            radius = 500.0
        },
        reputation = 'hostile',
        leader_model = 'A_M_M_UNIGUNSLINGER_01',
        member_models = {'A_M_M_UNIBANDITO_01', 'A_M_M_UNIRANCHERS_01'},
        weapons = {'WEAPON_CATTLEMAN_REVOLVER', 'WEAPON_CARBINE_REPEATER'},
        spawn_chance = 0.3,
        min_members = 3,
        max_members = 8
    },
    ['lemoyne'] = {
        name = 'Lemoyne Raiders',
        territory = {
            center = vector3(2542.0, -1304.0, 48.0),
            radius = 600.0
        },
        reputation = 'aggressive',
        leader_model = 'A_M_M_UNIGUNSLINGER_01',
        member_models = {'A_M_M_UNIBANDITO_01', 'A_M_M_UNIEXOTICDANCER_01'},
        weapons = {'WEAPON_SCHOFIELD_REVOLVER', 'WEAPON_LANCASTER_REPEATER'},
        spawn_chance = 0.25,
        min_members = 4,
        max_members = 10
    },
    ['skinner'] = {
        name = 'Skinner Brothers',
        territory = {
            center = vector3(-1456.0, 1510.0, 240.0),
            radius = 400.0
        },
        reputation = 'savage',
        leader_model = 'A_M_M_UNIMOUNTAINMAN_01',
        member_models = {'A_M_M_UNIMOUNTAINMAN_01', 'A_M_M_UNIRANCHERS_01'},
        weapons = {'WEAPON_MACHETE', 'WEAPON_TOMAHAWK', 'WEAPON_PUMP_ACTION_SHOTGUN'},
        spawn_chance = 0.2,
        min_members = 2,
        max_members = 6
    },
    ['murfree'] = {
        name = 'Murfree Brood',
        territory = {
            center = vector3(2271.0, 1300.0, 95.0),
            radius = 350.0
        },
        reputation = 'cannibalistic',
        leader_model = 'A_M_M_UNIMOUNTAINMAN_01',
        member_models = {'A_M_M_UNIMOUNTAINMAN_01'},
        weapons = {'WEAPON_MACHETE', 'WEAPON_HATCHET', 'WEAPON_SAWED_OFF_SHOTGUN'},
        spawn_chance = 0.15,
        min_members = 3,
        max_members = 7
    }
}

-- Spawn Locations
Config.SpawnZones = {
    {
        name = 'Heartlands',
        coords = vector3(-240.0, 400.0, 110.0),
        radius = 1000.0,
        gang_preference = {'odriscoll'},
        spawn_chance = 0.4
    },
    {
        name = 'Lemoyne',
        coords = vector3(2200.0, -1200.0, 45.0),
        radius = 800.0,
        gang_preference = {'lemoyne'},
        spawn_chance = 0.35
    },
    {
        name = 'Tall Trees',
        coords = vector3(-1400.0, 1400.0, 200.0),
        radius = 600.0,
        gang_preference = {'skinner'},
        spawn_chance = 0.3
    },
    {
        name = 'Roanoke Ridge',
        coords = vector3(2300.0, 1200.0, 90.0),
        radius = 500.0,
        gang_preference = {'murfree'},
        spawn_chance = 0.25
    },
    {
        name = 'New Austin',
        coords = vector3(-3500.0, -2800.0, 8.0),
        radius = 1200.0,
        gang_preference = {'odriscoll', 'lemoyne'},
        spawn_chance = 0.2
    }
}

-- Loot System
Config.LootTables = {
    ['common'] = {
        money = {min = 1, max = 5},
        items = {
            {item = 'bread', chance = 0.3, amount = {1, 2}},
            {item = 'water', chance = 0.2, amount = {1, 1}},
            {item = 'cigarette', chance = 0.15, amount = {1, 3}}
        }
    },
    ['uncommon'] = {
        money = {min = 5, max = 15},
        items = {
            {item = 'bread', chance = 0.4, amount = {1, 3}},
            {item = 'water', chance = 0.3, amount = {1, 2}},
            {item = 'cigarette', chance = 0.25, amount = {2, 5}},
            {item = 'consumable_herb_oregano', chance = 0.2, amount = {1, 2}}
        }
    },
    ['rare'] = {
        money = {min = 15, max = 35},
        items = {
            {item = 'bread', chance = 0.5, amount = {2, 4}},
            {item = 'water', chance = 0.4, amount = {1, 3}},
            {item = 'cigarette', chance = 0.35, amount = {3, 7}},
            {item = 'consumable_herb_oregano', chance = 0.3, amount = {1, 3}},
            {item = 'consumable_medicine', chance = 0.15, amount = {1, 1}}
        }
    },
    ['legendary'] = {
        money = {min = 35, max = 75},
        items = {
            {item = 'bread', chance = 0.6, amount = {3, 6}},
            {item = 'water', chance = 0.5, amount = {2, 4}},
            {item = 'cigarette', chance = 0.45, amount = {5, 10}},
            {item = 'consumable_herb_oregano', chance = 0.4, amount = {2, 4}},
            {item = 'consumable_medicine', chance = 0.25, amount = {1, 2}},
            {item = 'consumable_potent_medicine', chance = 0.1, amount = {1, 1}}
        }
    }
}

-- AI Behavior Settings
Config.AI = {
    combat_range = 50.0,
    patrol_radius = 100.0,
    alert_radius = 75.0,
    flee_health_threshold = 0.2,
    group_formation_distance = 5.0,
    reaction_time = {min = 500, max = 2000}, -- milliseconds
    accuracy_modifiers = {
        moving = 0.7,
        cover = 1.2,
        injured = 0.8,
        night = 0.9
    }
}

-- Bounty System
Config.Bounties = {
    enabled = true,
    decay_time = 300000, -- 5 minutes in milliseconds
    max_bounty = 500,
    kill_multiplier = 1.5,
    witness_range = 100.0,
    law_response_time = 30000 -- 30 seconds
}

-- Reputation System
Config.Reputation = {
    levels = {
        {name = 'Unknown', min = 0, max = 99},
        {name = 'Troublemaker', min = 100, max = 299},
        {name = 'Outlaw', min = 300, max = 599},
        {name = 'Gunslinger', min = 600, max = 999},
        {name = 'Legendary', min = 1000, max = 9999}
    },
    kill_xp = 10,
    gang_leader_xp = 50,
    legendary_kill_xp = 100
}

-- Localization
Config.Locale = 'en'