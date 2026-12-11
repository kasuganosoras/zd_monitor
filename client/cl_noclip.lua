--[[
    zd_monitor NoClip（1:1 移植自 txAdmin freecam）

    来源：
      txAdmin/resource/menu/vendor/freecam/{config,utils,camera,main}.lua
      txAdmin/resource/menu/client/cl_player_mode.lua（toggleFreecam / 下落防布娃娃）
      txAdmin/resource/menu/client/cl_ptfx.lua（切换模式时的闪电粒子 + 音效）

    行为与 txAdmin 完全一致：
      * 用脚本相机（DEFAULT_SCRIPTED_CAMERA）作为移动主体，相机本身无碰撞；
      * 每帧按 W/A/S/D + 空格/Shift 移动相机，鼠标控制朝向；
      * 每 100 帧把玩家（以及所在载具）同步到相机位置，相机与实体分离，因此不会撞墙；
      * 载具进入 NoClip 时关闭碰撞/可见/冻结，退出时恢复并把玩家放回座位；
      * 退出 NoClip 且在空中时，按 txAdmin 的算法禁止摔落布娃娃并加速下落。
]]

local noClipEnabled = false
local freecamVeh = 0

-- ========== 控制映射（与 txAdmin freecam/config.lua 一致） ==========
local CTRL_MOUSE_LR = 1        -- INPUT_LOOK_LR
local CTRL_MOUSE_UD = 2        -- INPUT_LOOK_UD
local CTRL_SLOW = 19           -- INPUT_CHARACTER_WHEEL
local CTRL_FAST = 21           -- INPUT_SPRINT
local CTRL_GO_UP = 152         -- INPUT_PARACHUTE_BRAKE_LEFT
local CTRL_GO_DOWN = 153       -- INPUT_PARACHUTE_BRAKE_RIGHT
local CTRL_FRONT_BACK = 31     -- INPUT_MOVE_UD
local CTRL_LEFT_RIGHT = 30     -- INPUT_MOVE_LR
local CTRL_RIGHT_TRIGGER = 71  -- INPUT_VEH_ACCELERATE
local CTRL_LEFT_TRIGGER = 72   -- INPUT_VEH_BRAKE

local KEYBOARD_CONTROL_MAPPING = {
    LOOK_X = CTRL_MOUSE_LR,
    LOOK_Y = CTRL_MOUSE_UD,
    MOVE_X = CTRL_LEFT_RIGHT,
    MOVE_Y = CTRL_FRONT_BACK,
    MOVE_Z = { CTRL_GO_UP, CTRL_GO_DOWN },
    MOVE_FAST = CTRL_FAST,
    MOVE_SLOW = CTRL_SLOW
}

local GAMEPAD_CONTROL_MAPPING = {
    LOOK_X = CTRL_MOUSE_LR,
    LOOK_Y = CTRL_MOUSE_UD,
    MOVE_X = CTRL_LEFT_RIGHT,
    MOVE_Y = CTRL_FRONT_BACK,
    MOVE_Z = { CTRL_GO_UP, CTRL_GO_DOWN },
    MOVE_FAST = CTRL_RIGHT_TRIGGER,
    MOVE_SLOW = CTRL_LEFT_TRIGGER
}

local BASE_CONTROL_SETTINGS = {
    LOOK_SENSITIVITY_X = 5,
    LOOK_SENSITIVITY_Y = 5,
    BASE_MOVE_MULTIPLIER = 0.85,
    FAST_MOVE_MULTIPLIER = 6,
    SLOW_MOVE_MULTIPLIER = 6
}

local KEYBOARD_CONTROL_SETTINGS = {
    LOOK_SENSITIVITY_X = BASE_CONTROL_SETTINGS.LOOK_SENSITIVITY_X,
    LOOK_SENSITIVITY_Y = BASE_CONTROL_SETTINGS.LOOK_SENSITIVITY_Y,
    BASE_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.BASE_MOVE_MULTIPLIER,
    FAST_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.FAST_MOVE_MULTIPLIER,
    SLOW_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.SLOW_MOVE_MULTIPLIER
}

