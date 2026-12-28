-- Client request: husbandry, action name, cohort animal number (0: none) and,
-- for work on the floor, its place. The husbandry checks farm, funds and rules on the server; the result reaches clients through its update stream.
AgriSystemsBiosecurityActionEvent = {}
local AgriSystemsBiosecurityActionEvent_mt = Class(AgriSystemsBiosecurityActionEvent, Event)

InitEventClass(AgriSystemsBiosecurityActionEvent, "AgriSystemsBiosecurityActionEvent")

function AgriSystemsBiosecurityActionEvent.emptyNew()
    return Event.new(AgriSystemsBiosecurityActionEvent_mt)
end

function AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId, animalIndex, x, z)
    local self = AgriSystemsBiosecurityActionEvent.emptyNew()
    self.placeable = placeable
    self.actionName = actionName
    self.groupId = groupId
    self.animalIndex = animalIndex
    self.x, self.z = x, z
    return self
end

function AgriSystemsBiosecurityActionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
    streamWriteString(streamId, self.actionName)
    streamWriteString(streamId, self.groupId or "")
    streamWriteUInt8(streamId, self.animalIndex or 0)
    if streamWriteBool(streamId, self.x ~= nil) then
        streamWriteFloat32(streamId, self.x)
        streamWriteFloat32(streamId, self.z)
    end
end

function AgriSystemsBiosecurityActionEvent:readStream(streamId, connection)
    self.placeable = NetworkUtil.readNodeObject(streamId)
    self.actionName = streamReadString(streamId)
    self.groupId = streamReadString(streamId)
    self.animalIndex = streamReadUInt8(streamId)
    if streamReadBool(streamId) then self.x, self.z = streamReadFloat32(streamId), streamReadFloat32(streamId) end
    self:run(connection)
end

function AgriSystemsBiosecurityActionEvent:run(connection)
    local placeable = self.placeable
    if placeable ~= nil and placeable:getIsSynchronized()
        and placeable.requestAgriSystemsBiosecurityAction ~= nil then
        placeable:requestAgriSystemsBiosecurityAction(self.actionName, self.groupId, connection, self.animalIndex,
            self.x, self.z)
    end
end

function AgriSystemsBiosecurityActionEvent.sendEvent(placeable, actionName, groupId, animalIndex, x, z)
    local event = AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId, animalIndex, x, z)
    if g_server ~= nil then
        event:run(nil)
    else
        g_client:getServerConnection():sendEvent(event)
    end
end
