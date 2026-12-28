-- Biosecurity state of one husbandry. The server simulates once per in-game hour,
-- clients receive snapshots. Native animals are only counted, never changed.
AgriSystemsHusbandry = {}

local Spec = AgriSystemsHusbandry
local Mod = AgriSystemsFarmBiosecurity
local Simulation = Mod.Simulation
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local MAX_CLOCK_HOURS = 100000000
local COST_TYPE = MoneyType.ANIMAL_UPKEEP or MoneyType.NEW_ANIMALS_COST
Spec.SPEC_TABLE_NAME = SPEC_TABLE_NAME

-- Savegame node name. Must equal the registered specialization name, which the
-- engine prefixes with the mod name; register.lua stores the resolved key.
local function getRootKey()
    return Mod.HUSBANDRY_SPEC_NAME or "agriSystemsHusbandry"
end

function Spec.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(PlaceableHusbandryAnimals, specializations)
end

function Spec.registerSavegameXMLPaths(schema, basePath)
    local group, surface = basePath .. ".group(?)", basePath .. ".surface(?)"
    schema:setXMLSpecializationType("AgriSystemsHusbandry")
    schema:register(XMLValueType.INT, basePath .. "#schemaVersion", "AgriSystems Biosecurity schema")
    schema:register(XMLValueType.FLOAT, basePath .. "#clockHours", "Elapsed in-game hours")
    schema:register(XMLValueType.STRING, group .. "#id", "Animal cohort, equal to the subtype name")
    schema:register(XMLValueType.STRING, group .. "#status", "Disease progression state")
    schema:register(XMLValueType.STRING, group .. "#diseaseId", "Disease profile ID")
    schema:register(XMLValueType.FLOAT, group .. "#elapsedHours", "Disease progression hours")
    schema:register(XMLValueType.FLOAT, group .. "#exposureLoad", "Exposure load")
    schema:register(XMLValueType.FLOAT, group .. "#severity", "Disease severity")
    schema:register(XMLValueType.BOOL, group .. "#quarantineActive", "Quarantine active")
    schema:register(XMLValueType.FLOAT, group .. "#quarantineStart", "Quarantine start time")
    schema:register(XMLValueType.FLOAT, group .. "#quarantineDuration", "Quarantine duration")
    schema:register(XMLValueType.BOOL, group .. "#hygieneCompliant", "Quarantine hygiene compliance")
    schema:register(XMLValueType.BOOL, group .. "#releaseRequested", "Quarantine release requested")
    schema:register(XMLValueType.INT, group .. "#awayHours", "Hours since the cohort left the barn")
    schema:register(XMLValueType.STRING, surface .. "#id", "Hygiene surface ID")
    schema:register(XMLValueType.FLOAT, surface .. "#dirt", "Surface dirt load")
    schema:register(XMLValueType.FLOAT, surface .. "#contamination", "Surface contamination")
    schema:register(XMLValueType.FLOAT, surface .. "#disinfectantUntil", "Disinfection contact-time end")
    schema:register(XMLValueType.FLOAT, surface .. "#pendingEffectiveness", "Pending disinfection effectiveness")
    schema:setXMLSpecializationType()
end

function Spec.registerFunctions(placeableType)
    SpecializationUtil.registerFunction(placeableType, "setAgriSystemsDebugValue", Spec.setAgriSystemsDebugValue)
    SpecializationUtil.registerFunction(placeableType, "requestAgriSystemsBiosecurityAction", Spec.requestAgriSystemsBiosecurityAction)
end

function Spec.registerOverwrittenFunctions(placeableType)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "getNeedHourChanged", Spec.getNeedHourChanged)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "updateProduction", Spec.updateProduction)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "updateInfo", Spec.updateInfo)
end

function Spec.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onDelete", "onHusbandryAnimalsUpdate", "onHourChanged", "onWriteStream",
        "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, Spec)
    end
end

function Spec:getNeedHourChanged(superFunc)
    return superFunc(self) or true
end

