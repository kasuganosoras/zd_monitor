local menuOpen = false
local nuiTyping = false
local cursorEnabled = false
-- 前向声明：下面 zd:client:openMenu 会用到，具体实现在文件末尾。
local resolveClientAdminUrl

local function applyMenuFocus()
    if not menuOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
        SendNUIMessage({ type = 'cursorState', enabled = false })
        return
    end
    local showCursor = nuiTyping or cursorEnabled
    SetNuiFocus(true, showCursor)
    SetNuiFocusKeepInput(not showCursor)
    SendNUIMessage({ type = 'cursorState', enabled = cursorEnabled })
end
local noclip = false
local godmode = false
local superjump = false
local invisible = false
local showIds = false
local unlimitedStamina = false
local fastRun = false
local fastSwim = false
local noRagdoll = false
local neverWanted = false
local everyoneIgnores = false
local stayInVehicle = false
local vehGodmode = false
local vehKeepClean = false
local vehBulletproof = false
local selfToggledVehicles = {}

local function rememberSelfVehicle(veh)
    if veh and veh ~= 0 then
        selfToggledVehicles[veh] = true
    end
end
local showCoords = false
local nightVision = false
local thermalVision = false
local menuRight = false
local spectatingId = nil
local savedSpectateCoords = nil

local function stopSpectating(silent)
    if not spectatingId then return end
    local ped = PlayerPedId()
    spectatingId = nil
    NetworkSetInSpectatorMode(false, ped)
    if savedSpectateCoords then
        RequestCollisionAtCoord(savedSpectateCoords.x, savedSpectateCoords.y, savedSpectateCoords.z)
        SetEntityCoordsNoOffset(ped, savedSpectateCoords.x, savedSpectateCoords.y, savedSpectateCoords.z, false, false, false)
    end
    SetEntityCollision(ped, not noclip, not noclip)
    FreezeEntityPosition(ped, noclip)
    SetEntityInvincible(ped, noclip or godmode)
    SetEntityVisible(ped, not invisible, false)
    savedSpectateCoords = nil
    SendNUIMessage({ type = 'spectateState', spectating = false })
    if not silent then
        notify('已退出观战模式')
    end
end

-- 管理员权限缓存（快捷菜单打开 / 服务器下发时更新，用于 Insert 快捷键与本地开关权限判断）
local adminAccess = false
local menuPerms = {}

local function hasPermission(required)
    if required == nil or required == '' then return true end
    if type(menuPerms) ~= 'table' then return false end
    local mod = tostring(required):match('^([^:]+):')
    for _, p in ipairs(menuPerms) do
        if p == '*' or p == required or (mod and p == (mod .. ':*')) then
            return true
        end
    end
    return false
end

-- ===== 头顶玩家 ID：1:1 移植 txAdmin resource/menu/client/cl_player_ids.lua =====
local playerGamerTags = {}
local playerIdsEnabled = false
local playerIdsDistance = GetConvarInt('zd_monitor-playerIdDistance', 150)

local GAMER_TAG_COMPONENT = {
    GamerName = 0,
    CrewTag = 1,
    HealthArmour = 2,
    BigText = 3,
    AudioIcon = 4,
    UsingMenu = 5,
    PassiveMode = 6,
    WantedStars = 7,
    Driver = 8,
    CoDriver = 9,
    Tagged = 12,
    GamerNameNearby = 13,
    Arrow = 14,
    Packages = 15,
    InvIfPedIsFollowing = 16,
    RankText = 17,
    Typing = 18
}

local function cleanAllGamerTags()
    for _, tag in pairs(playerGamerTags) do
        if IsMpGamerTagActive(tag.gamerTag) then
            RemoveMpGamerTag(tag.gamerTag)
        end
    end
    playerGamerTags = {}
end

local function setGamerTag(targetTag, pid)
    SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.GamerName, 1)

    SetMpGamerTagHealthBarColor(targetTag, 129)
    SetMpGamerTagAlpha(targetTag, GAMER_TAG_COMPONENT.HealthArmour, 255)
    SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.HealthArmour, 1)

    SetMpGamerTagAlpha(targetTag, GAMER_TAG_COMPONENT.AudioIcon, 255)
    if NetworkIsPlayerTalking(pid) then
        SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.AudioIcon, true)
        SetMpGamerTagColour(targetTag, GAMER_TAG_COMPONENT.AudioIcon, 12)
        SetMpGamerTagColour(targetTag, GAMER_TAG_COMPONENT.GamerName, 12)
    else
        SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.AudioIcon, false)
        SetMpGamerTagColour(targetTag, GAMER_TAG_COMPONENT.AudioIcon, 0)
        SetMpGamerTagColour(targetTag, GAMER_TAG_COMPONENT.GamerName, 0)
    end
end

local function clearGamerTag(targetTag)
    SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.GamerName, 0)
    SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.HealthArmour, 0)
    SetMpGamerTagVisibility(targetTag, GAMER_TAG_COMPONENT.AudioIcon, 0)
end

local function showGamerTags()
    local curCoords = GetEntityCoords(PlayerPedId())
    for _, pid in ipairs(GetActivePlayers()) do
        local targetPed = GetPlayerPed(pid)
        if targetPed ~= 0 then
            if
                not playerGamerTags[pid]
                or playerGamerTags[pid].ped ~= targetPed
                or not IsMpGamerTagActive(playerGamerTags[pid].gamerTag)
            then
                local playerName = string.sub(GetPlayerName(pid) or 'unknown', 1, 75)
                local playerStr = '[' .. GetPlayerServerId(pid) .. ']' .. ' ' .. playerName
                playerGamerTags[pid] = {
                    gamerTag = CreateFakeMpGamerTag(targetPed, playerStr, false, false, 0),
                    ped = targetPed
                }
            end

            local targetTag = playerGamerTags[pid].gamerTag
            if #(GetEntityCoords(targetPed) - curCoords) <= playerIdsDistance then
                setGamerTag(targetTag, pid)
            else
                clearGamerTag(targetTag)
            end
        end
    end
end

function SetPlayerIdsEnabled(enabled)
    enabled = enabled == true
    if playerIdsEnabled == enabled then return end
    playerIdsEnabled = enabled
    if enabled then
        CreateThread(function()
            while playerIdsEnabled do
                showGamerTags()
                Wait(250)
            end
            cleanAllGamerTags()
        end)
    else
        cleanAllGamerTags()
    end
end

local KVP_KEY = 'zd_menu_toggles_v1'
local TOGGLE_ACTIONS = {
    noclip = true,
    godmode = true,
    superjump = true,
    invisible = true,
    showIds = true,
    unlimitedStamina = true,
    fastRun = true,
    fastSwim = true,
    noRagdoll = true,
    neverWanted = true,
    everyoneIgnores = true,
    stayInVehicle = true,
    vehGodmode = true,
    vehKeepClean = true,
    vehBulletproof = true,
    showCoords = true,
    nightVision = true,
    thermalVision = true,
    menuRight = true
}

local function saveMenuToggles()
    SetResourceKvp(KVP_KEY, json.encode({
        noclip = noclip,
        godmode = godmode,
        superjump = superjump,
        invisible = invisible,
        showIds = showIds,
        unlimitedStamina = unlimitedStamina,
        fastRun = fastRun,
        fastSwim = fastSwim,
        noRagdoll = noRagdoll,
        neverWanted = neverWanted,
        everyoneIgnores = everyoneIgnores,
        stayInVehicle = stayInVehicle,
        vehGodmode = vehGodmode,
        vehKeepClean = vehKeepClean,
        vehBulletproof = vehBulletproof,
        showCoords = showCoords,
        nightVision = nightVision,
        thermalVision = thermalVision,
        menuRight = menuRight
    }))
end

local function applyPersistentToggles(forceReset)
    local ped = PlayerPedId()
    local pid = PlayerId()
    if ped ~= 0 then
        local inVeh = IsPedInAnyVehicle(ped, false)
        if forceReset and not inVeh then
            SetEntityCollision(ped, true, true)
            FreezeEntityPosition(ped, false)
        end
        if godmode or forceReset then
            SetEntityInvincible(ped, godmode)
        end
        if invisible or forceReset then
            SetEntityVisible(ped, not invisible, false)
        end
        if noRagdoll or forceReset then
            SetPedCanRagdoll(ped, not noRagdoll)
        end
        if stayInVehicle or forceReset then
            SetPedCanBeKnockedOffVehicle(ped, stayInVehicle and 1 or 0)
            SetPedConfigFlag(ped, 32, not stayInVehicle)
        end
    end
    if fastRun or forceReset then
        SetRunSprintMultiplierForPlayer(pid, fastRun and 1.49 or 1.0)
    end
    if fastSwim or forceReset then
        SetSwimMultiplierForPlayer(pid, fastSwim and 1.49 or 1.0)
    end
    if neverWanted then
        ClearPlayerWantedLevel(pid)
        SetMaxWantedLevel(0)
    elseif forceReset then
        SetMaxWantedLevel(5)
    end
    if everyoneIgnores or forceReset then
        SetEveryoneIgnorePlayer(pid, everyoneIgnores)
    end
    if nightVision or forceReset then
        SetNightvision(nightVision)
    end
    if thermalVision or forceReset then
        SetSeethrough(thermalVision)
    end
end

