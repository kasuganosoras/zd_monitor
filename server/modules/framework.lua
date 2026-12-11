if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 框架适配层（framework）

    这里是「换个服务器框架要改的东西」集中地：身份解析、复活/治疗、通知、菜单能力声明。
    其它模块通过 ZDM.lib.xxx 调用，改完 refresh + restart zd_monitor 生效。

    新增框架时，通常只需要在下面几个函数里加分支，再在
    ZDM.lib.menuCapabilities().accounts 里补上账户列表即可。
]]

local fw = ZDM.fw

-- 解析玩家的「游戏内身份」：identifier（ESX 用 identifier，QBox 用 citizenid）+ 显示名
local function resolveIdentity(src)
    local esx = fw.getESX()
    local lic = GetPlayerIdentifierByType(src, 'license') or ''
    local ident = lic
    local name = GetPlayerName(src) or ('ID ' .. tostring(src))
    if esx and esx.GetPlayerFromId then
        local ok, xp = pcall(esx.GetPlayerFromId, src)
        if ok and xp then
            if xp.identifier and xp.identifier ~= '' then
                ident = tostring(xp.identifier)
            end
            if xp.getName then
                local okN, n = pcall(xp.getName)
                if okN and n and n ~= '' then name = tostring(n) end
            elseif xp.name and xp.name ~= '' then
                name = tostring(xp.name)
            end
        end
    else
        local qbp = fw.getQBPlayer(src)
        if qbp and qbp.PlayerData then
            local pd = qbp.PlayerData
            if pd.citizenid and pd.citizenid ~= '' then
                ident = tostring(pd.citizenid)
            end
            if type(pd.charinfo) == 'table' then
                local fn = tostring(pd.charinfo.firstname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                local ln = tostring(pd.charinfo.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
                local full = (fn .. ' ' .. ln):gsub('^%s+', ''):gsub('%s+$', '')
                if full ~= '' then name = full end
            end
        end
    end
    return ident, name, esx
end

-- 复活/治疗：按服务器实际装的医疗资源依次尝试，最后统一走客户端的 heal
local function reviveOrHealTarget(tid)
    if GetResourceState('qbx_medical') == 'started' then
        pcall(function() exports.qbx_medical:Revive(tid) end)
    elseif GetResourceState('qb-ambulancejob') == 'started' then
        TriggerClientEvent('hospital:client:Revive', tid)
    elseif GetResourceState('ak47_ambulancejob') == 'started' then
        TriggerClientEvent('ak47_ambulancejob:revive', tid)
        TriggerClientEvent('ak47_ambulancejob:skellyfix', tid)
    elseif GetResourceState('esx_ambulancejob') == 'started' then
        TriggerClientEvent('esx_ambulancejob:revive', tid)
    end
    TriggerClientEvent('zd:client:heal', tid)
end

-- 单独补充护甲：复活/治疗不再默认补满护甲，由面板或快捷菜单单独触发
local function fillArmour(tid)
    TriggerClientEvent('zd:client:armour', tid)
end

-- 游戏内通知：不同框架的通知出口不一样，统一收口在这里
local function notify(src, msg)
    local core = fw.getCore()
    if core and core.Notify then
        core.Notify.Send(src, msg)
    elseif GetResourceState('qbx_core') == 'started' then
        pcall(function() exports.qbx_core:Notify(src, msg, 'primary') end)
    elseif GetResourceState('qb-core') == 'started' then
        TriggerClientEvent('QBCore:Notify', src, msg, 'primary')
    else
        TriggerClientEvent('zd:client:notify', src, msg)
    end
end

-- 游戏内快捷菜单的能力声明：前端据此决定显示哪些页签/按钮
local function menuCapabilities()
    local core = fw.getCore()
    local esx = fw.getESX()
    local qb, isQbx = fw.getQB()
    local hasFramework = (core ~= nil) or (esx ~= nil) or (qb ~= nil)
    -- 框架判定优先级：真实框架 > zerodream_core。
    -- zerodream_core 可以与 ESX / QBCore / QBox 并行运行（桥接模式），
    -- 此时账户/物品的拥有者是底层框架，不能因为 core 存在就当成 zeroDream 独立框架。
    local framework = 'standalone'
    if esx then
        framework = 'esx'
    elseif qb then
        framework = isQbx and 'qbox' or 'qbcore'
    elseif core then
        framework = 'zerodream'
    end

    local hasOxInv = GetResourceState('ox_inventory') == 'started'
    local hasWechat = GetResourceState('zerodream_wechat') == 'started'
    local hasWelcome = GetResourceState('zerodream_welcome') == 'started'
    -- esx_status / ak47_ambulancejob 用独立资源存饥渴；QBox 用 qbx_core 的 metadata.hunger / thirst
    local hasStatus = GetResourceState('esx_status') == 'started'
        or GetResourceState('ak47_ambulancejob') == 'started'
        or (qb ~= nil)

    local accounts = {}
    if framework == 'zerodream' then
        accounts = {
            { id = 'bank', label = '银行 (bank)' },
            { id = 'credit', label = '点数 (credit)' },
            { id = 'money', label = '现金 (money)' }
        }
    elseif framework == 'esx' then
        accounts = {
            { id = 'bank', label = '银行 (bank)' },
            { id = 'black_money', label = '黑钱 (black_money)' },
            { id = 'money', label = '现金 (money)' }
        }
    elseif framework == 'qbox' or framework == 'qbcore' then
        accounts = {
            { id = 'bank', label = '银行 (bank)' },
            { id = 'crypto', label = '加密货币 (crypto)' },
            { id = 'cash', label = '现金 (cash)' }
        }
    end

    return {
        framework = framework,
        money = hasFramework,
        items = (core ~= nil) or hasOxInv or (esx ~= nil),
        accounts = accounts,
        wechat = hasWechat,
        welcome = hasWelcome,
        status = hasStatus
    }
end

ZDM.lib.resolveIdentity = resolveIdentity
ZDM.lib.reviveOrHealTarget = reviveOrHealTarget
ZDM.lib.fillArmour = fillArmour
ZDM.lib.notify = notify
ZDM.lib.menuCapabilities = menuCapabilities