-- Sick animals give less milk, wool or eggs. Health and reproduction stay native.
function Spec:updateProduction(superFunc, foodFactor)
    local factor = superFunc(self, foodFactor)
    local spec = self[SPEC_TABLE_NAME]
    return spec ~= nil and factor * Simulation.getProductivity(spec.state, Mod.CONFIG) or factor
end

local function getText(key)
    return g_i18n:getText(key, MOD_NAME)
end

function Spec.getCohortTitle(id)
    local subType = g_currentMission.animalSystem:getSubTypeByName(id)
    local title = subType ~= nil and g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex) or nil
    return title or id
end

-- Rows for the info box while standing at the barn.
function Spec:updateInfo(superFunc, infoTable)
    superFunc(self, infoTable)
    local spec = self[SPEC_TABLE_NAME]
    if spec == nil or next(spec.state.groups) == nil then return end
    local barn = Simulation.getBarn(spec.state)
    local function addPercent(key, value, isBad)
        table.insert(infoTable, {title = getText(key), text = string.format("%d %%", value * 100 + 0.5), accentuate = isBad})
    end
    addPercent("agsBio_dirt", barn.dirt, barn.dirt >= Mod.CONFIG.hygiene.dirtyThreshold)
    addPercent("agsBio_contamination", barn.contamination, barn.contamination >= 0.33)
    -- The production display of the game does not know about this loss.
    local productivity = Simulation.getProductivity(spec.state, Mod.CONFIG)
    if productivity < 0.995 then addPercent("agsBio_outputLoss", 1 - productivity, true) end
    for _, id in ipairs(Simulation.getGroupIds(spec.state)) do
        local record = spec.state.groups[id]
        if Mod.DiseaseModel.isSick(record.disease) then
            table.insert(infoTable, {title = Spec.getCohortTitle(id), text = getText("agsBio_status_" .. record.disease.status), accentuate = true})
        elseif record.quarantine ~= nil then
            table.insert(infoTable, {title = Spec.getCohortTitle(id), text = getText("agsBio_column_quarantine")})
        end
    end
end

-- Runs on every machine with a player; the dedicated server has nobody to tell.
local function notifyOwner(placeable, oldState, newState)
    if not placeable.isClient or placeable:getOwnerFarmId() ~= g_currentMission:getFarmId() then return end
    for _, event in ipairs(Simulation.getEvents(oldState, newState, Mod.CONFIG)) do
        local kind = FSBaseMission.INGAME_NOTIFICATION_OK
        if event.name == "outbreak" then
            kind = FSBaseMission.INGAME_NOTIFICATION_CRITICAL
        elseif event.name == "dirty" then
            kind = FSBaseMission.INGAME_NOTIFICATION_INFO
        end
        local title = event.groupId ~= nil and Spec.getCohortTitle(event.groupId) or ""
        g_currentMission:addIngameNotification(kind,
            string.format(getText("agsBio_notify_" .. event.name), placeable:getName(), title))
    end
end

function Spec:onDelete()
    if AgriSystemsBarnVisuals ~= nil then AgriSystemsBarnVisuals:removeBarn(self) end
end

