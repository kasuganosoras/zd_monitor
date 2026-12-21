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
        else
            local core = fw.getCore and fw.getCore() or nil
            if core and core.Player and core.Player.GetData then
                local okC, pdata = pcall(core.Player.GetData, src)
                if okC and type(pdata) == 'table' then
                    if pdata.identifier and pdata.identifier ~= '' then
                        ident = tostring(pdata.identifier)
                    end
                    if pdata.name and pdata.name ~= '' then
                        name = tostring(pdata.name)
                    end
                end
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

-- 时间/天气资源探针：优先级 renewed-weathersync > cd_easytime > zerodream_weather
local function getTimeProvider()
    if GetResourceState('renewed-weathersync') == 'started' then return 'renewed-weathersync' end
    if GetResourceState('cd_easytime') == 'started' then return 'cd_easytime' end
    if GetResourceState('zerodream_weather') == 'started' then return 'zerodream_weather' end
    return nil
end

-- 常用天气类型（两个资源都支持这些 GTA 天气，调用时按提供者转换大小写）
local WEATHER_TYPES = {
    { id = 'extrasunny', label = '晴天 (extrasunny)' },
    { id = 'clear', label = '晴朗 (clear)' },
    { id = 'neutral', label = '中性 (neutral)' },
    { id = 'smog', label = '雾霾 (smog)' },
    { id = 'foggy', label = '大雾 (foggy)' },
    { id = 'overcast', label = '阴天 (overcast)' },
    { id = 'clouds', label = '多云 (clouds)' },
    { id = 'clearing', label = '转晴 (clearing)' },
    { id = 'rain', label = '下雨 (rain)' },
    { id = 'thunder', label = '雷雨 (thunder)' },
    { id = 'snow', label = '下雪 (snow)' },
    { id = 'blizzard', label = '暴雪 (blizzard)' },
    { id = 'snowlight', label = '小雪 (snowlight)' },
    { id = 'xmas', label = '圣诞 (xmas)' },
    { id = 'halloween', label = '万圣节 (halloween)' }
}

local function weatherCatalog()
    if not getTimeProvider() then return {} end
    local list = {}
    for _, w in ipairs(WEATHER_TYPES) do
        list[#list + 1] = { id = w.id, label = w.label }
    end
    return list
end

-- 读取当前时间/天气，供快捷菜单展示；失败时返回 nil，不影响设置功能
local function getWorldInfo()
    local provider = getTimeProvider()
    if provider == 'renewed-weathersync' then
        -- Renewed-Weathersync 核心状态存在 GlobalState，同时 provide 了 qb-weathersync 兼容层
        local gs = GlobalState
        local ct = gs.currentTime
        local wdata = gs.weather
        if type(ct) == 'table' then
            return {
                hour = tonumber(ct.hour) or 0,
                minute = tonumber(ct.minute) or 0,
                weather = (wdata and wdata.weather) and tostring(wdata.weather):lower() or '',
                frozen = gs.freezeTime == true
            }
        end
    elseif provider == 'cd_easytime' then
        local ok, data = pcall(function() return exports.cd_easytime:GetAllData() end)
        if ok and type(data) == 'table' then
            return {
                hour = tonumber(data.hours) or 0,
                minute = tonumber(data.mins) or 0,
                weather = tostring(data.weather or ''):lower(),
                frozen = data.freeze == true
            }
        end
    elseif provider == 'zerodream_weather' then
        local okT, t = pcall(function() return exports.zerodream_weather:getTime() end)
        local okW, w = pcall(function() return exports.zerodream_weather:getWeather() end)
        if okT and type(t) == 'table' then
            return {
                hour = tonumber(t.hour) or 0,
                minute = tonumber(t.minute) or 0,
                weather = okW and tostring(w or ''):lower() or '',
                frozen = false
            }
        end
    end
    return nil
end

ZDM.lib.getTimeProvider = getTimeProvider
ZDM.lib.weatherCatalog = weatherCatalog
ZDM.lib.getWorldInfo = getWorldInfo

-- 规范化天气 ID（只接受 weatherCatalog 中的类型），供菜单与面板动作共用
local function canonicalWeather(raw)
    local lower = tostring(raw or ''):lower()
    if lower == '' then return nil end
    for _, w in ipairs(weatherCatalog()) do
        if w.id == lower then return lower end
    end
    return nil
end

-- 设置时间：renewed-weathersync 通过 GlobalState.currentTime；cd_easytime 直接 SetTime；zerodream_weather 需保留当前 day
local function applyWorldTime(hour, minute)
    local provider = getTimeProvider()
    if provider == 'renewed-weathersync' then
        return pcall(function()
            GlobalState.currentTime = {
                hour = math.max(0, math.min(23, math.floor(hour))),
                minute = math.max(0, math.min(59, math.floor(minute)))
            }
        end)
    elseif provider == 'cd_easytime' then
        return pcall(function() exports.cd_easytime:SetTime(hour, minute) end)
    elseif provider == 'zerodream_weather' then
        local okT, t = pcall(function() return exports.zerodream_weather:getTime() end)
        local day = (okT and type(t) == 'table') and (tonumber(t.day) or 0) or 0
        return pcall(function() exports.zerodream_weather:setTime(day, hour, minute, 0, 0.0, false) end)
    end
    return false, '未检测到 renewed-weathersync / cd_easytime / zerodream_weather'
end

-- 设置天气：renewed-weathersync 通过 GlobalState.weather（大写枚举）；cd_easytime 用大写枚举；zerodream_weather 用小写并给一个过渡时长
local function applyWorldWeather(weather)
    local provider = getTimeProvider()
    if provider == 'renewed-weathersync' then
        -- Renewed-Weathersync 的 GlobalState.weather.weather 使用大写枚举（如 'EXTRASUNNY', 'RAIN'）
        return pcall(function()
            GlobalState.weather = {
                weather = string.upper(weather),
                time = 9999999999
            }
        end)
    elseif provider == 'cd_easytime' then
        return pcall(function() exports.cd_easytime:SetWeather(weather:upper()) end)
    elseif provider == 'zerodream_weather' then
        return pcall(function() exports.zerodream_weather:setWeather(weather, 10.0, false, false) end)
    end
    return false, '未检测到 renewed-weathersync / cd_easytime / zerodream_weather'
end

ZDM.lib.canonicalWeather = canonicalWeather
ZDM.lib.applyWorldTime = applyWorldTime
ZDM.lib.applyWorldWeather = applyWorldWeather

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
    local timeProvider = getTimeProvider()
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
        status = hasStatus,
        timeProvider = timeProvider,
        time = timeProvider ~= nil,
        weather = timeProvider ~= nil,
        timeInfo = getWorldInfo(),
        weatherTypes = weatherCatalog()
    }
end

ZDM.lib.resolveIdentity = resolveIdentity
ZDM.lib.reviveOrHealTarget = reviveOrHealTarget
ZDM.lib.fillArmour = fillArmour
ZDM.lib.notify = notify
ZDM.lib.menuCapabilities = menuCapabilities
