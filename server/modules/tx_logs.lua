if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 资金/物品流水采集（tx_logs）

    零侵入地从 ESX / QBCore / QBox / ox_inventory 的事件里算出「变化量」，批量上报给面板。
    所有事件都是「监听」而不是「拦截」，因此不会影响任何业务逻辑。

    换框架或换库存插件时，通常只需要改这个文件：
      * ESX 系：esx:setAccountMoney / esx:onAddInventoryItem ...
      * QBCore 系：QBCore:Server:OnMoneyChange
      * ox_inventory：registerHook('createItem')
]]

local fw = ZDM.fw

-- 每个在线玩家的「上一次快照」，用来算 delta。restart 后会重新快照，不会丢数据。
local esxAccountCache = {}
local esxItemCache = {}
local oxItemCache = {}
local pendingMoneyLogs = {}
local pendingItemLogs = {}

local function hasOxInventory()
    return GetResourceState('ox_inventory') == 'started'
end

local function resolveIdentity(src)
    return ZDM.lib.resolveIdentity(src)
end

local function captureInvokingResource()
    local res = GetInvokingResource()
    if type(res) == 'string' and res ~= '' then
        return res
    end
    return nil
end

local function buildTxData(eventName, invokingRes, reason, extra)
    local payload = {}
    if type(extra) == 'table' then
        for k, v in pairs(extra) do
            if v ~= nil and v ~= '' then
                payload[k] = v
            end
        end
    end
    if type(eventName) == 'string' and eventName ~= '' then
        payload.event = eventName
    end
    if type(invokingRes) == 'string' and invokingRes ~= '' then
        payload.resource = invokingRes
    end
    if reason ~= nil and tostring(reason) ~= '' then
        payload.reason = tostring(reason)
    end
    return json.encode(payload)
end

local function initESXPlayerSnapshot(src, xPlayer)
    if not src then return end
    local esx = fw.getESX()
    local xp = xPlayer
    if not xp and esx and esx.GetPlayerFromId then
        local ok, res = pcall(esx.GetPlayerFromId, src)
        if ok then xp = res end
    end
    if not xp then return end

    esxAccountCache[src] = {}
    if xp.getAccounts then
        local okA, accs = pcall(xp.getAccounts)
        if okA and type(accs) == 'table' then
            for _, acc in ipairs(accs) do
                if acc and acc.name then
                    esxAccountCache[src][acc.name] = math.floor(tonumber(acc.money) or 0)
                end
            end
        end
    end

    esxItemCache[src] = {}
    if xp.getInventory then
        local okI, inv = pcall(xp.getInventory)
        if okI and type(inv) == 'table' then
            for _, it in ipairs(inv) do
                if it and it.name then
                    esxItemCache[src][it.name] = math.floor(tonumber(it.count) or 0)
                end
            end
        end
    end
end

AddEventHandler('esx:playerLoaded', function(playerId, xPlayer)
    initESXPlayerSnapshot(tonumber(playerId), xPlayer)
end)

AddEventHandler('playerDropped', function()
    local src = tonumber(source)
    if src then
        esxAccountCache[src] = nil
        esxItemCache[src] = nil
        oxItemCache[src] = nil
    end
end)

AddEventHandler('esx:setAccountMoney', function(playerId, accountName, money, reason)
    local invRes = captureInvokingResource()
    local src = tonumber(playerId)
    if not src or not accountName then return end
    local newVal = math.floor(tonumber(money) or 0)
    if not esxAccountCache[src] then
        initESXPlayerSnapshot(src)
    end
    local cache = esxAccountCache[src] or {}
    local oldVal = cache[accountName]
    if oldVal == nil then
        cache[accountName] = newVal
        esxAccountCache[src] = cache
        return
    end
    local delta = newVal - oldVal
    cache[accountName] = newVal
    esxAccountCache[src] = cache
    if delta == 0 then return end

    local ident, name = resolveIdentity(src)
    if ident == '' then return end
    pendingMoneyLogs[#pendingMoneyLogs + 1] = {
        identifier = ident,
        player_name = name,
        type = tostring(accountName),
        amount = delta,
        after = newVal,
        data = buildTxData('esx:setAccountMoney', invRes, reason),
        time = os.time()
    }
end)

local function recordESXAccountDelta(playerId, accountName, deltaAmount, reason, isAdd, eventName, invRes)
    local src = tonumber(playerId)
    if not src or not accountName then return end
    local delta = math.floor(tonumber(deltaAmount) or 0)
    if delta == 0 then return end
    if not isAdd then
        delta = -math.abs(delta)
    else
        delta = math.abs(delta)
    end
    local ident, name, esx = resolveIdentity(src)
    if ident == '' then return end
    local afterVal = 0
    if esx and esx.GetPlayerFromId then
        local ok, xp = pcall(esx.GetPlayerFromId, src)
        if ok and xp and xp.getAccount then
            local okA, acc = pcall(xp.getAccount, accountName)
            if okA and acc and acc.money ~= nil then
                afterVal = math.floor(tonumber(acc.money) or 0)
            end
        end
    end
    if not esxAccountCache[src] then esxAccountCache[src] = {} end
    esxAccountCache[src][accountName] = afterVal
    pendingMoneyLogs[#pendingMoneyLogs + 1] = {
        identifier = ident,
        player_name = name,
        type = tostring(accountName),
        amount = delta,
        after = afterVal,
        data = buildTxData(eventName, invRes, reason),
        time = os.time()
    }