local function loadMenuToggles()
    -- 重生/重连时先强制退出 NoClip，避免相机/冻结状态残留
    if IsNoClipEnabled() then SetNoClipEnabled(false) end
    noclip = false
    local raw = GetResourceKvpString(KVP_KEY)
    if not raw or raw == '' then return end
    local ok, saved = pcall(json.decode, raw)
    if not ok or type(saved) ~= 'table' then return end
    -- NoClip 不随 KVP 自动恢复：相机状态无法跨重生保持，旧行为会把玩家冻在原地
    if saved.noclip ~= nil then noclip = false end
    if saved.godmode ~= nil then godmode = saved.godmode == true end
    if saved.superjump ~= nil then superjump = saved.superjump == true end
    if saved.invisible ~= nil then invisible = saved.invisible == true end
    if saved.showIds ~= nil then showIds = saved.showIds == true end
    if saved.unlimitedStamina ~= nil then unlimitedStamina = saved.unlimitedStamina == true end
    if saved.fastRun ~= nil then fastRun = saved.fastRun == true end
    if saved.fastSwim ~= nil then fastSwim = saved.fastSwim == true end
    if saved.noRagdoll ~= nil then noRagdoll = saved.noRagdoll == true end
    if saved.neverWanted ~= nil then neverWanted = saved.neverWanted == true end
    if saved.everyoneIgnores ~= nil then everyoneIgnores = saved.everyoneIgnores == true end
    if saved.stayInVehicle ~= nil then stayInVehicle = saved.stayInVehicle == true end
    if saved.vehGodmode ~= nil then vehGodmode = saved.vehGodmode == true end
    if saved.vehKeepClean ~= nil then vehKeepClean = saved.vehKeepClean == true end
    if saved.vehBulletproof ~= nil then vehBulletproof = saved.vehBulletproof == true end
    if saved.showCoords ~= nil then showCoords = saved.showCoords == true end
    if saved.nightVision ~= nil then nightVision = saved.nightVision == true end
    if saved.thermalVision ~= nil then thermalVision = saved.thermalVision == true end
    if saved.menuRight ~= nil then menuRight = saved.menuRight == true end
    applyPersistentToggles()
    SetPlayerIdsEnabled(showIds)
end

local function resetRuntimeToggles()
    noclip = false
    godmode = false
    superjump = false
    invisible = false
    showIds = false
    unlimitedStamina = false
    fastRun = false
    fastSwim = false
    noRagdoll = false
    neverWanted = false
    everyoneIgnores = false
    stayInVehicle = false
    vehGodmode = false
    vehKeepClean = false
    vehBulletproof = false
    showCoords = false
    nightVision = false
    thermalVision = false
    menuRight = false
    SetPlayerIdsEnabled(false)
end

local function resetVehicleSelfToggles()
    local function resetOne(veh)
        if veh and veh ~= 0 and DoesEntityExist(veh) then
            SetEntityInvincible(veh, false)
            SetVehicleCanBeVisiblyDamaged(veh, true)
            SetVehicleTyresCanBurst(veh, true)
        end
    end
    for veh in pairs(selfToggledVehicles) do
        resetOne(tonumber(veh))
    end
    resetOne(GetVehiclePedIsIn(PlayerPedId(), false))
    selfToggledVehicles = {}
end

local function revokeSelfTogglesIfDemoted()
    if IsNoClipEnabled() then SetNoClipEnabled(false) end
    local hadActive = noclip or godmode or invisible or noRagdoll or stayInVehicle or fastRun or fastSwim or neverWanted or everyoneIgnores or nightVision or thermalVision or vehGodmode or vehKeepClean or vehBulletproof
    noclip = false
    resetRuntimeToggles()
    resetVehicleSelfToggles()
    if hadActive then
        applyPersistentToggles(true)
    end
    saveMenuToggles()
end

local selfPermRequestSeq = 0
local lastSelfPermResponseSeq = 0
local function requestSelfToggleCheck()
    selfPermRequestSeq = selfPermRequestSeq + 1
    TriggerServerEvent('zd:server:checkSelfToggles', selfPermRequestSeq)
end

RegisterNetEvent('zd:client:applySavedToggles', function(allowed, perms, seq)
    if seq and lastSelfPermResponseSeq > seq then
        return
    end
    if seq then
        lastSelfPermResponseSeq = seq
    end
    adminAccess = allowed == true
    menuPerms = type(perms) == 'table' and perms or {}
    if not allowed or not hasPermission('players:edit') then
        revokeSelfTogglesIfDemoted()
        return
    end
    loadMenuToggles()
end)

-- 面板修改管理员/权限组后立即触发权限复核；非管理员不发起请求。
RegisterNetEvent('zd:client:refreshAdminPermissions', function()
    if adminAccess then
        requestSelfToggleCheck()
    end
end)

CreateThread(function()
    while not NetworkIsPlayerActive(PlayerId()) or PlayerPedId() == 0 do
        Wait(250)
    end
    requestSelfToggleCheck()
end)

AddEventHandler('playerSpawned', function()
    SetTimeout(500, function()
        requestSelfToggleCheck()
    end)
end)

local function notify(msg)
    local text = tostring(msg or '')
    if GetResourceState('qbx_core') == 'started' then
        local ok = pcall(function() exports.qbx_core:Notify(text, 'primary') end)
        if ok then return end
    elseif GetResourceState('qb-core') == 'started' then
        TriggerEvent('QBCore:Notify', text, 'primary')
        return
    elseif GetResourceState('es_extended') == 'started' then
        TriggerEvent('esx:showNotification', text)
        return
    elseif GetResourceState('ox_lib') == 'started' then
        local ok = pcall(function() exports.ox_lib:notify({ title = 'ZDAdmin', description = text, type = 'inform' }) end)
        if ok then return end
    end
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName('[ZDAdmin] ' .. text)
    EndTextCommandThefeedPostTicker(false, true)
end

RegisterNetEvent('zd:client:notify', function(msg)
    notify(msg)
end)

RegisterNetEvent('zd:client:announce', function(author, msg)
    SendNUIMessage({ type = 'announce', author = author, message = msg })
    notify(('公告 (%s): %s'):format(author, msg))
end)

RegisterNetEvent('zd:client:warn', function(author, reason)
    SetNuiFocus(true, true)
    SendNUIMessage({ type = 'warn', author = author, reason = reason })
end)

RegisterNetEvent('zd:client:openMenu', function(data)
    adminAccess = true
    menuPerms = type(data.perms) == 'table' and data.perms or {}
    if not hasPermission('players:edit') then
        revokeSelfTogglesIfDemoted()
    end
    menuOpen = true
    nuiTyping = false
    cursorEnabled = false
    applyMenuFocus()
    local logoUrl = ''
    if data.adminUrl and data.adminUrl ~= '' then
        logoUrl = resolveClientAdminUrl(data.adminUrl) .. '/api/v1/public/server-icon'
    end
    SendNUIMessage({
        type = 'open',
        players = data.players or {},
        perms = data.perms or {},
        capabilities = data.capabilities or {},
        version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '1.0.0',
        logoUrl = logoUrl,
        myServerId = data.myServerId or GetPlayerServerId(PlayerId()),
        state = {
            noclip = noclip,
            godmode = godmode,
            superjump = superjump,
            invisible = invisible,
            showIds = showIds,
            unlimitedStamina = unlimitedStamina,
            fastRun = fastRun,
            fastSwim = fastSwim,
            noRagdoll = noRagdoll,
            neverWanted = neverWanted,
            everyoneIgnores = everyoneIgnores,
            stayInVehicle = stayInVehicle,
            vehGodmode = vehGodmode,
            vehKeepClean = vehKeepClean,
            vehBulletproof = vehBulletproof,
            showCoords = showCoords,
            nightVision = nightVision,
            thermalVision = thermalVision,
            menuRight = menuRight,
            spectating = spectatingId ~= nil,
            inVehicle = IsPedInAnyVehicle(PlayerPedId(), false)
        }
    })
end)

RegisterNetEvent('zd:client:updatePlayers', function(players)
    if menuOpen then
        SendNUIMessage({ type = 'players', players = players or {} })
    end
end)

local menuCommand = (GetConvar('zdAdmin-menuCommand', 'zd') or ''):gsub('^/', ''):gsub('^%s+', ''):gsub('%s+$', '')
if menuCommand == '' then menuCommand = 'zd' end

RegisterCommand(menuCommand, function()
    TriggerServerEvent('zd:server:requestOpenMenu')
end, false)

if menuCommand ~= 'tx' then
    RegisterCommand('tx', function()
        TriggerServerEvent('zd:server:requestOpenMenu')
    end, false)
end

local menuKeybind = (GetConvar('zdAdmin-menuKeybind', '') or ''):gsub('^%s+', ''):gsub('%s+$', '')
if menuKeybind ~= '' then
    RegisterKeyMapping(menuCommand, '打开 ZDAdmin 快捷管理菜单', 'keyboard', menuKeybind)
end

RegisterNUICallback('close', function(_, cb)
    menuOpen = false
    nuiTyping = false
    cursorEnabled = false
    applyMenuFocus()
    cb('ok')
end)

RegisterNUICallback('setTyping', function(data, cb)
    nuiTyping = data and data.typing == true
    applyMenuFocus()
    cb('ok')
end)

RegisterNUICallback('toggleCursor', function(data, cb)
    if menuOpen then
        if data and data.set ~= nil then
            cursorEnabled = data.set == true
        else
            cursorEnabled = not cursorEnabled
        end
        applyMenuFocus()
    end
    cb({ enabled = cursorEnabled })
end)

CreateThread(function()
    while true do
        if menuOpen then
            Wait(0)
            DisableControlAction(0, 19, true) -- Character Wheel (Left Alt)
            if not nuiTyping and not cursorEnabled then
                DisableControlAction(0, 172, true) -- Phone Up (ArrowUp)
                DisableControlAction(0, 173, true) -- Phone Down (ArrowDown)
                DisableControlAction(0, 174, true) -- Phone Left (ArrowLeft)
                DisableControlAction(0, 175, true) -- Phone Right (ArrowRight)
                DisableControlAction(0, 177, true) -- Phone Cancel (Backspace/ESC)
                DisableControlAction(0, 200, true) -- FrontendPause (ESC)
            end
        else
            Wait(200)
        end
    end
end)

RegisterNUICallback('ackWarn', function(_, cb)
    applyMenuFocus()
    cb('ok')
end)

RegisterNUICallback('refreshPlayers', function(_, cb)
    if not adminAccess or not hasPermission('players:view') then cb({ ok = false, error = 'forbidden' }) return end
    TriggerServerEvent('zd:server:refreshPlayers')
    cb('ok')
end)

