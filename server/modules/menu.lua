if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 游戏内快捷菜单（menu）

    负责：权限校验、菜单事件（打开菜单/刷新在线列表/自我治疗/玩家动作）、控制台广播命令。
    注意：新增 ACTION_PERMS 里的动作名时，如果这个动作要由面板执行，
    还需要在 server/modules/actions.lua 里实现对应分支。
]]

local STATE = ZDM.state
local fw = ZDM.fw
local PLAYERS_PERMS = {
    announce = { 'settings:edit', 'server:chat' },
    healAll = 'players:edit',
    clearArea = { 'players:edit', 'settings:edit' },
    giveAllMoney = 'players:edit',
    giveAllAccount = 'players:edit',
    giveAllItem = 'players:inventory',
    give_vehicle = 'players:edit',
    setWorldTime = 'settings:edit',
    setWorldWeather = 'settings:edit',
    ['goto'] = 'players:view',
    spectate = 'players:view',
    bring = 'players:edit',
    warn = { 'players:ban', 'players:warn' },
    kick = 'players:kick',
    ban = 'players:ban',
    tempban = 'players:ban',
    give_money = 'players:edit',
    take_money = 'players:edit',
    give_account = 'players:edit',
    take_account = 'players:edit',
    give_item = { 'players:inventory', 'items:give' },
    take_item = { 'players:inventory', 'items:give' },
    revive = { 'players:edit', 'players:action' },
    heal = { 'players:edit', 'players:action' },
    armor = { 'players:edit', 'players:action' },
    kill = { 'players:edit', 'players:action' },
    freeze = { 'players:edit', 'players:action' },
    unfreeze = { 'players:edit', 'players:action' },
    godmode = { 'players:edit', 'players:action' },
    ungodmode = { 'players:edit', 'players:action' },
    repair_vehicle = { 'players:edit', 'players:action' },
    explode_vehicle = { 'players:edit', 'players:action' },
    delete_vehicle = { 'players:edit', 'players:action' },
    skip_wechat = 'players:edit',
    clear_wechat = 'players:edit',
    skip_tut = 'players:edit',
    force_tut = 'players:edit',
    reset_tut = 'players:edit',
    set_status = 'players:edit'
}
ZDM.ACTION_PERMS = PLAYERS_PERMS

local MENU_DISPATCH_ACTIONS = {
    give_money = true,
    take_money = true,
    give_account = true,
    take_account = true,
    give_item = true,
    take_item = true,
    revive = true,
    heal = true,
    armor = true,
    kill = true,
    unfreeze = true,
    godmode = true,
    ungodmode = true,
    repair_vehicle = true,
    explode_vehicle = true,
    delete_vehicle = true,
    skip_wechat = true,
    clear_wechat = true,
    skip_tut = true,
    force_tut = true,
    reset_tut = true,
    set_status = true,
}

local function hasPermission(perms, required)
    if not required or required == '' then return false end
    if type(perms) ~= 'table' then return false end
    if type(required) == 'table' then
        for _, req in ipairs(required) do
            if hasPermission(perms, req) then return true end
        end
        return false
    end
    local mod = required:match('^([^:]+):')
    for _, p in ipairs(perms) do
        if p == '*' or p == required or (mod and p == (mod .. ':*')) then
            return true
        end
    end
    return false
end

ZDM.hasPermission = hasPermission

--------------------------------------------------------------------------------
-- 全服发放：给单个在线玩家加钱/账户/物品（框架适配顺序与 actions.lua 一致）
--------------------------------------------------------------------------------

