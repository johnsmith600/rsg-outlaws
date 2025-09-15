fx_version 'cerulean'
rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'
game 'rdr3'

description 'RSG Advanced Outlaw System'
version '1.0.0'
author 'RSG Framework'

shared_scripts {
    '@rsg-core/shared/locale.lua',
    'locales/en.lua',
    'config.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
    'server/gangs.lua',
    'server/bounties.lua',
    'server/spawning.lua',
    'server/loot.lua'
}

client_scripts {
    'client/main.lua',
    'client/ai.lua',
    'client/combat.lua',
    'client/ui.lua',
    'client/spawning.lua'
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js'
}

dependencies {
    'rsg-core',
    'oxmysql'
}

lua54 'yes'