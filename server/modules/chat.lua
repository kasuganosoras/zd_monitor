if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 聊天采集（chat）

    兼容 chat / esx_chat_theme / ice_chat(V2) 几种聊天实现，只做「记录 + 上报」，
    不拦截、不修改原文。换聊天插件时改这里。
]]

local lastChatCache = {}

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

AddEventHandler('chatMessage', function(sourceId, author, text)
    emitInGameChat(tonumber(sourceId) or tonumber(source), author, text)
end)

AddEventHandler('_chat:messageEntered', function(author, _color, text)
    emitInGameChat(tonumber(source), author, text)
end)

RegisterNetEvent('ice_chat:sendMessage', function(text)
    local src = tonumber(source)
    if not src or src <= 0 then return end
    emitInGameChat(src, GetPlayerName(src), text)
end)

ZDM.log('适配模块已加载: chat')