local GAMEPAD_CONTROL_SETTINGS = {
    LOOK_SENSITIVITY_X = 2,
    LOOK_SENSITIVITY_Y = 2,
    BASE_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.BASE_MOVE_MULTIPLIER,
    FAST_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.FAST_MOVE_MULTIPLIER,
    SLOW_MOVE_MULTIPLIER = BASE_CONTROL_SETTINGS.SLOW_MOVE_MULTIPLIER
}

local CAMERA_SETTINGS = {
    FOV = 50.0,
    ENABLE_EASING = true,
    EASING_DURATION = 250,
    KEEP_POSITION = false,
    KEEP_ROTATION = false
}

local function isGamepadControl()
    return not IsUsingKeyboard(2)
end

local function settings()
    if isGamepadControl() then return GAMEPAD_CONTROL_SETTINGS end
    return KEYBOARD_CONTROL_SETTINGS
end

local function controls()
    if isGamepadControl() then return GAMEPAD_CONTROL_MAPPING end
    return KEYBOARD_CONTROL_MAPPING
end

local function clamp(x, minValue, maxValue)
    if x < minValue then return minValue end
    if x > maxValue then return maxValue end
    return x
end

local function clampCameraRotation(rotX, rotY, rotZ)
    return clamp(rotX, -90.0, 90.0), rotY % 360, rotZ % 360
end

local function getSmartControlNormal(control)
    if type(control) == 'table' then
        return GetDisabledControlNormal(0, control[1]) - GetDisabledControlNormal(0, control[2])
    end
    return GetDisabledControlNormal(0, control)
end

local function eulerToMatrix(rotX, rotY, rotZ)
    local radX, radY, radZ = math.rad(rotX), math.rad(rotY), math.rad(rotZ)
    local sinX, sinY, sinZ = math.sin(radX), math.sin(radY), math.sin(radZ)
    local cosX, cosY, cosZ = math.cos(radX), math.cos(radY), math.cos(radZ)

    local vecX = vector3(cosY * cosZ, cosY * sinZ, -sinY)
    local vecY = vector3(cosZ * sinX * sinY - cosX * sinZ, cosX * cosZ - sinX * sinY * sinZ, cosY * sinX)
    local vecZ = vector3(-cosX * cosZ * sinY + sinX * sinZ, -cosZ * sinX + cosX * sinY * sinZ, cosX * cosY)

    return vecX, vecY, vecZ
end

-- ========== 相机状态 ==========
local cam = nil
local isFrozen = false
local camPos = nil
local camRot = nil
local camVecX = nil
local camVecY = nil
local camVecZ = nil

local function isFreecamActive()
    return cam ~= nil and IsCamActive(cam) == 1
end

local function setFreecamPosition(x, y, z)
    local pos = vector3(x, y, z)
    SetFocusPosAndVel(x, y, z, 0.0, 0.0, 0.0)
    SetCamCoord(cam, x, y, z)
    LockMinimapPosition(x, y)
    camPos = pos
end

local function setFreecamRotation(x, y, z)
    local rotX, rotY, rotZ = clampCameraRotation(x, y, z)
    local vecX, vecY, vecZ = eulerToMatrix(rotX, rotY, rotZ)
    LockMinimapAngle(math.floor(rotZ))
    SetCamRot(cam, rotX, rotY, rotZ, 2)
    camRot = vector3(rotX, rotY, rotZ)
    camVecX, camVecY, camVecZ = vecX, vecY, vecZ
end

local function setFreecamFov(fov)
    SetCamFov(cam, clamp(fov, 0.0, 90.0))
end

local function setFreecamActive(active)
    if active == isFreecamActive() then return end

    if active then
        local pos = CAMERA_SETTINGS.KEEP_POSITION and camPos or GetGameplayCamCoord()
        local gcamRot = GetGameplayCamRot(2)
        local rot = CAMERA_SETTINGS.KEEP_ROTATION and camRot or vector3(gcamRot.x, 0.0, gcamRot.z)

        cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        setFreecamFov(CAMERA_SETTINGS.FOV)
        setFreecamPosition(pos.x, pos.y, pos.z)
        setFreecamRotation(rot.x, rot.y, rot.z)
    else
        if cam then DestroyCam(cam, false) end
        cam = nil
        isFrozen = false
        ClearFocus()
        UnlockMinimapAngle()
        UnlockMinimapPosition()
    end

    RenderScriptCams(active, CAMERA_SETTINGS.ENABLE_EASING, CAMERA_SETTINGS.EASING_DURATION, true, true)
