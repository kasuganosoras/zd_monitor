-- 客户端死亡/击杀事件采集（参考 txAdmin cl_logger.lua）
local fivemDeathHashTable = {
    [GetHashKey('WEAPON_ANIMAL')] = '动物袭击',
    [GetHashKey('WEAPON_COUGAR')] = '美洲狮',
    [GetHashKey('WEAPON_ADVANCEDRIFLE')] = '高级步枪',
    [GetHashKey('WEAPON_APPISTOL')] = '穿甲手枪',
    [GetHashKey('WEAPON_ASSAULTRIFLE')] = '突击步枪',
    [GetHashKey('WEAPON_ASSAULTRIFLE_MK2')] = '突击步枪 Mk2',
    [GetHashKey('WEAPON_ASSAULTSHOTGUN')] = '突击霰弹枪',
    [GetHashKey('WEAPON_ASSAULTSMG')] = '突击冲锋枪',
    [GetHashKey('WEAPON_AUTOSHOTGUN')] = '连发霰弹枪',
    [GetHashKey('WEAPON_BULLPUPRIFLE')] = '无托步枪',
    [GetHashKey('WEAPON_BULLPUPRIFLE_MK2')] = '无托步枪 Mk2',
    [GetHashKey('WEAPON_BULLPUPSHOTGUN')] = '无托霰弹枪',
    [GetHashKey('WEAPON_CARBINERIFLE')] = '卡宾步枪',
    [GetHashKey('WEAPON_CARBINERIFLE_MK2')] = '卡宾步枪 Mk2',
    [GetHashKey('WEAPON_COMBATMG')] = '战斗机枪',
    [GetHashKey('WEAPON_COMBATMG_MK2')] = '战斗机枪 Mk2',
    [GetHashKey('WEAPON_COMBATPDW')] = '作战自卫冲锋枪',
    [GetHashKey('WEAPON_COMBATPISTOL')] = '战斗手枪',
    [GetHashKey('WEAPON_COMPACTRIFLE')] = '紧凑型步枪',
    [GetHashKey('WEAPON_DBSHOTGUN')] = '双管霰弹枪',
    [GetHashKey('WEAPON_DOUBLEACTION')] = '双动左轮手枪',
    [GetHashKey('WEAPON_GUSENBERG')] = '古森伯格冲锋枪',
    [GetHashKey('WEAPON_HEAVYPISTOL')] = '重型手枪',
    [GetHashKey('WEAPON_HEAVYSHOTGUN')] = '重型霰弹枪',
    [GetHashKey('WEAPON_HEAVYSNIPER')] = '重型狙击步枪',
    [GetHashKey('WEAPON_HEAVYSNIPER_MK2')] = '重型狙击步枪 Mk2',
    [GetHashKey('WEAPON_MACHINEPISTOL')] = '冲锋手枪',
    [GetHashKey('WEAPON_MARKSMANPISTOL')] = '射手手枪',
    [GetHashKey('WEAPON_MARKSMANRIFLE')] = '射手步枪',
    [GetHashKey('WEAPON_MARKSMANRIFLE_MK2')] = '射手步枪 Mk2',
    [GetHashKey('WEAPON_MG')] = '机枪',
    [GetHashKey('WEAPON_MICROSMG')] = '微型冲锋枪',
    [GetHashKey('WEAPON_MINIGUN')] = '火神机枪',
    [GetHashKey('WEAPON_MINISMG')] = '迷你冲锋枪',
    [GetHashKey('WEAPON_MUSKET')] = '老式火枪',
    [GetHashKey('WEAPON_PISTOL')] = '手枪',
    [GetHashKey('WEAPON_PISTOL_MK2')] = '手枪 Mk2',
    [GetHashKey('WEAPON_PISTOL50')] = '0.50口径手枪',
    [GetHashKey('WEAPON_PUMPSHOTGUN')] = '泵动式霰弹枪',
    [GetHashKey('WEAPON_PUMPSHOTGUN_MK2')] = '泵动式霰弹枪 Mk2',
    [GetHashKey('WEAPON_RAILGUN')] = '电磁轨道炮',
    [GetHashKey('WEAPON_REVOLVER')] = '重型左轮手枪',
    [GetHashKey('WEAPON_REVOLVER_MK2')] = '重型左轮手枪 Mk2',
    [GetHashKey('WEAPON_SAWNOFFSHOTGUN')] = '短管霰弹枪',
    [GetHashKey('WEAPON_SMG')] = '冲锋枪',
    [GetHashKey('WEAPON_SMG_MK2')] = '冲锋枪 Mk2',
    [GetHashKey('WEAPON_SNIPERRIFLE')] = '狙击步枪',
    [GetHashKey('WEAPON_SNSPISTOL')] = '劣质手枪',
    [GetHashKey('WEAPON_SNSPISTOL_MK2')] = '劣质手枪 Mk2',
    [GetHashKey('WEAPON_SPECIALCARBINE')] = '特制卡宾步枪',
    [GetHashKey('WEAPON_SPECIALCARBINE_MK2')] = '特制卡宾步枪 Mk2',
    [GetHashKey('WEAPON_STINGER')] = '毒刺导弹',
    [GetHashKey('WEAPON_STUNGUN')] = '电击枪',
    [GetHashKey('WEAPON_VINTAGEPISTOL')] = '复古手枪',
    [GetHashKey('WEAPON_FIRE')] = '火焰烧伤',
    [GetHashKey('WEAPON_FLARE')] = '信号弹',
    [GetHashKey('WEAPON_FLAREGUN')] = '信号枪',
    [GetHashKey('WEAPON_MOLOTOV')] = '汽油弹',
    [GetHashKey('WEAPON_PETROLCAN')] = '汽油桶',
    [GetHashKey('WEAPON_HELI_CRASH')] = '直升机坠毁',
    [GetHashKey('WEAPON_RAMMED_BY_CAR')] = '载具撞击',
    [GetHashKey('WEAPON_RUN_OVER_BY_CAR')] = '载具碾压',
    [GetHashKey('WEAPON_EXPLOSION')] = '爆炸',
    [GetHashKey('WEAPON_GRENADE')] = '手榴弹',
    [GetHashKey('WEAPON_GRENADELAUNCHER')] = '榴弹发射器',
    [GetHashKey('WEAPON_HOMINGLAUNCHER')] = '制导火箭发射器',
    [GetHashKey('WEAPON_PIPEBOMB')] = '土制炸弹',
    [GetHashKey('WEAPON_PROXMINE')] = '感应地雷',
    [GetHashKey('WEAPON_RPG')] = '火箭筒',
    [GetHashKey('WEAPON_STICKYBOMB')] = '粘性炸弹',
    [GetHashKey('WEAPON_BZGAS')] = '催泪瓦斯',
    [GetHashKey('WEAPON_SMOKEGRENADE')] = '烟雾弹',
    [GetHashKey('WEAPON_BATTLEAXE')] = '战斧',
    [GetHashKey('WEAPON_BOTTLE')] = '酒瓶',
    [GetHashKey('WEAPON_KNIFE')] = '小刀',
    [GetHashKey('WEAPON_MACHETE')] = '开山刀',
    [GetHashKey('WEAPON_SWITCHBLADE')] = '弹簧刀',
    [GetHashKey('WEAPON_BAT')] = '棒球棒',
    [GetHashKey('WEAPON_CROWBAR')] = '撬棍',
    [GetHashKey('WEAPON_FLASHLIGHT')] = '手电筒',
    [GetHashKey('WEAPON_GOLFCLUB')] = '高尔夫球杆',
    [GetHashKey('WEAPON_HAMMER')] = '铁锤',
    [GetHashKey('WEAPON_HATCHET')] = '手斧',
    [GetHashKey('WEAPON_KNUCKLE')] = '手指虎',
    [GetHashKey('WEAPON_NIGHTSTICK')] = '警棍',
    [GetHashKey('WEAPON_POOLCUE')] = '台球杆',
    [GetHashKey('WEAPON_UNARMED')] = '徒手击打',
    [GetHashKey('WEAPON_WRENCH')] = '管钳扳手',
    [GetHashKey('WEAPON_DROWNING')] = '溺水',
    [GetHashKey('WEAPON_DROWNING_IN_VEHICLE')] = '车内溺水',
    [GetHashKey('WEAPON_BLEEDING')] = '失血过多',
    [GetHashKey('WEAPON_EXHAUSTION')] = '体力耗尽',
    [GetHashKey('WEAPON_FALL')] = '高空坠落',
    [GetHashKey('WEAPON_RAYPISTOL')] = '原子能枪',
    [GetHashKey('WEAPON_DAGGER')] = '古董骑兵匕首',
}

