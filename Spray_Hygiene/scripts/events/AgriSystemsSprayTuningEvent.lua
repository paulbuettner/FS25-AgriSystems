-- Test help on a dedicated server, remove together with core/Tuning.lua before the release.
-- Admin client -> server: change a value. Server -> clients: all values. An empty request asks for them.
AgriSystemsSprayTuningEvent = {}
local Event_mt = Class(AgriSystemsSprayTuningEvent, Event)

InitEventClass(AgriSystemsSprayTuningEvent, "AgriSystemsSprayTuningEvent")

function AgriSystemsSprayTuningEvent.emptyNew()
    return Event.new(Event_mt)
end

-- data: nil, {index = , value = } for a balance value or {object = , name = , group = , level = } for a state.
function AgriSystemsSprayTuningEvent.new(data)
    local self = AgriSystemsSprayTuningEvent.emptyNew()
    self.data = data
    return self
end

function AgriSystemsSprayTuningEvent:writeStream(streamId, connection)
    if not connection:getIsServer() then
        local Tuning = AgriSystemsSprayHygiene.Tuning
        streamWriteUInt8(streamId, #Tuning.ENTRIES)
        for _, entry in ipairs(Tuning.ENTRIES) do streamWriteFloat32(streamId, Tuning.get(entry)) end
        return
    end
    local data = self.data
    if streamWriteBool(streamId, data ~= nil) and streamWriteBool(streamId, data.object ~= nil) then
        NetworkUtil.writeNodeObject(streamId, data.object)
        streamWriteString(streamId, data.name)
        streamWriteString(streamId, data.group or "")
        streamWriteUInt8(streamId, data.level)
    elseif data ~= nil then
        streamWriteUInt8(streamId, data.index)
        streamWriteFloat32(streamId, data.value)
    end
end

function AgriSystemsSprayTuningEvent:readStream(streamId, connection)
    if connection:getIsServer() then
        local values = {}
        for i = 1, streamReadUInt8(streamId) do values[i] = streamReadFloat32(streamId) end
        AgriSystemsSprayHygiene.Tuning.receive(values)
        return
    end
    if streamReadBool(streamId) then
        if streamReadBool(streamId) then
            self.data = {object = NetworkUtil.readNodeObject(streamId), name = streamReadString(streamId),
                group = streamReadString(streamId), level = streamReadUInt8(streamId)}
        else
            self.data = {index = streamReadUInt8(streamId), value = streamReadFloat32(streamId)}
        end
    end
    self:run(connection)
end

-- Server only. connection is nil for the host.
function AgriSystemsSprayTuningEvent:run(connection)
    local Tuning, data = AgriSystemsSprayHygiene.Tuning, self.data
    if data == nil then
        if connection ~= nil then connection:sendEvent(AgriSystemsSprayTuningEvent.new()) end
        return
    end
    if not Tuning.isAdmin(connection) then return end
    if data.object == nil then
        Tuning.set(data.index, data.value)
    elseif data.object:getIsSynchronized() then
        if data.object.setAgriSystemsDebugValue ~= nil then
            data.object:setAgriSystemsDebugValue(data.name, (data.level - 1) * 10)
        end
    end
end

function AgriSystemsSprayTuningEvent.sendEvent(data)
    if g_server ~= nil then
        AgriSystemsSprayTuningEvent.new(data):run(nil)
    else
        g_client:getServerConnection():sendEvent(AgriSystemsSprayTuningEvent.new(data))
    end
end