-- pcall 包装：调用成功且没有显式返回 false 才算成功
local function tryCall(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok and res ~= false then return true end
    return false
end

-- account 为空字符串表示「游戏币（现金）」；否则按指定账户发放
local function addMoneyTo(pid, account, amount, reason)
    local core = fw.getCore()
    if core and core.Player then
        if account == '' then
            if core.Player.AddMoney and tryCall(core.Player.AddMoney, pid, amount, reason) then
                return true
            end
        elseif core.Player.AddAccount and tryCall(core.Player.AddAccount, pid, account, amount, reason) then
            return true
        end
    end

    local esx = fw.getESX()
    if esx and esx.GetPlayerFromId then
        local ok, xp = pcall(esx.GetPlayerFromId, pid)
        if ok and xp then
            if account == '' then
                if xp.addMoney and tryCall(xp.addMoney, amount, reason) then return true end
                if xp.addAccountMoney and tryCall(xp.addAccountMoney, 'money', amount, reason) then return true end
            elseif xp.addAccountMoney and tryCall(xp.addAccountMoney, account, amount, reason) then
                return true
            end
        end
    end

    local qbp, isQbx = fw.getQBPlayer(pid)
    if qbp then
        local acc = account ~= '' and account or 'cash'
        if isQbx then
            if tryCall(function() exports.qbx_core:AddMoney(pid, acc, amount, reason) end) then
                return true
            end
        elseif qbp.Functions and qbp.Functions.AddMoney and tryCall(qbp.Functions.AddMoney, acc, amount, reason) then
            return true
        end
    end
    return false
end

local function addItemTo(pid, item, amount, reason)
    local core = fw.getCore()
    if core and core.Player and core.Player.AddItem and tryCall(core.Player.AddItem, pid, item, amount, reason) then
        return true
    end
    if GetResourceState('ox_inventory') == 'started' then
        if tryCall(function() exports.ox_inventory:AddItem(pid, item, amount) end) then
            return true
        end
    end
    local esx = fw.getESX()
    if esx and esx.GetPlayerFromId then
        local ok, xp = pcall(esx.GetPlayerFromId, pid)
        if ok and xp and xp.addInventoryItem and tryCall(xp.addInventoryItem, item, amount) then
            return true
        end
    end
    local qbp, isQbx = fw.getQBPlayer(pid)
    if qbp then
        if isQbx then
            if tryCall(function() exports.qbx_core:AddItem(pid, item, amount) end) then
                return true
            end
        elseif qbp.Functions and qbp.Functions.AddItem and tryCall(qbp.Functions.AddItem, item, amount) then
            return true
        end
    end
    return false
end

-- 遍历在线玩家批量发放，返回成功/失败人数
local function giveAll(action, payload)
    local amount = math.floor(tonumber(payload.amount) or 0)
    if amount <= 0 or amount > 100000000 then return nil, '发放数量必须大于 0 且不超过 100000000' end

    if action == 'giveAllMoney' or action == 'giveAllAccount' then
        local caps = ZDM.lib.menuCapabilities()
        if not caps.money then return nil, '当前服务器未检测到可用的游戏框架' end
        local account = ''
        if action == 'giveAllAccount' then
            account = tostring(payload.account or 'bank')
            if account == '' then return nil, '账户标识不能为空' end
            local found = false
            for _, acc in ipairs(caps.accounts or {}) do
                if tostring(acc.id) == account then found = true break end
            end
            if not found then return nil, '未知账户: ' .. account end
        end
        local okCount, failCount = 0, 0
        local reason = 'menu_give_all'
        for _, rawId in ipairs(GetPlayers()) do
            local pid = tonumber(rawId)
            if pid then
                if addMoneyTo(pid, account, amount, reason) then okCount = okCount + 1 else failCount = failCount + 1 end
            end
        end
        return okCount, failCount, account ~= '' and ('账户 ' .. account) or '游戏币'
    end

    -- giveAllItem
    local item = tostring(payload.item or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if item == '' then return nil, '物品 Spawn Name 不能为空' end
    local caps = ZDM.lib.menuCapabilities()
    if not caps.items then return nil, '当前服务器未检测到可用的物品系统' end
    local okCount, failCount = 0, 0
    for _, rawId in ipairs(GetPlayers()) do
        local pid = tonumber(rawId)
        if pid then
            if addItemTo(pid, item, amount, 'menu_give_all') then okCount = okCount + 1 else failCount = failCount + 1 end
        end
    end
    return okCount, failCount, ('物品 %s x%d'):format(item, amount)
end

--------------------------------------------------------------------------------
-- 时间与天气：优先 cd_easytime，其次 zerodream_weather
--------------------------------------------------------------------------------

local function canonicalWeather(raw)
    return ZDM.lib.canonicalWeather(raw)
end

local function applyWorldTime(hour, minute)
    return ZDM.lib.applyWorldTime(hour, minute)
end

local function applyWorldWeather(weather)
    return ZDM.lib.applyWorldWeather(weather)
end

-- 先看游戏内 ACE，再回退到面板的 /admin-check
local function checkAdminAccess(src, cb)
    if IsPlayerAceAllowed(src, 'zdadmin.menu') or IsPlayerAceAllowed(src, 'command') then
        cb(true, { '*' })
        return
    end
    local license = GetPlayerIdentifierByType(src, 'license') or ''
    if license == '' then
        cb(false, {})
        return
    end
    ZDM.post('/admin-check', { license = license }, function(code, body)
        if code == 200 and body then
            local ok, data = pcall(json.decode, body)
            if ok and data and data.allowed then
                cb(true, data.perms or { '*' })
                return
            end
        end
        cb(false, {})
    end)
end

ZDM.checkAdminAccess = checkAdminAccess

-- 控制台广播（供 FxScheduler / FxMonitor 调用）
RegisterCommand('zd_announce', function(source, args)
    if source ~= 0 then return end
    local msg = table.concat(args, ' ')
    if msg == '' then return end
    TriggerClientEvent('zd:client:announce', -1, 'ZDAdmin 系统通知', msg)
end, true)

RegisterNetEvent('zd:server:requestOpenMenu', function()
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        if ZDM.txCompat and ZDM.txCompat.emit then
            ZDM.txCompat.emit('adminAuth', {
                netid = src,
                isAdmin = allowed == true,
                username = GetPlayerName(src) or nil
            })
        end
        if not allowed then
            TriggerClientEvent('zd:client:notify', src, '你没有权限打开 ZDAdmin 快捷菜单')
            return
        end
        TriggerClientEvent('zd:client:openMenu', src, {
            perms = perms,
            capabilities = ZDM.lib.menuCapabilities(),
            players = ZDM.collectPlayers(),
            adminUrl = ZDM.comBase,
            myServerId = src
        })
    end)
end)

RegisterNetEvent('zd:server:checkSelfToggles', function(seq)
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        local canSelf = (allowed == true) and hasPermission(perms, 'players:edit')
        TriggerClientEvent('zd:client:applySavedToggles', src, canSelf, perms or {}, tonumber(seq) or 0)
    end)
end)