local function loadState(xmlFile, base)
    local data = {groups = {}, away = {}, hygiene = {surfaces = {}}}
    for _, key in xmlFile:iterator(base .. ".group") do
        local id = xmlFile:getValue(key .. "#id")
        if id ~= nil and id ~= "" then
            local quarantine = nil
            if xmlFile:getValue(key .. "#quarantineActive", false) then
                quarantine = {
                    groupId = id,
                    active = true,
                    startedAtHours = xmlFile:getValue(key .. "#quarantineStart", 0),
                    durationHours = xmlFile:getValue(key .. "#quarantineDuration", 48),
                    hygieneCompliant = xmlFile:getValue(key .. "#hygieneCompliant", false),
                    releaseRequested = xmlFile:getValue(key .. "#releaseRequested", false)
                }
            end
            local record = {
                quarantine = quarantine,
                disease = {
                    groupId = id,
                    status = xmlFile:getValue(key .. "#status", "susceptible"),
                    diseaseId = xmlFile:getValue(key .. "#diseaseId"),
                    elapsedHours = xmlFile:getValue(key .. "#elapsedHours", 0),
                    exposureLoad = xmlFile:getValue(key .. "#exposureLoad", 0),
                    severity = xmlFile:getValue(key .. "#severity", 0)
                }
            }
            local awayHours = xmlFile:getValue(key .. "#awayHours")
            if awayHours ~= nil then
                data.away[id] = {record = record, hours = awayHours}
            else
                data.groups[id] = record
            end
        end
    end
    for _, key in xmlFile:iterator(base .. ".surface") do
        local id = xmlFile:getValue(key .. "#id")
        if id ~= nil and id ~= "" then
            data.hygiene.surfaces[id] = {
                dirt = xmlFile:getValue(key .. "#dirt", 0),
                contamination = xmlFile:getValue(key .. "#contamination", 0),
                disinfectantUntilHours = xmlFile:getValue(key .. "#disinfectantUntil", 0),
                pendingDisinfectantEffectiveness = xmlFile:getValue(key .. "#pendingEffectiveness", 0)
            }
        end
    end
    return Simulation.validateState(data)
end

function Spec:onLoad(savegame)
    local spec = {
        state = Simulation.createState(),
        clockHours = 0,
        dirtyFlag = self:getNextDirtyFlag()
    }
    self[SPEC_TABLE_NAME] = spec
    if not self.isServer or savegame == nil then return end

    local xmlFile, base = savegame.xmlFile, savegame.key .. "." .. getRootKey()
    if not xmlFile:hasProperty(base) then
        -- Mod added to a running game: animals already in the barn are not arrivals.
        spec.adoptExisting = true
        return
    end
    local schemaVersion = xmlFile:getValue(base .. "#schemaVersion", 1)
    if schemaVersion ~= 1 then
        Logging.xmlWarning(xmlFile, "Unsupported AgriSystems Biosecurity schema %s; defaults used", tostring(schemaVersion))
        spec.adoptExisting = true
        return
    end
    spec.clockHours = math.max(0, math.min(MAX_CLOCK_HOURS, xmlFile:getValue(base .. "#clockHours", 0)))
    spec.state = loadState(xmlFile, base)
end

-- All clusters of one subtype form a cohort. The base game saves animals by
-- subType.name as well, while engine cluster IDs change on split and merge.
local function countCohorts(clusters)
    local counts = {}
    for _, cluster in pairs(clusters or {}) do
        local subType = g_currentMission.animalSystem:getSubTypeByIndex(cluster:getSubTypeIndex())
        if subType ~= nil and type(subType.name) == "string" and subType.name ~= "" then
            counts[subType.name] = (counts[subType.name] or 0) + cluster:getNumAnimals()
        end
    end
    return counts
end

function Spec:onHusbandryAnimalsUpdate(clusters)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil then return end
    local counts = countCohorts(clusters)
    local state, removed = Simulation.removeEmptyCohorts(spec.state, counts)
    local changed
    spec.state, changed = Simulation.addCohorts(
        state, counts, spec.clockHours, Mod.CONFIG, math.random, spec.adoptExisting
    )
    if changed or removed then self:raiseDirtyFlags(spec.dirtyFlag) end
end

local function advanceHour(self, spec)
    spec.clockHours = math.min(MAX_CLOCK_HOURS, spec.clockHours + 1)
    local counts = countCohorts(self:getClusters())
    local state = Simulation.addCohorts(
        spec.state, counts, spec.clockHours, Mod.CONFIG, math.random, spec.adoptExisting
    )
    spec.adoptExisting = false
    state = Simulation.removeEmptyCohorts(state, counts)
    local before = spec.state
    spec.state = Simulation.advanceHour(state, spec.clockHours, Mod.CONFIG, math.random)
    notifyOwner(self, before, spec.state)
    self:raiseDirtyFlags(spec.dirtyFlag)
