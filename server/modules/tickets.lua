if not ZDM or not ZDM.enabled then return end

local function resolvePlayerIdents(src)
    local idents = {}
    local license = ''
    if GetPlayerIdentifiers then
        for _, v in ipairs(GetPlayerIdentifiers(src)) do
            local s = tostring(v)
            idents[#idents + 1] = s
            if license == '' and s:sub(1, 8) == 'license:' then
                license = s
            end
        end
    end
    if license == '' and #idents > 0 then
        license = idents[1]
    end
    return license, idents
end

local function isTicketEnabled()
    return GetConvar('zdAdmin-ticketEnabled', 'true') ~= 'false'
end

RegisterNetEvent('zd:server:ticketList', function(page)
    local src = source
    if not isTicketEnabled() then
        TriggerClientEvent('zd:client:ticketList', src, false, {}, 1, 0, 20)
        return
    end
    local license, idents = resolvePlayerIdents(src)
    local pageNum = math.max(1, math.floor(tonumber(page) or 1))
    ZDM.post('/tickets/list', {
        license = license,
        identifiers = idents,
        page = pageNum,
        page_size = 20
    }, function(code, body)
        local data = {}
        if code == 200 and body then
            local ok, parsed = pcall(json.decode, body)
            if ok and type(parsed) == 'table' then
                data = parsed
            end
        end
        TriggerClientEvent('zd:client:ticketList', src, code == 200, data.items or {},
            tonumber(data.page) or pageNum, tonumber(data.total) or 0, tonumber(data.page_size) or 20)
    end)
end)

RegisterNetEvent('zd:server:ticketDetail', function(ticketId)
    local src = source
    if not isTicketEnabled() then
        TriggerClientEvent('zd:client:ticketDetail', src, false, { error = '支持工单功能已关闭' })
        return
    end
    local license = resolvePlayerIdents(src)
    ZDM.post('/tickets/detail', {
        ticket_id = tonumber(ticketId) or 0,
        license = license
    }, function(code, body)
        local data = {}
        if body then
            local ok, parsed = pcall(json.decode, body)
            if ok and type(parsed) == 'table' then
                data = parsed
            end
        end
        TriggerClientEvent('zd:client:ticketDetail', src, code == 200, data)
    end)
end)

RegisterNetEvent('zd:server:ticketCreate', function(payload)
    local src = source
    if not isTicketEnabled() then
        TriggerClientEvent('zd:client:ticketCreateResult', src, false, { error = '支持工单功能已关闭' })
        return
    end
    local p = type(payload) == 'table' and payload or {}
    local license, idents = resolvePlayerIdents(src)
    local name = GetPlayerName(src) or ('Player_' .. tostring(src))
    if ZDM.lib and ZDM.lib.resolveIdentity then
        local okIdent, _, fwName = pcall(ZDM.lib.resolveIdentity, src)
        if okIdent and fwName and fwName ~= '' then
            name = tostring(fwName)
        end
    end
    ZDM.post('/tickets/create', {
        license = license,
        identifiers = idents,
        player_name = name,
        server_id = src,
        category = tostring(p.category or 'other'),
        title = tostring(p.title or ''),
        content = tostring(p.content or ''),
        screenshots = type(p.screenshots) == 'table' and p.screenshots or {},
        client_snapshot = type(p.client_snapshot) == 'table' and p.client_snapshot or {}
    }, function(code, body)
        local data = {}
        if body then
            local ok, parsed = pcall(json.decode, body)
            if ok and type(parsed) == 'table' then
                data = parsed
            end
        end
        TriggerClientEvent('zd:client:ticketCreateResult', src, code == 200, data)
    end)
end)

RegisterNetEvent('zd:server:ticketReply', function(payload)
    local src = source
    if not isTicketEnabled() then
        TriggerClientEvent('zd:client:ticketReplyResult', src, false, { error = '支持工单功能已关闭' })
        return
    end
    local p = type(payload) == 'table' and payload or {}
    local license = resolvePlayerIdents(src)
    local name = GetPlayerName(src) or ('Player_' .. tostring(src))
    if ZDM.lib and ZDM.lib.resolveIdentity then
        local okIdent, _, fwName = pcall(ZDM.lib.resolveIdentity, src)
        if okIdent and fwName and fwName ~= '' then
            name = tostring(fwName)
        end
    end
    ZDM.post('/tickets/reply', {
        ticket_id = tonumber(p.ticket_id) or 0,
        license = license,
        player_name = name,
        content = tostring(p.content or ''),
        attachments = type(p.attachments) == 'table' and p.attachments or {}
    }, function(code, body)
        local data = {}
        if body then
            local ok, parsed = pcall(json.decode, body)
            if ok and type(parsed) == 'table' then
                data = parsed
            end
        end
        TriggerClientEvent('zd:client:ticketReplyResult', src, code == 200, data)
    end)
end)

local ticketCmd = GetConvar('zdAdmin-ticketCommand', 'ticket'):gsub('^/', '')
if ticketCmd == '' then ticketCmd = 'ticket' end
RegisterCommand(ticketCmd, function(src)
    if src and src > 0 then
        if not isTicketEnabled() then
            TriggerClientEvent('zd:client:notify', src, '支持工单功能已关闭')
            return
        end
        TriggerClientEvent('zd:client:openTicketUI', src)
    end
end, false)