local function toggleNoClipSelf(silent)
    if not adminAccess then
        if not silent then notify('没有权限使用 NoClip') end
        return
    end
    if not hasPermission('players:edit') then
        if not silent then notify('权限不足，无法使用 NoClip') end
        return
    end
    local nextState = not IsNoClipEnabled()
    SetNoClipEnabled(nextState)
    noclip = nextState
    notify('NoClip（自由视角）: ' .. (nextState and '开启' or '关闭'))

    -- txAdmin 同款闪电粒子：本地播放，并同步给附近的玩家
    CreatePlayerModePtfxLoop(PlayerPedId())
    local nearby = {}
    for _, player in ipairs(GetActivePlayers()) do
        if player ~= PlayerId() then
            nearby[#nearby + 1] = GetPlayerServerId(player)
        end
    end
    TriggerServerEvent('zd:server:ptfxSync', nearby)
end

local noclipCommand = (GetConvar('zdAdmin-noclipCommand', 'zd:noclip') or ''):gsub('^/', ''):gsub('^%s+', ''):gsub('%s+$', '')
if noclipCommand == '' then noclipCommand = 'zd:noclip' end

RegisterCommand(noclipCommand, function()
    if IsNuiFocused() or menuOpen or nuiTyping then return end
    if not adminAccess then return end
    toggleNoClipSelf(true)
end, false)

local noclipKeybind = (GetConvar('zdAdmin-noclipKeybind', '') or ''):gsub('^%s+', ''):gsub('%s+$', '')
if noclipKeybind ~= '' then
    RegisterKeyMapping(noclipCommand, 'ZDAdmin NoClip 开关', 'keyboard', noclipKeybind)
end

RegisterNUICallback('selfAction', function(data, cb)
    if not adminAccess then cb({ ok = false, error = 'forbidden' }) return end
    local act = data and data.action or ''
    -- 复制当前坐标是只读的本地操作，允许所有已认证管理员使用
    if act ~= 'copyCoords' and not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local ped = PlayerPedId()
    local inVehOverride = nil

    if act == 'noclip' then
        toggleNoClipSelf(false)
    elseif act == 'godmode' then
        godmode = not godmode
        SetEntityInvincible(ped, godmode or noclip)
        SetPlayerInvincible(PlayerId(), godmode or noclip)
        SetEntityProofs(ped, godmode or noclip, godmode or noclip, godmode or noclip, godmode or noclip, godmode or noclip, godmode or noclip, godmode or noclip, godmode or noclip)
        notify('神仙模式: ' .. (godmode and '开启' or '关闭'))
    elseif act == 'superjump' then
        superjump = not superjump
        notify('超级跳: ' .. (superjump and '开启' or '关闭'))
    elseif act == 'invisible' then
        invisible = not invisible
        SetEntityVisible(ped, not invisible, false)
        notify('隐身模式: ' .. (invisible and '开启' or '关闭'))
    elseif act == 'showIds' then
        showIds = not showIds
        SetPlayerIdsEnabled(showIds)
        notify('头顶玩家 ID: ' .. (showIds and '开启' or '关闭'))
    elseif act == 'unlimitedStamina' then
        unlimitedStamina = not unlimitedStamina
        notify('无限体力: ' .. (unlimitedStamina and '开启' or '关闭'))
    elseif act == 'fastRun' then
        fastRun = not fastRun
        SetRunSprintMultiplierForPlayer(PlayerId(), fastRun and 1.49 or 1.0)
        notify('快速奔跑: ' .. (fastRun and '开启' or '关闭'))
    elseif act == 'fastSwim' then
        fastSwim = not fastSwim
        SetSwimMultiplierForPlayer(PlayerId(), fastSwim and 1.49 or 1.0)
        notify('快速游泳: ' .. (fastSwim and '开启' or '关闭'))
    elseif act == 'noRagdoll' then
        noRagdoll = not noRagdoll
        SetPedCanRagdoll(ped, not noRagdoll)
        notify('永不摔倒: ' .. (noRagdoll and '开启' or '关闭'))
    elseif act == 'neverWanted' then
        neverWanted = not neverWanted
        if neverWanted then
            ClearPlayerWantedLevel(PlayerId())
            SetMaxWantedLevel(0)
        else
            SetMaxWantedLevel(5)
        end
        notify('永不被通缉: ' .. (neverWanted and '开启' or '关闭'))
    elseif act == 'everyoneIgnores' then
        everyoneIgnores = not everyoneIgnores
        SetEveryoneIgnorePlayer(PlayerId(), everyoneIgnores)
        notify('AI 忽略玩家: ' .. (everyoneIgnores and '开启' or '关闭'))
    elseif act == 'stayInVehicle' then
        stayInVehicle = not stayInVehicle
        SetPedCanBeKnockedOffVehicle(ped, stayInVehicle and 1 or 0)
        SetPedConfigFlag(ped, 32, not stayInVehicle)
        notify('防甩飞/留在载具: ' .. (stayInVehicle and '开启' or '关闭'))
    elseif act == 'heal' then
        TriggerServerEvent('zd:server:selfHeal')
        if IsEntityDead(ped) then
            local c = GetEntityCoords(ped)
            NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
        end
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        ClearPedBloodDamage(ped)
        ResetPedVisibleDamage(ped)
        notify('已治疗满血（护甲需单独补充）')
    elseif act == 'armour' then
        SetPedArmour(ped, 100)
        notify('已补满护甲')
    elseif act == 'cleanPlayer' then
        ClearPedBloodDamage(ped)
        ResetPedVisibleDamage(ped)
        ClearPedWetness(ped)
        notify('已清洁人物外观')
    elseif act == 'copyCoords' then
        local c = GetEntityCoords(ped)
        local h = GetEntityHeading(ped)
        local text = (data and data.withHeading)
            and string.format('%.2f, %.2f, %.2f, %.2f', c.x, c.y, c.z, h)
            or string.format('%.2f, %.2f, %.2f', c.x, c.y, c.z)
        SendNUIMessage({ type = 'copyText', text = text })
        notify('已复制自身坐标: ' .. text)
    elseif act == 'tpWaypoint' then
        local blip = GetFirstBlipInfoId(8)
        if not DoesBlipExist(blip) then
            notify('请先在地图上设置导航标记点')
        else
            local c = GetBlipInfoIdCoord(blip)
            local ent = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or ped
            local found, z = false, 0.0
            for height = 100.0, 1000.0, 50.0 do
                SetEntityCoordsNoOffset(ent, c.x, c.y, height, false, false, false)
                Wait(20)
                found, z = GetGroundZFor_3dCoord(c.x, c.y, height, false)
                if found then break end
            end
            SetEntityCoordsNoOffset(ent, c.x, c.y, found and (z + 1.0) or c.z, false, false, false)
            notify('已传送至地图标记点')
        end
    elseif act == 'tpCoords' then
        local x, y, z = tonumber(data.x), tonumber(data.y), tonumber(data.z)
        if x and y and z then
            local ent = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or ped
            SetEntityCoordsNoOffset(ent, x, y, z, false, false, false)
            notify('已传送至指定坐标')
        end
    elseif act == 'spawnVehicle' then
        local modelName = tostring(data.model or ''):gsub('%s+', '')
        if modelName ~= '' then
            local hash = GetHashKey(modelName)
            if IsModelInCdimage(hash) and IsModelAVehicle(hash) then
                RequestModel(hash)
                local tries = 0
                while not HasModelLoaded(hash) and tries < 100 do
                    Wait(25)
                    tries = tries + 1
                end
                if HasModelLoaded(hash) then
                    local c = GetEntityCoords(ped)
                    local h = GetEntityHeading(ped)
                    local veh = CreateVehicle(hash, c.x, c.y, c.z + 0.5, h, true, false)
                    SetPedIntoVehicle(ped, veh, -1)
                    SetModelAsNoLongerNeeded(hash)
                    Wait(50)
                    inVehOverride = true
                    notify('已刷出载具: ' .. modelName)
                end
            else
                notify('无效的载具模型: ' .. modelName)
            end
        end
    elseif act == 'fixVehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetVehicleFixed(veh)
            SetVehicleDeformationFixed(veh)
            SetVehicleEngineHealth(veh, 1000.0)
            SetVehicleDirtLevel(veh, 0.0)
            notify('当前载具已修复')
        else
            notify('请先坐入载具中')
        end
    elseif act == 'deleteVehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetEntityAsMissionEntity(veh, true, true)
            DeleteVehicle(veh)
            inVehOverride = false
            notify('已删除当前载具')
        else
            notify('请先坐入载具中')
        end
    elseif act == 'flipVehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetVehicleOnGroundProperly(veh)
            notify('已翻正当前载具')
        else
            notify('请先坐入载具中')
        end
    elseif act == 'washVehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetVehicleDirtLevel(veh, 0.0)
            WashDecalsFromVehicle(veh, 1.0)
            notify('已清洗当前载具')
        else
            notify('请先坐入载具中')
        end
    elseif act == 'tpNearestVehicle' then
        local curVeh = GetVehiclePedIsIn(ped, false)
        local pCoords = GetEntityCoords(ped)
        local nearestVeh = 0
        local nearestDist = 999999.0
        for _, v in ipairs(GetGamePool('CVehicle')) do
            if v ~= curVeh and DoesEntityExist(v) then
                local dist = #(pCoords - GetEntityCoords(v))
                if dist < nearestDist then
                    nearestDist = dist
                    nearestVeh = v
                end
            end
        end
        if nearestVeh == 0 then
            notify('附近没有可用载具')
        else
            local maxPass = GetVehicleMaxNumberOfPassengers(nearestVeh)
            local freeSeat = nil
            for s = -1, maxPass - 1 do
                if IsVehicleSeatFree(nearestVeh, s) then
                    freeSeat = s
                    break
                end
            end
            if freeSeat ~= nil then
                SetPedIntoVehicle(ped, nearestVeh, freeSeat)
                inVehOverride = true
                notify('已传送至最近载具')
            else
                local off = GetOffsetFromEntityInWorldCoords(nearestVeh, -1.5, 0.0, 0.5)
                SetEntityCoordsNoOffset(ped, off.x, off.y, off.z, false, false, false)
                notify('最近载具已满员，已传送至载具旁')
            end
        end
    elseif act == 'cycleSeat' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh == 0 then
            notify('请先坐入载具中')
        else
            local maxPass = GetVehicleMaxNumberOfPassengers(veh)
            local totalSeats = maxPass + 1
            local curSeat = -1
            for s = -1, maxPass - 1 do
                if GetPedInVehicleSeat(veh, s) == ped then
                    curSeat = s
                    break
                end
            end
            local nextSeat = nil
            for offset = 1, totalSeats - 1 do
                local candidate = ((curSeat + 1 + offset) % totalSeats) - 1
                if IsVehicleSeatFree(veh, candidate) then
                    nextSeat = candidate
                    break
                end
            end
            if nextSeat ~= nil then
                SetPedIntoVehicle(ped, veh, nextSeat)
                local seatLabel = nextSeat == -1 and '驾驶座' or (nextSeat == 0 and '副驾驶' or ('座位 #' .. tostring(nextSeat + 2)))
                notify('已切换至 ' .. seatLabel)
            else
                notify('没有其他空余座位')
            end
        end
    elseif act == 'vehGodmode' then
        vehGodmode = not vehGodmode
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            if vehGodmode then rememberSelfVehicle(veh) end
            SetEntityInvincible(veh, vehGodmode)
            SetVehicleCanBeVisiblyDamaged(veh, not vehGodmode)
        end
        notify('载具无敌: ' .. (vehGodmode and '开启' or '关闭'))
    elseif act == 'vehKeepClean' then
        vehKeepClean = not vehKeepClean
        if vehKeepClean then rememberSelfVehicle(GetVehiclePedIsIn(ped, false)) end
        notify('保持载具洁净: ' .. (vehKeepClean and '开启' or '关闭'))
    elseif act == 'vehBulletproof' then
        vehBulletproof = not vehBulletproof
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            if vehBulletproof then rememberSelfVehicle(veh) end
            SetVehicleTyresCanBurst(veh, not vehBulletproof)
        end
        notify('防爆轮胎: ' .. (vehBulletproof and '开启' or '关闭'))
    elseif act == 'toggleEngine' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            local running = GetIsVehicleEngineRunning(veh)
            SetVehicleEngineOn(veh, not running, true, true)
            notify('载具引擎: ' .. (not running and '已启动' or '已熄火'))
        else
            notify('请先坐入载具中')
        end
    elseif act == 'toggleDoor' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            local doorIdx = tonumber(data.door)
            -- 损坏 / 脱落的车门角度不可靠（常常停在 1.0），若参与判断会让
            -- 「全部开/关」永远判定为需要关闭，导致其他车门都打不开。
            local function doorBroken(i)
                local d = IsVehicleDoorDamaged(veh, i)
                return d == true or d == 1
            end
            local function doorOpened(i)
                return GetVehicleDoorAngleRatio(veh, i) > 0.1
            end
            if doorIdx == -1 then
                local anyOpen = false
                for i = 0, 5 do
                    if not doorBroken(i) and doorOpened(i) then
                        anyOpen = true
                        break
                    end
                end
                for i = 0, 5 do
                    if anyOpen then
                        pcall(SetVehicleDoorShut, veh, i, false)
                    else
                        -- 逐个 pcall：单个损坏车门报错不会中断其他车门
                        pcall(SetVehicleDoorOpen, veh, i, false, false)
                    end
                end
            elseif doorIdx ~= nil then
                local opened = (not doorBroken(doorIdx)) and doorOpened(doorIdx)
                if opened then
                    pcall(SetVehicleDoorShut, veh, doorIdx, false)
                else
                    pcall(SetVehicleDoorOpen, veh, doorIdx, false, false)
                end
            end
        else
            notify('请先坐入载具中')
        end
    elseif act == 'setPlate' then
        local veh = GetVehiclePedIsIn(ped, false)
        local plate = tostring(data.plate or ''):sub(1, 8)
        if veh ~= 0 and plate ~= '' then
            SetVehicleNumberPlateText(veh, plate)
            notify('车牌已修改为: ' .. plate)
        elseif veh == 0 then
            notify('请先坐入载具中')
        end
    elseif act == 'maxTuneVehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetVehicleModKit(veh, 0)
            for _, modType in ipairs({ 11, 12, 13, 15, 16 }) do
                local maxMod = GetNumVehicleMods(veh, modType) - 1
                if maxMod >= 0 then
                    SetVehicleMod(veh, modType, maxMod, false)
                end
            end
            ToggleVehicleMod(veh, 18, true) -- Turbo
            notify('已应用满级性能改装')
        else
            notify('请先坐入载具中')
        end
    elseif act == 'showCoords' then
        showCoords = not showCoords
        notify('实时坐标显示: ' .. (showCoords and '开启' or '关闭'))
    elseif act == 'nightVision' then
        nightVision = not nightVision
        if nightVision and thermalVision then
            thermalVision = false
            SetSeethrough(false)
        end
        SetNightvision(nightVision)
        notify('夜视仪: ' .. (nightVision and '开启' or '关闭'))
    elseif act == 'thermalVision' then
        thermalVision = not thermalVision
        if thermalVision and nightVision then
            nightVision = false
            SetNightvision(false)
        end
        SetSeethrough(thermalVision)
        notify('热成像: ' .. (thermalVision and '开启' or '关闭'))
    elseif act == 'menuRight' then
        menuRight = not menuRight
        notify('右侧显示菜单: ' .. (menuRight and '开启' or '关闭'))
    elseif act == 'stopSpectate' then
        stopSpectating(false)
    end
    if TOGGLE_ACTIONS[act] then
        saveMenuToggles()
    end
    cb({
        noclip = noclip,
        godmode = godmode,
        superjump = superjump,
        invisible = invisible,
        showIds = showIds,
        unlimitedStamina = unlimitedStamina,
        fastRun = fastRun,
        fastSwim = fastSwim,
        noRagdoll = noRagdoll,
        neverWanted = neverWanted,
        everyoneIgnores = everyoneIgnores,
        stayInVehicle = stayInVehicle,
        vehGodmode = vehGodmode,
        vehKeepClean = vehKeepClean,
        vehBulletproof = vehBulletproof,
        showCoords = showCoords,
        nightVision = nightVision,
        thermalVision = thermalVision,
        menuRight = menuRight,
        spectating = spectatingId ~= nil,
        inVehicle = (inVehOverride ~= nil) and inVehOverride or IsPedInAnyVehicle(ped, false)
    })
end)

local function getModLabel(veh, slot, idx)
    if idx < 0 then return '原厂 (Stock)' end
    local lbl = GetModTextLabel(veh, slot, idx)
    if lbl and lbl ~= '' then
        local txt = GetLabelText(lbl)
        if txt and txt ~= 'NULL' and txt ~= '' then
            return txt
        end
    end
    return ('#%d'):format(idx + 1)
end

-- 车辆颜色数量探测：GTA 原版 0-159，后续版本追加了变色龙等颜色（161+），
-- 不同游戏版本 / carcols 扩展下上限不一致，这里直接从游戏读取。
-- 做法：逐个测试 SetVehicleColours 后回读是否被接受，得到最大可用索引，
-- 探测过程都在同一帧内完成（不会出现闪烁），结束后立即恢复原色并缓存结果。
local PAINT_PROBE_LIMIT = 255
local maxPaintIndexCache = nil

local function applyPaintIndex(veh, kind, idx, pearl, allowModColor)
    if kind == 'primary' then
        local _, s = GetVehicleColours(veh)
        SetVehicleColours(veh, idx, s)
        if GetVehicleColours(veh) == idx then return true end
        -- 部分版本（变色龙 / 扩展 carcols）需要走 mod color 才能写入
        if allowModColor and idx >= 160 and SetVehicleModColor_1 and GetVehicleModColor_1 then
            SetVehicleModColor_1(veh, 1, idx, pearl)
            local _, c = GetVehicleModColor_1(veh)
            if c == idx then return true end
        end
    elseif kind == 'secondary' then
        local p = GetVehicleColours(veh)
        SetVehicleColours(veh, p, idx)
        local _, s = GetVehicleColours(veh)
        if s == idx then return true end
        if allowModColor and idx >= 160 and SetVehicleModColor_2 and GetVehicleModColor_2 then
            SetVehicleModColor_2(veh, 1, idx, pearl)
            local _, c = GetVehicleModColor_2(veh)
            if c == idx then return true end
        end
    end
    return false
end

local function probeMaxPaintIndex(veh)
    if maxPaintIndexCache then return maxPaintIndexCache end
    if not veh or veh == 0 or not DoesEntityExist(veh) then return 159 end
    local ok, result = pcall(function()
        SetVehicleModKit(veh, 0)
        local p, s = GetVehicleColours(veh)
        local pearl, wc = GetVehicleExtraColours(veh)
        local mt1, c1, pl1 = nil, nil, nil
        local mt2, c2, pl2 = nil, nil, nil
        if GetVehicleModColor_1 then mt1, c1, pl1 = GetVehicleModColor_1(veh) end
        if GetVehicleModColor_2 then mt2, c2, pl2 = GetVehicleModColor_2(veh) end

        local best = 159
        local miss = 0
        for idx = 160, PAINT_PROBE_LIMIT do
            if applyPaintIndex(veh, 'primary', idx, pearl, false) then
                best = idx
                miss = 0
            else
                miss = miss + 1
                if miss >= 8 then break end
            end
        end

        SetVehicleColours(veh, p, s)
        SetVehicleExtraColours(veh, pearl, wc)
        if mt1 and SetVehicleModColor_1 then SetVehicleModColor_1(veh, mt1, c1, pl1) end
        if mt2 and SetVehicleModColor_2 then SetVehicleModColor_2(veh, mt2, c2, pl2) end
        return best
    end)
    if not ok or type(result) ~= 'number' then
        return 159
    end
    maxPaintIndexCache = result
    return result
end

local function collectVehicleModInfo(veh)
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return nil
    end
    SetVehicleModKit(veh, 0)
    local primary, secondary = GetVehicleColours(veh)
    local pearl, wheelCol = GetVehicleExtraColours(veh)
    local interiorCol = GetVehicleInteriorColour(veh)
    local dashCol = GetVehicleDashboardColour(veh)
    local nr, ng, nb = GetVehicleNeonLightsColour(veh)
    local sr, sg, sb = GetVehicleTyreSmokeColor(veh)

    local slots = {}
    local skipSlots = { [18] = true, [20] = true, [22] = true, [23] = true, [24] = true }
    for slot = 0, 48 do
        if not skipSlots[slot] then
            local cnt = GetNumVehicleMods(veh, slot)
            if cnt > 0 then
                local labels = {}
                for i = 0, cnt - 1 do
                    labels[#labels + 1] = getModLabel(veh, slot, i)
                end
                slots[#slots + 1] = {
                    slot = slot,
                    count = cnt,
                    current = GetVehicleMod(veh, slot),
                    labels = labels
                }
            end
        end
    end

    local extras = {}
    for i = 0, 20 do
        if DoesExtraExist(veh, i) then
            extras[#extras + 1] = {
                id = i,
                on = IsVehicleExtraTurnedOn(veh, i) == 1 or IsVehicleExtraTurnedOn(veh, i) == true
            }
        end
    end

    return {
        slots = slots,
        turbo = IsToggleModOn(veh, 18) == 1 or IsToggleModOn(veh, 18) == true,
        tireSmoke = IsToggleModOn(veh, 20) == 1 or IsToggleModOn(veh, 20) == true,
        xenon = IsToggleModOn(veh, 22) == 1 or IsToggleModOn(veh, 22) == true,
        xenonColor = GetVehicleXenonLightsColor(veh),
        wheelType = GetVehicleWheelType(veh),
        frontWheel = GetVehicleMod(veh, 23),
        frontWheelCount = GetNumVehicleMods(veh, 23),
        backWheel = GetVehicleMod(veh, 24),
        backWheelCount = GetNumVehicleMods(veh, 24),
        customTires = GetVehicleModVariation(veh, 23) == 1 or GetVehicleModVariation(veh, 23) == true,
        primary = primary,
        secondary = secondary,
        maxColor = probeMaxPaintIndex(veh),
        pearlescent = pearl,
        wheelColor = wheelCol,
        interiorColor = interiorCol,
        dashboardColor = dashCol,
        windowTint = GetVehicleWindowTint(veh),
        plateIndex = GetVehicleNumberPlateTextIndex(veh),
        plateText = GetVehicleNumberPlateText(veh),
        liveryCount = GetVehicleLiveryCount(veh),
        livery = GetVehicleLivery(veh),
        neon = {
            IsVehicleNeonLightEnabled(veh, 0) == 1 or IsVehicleNeonLightEnabled(veh, 0) == true,
            IsVehicleNeonLightEnabled(veh, 1) == 1 or IsVehicleNeonLightEnabled(veh, 1) == true,
            IsVehicleNeonLightEnabled(veh, 2) == 1 or IsVehicleNeonLightEnabled(veh, 2) == true,
            IsVehicleNeonLightEnabled(veh, 3) == 1 or IsVehicleNeonLightEnabled(veh, 3) == true
        },
        neonColor = { nr, ng, nb },
        smokeColor = { sr, sg, sb },
        extras = extras
    }
end

RegisterNUICallback('getVehicleModInfo', function(_, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        cb({ inVehicle = false })
        return
    end
    cb({ inVehicle = true, info = collectVehicleModInfo(veh) })
end)

local SAVED_VEHICLES_KVP = 'zd_saved_vehicles_v1'

local function loadSavedVehicles()
    local raw = GetResourceKvpString(SAVED_VEHICLES_KVP)
    if not raw or raw == '' then return {} end
    local ok, list = pcall(json.decode, raw)
    if not ok or type(list) ~= 'table' then return {} end
    return list
end

local function saveSavedVehicles(list)
    SetResourceKvp(SAVED_VEHICLES_KVP, json.encode(list or {}))
end

local function isVehicleModelAvailable(entry)
    local hash = tonumber(entry and entry.model) or 0
    if hash == 0 and entry and entry.modelName and entry.modelName ~= '' then
        hash = GetHashKey(entry.modelName)
    end
    if hash == 0 then return false, 0 end
    local valid = IsModelInCdimage(hash) and IsModelAVehicle(hash)
    return valid == true or valid == 1, hash
end

local function collectVehicleSaveData(veh, customName)
    SetVehicleModKit(veh, 0)
    local model = GetEntityModel(veh)
    local modelName = GetDisplayNameFromVehicleModel(model) or tostring(model)
    local displayName = GetLabelText(modelName)
    if not displayName or displayName == 'NULL' or displayName == '' then
        displayName = modelName
    end
    local primary, secondary = GetVehicleColours(veh)
    local pearl, wheelCol = GetVehicleExtraColours(veh)
    local interiorCol = GetVehicleInteriorColour(veh)
    local dashCol = GetVehicleDashboardColour(veh)
    local nr, ng, nb = GetVehicleNeonLightsColour(veh)
    local sr, sg, sb = GetVehicleTyreSmokeColor(veh)
    local hasCustomPri = GetIsVehiclePrimaryColourCustom(veh) == 1 or GetIsVehiclePrimaryColourCustom(veh) == true
    local cpr, cpg, cpb = GetVehicleCustomPrimaryColour(veh)
    local hasCustomSec = GetIsVehicleSecondaryColourCustom(veh) == 1 or GetIsVehicleSecondaryColourCustom(veh) == true
    local csr, csg, csb = GetVehicleCustomSecondaryColour(veh)

    local mods = {}
    local skipSlots = { [18] = true, [20] = true, [22] = true, [23] = true, [24] = true }
    for slot = 0, 48 do
        if not skipSlots[slot] then
            local val = GetVehicleMod(veh, slot)
            if val ~= nil and val >= 0 then
                mods[#mods + 1] = { slot = slot, value = val }
            end
        end
    end

    local extras = {}
    for i = 0, 20 do
        if DoesExtraExist(veh, i) then
            extras[#extras + 1] = {
                id = i,
                on = IsVehicleExtraTurnedOn(veh, i) == 1 or IsVehicleExtraTurnedOn(veh, i) == true
            }
        end
    end

    local name = tostring(customName or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then
        name = displayName
    end

    return {
        id = tostring(GetGameTimer()) .. '_' .. tostring(math.random(1000, 9999)),
        name = name,
        model = model,
        modelName = modelName,
        displayName = displayName,
        primary = primary,
        secondary = secondary,
        customPrimary = hasCustomPri and { cpr, cpg, cpb } or nil,
        customSecondary = hasCustomSec and { csr, csg, csb } or nil,
        pearlescent = pearl,
        wheelColor = wheelCol,
        interiorColor = interiorCol,
        dashboardColor = dashCol,
        windowTint = GetVehicleWindowTint(veh),
        plateIndex = GetVehicleNumberPlateTextIndex(veh),
        plateText = GetVehicleNumberPlateText(veh),
        wheelType = GetVehicleWheelType(veh),
        frontWheel = GetVehicleMod(veh, 23),
        backWheel = GetVehicleMod(veh, 24),
        customTires = GetVehicleModVariation(veh, 23) == 1 or GetVehicleModVariation(veh, 23) == true,
        turbo = IsToggleModOn(veh, 18) == 1 or IsToggleModOn(veh, 18) == true,
        tireSmoke = IsToggleModOn(veh, 20) == 1 or IsToggleModOn(veh, 20) == true,
        xenon = IsToggleModOn(veh, 22) == 1 or IsToggleModOn(veh, 22) == true,
        xenonColor = GetVehicleXenonLightsColor(veh),
        liveryCount = GetVehicleLiveryCount(veh),
        livery = GetVehicleLivery(veh),
        neon = {
            IsVehicleNeonLightEnabled(veh, 0) == 1 or IsVehicleNeonLightEnabled(veh, 0) == true,
            IsVehicleNeonLightEnabled(veh, 1) == 1 or IsVehicleNeonLightEnabled(veh, 1) == true,
            IsVehicleNeonLightEnabled(veh, 2) == 1 or IsVehicleNeonLightEnabled(veh, 2) == true,
            IsVehicleNeonLightEnabled(veh, 3) == 1 or IsVehicleNeonLightEnabled(veh, 3) == true
        },
        neonColor = { nr, ng, nb },
        smokeColor = { sr, sg, sb },
        mods = mods,
        extras = extras,
        bulletproofTires = not GetVehicleTyresCanBurst(veh)
    }
end

local function applyVehicleSaveData(veh, v)
    SetVehicleModKit(veh, 0)
    if v.wheelType ~= nil then
        SetVehicleWheelType(veh, tonumber(v.wheelType) or 0)
    end
    local customTires = v.customTires == true
    if type(v.mods) == 'table' then
        for _, m in ipairs(v.mods) do
            SetVehicleMod(veh, tonumber(m.slot) or 0, tonumber(m.value) or -1, customTires)
        end
    end
    if v.frontWheel ~= nil and tonumber(v.frontWheel) >= 0 then
        SetVehicleMod(veh, 23, tonumber(v.frontWheel), customTires)
    end
    if v.backWheel ~= nil and tonumber(v.backWheel) >= 0 then
        SetVehicleMod(veh, 24, tonumber(v.backWheel), customTires)
    end
    ToggleVehicleMod(veh, 18, v.turbo == true)
    ToggleVehicleMod(veh, 20, v.tireSmoke == true)
    ToggleVehicleMod(veh, 22, v.xenon == true)
    if v.xenonColor ~= nil then
        SetVehicleXenonLightsColor(veh, tonumber(v.xenonColor) or -1)
    end
    if type(v.smokeColor) == 'table' and #v.smokeColor >= 3 then
        SetVehicleTyreSmokeColor(veh, tonumber(v.smokeColor[1]) or 255, tonumber(v.smokeColor[2]) or 255, tonumber(v.smokeColor[3]) or 255)
    end
    SetVehicleColours(veh, tonumber(v.primary) or 0, tonumber(v.secondary) or 0)
    if type(v.customPrimary) == 'table' and #v.customPrimary >= 3 then
        SetVehicleCustomPrimaryColour(veh, tonumber(v.customPrimary[1]) or 0, tonumber(v.customPrimary[2]) or 0, tonumber(v.customPrimary[3]) or 0)
    end
    if type(v.customSecondary) == 'table' and #v.customSecondary >= 3 then
        SetVehicleCustomSecondaryColour(veh, tonumber(v.customSecondary[1]) or 0, tonumber(v.customSecondary[2]) or 0, tonumber(v.customSecondary[3]) or 0)
    end
    SetVehicleExtraColours(veh, tonumber(v.pearlescent) or 0, tonumber(v.wheelColor) or 0)
    if v.interiorColor ~= nil then
        SetVehicleInteriorColour(veh, tonumber(v.interiorColor) or 0)
    end
    if v.dashboardColor ~= nil then
        SetVehicleDashboardColour(veh, tonumber(v.dashboardColor) or 0)
    end
    if v.windowTint ~= nil then
        SetVehicleWindowTint(veh, tonumber(v.windowTint) or 0)
    end
    if v.plateIndex ~= nil then
        SetVehicleNumberPlateTextIndex(veh, tonumber(v.plateIndex) or 0)
    end
    if v.plateText ~= nil and tostring(v.plateText) ~= '' then
        SetVehicleNumberPlateText(veh, tostring(v.plateText):sub(1, 8))
    end
    if (tonumber(v.liveryCount) or 0) > 0 and v.livery ~= nil and tonumber(v.livery) >= 0 then
        SetVehicleLivery(veh, tonumber(v.livery))
    end
    if type(v.neon) == 'table' then
        for i = 0, 3 do
            SetVehicleNeonLightEnabled(veh, i, v.neon[i + 1] == true)
        end
    end
    if type(v.neonColor) == 'table' and #v.neonColor >= 3 then
        SetVehicleNeonLightsColour(veh, tonumber(v.neonColor[1]) or 255, tonumber(v.neonColor[2]) or 255, tonumber(v.neonColor[3]) or 255)
    end
    if type(v.extras) == 'table' then
        for _, ex in ipairs(v.extras) do
            local eid = tonumber(ex.id)
            if eid ~= nil and DoesExtraExist(veh, eid) then
                SetVehicleExtra(veh, eid, ex.on and 0 or 1)
            end
        end
    end
    if v.bulletproofTires then
        SetVehicleTyresCanBurst(veh, false)
    end
end

local function buildSavedVehiclesList()
    local list = loadSavedVehicles()
    local out = {}
    for _, v in ipairs(list) do
        local exists = isVehicleModelAvailable(v)
        out[#out + 1] = {
            id = v.id,
            name = v.name,
            model = v.model,
            modelName = v.modelName,
            displayName = v.displayName,
            plateText = v.plateText,
            exists = exists
        }
    end
    return out
end

RegisterNUICallback('getSavedVehicles', function(_, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, vehicles = {} }) return end
    cb({ vehicles = buildSavedVehiclesList() })
end)

RegisterNUICallback('saveCurrentVehicle', function(data, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        notify('请先坐入载具中再保存')
        cb({ ok = false, vehicles = buildSavedVehiclesList() })
        return
    end
    local entry = collectVehicleSaveData(veh, data and data.name)
    local list = loadSavedVehicles()
    table.insert(list, 1, entry)
    saveSavedVehicles(list)
    notify('已保存载具: ' .. entry.name)
    cb({ ok = true, vehicles = buildSavedVehiclesList() })
end)

RegisterNUICallback('spawnSavedVehicle', function(data, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local id = tostring(data and data.id or '')
    local list = loadSavedVehicles()
    local target = nil
    for _, v in ipairs(list) do
        if tostring(v.id) == id then
            target = v
            break
        end
    end
    if not target then
        notify('未找到该已保存载具')
        cb({ ok = false })
        return
    end
    local exists, hash = isVehicleModelAvailable(target)
    if not exists then
        notify('该载具模型在当前服务器不存在，无法刷出')
        cb({ ok = false })
        return
    end
    RequestModel(hash)
    local tries = 0
    while not HasModelLoaded(hash) and tries < 100 do
        Wait(25)
        tries = tries + 1
    end
    if not HasModelLoaded(hash) then
        notify('载具模型加载超时')
        cb({ ok = false })
        return
    end
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local h = GetEntityHeading(ped)
    local veh = CreateVehicle(hash, c.x, c.y, c.z + 0.5, h, true, false)
    SetModelAsNoLongerNeeded(hash)
    applyVehicleSaveData(veh, target)
    SetPedIntoVehicle(ped, veh, -1)
    Wait(50)
    notify('已刷出已保存载具: ' .. tostring(target.name))
    cb({ ok = true, inVehicle = true })
end)

RegisterNUICallback('renameSavedVehicle', function(data, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local id = tostring(data and data.id or '')
    local newName = tostring(data and data.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if newName == '' then
        cb({ ok = false, vehicles = buildSavedVehiclesList() })
        return
    end
    local list = loadSavedVehicles()
    for _, v in ipairs(list) do
        if tostring(v.id) == id then
            v.name = newName
            break
        end
    end
    saveSavedVehicles(list)
    notify('已重命名保存载具为: ' .. newName)
    cb({ ok = true, vehicles = buildSavedVehiclesList() })
end)

RegisterNUICallback('deleteSavedVehicle', function(data, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local id = tostring(data and data.id or '')
    local list = loadSavedVehicles()
    local nextList = {}
    for _, v in ipairs(list) do
        if tostring(v.id) ~= id then
            nextList[#nextList + 1] = v
        end
    end
    saveSavedVehicles(nextList)
    notify('已删除已保存载具')
    cb({ ok = true, vehicles = buildSavedVehiclesList() })
end)

RegisterNUICallback('vehModAction', function(data, cb)
    if not adminAccess or not hasPermission('players:edit') then cb({ ok = false, error = 'forbidden' }) return end
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        notify('请先坐入载具中')
        cb({ ok = false, inVehicle = false })
        return
    end
    SetVehicleModKit(veh, 0)
    local act = data and data.action or ''

    if act == 'setMod' then
        local slot = tonumber(data.slot)
        local val = tonumber(data.value)
        if slot ~= nil and val ~= nil then
            local custom = (slot == 23 or slot == 24) and GetVehicleModVariation(veh, 23) or false
            SetVehicleMod(veh, slot, val, custom)
        end
    elseif act == 'toggleMod' then
        local slot = tonumber(data.slot)
        if slot ~= nil then
            local cur = IsToggleModOn(veh, slot) == 1 or IsToggleModOn(veh, slot) == true
            ToggleVehicleMod(veh, slot, not cur)
        end
    elseif act == 'setWheelType' then
        local wt = tonumber(data.value) or 0
        SetVehicleWheelType(veh, wt)
        SetVehicleMod(veh, 23, -1, GetVehicleModVariation(veh, 23))
    elseif act == 'toggleCustomTires' then
        local cur = GetVehicleModVariation(veh, 23) == 1 or GetVehicleModVariation(veh, 23) == true
        SetVehicleMod(veh, 23, GetVehicleMod(veh, 23), not cur)
        if GetNumVehicleMods(veh, 24) > 0 then
            SetVehicleMod(veh, 24, GetVehicleMod(veh, 24), not cur)
        end
    elseif act == 'setColor' then
        local kind = data.kind
        local val = tonumber(data.value) or 0
        local p, s = GetVehicleColours(veh)
        local pearl, wc = GetVehicleExtraColours(veh)
        if kind == 'primary' then
            ClearVehicleCustomPrimaryColour(veh)
            applyPaintIndex(veh, 'primary', val, pearl, true)
        elseif kind == 'secondary' then
            ClearVehicleCustomSecondaryColour(veh)
            applyPaintIndex(veh, 'secondary', val, pearl, true)
        elseif kind == 'pearlescent' then
            SetVehicleExtraColours(veh, val, wc)
        elseif kind == 'wheelColor' then
            SetVehicleExtraColours(veh, pearl, val)
        elseif kind == 'interiorColor' then
            SetVehicleInteriorColour(veh, val)
        elseif kind == 'dashboardColor' then
            SetVehicleDashboardColour(veh, val)
        end
    elseif act == 'setCustomColor' then
        local kind = data.kind
        local r, g, b = tonumber(data.r) or 0, tonumber(data.g) or 0, tonumber(data.b) or 0
        if kind == 'primary' then
            SetVehicleCustomPrimaryColour(veh, r, g, b)
        elseif kind == 'secondary' then
            SetVehicleCustomSecondaryColour(veh, r, g, b)
        end
    elseif act == 'setWindowTint' then
        SetVehicleWindowTint(veh, tonumber(data.value) or 0)
    elseif act == 'setPlateIndex' then
        SetVehicleNumberPlateTextIndex(veh, tonumber(data.value) or 0)
    elseif act == 'setLivery' then
        SetVehicleLivery(veh, tonumber(data.value) or 0)
    elseif act == 'setXenonColor' then
        ToggleVehicleMod(veh, 22, true)
        SetVehicleXenonLightsColor(veh, tonumber(data.value) or -1)
    elseif act == 'setSmokeColor' then
        ToggleVehicleMod(veh, 20, true)
        SetVehicleTyreSmokeColor(veh, tonumber(data.r) or 255, tonumber(data.g) or 255, tonumber(data.b) or 255)
    elseif act == 'toggleNeon' then
        local idx = tonumber(data.index)
        if idx == -1 then
            local anyOn = false
            for i = 0, 3 do
                if IsVehicleNeonLightEnabled(veh, i) then anyOn = true break end
            end
            for i = 0, 3 do
                SetVehicleNeonLightEnabled(veh, i, not anyOn)
            end
        elseif idx ~= nil then
            local cur = IsVehicleNeonLightEnabled(veh, idx)
            SetVehicleNeonLightEnabled(veh, idx, not cur)
        end
    elseif act == 'setNeonColor' then
        SetVehicleNeonLightsColour(veh, tonumber(data.r) or 255, tonumber(data.g) or 255, tonumber(data.b) or 255)
    elseif act == 'toggleExtra' then
        local eid = tonumber(data.id)
        if eid ~= nil and DoesExtraExist(veh, eid) then
            local cur = IsVehicleExtraTurnedOn(veh, eid) == 1 or IsVehicleExtraTurnedOn(veh, eid) == true
            SetVehicleExtra(veh, eid, cur and 1 or 0)
        end
    end

    cb({ ok = true, inVehicle = true, info = collectVehicleModInfo(veh) })
end)

RegisterNUICallback('worldAction', function(data, cb)
    if not adminAccess then cb('forbidden') return end
    local act = data and data.action or ''
    local payload = data and (data.payload or data.message or data.radius or data.extra) or ''
    TriggerServerEvent('zd:server:playerAction', 0, act, payload)
    cb('ok')
end)

RegisterNUICallback('playerAction', function(data, cb)
    if not adminAccess then cb('forbidden') return end
    TriggerServerEvent('zd:server:playerAction', data.targetId, data.action, data.extra, data.durationMinutes, data.payload)
    cb('ok')
end)

RegisterNUICallback('copyPlayerCoords', function(data, cb)
    if not adminAccess or not hasPermission('players:view') then cb('forbidden') return end
    TriggerServerEvent('zd:server:getPlayerCoords', data and data.targetId, data and data.withHeading == true)
    cb('ok')
end)

RegisterNetEvent('zd:client:copyText', function(text, notice)
    local val = tostring(text or '')
    if val == '' then return end
    SendNUIMessage({ type = 'copyText', text = val })
    notify(notice or ('已复制: ' .. val))
end)

RegisterNetEvent('zd:client:teleportCoords', function(x, y, z)
    local ped = PlayerPedId()
    local ent = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or ped
    SetEntityCoordsNoOffset(ent, x, y, z, false, false, false)
end)

RegisterNetEvent('zd:client:heal', function()
    local ped = PlayerPedId()
    if IsEntityDead(ped) then
        local c = GetEntityCoords(ped)
        NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
        ped = PlayerPedId()
    end
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    ResetPedVisibleDamage(ped)
end)

RegisterNetEvent('zd:client:armour', function()
    local ped = PlayerPedId()
    SetPedArmour(ped, 100)
end)

local isFrozen = false

RegisterNetEvent('zd:client:freeze', function(state)
    isFrozen = (state == true)
    FreezeEntityPosition(PlayerPedId(), isFrozen)
end)

CreateThread(function()
    while true do
        if isFrozen then
            local ped = PlayerPedId()
            if ped ~= 0 and DoesEntityExist(ped) then
                FreezeEntityPosition(ped, true)
            end
            Wait(500)
        else
            Wait(1500)
        end
    end
end)

RegisterNetEvent('zd:client:clearArea', function(x, y, z, radius)
    local r = tonumber(radius) or 100.0
    local center = vector3(x + 0.0, y + 0.0, z + 0.0)
    local pedCount, vehCount = 0, 0

    for _, v in ipairs(GetGamePool('CVehicle')) do
        if DoesEntityExist(v) and #(GetEntityCoords(v) - center) <= r then
            local hasPlayer = false
            for seat = -1, GetVehicleMaxNumberOfPassengers(v) - 1 do
                local occ = GetPedInVehicleSeat(v, seat)
                if occ ~= 0 and IsPedAPlayer(occ) then
                    hasPlayer = true
                    break
                end
            end
            if not hasPlayer then
                SetEntityAsMissionEntity(v, true, true)
                DeleteVehicle(v)
                if not DoesEntityExist(v) then vehCount = vehCount + 1 end
            end
        end
    end

    for _, p in ipairs(GetGamePool('CPed')) do
        if DoesEntityExist(p) and not IsPedAPlayer(p) and #(GetEntityCoords(p) - center) <= r then
            SetEntityAsMissionEntity(p, true, true)
            DeletePed(p)
            if not DoesEntityExist(p) then pedCount = pedCount + 1 end
        end
    end

    ClearAreaOfVehicles(center.x, center.y, center.z, r, false, false, false, false, false)
    ClearAreaOfPeds(center.x, center.y, center.z, r, 1)
    notify(('已清理 %.0f 米内 %d 辆载具与 %d 个 NPC'):format(r, vehCount, pedCount))
end)

RegisterNetEvent('zd:client:spectate', function(tid, x, y, z)
    local ped = PlayerPedId()
    if not spectatingId then
        savedSpectateCoords = GetEntityCoords(ped)
    end
    spectatingId = tid
    SendNUIMessage({ type = 'spectateState', spectating = true })

    if IsPedInAnyVehicle(ped, false) then
        ClearPedTasksImmediately(ped)
    end
    SetEntityCollision(ped, false, false)
    SetEntityVisible(ped, false, false)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(ped, x, y, z - 15.0, false, false, false)

    local targetPed = 0
    for _ = 1, 40 do
        local targetPlayer = GetPlayerFromServerId(tid)
        if targetPlayer ~= -1 then
            local tp = GetPlayerPed(targetPlayer)
            if tp ~= 0 and DoesEntityExist(tp) then
                targetPed = tp
                break
            end
        end
        Wait(100)
    end

    if spectatingId ~= tid then
        return
    end
    if targetPed == 0 then
        stopSpectating(true)
        notify('观战失败：目标玩家实体未就绪或已离开')
        return
    end

    NetworkSetInSpectatorMode(true, targetPed)
    notify('已进入观战模式（按 Backspace 或在菜单中可随时退出）')

    CreateThread(function()
        while spectatingId == tid do
            Wait(0)
            local targetPlayer = GetPlayerFromServerId(tid)
            local tp = targetPlayer ~= -1 and GetPlayerPed(targetPlayer) or 0
            if tp == 0 or not DoesEntityExist(tp) then
                stopSpectating(true)
                notify('目标玩家已离开，已自动退出观战')
                break
            end
            local tc = GetEntityCoords(tp)
            local mc = GetEntityCoords(PlayerPedId())
            if #(tc - mc) > 50.0 then
                RequestCollisionAtCoord(tc.x, tc.y, tc.z)
                SetEntityCoordsNoOffset(PlayerPedId(), tc.x, tc.y, tc.z - 15.0, false, false, false)
            end
            if not menuOpen and not IsPauseMenuActive() and not IsNuiFocused() then
                BeginTextCommandDisplayHelp('STRING')
                AddTextComponentSubstringPlayerName('正在观战玩家 · 按 ~INPUT_FRONTEND_CANCEL~ 退出观战')
                EndTextCommandDisplayHelp(0, false, true, -1)
                if IsControlJustPressed(0, 177) then
                    stopSpectating(false)
                    break
                end
            end
        end
    end)
end)

-- NoClip 已迁移到 client/cl_noclip.lua（txAdmin freecam 1:1 移植）；这里只保留 SuperJump
CreateThread(function()
    while true do
        if superjump then
            SetSuperJumpThisFrame(PlayerId())
            Wait(0)
        else
            Wait(200)
        end
    end
end)

-- vMenu 状态维持 & 实时坐标显示循环
CreateThread(function()
    while true do
        local anyActive = unlimitedStamina or neverWanted or noRagdoll or stayInVehicle or vehGodmode or vehKeepClean or vehBulletproof or showCoords
        if anyActive then
            local ped = PlayerPedId()
            local player = PlayerId()
            if unlimitedStamina then RestorePlayerStamina(player, 1.0) end
            if neverWanted then
                ClearPlayerWantedLevel(player)
                SetMaxWantedLevel(0)
            end
            if noRagdoll then SetPedCanRagdoll(ped, false) end
            if stayInVehicle then
                SetPedCanBeKnockedOffVehicle(ped, 1)
                SetPedConfigFlag(ped, 32, false)
            end
            local veh = GetVehiclePedIsIn(ped, false)
            if veh ~= 0 then
                if vehGodmode or vehKeepClean or vehBulletproof then
                    rememberSelfVehicle(veh)
                end
                if vehGodmode then
                    SetEntityInvincible(veh, true)
                    SetVehicleCanBeVisiblyDamaged(veh, false)
                end
                if vehKeepClean then SetVehicleDirtLevel(veh, 0.0) end
                if vehBulletproof then SetVehicleTyresCanBurst(veh, false) end
            end
            if showCoords then
                local ent = veh ~= 0 and veh or ped
                local c = GetEntityCoords(ent)
                local h = GetEntityHeading(ent)
                SetTextScale(0.34, 0.34)
                SetTextFont(0)
                SetTextProportional(1)
                SetTextCentre(true)
                SetTextColour(241, 245, 249, 240)
                SetTextOutline()
                SetTextEntry('STRING')
                AddTextComponentString(('X: %.2f   Y: %.2f   Z: %.2f   H: %.1f'):format(c.x, c.y, c.z, h))
                DrawText(0.5, 0.036)
            end
            Wait(0)
        else
            Wait(300)
        end
    end
end)

-- 头顶玩家 ID 改用 MP GamerTag（带血/护甲条），线程由 SetPlayerIdsEnabled 管理

-- 合并自 zerodream_adminapi：客户端远程操作执行
RegisterNetEvent('zd_monitor:clientAction', function(action, data)
    local ped = PlayerPedId()
    if action == 'teleport' and data then
        if data.find_ground then
            CreateThread(function()
                DoScreenFadeOut(300)
                local fadeStart = GetGameTimer()
                while not IsScreenFadedOut() and (GetGameTimer() - fadeStart) < 1000 do
                    Wait(10)
                end

                local p = PlayerPedId()
                local target = p
                local inVeh = false
                if IsPedInAnyVehicle(p, false) then
                    local veh = GetVehiclePedIsIn(p, false)
                    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == p then
                        target = veh
                        inVeh = true
                    end
                end

                local tx = (tonumber(data.x) or 0.0) + 0.0
                local ty = (tonumber(data.y) or 0.0) + 0.0
                FreezeEntityPosition(target, true)

                RequestCollisionAtCoord(tx, ty, 1000.0)
                SetEntityCoordsNoOffset(target, tx, ty, 1000.0, false, false, false)
                NewLoadSceneStart(tx, ty, 1000.0, tx, ty, 0.0, 50.0, 0)
                local loadStart = GetGameTimer()
                while (not HasCollisionLoadedAroundEntity(target) or (IsNewLoadSceneActive() and not IsNewLoadSceneLoaded())) and (GetGameTimer() - loadStart) < 2500 do
                    RequestCollisionAtCoord(tx, ty, 1000.0)
                    Wait(50)
                end
                if IsNewLoadSceneActive() then
                    NewLoadSceneStop()
                end

                local groundFound = false
                local groundZ = 0.0
                for probeZ = 1000.0, 0.0, -50.0 do
                    RequestCollisionAtCoord(tx, ty, probeZ)
                    SetEntityCoordsNoOffset(target, tx, ty, probeZ, false, false, false)
                    Wait(30)
                    local found, gz = GetGroundZFor_3dCoord(tx, ty, probeZ + 10.0, false)
                    if found then
                        groundFound = true
                        groundZ = gz
                        break
                    end
                end

                local finalZ = groundZ + 1.0
                if not groundFound then
                    local hasWater, waterZ = GetWaterHeight(tx, ty, 50.0)
                    if hasWater then
                        finalZ = waterZ + 1.0
                    else
                        finalZ = 50.0
                    end
                end

                SetEntityCoordsNoOffset(target, tx, ty, finalZ, false, false, false)
                if inVeh and groundFound then
                    SetVehicleOnGroundProperly(target)
                end
                if data.h ~= nil then
                    SetEntityHeading(target, (tonumber(data.h) or 0.0) + 0.0)
                end
                FreezeEntityPosition(target, false)
                DoScreenFadeIn(400)
            end)
        else
            local target = ped
            if IsPedInAnyVehicle(ped, false) then
                local veh = GetVehiclePedIsIn(ped, false)
                if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then
                    target = veh
                end
            end
            SetEntityCoords(target, (data.x or 0.0) + 0.0, (data.y or 0.0) + 0.0, (data.z or 0.0) + 0.0, false, false, false, false)
            if data.h ~= nil then
                SetEntityHeading(target, (data.h or 0.0) + 0.0)
            end
        end
    elseif action == 'heal' or action == 'revive' then
        local isDead = IsEntityDead(ped) or GetEntityHealth(ped) <= 0 or (LocalPlayer and LocalPlayer.state and (LocalPlayer.state.dead or LocalPlayer.state.down or LocalPlayer.state.isDead or LocalPlayer.state.inLaststand))
        if action == 'revive' or isDead then
            if GetResourceState('ak47_ambulancejob') == 'started' then
                TriggerEvent('ak47_ambulancejob:revive')
                TriggerEvent('ak47_ambulancejob:skellyfix')
            elseif GetResourceState('esx_ambulancejob') == 'started' then
                TriggerEvent('esx_ambulancejob:revive')
            else
                local coords = GetEntityCoords(ped)
                local heading = GetEntityHeading(ped)
                NetworkResurrectLocalPlayer(coords.x, coords.y, coords.z, heading, true, false)
                ped = PlayerPedId()
                ClearPedTasksImmediately(ped)
            end
            Wait(100)
            ped = PlayerPedId()
        end
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        ClearPedBloodDamage(ped)
        ResetPedVisibleDamage(ped)
        if GetResourceState('ak47_ambulancejob') == 'started' then
            TriggerEvent('ak47_ambulancejob:skellyfix')
        end
        if IsPedInAnyVehicle(ped, false) then
            local veh = GetVehiclePedIsIn(ped, false)
            if veh ~= 0 then
                SetVehicleFixed(veh)
                SetVehicleDirtLevel(veh, 0.0)
            end
        end
    elseif action == 'armour' then
        SetPedArmour(ped, 100)
    elseif action == 'set_status' or action == 'add_status' or action == 'remove_status' then
        local statusType = tostring(data and data.status or '')
        local val = tonumber(data and data.value or 0) or 0
        if statusType ~= '' then
            local handled = false
            if GetResourceState('esx_status') == 'started' then
                local statusFound = false
                pcall(function()
                    TriggerEvent('esx_status:getStatus', statusType, function(st)
                        if st ~= nil then
                            statusFound = true
                        end
                    end)
                end)
                if statusFound then
                    handled = true
                    if action == 'set_status' then
                        TriggerEvent('esx_status:set', statusType, val * 10000)
                    elseif action == 'add_status' then
                        TriggerEvent('esx_status:add', statusType, val * 10000)
                    elseif action == 'remove_status' then
                        TriggerEvent('esx_status:remove', statusType, val * 10000)
                    end
                end
            end
            if LocalPlayer and LocalPlayer.state and LocalPlayer.state[statusType] ~= nil then
                local cur = tonumber(LocalPlayer.state[statusType]) or 0
                local nextVal = val
                if action == 'add_status' then
                    nextVal = cur + val
                elseif action == 'remove_status' then
                    nextVal = cur - val
                end
                if nextVal < 0 then nextVal = 0 end
                if nextVal > 100 then nextVal = 100 end
                LocalPlayer.state:set(statusType, nextVal, true)
                handled = true
            end
            if not handled and GetResourceState('qbx_core') ~= 'started' and GetResourceState('qb-core') ~= 'started' then
                notify('当前服务器未注册 ' .. statusType .. ' 状态（ESX 默认仅含饥饿与口渴）')
            end
        end
    elseif action == 'kill' then
        SetEntityHealth(ped, 0)
    elseif action == 'repair_vehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetVehicleFixed(veh)
            SetVehicleDeformationFixed(veh)
            SetVehicleUndriveable(veh, false)
            SetVehicleEngineOn(veh, true, true, false)
            SetVehicleEngineHealth(veh, 1000.0)
            SetVehicleDirtLevel(veh, 0.0)
        end
    elseif action == 'explode_vehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 and DoesEntityExist(veh) then
            local vc = GetEntityCoords(veh)
            AddExplosion(vc.x, vc.y, vc.z, 7, 10.0, true, false, 1.0)
        else
            local coords = GetEntityCoords(ped)
            AddExplosion(coords.x, coords.y, coords.z, 7, 10.0, true, false, 1.0)
        end
    elseif action == 'delete_vehicle' then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            SetEntityAsMissionEntity(veh, true, true)
            DeleteVehicle(veh)
        end
    elseif action == 'freeze' then
        isFrozen = true
        FreezeEntityPosition(ped, true)
    elseif action == 'unfreeze' then
        isFrozen = false
        FreezeEntityPosition(ped, false)
    elseif action == 'godmode' then
        godmode = true
        SetEntityInvincible(ped, true)
        SetPlayerInvincible(PlayerId(), true)
        SetEntityProofs(ped, true, true, true, true, true, true, true, true)
        notify('管理员已为您开启无敌模式')
    elseif action == 'ungodmode' then
        godmode = false
        SetEntityInvincible(ped, noclip)
        SetPlayerInvincible(PlayerId(), noclip)
        SetEntityProofs(ped, noclip, noclip, noclip, noclip, noclip, noclip, noclip, noclip)
        notify('管理员已为您关闭无敌模式')
    end
end)

CreateThread(function()
    while true do
        if godmode then
            local ped = PlayerPedId()
            if ped ~= 0 then
                SetEntityInvincible(ped, true)
                SetPlayerInvincible(PlayerId(), true)
                SetEntityProofs(ped, true, true, true, true, true, true, true, true)
            end
            Wait(350)
        else
            Wait(1000)
        end
    end
end)

-- 游戏内完整 Web 管理面板（/zdadmin 或 I 键）
local isWebAdminOpen = false
local hasWebAdminOpened = false

local function closeWebAdmin()
    if not isWebAdminOpen then return end
    isWebAdminOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'closeWebAdmin' })
end

local function toggleWebAdmin()
    if isWebAdminOpen then
        closeWebAdmin()
        return
    end
    if hasWebAdminOpened then
        isWebAdminOpen = true
        SetNuiFocus(true, true)
        SendNUIMessage({ type = 'showWebAdmin' })
        return
    end
    TriggerServerEvent('zd_monitor:openWebAdminRequest')
end

RegisterCommand('zdadmin', function()
    toggleWebAdmin()
end, false)

local webAdminKeybind = (GetConvar('zdAdmin-webAdminKeybind', '') or ''):gsub('^%s+', ''):gsub('%s+$', '')
if webAdminKeybind ~= '' then
    RegisterKeyMapping('zdadmin', '打开 ZDAdmin 完整管理面板', 'keyboard', webAdminKeybind)
end

resolveClientAdminUrl = function(rawUrl)
    local url = tostring(rawUrl or ''):gsub('/+$', '')
    local scheme, host, port = url:match('^(https?://)([^:/]+)(:%d+)')
    if not scheme then
        scheme, host = url:match('^(https?://)([^:/]+)')
        port = ''
    end
    if scheme and (host == '127.0.0.1' or host == 'localhost' or host == '0.0.0.0') and GetCurrentServerEndpoint then
        local ep = tostring(GetCurrentServerEndpoint() or '')
        local epHost = ep:match('^%[([^%]]+)%]') or ep:match('^([^:]+)')
        if epHost and epHost ~= '' and epHost ~= '127.0.0.1' and epHost ~= 'localhost' then
            if epHost:find(':') then
                epHost = '[' .. epHost .. ']'
            end
            return scheme .. epHost .. (port or '')
        end
    end
    return url
end

RegisterNetEvent('zd_monitor:openWebUI', function(adminUrl, code)
    isWebAdminOpen = true
    hasWebAdminOpened = true
    SetNuiFocus(true, true)
    local resolved = resolveClientAdminUrl(adminUrl)
    local targetUrl = string.format('%s/ingame-auth?code=%s', resolved, code)
    SendNUIMessage({
        type = 'openWebAdmin',
        url = targetUrl
    })
end)

RegisterNUICallback('closeWebAdmin', function(_, cb)
    closeWebAdmin()
    cb({ ok = true })
end)

local HB_LOCAL_SALT = 'ZD#M0n!t0r_9xQ7'

local function computeHbProof(challenge, serverId, resName, timerVal)
    local raw = tostring(challenge or '') .. '|' .. tostring(serverId or 0) .. '|' .. tostring(resName or '') .. '|' .. tostring(math.floor(tonumber(timerVal) or 0)) .. '|' .. HB_LOCAL_SALT
    local h = 5381
    for i = 1, #raw do
        h = (h * 131 + raw:byte(i)) % 2147483647
    end
    return h
end

RegisterNetEvent('zd:client:hbChallenge', function(challenge)
    if not challenge or challenge == '' then return end
    local resName = GetCurrentResourceName()
    local sid = GetPlayerServerId(PlayerId())
    local tVal = math.floor(GetGameTimer())
    local proof = computeHbProof(challenge, sid, resName, tVal)
    TriggerServerEvent('zd:server:clientHeartbeat', {
        challenge = challenge,
        proof = proof,
        timer = tVal,
        resState = GetResourceState(resName)
    })
end)

CreateThread(function()
    Wait(500)
    TriggerServerEvent('zd:server:clientReady')
end)

AddEventHandler('onResourceStop', function(resName)
    if resName == GetCurrentResourceName() and isWebAdminOpen then
        SetNuiFocus(false, false)
    end
end)
