-- Biosecurity state of one husbandry. The server simulates once per in-game hour,
-- clients receive snapshots. Native animals are only counted, except that dead ones are removed.
AgriSystemsHusbandry = {}

local Spec = AgriSystemsHusbandry
local Mod = AgriSystemsFarmBiosecurity
local Simulation = Mod.Simulation
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local MAX_CLOCK_HOURS = 100000000
local MIN_CARE_INTERVAL_MS = 400 -- one step of work by hand counts for half a second
local STATUS = {"susceptible", "incubating", "infectious", "recovering", "recovered"}
local DISEASES = Mod.DiseaseModel.getProfileIds()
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
    local group, animal, surface = basePath .. ".group(?)", basePath .. ".group(?).animal(?)", basePath .. ".surface(?)"
    local entry = basePath .. ".log(?)"
    schema:setXMLSpecializationType("AgriSystemsHusbandry")
    schema:register(XMLValueType.INT, basePath .. "#schemaVersion", "AgriSystems Biosecurity schema")
    schema:register(XMLValueType.FLOAT, basePath .. "#clockHours", "Elapsed in-game hours")
    schema:register(XMLValueType.STRING, group .. "#id", "Animal cohort, equal to the subtype name")
    schema:register(XMLValueType.INT, group .. "#numAnimals", "Number of animals")
    schema:register(XMLValueType.INT, group .. "#deaths", "Animals that died of a disease")
    schema:register(XMLValueType.BOOL, group .. "#diagnosed", "The vet has named the illness")
    schema:register(XMLValueType.INT, basePath .. "#carcasses", "Dead animals in the barn")
    schema:register(XMLValueType.STRING, entry .. "#name", "Barn log entry")
    schema:register(XMLValueType.FLOAT, entry .. "#hour", "Barn log hour")
    schema:register(XMLValueType.STRING, entry .. "#groupId", "Barn log animal group")
    schema:register(XMLValueType.INT, entry .. "#count", "Barn log number of animals")
    schema:register(XMLValueType.FLOAT, entry .. "#cost", "Barn log money spent")
    schema:register(XMLValueType.FLOAT, animal .. "#dirt", "Dirt of one animal")
    schema:register(XMLValueType.STRING, animal .. "#status", "Disease progression state")
    schema:register(XMLValueType.STRING, animal .. "#diseaseId", "Disease profile ID")
    schema:register(XMLValueType.FLOAT, animal .. "#elapsedHours", "Disease progression hours")
    schema:register(XMLValueType.FLOAT, animal .. "#severity", "Disease severity")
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

-- Once a month the base game asks every cluster for its offspring. Sick animals have none.
function Spec.onPeriodChanged(barn, superFunc, ...)
    local spec, system = barn[SPEC_TABLE_NAME], g_currentMission.animalSystem
    local limited = {}
    for _, cluster in ipairs(spec ~= nil and barn.isServer and barn:getClusters() or {}) do
        local subType = system:getSubTypeByIndex(cluster:getSubTypeIndex())
        local share = subType ~= nil and Simulation.getFertileShare(spec.state, subType.name, Mod.CONFIG) or 1
        if share < 1 and cluster.updateReproduction ~= nil then
            local own, native = rawget(cluster, "updateReproduction"), cluster.updateReproduction
            cluster.updateReproduction = function(...) return math.floor((native(...) or 0) * share + 0.5) end
            limited[cluster] = own or false
        end
    end
    superFunc(barn, ...)
    for cluster, own in pairs(limited) do cluster.updateReproduction = own or nil end
end

if PlaceableHusbandryAnimals.onPeriodChanged ~= nil then
    PlaceableHusbandryAnimals.onPeriodChanged =
        Utils.overwrittenFunction(PlaceableHusbandryAnimals.onPeriodChanged, Spec.onPeriodChanged)
end

function Spec.getCohortTitle(id)
    local subType = g_currentMission.animalSystem:getSubTypeByName(id)
    local title = subType ~= nil and g_fillTypeManager:getFillTypeTitleByIndex(subType.fillTypeIndex) or nil
    return title or id
end

