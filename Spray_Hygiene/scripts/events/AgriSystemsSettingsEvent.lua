-- Settings of host or server for clients. A client sends an empty request when it opens the menu; the server
-- answers with its values and broadcasts later changes. An admin client sends the key and value to change.
AgriSystemsSettingsEvent = {}
local AgriSystemsSettingsEvent_mt = Class(AgriSystemsSettingsEvent, Event)

InitEventClass(AgriSystemsSettingsEvent, "AgriSystemsSettingsEvent")

function AgriSystemsSettingsEvent.emptyNew()
    return Event.new(AgriSystemsSettingsEvent_mt)
end

local SWITCHES = {enabled = true, wearEnabled = true, calibrationEnabled = true, stripsEnabled = true,
    windDriftEnabled = true}

function AgriSystemsSettingsEvent.new(key, value)
    local self = AgriSystemsSettingsEvent.emptyNew()
    self.key, self.value = key, value
    return self
end

-- Whether this player may change the settings.
function AgriSystemsSettingsEvent.isAllowed()
    return g_server ~= nil or (g_currentMission ~= nil and g_currentMission.isMasterUser == true)
end

-- Server side, value is a number; switches are on above zero.
function AgriSystemsSettingsEvent.apply(key, value)
    local config = AgriSystemsSprayHygiene.CONFIG
    if config == nil or value ~= value then return end
    if SWITCHES[key] then
        config[key] = value > 0
    elseif key == "wearRateMultiplier" then
        config[key] = math.max(0.5, math.min(3, value))
    else
        return
    end
    AgriSystemsSettingsEvent.synchronize()
end

function AgriSystemsSettingsEvent:writeStream(streamId, connection)
    if connection:getIsServer() then
        if streamWriteBool(streamId, self.key ~= nil) then
            streamWriteString(streamId, self.key)
            streamWriteFloat32(streamId, self.value)
        end
        return
    end
    local config = AgriSystemsSprayHygiene.CONFIG or AgriSystemsSprayHygiene.Config.createDefaults()
    streamWriteBool(streamId, config.enabled ~= false)
    streamWriteBool(streamId, config.wearEnabled ~= false)
    streamWriteBool(streamId, config.calibrationEnabled ~= false)
    streamWriteBool(streamId, config.stripsEnabled ~= false)
    streamWriteBool(streamId, config.windDriftEnabled ~= false)
    streamWriteFloat32(streamId, config.wearRateMultiplier or 1)
end

function AgriSystemsSettingsEvent:readStream(streamId, connection)
    if not connection:getIsServer() then
        if not streamReadBool(streamId) then
            connection:sendEvent(AgriSystemsSettingsEvent.new())
            return
        end
        local key, value = streamReadString(streamId), streamReadFloat32(streamId)
        -- getIsMasterUser is not in the GDN documentation, confirmed on a dedicated server with the debug options.
        local user = g_currentMission.userManager:getUserByConnection(connection)
        if user ~= nil and user:getIsMasterUser() then AgriSystemsSettingsEvent.apply(key, value) end
        return
    end
    local current = AgriSystemsSprayHygiene.CONFIG
    AgriSystemsSprayHygiene.CONFIG = AgriSystemsSprayHygiene.Config.validate({
        showHud = current == nil or current.showHud, -- every player decides alone
        enabled = streamReadBool(streamId),
        wearEnabled = streamReadBool(streamId),
        calibrationEnabled = streamReadBool(streamId),
        stripsEnabled = streamReadBool(streamId),
        windDriftEnabled = streamReadBool(streamId),
        wearRateMultiplier = streamReadFloat32(streamId)
    })
    if AgriSystemsSprayHygiene.Tuning ~= nil then AgriSystemsSprayHygiene.Tuning.receive() end
end

function AgriSystemsSettingsEvent.synchronize()
    if g_server ~= nil then
        g_server:broadcastEvent(AgriSystemsSettingsEvent.new())
    elseif g_client ~= nil then
        g_client:getServerConnection():sendEvent(AgriSystemsSettingsEvent.new())
    end
end
