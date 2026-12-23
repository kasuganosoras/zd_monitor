local ticketEnabled = GetConvar('zdAdmin-ticketEnabled', 'true') ~= 'false'
local ticketCommand = GetConvar('zdAdmin-ticketCommand', 'ticket')
local ticketKeybind = (GetConvar('zdAdmin-ticketKeybind', '') or ''):gsub('^%s+', ''):gsub('%s+$', '')

if not ticketCommand or ticketCommand == '' then
    ticketCommand = 'ticket'
end
ticketCommand = ticketCommand:gsub('^/', '')

local ticketOpen = false

local function round2(n)
    return math.floor((tonumber(n) or 0) * 100 + 0.5) / 100
end

local function collectNearbyEntities(ped, pCoords)
    local out = {}
    local pools = {
        { pool = 'CVehicle', kind = 'vehicle' },
        { pool = 'CPed', kind = 'ped' },
        { pool = 'CObject', kind = 'object' }
    }
    for _, cfg in ipairs(pools) do
        local ok, list = pcall(GetGamePool, cfg.pool)
        if ok and type(list) == 'table' then
            for _, ent in ipairs(list) do
                if ent ~= ped and DoesEntityExist(ent) then
                    local ec = GetEntityCoords(ent)
                    local dist = #(pCoords - ec)
                    if dist <= 35.0 then
                        local modelHash = GetEntityModel(ent)
                        local modelName = ''
                        if GetEntityArchetypeName then
                            local okName, arch = pcall(GetEntityArchetypeName, ent)
                            if okName and type(arch) == 'string' and arch ~= '' and arch ~= '0' then
                                modelName = arch
                            end
                        end
                        if modelName == '' and cfg.kind == 'vehicle' then
                            local disp = GetDisplayNameFromVehicleModel(modelHash)
                            if disp and disp ~= '' and disp ~= 'CARNOTFOUND' then
                                modelName = disp
                            end
                        end
                        out[#out + 1] = {
                            kind = cfg.kind,
                            model = modelHash,
                            model_name = modelName,
                            distance = round2(dist),
                            mission = IsEntityAMissionEntity(ent)
                        }
                        if #out >= 20 then
                            return out
                        end
                    end
                end
            end
        end
    end
    return out
end

local function collectNearbyPlayers(pCoords)
    local out = {}
    local myId = PlayerId()
    for _, pid in ipairs(GetActivePlayers()) do
        if pid ~= myId then
            local tPed = GetPlayerPed(pid)
            local dist = -1
            local inVeh = false
            if tPed ~= 0 and DoesEntityExist(tPed) then
                dist = round2(#(pCoords - GetEntityCoords(tPed)))
                inVeh = IsPedInAnyVehicle(tPed, false)
            end
            out[#out + 1] = {
                server_id = GetPlayerServerId(pid),
                name = GetPlayerName(pid) or ('Player_' .. tostring(GetPlayerServerId(pid))),
                distance = dist,
                in_vehicle = inVeh
            }
            if #out >= 30 then break end
        end
    end
    return out
end

local function collectClientSnapshot()
    local ped = PlayerPedId()
    local pid = PlayerId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local streetHash, crossingHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local streetName = GetStreetNameFromHashKey(streetHash) or ''
    local crossingName = crossingHash ~= 0 and (GetStreetNameFromHashKey(crossingHash) or '') or ''
    if crossingName ~= '' then
        streetName = streetName .. ' / ' .. crossingName
    end
    local zoneName = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
    if not zoneName or zoneName == 'NULL' then
        zoneName = GetNameOfZone(coords.x, coords.y, coords.z)
    end

    local _, weaponHash = GetCurrentPedWeapon(ped, true)
    local veh = GetVehiclePedIsIn(ped, false)
    local vehInfo = nil
    if veh ~= 0 and DoesEntityExist(veh) then
        local modelHash = GetEntityModel(veh)
        vehInfo = {
            model = modelHash,
            name = GetDisplayNameFromVehicleModel(modelHash),
            plate = GetVehicleNumberPlateText(veh),
            engine_health = round2(GetVehicleEngineHealth(veh)),
            body_health = round2(GetVehicleBodyHealth(veh)),
            fuel_level = round2(GetVehicleFuelLevel(veh))
        }
    end

    return {
        health = GetEntityHealth(ped),
        max_health = GetEntityMaxHealth(ped),
        armour = GetPedArmour(ped),
        is_dead = IsEntityDead(ped),
        is_ragdoll = IsPedRagdoll(ped),
        is_swimming = IsPedSwimming(ped),
        wanted_level = GetPlayerWantedLevel(pid),
        speed_kmh = round2(GetEntitySpeed(veh ~= 0 and veh or ped) * 3.6),
        coords = {
            x = round2(coords.x),
            y = round2(coords.y),
            z = round2(coords.z),
            heading = round2(heading)
        },
        street_name = streetName,
        zone_name = zoneName,
        interior_id = GetInteriorFromEntity(ped),
        game_time = string.format('%02d:%02d', GetClockHours(), GetClockMinutes()),
        weapon_hash = weaponHash,
        weapon_ammo = weaponHash ~= 0 and GetAmmoInPedWeapon(ped, weaponHash) or 0,
        in_vehicle = veh ~= 0,
        vehicle = vehInfo,
        nearby_entities = collectNearbyEntities(ped, coords),
        nearby_players = collectNearbyPlayers(coords),
        server_base_url = ''
    }
end

local function openTicketUI()
    if not ticketEnabled then
        TriggerEvent('zd:client:notify', '支持工单功能当前已关闭')
        return
    end
    if ticketOpen then return end
    ticketOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'ticketOpen',
        snapshot = collectClientSnapshot()
    })
    TriggerServerEvent('zd:server:ticketList', 1)