RegisterNetEvent('zd:server:refreshPlayers', function()
    local src = source
    checkAdminAccess(src, function(allowed)
        if not allowed then return end
        TriggerClientEvent('zd:client:updatePlayers', src, ZDM.collectPlayers())
    end)
end)

RegisterNetEvent('zd:server:selfHeal', function()
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        if not allowed or not hasPermission(perms, 'players:edit') then return end
        ZDM.lib.reviveOrHealTarget(src)
        if ZDM.txCompat and ZDM.txCompat.emit then
            local adminName = GetPlayerName(src) or 'Admin'
            ZDM.txCompat.emit('playerHealed', { target = src, author = adminName })
            ZDM.txCompat.emit('healedPlayer', { id = src })
        end
    end)
end)

-- NoClip 闪电粒子同步：广播给附近的在线玩家（与 txAdmin 一致）
RegisterNetEvent('zd:server:ptfxSync', function(nearbyPlayers)
    local src = source
    checkAdminAccess(src, function(allowed)
        if not allowed then return end
        if type(nearbyPlayers) ~= 'table' then return end
        local sent = 0
        for _, id in ipairs(nearbyPlayers) do
            if sent >= 64 then break end
            local rid = tonumber(id)
            if rid and rid > 0 and rid ~= src then
                TriggerClientEvent('zd:client:showPtfx', rid, src)
                sent = sent + 1
            end
        end
    end)
end)

