if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 服务器活动日志采集（server_logs）
    复刻 txAdmin Server Log：玩家连接、断开、击杀/死亡、聊天、爆炸、指令/菜单及自定义日志。
]]

local pendingServerLogs = {}

local explosionTypes = {
    'GRENADE', 'GRENADELAUNCHER', 'STICKYBOMB', 'MOLOTOV', 'ROCKET', 'TANKSHELL', 'HI_OCTANE',
    'CAR', 'PLANE', 'PETROL_PUMP', 'BIKE', 'DIR_STEAM', 'DIR_FLAME', 'DIR_WATER_HYDRANT',
    'DIR_GAS_CANISTER', 'BOAT', 'SHIP_DESTROY', 'TRUCK', 'BULLET', 'SMOKEGRENADELAUNCHER',
    'SMOKEGRENADE', 'BZGAS', 'FLARE', 'GAS_CANISTER', 'EXTINGUISHER', 'PROGRAMMABLEAR',
    'TRAIN', 'BARREL', 'PROPANE', 'BLIMP', 'DIR_FLAME_EXPLODE', 'TANKER', 'PLANE_ROCKET',
    'VEHICLE_BULLET', 'GAS_TANK', 'BIRD_CRAP', 'RAILGUN', 'BLIMP2', 'FIREWORK', 'SNOWBALL',
    'PROXMINE', 'VALKYRIE_CANNON', 'AIR_DEFENCE', 'PIPEBOMB', 'VEHICLEMINE', 'EXPLOSIVEAMMO',
    'APCSHELL', 'BOMB_CLUSTER', 'BOMB_GAS', 'BOMB_INCENDIARY', 'BOMB_STANDARD', 'TORPEDO',
    'TORPEDO_UNDERWATER', 'BOMBUSHKA_CANNON', 'BOMB_CLUSTER_SECONDARY', 'HUNTER_BARRAGE',
    'HUNTER_CANNON', 'ROGUE_CANNON', 'MINE_UNDERWATER', 'ORBITAL_CANNON', 'BOMB_STANDARD_WIDE',
    'EXPLOSIVEAMMO_SHOTGUN', 'OPPRESSOR2_CANNON', 'MORTAR_KINETIC', 'VEHICLEMINE_KINETIC',
    'VEHICLEMINE_EMP', 'VEHICLEMINE_SPIKE', 'VEHICLEMINE_SLICK', 'VEHICLEMINE_TAR',
    'SCRIPT_DRONE', 'RAYGUN', 'BURIEDMINE', 'SCRIPT_MISSILE'
}

local function resolveSourceInfo(src)
    local sid = tonumber(src) or 0
    if sid <= 0 then
        return 0, '系统', ''
    end
    local name = GetPlayerName(sid) or ('玩家 #' .. tostring(sid))
    local ident = ''
    if ZDM.lib and ZDM.lib.resolveIdentity then
        local id, resolvedName = ZDM.lib.resolveIdentity(sid)
        if id and id ~= '' then ident = id end
        if resolvedName and resolvedName ~= '' then name = resolvedName end
    end
    if ident == '' and GetPlayerIdentifierByType then
        ident = GetPlayerIdentifierByType(sid, 'license') or ''
    end
    return sid, ('[#%d] %s'):format(sid, name), ident
end

local function pushServerLog(logType, src, message, dataTable, explicitSrcName)
    local sid, srcName, ident = resolveSourceInfo(src)
    if explicitSrcName and explicitSrcName ~= '' then
        srcName = tostring(explicitSrcName)
    end
    local dataJson = ''
    if type(dataTable) == 'table' then
        dataJson = json.encode(dataTable)
    elseif type(dataTable) == 'string' and dataTable ~= '' then
        dataJson = dataTable
    end
    pendingServerLogs[#pendingServerLogs + 1] = {
        type = tostring(logType or 'Custom'),
        source_id = sid,
        source_name = srcName,
        identifier = ident,
        message = tostring(message or ''),
        data = dataJson,
        time = os.time()
    }
end

ZDM.lib.pushServerLog = pushServerLog