end

-- ========== 每帧移动 ==========
local function getSpeedMultiplier()
    local map, cfg = controls(), settings()
    local fastNormal = getSmartControlNormal(map.MOVE_FAST)
    local slowNormal = getSmartControlNormal(map.MOVE_SLOW)

    local fastSpeed = 1 + ((cfg.FAST_MOVE_MULTIPLIER - 1) * fastNormal)
    local slowSpeed = 1 + ((cfg.SLOW_MOVE_MULTIPLIER - 1) * slowNormal)

    local frameMultiplier = GetFrameTime() * 60
    local speedMultiplier = cfg.BASE_MOVE_MULTIPLIER * fastSpeed / slowSpeed

    return speedMultiplier * frameMultiplier
end

local function updateCamera()
    if not isFreecamActive() or IsPauseMenuActive() then return end
    if isFrozen then return end

    local map, cfg = controls(), settings()

    local pos = camPos
    local rot = camRot

    local speedMultiplier = getSpeedMultiplier()

    local lookX = getSmartControlNormal(map.LOOK_X)
    local lookY = getSmartControlNormal(map.LOOK_Y)

    local moveX = getSmartControlNormal(map.MOVE_X)
    local moveY = getSmartControlNormal(map.MOVE_Y)
    local moveZ = getSmartControlNormal(map.MOVE_Z)

    local rotX = rot.x + (-lookY * cfg.LOOK_SENSITIVITY_X)
    local rotZ = rot.z + (-lookX * cfg.LOOK_SENSITIVITY_Y)
    local rotY = rot.y

    pos = pos + (camVecX * moveX * speedMultiplier)
    pos = pos + (camVecY * -moveY * speedMultiplier)
    pos = pos + (camVecZ * moveZ * speedMultiplier)

    rot = vector3(rotX, rotY, rotZ)

    setFreecamPosition(pos.x, pos.y, pos.z)
    setFreecamRotation(rot.x, rot.y, rot.z)

    return pos, rotZ
end

-- ========== 屏幕操作提示（txAdmin instructional_buttons） ==========
local KEY_HINTS = {
    { '加速', 'MOVE_FAST' },
    { '减速', 'MOVE_SLOW' },
    { '下降', 'MOVE_Z_DOWN' },
    { '上升', 'MOVE_Z_UP' },
    { '左右移动', 'MOVE_X' },
    { '前后移动', 'MOVE_Y' }
}

local function makeInstructionalScaleform()
    local map = controls()
    local scaleform = RequestScaleformMovie('instructional_buttons')
    while not HasScaleformMovieLoaded(scaleform) do
        Wait(10)
    end

    BeginScaleformMovieMethod(scaleform, 'CLEAR_ALL')
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, 'SET_CLEAR_SPACE')
    ScaleformMovieMethodAddParamInt(200)
    EndScaleformMovieMethod()

    for i, hint in ipairs(KEY_HINTS) do
        local ctrl
        if hint[2] == 'MOVE_Z_DOWN' then
            ctrl = map.MOVE_Z[2]
        elseif hint[2] == 'MOVE_Z_UP' then
            ctrl = map.MOVE_Z[1]
        else
            ctrl = map[hint[2]]
        end

        local btn = GetControlInstructionalButton(0, ctrl, true)
        BeginScaleformMovieMethod(scaleform, 'SET_DATA_SLOT')
        ScaleformMovieMethodAddParamInt(i - 1)
        ScaleformMovieMethodAddParamPlayerNameString(btn)
        BeginTextCommandScaleformString('STRING')
        AddTextComponentSubstringKeyboardDisplay(hint[1])
        EndTextCommandScaleformString()
        EndScaleformMovieMethod()
    end

    BeginScaleformMovieMethod(scaleform, 'DRAW_INSTRUCTIONAL_BUTTONS')
    EndScaleformMovieMethod()

    BeginScaleformMovieMethod(scaleform, 'SET_BACKGROUND_COLOUR')
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(0)
    ScaleformMovieMethodAddParamInt(80)
    EndScaleformMovieMethod()

    return scaleform
