-- Client request: husbandry, action name, cohort and animal number (0: none). The husbandry checks farm,
-- funds and rules on the server; the result reaches clients through its update stream.
AgriSystemsBiosecurityActionEvent = {}
local AgriSystemsBiosecurityActionEvent_mt = Class(AgriSystemsBiosecurityActionEvent, Event)

InitEventClass(AgriSystemsBiosecurityActionEvent, "AgriSystemsBiosecurityActionEvent")

function AgriSystemsBiosecurityActionEvent.emptyNew()
    return Event.new(AgriSystemsBiosecurityActionEvent_mt)
end

function AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId, animalIndex)
    local self = AgriSystemsBiosecurityActionEvent.emptyNew()
    self.placeable = placeable
    self.actionName = actionName
    self.groupId = groupId
    self.animalIndex = animalIndex
    return self
end

function AgriSystemsBiosecurityActionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
    streamWriteString(streamId, self.actionName)
    streamWriteString(streamId, self.groupId or "")
    streamWriteUInt8(streamId, self.animalIndex or 0)
end

function AgriSystemsBiosecurityActionEvent:readStream(streamId, connection)
    self.placeable = NetworkUtil.readNodeObject(streamId)
    self.actionName = streamReadString(streamId)
    self.groupId = streamReadString(streamId)
    self.animalIndex = streamReadUInt8(streamId)
    self:run(connection)
end

function AgriSystemsBiosecurityActionEvent:run(connection)
    local placeable = self.placeable
    if placeable ~= nil and placeable:getIsSynchronized()
        and placeable.requestAgriSystemsBiosecurityAction ~= nil then
        placeable:requestAgriSystemsBiosecurityAction(self.actionName, self.groupId, connection, self.animalIndex)
    end
end

function AgriSystemsBiosecurityActionEvent.sendEvent(placeable, actionName, groupId, animalIndex)
    local event = AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId, animalIndex)
    if g_server ~= nil then
        event:run(nil)
    else
        g_client:getServerConnection():sendEvent(event)
    end
end
