# RSG Outlaws - File Structure

```
rsg-outlaws/
├── fxmanifest.lua          # Resource manifest and dependencies
├── config.lua              # Main configuration file
├── VERSION                 # Version information
├── README.md               # Comprehensive documentation
├── STRUCTURE.md            # This file structure overview
├── LICENSE                 # MIT License
│
├── locales/
│   └── en.lua              # English language translations
│
├── server/
│   ├── main.lua            # Core server functionality and database
│   ├── spawning.lua        # Advanced spawning system
│   ├── gangs.lua           # Gang system and warfare
│   ├── bounties.lua        # Bounty and reputation system
│   └── loot.lua            # Loot generation and management
│
├── client/
│   ├── main.lua            # Core client functionality
│   ├── ai.lua              # Advanced AI behavior system
│   ├── combat.lua          # Combat enhancements and tracking
│   ├── spawning.lua        # Client-side spawn management
│   └── ui.lua              # User interface management
│
└── html/
    ├── index.html          # Main UI structure
    ├── style.css           # UI styling and animations
    └── script.js           # UI functionality and interactions
```

## File Descriptions

### Core Files
- **fxmanifest.lua**: Defines resource metadata, dependencies, and file loading order
- **config.lua**: Comprehensive configuration with all system settings
- **VERSION**: Current version number for tracking updates

### Server-Side Components
- **server/main.lua**: Core server logic, database management, player data handling
- **server/spawning.lua**: Intelligent spawning algorithms and cleanup systems
- **server/gangs.lua**: Gang territories, warfare, hierarchies, and reputation
- **server/bounties.lua**: Bounty system, witness reports, law enforcement
- **server/loot.lua**: Loot generation, treasure caches, reward distribution

### Client-Side Components
- **client/main.lua**: Core client functionality, outlaw tracking, notifications
- **client/ai.lua**: Advanced AI behavior states and tactical combat
- **client/combat.lua**: Combat enhancements, accuracy tracking, dueling
- **client/spawning.lua**: Client spawn management and zone visualization
- **client/ui.lua**: UI management, notifications, and user interactions

### User Interface
- **html/index.html**: Complete UI structure with tabs and components
- **html/style.css**: Western-themed styling with animations and effects
- **html/script.js**: Interactive functionality and NUI communication

### Localization
- **locales/en.lua**: English language strings for all system messages

## Key Features by File

### Configuration (config.lua)
- 4 Outlaw types with unique stats
- 4 Gang factions with territories
- 5 Spawn zones across the map
- 4 Loot quality tiers
- AI behavior parameters
- Bounty and reputation settings

### Database Integration
- Player reputation tracking
- Bounty history and management
- Persistent data storage
- Automatic table creation

### Advanced AI System
- 5 Behavior states (Patrol, Alert, Combat, Search, Flee)
- Dynamic accuracy modifiers
- Group coordination and backup calls
- Tactical combat decisions

### Gang Warfare
- Territory control mechanics
- Dynamic gang wars
- Reputation and strength systems
- Hierarchical gang structures

### User Interface
- 6 Main tabs (Overview, Outlaws, Gangs, Bounties, Loot, Spawn)
- Real-time data updates
- Combat HUD overlay
- Advanced notification system

### Admin Features
- 8 Admin commands for full control
- Debug mode with visual indicators
- Performance monitoring
- System statistics

## Total Lines of Code: ~3,500+
## Total Files: 16 core files
## Supported Languages: English (expandable)
## Database Tables: 3 auto-created tables