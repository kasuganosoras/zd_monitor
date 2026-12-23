if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 面板动作执行器（actions）

    面板通过 /action-poll 下发的动作都在这里落地：改钱、改物品、传送、截图、聊天、执行命令等。
    这是「面板 → 游戏」的唯一执行入口，改完 refresh + restart zd_monitor 生效。

    约定：每个分支都必须调用 replyAction(reqId, ok, message)，否则面板会一直等到超时。
]]

local fw = ZDM.fw
local getCore = fw.getCore
local getESX = fw.getESX
local getQB = fw.getQB
local getQBPlayer = fw.getQBPlayer
local replyAction = ZDM.reply

-- 这两个能力由其它模块提供，调用时再取，避免依赖加载顺序
local function reviveOrHealTarget(tid)
    return ZDM.lib.reviveOrHealTarget(tid)
end

local function flushTxLogs()
    local fn = ZDM.lib.flushTxLogs
    if fn then fn() end
end

-- 将各框架/背包资源的物品数据统一归一化为 { [物品名] = 数量 }
-- 兼容：槽位索引表（ox_inventory / ESX 数组 -> { [slot] = { name, count } }）、
-- 物品名表（{ bread = 5 } 或 { bread = { amount = 5 } }）。
local function buildInventoryMap(inv)
    local out = {}
    if type(inv) ~= 'table' then return out end
    for k, v in pairs(inv) do
        local name, cnt
        if type(v) == 'table' then
            if type(v.name) == 'string' and v.name ~= '' then
                name = v.name
            elseif type(k) == 'string' and k ~= '' and tonumber(k) == nil then
                name = k
            end
            cnt = tonumber(v.count or v.amount or v.Count or v.Amount) or 0
        elseif type(k) == 'string' and k ~= '' and tonumber(k) == nil then
            name = k
            cnt = tonumber(v) or 0
        end
        if name and cnt > 0 then
            out[name] = (out[name] or 0) + math.floor(cnt)
        end
    end
    return out
end

local function doesSourceMatchIdentifier(src, identifier)
    if not src or not DoesPlayerExist(src) then return false end
    if not identifier or identifier == '' then return true end
    local normTarget = identifier:gsub('^char%d+:', ''):gsub('^license:', '')
    local esx = getESX()
    if esx and esx.GetPlayerFromId then
        local okE, xPlayer = pcall(esx.GetPlayerFromId, src)
        if okE and xPlayer and xPlayer.identifier then
            local xId = tostring(xPlayer.identifier)
            if xId == identifier or (normTarget ~= '' and xId:gsub('^char%d+:', ''):gsub('^license:', '') == normTarget) then
                return true
            end
        end
    end
    local lic = GetPlayerIdentifierByType and GetPlayerIdentifierByType(src, 'license') or nil
    if lic and (lic == identifier or lic:gsub('^license:', '') == normTarget) then
        return true
    end
    if GetPlayerIdentifiers then
        for _, pid in ipairs(GetPlayerIdentifiers(src)) do
            if pid == identifier or (normTarget ~= '' and pid:gsub('^[^:]+:', '') == normTarget) then
                return true
            end
        end
    end
    local qbp = getQBPlayer(src)
    if qbp and qbp.PlayerData and tostring(qbp.PlayerData.citizenid or '') == identifier then
        return true
    end
    return false
end

local function findOnlineSource(identifier, hintId)
    if hintId and tonumber(hintId) then
        local h = tonumber(hintId)
        if DoesPlayerExist(h) and doesSourceMatchIdentifier(h, identifier) then
            return h
        end
    end
    if not identifier or identifier == '' then
        return nil
    end
    local esx = getESX()
    if esx and esx.GetPlayerFromIdentifier then
        local okE, xPlayer = pcall(esx.GetPlayerFromIdentifier, identifier)
        if okE and xPlayer and xPlayer.source and DoesPlayerExist(tonumber(xPlayer.source)) then
            return tonumber(xPlayer.source)
        end
    end
    local normTarget = identifier:gsub('^char%d+:', ''):gsub('^license:', '')
    for _, rawId in ipairs(GetPlayers()) do
        local src = tonumber(rawId)
        local lic = GetPlayerIdentifierByType and GetPlayerIdentifierByType(src, 'license') or nil
        if lic and (lic == identifier or lic:gsub('^license:', '') == normTarget) then
            return src
        end
        if GetPlayerIdentifiers then
            for _, pid in ipairs(GetPlayerIdentifiers(src)) do
                if pid == identifier or (normTarget ~= '' and pid:gsub('^[^:]+:', '') == normTarget) then
                    return src
                end
            end
        end
        local qbp = getQBPlayer(src)
        if qbp and qbp.PlayerData and tostring(qbp.PlayerData.citizenid or '') == identifier then
            return src
        end
    end
    return nil
end

local PLAYER_ALLOWED_ACTIONS = {
    kick = true,
    warn = true,
    give_item = true,
    take_item = true,
    give_money = true,
    take_money = true,
    give_account = true,
    take_account = true,
    set_status = true,
    add_status = true,
    remove_status = true,
    skip_wechat = true,
    clear_wechat = true,
    skip_tut = true,
    force_tut = true,
    reset_tut = true,
    teleport_coords = true,
    teleport_player = true,
    revive = true,
    heal = true,
    armor = true,
    kill = true,
    freeze = true,
    unfreeze = true,
    godmode = true,
    ungodmode = true,
    screenshot = true,
    repair_vehicle = true,
    explode_vehicle = true,
    delete_vehicle = true,
    notify = true,
    sync_player = true,
    sync_inventory = true,
    get_inventory = true,
}

local function isSafeCommandArg(s)
    return type(s) == 'string' and s ~= '' and s:match('^[A-Za-z0-9_:%.-]+$') ~= nil
end