end

function Spec:onHourChanged()
    local spec = self[SPEC_TABLE_NAME]
    if self.isServer and spec ~= nil then advanceHour(self, spec) end
end

-- connection is nil for the host itself. Only members of the owning farm may act.
local function isAllowed(placeable, connection)
    local ownerFarmId = placeable:getOwnerFarmId()
    if connection == nil then return ownerFarmId == g_currentMission:getFarmId() end
    local user = g_currentMission.userManager:getUserByConnection(connection)
    local farm = user ~= nil and g_farmManager:getFarmByUserId(user:getId()) or nil
    return farm ~= nil and farm.farmId == ownerFarmId
end

-- The client only names the action and cohort. Rules and costs are applied here.
function Spec:requestAgriSystemsBiosecurityAction(actionName, groupId, connection)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil or not isAllowed(self, connection) then return false end
    local state, done = Simulation.runAction(spec.state, actionName, groupId, spec.clockHours, Mod.CONFIG)
    if not done then return false end

    local cost, farmId = Simulation.getCost(spec.state, actionName, groupId, Mod.CONFIG), self:getOwnerFarmId()
    if cost > 0 then
        if g_currentMission:getMoney(farmId) < cost then return false end
        g_farmManager:updateFarmStats(farmId, "expenses", cost)
        g_currentMission:addMoney(-cost, farmId, COST_TYPE, true, true)
    end
    spec.state = state
    self:raiseDirtyFlags(spec.dirtyFlag)
    return true
end

-- Test help for the host, free of charge. Clients have no way to call this.
function Spec:setAgriSystemsDebugValue(name, groupId, value)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil or value == nil then return end
    if name == "advanceHours" then
        for _ = 1, value do advanceHour(self, spec) end
        return
    end
    local before = spec.state
    spec.state = Mod.DebugValues.set(before, name, groupId, value, spec.clockHours, Mod.CONFIG)
    notifyOwner(self, before, spec.state)
    self:raiseDirtyFlags(spec.dirtyFlag)
end

local function saveGroup(xmlFile, groupKey, id, record)
    local disease, quarantine = record.disease, record.quarantine
    xmlFile:setValue(groupKey .. "#id", id)
    xmlFile:setValue(groupKey .. "#status", disease.status)
    if disease.diseaseId ~= nil then xmlFile:setValue(groupKey .. "#diseaseId", disease.diseaseId) end
    xmlFile:setValue(groupKey .. "#elapsedHours", disease.elapsedHours)
    xmlFile:setValue(groupKey .. "#exposureLoad", disease.exposureLoad)
    xmlFile:setValue(groupKey .. "#severity", disease.severity)
    if quarantine ~= nil then
        xmlFile:setValue(groupKey .. "#quarantineActive", quarantine.active)
        xmlFile:setValue(groupKey .. "#quarantineStart", quarantine.startedAtHours)
        xmlFile:setValue(groupKey .. "#quarantineDuration", quarantine.durationHours)
        xmlFile:setValue(groupKey .. "#hygieneCompliant", quarantine.hygieneCompliant)
        xmlFile:setValue(groupKey .. "#releaseRequested", quarantine.releaseRequested)
    end
end

function Spec:saveToXMLFile(xmlFile, key, usedModNames)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil then return end
    xmlFile:setValue(key .. "#schemaVersion", 1)
    xmlFile:setValue(key .. "#clockHours", spec.clockHours)
    local numGroups = 0
    local function getNextKey()
        numGroups = numGroups + 1
        return string.format("%s.group(%d)", key, numGroups - 1)
    end
    for id, record in pairs(spec.state.groups) do saveGroup(xmlFile, getNextKey(), id, record) end
    for id, away in pairs(spec.state.away) do
        local groupKey = getNextKey()
        saveGroup(xmlFile, groupKey, id, away.record)
        xmlFile:setValue(groupKey .. "#awayHours", away.hours)
    end
    local index = 0
    for id, surface in pairs(spec.state.hygiene.surfaces) do
        local surfaceKey = string.format("%s.surface(%d)", key, index)
        xmlFile:setValue(surfaceKey .. "#id", id)
        xmlFile:setValue(surfaceKey .. "#dirt", surface.dirt)
        xmlFile:setValue(surfaceKey .. "#contamination", surface.contamination)
        xmlFile:setValue(surfaceKey .. "#disinfectantUntil", surface.disinfectantUntilHours)
        xmlFile:setValue(surfaceKey .. "#pendingEffectiveness", surface.pendingDisinfectantEffectiveness)
        index = index + 1
    end