function Spec.getSickText(record)
    return string.format(getText("agsBio_sickCount"), Simulation.getNumSick(record), record.numAnimals)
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
    local fertile = Simulation.getFertileShare(spec.state, nil, Mod.CONFIG)
    if fertile < 0.995 then addPercent("agsBio_breedingStop", 1 - fertile, true) end
    for _, id in ipairs(Simulation.getGroupIds(spec.state)) do
        local record = spec.state.groups[id]
        if Simulation.getNumSick(record) > 0 then
            table.insert(infoTable, {title = Spec.getCohortTitle(id), text = Spec.getSickText(record), accentuate = true})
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
        if event.name == "outbreak" or event.name == "died" then
            kind = FSBaseMission.INGAME_NOTIFICATION_CRITICAL
        elseif event.name == "dirty" then
            kind = FSBaseMission.INGAME_NOTIFICATION_INFO
        end
        local title = event.groupId ~= nil and Spec.getCohortTitle(event.groupId) or ""
        if event.count ~= nil then title = string.format("%d x %s", event.count, title) end
        g_currentMission:addIngameNotification(kind,
            string.format(getText("agsBio_notify_" .. event.name), placeable:getName(), title))
    end
end

function Spec:onDelete()
    if AgriSystemsBarnVisuals ~= nil then AgriSystemsBarnVisuals:removeBarn(self) end
end

local function loadState(xmlFile, base)
    local data = {groups = {}, away = {}, hygiene = {surfaces = {}}, log = {},
        carcasses = xmlFile:getValue(base .. "#carcasses", 0)}
    for _, key in xmlFile:iterator(base .. ".log") do
        table.insert(data.log, {name = xmlFile:getValue(key .. "#name"), hour = xmlFile:getValue(key .. "#hour", 0),
            groupId = xmlFile:getValue(key .. "#groupId", ""), count = xmlFile:getValue(key .. "#count", 0),
            cost = xmlFile:getValue(key .. "#cost", 0)})
    end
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
                numAnimals = xmlFile:getValue(key .. "#numAnimals", 1),
                deaths = xmlFile:getValue(key .. "#deaths", 0),
                diagnosed = xmlFile:getValue(key .. "#diagnosed", false),
                animals = {}
            }
            for _, animalKey in xmlFile:iterator(key .. ".animal") do
                table.insert(record.animals, {
                    dirt = xmlFile:getValue(animalKey .. "#dirt", 0),
                    disease = {
                        groupId = id,
                        status = xmlFile:getValue(animalKey .. "#status", "susceptible"),
                        diseaseId = xmlFile:getValue(animalKey .. "#diseaseId"),
                        elapsedHours = xmlFile:getValue(animalKey .. "#elapsedHours", 0),
                        severity = xmlFile:getValue(animalKey .. "#severity", 0)
                    }
                })
            end
            -- Older savegames know no single animals: start healthy, but not as new arrivals.
            if #record.animals == 0 then record.animals[1] = {} end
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
        patches = {}, -- dirt patches on the floor
        slots = {}, -- number in the herd by engine id of the visible animal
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

-- Takes dead animals out of the barn of the base game.
local function removeAnimals(self, deaths)
    for id, count in pairs(deaths) do
        local remaining = -count
        for _, cluster in pairs(self:getClusters()) do
            local subType = g_currentMission.animalSystem:getSubTypeByIndex(cluster:getSubTypeIndex())
            if remaining < 0 and subType ~= nil and subType.name == id then
                remaining = cluster:changeNumAnimals(remaining)
            end
        end
    end
    if next(deaths) ~= nil then self:getClusterSystem():updateNow() end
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
    local deaths
    spec.state, deaths = Simulation.advanceHour(state, spec.clockHours, Mod.CONFIG, math.random)
    notifyOwner(self, before, spec.state)
    removeAnimals(self, deaths)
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

-- Work by hand arrives in steps, nobody works faster by sending more of them.
local function isTooFast(spec, connection)
    local key = connection or "host"
    spec.lastCare = spec.lastCare or setmetatable({}, {__mode = "k"})
    if spec.lastCare[key] ~= nil and g_time - spec.lastCare[key] < MIN_CARE_INTERVAL_MS then return true end
    spec.lastCare[key] = g_time
    return false