-- 1. 玩家加入
AddEventHandler('playerJoining', function()
    local src = tonumber(source)
    if not src or src <= 0 then return end
    local ids = {}
    if GetPlayerIdentifiers then
        for _, id in ipairs(GetPlayerIdentifiers(src)) do
            if not id:find('^ip:') then
                ids[#ids + 1] = id
            end
        end
    end
    pushServerLog('playerJoining', src, '加入了服务器', { identifiers = ids })
end)

-- 2. 玩家断开
AddEventHandler('playerDropped', function(reason)
    local src = tonumber(source)
    if not src or src <= 0 then return end
    local r = tostring(reason or '未知原因')
    pushServerLog('playerDropped', src, ('已断开连接 (%s)'):format(r), { reason = r })
end)

-- 3. 击杀 / 死亡
RegisterNetEvent('zd_monitor:server:deathEvent', function(killer, cause)
    local src = tonumber(source)
    if not src or src <= 0 then return end
    local causeStr = tostring(cause or '未知原因')
    local killerId = tonumber(killer) or 0
    if killerId > 0 then
        local _, killerName, killerIdent = resolveSourceInfo(killerId)
        pushServerLog('DeathNotice', src, ('被 %s 击杀 (%s)'):format(killerName, causeStr), {
            killer_id = killerId,
            killer_name = killerName,
            killer_identifier = killerIdent,
            cause = causeStr
        })
    else
        pushServerLog('DeathNotice', src, ('死亡 (%s)'):format(causeStr), {
            cause = causeStr
        })
    end
end)

-- 4. 聊天消息
AddEventHandler('chatMessage', function(src, author, text)
    local sid = tonumber(src) or 0
    local cleanText = tostring(text or ''):gsub('%^[0-9]', '')
    if cleanText == '' then return end
    local authorStr = tostring(author or '')
    local msg = ('发送聊天: "%s"'):format(cleanText)
    if sid <= 0 and authorStr ~= '' then
        msg = ('[%s] 发送聊天: "%s"'):format(authorStr, cleanText)
    end
    pushServerLog('ChatMessage', sid, msg, { author = authorStr, text = cleanText })
end)

-- 5. 爆炸事件
AddEventHandler('explosionEvent', function(src, ev)
    if type(ev) ~= 'table' then return end
    if (tonumber(ev.damageScale) or 0) <= 0 or
       ev.isInvisible == true or
       ev.isAudible == false then
        return
    end
    local idx = tonumber(ev.explosionType)
    local expName = 'UNKNOWN'
    if idx and idx >= 0 and idx < #explosionTypes then
        expName = explosionTypes[idx + 1] or 'UNKNOWN'
    end
    pushServerLog('explosionEvent', tonumber(src) or 0, ('触发了爆炸 (%s)'):format(expName), {
        explosionType = expName,
        damageScale = ev.damageScale,
        posX = ev.posX,
        posY = ev.posY,
        posZ = ev.posZ
    })
end)

-- 6. 指令 / 调试 / 自定义日志（兼容 txAdmin 事件 + zd_monitor 导出）
RegisterNetEvent('txaLogger:CommandExecuted', function(cmd)
    pushServerLog('CommandExecuted', source, '执行指令: /' .. tostring(cmd or ''), { command = tostring(cmd or '') })
end)

RegisterNetEvent('txaLogger:DebugMessage', function(msg)
    pushServerLog('DebugMessage', source, '调试信息: ' .. tostring(msg or ''), { message = tostring(msg or '') })
end)

AddEventHandler('zd_monitor:log', function(message, logType, extraData, srcOverride)
    local invRes = GetInvokingResource()
    local src = tonumber(srcOverride) or tonumber(source) or 0
    local srcLabel = nil
    if src <= 0 and invRes and invRes ~= '' then
        srcLabel = invRes
    end
    local data = type(extraData) == 'table' and extraData or {}
    if invRes and invRes ~= '' and data.resource == nil then
        data.resource = invRes
    end
    pushServerLog(logType or 'Custom', src, tostring(message or ''), data, srcLabel)
end)

exports('Log', function(message, logType, extraData, srcOverride)
    local invRes = GetInvokingResource()
    local src = tonumber(srcOverride) or 0
    local srcLabel = nil
    if src <= 0 and invRes and invRes ~= '' then
        srcLabel = invRes
    end
    local data = type(extraData) == 'table' and extraData or {}
    if invRes and invRes ~= '' and data.resource == nil then
        data.resource = invRes
    end
    pushServerLog(logType or 'Custom', src, tostring(message or ''), data, srcLabel)
    return true
end)

CreateThread(function()
    Wait(500)
    if ZDM.log then
        ZDM.log('server_logs 活动日志模块已加载')
    end
    pushServerLog('LoggerStarted', 0, '服务器活动日志模块已启动', {
        gameName = GetConvar('gamename', 'gta5'),
        gameBuild = GetConvar('sv_enforceGameBuild', 'invalid'),
    })
    while true do
        Wait(1500)
        if #pendingServerLogs > 0 then
            local batch = pendingServerLogs
            pendingServerLogs = {}
            ZDM.post('/server-logs', { logs = batch }, function(code, body)
                if code ~= 200 then
                    print(('^1[zd_monitor] 上报活动日志失败 (HTTP %s): %s^7'):format(tostring(code), tostring(body)))
                end
            end)
        end
    end
end)
