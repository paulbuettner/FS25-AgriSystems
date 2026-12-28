-- Client request: husbandry, action name and cohort. The husbandry checks farm,
-- funds and rules on the server; the result reaches clients through its update stream.
AgriSystemsBiosecurityActionEvent = {}
local AgriSystemsBiosecurityActionEvent_mt = Class(AgriSystemsBiosecurityActionEvent, Event)

InitEventClass(AgriSystemsBiosecurityActionEvent, "AgriSystemsBiosecurityActionEvent")

function AgriSystemsBiosecurityActionEvent.emptyNew()
    return Event.new(AgriSystemsBiosecurityActionEvent_mt)
end

function AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId)
    local self = AgriSystemsBiosecurityActionEvent.emptyNew()
    self.placeable = placeable
    self.actionName = actionName
    self.groupId = groupId
    return self
end

function AgriSystemsBiosecurityActionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.placeable)
    streamWriteString(streamId, self.actionName)
    streamWriteString(streamId, self.groupId or "")
end

function AgriSystemsBiosecurityActionEvent:readStream(streamId, connection)
    self.placeable = NetworkUtil.readNodeObject(streamId)
    self.actionName = streamReadString(streamId)
    self.groupId = streamReadString(streamId)
    self:run(connection)
end

function AgriSystemsBiosecurityActionEvent:run(connection)
    local placeable = self.placeable
    if placeable ~= nil and placeable:getIsSynchronized()
        and placeable.requestAgriSystemsBiosecurityAction ~= nil then
        placeable:requestAgriSystemsBiosecurityAction(self.actionName, self.groupId, connection)
    end
end

function AgriSystemsBiosecurityActionEvent.sendEvent(placeable, actionName, groupId)
    local event = AgriSystemsBiosecurityActionEvent.new(placeable, actionName, groupId)
    if g_server ~= nil then
        event:run(nil)
    else
        g_client:getServerConnection():sendEvent(event)
    end
end