local function processDeath(ped)
    local killerPed = GetPedSourceOfDeath(ped)
    local causeHash = GetPedCauseOfDeath(ped)
    local killer = false

    if killerPed ~= ped then
        if IsEntityAPed(killerPed) and IsPedAPlayer(killerPed) then
            killer = NetworkGetPlayerIndexFromPed(killerPed)
        elseif IsEntityAVehicle(killerPed) then
            local drivingPed = GetPedInVehicleSeat(killerPed, -1)
            if IsEntityAPed(drivingPed) == 1 and IsPedAPlayer(drivingPed) then
                killer = NetworkGetPlayerIndexFromPed(drivingPed)
            end
        end
    end

    local deathReason = fivemDeathHashTable[causeHash] or ('未知原因 (' .. tostring(causeHash) .. ')')
    local killerServerId = 0
    if killer and killer ~= -1 then
        killerServerId = GetPlayerServerId(killer) or 0
    elseif deathReason ~= '' then
        deathReason = '意外/自杀 (' .. deathReason .. ')'
    end

    TriggerServerEvent('zd_monitor:server:deathEvent', killerServerId, deathReason)
end

local deathFlag = false
CreateThread(function()
    while true do
        Wait(500)
        local ped = PlayerPedId()
        local isDead = IsEntityDead(ped)
        if isDead and not deathFlag then
            deathFlag = true
            processDeath(ped)
        elseif not isDead then
            deathFlag = false
        end
    end
end)