end

-- The client only names the action, cohort, animal and worked place. Rules and costs are applied here.
-- shortcut: the distance to the player is not checked, add it if strangers cheat in multiplayer.
function Spec:requestAgriSystemsBiosecurityAction(actionName, groupId, connection, animalIndex, x, z)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil or not isAllowed(self, connection) then return false end
    if Simulation.CARE_ACTIONS[actionName] ~= nil and isTooFast(spec, connection) then return false end
    local state, done = Simulation.runAction(spec.state, actionName, groupId, spec.clockHours, Mod.CONFIG, animalIndex)
    if not done then return false end

    local cost, farmId = Simulation.getCost(spec.state, actionName, groupId, Mod.CONFIG), self:getOwnerFarmId()
    if cost > 0 then
        if g_currentMission:getMoney(farmId) < cost then return false end
        g_farmManager:updateFarmStats(farmId, "expenses", cost)
        g_currentMission:addMoney(-cost, farmId, COST_TYPE, true, true)
    end
    local dirtBefore = Simulation.getBarn(spec.state).dirt
    spec.state = state
    AgriSystemsBarnWorld:trimPatches(self, x, z, dirtBefore)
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
    if name == "kill" then
        local count = 0
        if value > 0 and groupId ~= nil then spec.state, count = Simulation.killAnimal(before, groupId, 1) end
        notifyOwner(self, before, spec.state)
        if count > 0 then removeAnimals(self, {[groupId] = count}) end
        self:raiseDirtyFlags(spec.dirtyFlag)
        return
    end
    spec.state = Mod.DebugValues.set(before, name, groupId, value, spec.clockHours, Mod.CONFIG)
    AgriSystemsBarnWorld:trimPatches(self)
    notifyOwner(self, before, spec.state)
    self:raiseDirtyFlags(spec.dirtyFlag)
end

local function saveGroup(xmlFile, groupKey, id, record)
    local quarantine = record.quarantine
    xmlFile:setValue(groupKey .. "#id", id)
    xmlFile:setValue(groupKey .. "#numAnimals", record.numAnimals)
    xmlFile:setValue(groupKey .. "#deaths", record.deaths)
    xmlFile:setValue(groupKey .. "#diagnosed", record.diagnosed == true)
    for index, animal in ipairs(record.animals) do
        local animalKey, disease = string.format("%s.animal(%d)", groupKey, index - 1), animal.disease
        xmlFile:setValue(animalKey .. "#dirt", animal.dirt)
        xmlFile:setValue(animalKey .. "#status", disease.status)
        if disease.diseaseId ~= nil then xmlFile:setValue(animalKey .. "#diseaseId", disease.diseaseId) end
        xmlFile:setValue(animalKey .. "#elapsedHours", disease.elapsedHours)
        xmlFile:setValue(animalKey .. "#severity", disease.severity)
    end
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
    xmlFile:setValue(key .. "#carcasses", spec.state.carcasses)
    for number, entry in ipairs(spec.state.log) do
        local logKey = string.format("%s.log(%d)", key, number - 1)
        for _, name in ipairs({"name", "hour", "groupId", "count", "cost"}) do xmlFile:setValue(logKey .. "#" .. name, entry[name]) end
    end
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

local function indexOf(list, value)
    for index, entry in ipairs(list) do if entry == value then return index end end
    return 1
end

-- One byte per value is enough for the display. The hours of a phase stay on the server.
local function writeAnimal(streamId, animal)
    local disease = animal.disease
    streamWriteUInt8(streamId, math.floor(animal.dirt * 255 + 0.5))
    streamWriteUInt8(streamId, indexOf(STATUS, disease.status))
    if disease.status ~= STATUS[1] then
        streamWriteUInt8(streamId, indexOf(DISEASES, disease.diseaseId))
        streamWriteUInt8(streamId, math.floor(disease.severity * 255 + 0.5))
    end
end