end

local function startFreecamThread()
    -- 相机/实体同步线程
    CreateThread(function()
        local ped = PlayerPedId()
        local initialPos = GetEntityCoords(ped)
        setFreecamPosition(initialPos.x, initialPos.y, initialPos.z)
        local veh = GetVehiclePedIsIn(ped, false)

        local function updatePos(pos, rotZ)
            if pos == nil or rotZ == nil then return end
            SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
            SetEntityHeading(ped, rotZ)
            if veh and veh > 0 and DoesEntityExist(veh) then
                SetEntityCoords(veh, pos.x, pos.y, pos.z, false, false, false, false)
                SetEntityHeading(veh, rotZ)
            end
        end

        local frameCounter = 0
        local loopPos, loopRotZ
        while isFreecamActive() do
            loopPos, loopRotZ = updateCamera()
            frameCounter = frameCounter + 1
            if frameCounter > 100 then
                frameCounter = 0
                updatePos(loopPos, loopRotZ)
            end
            Wait(0)
        end

        updatePos(loopPos, loopRotZ)
    end)

    -- 操作提示线程
    CreateThread(function()
        local scaleform = makeInstructionalScaleform()
        while isFreecamActive() do
            DrawScaleformMovieFullscreen(scaleform, 255, 255, 255, 255, 0)
            Wait(0)
        end
        SetScaleformMovieAsNoLongerNeeded()
    end)
end

-- ========== 退出 NoClip 时的防摔（txAdmin 同款算法） ==========
local function fallImpulse(height)
    local coefficient = 1.6428571428571428
    local intercept = 3.5714285714285836
    return coefficient * height + intercept
end

local function disableRagdollingWhileFall()
    CreateThread(function()
        local ped = PlayerPedId()
        local pedHeight = GetEntityHeightAboveGround(ped)
        if pedHeight == nil or pedHeight < 4.0 then return end

        local pid = PlayerId()
        SetEntityInvincible(ped, true)
        SetPlayerFallDistance(pid, 9000.0)

        local downForce = fallImpulse(pedHeight)
        ApplyForceToEntity(
            ped,
            3,
            vector3(0.0, 0.0, -downForce),
            vector3(0.0, 0.0, 0.0),
            0,
            true,
            true,
            true,
            false,
            true
        )

        local elapsed = 0
        while not IsPedFalling(ped) do
            if elapsed >= 1000 then
                SetEntityInvincible(ped, false)
                SetPlayerFallDistance(pid, -1)
                return
            end
            elapsed = elapsed + 25
            Wait(25)
        end

        repeat
            Wait(50)
        until not IsPedFalling(ped)

        Wait(750)
        SetEntityInvincible(ped, false)
        SetPlayerFallDistance(pid, -1)
    end)
end

-- ========== 开关 NoClip ==========
function IsNoClipEnabled()
    return noClipEnabled
end

