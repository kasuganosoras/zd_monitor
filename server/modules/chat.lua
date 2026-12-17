if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 聊天采集与自适应适配（chat）

    默认兼容 chat / esx_chat_theme / ice_chat(V2) 几种聊天实现，
    并支持通过面板「聊天插件自动适配」下发的自定义事件与字段映射。
]]

local lastChatCache = {}
local registeredCaptureEvents = {}

local function emitInGameChat(src, author, text)
    if not src or src <= 0 then return end
    local msg = tostring(text or '')
    if msg == '' or msg:sub(1, 1) == '/' then return end
    local now = os.time()
    local key = tostring(src) .. '|' .. msg
    if lastChatCache[key] and (now - lastChatCache[key]) <= 1 then
        return
    end
    lastChatCache[key] = now

    local ident, name = ZDM.lib.resolveIdentity(src)
    if name == '' then name = tostring(author or ('ID ' .. tostring(src))) end
    ZDM.post('/chat', {
        identifier = ident,
        sender = name,
        message = msg,
        time = now
    })
end

local function extractByPath(args, pathStr)
    if type(args) ~= 'table' or not pathStr or pathStr == '' then
        return nil
    end
    local clean = tostring(pathStr):gsub('^args%[?(%d+)%]?', '%1')
    local cur = args
    for seg in clean:gmatch('[^%.%[%]]+') do
        if type(cur) ~= 'table' then return nil end
        local idx = tonumber(seg)
        if idx ~= nil then
            -- JS/JSON 0-based index -> Lua 1-based index when current table is array-like
            if cur[idx + 1] ~= nil then
                cur = cur[idx + 1]
            else
                cur = cur[seg]
            end
        else
            cur = cur[seg]
        end
        if cur == nil then return nil end
    end
    return cur
end

local function checkGlobalMuted(src)
    local sid = tonumber(src) or 0
    if sid <= 0 then return false end
    if ZDM.state.globalMuted then
        CancelEvent()
        if ZDM.lib and ZDM.lib.notify then
            ZDM.lib.notify(sid, '当前处于全服禁言状态，暂无法发送聊天消息', 'warning')
        end
        return true
    end
    if ZDM.state.mutedPlayers and ZDM.state.mutedPlayers[tostring(sid)] then
        CancelEvent()
        if ZDM.lib and ZDM.lib.notify then
            ZDM.lib.notify(sid, '您已被管理员禁言，暂无法发送聊天消息', 'warning')
        end
        return true
    end
    return false
end

function ZDM.lib.isChatMuteSupported()
    if not ZDM.enabled then return false end
    local cfg = ZDM.state and ZDM.state.chatAdapter
    if type(cfg) == 'table' and cfg.enabled and tostring(cfg.capture_event or '') ~= '' then
        return true
    end
    for _, res in ipairs({ 'ice_chatV2', 'ice_chat', 'zerodream_chats', 'chat' }) do
        if GetResourceState(res) == 'started' then
            return true
        end
    end
    return false
end

-- 确保 zd_monitor 的聊天拦截事件处理器先于聊天资源注册，避免 CancelEvent 失效
CreateThread(function()
    Wait(1500)
    if not ZDM.enabled then return end
    for _, res in ipairs({ 'chat', 'ice_chatV2', 'ice_chat', 'zerodream_chats' }) do
        if GetResourceState(res) == 'started' then
            ExecuteCommand('restart ' .. res)
        end
    end
end)

function ZDM.applyChatAdapterConfig(cfg)
    if type(cfg) ~= 'table' then
        ZDM.state.chatAdapter = nil
        return
    end
    ZDM.state.chatAdapter = cfg
    local evName = tostring(cfg.capture_event or '')
    if cfg.enabled and evName ~= '' and not registeredCaptureEvents[evName] then
        registeredCaptureEvents[evName] = true
        RegisterNetEvent(evName, function(...)
            local src = tonumber(source) or 0
            if checkGlobalMuted(src) then return end
            local activeCfg = ZDM.state.chatAdapter
            if not activeCfg or not activeCfg.enabled or activeCfg.capture_event ~= evName then
                return
            end
            if src <= 0 then return end
            local args = { ... }
            local msgVal = extractByPath(args, activeCfg.message_path or 'args[0]')
            local authorVal = activeCfg.sender_path and activeCfg.sender_path ~= '' and extractByPath(args, activeCfg.sender_path) or nil
            if msgVal ~= nil then
                emitInGameChat(src, authorVal or GetPlayerName(src), tostring(msgVal))
            end
        end)
    end
end

local function reportChatProbeToPanel(report)
    if type(report) ~= 'table' then return end
    ZDM.post('/chat-probe/report', {
        probe_token = tostring(report.token or ''),
        direction = tostring(report.direction or ''),
        event = tostring(report.event or ''),
        target = report.target,
        source_id = tonumber(report.source_id) or 0,
        player_name = tostring(report.player_name or ''),
        args = type(report.args) == 'table' and report.args or {}
    }, function(code, body)
        if code ~= 200 then
            print('[ZDAdmin Probe] 上报事件失败 HTTP ' .. tostring(code) .. ': ' .. tostring(body))
        end
    end)
end

-- 跨资源导出供临时探针直接调用（仅限服务端导出，禁止客户端网络事件伪造上报）
exports('ReportChatProbe', reportChatProbeToPanel)

-- 默认内置兼容事件
AddEventHandler('chatMessage', function(sourceId, author, text)
    local sid = tonumber(sourceId) or tonumber(source) or 0
    if checkGlobalMuted(sid) then return end
    emitInGameChat(sid, author, text)
end)

AddEventHandler('_chat:messageEntered', function(author, _color, text)
    local sid = tonumber(source) or 0
    if checkGlobalMuted(sid) then return end
    emitInGameChat(sid, author, text)
end)

RegisterNetEvent('ice_chat:sendMessage', function(text)
    local src = tonumber(source) or 0
    if src <= 0 then return end
    if checkGlobalMuted(src) then return end
    emitInGameChat(src, GetPlayerName(src), text)
end)

RegisterNetEvent('zerodream_chats:sendChat', function(text)
    local src = tonumber(source) or 0
    if src <= 0 then return end
    if checkGlobalMuted(src) then return end
    emitInGameChat(src, GetPlayerName(src), text)
end)

-- 启动时从面板拉取已保存的聊天适配器配置
CreateThread(function()
    Wait(1200)
    ZDM.post('/chat-adapter/config', {}, function(code, body)
        if code == 200 and body then
            local ok, parsed = pcall(json.decode, body)
            if ok and type(parsed) == 'table' and type(parsed.config) == 'table' then
                ZDM.applyChatAdapterConfig(parsed.config)
            end
        end
    end)
end)