end

RegisterCommand(ticketCommand, function()
    openTicketUI()
end, false)

RegisterNetEvent('zd:client:openTicketUI', function()
    openTicketUI()
end)

RegisterNetEvent('zd:client:ticketEnabledChanged', function(enabled)
    ticketEnabled = enabled == true
    if not ticketEnabled and ticketOpen then
        ticketOpen = false
        SetNuiFocus(false, false)
        SendNUIMessage({ type = 'ticketForceClose' })
    end
end)

if ticketKeybind ~= '' then
    RegisterKeyMapping(ticketCommand, '打开 ZDAdmin 支持工单', 'keyboard', ticketKeybind)
end

CreateThread(function()
    Wait(1000)
    TriggerEvent('chat:addSuggestion', '/' .. ticketCommand, '打开玩家支持工单')
    print(('[ZDAdmin] 工单系统已加载: enabled=%s cmd=/%s key=%s'):format(tostring(ticketEnabled), ticketCommand, ticketKeybind ~= '' and ticketKeybind or 'disabled'))
end)

RegisterNUICallback('ticketClose', function(_, cb)
    ticketOpen = false
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterNUICallback('ticketRefreshList', function(data, cb)
    local page = tonumber(data and data.page) or 1
    TriggerServerEvent('zd:server:ticketList', page)
    cb('ok')
end)

RegisterNUICallback('ticketGetDetail', function(data, cb)
    TriggerServerEvent('zd:server:ticketDetail', data and data.ticket_id)
    cb('ok')
end)

RegisterNUICallback('ticketCreate', function(data, cb)
    local d = type(data) == 'table' and data or {}
    d.client_snapshot = collectClientSnapshot()
    TriggerServerEvent('zd:server:ticketCreate', d)
    cb('ok')
end)

RegisterNUICallback('ticketReply', function(data, cb)
    TriggerServerEvent('zd:server:ticketReply', data)
    cb('ok')
end)

RegisterNetEvent('zd:client:ticketList', function(ok, items, page, total, pageSize)
    SendNUIMessage({
        type = 'ticketList',
        ok = ok,
        items = items or {},
        page = page or 1,
        total = total or 0,
        page_size = pageSize or 20
    })
end)

RegisterNetEvent('zd:client:ticketDetail', function(ok, data)
    SendNUIMessage({ type = 'ticketDetail', ok = ok, data = data or {} })
end)

RegisterNetEvent('zd:client:ticketCreateResult', function(ok, data)
    SendNUIMessage({ type = 'ticketCreateResult', ok = ok, data = data or {} })
end)

RegisterNetEvent('zd:client:ticketReplyResult', function(ok, data)
    SendNUIMessage({ type = 'ticketReplyResult', ok = ok, data = data or {} })
end)