function SetNoClipEnabled(enabled)
    enabled = enabled == true
    if noClipEnabled == enabled then return end
    noClipEnabled = enabled

    local ped = PlayerPedId()
    SetEntityVisible(ped, not enabled, false)
    SetEntityInvincible(ped, enabled)
    FreezeEntityPosition(ped, enabled)

    if enabled then
        freecamVeh = GetVehiclePedIsIn(ped, false)
        if freecamVeh > 0 then
            NetworkSetEntityInvisibleToNetwork(freecamVeh, true)
            SetEntityCollision(freecamVeh, false, false)
            SetEntityVisible(freecamVeh, false)
            FreezeEntityPosition(freecamVeh, true)
            SetVehicleCanBreak(freecamVeh, false)
            SetVehicleWheelsCanBreak(freecamVeh, false)
        end

        setFreecamActive(true)
        startFreecamThread()

        CreateThread(function()
            while isFreecamActive() do
                SetEntityLocallyInvisible(ped, true)
                if freecamVeh > 0 then
                    if DoesEntityExist(freecamVeh) then
                        SetEntityLocallyInvisible(freecamVeh, true)
                    else
                        freecamVeh = 0
                    end
                end
                Wait(0)
            end

            if freecamVeh > 0 and DoesEntityExist(freecamVeh) then
                local coords = GetEntityCoords(ped)
                NetworkSetEntityInvisibleToNetwork(freecamVeh, false)
                SetEntityCoords(freecamVeh, coords.x, coords.y, coords.z, false, false, false, false)
                SetVehicleOnGroundProperly(freecamVeh)
                SetEntityCollision(freecamVeh, true, true)
                SetEntityVisible(freecamVeh, true)
                SetEntityLocallyInvisible(freecamVeh, false)
                FreezeEntityPosition(freecamVeh, false)

                SetEntityAlpha(freecamVeh, 125)
                SetPedIntoVehicle(ped, freecamVeh, -1)

                local persistVeh = freecamVeh
                CreateThread(function()
                    Wait(2000)
                    if DoesEntityExist(persistVeh) then
                        ResetEntityAlpha(persistVeh)
                        SetVehicleCanBreak(persistVeh, true)
                        SetVehicleWheelsCanBreak(persistVeh, true)
                    end
                end)
            end
            freecamVeh = 0
        end)
    else
        setFreecamActive(false)
        SetEntityLocallyInvisible(ped, false)
        SetGameplayCamRelativeHeading(0)
        if freecamVeh == 0 then
            disableRagdollingWhileFall()
        end
    end
end

-- 资源停止/玩家切换时兜底，避免相机卡在脚本相机上
function ForceStopNoClip()
    if not noClipEnabled then return end
    SetNoClipEnabled(false)
end

AddEventHandler('onResourceStop', function(resName)
    if resName ~= GetCurrentResourceName() then return end
    if noClipEnabled then
        setFreecamActive(false)
        local ped = PlayerPedId()
        SetEntityVisible(ped, true, false)
        SetEntityInvincible(ped, false)
        FreezeEntityPosition(ped, false)
    end
end)

-- ========== 切换模式时的闪电特效（txAdmin cl_ptfx.lua） ==========
local PTFX_DICT = 'core'
local PTFX_ASSET = 'ent_dst_elec_fire_sp'
local PTFX_SCALE = 1.75
local PTFX_DURATION = 1500
local PTFX_AUDIONAME = 'ent_amb_elec_crackle'
local PTFX_AUDIOREF = 0
local LOOP_AMOUNT = 7
local LOOP_DELAY = 75

function CreatePlayerModePtfxLoop(tgtPedId)
    CreateThread(function()
        if not tgtPedId or tgtPedId <= 0 then return end
        RequestNamedPtfxAsset(PTFX_DICT)
        while not HasNamedPtfxAssetLoaded(PTFX_DICT) do
            Wait(5)
        end

        local particles = {}
        for _ = 0, LOOP_AMOUNT do
            UseParticleFxAsset(PTFX_DICT)
            PlaySoundFromEntity(-1, PTFX_AUDIONAME, tgtPedId, PTFX_AUDIOREF, false, 0)
            local particle = StartParticleFxLoopedOnEntity(
                PTFX_ASSET,
                tgtPedId,
                0.0, 0.0, 0.0,
                0.0, 0.0, 0.0,
                PTFX_SCALE,
                false, false, false
            )
            particles[#particles + 1] = particle
            Wait(LOOP_DELAY)
        end

        Wait(PTFX_DURATION)
        for _, particle in ipairs(particles) do
            StopParticleFxLooped(particle, true)
        end
        RemoveNamedPtfxAsset(PTFX_DICT)
    end)
end

RegisterNetEvent('zd:client:showPtfx', function(tgtSrc)
    local player = GetPlayerFromServerId(tonumber(tgtSrc) or -1)
    if player == -1 then return end
    CreatePlayerModePtfxLoop(GetPlayerPed(player))
end)