local function readAnimal(streamId, id)
    local animal = {dirt = streamReadUInt8(streamId) / 255, disease = {groupId = id}}
    animal.disease.status = STATUS[streamReadUInt8(streamId)]
    if animal.disease.status ~= STATUS[1] then
        animal.disease.diseaseId = DISEASES[streamReadUInt8(streamId)]
        animal.disease.severity = streamReadUInt8(streamId) / 255
    end
    return animal
end

local function writeState(streamId, spec)
    streamWriteFloat32(streamId, spec.clockHours)
    local ids = Simulation.getGroupIds(spec.state)
    streamWriteUInt8(streamId, #ids)
    for _, id in ipairs(ids) do
        local record = spec.state.groups[id]
        streamWriteString(streamId, id)
        streamWriteUInt16(streamId, record.numAnimals)
        streamWriteUInt16(streamId, record.deaths)
        streamWriteBool(streamId, record.diagnosed == true)
        streamWriteUInt8(streamId, #record.animals)
        for _, animal in ipairs(record.animals) do writeAnimal(streamId, animal) end
        if streamWriteBool(streamId, record.quarantine ~= nil) then
            streamWriteFloat32(streamId, record.quarantine.startedAtHours)
            streamWriteFloat32(streamId, record.quarantine.durationHours)
            streamWriteBool(streamId, record.quarantine.hygieneCompliant)
            streamWriteBool(streamId, record.quarantine.releaseRequested)
        end
    end
    streamWriteUInt16(streamId, spec.state.carcasses)
    streamWriteUInt8(streamId, #spec.state.log)
    for _, entry in ipairs(spec.state.log) do
        streamWriteString(streamId, entry.name)
        streamWriteFloat32(streamId, entry.hour)
        streamWriteString(streamId, entry.groupId)
        streamWriteUInt16(streamId, entry.count)
        streamWriteFloat32(streamId, entry.cost)
    end
    local barn = Simulation.getBarn(spec.state)
    streamWriteFloat32(streamId, barn.dirt)
    streamWriteFloat32(streamId, barn.contamination)
    streamWriteFloat32(streamId, barn.disinfectantUntilHours)
    streamWriteFloat32(streamId, barn.pendingDisinfectantEffectiveness)
    AgriSystemsBarnWorld.writePatches(streamId, spec.patches)
end

local function readState(streamId, spec)
    local data = {groups = {}, hygiene = {surfaces = {}}}
    spec.clockHours = streamReadFloat32(streamId)
    for _ = 1, streamReadUInt8(streamId) do
        local id = streamReadString(streamId)
        local record = {numAnimals = streamReadUInt16(streamId), deaths = streamReadUInt16(streamId), animals = {}}
        record.diagnosed = streamReadBool(streamId)
        for index = 1, streamReadUInt8(streamId) do record.animals[index] = readAnimal(streamId, id) end
        if streamReadBool(streamId) then
            record.quarantine = {groupId = id, active = true}
            record.quarantine.startedAtHours = streamReadFloat32(streamId)
            record.quarantine.durationHours = streamReadFloat32(streamId)
            record.quarantine.hygieneCompliant = streamReadBool(streamId)
            record.quarantine.releaseRequested = streamReadBool(streamId)
        end
        data.groups[id] = record
    end
    data.carcasses = streamReadUInt16(streamId)
    data.log = {}
    for number = 1, streamReadUInt8(streamId) do
        local entry = {name = streamReadString(streamId)}
        entry.hour = streamReadFloat32(streamId)
        entry.groupId = streamReadString(streamId)
        entry.count = streamReadUInt16(streamId)
        entry.cost = streamReadFloat32(streamId)
        data.log[number] = entry
    end
    local barn = {}
    barn.dirt = streamReadFloat32(streamId)
    barn.contamination = streamReadFloat32(streamId)
    barn.disinfectantUntilHours = streamReadFloat32(streamId)
    barn.pendingDisinfectantEffectiveness = streamReadFloat32(streamId)
    data.hygiene.surfaces.barn = barn
    spec.state = Simulation.validateState(data)
    spec.patches = AgriSystemsBarnWorld.readPatches(streamId)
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