function ZDM.actions.handle(reqId, data)
    local action = tostring(data and data.action or '')
    if data and data._player_only == true and not PLAYER_ALLOWED_ACTIONS[action] then
        return replyAction(reqId, false, '禁止通过玩家动作入口执行该操作: ' .. action)
    end
    local identifier = tostring(data and data.identifier or '')
    local src = findOnlineSource(identifier, data and (data.server_id or data.source))
    local core = getCore()
    local esx = getESX()
    local xp = nil
    if src and esx and esx.GetPlayerFromId then
        local okX, resX = pcall(esx.GetPlayerFromId, src)
        if okX then xp = resX end
    end
    local qbp, isQbx = nil, false
    local qbObj = nil
    -- 不再因为 zerodream_core 存在就跳过 QB 解析：core 可能只是桥接层，
    -- 它没实现的动作（例如 set_status、get_jobs、SetJob）仍需要原生框架对象。
    -- 即使当前没有 src（如 get_jobs 面板级动作），也需要先探测 QB 框架类型。
    if not xp then
        local qbDetected, qbIsQbx = getQB()
        qbObj = qbDetected
        isQbx = qbIsQbx == true
        if src then
            local qbPlayer, qbPlayerIsQbx = getQBPlayer(src)
            qbp = qbPlayer
            if qbPlayerIsQbx then isQbx = true end
        end
    end

    if action == 'send_chat' then
        local msg = tostring(data and data.message or '')
        local sender = tostring(data and data.sender or 'System')
        if msg == '' then return replyAction(reqId, false, '消息不能为空') end
        local customCfg = ZDM.state and ZDM.state.chatAdapter
        if type(customCfg) == 'table' and customCfg.enabled and tostring(customCfg.send_event or '') ~= '' and tostring(customCfg.send_args_template or '') ~= '' then
            local okTpl, tplArgs = pcall(json.decode, tostring(customCfg.send_args_template))
            if okTpl and type(tplArgs) == 'table' then
                local nowUnix = os.time()
                local isAdmin = (identifier == '')
                local identVal = identifier ~= '' and identifier or ('admin_' .. sender)
                local function renderNode(v)
                    if type(v) == 'string' then
                        if v == '{{timestamp}}' then return nowUnix end
                        if v == '{{is_admin}}' then return isAdmin end
                        local s = v:gsub('{{message}}', function() return msg end)
                            :gsub('{{sender}}', function() return sender end)
                            :gsub('{{identifier}}', function() return identVal end)
                            :gsub('{{timestamp}}', function() return tostring(nowUnix) end)
                        return s
                    elseif type(v) == 'table' then
                        local out = {}
                        for k, val in pairs(v) do
                            out[k] = renderNode(val)
                        end
                        return out
                    end
                    return v
                end
                local rendered = renderNode(tplArgs)
                local okEmit, errEmit = pcall(TriggerClientEvent, tostring(customCfg.send_event), -1, table.unpack(rendered))
                if not okEmit then
                    return replyAction(reqId, false, '发送自定义聊天事件失败: ' .. tostring(errEmit))
                end
                if ZDM.txCompat and ZDM.txCompat.emit then
                    if identifier == '' then
                        ZDM.txCompat.emit('announcement', { author = sender, message = msg })
                    elseif src then
                        ZDM.txCompat.emit('playerDirectMessage', { target = src, author = sender, message = msg })
                    end
                end
                return replyAction(reqId, true, 'ok')
            end
        end
        if GetResourceState('ice_chatV2') == 'started' or GetResourceState('ice_chat') == 'started' then
            local senderId = 0
            local resolvedOnline = identifier ~= '' and findOnlineSource(identifier) or nil
            if resolvedOnline then senderId = resolvedOnline end
            TriggerClientEvent('ice_chat:receiveMessage', -1, {
                sender = {
                    signature = '',
                    titleText = identifier == '' and '管理员' or '',
                    isAdmin = identifier == '',
                    identifier = identifier ~= '' and identifier or ('admin_' .. sender),
                    name = sender,
                    avatar = '',
                    jobName = identifier == '' and 'admin' or '',
                    id = senderId,
                    avatarFrame = 'none',
                    titleColor = 'white',
                    hasCouple = false,
                    titleFrame = 'none',
                    job = identifier == '' and '管理员' or '',
                    joinLeaveStyle = 'none',
                    bubbleSticker = 'none',
                    signatureBg = 'none',
                    nameColor = 'white',
                    bubbleStyle = 'default'
                },
                timestamp = os.time(),
                content = msg,
                type = 'global',
                mentions = {}
            })
        elseif GetResourceState('zerodream_chats') == 'started' then
            if identifier ~= '' then
                TriggerClientEvent('chat:addMessage', -1, {
                    color = { 56, 189, 248 },
                    multiline = true,
                    args = { msg }
                }, identifier, sender, nil, 0)
            else
                TriggerClientEvent('chat:addMessage', -1, {
                    color = { 56, 189, 248 },
                    multiline = true,
                    args = { msg }
                }, 'admin_' .. sender, sender, { name = 'admin', label = '管理员' }, 0)
            end
        else
            local prefix = identifier ~= '' and sender or ('[管理员 %s]'):format(sender)
            TriggerClientEvent('chat:addMessage', -1, {
                color = { 56, 189, 248 },
                multiline = true,
                args = { prefix, msg }
            })
        end
        if ZDM.txCompat and ZDM.txCompat.emit then
            if identifier == '' then
                ZDM.txCompat.emit('announcement', { author = sender, message = msg })
            elseif src then
                ZDM.txCompat.emit('playerDirectMessage', { target = src, author = sender, message = msg })
            end
        end
        return replyAction(reqId, true, 'ok')
    elseif action == 'get_resources_state' then
        return replyAction(reqId, true, json.encode(ZDM.collectResources()))
    elseif action == 'get_world_info' then
        local provider = ZDM.lib.getTimeProvider()
        if not provider then
            return replyAction(reqId, false, '未检测到 renewed-weathersync / cd_easytime / zerodream_weather')
        end
        local info = ZDM.lib.getWorldInfo() or {}
        return replyAction(reqId, true, json.encode({
            provider = provider,
            hour = tonumber(info.hour) or 0,
            minute = tonumber(info.minute) or 0,
            weather = tostring(info.weather or ''):lower(),
            frozen = info.frozen == true,
            weatherTypes = ZDM.lib.weatherCatalog()
        }))
    elseif action == 'set_world_time' then
        local hour = tonumber(data and data.hour)
        local minute = tonumber(data and data.minute) or 0
        if not hour or hour < 0 or hour > 23 or minute < 0 or minute > 59 then
            return replyAction(reqId, false, '时间格式无效：小时 0-23，分钟 0-59')
        end
        local ok, err = ZDM.lib.applyWorldTime(math.floor(hour), math.floor(minute))
        if not ok then
            return replyAction(reqId, false, '设置时间失败: ' .. tostring(err))
        end
        return replyAction(reqId, true, ('已设置时间为 %02d:%02d'):format(math.floor(hour), math.floor(minute)))
    elseif action == 'set_world_weather' then
        local weather = ZDM.lib.canonicalWeather(tostring(data and data.weather or ''))
        if not weather then
            return replyAction(reqId, false, '未知天气类型')
        end
        local ok, err = ZDM.lib.applyWorldWeather(weather)
        if not ok then
            return replyAction(reqId, false, '设置天气失败: ' .. tostring(err))
        end
        return replyAction(reqId, true, '已切换天气为 ' .. weather)
    elseif action == 'skip_wechat' then
        if not isSafeCommandArg(identifier) then return replyAction(reqId, false, '无效的玩家识别码') end
        ExecuteCommand('skipbind ' .. identifier)
        return replyAction(reqId, true, '已跳过微信绑定')
    elseif action == 'clear_wechat' then
        if not isSafeCommandArg(identifier) then return replyAction(reqId, false, '无效的玩家识别码') end
        ExecuteCommand('clearbind ' .. identifier)
        return replyAction(reqId, true, '已清除微信绑定')
    elseif action == 'get_jobs' then
        local jobsOut = {}
        local gangsOut = {}
        local rawJobs = nil
        local rawGangs = nil
        if esx and esx.GetJobs then
            local ok, res = pcall(esx.GetJobs)
            if ok and type(res) == 'table' then rawJobs = res end
        elseif qbObj and isQbx then
            local okJ, resJ = pcall(function() return exports.qbx_core:GetJobs() end)
            if okJ and type(resJ) == 'table' then rawJobs = resJ end
            local okG, resG = pcall(function() return exports.qbx_core:GetGangs() end)
            if okG and type(resG) == 'table' then rawGangs = resG end
        elseif qbObj and type(qbObj.Shared) == 'table' then
            if type(qbObj.Shared.Jobs) == 'table' then rawJobs = qbObj.Shared.Jobs end
            if type(qbObj.Shared.Gangs) == 'table' then rawGangs = qbObj.Shared.Gangs end
        end

        local function collectMap(raw, target)
            if type(raw) ~= 'table' then return end
            for k, v in pairs(raw) do
                if type(v) == 'table' then
                    local grades = {}
                    if type(v.grades) == 'table' then
                        for gk, gv in pairs(v.grades) do
                            local gNum = tonumber(gk)
                            if gNum ~= nil and type(gv) == 'table' then
                                grades[#grades + 1] = {
                                    grade = math.floor(gNum),
                                    name = tostring(gv.name or gv.label or gk),
                                    label = tostring(gv.label or gv.name or gk),
                                }
                            end
                        end
                        table.sort(grades, function(a, b) return a.grade < b.grade end)
                    end
                    target[#target + 1] = {
                        name = tostring(k),
                        label = tostring(v.label or k),
                        grades = grades,
                    }
                end
            end
            table.sort(target, function(a, b) return a.name < b.name end)
        end

        collectMap(rawJobs, jobsOut)
        collectMap(rawGangs, gangsOut)
        return replyAction(reqId, true, 'ok', { jobs = jobsOut, gangs = gangsOut })
    elseif action == 'set_vehicle_storage' then
        local plate = tostring(data and data.plate or '')
        local compartment = tostring(data and data.compartment or 'trunk')
        local items = type(data and data.items) == 'table' and data.items or {}
        if plate == '' then return replyAction(reqId, false, '缺少车牌号') end

        if GetResourceState('zerodream_inventory') == 'started' and core and core.Vehicles and core.Vehicles.SetExtra then
            local okV, errV = pcall(core.Vehicles.SetExtra, plate, 'zerodream_inventory:slots', items)
            if not okV then
                return replyAction(reqId, false, '同步 ZeroDream 车辆存储失败: ' .. tostring(errV))
            end
            return replyAction(reqId, true, '已实时同步车辆后备箱')
        elseif GetResourceState('ox_inventory') == 'started' then
            local prefix = (compartment == 'glovebox') and 'glove' or 'trunk'
            local invId = prefix .. plate
            local okG, inv = pcall(function() return exports.ox_inventory:GetInventory(invId, false) end)
            if okG and inv then
                pcall(function() exports.ox_inventory:ClearInventory(invId) end)
                for _, it in ipairs(items) do
                    if type(it) == 'table' and it.name and tonumber(it.count) and tonumber(it.count) > 0 then
                        pcall(function()
                            exports.ox_inventory:AddItem(invId, tostring(it.name), math.floor(tonumber(it.count)), it.metadata, tonumber(it.slot))
                        end)
                    end
                end
                return replyAction(reqId, true, '已实时同步 ox_inventory 车辆存储')
            end
            return replyAction(reqId, true, '已写入数据库（车辆当前未在游戏内打开）')
        end
        return replyAction(reqId, true, '已写入数据库')
    elseif action == 'tx_event' then
        local evName = tostring(data and data.event or '')
        local payload = (type(data and data.payload) == 'table') and data.payload or {}
        if evName == '' then
            return replyAction(reqId, false, 'txAdmin 事件名不能为空')
        end
        if ZDM.txCompat and ZDM.txCompat.emit then
            ZDM.txCompat.emit(evName, payload)
        end
        return replyAction(reqId, true, 'ok')
    elseif action == 'set_check_join_policy' then
        if ZDM.setCheckJoinPolicy then
            ZDM.setCheckJoinPolicy(data and data.fail_closed, data and data.timeout_ms)
        end
        return replyAction(reqId, true, 'ok')
    elseif action == 'set_ticket_enabled' then
        local enabled = data and (data.enabled == true or data.enabled == 'true') or false
        pcall(SetConvar, 'zdAdmin-ticketEnabled', enabled and 'true' or 'false')
        TriggerClientEvent('zd:client:ticketEnabledChanged', -1, enabled)
        return replyAction(reqId, true, 'ok')
    elseif action == 'set_chat_adapter' then
        if ZDM.applyChatAdapterConfig then
            ZDM.applyChatAdapterConfig(data and data.config)
        end
        return replyAction(reqId, true, 'ok')
    elseif action == 'get_server_action_caps' then
        local caps = (ZDM.lib and ZDM.lib.menuCapabilities and ZDM.lib.menuCapabilities()) or {}
        return replyAction(reqId, true, json.encode({
            weather = caps.weather == true,
            time = caps.time == true,
            weather_types = caps.weatherTypes or {},
            time_info = caps.timeInfo or {},
            global_frozen = ZDM.state.globalFrozen == true,
        }))
    elseif action == 'refresh_admin_perms' then
        TriggerClientEvent('zd:client:refreshAdminPermissions', -1)
        return replyAction(reqId, true, 'ok')
    elseif action == 'announce_all' then
        local msg = tostring(data and data.message or ''):gsub('^%s+', ''):gsub('%s+$', '')
        if msg == '' then
            return replyAction(reqId, false, '公告内容不能为空')
        end
        local author = tostring(data and data.author or 'ADMIN')
        TriggerClientEvent('zd:client:announce', -1, author, msg)
        if ZDM.txCompat and ZDM.txCompat.emit then
            ZDM.txCompat.emit('announcement', {
                author = author,
                message = msg,
            })
        end
        return replyAction(reqId, true, '已发送全局公告')
    elseif action == 'revive_all' then
        local cnt = 0
        for _, pid in ipairs(GetPlayers()) do
            local tid = tonumber(pid)
            if tid and ZDM.lib and ZDM.lib.reviveOrHealTarget then
                pcall(ZDM.lib.reviveOrHealTarget, tid)
                cnt = cnt + 1
            end
        end
        return replyAction(reqId, true, ('已为 %d 名在线玩家执行复活'):format(cnt))
    elseif action == 'kick_all' then
        local reason = tostring(data and data.reason or '服务器维护，管理员已踢出所有玩家')
        if reason == '' then reason = '服务器维护，管理员已踢出所有玩家' end
        local cnt = 0
        for _, pid in ipairs(GetPlayers()) do
            local tid = tonumber(pid)
            if tid then
                DropPlayer(tid, reason)
                cnt = cnt + 1
            end
        end
        return replyAction(reqId, true, ('已踢出 %d 名在线玩家'):format(cnt))
    elseif action == 'freeze_all' or action == 'unfreeze_all' then
        local isFreeze = (action == 'freeze_all')
        ZDM.state.globalFrozen = isFreeze
        if not isFreeze then
            ZDM.state.frozenPlayers = {}
            ZDM.state.frozenLicenses = {}
            if ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
        end
        if ZDM.saveGlobalFrozen then ZDM.saveGlobalFrozen() end
        local cnt = 0
        local licChanged = false
        for _, pid in ipairs(GetPlayers()) do
            local tid = tonumber(pid)
            if tid then
                ZDM.state.frozenPlayers[tostring(tid)] = isFreeze or nil
                if isFreeze and GetPlayerIdentifierByType then
                    local lic = GetPlayerIdentifierByType(tid, 'license') or ''
                    if lic ~= '' and not ZDM.state.frozenLicenses[lic] then
                        ZDM.state.frozenLicenses[lic] = true
                        licChanged = true
                    end
                end
                TriggerClientEvent('zd_monitor:clientAction', tid, isFreeze and 'freeze' or 'unfreeze')
                cnt = cnt + 1
            end
        end
        if licChanged and ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
        return replyAction(reqId, true, ('已%s %d 名在线玩家'):format(isFreeze and '冻结' or '解冻', cnt))
    elseif action == 'delete_all_vehicles' then
        local cnt = 0
        if GetAllVehicles then
            for _, veh in ipairs(GetAllVehicles()) do
                if veh ~= 0 and DoesEntityExist(veh) then
                    DeleteEntity(veh)
                    cnt = cnt + 1
                end
            end
        end
        return replyAction(reqId, true, ('已清理 %d 辆载具'):format(cnt))
    elseif action == 'delete_all_peds' then
        local cnt = 0
        if GetAllPeds then
            for _, ped in ipairs(GetAllPeds()) do
                if ped ~= 0 and DoesEntityExist(ped) and not (IsPedAPlayer and IsPedAPlayer(ped)) then
                    DeleteEntity(ped)
                    cnt = cnt + 1
                end
            end
        end
        return replyAction(reqId, true, ('已清理 %d 个行人 NPC'):format(cnt))
    elseif action == 'delete_all_objects' then
        local cnt = 0
        if GetAllObjects then
            for _, obj in ipairs(GetAllObjects()) do
                if obj ~= 0 and DoesEntityExist(obj) then
                    DeleteEntity(obj)
                    cnt = cnt + 1
                end
            end
        end
        return replyAction(reqId, true, ('已清理 %d 个道具物体'):format(cnt))
    end

    if not src then
        return replyAction(reqId, false, '玩家当前不在线')
    end

    if action == 'sync_player' then
        local function normPos(p)
            if type(p) == 'table' and p.x ~= nil and p.y ~= nil and p.z ~= nil then
                return {
                    x = tonumber(p.x) or 0.0,
                    y = tonumber(p.y) or 0.0,
                    z = tonumber(p.z) or 0.0,
                    h = tonumber(p.h or p.w) or 0.0
                }
            end
            return nil
        end

        local function gradeLevelOf(raw)
            if type(raw) == 'table' then
                return tonumber(raw.level or raw.grade)
            end
            return tonumber(raw)
        end

        local function normalizeGrade(raw)
            local n = tonumber(raw)
            if not n then return 0 end
            return math.floor(n)
        end

        -- 原生 ESX 框架同步：zerodream_core 作为桥接层时，职业/权限组必须走 ESX 原生接口
        local function syncESXPlayer()
            local errors = {}

            if data.money ~= nil and xp.setAccountMoney then
                local okM, errM = pcall(xp.setAccountMoney, 'money', tonumber(data.money) or 0, 'admin_panel_edit')
                if not okM then
                    errors[#errors + 1] = '同步现金失败: ' .. tostring(errM)
                end
            end
            if data.bank ~= nil and xp.setAccountMoney then
                local okB, errB = pcall(xp.setAccountMoney, 'bank', tonumber(data.bank) or 0, 'admin_panel_edit')
                if not okB then
                    errors[#errors + 1] = '同步银行失败: ' .. tostring(errB)
                end
            end
            if data.black_money ~= nil and xp.setAccountMoney then
                local okBM, errBM = pcall(xp.setAccountMoney, 'black_money', tonumber(data.black_money) or 0, 'admin_panel_edit')
                if not okBM then
                    errors[#errors + 1] = '同步黑钱失败: ' .. tostring(errBM)
                end
            end

            if data.job ~= nil then
                local jobName = tostring(data.job)
                local gradeNum = normalizeGrade(data.job_grade)
                if jobName == '' then
                    errors[#errors + 1] = '职业名称不能为空'
                elseif type(xp.setJob) ~= 'function' then
                    errors[#errors + 1] = '当前 ESX 玩家对象不支持 setJob 接口'
                else
                    local function jobMatches()
                        if type(xp.job) ~= 'table' then return true end
                        if tostring(xp.job.name or '') ~= jobName then return false end
                        local curGrade = gradeLevelOf(xp.job.grade)
                        if curGrade == nil then return true end
                        return math.floor(curGrade) == gradeNum
                    end
                    local okJ, errJ = pcall(xp.setJob, jobName, gradeNum)
                    if not okJ or not jobMatches() then
                        local firstErr = okJ and '职业状态未变化' or tostring(errJ)
                        local okJ2, errJ2 = pcall(xp.setJob, jobName, tostring(gradeNum))
                        if not okJ2 or not jobMatches() then
                            local secondErr = okJ2 and '职业状态未变化' or tostring(errJ2)
                            ZDM.log(('^3[sync_player] ESX setJob(%s, %d) 失败: %s / %s^7'):format(jobName, gradeNum, firstErr, secondErr))
                            errors[#errors + 1] = ('修改 ESX 职业失败（%s 职级 %d）: %s'):format(jobName, gradeNum, firstErr)
                        end
                    end
                end
            end

            if data.group ~= nil and xp.setGroup then
                local okG, errG = pcall(xp.setGroup, tostring(data.group))
                if not okG then
                    errors[#errors + 1] = '同步权限组失败: ' .. tostring(errG)
                end
            end

            if core and core.Player and core.Player.SetExtra and type(data.extra) == 'table' then
                for ek, ev in pairs(data.extra) do
                    if ek ~= 'banReason' and ek ~= 'banExpire' and ek ~= 'banOperator' and ek ~= 'banLog' then
                        pcall(core.Player.SetExtra, src, tostring(ek), ev)
                    end
                end
            end

            local pos = normPos(data.position)
            if pos then
                if xp.setCoords then
                    pcall(xp.setCoords, pos)
                end
                TriggerClientEvent('zd_monitor:clientAction', src, 'teleport', pos)
            end

            SetTimeout(50, flushTxLogs)
            return errors
        end

        -- 原生 QBox / QBCore 框架同步
        local function syncQBPlayer()
            local errors = {}

            local function setMoney(mType, val)
                if isQbx then
                    local okCall, res = pcall(function() return exports.qbx_core:SetMoney(src, mType, val, 'admin_panel_edit') end)
                    if not okCall then return false, tostring(res) end
                    if res == false then return false, 'qbx_core SetMoney 返回 false' end
                    return true
                elseif qbp.Functions and qbp.Functions.SetMoney then
                    local okCall, res = pcall(qbp.Functions.SetMoney, mType, val, 'admin_panel_edit')
                    if not okCall then return false, tostring(res) end
                    if res == false then return false, 'Player.Functions.SetMoney 返回 false' end
                    return true
                end
                return false, '当前 QB 框架未提供 SetMoney 接口'
            end

            if data.cash ~= nil then
                local okM, errM = setMoney('cash', tonumber(data.cash) or 0)
                if not okM then errors[#errors + 1] = '同步现金失败: ' .. tostring(errM) end
            end
            if data.bank ~= nil then
                local okM, errM = setMoney('bank', tonumber(data.bank) or 0)
                if not okM then errors[#errors + 1] = '同步银行失败: ' .. tostring(errM) end
            end
            if data.crypto ~= nil then
                local okM, errM = setMoney('crypto', tonumber(data.crypto) or 0)
                if not okM then errors[#errors + 1] = '同步加密货币失败: ' .. tostring(errM) end
            end
            if type(data.accounts) == 'table' then
                for accKey, accVal in pairs(data.accounts) do
                    if accKey ~= 'cash' and accKey ~= 'bank' and accKey ~= 'crypto' then
                        local okM, errM = setMoney(tostring(accKey), tonumber(accVal) or 0)
                        if not okM then
                            errors[#errors + 1] = ('同步账户 %s 失败: %s'):format(tostring(accKey), tostring(errM))
                        end
                    end
                end
            end

            local function syncQBJobOrGang(kind, name, grade, kindLabel)
                local method = kind == 'job' and 'SetJob' or 'SetGang'
                local attempts = {}
                if isQbx then
                    if kind == 'job' then
                        attempts[#attempts + 1] = {
                            label = 'qbx_core:SetJob',
                            fn = function(g) return exports.qbx_core:SetJob(src, name, g) end
                        }
                    else
                        attempts[#attempts + 1] = {
                            label = 'qbx_core:SetGang',
                            fn = function(g) return exports.qbx_core:SetGang(src, name, g) end
                        }
                    end
                end
                if qbp.Functions then
                    if kind == 'job' and qbp.Functions.SetJob then
                        attempts[#attempts + 1] = {
                            label = 'Player.Functions.SetJob',
                            fn = function(g) return qbp.Functions.SetJob(name, g) end
                        }
                    elseif kind == 'gang' and qbp.Functions.SetGang then
                        attempts[#attempts + 1] = {
                            label = 'Player.Functions.SetGang',
                            fn = function(g) return qbp.Functions.SetGang(name, g) end
                        }
                    end
                end
                local function matches()
                    if type(qbp.PlayerData) ~= 'table' then return true end
                    local cur = qbp.PlayerData[kind]
                    if type(cur) ~= 'table' then return true end
                    local curName = tostring(cur.name or '')
                    if curName == '' then return true end
                    if curName ~= name then return false end
                    local curGrade = gradeLevelOf(cur.grade)
                    if curGrade == nil then return true end
                    return math.floor(curGrade) == grade
                end
                local lastErr = nil
                for _, gradeVal in ipairs({ grade, tostring(grade) }) do
                    for _, att in ipairs(attempts) do
                        local okCall, res = pcall(att.fn, gradeVal)
                        if not okCall then
                            lastErr = ('%s(%s, %s) 异常: %s'):format(att.label, name, tostring(gradeVal), tostring(res))
                        elseif res == false then
                            lastErr = ('%s(%s, %s) 返回 false'):format(att.label, name, tostring(gradeVal))
                        elseif matches() then
                            return true, nil
                        else
                            lastErr = ('%s(%s, %s) 执行后玩家%s状态未变化'):format(att.label, name, tostring(gradeVal), kindLabel)
                        end
                    end
                end
                if lastErr then
                    ZDM.log(('^3[sync_player] %s 失败: %s^7'):format(method, lastErr))
                end
                return false, lastErr or (method .. ' 接口不可用')
            end

            if data.job ~= nil then
                local jobName = tostring(data.job)
                local grade = normalizeGrade(data.job_grade)
                if jobName == '' then
                    errors[#errors + 1] = '职业名称不能为空'
                else
                    local okJ, errJ = syncQBJobOrGang('job', jobName, grade, '职业')
                    if not okJ then
                        errors[#errors + 1] = ('修改 %s 职业失败（%s 职级 %d）: %s'):format(isQbx and 'QBox' or 'QBCore', jobName, grade, tostring(errJ))
                    end
                end
            end

            if data.gang ~= nil then
                local gangName = tostring(data.gang)
                local grade = normalizeGrade(data.gang_grade)
                if gangName == '' then
                    errors[#errors + 1] = '帮派名称不能为空'
                else
                    local okG, errG = syncQBJobOrGang('gang', gangName, grade, '帮派')
                    if not okG then
                        errors[#errors + 1] = ('修改 %s 帮派失败（%s 职级 %d）: %s'):format(isQbx and 'QBox' or 'QBCore', gangName, grade, tostring(errG))
                    end
                end
            end

            if type(data.metadata) == 'table' then
                for mk, mv in pairs(data.metadata) do
                    local mkey = tostring(mk)
                    local okCall, res
                    if isQbx then
                        okCall, res = pcall(function() return exports.qbx_core:SetMetadata(src, mkey, mv) end)
                    elseif qbp.Functions and qbp.Functions.SetMetaData then
                        okCall, res = pcall(qbp.Functions.SetMetaData, mkey, mv)
                    elseif qbp.Functions and qbp.Functions.SetMetadata then
                        okCall, res = pcall(qbp.Functions.SetMetadata, mkey, mv)
                    else
                        okCall, res = false, '当前 QB 框架未提供 SetMetadata 接口'
                    end
                    if not okCall then
                        errors[#errors + 1] = ('同步元数据 %s 失败: %s'):format(mkey, tostring(res))
                    end
                end
            end

            -- 角色基础信息（姓名/电话）实时写回内存并尝试保存
            if type(data.charinfo) == 'table' and type(qbp.PlayerData) == 'table' then
                if type(qbp.PlayerData.charinfo) ~= 'table' then
                    qbp.PlayerData.charinfo = {}
                end
                for ck, cv in pairs(data.charinfo) do
                    qbp.PlayerData.charinfo[tostring(ck)] = cv
                end
                if qbp.Functions then
                    if qbp.Functions.Save then
                        pcall(qbp.Functions.Save)
                    elseif qbp.Functions.save then
                        pcall(qbp.Functions.save)
                    end
                end
            end

            local pos = normPos(data.position)
            if pos then
                TriggerClientEvent('zd_monitor:clientAction', src, 'teleport', pos)
            end

            SetTimeout(50, flushTxLogs)
            return errors
        end

        if xp then
            local errors = syncESXPlayer()
            if #errors > 0 then
                return replyAction(reqId, false, table.concat(errors, '；'))
            end
            return replyAction(reqId, true, '已实时同步至在线 ESX 玩家')
        elseif qbp then
            local errors = syncQBPlayer()
            if #errors > 0 then
                return replyAction(reqId, false, table.concat(errors, '；'))
            end
            return replyAction(reqId, true, isQbx and '已实时同步至在线 QBox 玩家' or '已实时同步至在线 QBCore 玩家')
        elseif core and core.Player and not esx and not qbObj then
            if data.money ~= nil then
                core.Player.SetMoney(src, tonumber(data.money) or 0, 'admin_panel_edit')
            end
            if data.bank ~= nil then
                core.Player.SetBank(src, tonumber(data.bank) or 0, 'admin_panel_edit')
            end
            if data.credit ~= nil then
                core.Player.SetAccount(src, 'credit', tonumber(data.credit) or 0, 'admin_panel_edit')
            end
            if type(data.accounts) == 'table' then
                for accKey, accVal in pairs(data.accounts) do
                    if accKey ~= 'money' and accKey ~= 'cash' and accKey ~= 'bank' and accKey ~= 'credit' then
                        core.Player.SetAccount(src, tostring(accKey), tonumber(accVal) or 0, 'admin_panel_edit')
                    end
                end
            end
            if type(data.extra) == 'table' and core.Player.SetExtra then
                for ek, ev in pairs(data.extra) do
                    if ek ~= 'banReason' and ek ~= 'banExpire' and ek ~= 'banOperator' and ek ~= 'banLog' then
                        core.Player.SetExtra(src, tostring(ek), ev)
                    end
                end
            end
            if core.Player.GetData then
                local okD, pdata = pcall(core.Player.GetData, src)
                if okD and type(pdata) == 'table' then
                    if data.name ~= nil then pdata.name = tostring(data.name) end
                    if data.exp ~= nil then pdata.exp = tonumber(data.exp) or pdata.exp end
                    if data.team ~= nil then pdata.team = (data.team ~= '' and tostring(data.team) or nil) end
                end
            end
            local pos = normPos(data.position)
            if pos then
                core.Player.SetPosition(src, pos)
                TriggerClientEvent('zd_monitor:clientAction', src, 'teleport', pos)
            end
            return replyAction(reqId, true, '已实时同步至在线玩家')
        end
        return replyAction(reqId, false, '在线玩家尚未加载对应框架角色数据，改动已保存到数据库，稍后生效')
    elseif action == 'get_inventory' then
        local invMap = nil
        -- ox_inventory 是实际背包数据的拥有者，优先读取，避免被 zerodream_core 等桥接层
        -- 返回的槽位索引表（键为 1/2/3 而不是物品名）覆盖。
        if src and GetResourceState('ox_inventory') == 'started' then
            local okOx, oxItems = pcall(function()
                return exports.ox_inventory:GetInventoryItems(src)
            end)
            if okOx and type(oxItems) == 'table' then
                invMap = buildInventoryMap(oxItems)
            end
        end
        if invMap == nil and core and core.Player and core.Player.GetData then
            local okP, pdata = pcall(core.Player.GetData, src)
            if okP and type(pdata) == 'table' then
                local rawInv = type(pdata.inventory) == 'table' and pdata.inventory or pdata.items
                if type(rawInv) == 'table' then
                    invMap = buildInventoryMap(rawInv)
                end
            end
        end
        if invMap == nil and xp and xp.getInventory then
            local okI, rawInv = pcall(xp.getInventory, true)
            if not okI or type(rawInv) ~= 'table' then
                okI, rawInv = pcall(xp.getInventory)
            end
            if okI and type(rawInv) == 'table' then
                invMap = buildInventoryMap(rawInv)
            end
        end
        if invMap == nil and qbp and qbp.PlayerData then
            local rawInv = type(qbp.PlayerData.inventory) == 'table' and qbp.PlayerData.inventory or qbp.PlayerData.items
            if type(rawInv) == 'table' then
                invMap = buildInventoryMap(rawInv)
            end
        end
        if invMap ~= nil then
            return replyAction(reqId, true, json.encode(invMap))
        end
        return replyAction(reqId, false, '游戏框架未就绪')
    elseif action == 'sync_inventory' then
        local items = data.items or {}
        local oxPlayerInv = nil
        if src and GetResourceState('ox_inventory') == 'started' then
            local okInv, inv = pcall(function()
                return exports.ox_inventory:GetInventory(src)
            end)
            if okInv and type(inv) == 'table' then
                oxPlayerInv = inv
            end
        end
        if oxPlayerInv ~= nil then
            local okSync, syncErr = pcall(function()
                exports.ox_inventory:ClearInventory(src)
                for k, amt in pairs(items) do
                    local n = math.floor(tonumber(amt) or 0)
                    if n > 0 then
                        local added, addReason = exports.ox_inventory:AddItem(src, tostring(k), n)
                        if added == false then
                            error('AddItem(' .. tostring(k) .. ') failed: ' .. tostring(addReason))
                        end
                    end
                end
            end)
            if not okSync then
                return replyAction(reqId, false, 'ox_inventory 同步背包失败: ' .. tostring(syncErr))
            end
            return replyAction(reqId, true, '已实时同步 ox_inventory 背包')
        elseif GetResourceState('ox_inventory') == 'started' and not (core and core.Player) and not xp then
            return replyAction(reqId, false, '玩家未在线，无法实时同步 ox_inventory 背包')
        elseif core and core.Player then
            if core.Player.GetData then
                local okP, pdata = pcall(core.Player.GetData, src)
                if okP and type(pdata) == 'table' then
                    local rawInv = type(pdata.inventory) == 'table' and pdata.inventory or pdata.items
                    if type(rawInv) == 'table' then
                        for itemName in pairs(buildInventoryMap(rawInv)) do
                            if items[itemName] == nil or (tonumber(items[itemName]) or 0) <= 0 then
                                core.Player.SetItem(src, tostring(itemName), 0, 'admin_panel_edit')
                            end
                        end
                    end
                end
            end
            for k, amt in pairs(items) do
                core.Player.SetItem(src, tostring(k), tonumber(amt) or 0, 'admin_panel_edit')
            end
            return replyAction(reqId, true, '已实时同步在线背包')
        elseif xp then
            if xp.setInventoryItem then
                if xp.getInventory then
                    local okI, rawInv = pcall(xp.getInventory, true)
                    if not okI or type(rawInv) ~= 'table' then
                        okI, rawInv = pcall(xp.getInventory)
                    end
                    if okI and type(rawInv) == 'table' then
                        for k, v in pairs(rawInv) do
                            local itemName = (type(v) == 'table' and v.name) and tostring(v.name) or tostring(k)
                            if itemName ~= '' and (items[itemName] == nil or (tonumber(items[itemName]) or 0) <= 0) then
                                xp.setInventoryItem(itemName, 0)
                            end
                        end
                    end
                end
                for k, amt in pairs(items) do
                    xp.setInventoryItem(tostring(k), math.floor(tonumber(amt) or 0))
                end
                return replyAction(reqId, true, '已实时同步 ESX 背包')
            end
        end
        return replyAction(reqId, false, '游戏框架未就绪')
    elseif action == 'give_money' then
        local amt = tonumber(data.amount) or 0
        if amt <= 0 then return replyAction(reqId, false, '金额必须大于 0') end
        if core and core.Player then
            core.Player.AddMoney(src, amt, data.reason or 'admin_panel')
        elseif xp and xp.addMoney then
            xp.addMoney(amt, data.reason or 'admin_panel')
        elseif xp and xp.addAccountMoney then
            xp.addAccountMoney('money', amt, data.reason or 'admin_panel')
        elseif qbp then
            if isQbx then
                pcall(function() exports.qbx_core:AddMoney(src, 'cash', amt, data.reason or 'admin_panel') end)
            elseif qbp.Functions and qbp.Functions.AddMoney then
                pcall(qbp.Functions.AddMoney, 'cash', amt, data.reason or 'admin_panel')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已给予游戏币 %s'):format(amt))
    elseif action == 'take_money' then
        local amt = tonumber(data.amount) or 0
        if amt <= 0 then return replyAction(reqId, false, '金额必须大于 0') end
        if core and core.Player then
            core.Player.RemoveMoney(src, amt, data.reason or 'admin_panel')
        elseif xp and xp.removeMoney then
            xp.removeMoney(amt, data.reason or 'admin_panel')
        elseif xp and xp.removeAccountMoney then
            xp.removeAccountMoney('money', amt, data.reason or 'admin_panel')
        elseif qbp then
            if isQbx then
                pcall(function() exports.qbx_core:RemoveMoney(src, 'cash', amt, data.reason or 'admin_panel') end)
            elseif qbp.Functions and qbp.Functions.RemoveMoney then
                pcall(qbp.Functions.RemoveMoney, 'cash', amt, data.reason or 'admin_panel')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已扣除游戏币 %s'):format(amt))
    elseif action == 'give_account' then
        local acc = tostring(data.account or 'bank')
        local amt = tonumber(data.amount) or 0
        if amt <= 0 then return replyAction(reqId, false, '金额必须大于 0') end
        if core and core.Player then
            core.Player.AddAccount(src, acc, amt, data.reason or 'admin_panel')
        elseif xp and xp.addAccountMoney then
            xp.addAccountMoney(acc, amt, data.reason or 'admin_panel')
        elseif qbp then
            if isQbx then
                pcall(function() exports.qbx_core:AddMoney(src, acc, amt, data.reason or 'admin_panel') end)
            elseif qbp.Functions and qbp.Functions.AddMoney then
                pcall(qbp.Functions.AddMoney, acc, amt, data.reason or 'admin_panel')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已给予账户 %s: %s'):format(acc, amt))
    elseif action == 'take_account' then
        local acc = tostring(data.account or 'bank')
        local amt = tonumber(data.amount) or 0
        if amt <= 0 then return replyAction(reqId, false, '金额必须大于 0') end
        if core and core.Player then
            core.Player.RemoveAccount(src, acc, amt, data.reason or 'admin_panel')
        elseif xp and xp.removeAccountMoney then
            xp.removeAccountMoney(acc, amt, data.reason or 'admin_panel')
        elseif qbp then
            if isQbx then
                pcall(function() exports.qbx_core:RemoveMoney(src, acc, amt, data.reason or 'admin_panel') end)
            elseif qbp.Functions and qbp.Functions.RemoveMoney then
                pcall(qbp.Functions.RemoveMoney, acc, amt, data.reason or 'admin_panel')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已扣除账户 %s: %s'):format(acc, amt))
    elseif action == 'give_item' then
        local item = tostring(data.item or '')
        local amt = tonumber(data.amount) or 1
        if item == '' or amt <= 0 then return replyAction(reqId, false, '物品或数量无效') end
        local count = math.floor(amt)
        if core and core.Player and core.Player.AddItem then
            local okCall, okRes = pcall(core.Player.AddItem, src, item, count, data.reason or 'admin_panel')
            if not okCall or okRes == false then
                return replyAction(reqId, false, '发放物品失败: ' .. tostring(okRes))
            end
        elseif GetResourceState('ox_inventory') == 'started' then
            local okCall, okRes = pcall(function() return exports.ox_inventory:AddItem(src, item, count) end)
            if not okCall or okRes == false then
                return replyAction(reqId, false, 'ox_inventory 发放物品失败')
            end
        elseif xp then
            if item:upper():sub(1, 7) == 'WEAPON_' and xp.addWeapon then
                local ammo = count
                if ammo <= 1 then ammo = 120 end
                xp.addWeapon(item:upper(), ammo)
            elseif xp.addInventoryItem then
                xp.addInventoryItem(item, count)
            else
                return replyAction(reqId, false, '游戏框架未就绪')
            end
        elseif qbp then
            if isQbx then
                local okCall, okRes = pcall(function() return exports.qbx_core:AddItem(src, item, count) end)
                if not okCall or okRes == false then
                    return replyAction(reqId, false, 'qbx_core 发放物品失败')
                end
            elseif qbp.Functions and qbp.Functions.AddItem then
                local okCall, okRes = pcall(qbp.Functions.AddItem, item, count)
                if not okCall or okRes == false then
                    return replyAction(reqId, false, 'QBCore 发放物品失败')
                end
            else
                return replyAction(reqId, false, '游戏框架未就绪')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已给予物品 %s x%s'):format(item, amt))
    elseif action == 'take_item' then
        if not src then return replyAction(reqId, false, '玩家不在线') end
        local item = tostring(data.item or '')
        local amt = tonumber(data.amount) or 1
        if item == '' or amt <= 0 then return replyAction(reqId, false, '物品或数量无效') end
        local count = math.floor(amt)
        if core and core.Player and core.Player.RemoveItem then
            local okCall, okRes = pcall(core.Player.RemoveItem, src, item, count, data.reason or 'admin_panel')
            if not okCall or okRes == false then
                return replyAction(reqId, false, '扣除物品失败: ' .. tostring(okRes))
            end
        elseif GetResourceState('ox_inventory') == 'started' then
            local okCall, okRes, errReason = pcall(function() return exports.ox_inventory:RemoveItem(src, item, count) end)
            if not okCall or okRes ~= true then
                return replyAction(reqId, false, 'ox_inventory 扣除物品失败: ' .. tostring(errReason or okRes))
            end
        elseif xp then
            if item:upper():sub(1, 7) == 'WEAPON_' and xp.removeWeapon then
                xp.removeWeapon(item:upper())
            elseif xp.removeInventoryItem then
                xp.removeInventoryItem(item, count)
            else
                return replyAction(reqId, false, '游戏框架未就绪')
            end
        elseif qbp then
            if isQbx then
                local okCall, okRes = pcall(function() return exports.qbx_core:RemoveItem(src, item, count) end)
                if not okCall or okRes == false then
                    return replyAction(reqId, false, 'qbx_core 扣除物品失败')
                end
            elseif qbp.Functions and qbp.Functions.RemoveItem then
                local okCall, okRes = pcall(qbp.Functions.RemoveItem, item, count)
                if not okCall or okRes == false then
                    return replyAction(reqId, false, 'QBCore 扣除物品失败')
                end
            else
                return replyAction(reqId, false, '游戏框架未就绪')
            end
        else
            return replyAction(reqId, false, '游戏框架未就绪')
        end
        SetTimeout(50, flushTxLogs)
        return replyAction(reqId, true, ('已扣除物品 %s x%s'):format(item, amt))
    elseif action == 'skip_tut' then
        ExecuteCommand('skiptut ' .. tostring(src))
        return replyAction(reqId, true, '已跳过新手教程')
    elseif action == 'force_tut' then
        local clip = tonumber(data.clip) or 1
        ExecuteCommand(('forcetut %d %d'):format(src, clip))
        return replyAction(reqId, true, '已强制进入新手教程')
    elseif action == 'reset_tut' then
        ExecuteCommand('resettut ' .. tostring(src))
        return replyAction(reqId, true, '已重置新手教程状态')
    elseif action == 'teleport_coords' then
        local pos = {
            x = tonumber(data.x) or 0.0,
            y = tonumber(data.y) or 0.0,
            z = tonumber(data.z) or 0.0,
            h = tonumber(data.h) or 0.0,
            find_ground = data.find_ground == true
        }
        TriggerClientEvent('zd_monitor:clientAction', src, 'teleport', pos)
        if pos.find_ground then
            return replyAction(reqId, true, ('正在安全传送至 %.2f, %.2f（自动探测地面）'):format(pos.x, pos.y))
        end
        return replyAction(reqId, true, ('已传送至 %.2f, %.2f, %.2f'):format(pos.x, pos.y, pos.z))
    elseif action == 'teleport_player' then
        local targetSrc = findOnlineSource(data.target_identifier, data.target_id)
        if not targetSrc then return replyAction(reqId, false, '目标玩家不在线') end
        local ped = GetPlayerPed(targetSrc)
        if not ped or ped == 0 then return replyAction(reqId, false, '无法获取目标玩家实体') end
        local coords = GetEntityCoords(ped)
        local heading = GetEntityHeading(ped)
        TriggerClientEvent('zd_monitor:clientAction', src, 'teleport', {
            x = coords.x,
            y = coords.y,
            z = coords.z,
            h = heading
        })
        local targetName = GetPlayerName(targetSrc) or ('Player#' .. tostring(targetSrc))
        return replyAction(reqId, true, ('已传送至玩家 %s 身边'):format(targetName))
    elseif action == 'revive' then
        reviveOrHealTarget(src)
        TriggerClientEvent('zd_monitor:clientAction', src, action, data)
        if ZDM.txCompat and ZDM.txCompat.emit and src then
            local author = tostring(data and data.author or 'ADMIN')
            ZDM.txCompat.emit('playerHealed', { target = src, author = author })
            ZDM.txCompat.emit('healedPlayer', { id = src })
        end
        return replyAction(reqId, true, '已执行复活指令')
    elseif action == 'heal' then
        reviveOrHealTarget(src)
        TriggerClientEvent('zd_monitor:clientAction', src, action, data)
        if ZDM.txCompat and ZDM.txCompat.emit and src then
            local author = tostring(data and data.author or 'ADMIN')
            ZDM.txCompat.emit('playerHealed', { target = src, author = author })
            ZDM.txCompat.emit('healedPlayer', { id = src })
        end
        return replyAction(reqId, true, '已执行治疗/复活指令')
    elseif action == 'armor' then
        ZDM.lib.fillArmour(src)
        return replyAction(reqId, true, '已补满护甲')
    elseif action == 'screenshot' then
        if GetResourceState('screenshot-basic') ~= 'started' then
            return replyAction(reqId, false, '服务端未启动 screenshot-basic 资源')
        end
        exports['screenshot-basic']:requestClientScreenshot(src, {
            encoding = 'jpg',
            quality = 0.85
        }, function(err, imgData)
            if err or not imgData or imgData == '' then
                replyAction(reqId, false, '截图失败: ' .. tostring(err or '未返回图片数据'))
            else
                replyAction(reqId, true, tostring(imgData))
            end
        end)
        return
    elseif action == 'set_status' or action == 'add_status' or action == 'remove_status' then
        local statusType = tostring(data and data.status or '')
        local val = tonumber(data and data.value or 0) or 0
        if statusType == '' then
            return replyAction(reqId, false, '状态类型不能为空')
        end
        if qbp then
            local cur = tonumber(qbp.PlayerData and qbp.PlayerData.metadata and qbp.PlayerData.metadata[statusType] or 0) or 0
            local nextVal = val
            if action == 'add_status' then
                nextVal = cur + val
            elseif action == 'remove_status' then
                nextVal = cur - val
            end
            if nextVal < 0 then nextVal = 0 end
            if nextVal > 100 then nextVal = 100 end
            if isQbx then
                pcall(function() exports.qbx_core:SetMetaData(src, statusType, nextVal) end)
            elseif qbp.Functions and qbp.Functions.SetMetaData then
                pcall(qbp.Functions.SetMetaData, statusType, nextVal)
            end
            if Player and Player(src) and Player(src).state then
                Player(src).state:set(statusType, nextVal, true)
            end
        end
        TriggerClientEvent('zd_monitor:clientAction', src, action, data)
        return replyAction(reqId, true, ('已更新状态 %s'):format(statusType))
    elseif action == 'kill' or action == 'repair_vehicle' or action == 'explode_vehicle' or action == 'freeze' or action == 'unfreeze' or action == 'delete_vehicle' or action == 'godmode' or action == 'ungodmode' then
        local lic = GetPlayerIdentifierByType and (GetPlayerIdentifierByType(src, 'license') or '') or ''
        if action == 'freeze' or action == 'unfreeze' then
            local isFreeze = (action == 'freeze')
            ZDM.state.frozenPlayers[tostring(src)] = isFreeze or nil
            if lic ~= '' then
                ZDM.state.frozenLicenses[lic] = isFreeze or nil
                if ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
            end
            if not isFreeze then
                if ZDM.state.globalFrozen then
                    local changed = false
                    for k, v in pairs(ZDM.state.frozenPlayers) do
                        if v and k ~= tostring(src) then
                            local oid = tonumber(k)
                            local olic = oid and GetPlayerIdentifierByType and (GetPlayerIdentifierByType(oid, 'license') or '') or ''
                            if olic ~= '' and not ZDM.state.frozenLicenses[olic] then
                                ZDM.state.frozenLicenses[olic] = true
                                changed = true
                            end
                        end
                    end
                    if changed and ZDM.saveFrozenLicenses then ZDM.saveFrozenLicenses() end
                end
                ZDM.state.globalFrozen = false
                if ZDM.saveGlobalFrozen then ZDM.saveGlobalFrozen() end
            end
        elseif action == 'godmode' or action == 'ungodmode' then
            ZDM.state.godmodePlayers[tostring(src)] = (action == 'godmode') or nil
        end
        TriggerClientEvent('zd_monitor:clientAction', src, action, data)
        return replyAction(reqId, true, '已下发执行指令: ' .. action)
    elseif action == 'notify' then
        local msg = tostring(data.message or '')
        if msg == '' then return replyAction(reqId, false, '消息不能为空') end
        ZDM.lib.notify(src, msg)
        if ZDM.txCompat and ZDM.txCompat.emit and src then
            ZDM.txCompat.emit('playerDirectMessage', {
                target = src,
                author = tostring(data.author or 'ADMIN'),
                message = msg,
            })
        end
        return replyAction(reqId, true, '已发送游戏内通知')
    elseif action == 'warn' then
        local reason = tostring(data.reason or '请遵守服务器规则')
        local author = tostring(data.author or 'ADMIN')
        if not src or (GetPlayerName and not GetPlayerName(src)) then
            return replyAction(reqId, false, '目标玩家不在线')
        end
        TriggerClientEvent('zd:client:warn', src, author, reason)
        if ZDM.txCompat and ZDM.txCompat.emit then
            local targetIds = (type(data.target_ids) == 'table' and data.target_ids) or (GetPlayerIdentifiers and GetPlayerIdentifiers(src)) or {}
            local targetName = tostring(data.player_name or (GetPlayerName and GetPlayerName(src)) or '')
            ZDM.txCompat.emit('playerWarned', {
                target = src,
                targetNetId = src,
                targetIds = targetIds,
                targetName = targetName,
                author = author,
                reason = reason,
                actionId = tostring(data.action_id or ('ZD-WARN-' .. tostring(os.time()))),
            })
        end
        return replyAction(reqId, true, '已向玩家发送警告')
    elseif action == 'kick' then
        if not src or (GetPlayerName and not GetPlayerName(src)) then
            return replyAction(reqId, false, '目标玩家不在线')
        end
        local reason = tostring(data.reason or '您已被管理员踢出服务器')
        if ZDM.txCompat and ZDM.txCompat.emit and src then
            ZDM.txCompat.emit('playerKicked', {
                target = src,
                author = tostring(data.author or 'ADMIN'),
                reason = reason,
                dropMessage = reason,
            })
        end
        DropPlayer(src, reason)
        return replyAction(reqId, true, '已踢出该玩家')
    end

    -- 交给其它资源通过 exports.zd_monitor:RegisterAction 注册的处理器
    if ZDM.actions.handleExternal and ZDM.actions.handleExternal(reqId, data) then
        return
    end

    return replyAction(reqId, false, '未知操作: ' .. action)
end
