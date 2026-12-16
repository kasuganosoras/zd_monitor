fx_version 'adamant'
game 'gta5'

author 'ZDAdmin'
description 'ZDAdmin Built-in System Monitor & Quick Admin Menu'
version '1.0.49'

ui_page 'nui/index.html'

files {
    'nui/index.html',
    'nui/style.css',
    'nui/app.js'
}

server_scripts {
    -- 常驻内核：面板互通、心跳、动作轮询
    'server/boot.lua',
    -- 适配模块（按此顺序加载；新增模块需要在这里登记，然后 refresh + restart zd_monitor）
    'server/modules/framework.lua',
    'server/modules/tx_compat.lua',
    'server/modules/tx_logs.lua',
    'server/modules/server_logs.lua',
    'server/modules/chat.lua',
    'server/modules/menu.lua',
    'server/modules/actions.lua',
    'server/modules/webauth.lua',
    'server/modules/tickets.lua'
}

client_scripts {
    'client/cl_noclip.lua',
    'client/cl_logger.lua',
    'client/cl_main.lua',
    'client/cl_tickets.lua'
}
