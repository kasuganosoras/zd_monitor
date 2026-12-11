if not ZDM or not ZDM.enabled then return end

--[[
    zd_monitor 游戏内免密登录（webauth）

    玩家在游戏里按 I / 输入 /zdadmin 时，客户端请求服务端向面板换一次性票据，
    再由客户端用浏览器打开带票据的地址。
]]

RegisterNetEvent('zd_monitor:openWebAdminRequest', function()
    local src = source
    local license = GetPlayerIdentifierByType(src, 'license') or ''
    if license == '' then
        TriggerClientEvent('zd:client:notify', src, '未获取到有效的玩家 License')
        return
    end
    ZDM.post('/ingame-auth', { identifier = license }, function(code, body)
        if code == 200 and body then
            local ok, data = pcall(json.decode, body)
            if ok and data and data.ok and data.code and data.admin_url then
                TriggerClientEvent('zd_monitor:openWebUI', src, data.admin_url, data.code)
                return
            elseif ok and data and data.error then
                TriggerClientEvent('zd:client:notify', src, tostring(data.error))
                return
            end
        end
        TriggerClientEvent('zd:client:notify', src, '请求后台鉴权失败，请确认 ZDAdmin 正在运行')
    end)
end)

ZDM.log('适配模块已加载: webauth')