end

local function writeState(streamId, spec)
    streamWriteFloat32(streamId, spec.clockHours)
    local ids = Simulation.getGroupIds(spec.state)
    streamWriteUInt8(streamId, #ids)
    for _, id in ipairs(ids) do
        local record = spec.state.groups[id]
        streamWriteString(streamId, id)
        streamWriteUInt16(streamId, record.numAnimals)
        streamWriteString(streamId, record.disease.status)
        streamWriteString(streamId, record.disease.diseaseId or "")
        streamWriteFloat32(streamId, record.disease.severity)
        if streamWriteBool(streamId, record.quarantine ~= nil) then
            streamWriteFloat32(streamId, record.quarantine.startedAtHours)
            streamWriteFloat32(streamId, record.quarantine.durationHours)
            streamWriteBool(streamId, record.quarantine.hygieneCompliant)
            streamWriteBool(streamId, record.quarantine.releaseRequested)
        end
    end
    local barn = Simulation.getBarn(spec.state)
    streamWriteFloat32(streamId, barn.dirt)
    streamWriteFloat32(streamId, barn.contamination)
    streamWriteFloat32(streamId, barn.disinfectantUntilHours)
    streamWriteFloat32(streamId, barn.pendingDisinfectantEffectiveness)
end

local function readState(streamId, spec)
    local data = {groups = {}, hygiene = {surfaces = {}}}
    spec.clockHours = streamReadFloat32(streamId)
    for _ = 1, streamReadUInt8(streamId) do
        local id = streamReadString(streamId)
        local record = {numAnimals = streamReadUInt16(streamId)}
        record.disease = {groupId = id, status = streamReadString(streamId)}
        local diseaseId = streamReadString(streamId)
        record.disease.diseaseId = diseaseId ~= "" and diseaseId or nil
        record.disease.severity = streamReadFloat32(streamId)
        if streamReadBool(streamId) then
            record.quarantine = {groupId = id, active = true}
            record.quarantine.startedAtHours = streamReadFloat32(streamId)
            record.quarantine.durationHours = streamReadFloat32(streamId)
            record.quarantine.hygieneCompliant = streamReadBool(streamId)
            record.quarantine.releaseRequested = streamReadBool(streamId)
        end
        data.groups[id] = record
    end
    local barn = {}
    barn.dirt = streamReadFloat32(streamId)
    barn.contamination = streamReadFloat32(streamId)
    barn.disinfectantUntilHours = streamReadFloat32(streamId)
    barn.pendingDisinfectantEffectiveness = streamReadFloat32(streamId)
    data.hygiene.surfaces.barn = barn
    spec.state = Simulation.validateState(data)
end

function Spec:onWriteStream(streamId, connection)
    if not connection:getIsServer() then writeState(streamId, self[SPEC_TABLE_NAME]) end
end

function Spec:onReadStream(streamId, connection)
    if connection:getIsServer() then readState(streamId, self[SPEC_TABLE_NAME]) end
end

function Spec:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC_TABLE_NAME]
    if streamWriteBool(streamId, bit32.band(dirtyMask, spec.dirtyFlag) ~= 0) then
        writeState(streamId, spec)
    end
end

function Spec:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        local spec = self[SPEC_TABLE_NAME]
        local before = spec.state
        readState(streamId, spec)
        notifyOwner(self, before, spec.state)
    end
end