end

AddEventHandler('esx:addAccountMoney', function(playerId, accountName, money, reason)
    recordESXAccountDelta(playerId, accountName, money, reason, true, 'esx:addAccountMoney', captureInvokingResource())
end)

AddEventHandler('esx:removeAccountMoney', function(playerId, accountName, money, reason)
    recordESXAccountDelta(playerId, accountName, money, reason, false, 'esx:removeAccountMoney', captureInvokingResource())
end)

local function flushTxLogs()
    if #pendingMoneyLogs > 0 or #pendingItemLogs > 0 then
        local mBatch = pendingMoneyLogs
        local iBatch = pendingItemLogs
        pendingMoneyLogs = {}
        pendingItemLogs = {}
        local fwName = 'custom'
        if GetResourceState('qbx_core') == 'started' then
            fwName = 'qbox'
        elseif GetResourceState('qb-core') == 'started' then
            fwName = 'qbcore'
        elseif GetResourceState('es_extended') == 'started' then
            fwName = 'esx'
        end
        ZDM.post('/tx-logs', {
            framework = fwName,
            money_logs = mBatch,
            item_logs = iBatch
        })
    end
end

-- 供 actions.lua 在改钱/改物品后立即冲刷一次
ZDM.lib.flushTxLogs = flushTxLogs

local function initOxPlayerSnapshot(src)
    if not src or src <= 0 or not hasOxInventory() then return end
    local ok, items = pcall(function()
        return exports.ox_inventory:GetInventoryItems(src)
    end)
    if not ok or type(items) ~= 'table' then return end
    local snap = {}
    for _, it in pairs(items) do
        if type(it) == 'table' and it.name then
            local name = tostring(it.name)
            snap[name] = (snap[name] or 0) + math.floor(tonumber(it.count) or 0)
        end
    end
    oxItemCache[src] = snap
end

local function ensureOxPlayerSnapshot(src)
    if not oxItemCache[src] then
        initOxPlayerSnapshot(src)
    end
end

local function syncOxPlayerItem(src, itemName, dataStr)
    if not src or src <= 0 or not itemName or itemName == '' or not hasOxInventory() then return end
    ensureOxPlayerSnapshot(src)
    local cache = oxItemCache[src]
    if not cache then
        cache = {}
        oxItemCache[src] = cache
    end
    local oldVal = cache[itemName] or 0

    local ok, rawCount = pcall(function()
        return exports.ox_inventory:GetItemCount(src, itemName)
    end)
    if not ok then return end
    local newCount = math.floor(tonumber(rawCount) or 0)
    local delta = newCount - oldVal
    cache[itemName] = newCount
    if delta == 0 then return end

    local ident, name = resolveIdentity(src)
    if ident == '' then return end
    pendingItemLogs[#pendingItemLogs + 1] = {
        identifier = ident,
        player_name = name,
        item = tostring(itemName),
        amount = delta,
        after = newCount,
        data = dataStr,
        time = os.time()
    }
end

local function scheduleOxSync(src, itemName, eventName, invRes, reason, extra)
    if not src or src <= 0 or not itemName or itemName == '' then return end
    -- 在变更落地前确保已有基线快照，并同步捕获 GetInvokingResource()
    ensureOxPlayerSnapshot(src)
    local dataStr = buildTxData(eventName, invRes, reason, extra)
    SetTimeout(0, function()
        syncOxPlayerItem(src, itemName, dataStr)
    end)
end

local function recordESXItemChange(src, itemName, newCount, eventName, invRes)
    if not src or not itemName or itemName == '' then return end
    if hasOxInventory() then
        scheduleOxSync(src, itemName, eventName, invRes)
        return
    end
    local countNum = math.floor(tonumber(newCount) or 0)
    if not esxItemCache[src] then
        initESXPlayerSnapshot(src)
    end
    if not esxItemCache[src] then
        esxItemCache[src] = {}
    end
    local oldVal = esxItemCache[src][itemName] or 0
    local delta = countNum - oldVal
    esxItemCache[src][itemName] = countNum
    if delta == 0 then return end

    local ident, name = resolveIdentity(src)
    if ident == '' then return end
    pendingItemLogs[#pendingItemLogs + 1] = {
        identifier = ident,
        player_name = name,
        item = tostring(itemName),
        amount = delta,
        after = countNum,
        data = buildTxData(eventName, invRes),
        time = os.time()
    }
