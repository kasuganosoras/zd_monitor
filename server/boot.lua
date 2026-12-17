--[[
    zd_monitor 服务端内核（boot）

    本文件只放「常驻设施」：面板凭据与互通、框架探针、在线数据采集、心跳与防停止、
    面板动作长轮询、玩家连接/断开上报、资源生命周期上报。

    框架相关的适配（资金流水、物品、聊天、管理动作、游戏内免密登录）在 server/modules/ 下。
    模块就是普通的 server_script，改完执行：

        refresh
        restart zd_monitor

    即可生效（fxmanifest 用 server/modules/*.lua 通配，新增模块文件不需要改清单）。

    模块约定：
      * 所有模块运行在同一个资源 Lua 环境里，共享全局表 ZDM；
      * 跨模块能力挂在 ZDM.lib（例如 ZDM.lib.resolveIdentity(src)），只能在事件/线程里调用，
        不要在模块顶层调用——目录通配按文件名排序加载，顶层不能依赖其它模块已就绪；
      * 运行期状态放 ZDM.state，不要各自留副本；
      * 需要面板下发动作时，实现 ZDM.actions.handle(reqId, data)（只需一个文件实现）。
]]

local RES = GetCurrentResourceName()
local COM_HOST = GetConvar('zdAdmin-comHost', 'invalid')
local COM_TOKEN = GetConvar('zdAdmin-comToken', 'invalid')

-- 凭据无效时仍然占位，让模块可以安全地 return（避免逐行报 null index）
ZDM = { enabled = false }

if COM_HOST == 'invalid' or COM_TOKEN == 'invalid' or COM_TOKEN == 'removed' then
    print('^3[zd_monitor] 未检测到有效的 ZDAdmin 托管凭据，后台心跳与菜单桥接未激活。^7')
    return
end

local COM_BASE = 'http://' .. COM_HOST

local function log(msg)
    print('^5[zd_monitor]^7 ' .. tostring(msg))
end

--------------------------------------------------------------------------------
-- 共享命名空间
--------------------------------------------------------------------------------

ZDM = {
    enabled = true,
    res = RES,
    comHost = COM_HOST,
    comBase = COM_BASE,
    token = COM_TOKEN,
    fw = {},          -- 框架探针（只读）
    lib = {},         -- 模块导出的能力
    actions = {},     -- 面板动作派发（actions.lua 实现）
    state = {
        frozenPlayers = {},
        frozenLicenses = {},
        godmodePlayers = {},
        globalFrozen = false,
        checkJoinPolicy = {
            failClosed = GetConvar('zd_check_join_fail_closed', 'false') == 'true',
            timeoutMs = math.max(1000, GetConvarInt('zd_check_join_timeout_ms', 5000)),
        },
    },
}

function ZDM.saveFrozenLicenses()
    if SetResourceKvp then
        pcall(SetResourceKvp, 'zd_frozen_licenses', json.encode(ZDM.state.frozenLicenses or {}))
    end
end

function ZDM.saveGlobalFrozen()
    if SetResourceKvp then
        pcall(SetResourceKvp, 'zd_global_frozen', ZDM.state.globalFrozen == true and 'true' or 'false')
    end
end

local function resolvePlayerLicense(src)
    if GetPlayerIdentifierByType then
        local lic = GetPlayerIdentifierByType(src, 'license') or ''
        if lic ~= '' then return lic end
    end
    if GetPlayerIdentifiers then
        for _, ident in ipairs(GetPlayerIdentifiers(src) or {}) do
            if type(ident) == 'string' and ident:sub(1, 8) == 'license:' then
                return ident
            end
        end
    end
    return ''
end

-- While a global freeze is active, persist every participating player's license
-- as soon as we learn it. This keeps the freeze effective if the player leaves
-- before an admin later unfreezes an individual player and clears the global flag.
local function persistGlobalFrozenLicense(src, saveNow)
    if not ZDM.state.globalFrozen then return end
    local lic = resolvePlayerLicense(src)
    if lic ~= '' and not ZDM.state.frozenLicenses[lic] then
        ZDM.state.frozenLicenses[lic] = true
        if saveNow and ZDM.saveFrozenLicenses then
            ZDM.saveFrozenLicenses()
        end
    end
end

if GetResourceKvpString then
    local okK, rawK = pcall(GetResourceKvpString, 'zd_frozen_licenses')
    if okK and type(rawK) == 'string' and rawK ~= '' then
        local okD, dec = pcall(json.decode, rawK)
        if okD and type(dec) == 'table' then
            ZDM.state.frozenLicenses = dec
        end
    end
    local okG, rawG = pcall(GetResourceKvpString, 'zd_global_frozen')
    if okG and rawG == 'true' then
        ZDM.state.globalFrozen = true
    end
end

function ZDM.setCheckJoinPolicy(failClosed, timeoutMs)
    local fc = (failClosed == true or tostring(failClosed) == 'true')
    local t = math.floor(tonumber(timeoutMs) or 5000)
    if t < 1000 then t = 1000 end
    if t > 30000 then t = 30000 end
    ZDM.state.checkJoinPolicy.failClosed = fc
    ZDM.state.checkJoinPolicy.timeoutMs = t
    pcall(SetConvar, 'zd_check_join_fail_closed', fc and 'true' or 'false')
    pcall(SetConvar, 'zd_check_join_timeout_ms', tostring(t))
end

-- 不再信任客户端上报的 zd:server:syncGodmode 布尔值；无敌状态仅由服务端管理动作维护

AddEventHandler('playerDropped', function()
    local src = source
    if src then
        persistGlobalFrozenLicense(src, true)
        ZDM.state.godmodePlayers[tostring(src)] = nil
        ZDM.state.frozenPlayers[tostring(src)] = nil
    end
end)

ZDM.log = log

local function postIntercom(path, payload, cb)
    local url = COM_BASE .. '/api/v1/intercom' .. path
    payload = payload or {}
    payload.token = COM_TOKEN
    PerformHttpRequest(url, function(code, body)
        if cb then cb(code, body) end
    end, 'POST', json.encode(payload), { ['Content-Type'] = 'application/json', ['X-ZD-Token'] = COM_TOKEN })
end

ZDM.post = postIntercom

-- 等待外部资源（事件方式）回复的 reqId → 动作名
local pendingExternal = {}
-- 跨资源注册时的兜底超时：必须短于面板侧的等待时间（8s）
local EXTERNAL_ACTION_TIMEOUT_MS = 4000

-- 回复面板动作。reqId 为函数时走游戏内回调（zd:server:playerAction 的转发场景）。
-- extra 为可选的结构化数据，会原样随 data 字段回传面板。
local function replyAction(reqId, ok, msg, extra)
    if type(reqId) == 'function' then
        reqId(ok, msg)
        return
    end
    if reqId and reqId ~= '' then
        pendingExternal[reqId] = nil
        local payload = {
            req_id = reqId,
            success = ok and true or false,
            message = tostring(msg or '')
        }
        if type(extra) == 'table' then
            payload.data = extra
        end
        postIntercom('/action-result', payload)
    end
end

ZDM.reply = replyAction

--------------------------------------------------------------------------------
-- 扩展动作注册（通用接口，不含任何具体业务逻辑）
--
-- 其它资源可以在自己启动后调用：
--   exports.zd_monitor:RegisterAction('动作名')
--   AddEventHandler('zd_monitor:action', function(reqId, action, data) ... end)
--   exports.zd_monitor:ReplyAction(reqId, true, 'ok', { 任意结构化数据 })
--
-- 为什么不直接传函数：Lua 函数跨资源传递不可靠（会被序列化层丢掉），
-- 所以注册只声明「这个动作由外部资源处理」，真正的处理走事件回调。
-- 未注册的动作仍由 actions.lua 的默认分支处理。
--------------------------------------------------------------------------------

local externalActions = {}   -- 动作名 → handler（同环境直接调用）或 true（走事件）
local unregisteredLogged = {}

local function actionList()
    local names = {}
    for name in pairs(externalActions) do
        names[#names + 1] = name
    end
    table.sort(names)
    return #names > 0 and table.concat(names, ', ') or '无'
end

function ZDM.registerAction(name, handler)
    name = tostring(name or '')
    if name == '' then
        return false
    end
    externalActions[name] = type(handler) == 'function' and handler or true
    return true
end

-- 尝试用外部注册的处理器执行动作；返回 true 表示已接管
function ZDM.actions.handleExternal(reqId, data)
    local action = type(data) == 'table' and tostring(data.action or '') or ''
    local entry = externalActions[action]
    if not entry then
        if action ~= '' and not unregisteredLogged[action] then
            unregisteredLogged[action] = true
            log(('未注册的外部动作: %s（已注册: %s）'):format(action, actionList()))
        end
        return false
    end

    if type(entry) == 'function' then
        local ok, err = pcall(entry, reqId, data)
        if not ok then
            log('^1扩展动作执行异常: ' .. tostring(err) .. '^7')
            replyAction(reqId, false, '执行异常: ' .. tostring(err))
        end
        return true
    end

    pendingExternal[reqId] = action
    SetTimeout(EXTERNAL_ACTION_TIMEOUT_MS, function()
        local pending = pendingExternal[reqId]
        if pending then
            pendingExternal[reqId] = nil
            replyAction(reqId, false, '动作无人处理: ' .. tostring(pending))
        end
    end)
    TriggerEvent('zd_monitor:action', reqId, action, data)
    return true
end

exports('RegisterAction', ZDM.registerAction)
exports('ReplyAction', replyAction)

--------------------------------------------------------------------------------
-- 框架探针（缓存，避免每帧 pcall exports）
--------------------------------------------------------------------------------

local ESXObj = nil
local QBObj = nil
local IsQBox = false
local ZeroDreamCore = nil

local function getESX()
    if ESXObj == nil and GetResourceState('es_extended') == 'started' then
        local ok, obj = pcall(function()
            return exports['es_extended']:getSharedObject()
        end)
        if ok and obj then
            ESXObj = obj
        end
    end
    return ESXObj
end

local function getQB()
    if QBObj == nil then
        if GetResourceState('qbx_core') == 'started' then
            QBObj = exports.qbx_core
            IsQBox = true
        elseif GetResourceState('qb-core') == 'started' then
            local ok, obj = pcall(function()
                return exports['qb-core']:GetCoreObject()
            end)
            if ok and obj then
                QBObj = obj
                IsQBox = false
            end
        end
    end
    return QBObj, IsQBox
end

local function getQBPlayer(src)
    local qb, isQbx = getQB()
    if not qb or not src then return nil, false end
    if isQbx then
        local ok, p = pcall(function() return exports.qbx_core:GetPlayer(src) end)
        if ok and p then return p, true end
    elseif qb.Functions and qb.Functions.GetPlayer then
        local ok, p = pcall(qb.Functions.GetPlayer, src)
        if ok and p then return p, false end
    end
    return nil, isQbx
end

local function getCore()
    if ZeroDreamCore == nil and GetResourceState('zerodream_core') == 'started' then
        local ok, obj = pcall(function()
            return exports.zerodream_core:GetSharedObject()
        end)
        if ok then
            ZeroDreamCore = obj
        end
    end
    return ZeroDreamCore
end

ZDM.fw.getESX = getESX
ZDM.fw.getQB = getQB
ZDM.fw.getQBPlayer = getQBPlayer
ZDM.fw.getCore = getCore

--------------------------------------------------------------------------------
-- 在线数据采集
--------------------------------------------------------------------------------

local function normStatusPct(val, maxVal)
    local n = tonumber(val)
    if not n then return nil end
    local m = tonumber(maxVal)
    if m and m > 0 then
        n = (n / m) * 100.0
    elseif n > 100 then
        n = n / 10000.0
    end
    if n < 0 then n = 0 elseif n > 100 then n = 100 end
    return math.floor(n + 0.5)
end

local function readPlayerStatuses(id, xp, qbp)
    if qbp and type(qbp.PlayerData) == 'table' and type(qbp.PlayerData.metadata) == 'table' then
        local md = qbp.PlayerData.metadata
        if md.hunger ~= nil or md.thirst ~= nil or md.stress ~= nil then
            return {
                hunger = normStatusPct(md.hunger),
                thirst = normStatusPct(md.thirst),
                stress = normStatusPct(md.stress) or 0
            }
        end
    end

    if GetResourceState and GetResourceState('esx_status') == 'started' then
        local hunger, thirst, stress = nil, nil, nil
        pcall(function()
            TriggerEvent('esx_status:getStatus', id, 'hunger', function(s)
                if s then
                    if type(s.percent) == 'number' then
                        hunger = normStatusPct(s.percent)
                    elseif type(s.getPercent) == 'function' then
                        hunger = normStatusPct(s.getPercent())
                    elseif s.val ~= nil then
                        hunger = normStatusPct(s.val, s.max)
                    end
                end
            end)
            TriggerEvent('esx_status:getStatus', id, 'thirst', function(s)
                if s then
                    if type(s.percent) == 'number' then
                        thirst = normStatusPct(s.percent)
                    elseif type(s.getPercent) == 'function' then
                        thirst = normStatusPct(s.getPercent())
                    elseif s.val ~= nil then
                        thirst = normStatusPct(s.val, s.max)
                    end
                end
            end)
            TriggerEvent('esx_status:getStatus', id, 'stress', function(s)
                if s then
                    if type(s.percent) == 'number' then
                        stress = normStatusPct(s.percent)
                    elseif type(s.getPercent) == 'function' then
                        stress = normStatusPct(s.getPercent())
                    elseif s.val ~= nil then
                        stress = normStatusPct(s.val, s.max)
                    end
                end
            end)
        end)
        if hunger ~= nil or thirst ~= nil or stress ~= nil then
            return {
                hunger = hunger,
                thirst = thirst,
                stress = stress or 0
            }
        end
    end

    if xp and type(xp.get) == 'function' then
        local okList, stList = pcall(xp.get, 'status')
        if okList and type(stList) == 'table' then
            local hunger, thirst, stress = nil, nil, nil
            for _, item in ipairs(stList) do
                if type(item) == 'table' then
                    local pct = item.percent ~= nil and normStatusPct(item.percent) or normStatusPct(item.val)
                    if item.name == 'hunger' then hunger = pct
                    elseif item.name == 'thirst' then thirst = pct
                    elseif item.name == 'stress' then stress = pct end
                end
            end
            if hunger ~= nil or thirst ~= nil or stress ~= nil then
                return { hunger = hunger, thirst = thirst, stress = stress or 0 }
            end
        end
    end

    if Player then
        local okSt, st = pcall(function() return Player(id) and Player(id).state end)
        if okSt and st and (st.hunger ~= nil or st.thirst ~= nil or st.stress ~= nil) then
            return {
                hunger = normStatusPct(st.hunger),
                thirst = normStatusPct(st.thirst),
                stress = normStatusPct(st.stress) or 0
            }
        end
    end
    return nil
end

-- 玩家名按字节做百分号编码后再放入 JSON。
-- CfxLua/不同 JSON 实现对非 ASCII 字符串的处理不一致时，编码结果只剩 ASCII，
-- 面板侧解码即可无损还原 UTF-8 名字；旧的 name 字段继续保留兼容。
local function encodeNameForTransport(value)
    local text = tostring(value or '')
    return (text:gsub('[^A-Za-z0-9_%.~%-]', function(ch)
        return string.format('%%%02X', string.byte(ch))
    end))
end

local function collectPlayers()
    local list = {}
    local esx = getESX()
    local core = getCore()
    for _, pid in ipairs(GetPlayers()) do
        local id = tonumber(pid)
        local ped = GetPlayerPed(id)
        local coords = ped ~= 0 and GetEntityCoords(ped) or vector3(0.0, 0.0, 0.0)
        local veh = ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
        local lic = GetPlayerIdentifierByType(id, 'license') or ''
        local ident = lic
        local displayName = GetPlayerName(id) or ('ID ' .. pid)
        local xp = nil
        local qbp = nil
        if esx and esx.GetPlayerFromId then
            local ok, resX = pcall(esx.GetPlayerFromId, id)
            if ok and resX then
                xp = resX
                if xp.identifier and xp.identifier ~= '' then
                    ident = tostring(xp.identifier)
                end
                if xp.getName then
                    local okN, n = pcall(xp.getName)
                    if okN and n and n ~= '' then displayName = tostring(n) end
                elseif xp.name and xp.name ~= '' then
                    displayName = tostring(xp.name)
                end
            end
        else
            qbp = getQBPlayer(id)
            if qbp and qbp.PlayerData then
                local pd = qbp.PlayerData
                if pd.citizenid and pd.citizenid ~= '' then
                    ident = tostring(pd.citizenid)
                end
                if type(pd.charinfo) == 'table' then
                    local fn = tostring(pd.charinfo.firstname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                    local ln = tostring(pd.charinfo.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                    local full = (fn .. ' ' .. ln):gsub('^%s+', ''):gsub('%s+$', '')
                    if full ~= '' then
                        displayName = full
                    end
                end
            elseif core and core.Player and core.Player.GetData then
                -- zerodream_core 可能是桥接层：ESX / QBox 都认不出时才用它。
                local okC, pdata = pcall(core.Player.GetData, id)
                if okC and pdata and pdata.name and pdata.name ~= '' then
                    displayName = tostring(pdata.name)
                end
            end
        end
        local hp = ped ~= 0 and GetEntityHealth(ped) or 0
        local maxHp = ped ~= 0 and GetEntityMaxHealth(ped) or 200
        local armour = ped ~= 0 and GetPedArmour and (GetPedArmour(ped) or 0) or 0
        local heading = ped ~= 0 and GetEntityHeading and math.floor((GetEntityHeading(ped) or 0) + 0.5) or 0
        local invincible = (ZDM.state.godmodePlayers[tostring(id)] == true) or (GetPlayerInvincible and (GetPlayerInvincible(id) == true)) or false
        local routingBucket = GetPlayerRoutingBucket and (GetPlayerRoutingBucket(id) or 0) or 0
        local statuses = readPlayerStatuses(id, xp, qbp)
        local vehHash = 0
        local plate = ''
        local speed = 0
        local vehEngineHp = 0
        local vehBodyHp = 0
        local vehHp = 0
        if veh ~= 0 then
            vehHash = GetEntityModel and (GetEntityModel(veh) or 0) or 0
            if GetVehicleNumberPlateText then
                plate = tostring(GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '')
            end
            if GetEntitySpeed then
                speed = math.floor(((GetEntitySpeed(veh) or 0) * 3.6) + 0.5)
            elseif GetEntityVelocity then
                local vel = GetEntityVelocity(veh)
                if vel then
                    speed = math.floor((math.sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z) * 3.6) + 0.5)
                end
            end
            if GetVehicleEngineHealth then
                vehEngineHp = math.floor((tonumber(GetVehicleEngineHealth(veh)) or 0) + 0.5)
            end
            if GetVehicleBodyHealth then
                vehBodyHp = math.floor((tonumber(GetVehicleBodyHealth(veh)) or 0) + 0.5)
            end
            if GetEntityHealth then
                vehHp = math.floor((tonumber(GetEntityHealth(veh)) or 0) + 0.5)
            end
        end
        local idents = {}
        local hasIpIdent = false
        if GetPlayerIdentifiers then
            for _, v in ipairs(GetPlayerIdentifiers(id)) do
                if type(v) == 'string' and v ~= '' then
                    idents[#idents + 1] = v
                    if v:find('^ip:') then
                        hasIpIdent = true
                    end
                end
            end
        end
        if not hasIpIdent and GetPlayerEndpoint then
            local ep = tostring(GetPlayerEndpoint(id) or '')
            if ep ~= '' then
                local ipOnly = ep:match('^%[([^%]]+)%]') or ep:match('^([^:]+)') or ep
                if ipOnly ~= '' then
                    idents[#idents + 1] = 'ip:' .. ipOnly
                end
            end
        end
        local tokens = {}
        if GetNumPlayerTokens and GetPlayerToken then
            local tCount = GetNumPlayerTokens(id) or 0
            for i = 0, tCount - 1 do
                local tok = GetPlayerToken(id, i)
                if type(tok) == 'string' and tok ~= '' then
                    tokens[#tokens + 1] = tok
                end
            end
        end
        list[#list + 1] = {
            id = id,
            name = displayName,
            name_encoded = encodeNameForTransport(displayName),
            identifier = ident,
            license = lic,
            identifiers = idents,
            tokens = tokens,
            ping = GetPlayerPing(id),
            routing_bucket = routingBucket,
            invincible = invincible,
            frozen = (ZDM.state.frozenPlayers[tostring(id)] == true) or (ZDM.state.frozenPlayers[id] == true),
            inVehicle = veh ~= 0,
            in_vehicle = veh ~= 0,
            plate = plate,
            speed = speed,
            vehicle_hash = vehHash,
            vehicle_engine_health = vehEngineHp,
            vehicle_body_health = vehBodyHp,
            vehicle_health = vehHp,
            health = hp,
            max_health = maxHp,
            armour = armour,
            statuses = statuses,
            x = coords.x,
            y = coords.y,
            z = coords.z,
            heading = heading,
            coords = { x = coords.x, y = coords.y, z = coords.z }
        }
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function collectResources()
    local states = {}
    local max = GetNumResources() - 1
    for i = 0, max do
        local resName = GetResourceByFindIndex(i)
        if resName then
            states[resName] = GetResourceState(resName)
        end
    end
    return states
end

ZDM.collectPlayers = collectPlayers
ZDM.collectResources = collectResources

--------------------------------------------------------------------------------
-- 面板动作派发（长轮询）
--------------------------------------------------------------------------------

function ZDM.dispatchAction(reqId, data)
    local handle = ZDM.actions and ZDM.actions.handle
    if not handle then
        return replyAction(reqId, false, '适配模块未加载，请检查 zd_monitor 资源是否报错')
    end
    local ok, err = pcall(handle, reqId, data)
    if not ok then
        log('^1动作执行异常: ' .. tostring(err) .. '^7')
        replyAction(reqId, false, '执行异常: ' .. tostring(err))
    end
end

-- 1. 定时心跳 + 同步在线玩家与资源状态 (3s)
CreateThread(function()
    while true do
        postIntercom('/heartbeat', {
            event = 'tick',
            players = collectPlayers(),
            resources = collectResources()
        })
        Wait(3000)
    end
end)

-- 2. 资源加载生命周期上报（zd_monitor 自己被 stop 时也会走这里，面板据此判定掉线）
AddEventHandler('onResourceStarting', function(resName)
    postIntercom('/resources', { resource = resName, event = 'onResourceStarting' })
end)

AddEventHandler('onResourceStart', function(resName)
    postIntercom('/resources', { resource = resName, event = 'onResourceStart' })
end)

AddEventHandler('onResourceStop', function(resName)
    postIntercom('/resources', { resource = resName, event = 'onResourceStop' })
end)

--------------------------------------------------------------------------------
-- 3. 客户端存活探测
--
-- 这里不是反作弊，只做「资源是否还在跑」的粗粒度判断，因此阈值放得很宽：
--   * zdAdmin-hbGrace     入场宽限秒数（默认 1800），宽限内不判定；
--   * zdAdmin-hbTimeout   单次挑战的应答超时（默认 300），超时记一次 miss；
--   * zdAdmin-hbMaxMiss   连续 miss 次数上限（默认 3），达到才移出服务器；
--   * zdAdmin-hbKick      设为 false 则永不踢人，只打日志（默认 true）。
-- 未完成握手的玩家（卡加载、客户端脚本被拦）只告警、不踢出。
--------------------------------------------------------------------------------

local function convarNumber(name, def)
    local v = tonumber(GetConvar(name, ''))
    if not v or v <= 0 then return def end
    return v
end

local clientHeartbeats = {}
local HB_GRACE_JOIN_SEC = convarNumber('zdAdmin-hbGrace', 1800)
local HB_ACK_TIMEOUT_SEC = convarNumber('zdAdmin-hbTimeout', 300)
local HB_MAX_MISS = math.floor(convarNumber('zdAdmin-hbMaxMiss', 3))
local HB_KICK_ENABLED = GetConvar('zdAdmin-hbKick', 'true') ~= 'false'
local HB_LOCAL_SALT = 'ZD#M0n!t0r_9xQ7'

local function computeHbProof(challenge, serverId, resName, timerVal)
    local raw = tostring(challenge or '') .. '|' .. tostring(serverId or 0) .. '|' .. tostring(resName or '') .. '|' .. tostring(math.floor(tonumber(timerVal) or 0)) .. '|' .. HB_LOCAL_SALT
    local h = 5381
    for i = 1, #raw do
        h = (h * 131 + raw:byte(i)) % 2147483647
    end
    return h
end

local function makeHbChallenge()
    return tostring(math.random(100000, 999999)) .. ':' .. tostring(GetGameTimer()) .. ':' .. tostring(math.random(1000, 9999))
end

local function sendHbChallenge(src, st, now)
    local ch = makeHbChallenge()
    st.activeChallenge = ch
    st.challengeSentAt = now
    st.nextChallengeAt = now + math.random(8, 15)
    TriggerClientEvent('zd:client:hbChallenge', src, ch)
end

RegisterNetEvent('zd:server:clientReady', function()
    local src = source
    local now = os.time()
    local st = clientHeartbeats[src] or { lastTimer = 0 }
    st.ready = true
    st.miss = 0
    st.lastAck = now
    st.graceUntil = now + HB_GRACE_JOIN_SEC
    clientHeartbeats[src] = st
    sendHbChallenge(src, st, now)
    local lic = resolvePlayerLicense(src)
    if ZDM.state.globalFrozen then
        persistGlobalFrozenLicense(src, true)
    end
    if ZDM.state.globalFrozen or (lic ~= '' and ZDM.state.frozenLicenses[lic]) then
        ZDM.state.frozenPlayers[tostring(src)] = true
        TriggerClientEvent('zd_monitor:clientAction', src, 'freeze')
    end
end)

RegisterNetEvent('zd:server:clientHeartbeat', function(data)
    local src = source
    local st = clientHeartbeats[src]
    if not st or type(data) ~= 'table' or not st.activeChallenge then
        return
    end
    if tostring(data.challenge or '') ~= st.activeChallenge then
        return
    end
    if tostring(data.resState or '') ~= 'started' then
        return
    end
    local tVal = math.floor(tonumber(data.timer) or -1)
    if tVal < 0 or (st.lastTimer and tVal < st.lastTimer) then
        return
    end
    local expected = computeHbProof(st.activeChallenge, src, GetCurrentResourceName(), tVal)
    if tonumber(data.proof) ~= expected then
        return
    end
    st.activeChallenge = nil
    st.lastAck = os.time()
    st.lastTimer = tVal
    st.ready = true
    st.miss = 0
end)

CreateThread(function()
    local bootNow = os.time()
    for _, rawId in ipairs(GetPlayers()) do
        local pid = tonumber(rawId)
        if pid then
            clientHeartbeats[pid] = { graceUntil = bootNow + 60, lastAck = bootNow, lastTimer = 0, ready = false, miss = 0 }
        end
    end
    while true do
        Wait(5000)
        local now = os.time()
        for _, rawId in ipairs(GetPlayers()) do
            local pid = tonumber(rawId)
            if pid then
                local st = clientHeartbeats[pid]
                if not st then
                    clientHeartbeats[pid] = { graceUntil = now + HB_GRACE_JOIN_SEC, lastAck = now, lastTimer = 0, ready = false, miss = 0 }
                elseif GetPlayerPing(pid) > 0 then
                    if st.ready then
                        if st.activeChallenge and (now - (st.challengeSentAt or now)) > HB_ACK_TIMEOUT_SEC then
                            st.activeChallenge = nil
                            st.miss = (st.miss or 0) + 1
                            if HB_KICK_ENABLED and st.miss >= HB_MAX_MISS then
                                log(('玩家 [%d] %s 连续 %d 次未响应客户端探测，已断开')
                                    :format(pid, GetPlayerName(pid) or 'Unknown', st.miss))
                                clientHeartbeats[pid] = nil
                                DropPlayer(pid, '[ZDAdmin] 长时间未响应 zd_monitor 客户端探测，请重新连接；若反复出现请联系管理员检查 zd_monitor 资源。')
                            elseif now >= (st.nextChallengeAt or 0) then
                                sendHbChallenge(pid, st, now)
                            end
                        elseif not st.activeChallenge and now >= (st.nextChallengeAt or 0) then
                            sendHbChallenge(pid, st, now)
                        end
                    elseif now > st.graceUntil and not st.warned then
                        -- 握手迟迟未完成：只记录一次，不踢人（卡加载、客户端脚本被拦都会走到这里）
                        st.warned = true
                        log(('玩家 [%d] %s 尚未完成客户端握手（已超过 %d 秒宽限），仅记录。')
                            :format(pid, GetPlayerName(pid) or 'Unknown', HB_GRACE_JOIN_SEC))
                    end
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    clientHeartbeats[src] = nil
    ZDM.state.frozenPlayers[src] = nil
    local license = GetPlayerIdentifierByType(src, 'license') or ''
    postIntercom('/player-drop', {
        id = src,
        name = GetPlayerName(src) or 'Unknown',
        license = license,
        reason = reason or 'Disconnected'
    })
end)

--------------------------------------------------------------------------------
-- 4. 入服校验（封禁与维护白名单 Deferrals 拦截）
--------------------------------------------------------------------------------

AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
    local src = source
    local license = GetPlayerIdentifierByType(src, 'license') or ''
    local discord = GetPlayerIdentifierByType(src, 'discord') or ''
    local identifiers = {}
    if GetPlayerIdentifiers then
        for _, v in ipairs(GetPlayerIdentifiers(src)) do
            if type(v) == 'string' and v ~= '' then
                identifiers[#identifiers + 1] = v
            end
        end
    end
    local hwids = {}
    if GetNumPlayerTokens and GetPlayerToken then
        local numTokens = GetNumPlayerTokens(src) or 0
        for i = 0, numTokens - 1 do
            local tok = GetPlayerToken(src, i)
            if type(tok) == 'string' and tok ~= '' then
                hwids[#hwids + 1] = tok
            end
        end
    end

    deferrals.defer()
    Wait(0)
    deferrals.update('[ZDAdmin] 正在校验账号与服务器白名单状态...')

    local done = false
    local policy = (ZDM.state and ZDM.state.checkJoinPolicy) or {}
    local failClosed = policy.failClosed == true
    local timeoutMs = tonumber(policy.timeoutMs) or 5000
    if timeoutMs < 1000 then timeoutMs = 1000 end

    postIntercom('/check-join', {
        name = name or 'Unknown',
        license = license,
        discord = discord,
        identifiers = identifiers,
        hwids = hwids
    }, function(code, body)
        if done then return end
        done = true
        if code == 200 and body then
            local ok, data = pcall(json.decode, body)
            if ok and data and data.allowed == false then
                deferrals.done(data.reason or '[ZDAdmin] 您暂时无法加入此服务器')
                return
            end
            deferrals.done()
            return
        end
        local errMsg = string.format('/check-join 请求失败 (HTTP %s)', tostring(code))
        print('[ZDAdmin] ^3' .. errMsg .. (failClosed and '，按 fail-closed 拒绝入服^0' or '，按 fail-open 放行^0'))
        postIntercom('/server-logs', {
            type = 'checkJoinFailure',
            source_id = src,
            source_name = name or 'Unknown',
            identifier = license,
            message = errMsg .. (failClosed and '（已拒绝入服）' or '（已放行）')
        })
        if failClosed then
            deferrals.done('[ZDAdmin] 无法连接管理面板进行入服校验，请稍后再试。')
        else
            deferrals.done()
        end
    end)

    SetTimeout(timeoutMs, function()
        if not done then
            done = true
            local errMsg = string.format('/check-join 校验超时 (%dms)', timeoutMs)
            print('[ZDAdmin] ^3' .. errMsg .. (failClosed and '，按 fail-closed 拒绝入服^0' or '，按 fail-open 放行^0'))
            postIntercom('/server-logs', {
                type = 'checkJoinFailure',
                source_id = src,
                source_name = name or 'Unknown',
                identifier = license,
                message = errMsg .. (failClosed and '（已拒绝入服）' or '（已放行）')
            })
            if failClosed then
                deferrals.done('[ZDAdmin] 入服校验超时，请稍后再试。')
            else
                deferrals.done()
            end
        end
    end)
end)

--------------------------------------------------------------------------------
-- 5. 面板动作长轮询
--------------------------------------------------------------------------------

CreateThread(function()
    while true do
        local done = false
        local waitMs = 50
        postIntercom('/action-poll', {}, function(code, body)
            if code == 200 and body then
                local ok, data = pcall(json.decode, body)
                if ok and data and type(data.actions) == 'table' then
                    for _, act in ipairs(data.actions) do
                        CreateThread(function()
                            ZDM.dispatchAction(act.req_id, act.payload or { action = act.action })
                        end)
                    end
                end
            else
                waitMs = 2000
            end
            done = true
        end)
        local guard = 0
        while not done and guard < 25000 do
            Wait(50)
            guard = guard + 50
        end
        Wait(waitMs)
    end
end)

log('服务端已启动')
