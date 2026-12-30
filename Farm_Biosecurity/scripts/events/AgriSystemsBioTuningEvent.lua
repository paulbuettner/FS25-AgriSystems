-- Test help on a dedicated server, remove together with core/Tuning.lua before the release.
-- Admin client -> server: change a value. Server -> clients: all values. An empty request asks for them.
AgriSystemsBioTuningEvent = {}
local Event_mt = Class(AgriSystemsBioTuningEvent, Event)

InitEventClass(AgriSystemsBioTuningEvent, "AgriSystemsBioTuningEvent")

function AgriSystemsBioTuningEvent.emptyNew()
    return Event.new(Event_mt)
end

-- data: nil, {index = , value = } for a balance value or {object = , name = , group = , level = } for a state.
function AgriSystemsBioTuningEvent.new(data)
    local self = AgriSystemsBioTuningEvent.emptyNew()
    self.data = data
    return self
end

function AgriSystemsBioTuningEvent:writeStream(streamId, connection)
    if not connection:getIsServer() then
        local Tuning = AgriSystemsFarmBiosecurity.Tuning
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

function AgriSystemsBioTuningEvent:readStream(streamId, connection)
    if connection:getIsServer() then
        local values = {}
        for i = 1, streamReadUInt8(streamId) do values[i] = streamReadFloat32(streamId) end
        AgriSystemsFarmBiosecurity.Tuning.receive(values)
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
function AgriSystemsBioTuningEvent:run(connection)
    local Tuning, data = AgriSystemsFarmBiosecurity.Tuning, self.data
    if data == nil then
        if connection ~= nil then connection:sendEvent(AgriSystemsBioTuningEvent.new()) end
        return
    end
    if not Tuning.isAdmin(connection) then return end
    if data.object == nil then
        Tuning.set(data.index, data.value)
    elseif data.object:getIsSynchronized() then
        for _, target in ipairs(AgriSystemsFarmBiosecurity.DebugValues.TARGETS) do
            if target.name == data.name and data.object.setAgriSystemsDebugValue ~= nil then
                data.object:setAgriSystemsDebugValue(target.name, data.group, target.values[data.level])
            end
        end
    end
end

function AgriSystemsBioTuningEvent.sendEvent(data)
    if g_server ~= nil then
        AgriSystemsBioTuningEvent.new(data):run(nil)
    else
        g_client:getServerConnection():sendEvent(AgriSystemsBioTuningEvent.new(data))
    end
end
