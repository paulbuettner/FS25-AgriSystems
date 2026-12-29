-- Client requests contain only a synchronized vehicle reference and a bounded
-- action name. The vehicle specialization validates ownership, funds and all
-- results on the server; state reaches clients through its dirty update stream.
AgriSystemsCleaningActionEvent = {}
local AgriSystemsCleaningActionEvent_mt = Class(AgriSystemsCleaningActionEvent, Event)

InitEventClass(AgriSystemsCleaningActionEvent, "AgriSystemsCleaningActionEvent")

function AgriSystemsCleaningActionEvent.emptyNew()
    return Event.new(AgriSystemsCleaningActionEvent_mt)
end

function AgriSystemsCleaningActionEvent.new(vehicle, actionName, place)
    local self = AgriSystemsCleaningActionEvent.emptyNew()
    self.vehicle = vehicle
    self.actionName = actionName
    self.place = place
    return self
end

function AgriSystemsCleaningActionEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.actionName = streamReadString(streamId)
    self.place = streamReadUInt8(streamId)
    self:run(connection)
end

function AgriSystemsCleaningActionEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.actionName or "")
    streamWriteUInt8(streamId, self.place or 0) -- place on the boom, 0 for all other actions
end

function AgriSystemsCleaningActionEvent:run(connection)
    if self.vehicle ~= nil and self.vehicle:getIsSynchronized()
        and type(self.vehicle.requestAgriSystemsCleaningAction) == "function" then
        self.vehicle:requestAgriSystemsCleaningAction(self.actionName, connection, self.place)
    end
end

function AgriSystemsCleaningActionEvent.sendEvent(vehicle, actionName, place)
    if g_server ~= nil then
        AgriSystemsCleaningActionEvent.new(vehicle, actionName, place):run(nil)
    elseif g_client ~= nil then
        g_client:getServerConnection():sendEvent(AgriSystemsCleaningActionEvent.new(vehicle, actionName, place))
    end
end
