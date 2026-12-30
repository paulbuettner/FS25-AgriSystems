-- Host settings for clients. A client sends an empty request when it opens the
-- menu; the server answers with its values and broadcasts later changes.
AgriSystemsSettingsEvent = {}
local AgriSystemsSettingsEvent_mt = Class(AgriSystemsSettingsEvent, Event)

InitEventClass(AgriSystemsSettingsEvent, "AgriSystemsSettingsEvent")

function AgriSystemsSettingsEvent.emptyNew()
    return Event.new(AgriSystemsSettingsEvent_mt)
end

function AgriSystemsSettingsEvent.new()
    return AgriSystemsSettingsEvent.emptyNew()
end

function AgriSystemsSettingsEvent:writeStream(streamId, connection)
    if connection:getIsServer() then
        return -- request from a client, no payload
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
        connection:sendEvent(AgriSystemsSettingsEvent.new())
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
