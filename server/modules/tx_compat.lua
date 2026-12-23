if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor txAdmin 事件兼容层（txAdmin:events:*）

    为依赖 txAdmin 原生服务端事件的第三方插件提供兼容触发：
    - txAdmin:events:playerHealed / healedPlayer
    - txAdmin:events:playerKicked
    - txAdmin:events:playerBanned
    - txAdmin:events:playerWarned
    - txAdmin:events:actionRevoked
    - txAdmin:events:whitelistPlayer
    - txAdmin:events:playerDirectMessage
    - txAdmin:events:announcement
    - txAdmin:events:scheduledRestart
    - txAdmin:events:scheduledRestartSkipped
    - txAdmin:events:adminAuth
]]

ZDM.txCompat = ZDM.txCompat or {}

local function isCompatEnabled()
    -- 若原生 txAdmin monitor 正在运行，避免重复触发造成双倍事件
    if GetResourceState('monitor') == 'started' then
        return false
    end
    local v = GetConvar('zd_tx_compat_enabled', '1')
    return v ~= '0' and v ~= 'false'
end

function ZDM.txCompat.emit(eventName, payload)
    if not isCompatEnabled() then return false end
    local name = tostring(eventName or '')
    if name == '' then return false end
    TriggerEvent('txAdmin:events:' .. name, payload or {})
    return true
end