RegisterNetEvent('zd:server:playerAction', function(targetId, action, extra, durationMinutes, extraPayload)
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        if not allowed then return end
        if not hasPermission(perms, PLAYERS_PERMS[action]) then
            TriggerClientEvent('zd:client:notify', src, '权限不足，无法执行此操作')
            return
        end
        local tid = tonumber(targetId)
        local adminName = GetPlayerName(src) or 'Admin'

        if action == 'announce' then
            local msg = tostring(extra or ''):gsub('^%s+', ''):gsub('%s+$', '')
            if msg == '' then return end
            TriggerClientEvent('zd:client:announce', -1, adminName, msg)
            if ZDM.txCompat and ZDM.txCompat.emit then
                ZDM.txCompat.emit('announcement', { author = adminName, message = msg })
            end
            TriggerClientEvent('zd:client:notify', src, '全服公告已发送')
            return
        elseif action == 'healAll' then
            for _, pid in ipairs(GetPlayers()) do
                ZDM.lib.reviveOrHealTarget(tonumber(pid))
            end
            if ZDM.txCompat and ZDM.txCompat.emit then
                ZDM.txCompat.emit('playerHealed', { target = -1, author = adminName })
                ZDM.txCompat.emit('healedPlayer', { id = -1 })
            end
            TriggerClientEvent('zd:client:notify', src, '已治疗并复活全服在线玩家')
            return
        elseif action == 'giveAllMoney' or action == 'giveAllAccount' or action == 'giveAllItem' then
            local payload = type(extra) == 'table' and extra or {}
            local okCount, failCount, label = giveAll(action, payload)
            if not okCount then
                TriggerClientEvent('zd:client:notify', src, tostring(failCount))
                return
            end
            if ZDM.lib.flushTxLogs then SetTimeout(50, ZDM.lib.flushTxLogs) end
            local msg = ('已向 %d 名在线玩家发放 %s'):format(okCount, label)
            if failCount > 0 then
                msg = msg .. ('（%d 人失败）'):format(failCount)
            end
            TriggerClientEvent('zd:client:notify', src, msg)
            return
        elseif action == 'setWorldTime' then
            local payload = type(extra) == 'table' and extra or {}
            local hour = tonumber(payload.hour)
            local minute = tonumber(payload.minute) or 0
            if not hour or hour < 0 or hour > 23 or minute < 0 or minute > 59 then
                TriggerClientEvent('zd:client:notify', src, '时间格式无效：小时 0-23，分钟 0-59')
                return
            end
            hour = math.floor(hour)
            minute = math.floor(minute)
            local ok, err = applyWorldTime(hour, minute)
            if not ok then
                TriggerClientEvent('zd:client:notify', src, '设置时间失败: ' .. tostring(err))
            end
            return
        elseif action == 'setWorldWeather' then
            local payload = type(extra) == 'table' and extra or {}
            local weather = canonicalWeather(payload.weather)
            if not weather then
                TriggerClientEvent('zd:client:notify', src, '未知天气类型')
                return
            end
            local ok, err = applyWorldWeather(weather)
            if not ok then
                TriggerClientEvent('zd:client:notify', src, '设置天气失败: ' .. tostring(err))
            end
            return
        elseif action == 'clearArea' then
            local ped = GetPlayerPed(src)
            local coords = GetEntityCoords(ped)
            local radius = tonumber(extra) or 100.0
            if radius < 5.0 then radius = 5.0 end
            if radius > 1000.0 then radius = 1000.0 end
            TriggerClientEvent('zd:client:clearArea', src, coords.x, coords.y, coords.z, radius)
            return
        end

        if not tid or GetPlayerName(tid) == nil then
            TriggerClientEvent('zd:client:notify', src, '目标玩家不在线')
            return
        end

        if action == 'goto' then
            local tPed = GetPlayerPed(tid)
            if tPed ~= 0 then
                local c = GetEntityCoords(tPed)
                TriggerClientEvent('zd:client:teleportCoords', src, c.x, c.y, c.z)
            end
        elseif action == 'bring' then
            local sPed = GetPlayerPed(src)
            if sPed ~= 0 then
                local c = GetEntityCoords(sPed)
                TriggerClientEvent('zd:client:teleportCoords', tid, c.x, c.y, c.z)
            end
        elseif action == 'heal' then
            ZDM.lib.reviveOrHealTarget(tid)
            if ZDM.txCompat and ZDM.txCompat.emit then
                ZDM.txCompat.emit('playerHealed', { target = tid, author = adminName })
                ZDM.txCompat.emit('healedPlayer', { id = tid })
            end
            TriggerClientEvent('zd:client:notify', src, '已治疗/复活目标玩家')
        elseif action == 'armor' then
            ZDM.lib.fillArmour(tid)
            TriggerClientEvent('zd:client:notify', src, '已补满目标玩家护甲')
        elseif action == 'give_vehicle' then
            local payload = type(extraPayload) == 'table' and extraPayload or {}
            local modelName = tostring(payload.model or ''):gsub('%s+', '')
            if modelName == '' then
                TriggerClientEvent('zd:client:notify', src, '载具模型名不能为空')
                return
            end
            local plate = tostring(payload.plate or ''):upper():gsub('[^%w]', ''):sub(1, 8)
            local ident, displayName = ZDM.lib.resolveIdentity(tid)
            displayName = tostring(displayName or '')
            ZDM.post('/garage-give', {
                identifier = tostring(ident or ''),
                license = GetPlayerIdentifierByType(tid, 'license') or '',
                model = modelName,
                plate = plate,
                admin = adminName,
                player_id = tid,
                player_name = displayName
            }, function(code, body)
                local ok, data = pcall(json.decode, body or '{}')
                if ok and type(data) == 'table' then
                    local finalPlate = tostring(data.plate or '')
                    if data.ok and (code == 200 or code == 201) then
                        TriggerClientEvent('zd:client:notify', src, ('已为 %s [%d] 发放载具 %s（车牌 %s），已存入车库')
                            :format(displayName ~= '' and displayName or '玩家', tid, modelName, finalPlate ~= '' and finalPlate or plate))
                        return
                    end
                    TriggerClientEvent('zd:client:notify', src, tostring(data.error or '发车失败'))
                    return
                end
                TriggerClientEvent('zd:client:notify', src, '发车失败：面板未响应（' .. tostring(code) .. '）')
            end)
        elseif action == 'freeze' then
            local key = tostring(tid)
            local nextFrozen = not STATE.frozenPlayers[key]
            STATE.frozenPlayers[key] = nextFrozen or nil
            local lic = GetPlayerIdentifierByType(tid, 'license') or ''
            if lic ~= '' then
                STATE.frozenLicenses[lic] = nextFrozen or nil
                if ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
            end
            if not nextFrozen then
                if STATE.globalFrozen then
                    local changed = false
                    for k, v in pairs(STATE.frozenPlayers) do
                        if v and k ~= key then
                            local oid = tonumber(k)
                            local olic = oid and GetPlayerIdentifierByType and (GetPlayerIdentifierByType(oid, 'license') or '') or ''
                            if olic ~= '' and not STATE.frozenLicenses[olic] then
                                STATE.frozenLicenses[olic] = true
                                changed = true
                            end
                        end
                    end
                    if changed and ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
                end
                STATE.globalFrozen = false
                if ZDM.saveGlobalFrozen then ZDM.saveGlobalFrozen() end
            end
            TriggerClientEvent('zd_monitor:clientAction', tid, nextFrozen and 'freeze' or 'unfreeze')
            ZDM.post('/player-action', {
                action = nextFrozen and 'freeze' or 'unfreeze',
                license = lic,
                player_name = GetPlayerName(tid) or ('Player_' .. tostring(tid)),
                admin = adminName
            })
            TriggerClientEvent('zd:client:notify', src, nextFrozen and '已冻结目标玩家' or '已解除冻结')
        elseif action == 'spectate' then
            if tid == src then
                TriggerClientEvent('zd:client:notify', src, '不能观战自己')
                return
            end
            local tPed = GetPlayerPed(tid)
            if tPed ~= 0 then
                local c = GetEntityCoords(tPed)
                TriggerClientEvent('zd:client:spectate', src, tid, c.x, c.y, c.z)
            end
        elseif action == 'warn' then
            local license = GetPlayerIdentifierByType(tid, 'license') or ''
            local targetName = GetPlayerName(tid) or ('Player_' .. tostring(tid))
            local reason = tostring(extra or '请遵守服务器规则')
            ZDM.post('/player-action', {
                action = 'warn',
                license = license,
                player_name = targetName,
                admin = adminName,
                reason = reason
            }, function(code)
                if code ~= 200 then
                    TriggerClientEvent('zd:client:notify', src, '^1警告记录保存失败 (HTTP ' .. tostring(code) .. ')，已取消发放')
                    return
                end
                TriggerClientEvent('zd:client:warn', tid, adminName, reason)
                if ZDM.txCompat and ZDM.txCompat.emit then
                    ZDM.txCompat.emit('playerWarned', {
                        target = tid,
                        targetNetId = tid,
                        targetIds = (GetPlayerIdentifiers and GetPlayerIdentifiers(tid)) or {},
                        targetName = targetName,
                        author = adminName,
                        reason = reason,
                        actionId = 'ZD-WARN-' .. tostring(os.time())
                    })
                end
            end)
        elseif action == 'kick' then
            local license = GetPlayerIdentifierByType(tid, 'license') or ''
            local targetName = GetPlayerName(tid) or ('Player_' .. tostring(tid))
            local reason = tostring(extra or '无原因')
            ZDM.post('/player-action', {
                action = 'kick',
                license = license,
                player_name = targetName,
                admin = adminName,
                reason = reason
            }, function(code)
                if code ~= 200 then
                    TriggerClientEvent('zd:client:notify', src, '^1踢出记录保存失败 (HTTP ' .. tostring(code) .. ')，已取消执行')
                    return
                end
                local dropMsg = '[ZDAdmin] 您已被管理员 ' .. adminName .. ' 踢出: ' .. reason
                if ZDM.txCompat and ZDM.txCompat.emit then
                    ZDM.txCompat.emit('playerKicked', {
                        target = tid,
                        author = adminName,
                        reason = reason,
                        dropMessage = dropMsg
                    })
                end
                DropPlayer(tid, dropMsg)
            end)
        elseif action == 'ban' or action == 'tempban' then
            local license = GetPlayerIdentifierByType(tid, 'license') or ''
            local targetName = GetPlayerName(tid) or ('Player_' .. tostring(tid))
            local reason = tostring(extra or '管理员游戏内封禁')
            local dur = tonumber(durationMinutes) or 0
            if action == 'tempban' and dur <= 0 then
                dur = 60
            end
            ZDM.post('/player-action', {
                action = action,
                license = license,
                target_net_id = tid,
                player_name = targetName,
                admin = adminName,
                reason = reason,
                duration_minutes = dur
            }, function(code)
                if code ~= 200 then
                    TriggerClientEvent('zd:client:notify', src, '^1封禁记录保存失败 (HTTP ' .. tostring(code) .. ')，已取消执行')
                    return
                end
                if action == 'tempban' then
                    DropPlayer(tid, ('[ZDAdmin] 您已被管理员 %s 临时封禁 %d 分钟: %s'):format(adminName, dur, reason))
                    TriggerClientEvent('zd:client:notify', src, ('已临时封禁 %s (%d 分钟)'):format(targetName, dur))
                else
                    DropPlayer(tid, '[ZDAdmin] 您已被管理员 ' .. adminName .. ' 永久封禁: ' .. reason)
                    TriggerClientEvent('zd:client:notify', src, '已永久封禁 ' .. targetName)
                end
            end)
        else
            if not MENU_DISPATCH_ACTIONS[action] then
                TriggerClientEvent('zd:client:notify', src, '不支持的菜单动作: ' .. tostring(action))
                return
            end
            -- 菜单里没有专门实现的动作，统一交给面板动作通道（过滤保留字段）
            local payload = {}
            if type(extraPayload) == 'table' then
                for k, v in pairs(extraPayload) do
                    local lk = tostring(k):lower()
                    if lk ~= 'action' and lk ~= 'server_id' and lk ~= 'source' and lk ~= 'identifier' and lk ~= 'author' and lk ~= 'admin' then
                        payload[k] = v
                    end
                end
            end
            payload.action = action
            payload.server_id = tid
            payload.source = tid
            payload.identifier = GetPlayerIdentifierByType(tid, 'license') or ''
            payload.author = adminName
            payload.admin = adminName
            ZDM.dispatchAction(function(ok, msg)
                if ok and (action == 'godmode' or action == 'ungodmode' or action == 'unfreeze') then
                    ZDM.post('/player-action', {
                        action = action,
                        license = payload.identifier,
                        player_name = GetPlayerName(tid) or ('Player_' .. tostring(tid)),
                        admin = adminName
                    })
                end
                if msg and msg ~= '' then
                    TriggerClientEvent('zd:client:notify', src, msg)
                elseif not ok then
                    TriggerClientEvent('zd:client:notify', src, '操作执行失败')
                end
            end, payload)
        end
    end)
end)

RegisterNetEvent('zd:server:getPlayerCoords', function(targetId, withHeading)
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        if not allowed then return end
        if not hasPermission(perms, 'players:view') then
            TriggerClientEvent('zd:client:notify', src, '权限不足，无法读取玩家坐标')
            return
        end
        local tid = tonumber(targetId)
        if not tid or tid <= 0 then
            TriggerClientEvent('zd:client:notify', src, '无效的玩家 ID')
            return
        end
        local tPed = GetPlayerPed(tid)
        if not tPed or tPed == 0 then
            TriggerClientEvent('zd:client:notify', src, '目标玩家不在线或实体未就绪')
            return
        end
        local c = GetEntityCoords(tPed)
        local h = GetEntityHeading(tPed)
        local formatted = withHeading
            and string.format('%.2f, %.2f, %.2f, %.2f', c.x, c.y, c.z, h)
            or string.format('%.2f, %.2f, %.2f', c.x, c.y, c.z)
        TriggerClientEvent('zd:client:copyText', src, formatted, ('已复制玩家 #%d 坐标: %s'):format(tid, formatted))
    end)
end)
