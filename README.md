# RSG Advanced Outlaw System

A comprehensive and advanced NPC outlaw system for RedM servers using the RSG Framework. This system provides dynamic outlaw spawning, intelligent AI behavior, gang warfare, bounty hunting, and much more.

## 🌟 Features

### 🎯 Advanced NPC System
- **Multiple Outlaw Types**: Rookie, Experienced, Veteran, and Legendary outlaws with unique stats
- **Dynamic Spawning**: Intelligent spawn system based on player location and activity
- **Smart AI Behavior**: Advanced AI with patrol routes, combat tactics, and group coordination
- **Realistic Combat**: Enhanced combat system with accuracy modifiers and tactical behavior

### 🏴‍☠️ Gang System
- **4 Unique Gangs**: O'Driscoll Boys, Lemoyne Raiders, Skinner Brothers, and Murfree Brood
- **Territory Control**: Each gang controls specific territories with dynamic strength
- **Gang Warfare**: Automatic gang wars with escalation and consequences
- **Hierarchical Structure**: Gang leaders, lieutenants, and regular members

### 💰 Bounty & Reputation System
- **Dynamic Bounties**: Player bounties increase based on criminal activity
- **Witness System**: NPCs can witness crimes and report to authorities
- **Reputation Levels**: Progress from Unknown to Legendary gunslinger
- **Bounty Hunting**: Players can hunt bounties for rewards

### 🎁 Advanced Loot System
- **Tiered Loot**: Different loot quality based on outlaw type
- **Treasure Caches**: Hidden gang stashes and outlaw hideouts
- **Dynamic Rewards**: Money, items, and special equipment
- **Automatic Cleanup**: Loot drops despawn after time limits

### 🎮 User Interface
- **Modern UI**: Beautiful, responsive interface with multiple tabs
- **Real-time Updates**: Live tracking of outlaws, gangs, and bounties
- **Combat HUD**: Dynamic combat interface with health and stats
- **Notification System**: Advanced notifications for all events

### ⚙️ Admin Features
- **Comprehensive Commands**: Full admin control over the system
- **Debug Mode**: Visual indicators and detailed information
- **Configuration**: Extensive config file for customization
- **Database Integration**: MySQL integration for persistent data

## 📋 Requirements

- **RedM Server** with RSG Framework
- **MySQL/oxmysql** for database functionality
- **RSG-Core** framework

## 🚀 Installation

1. **Download** the resource and place it in your `resources` folder
2. **Add** `ensure rsg-outlaws` to your `server.cfg`
3. **Configure** the `config.lua` file to your preferences
4. **Restart** your server

## 🎮 Usage

### For Players
- **Press F6** to open the Outlaws UI
- **Hunt outlaws** for money and reputation
- **Collect loot** from defeated enemies
- **Track bounties** and claim rewards
- **Avoid witnesses** to prevent bounty increases

### For Admins
- `/spawnoutlaw [type]` - Spawn specific outlaw type
- `/spawngang [gang]` - Spawn gang group
- `/clearoutlaws` - Remove all active outlaws
- `/setbounty [id] [amount]` - Set player bounty
- `/clearbounty [id]` - Clear player bounty
- `/bountylist` - View active bounties
- `/ganginfo [gang]` - View gang information
- `/gangwar [gang1] [gang2]` - Start gang war

## ⚙️ Configuration

The system is highly configurable through `config.lua`:

### Outlaw Types
```lua
Config.OutlawTypes = {
    ['rookie'] = {
        name = 'Rookie Outlaw',
        health = 100,
        accuracy = 0.3,
        damage = 0.8,
        -- ... more settings
    }
}
```

### Gang Territories
```lua
Config.Gangs = {
    ['odriscoll'] = {
        name = "O'Driscoll Boys",
        territory = {
            center = vector3(-1678.0, -335.0, 172.0),
            radius = 500.0
        },
        -- ... more settings
    }
}
```

### Spawn Zones
```lua
Config.SpawnZones = {
    {
        name = 'Heartlands',
        coords = vector3(-240.0, 400.0, 110.0),
        radius = 1000.0,
        gang_preference = {'odriscoll'},
        spawn_chance = 0.4
    }
}
```

## 🎯 AI Behavior States

The AI system includes multiple behavior states:

- **Patrol**: Normal wandering behavior
- **Alert**: Investigating suspicious activity
- **Combat**: Active fighting with tactical decisions
- **Search**: Looking for lost targets
- **Flee**: Retreating when heavily damaged

## 🏆 Reputation System

Players progress through reputation levels:
- **Unknown** (0-99 XP)
- **Troublemaker** (100-299 XP)
- **Outlaw** (300-599 XP)
- **Gunslinger** (600-999 XP)
- **Legendary** (1000+ XP)

## 💎 Loot Tables

Different outlaw types drop different quality loot:
- **Rookie**: Common items and small amounts of money
- **Experienced**: Uncommon items and moderate money
- **Veteran**: Rare items and good money
- **Legendary**: Legendary items and large amounts of money

## 🔧 Database Tables

The system creates the following database tables:
- `outlaw_reputation` - Player reputation data
- `outlaw_bounties` - Current player bounties
- `outlaw_bounty_history` - Historical bounty records

## 🎨 UI Features

- **Overview Tab**: Player stats and recent activity
- **Outlaws Tab**: Active outlaws with filtering options
- **Gangs Tab**: Gang information and territories
- **Bounties Tab**: Available bounties to hunt
- **Loot Tab**: Available loot drops to collect
- **Spawn Tab**: Admin spawning controls

## 🐛 Debug Mode

Enable debug mode in config for:
- Visual spawn zone indicators
- Gang territory boundaries
- Outlaw state information
- Performance metrics

## 📊 Performance

The system is optimized for performance:
- Efficient spawning algorithms
- Smart cleanup systems
- Configurable update intervals
- Distance-based processing

## 🤝 Support

For support, issues, or feature requests, please contact the development team or create an issue in the repository.

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🙏 Credits

- **RSG Framework** for the base framework
- **RedM Community** for inspiration and feedback
- **Contributors** who helped improve the system

---

**Enjoy the most advanced outlaw system for RedM!** 🤠