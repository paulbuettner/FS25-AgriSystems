-- A player near a barn asks with an empty list, the server answers with number and place of the
-- visible animals. That way the same animal is dirty or sick for everybody.
AgriSystemsBarnAnimalsEvent = {}
local AgriSystemsBarnAnimalsEvent_mt = Class(AgriSystemsBarnAnimalsEvent, Event)

InitEventClass(AgriSystemsBarnAnimalsEvent, "AgriSystemsBarnAnimalsEvent")

function AgriSystemsBarnAnimalsEvent.emptyNew()
    return Event.new(AgriSystemsBarnAnimalsEvent_mt)
end

function AgriSystemsBarnAnimalsEvent.new(placeable, places)
    local self = AgriSystemsBarnAnimalsEvent.emptyNew()
    self.placeable = placeable
    self.places = places or {}
    return self
end

function AgriSystemsBarnAnimalsEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
    streamWriteUInt8(streamId, #self.places)
    for _, place in ipairs(self.places) do
        streamWriteString(streamId, place.groupId)
        streamWriteUInt8(streamId, place.index)
        streamWriteFloat32(streamId, place.x)
        streamWriteFloat32(streamId, place.z)
    end
end

function AgriSystemsBarnAnimalsEvent:readStream(streamId, connection)
    self.placeable = NetworkUtil.readNodeObject(streamId)
    self.places = {}
    for i = 1, streamReadUInt8(streamId) do
        self.places[i] = {groupId = streamReadString(streamId), index = streamReadUInt8(streamId),
            x = streamReadFloat32(streamId), z = streamReadFloat32(streamId)}
    end
    self:run(connection)
end

function AgriSystemsBarnAnimalsEvent:run(connection)
    local barn = self.placeable
    if barn == nil or not barn:getIsSynchronized() or barn.spec_agriSystemsBiosecurity == nil then return end
    if connection:getIsServer() then
        AgriSystemsBarnWorld:applyPlaces(barn, self.places)
    elseif barn.rootNode ~= nil then
        connection:sendEvent(AgriSystemsBarnAnimalsEvent.new(barn, AgriSystemsBarnWorld:getPlaces(barn)))
    end
end
