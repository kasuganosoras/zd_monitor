if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 游戏内快捷菜单（menu）

    负责：权限校验、菜单事件（打开菜单/刷新在线列表/自我治疗/玩家动作）、控制台广播命令。
    注意：新增 ACTION_PERMS 里的动作名时，如果这个动作要由面板执行，
    还需要在 server/modules/actions.lua 里实现对应分支。
]]

local STATE = ZDM.state
local PLAYERS_PERMS = {
    announce = { 'settings:edit', 'server:chat' },
    healAll = 'players:edit',
    clearArea = { 'players:edit', 'settings:edit' },
    ['goto'] = 'players:view',
    spectate = 'players:view',
    bring = 'players:edit',
    warn = 'players:ban',
    kick = 'players:ban',
    ban = 'players:ban',
    tempban = 'players:ban',
    give_money = 'players:edit',
    take_money = 'players:edit',
    give_account = 'players:edit',
    take_account = 'players:edit',
    give_item = 'players:inventory',
    take_item = 'players:inventory',
    revive = 'players:edit',
    heal = 'players:edit',
    armor = 'players:edit',
    kill = 'players:edit',
    freeze = 'players:edit',
    unfreeze = 'players:edit',
    godmode = 'players:edit',
    ungodmode = 'players:edit',
    repair_vehicle = 'players:edit',
    explode_vehicle = 'players:edit',
    delete_vehicle = 'players:edit',
    skip_wechat = 'players:edit',
    clear_wechat = 'players:edit',
    skip_tut = 'players:edit',
    force_tut = 'players:edit',
    reset_tut = 'players:edit',
    set_status = 'players:edit'
}
ZDM.ACTION_PERMS = PLAYERS_PERMS

local function hasPermission(perms, required)
    if not required or required == '' then return true end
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

RegisterNetEvent('zd:server:checkSelfToggles', function()
    local src = source
    checkAdminAccess(src, function(allowed, perms)
        TriggerClientEvent('zd:client:applySavedToggles', src, allowed == true, perms or {})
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
    checkAdminAccess(src, function(allowed)
        if not allowed then return end
        ZDM.lib.reviveOrHealTarget(src)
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
            TriggerClientEvent('zd:client:notify', src, '全服公告已发送')
            return
        elseif action == 'healAll' then
            for _, pid in ipairs(GetPlayers()) do
                ZDM.lib.reviveOrHealTarget(tonumber(pid))
            end
            TriggerClientEvent('zd:client:notify', src, '已治疗并复活全服在线玩家')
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
            TriggerClientEvent('zd:client:notify', src, '已治疗/复活目标玩家')
        elseif action == 'armor' then
            ZDM.lib.fillArmour(tid)
            TriggerClientEvent('zd:client:notify', src, '已补满目标玩家护甲')
        elseif action == 'freeze' then
            STATE.frozenPlayers[tid] = not STATE.frozenPlayers[tid]
            TriggerClientEvent('zd:client:freeze', tid, STATE.frozenPlayers[tid])
            TriggerClientEvent('zd:client:notify', src, STATE.frozenPlayers[tid] and '已冻结目标玩家' or '已解除冻结')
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
            TriggerClientEvent('zd:client:warn', tid, adminName, tostring(extra or '请遵守服务器规则'))
        elseif action == 'kick' then
            DropPlayer(tid, '[ZDAdmin] 您已被管理员 ' .. adminName .. ' 踢出: ' .. tostring(extra or '无原因'))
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
                player_name = targetName,
                admin = adminName,
                reason = reason,
                duration_minutes = dur
            })
            if action == 'tempban' then
                DropPlayer(tid, ('[ZDAdmin] 您已被管理员 %s 临时封禁 %d 分钟: %s'):format(adminName, dur, reason))
                TriggerClientEvent('zd:client:notify', src, ('已临时封禁 %s (%d 分钟)'):format(targetName, dur))
            else
                DropPlayer(tid, '[ZDAdmin] 您已被管理员 ' .. adminName .. ' 永久封禁: ' .. reason)
                TriggerClientEvent('zd:client:notify', src, '已永久封禁 ' .. targetName)
            end
        else
            -- 菜单里没有专门实现的动作，统一交给面板动作通道
            local payload = type(extraPayload) == 'table' and extraPayload or {}
            payload.action = action
            payload.server_id = tid
            payload.source = tid
            if not payload.identifier or payload.identifier == '' then
                payload.identifier = GetPlayerIdentifierByType(tid, 'license') or ''
            end
            ZDM.dispatchAction(function(ok, msg)
                if msg and msg ~= '' then
                    TriggerClientEvent('zd:client:notify', src, msg)
                elseif not ok then
                    TriggerClientEvent('zd:client:notify', src, '操作执行失败')
                end
            end, payload)
        end
    end)
end)