end

AddEventHandler('esx:onAddInventoryItem', function(sourceId, itemName, count)
    recordESXItemChange(tonumber(sourceId), itemName, count, 'esx:onAddInventoryItem', captureInvokingResource())
end)

AddEventHandler('esx:onRemoveInventoryItem', function(sourceId, itemName, count)
    recordESXItemChange(tonumber(sourceId), itemName, count, 'esx:onRemoveInventoryItem', captureInvokingResource())
end)

-- ox_inventory 的 hook 无法反注册，所以启动后只尝试注册一次；
-- 库存资源可能比 zd_monitor 起得晚，这里最多等 5 分钟。
CreateThread(function()
    -- 为重启 zd_monitor 前已在线的玩家补建快照
    for _, pidStr in ipairs(GetPlayers()) do
        local pid = tonumber(pidStr)
        if pid then
            initESXPlayerSnapshot(pid)
            initOxPlayerSnapshot(pid)
        end
    end

    for _ = 1, 60 do
        if hasOxInventory() then
            for _, pidStr in ipairs(GetPlayers()) do
                local pid = tonumber(pidStr)
                if pid then initOxPlayerSnapshot(pid) end
            end
            pcall(function()
                exports.ox_inventory:registerHook('createItem', function(payload)
                    local invRes = captureInvokingResource()
                    if type(payload) ~= 'table' then return end
                    local invId = tonumber(payload.inventoryId)
                    if not invId or invId <= 0 then return end
                    local itemName = type(payload.item) == 'table' and payload.item.name or tostring(payload.item or '')
                    if itemName == '' then return end
                    local reason = type(payload.metadata) == 'table' and payload.metadata.reason or nil
                    scheduleOxSync(invId, itemName, 'ox_inventory:createItem', invRes, reason)
                end)
            end)
            pcall(function()
                exports.ox_inventory:registerHook('swapItems', function(payload)
                    local invRes = captureInvokingResource()
                    if type(payload) ~= 'table' then return end
                    local fromInv = payload.fromInventory
                    local toInv = payload.toInventory
                    if fromInv == toInv then return end
                    local action = tostring(payload.action or 'swap')
                    local fromName = type(payload.fromSlot) == 'table' and payload.fromSlot.name or nil
                    local toName = type(payload.toSlot) == 'table' and payload.toSlot.name or nil
                    local extra = {
                        action = action,
                        from = fromInv ~= nil and tostring(fromInv) or nil,
                        to = toInv ~= nil and tostring(toInv) or nil,
                    }
                    if type(fromInv) == 'number' and fromInv > 0 and fromName then
                        scheduleOxSync(fromInv, tostring(fromName), 'ox_inventory:swapItems', invRes, nil, extra)
                    end
                    if type(toInv) == 'number' and toInv > 0 then
                        local itemName = toName or fromName
                        if itemName then
                            scheduleOxSync(toInv, tostring(itemName), 'ox_inventory:swapItems', invRes, nil, extra)
                        end
                    end
                end)
            end)
            return
        end
        Wait(5000)
    end
end)

AddEventHandler('QBCore:Server:OnMoneyChange', function(sourceId, moneyType, amount, actionType, reason)
    local invRes = captureInvokingResource()
    local src = tonumber(sourceId)
    local amt = math.floor(tonumber(amount) or 0)
    if not src or amt == 0 then return end
    local qbp = fw.getQBPlayer(src)
    if not qbp or not qbp.PlayerData then return end
    local pd = qbp.PlayerData
    local ident = tostring(pd.citizenid or '')
    if ident == '' then return end
    local displayName = GetPlayerName(src) or ident
    if type(pd.charinfo) == 'table' then
        local fn = tostring(pd.charinfo.firstname or ''):gsub('^%s+', ''):gsub('%s+$', '')
        local ln = tostring(pd.charinfo.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
        local full = (fn .. ' ' .. ln):gsub('^%s+', ''):gsub('%s+$', '')
        if full ~= '' then displayName = full end
    end
    local act = tostring(actionType or 'add'):lower()
    if act == 'set' then return end
    local delta = (act == 'remove') and -amt or amt
    local afterBal = 0
    if type(pd.money) == 'table' then
        afterBal = math.floor(tonumber(pd.money[tostring(moneyType)]) or 0)
    end
    pendingMoneyLogs[#pendingMoneyLogs + 1] = {
        identifier = ident,
        player_name = displayName,
        type = tostring(moneyType or 'cash'),
        amount = delta,
        after = afterBal,
        data = buildTxData('QBCore:Server:OnMoneyChange', invRes, reason, { action = act }),
        time = os.time()
    }
end)

CreateThread(function()
    while true do
        Wait(2500)
        flushTxLogs()
    end
end)
