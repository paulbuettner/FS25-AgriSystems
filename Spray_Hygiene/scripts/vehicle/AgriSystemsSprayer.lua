AgriSystemsSprayer = {}

local Spec = AgriSystemsSprayer
local MOD_NAME = g_currentModName or "FS25_AgriSystems_SprayHygiene"
local ROOT_KEY = MOD_NAME .. ".agriSystemsSprayer"
local SPEC_TABLE_NAME = "spec_" .. ROOT_KEY
local MAX_RESIDUE_ENTRIES = 48
local MAX_NOZZLE_GROUPS = 32
local TEXT_BY_ACTION = {
    rinseTank = "ags_cleaning_rinse_tank", flushLines = "ags_cleaning_flush_lines", cleanFilters = "ags_cleaning_clean_filters"
}
local PRECISION_SPRAYER = "spec_FS25_precisionFarming.extendedSprayer"
local NOZZLE_GROUP = 1 -- the whole boom is modeled as one group

local function safeNumber(value, minimum, maximum, fallback)
    if type(value) ~= "number" or value ~= value
        or value == math.huge or value == -math.huge then
        return fallback
    end
    return math.max(minimum, math.min(maximum, value))
end

-- Places of the boom with a replaced nozzle, at most 64.
local function getReplacedPlaces(spec)
    local places = {}
    for place in pairs(spec.condition.replacedNozzles) do table.insert(places, place) end
    table.sort(places)
    return places
end

local function writeState(streamId, spec)
    streamWriteFloat32(streamId, spec.condition.condition)
    streamWriteFloat32(streamId, spec.condition.wear)
    streamWriteFloat32(streamId, spec.condition.calibration)
    streamWriteFloat32(streamId, spec.condition.outside)
    local places = getReplacedPlaces(spec)
    streamWriteUInt8(streamId, #places)
    for _, place in ipairs(places) do
        streamWriteUInt8(streamId, place)
        streamWriteFloat32(streamId, spec.condition.replacedNozzles[place])
    end

    local groups = {}
    for groupId, blockage in pairs(spec.condition.nozzleBlockage) do
        local index = tonumber(groupId)
        if index ~= nil and index >= 1 and index <= MAX_NOZZLE_GROUPS then
            table.insert(groups, {index = math.floor(index), blockage = blockage})
        end
    end
    table.sort(groups, function(a, b) return a.index < b.index end)
    while #groups > MAX_NOZZLE_GROUPS do
        table.remove(groups)
    end

    streamWriteUInt8(streamId, #groups)
    for _, group in ipairs(groups) do
        streamWriteUInt8(streamId, group.index)
        streamWriteFloat32(streamId, group.blockage)
    end

    local residues = {}
    for compartment, entries in pairs(spec.cleaning.residues) do
        for productClass, amount in pairs(entries) do
            table.insert(residues, {
                    compartment = compartment,
                    productClass = productClass,
                    amount = amount
                })
        end
    end
    table.sort(residues, function(a, b)
        if a.compartment == b.compartment then
            return a.productClass < b.productClass
        end
        return a.compartment < b.compartment
    end)
    while #residues > MAX_RESIDUE_ENTRIES do
        table.remove(residues)
    end

    streamWriteUInt8(streamId, #residues)
    for _, residue in ipairs(residues) do
        streamWriteString(streamId, residue.compartment)
        streamWriteString(streamId, residue.productClass)
        streamWriteFloat32(streamId, residue.amount)
    end

    local active = spec.cleaning.activeAction
    streamWriteBool(streamId, active ~= nil)
    if active ~= nil then
        streamWriteString(streamId, active.name)
        streamWriteUIntN(streamId, math.floor(safeNumber(active.remainingMs, 0, 600000, 0)), 20)
        streamWriteUIntN(streamId, math.floor(safeNumber(active.durationMs, 1, 600000, 1)), 20)
        streamWriteUIntN(streamId, math.floor(safeNumber(active.farmId, 0, 65535, 0)), 16)
    end
end

local function readState(streamId, spec)
    local condition = {
        condition = streamReadFloat32(streamId),
        wear = streamReadFloat32(streamId),
        calibration = streamReadFloat32(streamId),
        outside = streamReadFloat32(streamId),
        nozzleBlockage = {},
        replacedNozzles = {}
    }
    for _ = 1, streamReadUInt8(streamId) do
        local place = streamReadUInt8(streamId)
        condition.replacedNozzles[place] = streamReadFloat32(streamId)
    end

    local groupCount = math.min(streamReadUInt8(streamId), MAX_NOZZLE_GROUPS)
    for _ = 1, groupCount do
        local index = streamReadUInt8(streamId)
        local blockage = streamReadFloat32(streamId)
        if index >= 1 and index <= MAX_NOZZLE_GROUPS then
            condition.nozzleBlockage[tostring(index)] = blockage
        end
    end
    spec.condition = AgriSystemsSprayHygiene.SprayerCondition.validateState(condition)

    local cleaning = {residues = {tank = {}, lines = {}, filters = {}}}
    local residueCount = math.min(streamReadUInt8(streamId), MAX_RESIDUE_ENTRIES)
    for _ = 1, residueCount do
        local compartment = streamReadString(streamId)
        local productClass = streamReadString(streamId)
        local amount = streamReadFloat32(streamId)
        if cleaning.residues[compartment] ~= nil
            and type(productClass) == "string" and productClass ~= "" then
            cleaning.residues[compartment][productClass] = safeNumber(amount, 0, 1, 0)
        end
    end
    if streamReadBool(streamId) then
        cleaning.activeAction = {
            name = streamReadString(streamId),
            remainingMs = streamReadUIntN(streamId, 20),
            durationMs = streamReadUIntN(streamId, 20),
            farmId = streamReadUIntN(streamId, 16)
        }
    end
    spec.cleaning = AgriSystemsSprayHygiene.SprayerCleaning.validateState(cleaning)
end

local function markStateDirty(vehicle, spec)
    if spec.dirtyFlag ~= nil then
        vehicle:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function Spec.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Sprayer, specializations)
end

function Spec.initSpecialization()
    local schema = Vehicle.xmlSchemaSavegame
    local base = "vehicles.vehicle(?)." .. ROOT_KEY
    Vehicle.xmlSchemaSavegame:setXMLSpecializationType("AgriSystemsSprayer")
    schema:register(XMLValueType.INT, base .. "#schemaVersion", "AgriSystems state schema version")
    schema:register(XMLValueType.FLOAT, base .. "#condition", "Sprayer condition")
    schema:register(XMLValueType.FLOAT, base .. "#wear", "Sprayer wear")
    schema:register(XMLValueType.FLOAT, base .. "#calibration", "Sprayer calibration")
    schema:register(XMLValueType.FLOAT, base .. "#outside", "Spray residue on the machine itself")
    schema:register(XMLValueType.INT, base .. ".replacedNozzle(?)#place", "Place on the boom")
    schema:register(XMLValueType.FLOAT, base .. ".replacedNozzle(?)#blockage", "Blockage of the boom at the replacement")
    schema:register(XMLValueType.INT, base .. ".nozzleGroup(?)#index", "Nozzle group index")
    schema:register(XMLValueType.FLOAT, base .. ".nozzleGroup(?)#blockage", "Nozzle group blockage")
    schema:register(XMLValueType.STRING, base .. ".residue(?)#compartment", "Residue compartment")
    schema:register(XMLValueType.STRING, base .. ".residue(?)#productClass", "Residue product class")
    schema:register(XMLValueType.FLOAT, base .. ".residue(?)#amount", "Residue amount")
    schema:register(XMLValueType.STRING, base .. ".activeAction#name", "Active cleaning action")
    schema:register(XMLValueType.INT, base .. ".activeAction#remainingMs", "Active cleaning action remaining time")
    schema:register(XMLValueType.INT, base .. ".activeAction#durationMs", "Active cleaning action duration")
    schema:register(XMLValueType.INT, base .. ".activeAction#farmId", "Active cleaning action farm")
    Vehicle.xmlSchemaSavegame:setXMLSpecializationType()
end

function Spec.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "requestAgriSystemsCleaningAction", Spec.requestAgriSystemsCleaningAction)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsCleaningObstacle", Spec.getAgriSystemsCleaningObstacle)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsPumpObstacle", Spec.getAgriSystemsPumpObstacle)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsFlushObstacle", Spec.getAgriSystemsFlushObstacle)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsNozzleObstacle", Spec.getAgriSystemsNozzleObstacle)
    SpecializationUtil.registerFunction(vehicleType, "setAgriSystemsDebugValue", Spec.setAgriSystemsDebugValue)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsProductClass", Spec.getAgriSystemsProductClass)
end

-- A function the vehicle type does not have, for example of Wearable or Washable, is skipped.
function Spec.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "repairVehicle", Spec.repairVehicle)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAreEffectsVisible", Spec.getAreEffectsVisible)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", Spec.showInfo)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processSprayerArea", AgriSystemsBoom.processArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "cleanVehicle", Spec.cleanVehicle)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getDoConsumePtoPower", Spec.getDoConsumePtoPower)
    for _, name in ipairs({"getCanBeTurnedOn", "getTurnedOnNotAllowedWarning", "getIsFoldAllowed", "getCanImplementBeUsedForAI"}) do
        SpecializationUtil.registerOverwrittenFunction(vehicleType, name, Spec[name])
    end
end

-- A native workshop repair also restores condition, wear and calibration.
-- Nozzles and residues still need cleaning.
function Spec:repairVehicle(superFunc, ...)
    local result = superFunc(self, ...)
    local spec = self[SPEC_TABLE_NAME]
    if self.isServer and spec ~= nil then
        spec.condition = AgriSystemsSprayHygiene.SprayerCondition.service(spec.condition, 100, 100)
        markStateDirty(self, spec)
    end
    return result
end

-- The high-pressure washer calls this on the server many times per second.
function Spec:cleanVehicle(superFunc, amount, ...)
    superFunc(self, amount, ...)
    local spec = self[SPEC_TABLE_NAME]
    if self.isServer and spec ~= nil and spec.condition.outside > 0 then
        spec.condition = AgriSystemsSprayHygiene.SprayerCondition.washOutside(spec.condition, amount)
        markStateDirty(self, spec)
    end
end

function Spec:onDelete()
    local spec = self[SPEC_TABLE_NAME]
    if spec ~= nil then AgriSystemsBoom.deleteNodes(spec) end
end

function Spec.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onEndWorkAreaProcessing", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdateTick", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", Spec)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", Spec)
end

function Spec:onLoad(savegame)
    local spec = {}
    self[SPEC_TABLE_NAME] = spec
    spec.condition = AgriSystemsSprayHygiene.SprayerCondition.createState()
    spec.cleaning = AgriSystemsSprayHygiene.SprayerCleaning.createState()
    spec.lastWorkUpdateMs = 0
    spec.lastCleaningReplicationMs = 0
    spec.isFlushing = false
    spec.failedNozzles = {}
    spec.actionEvents = {}
    spec.dirtyFlag = type(self.getNextDirtyFlag) == "function" and self:getNextDirtyFlag() or nil

    if AgriSystemsSprayHygiene.DEBUG then
        Logging.info(string.format(
            "[AgriSystems Spray & Hygiene][DIAG] specialization onLoad: vehicle=%s typeName=%s specKey=%s nativeSprayerSpec=%s",
            tostring(self.getName ~= nil and self:getName() or self.configFileName or "unknown"),
            tostring(self.typeName or "unknown"),
            SPEC_TABLE_NAME,
            tostring(self.spec_sprayer ~= nil)
        ))
    end

    if not self.isServer or savegame == nil then
        return
    end

    local xmlFile = savegame.xmlFile
    local base = savegame.key .. "." .. ROOT_KEY
    if not xmlFile:hasProperty(base) then
        return
    end

    local schemaVersion = xmlFile:getValue(base .. "#schemaVersion", 1)
    if schemaVersion ~= 1 then
        Logging.xmlWarning(xmlFile, "Unsupported AgriSystems sprayer state schema %s; defaults used", tostring(schemaVersion))
        return
    end

    local condition = {
        condition = xmlFile:getValue(base .. "#condition", 100),
        wear = xmlFile:getValue(base .. "#wear", 0),
        calibration = xmlFile:getValue(base .. "#calibration", 100),
        outside = xmlFile:getValue(base .. "#outside", 0),
        nozzleBlockage = {},
        replacedNozzles = {}
    }
    for _, key in xmlFile:iterator(base .. ".replacedNozzle") do
        condition.replacedNozzles[xmlFile:getValue(key .. "#place", 0)] = xmlFile:getValue(key .. "#blockage", 0)
    end

    for _, key in xmlFile:iterator(base .. ".nozzleGroup") do
        local index = xmlFile:getValue(key .. "#index")
        local blockage = xmlFile:getValue(key .. "#blockage")
        if index ~= nil and index >= 1 and index <= MAX_NOZZLE_GROUPS and blockage ~= nil then
            condition.nozzleBlockage[tostring(math.floor(index))] = blockage
        end
    end
    spec.condition = AgriSystemsSprayHygiene.SprayerCondition.validateState(condition)

    local residueState = {residues = {tank = {}, lines = {}, filters = {}}}
    local entryCount = 0
    for _, key in xmlFile:iterator(base .. ".residue") do
        entryCount = entryCount + 1
        if entryCount > MAX_RESIDUE_ENTRIES then
            break
        end
        local compartment = xmlFile:getValue(key .. "#compartment")
        local productClass = xmlFile:getValue(key .. "#productClass")
        local amount = xmlFile:getValue(key .. "#amount")
        if residueState.residues[compartment] ~= nil
            and type(productClass) == "string" and productClass ~= "" and amount ~= nil then
            residueState.residues[compartment][productClass] = safeNumber(amount, 0, 1, 0)
        end
    end
    if xmlFile:hasProperty(base .. ".activeAction") then
        residueState.activeAction = {
            name = xmlFile:getValue(base .. ".activeAction#name", ""),
            remainingMs = xmlFile:getValue(base .. ".activeAction#remainingMs", 0),
            durationMs = xmlFile:getValue(base .. ".activeAction#durationMs", 1),
            farmId = xmlFile:getValue(base .. ".activeAction#farmId", 0)
        }
    end
    spec.cleaning = AgriSystemsSprayHygiene.SprayerCleaning.validateState(residueState)
end

local function isWorking(vehicle)
    local parameters = vehicle.spec_sprayer ~= nil and vehicle.spec_sprayer.workAreaParameters or nil
    return parameters ~= nil and parameters.isActive == true
        or vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn()
        or vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive()
end

local function isCleaning(vehicle)
    local spec = vehicle[SPEC_TABLE_NAME]
    return spec ~= nil and spec.cleaning.activeAction ~= nil
end

-- Rinsing and flushing pump water through the whole sprayer.
local FLUSH_ACTIONS = {rinseTank = true, flushLines = true}

local function getFlushAction(vehicle)
    local spec = vehicle[SPEC_TABLE_NAME]
    local active = spec ~= nil and spec.cleaning.activeAction or nil
    return active ~= nil and FLUSH_ACTIONS[active.name] and active or nil
end

local function isFolded(vehicle)
    return vehicle.getIsUnfolded ~= nil and not vehicle:getIsUnfolded()
end

-- A sprayer behind or on a tractor has no pump of its own, the PTO drives it.
local function needsTractorPump(vehicle)
    local consumer = vehicle.spec_powerConsumer
    return vehicle.spec_motorized == nil and consumer ~= nil and (consumer.ptoRpm or 0) > 0
end

-- Text key that tells why no water can be pumped right now, nil when it can.
function Spec:getAgriSystemsPumpObstacle()
    if isFolded(self) then return "ags_clean_unfold" end
    if needsTractorPump(self) then
        local root = self.rootVehicle
        if root == nil or root == self or root.getIsMotorStarted == nil or not root:getIsMotorStarted() then
            return "ags_clean_start_engine"
        end
    end
    return nil
end

-- The same before a step starts: the tank also has to be nearly empty.
function Spec:getAgriSystemsFlushObstacle()
    if self.getFillUnitFillLevelPercentage ~= nil
        and self:getFillUnitFillLevelPercentage(self:getSprayerFillUnitIndex()) > AgriSystemsSprayHygiene.TUNING.flushMaxFill then
        return "ags_clean_tank_full"
    end
    return self:getAgriSystemsPumpObstacle()
end

local function isPumping(vehicle)
    return getFlushAction(vehicle) ~= nil and vehicle:getAgriSystemsPumpObstacle() == nil
end

-- The tractor raises its engine speed for the PTO while the pump runs.
function Spec:getDoConsumePtoPower(superFunc)
    return superFunc(self) or (needsTractorPump(self) and isPumping(self))
end

-- While a cleaning step runs, the machine cannot be turned on, folded or handed to a helper.
function Spec:getCanBeTurnedOn(superFunc)
    return not isCleaning(self) and superFunc(self)
end

function Spec:getTurnedOnNotAllowedWarning(superFunc)
    if isCleaning(self) then return g_i18n:getText("ags_clean_wait", MOD_NAME) end
    return superFunc(self)
end

function Spec:getIsFoldAllowed(superFunc, direction, onAiTurnOn)
    -- A flush that waits for the boom, for example after loading a savegame, must stay solvable.
    if isCleaning(self) and not (getFlushAction(self) ~= nil and isFolded(self)) then
        return false, g_i18n:getText("ags_clean_wait", MOD_NAME)
    end
    return superFunc(self, direction, onAiTurnOn)
end

function Spec:getCanImplementBeUsedForAI(superFunc)
    return not isCleaning(self) and superFunc(self)
end

local function getRequestFarmId(vehicle, connection)
    local ownerFarmId = type(vehicle.getOwnerFarmId) == "function" and vehicle:getOwnerFarmId() or 0
    local mission = g_currentMission
    if connection == nil then
        return mission ~= nil and mission:getFarmId() == ownerFarmId and ownerFarmId or nil
    end
    local users = mission ~= nil and mission.userManager or nil
    local user = users ~= nil and users:getUserByConnection(connection) or nil
    -- The farm membership lives on the farm, not on the user object.
    local farm = user ~= nil and g_farmManager ~= nil and g_farmManager:getFarmByUserId(user:getId()) or nil
    if farm == nil or farm.farmId ~= ownerFarmId then
        return nil
    end
    return ownerFarmId
end

local function payCost(farmId, cost)
    local mission = g_currentMission
    if mission == nil or mission:getMoney(farmId) < cost then return false end
    if cost > 0 then
        g_farmManager:updateFarmStats(farmId, "expenses", cost)
        mission:addMoney(-cost, farmId, MoneyType.VEHICLE_RUNNING_COSTS, true)
    end
    return true
end

local function hasNozzleSymptom(spec, place)
    return AgriSystemsSprayHygiene.NozzleModel.hasSymptom(place,
        AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(spec.condition) or 0, spec.condition.replacedNozzles)
end

-- Text key that tells the player why a nozzle cannot be replaced now, nil when it can.
function Spec:getAgriSystemsNozzleObstacle(place)
    local config, spec = AgriSystemsSprayHygiene.CONFIG, self[SPEC_TABLE_NAME]
    if isWorking(self) then
        return "ags_clean_turn_off"
    elseif isCleaning(self) then
        return "ags_clean_running"
    elseif not hasNozzleSymptom(spec, place) then
        return "ags_clean_not_needed"
    elseif g_currentMission:getMoney(self:getOwnerFarmId()) < config.engineering.nozzleCost then
        return "ags_clean_no_money"
    end
    return nil
end

local function replaceNozzle(vehicle, spec, place, farmId, config)
    local first, last = AgriSystemsBoom.getPlaces(vehicle)
    if place == nil or place < first or place > last or vehicle:getAgriSystemsNozzleObstacle(place) ~= nil
        or not payCost(farmId, config.engineering.nozzleCost) then
        return false
    end
    spec.condition = AgriSystemsSprayHygiene.SprayerCondition.replaceNozzle(spec.condition, place)
    markStateDirty(vehicle, spec)
    vehicle:raiseActive()
    return true
end

-- Called only by the network event. The server recomputes the plan and cost;
-- neither a client-provided duration nor residue value can affect the result.
-- shortcut: the distance to the player is not checked, add it if strangers cheat in multiplayer.
function Spec:requestAgriSystemsCleaningAction(actionName, connection, place)
    if not self.isServer then return false end
    local config = AgriSystemsSprayHygiene ~= nil and AgriSystemsSprayHygiene.CONFIG or nil
    local spec = self[SPEC_TABLE_NAME]
    if config == nil or config.enabled == false or config.modules == nil
        or config.modules.sprayerCleaning ~= true or spec == nil then
        return false
    end
    if isWorking(self) then return false end
    local farmId = getRequestFarmId(self, connection)
    if farmId == nil then return false end
    if actionName == "replaceNozzle" then return replaceNozzle(self, spec, place, farmId, config) end
    if FLUSH_ACTIONS[actionName] and self:getAgriSystemsFlushObstacle() ~= nil then return false end
    local updated, action = AgriSystemsSprayHygiene.SprayerCleaning.startAction(
        spec.cleaning, actionName, config, farmId,
        AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(spec.condition)
    )
    if action == nil then return false end
    if not payCost(farmId, AgriSystemsSprayHygiene.SprayerCleaning.getActionCost(action)) then return false end
    spec.cleaning = updated
    markStateDirty(self, spec)
    self:raiseActive()
    return true
end

function Spec:onUpdateTick(dt)
    if not self.isServer then return end
    local config = AgriSystemsSprayHygiene ~= nil and AgriSystemsSprayHygiene.CONFIG or nil
    local spec = self[SPEC_TABLE_NAME]
    if config == nil or spec == nil or spec.cleaning == nil or spec.cleaning.activeAction == nil then return end
    -- Parked vehicles go to sleep and would stop receiving ticks mid-cleaning.
    self:raiseActive()
    -- Cleaning waits while the machine works anyway, for example a tool without a switch.
    if self.spec_sprayer.workAreaParameters.isActive == true then return end
    -- Flushing waits for the running engine and the unfolded boom.
    if getFlushAction(self) ~= nil and self:getAgriSystemsPumpObstacle() ~= nil then return end
    local updated, finished = AgriSystemsSprayHygiene.SprayerCleaning.advanceAction(spec.cleaning, dt, config)
    if finished ~= nil and finished.name == "cleanFilters" then
        spec.condition = AgriSystemsSprayHygiene.SprayerCondition.cleanNozzles(spec.condition, finished.effectiveness)
    end
    spec.cleaning = updated
    spec.lastCleaningReplicationMs = spec.lastCleaningReplicationMs + safeNumber(dt, 0, 60000, 0)
    if spec.lastCleaningReplicationMs >= 500 or updated.activeAction == nil then
        spec.lastCleaningReplicationMs = 0
        markStateDirty(self, spec)
    end
end

local function getProductClass(fillType)
    if fillType == nil or fillType == FillType.UNKNOWN or fillType == FillType.WATER then
        return nil
    end
    return g_fillTypeManager:getFillTypeNameByIndex(fillType)
end

-- Product currently in the tank, nil when empty. Used by the menu.
function Spec:getAgriSystemsProductClass()
    local fillType = self:getFillUnitFillType(self:getSprayerFillUnitIndex())
    return getProductClass(fillType)
end

local function getBlockage(spec)
    local config = AgriSystemsSprayHygiene.CONFIG
    if config == nil or config.enabled == false then return 0 end
    return AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(spec.condition) or 0
end

local isLiquid = AgriSystemsBoom.isLiquid

local function isShape(node)
    return getHasClassId(node, ClassIds.SHAPE)
end

-- Smallest parts of the spray that can be switched one by one. An effect made of several
-- meshes counts once per mesh, otherwise the effect itself is the smallest part.
local function getNozzles(vehicle)
    local nozzles, switchedOff = {}, {}
    -- Sections folded away by the player stay off, a sputtering nozzle must not restart them.
    local workWidth = vehicle.spec_variableWorkWidth
    for _, section in ipairs(workWidth ~= nil and workWidth.sections or {}) do
        for _, effect in ipairs(not section.isActive and section.effects or {}) do switchedOff[effect] = true end
    end
    local function addEffects(effects)
        for _, effect in ipairs(effects or {}) do
            -- Children of a mesh are its detail levels, only a plain group holds separate nozzles.
            local isGroup = effect.node ~= nil and not isShape(effect.node)
            local numChildren = isGroup and getNumOfChildren(effect.node) or 0
            if numChildren > 1 and isShape(getChildAt(effect.node, 0)) then
                for i = 0, numChildren - 1 do
                    table.insert(nozzles, {key = getChildAt(effect.node, i), node = getChildAt(effect.node, i)})
                end
            else
                table.insert(nozzles, {key = effect, effect = effect, isSwitchedOff = switchedOff[effect]})
            end
        end
    end
    -- Precision Farming replaces the native effects with one mesh per nozzle.
    local precision = vehicle["spec_FS25_precisionFarming.extendedSprayerEffects"]
    if precision ~= nil and precision.hasCustomEffects then
        for _, data in ipairs(precision.sprayerEffects) do
            table.insert(nozzles, {key = data.effectNode, node = data.effectNode})
        end
        return nozzles, vehicle:getIsTurnedOn()
    end
    local sprayType = vehicle:getActiveSprayType()
    addEffects(vehicle.spec_sprayer.effects)
    addEffects(sprayType ~= nil and sprayType.effects or nil)
    -- Precision Farming starts the native effects itself and keeps its own state for that.
    local extended = vehicle[PRECISION_SPRAYER]
    return nozzles, vehicle.spec_sprayer.lastEffectsState == true or vehicle[SPEC_TABLE_NAME].isFlushing
        or (extended ~= nil and extended.lastSprayerEffectState == true)
end

local function setNozzleSpraying(nozzle, isSpraying)
    if nozzle.node ~= nil then
        setVisibility(nozzle.node, isSpraying)
    elseif isSpraying then
        g_effectManager:startEffect(nozzle.effect)
    else
        g_effectManager:stopEffect(nozzle.effect)
    end
end

-- Gives every visible part of the spray its places on the boom, so it stops where a strip stays untreated.
local function assignPlaces(vehicle, nozzles)
    local left, right = AgriSystemsBoom.getEnds(vehicle)
    if left == nil then left, right = 0, #nozzles end
    local width, lowest, highest = (right - left) / math.max(1, #nozzles), math.huge, -math.huge
    for _, nozzle in ipairs(nozzles) do
        local node = nozzle.node or nozzle.effect.node
        nozzle.x = node ~= nil and localToLocal(node, vehicle.rootNode, 0, 0, 0) or 0
        lowest, highest = math.min(lowest, nozzle.x), math.max(highest, nozzle.x)
    end
    -- Some models keep all meshes at one point. Then only the order says where they are.
    local isSpread = highest - lowest > (right - left) * 0.4
    for index, nozzle in ipairs(nozzles) do
        local x = isSpread and nozzle.x or left + (index - 0.5) * width
        nozzle.first, nozzle.last = AgriSystemsSprayHygiene.NozzleModel.getPlaces(x - width / 2, x + width / 2)
    end
end

-- The visible side. What reaches the ground is decided in AgriSystemsBoom.
local function updateNozzles(vehicle, spec)
    local blockage = isLiquid(vehicle:getFillUnitLastValidFillType(vehicle:getSprayerFillUnitIndex())) and getBlockage(spec) or 0
    if blockage <= AgriSystemsSprayHygiene.NozzleModel.getFirstSymptom() and next(spec.failedNozzles) == nil then return end
    local nozzles, isSpraying = getNozzles(vehicle)
    if not isSpraying then return end
    assignPlaces(vehicle, nozzles)
    if not spec.nozzlesLogged then
        spec.nozzlesLogged = true
        if AgriSystemsSprayHygiene.DEBUG then
            Logging.info("[AgriSystems Spray & Hygiene][DIAG] %s: %d separately controlled nozzles", vehicle:getName(), #nozzles)
        end
    end
    for _, nozzle in ipairs(nozzles) do
        local works = AgriSystemsSprayHygiene.NozzleModel.isSpraying(
            nozzle.first, nozzle.last, blockage, spec.condition.replacedNozzles, g_time, #nozzles > 1)
        local hasFailed = spec.failedNozzles[nozzle.key] == true
        -- The game restarts all effects at once, for example after a change of the working width.
        local isRestarted = hasFailed and nozzle.effect ~= nil and nozzle.effect:isRunning()
        if not nozzle.isSwitchedOff and (works == hasFailed or (not works and isRestarted)) then
            spec.failedNozzles[nozzle.key] = not works or nil
            setNozzleSpraying(nozzle, works)
        end
    end
end

-- Water leaves the nozzles while the pump runs, so show the liquid spray.
local function getIsFlushing(vehicle)
    if not isPumping(vehicle) then return false end
    local unit = vehicle:getSprayerFillUnitIndex()
    local fillType = vehicle:getFillUnitLastValidFillType(unit)
    if fillType ~= nil and fillType ~= FillType.UNKNOWN then return isLiquid(fillType) end
    -- A sprayer that was never filled.
    return vehicle.getFillUnitSupportsFillType ~= nil and (vehicle:getFillUnitSupportsFillType(unit, FillType.HERBICIDE)
        or vehicle:getFillUnitSupportsFillType(unit, FillType.LIQUIDFERTILIZER))
end

-- With Precision Farming updateSprayerEffects is empty, so start and stop the effects here.
local function setFlushingEffects(vehicle, isFlushing)
    local extended = vehicle[PRECISION_SPRAYER]
    if extended == nil or extended.lastSprayerEffectState == true then return end
    local sprayType = vehicle:getActiveSprayType()
    for _, effects in ipairs({vehicle.spec_sprayer.effects, sprayType ~= nil and sprayType.effects or nil}) do
        if isFlushing then
            local unit = vehicle:getSprayerFillUnitIndex()
            local fillType = vehicle:getFillUnitLastValidFillType(unit)
            if fillType == nil or fillType == FillType.UNKNOWN then fillType = vehicle:getFillUnitFirstSupportedFillType(unit) end
            g_effectManager:setEffectTypeInfo(effects, fillType)
            g_effectManager:startEffects(effects)
        else
            g_effectManager:stopEffects(effects)
        end
    end
end

function Spec:getAreEffectsVisible(superFunc)
    local spec = self[SPEC_TABLE_NAME]
    return superFunc(self) or (spec ~= nil and spec.isFlushing == true)
end

local function notifyFinishedCleaning(vehicle, actionName)
    if vehicle:getOwnerFarmId() ~= g_currentMission:getFarmId() then return end
    g_currentMission:addIngameNotification(FSBaseMission.INGAME_NOTIFICATION_OK,
        string.format(g_i18n:getText("ags_cleaning_finished", MOD_NAME), vehicle:getName(),
            g_i18n:getText(TEXT_BY_ACTION[actionName], MOD_NAME)))
end

function Spec:onUpdate(dt)
    if not self.isClient then return end
    local spec = self[SPEC_TABLE_NAME]
    local active = spec.cleaning.activeAction
    if spec.lastActionName ~= nil and active == nil then
        notifyFinishedCleaning(self, spec.lastActionName)
    end
    spec.lastActionName = active ~= nil and active.name or nil
    local isFlushing = getIsFlushing(self)
    if isFlushing ~= spec.isFlushing then
        spec.isFlushing = isFlushing
        self:updateSprayerEffects()
        setFlushingEffects(self, isFlushing)
    end
    spec.nozzleTimerMs = (spec.nozzleTimerMs or 0) - dt
    if spec.nozzleTimerMs <= 0 then
        spec.nozzleTimerMs = 100
        updateNozzles(self, spec)
    end
end

-- Info box for a player on foot next to the machine.
function Spec:showInfo(superFunc, box)
    superFunc(self, box)
    local config, spec = AgriSystemsSprayHygiene.CONFIG, self[SPEC_TABLE_NAME]
    if config == nil or config.enabled == false then return end
    local blockage, residue = getBlockage(spec), 0
    for _, compartment in ipairs({"tank", "lines", "filters"}) do
        residue = math.max(residue, AgriSystemsSprayHygiene.SprayerCleaning.getCompartmentResidue(spec.cleaning, compartment))
    end
    local function addPercent(key, value, isBad)
        box:addLine(g_i18n:getText(key, MOD_NAME), string.format("%d %%", math.min(100, value)), isBad)
    end
    addPercent("ags_menu_condition", spec.condition.condition, spec.condition.condition < 33)
    addPercent("ags_menu_blockage", blockage, blockage >= 33)
    addPercent("ags_menu_residues", residue * 100, residue >= 0.66)
    addPercent("ags_menu_outside", spec.condition.outside, spec.condition.outside >= 50)
end

function Spec:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    if not self.isClient then return end
    local spec = self[SPEC_TABLE_NAME]
    self:clearActionEventsTable(spec.actionEvents)
    if not isActiveForInputIgnoreSelection then return end
    for name, callback in pairs({AGS_CLEAN_SPRAYER = Spec.actionEventClean, AGS_TOGGLE_HUD = Spec.actionEventToggleHud}) do
        local _, eventId = self:addActionEvent(spec.actionEvents, InputAction[name], self, callback, false, true, false, true, nil)
        if eventId ~= nil then g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_NORMAL) end
    end
end

-- Every attached sprayer registers the keys, but only the one on the display may react.
local function isCurrentSprayer(vehicle)
    return AgriSystemsSprayHygieneMenuPage.getCurrentSprayer() == vehicle
end

function Spec:actionEventToggleHud()
    if not isCurrentSprayer(self) then return end
    local config = AgriSystemsSprayHygiene.CONFIG
    if config ~= nil then config.showHud = not config.showHud end
end

-- Test help for the host: sets one value directly. Clients have no way to call this.
function Spec:setAgriSystemsDebugValue(name, percent)
    local spec = self[SPEC_TABLE_NAME]
    if not self.isServer or spec == nil then return end
    percent = safeNumber(percent, 0, 100, 0)
    local Condition, Cleaning = AgriSystemsSprayHygiene.SprayerCondition, AgriSystemsSprayHygiene.SprayerCleaning
    if name == "blockage" then
        spec.condition = Condition.setNozzleBlockage(spec.condition, NOZZLE_GROUP, percent)
    elseif name == "condition" or name == "calibration" or name == "outside" then
        local condition = Condition.validateState(spec.condition)
        condition[name] = percent
        condition.wear = 100 - condition.condition
        spec.condition = condition
    elseif name == "damage" then
        if self.setDamageAmount ~= nil then self:setDamageAmount(percent / 100, true) end
    elseif name == "foreign" then
        local product = self:getAgriSystemsProductClass() or "HERBICIDE"
        spec.cleaning = Cleaning.removeForeignResidue(spec.cleaning, product)
        spec.cleaning = Cleaning.addResidue(spec.cleaning, "tank",
            product == "HERBICIDE" and "LIQUIDFERTILIZER" or "HERBICIDE", percent / 100)
    elseif spec.cleaning.residues[name] ~= nil then
        spec.cleaning = Cleaning.cleanCompartment(spec.cleaning, name, 1)
        spec.cleaning = Cleaning.addResidue(spec.cleaning, name, self:getAgriSystemsProductClass() or "HERBICIDE", percent / 100)
    end
    markStateDirty(self, spec)
end

-- Text key that tells the player why a cleaning step cannot start now, nil when it can.
function Spec:getAgriSystemsCleaningObstacle(actionName)
    local config, spec = AgriSystemsSprayHygiene.CONFIG, self[SPEC_TABLE_NAME]
    local Cleaning = AgriSystemsSprayHygiene.SprayerCleaning
    if config == nil or config.enabled == false then
        return "ags_clean_disabled"
    elseif spec.cleaning.activeAction ~= nil then
        return "ags_clean_running"
    elseif isWorking(self) then
        return "ags_clean_turn_off"
    elseif not Cleaning.canStartAction(spec.cleaning, actionName, getBlockage(spec)) then
        return "ags_clean_not_needed"
    elseif FLUSH_ACTIONS[actionName] and self:getAgriSystemsFlushObstacle() ~= nil then
        return self:getAgriSystemsFlushObstacle()
    elseif g_currentMission:getMoney(self:getOwnerFarmId()) < Cleaning.getActionCost(Cleaning.getActionDefinition(actionName, config)) then
        return "ags_clean_no_money"
    end
    return nil
end

-- Only asks for the most useful step, the server decides.
function Spec:actionEventClean()
    local config, spec = AgriSystemsSprayHygiene.CONFIG, self[SPEC_TABLE_NAME]
    if config == nil or config.enabled == false or not isCurrentSprayer(self) then return end
    local actionName = AgriSystemsSprayHygiene.SprayerCleaning.getRecommendedAction(spec.cleaning, getBlockage(spec))
    local text = self:getAgriSystemsCleaningObstacle(actionName)
    if text ~= nil then
        g_currentMission:showBlinkingWarning(g_i18n:getText(text, MOD_NAME), 2000)
    else
        AgriSystemsCleaningActionEvent.sendEvent(self, actionName)
    end
end

-- Observe the native callback only. Do not modify workAreaParameters or fill usage.
function Spec:onEndWorkAreaProcessing(dt, hasProcessed)
    if not self.isServer then return end
    local config = AgriSystemsSprayHygiene ~= nil and AgriSystemsSprayHygiene.CONFIG or nil
    local spec = self[SPEC_TABLE_NAME]
    local spraySpec = self.spec_sprayer
    if config == nil or config.enabled == false or spec == nil
        or spraySpec == nil or spraySpec.workAreaParameters == nil
        or spraySpec.workAreaParameters.isActive ~= true or hasProcessed ~= true then
        return
    end

    spec.lastWorkUpdateMs = spec.lastWorkUpdateMs + safeNumber(dt, 0, 60000, 0)
    if spec.lastWorkUpdateMs < 1000 then return end
    local updateMs = spec.lastWorkUpdateMs
    spec.lastWorkUpdateMs = 0

    local Condition = AgriSystemsSprayHygiene.SprayerCondition
    local Cleaning = AgriSystemsSprayHygiene.SprayerCleaning
    if config.wearEnabled ~= false then
        local rate = safeNumber(config.engineering.wearPerHour, 0, 10, 0.75)
            * safeNumber(config.wearRateMultiplier, 0, 3, 1)
        spec.condition = Condition.applyOperatingTime(
            spec.condition, updateMs, rate, config.calibrationEnabled ~= false and AgriSystemsSprayHygiene.TUNING.calibrationLossFactor or 0
        )
    end

    local productClass = getProductClass(spraySpec.workAreaParameters.sprayFillType)
    local damagePerHour = 0
    if isLiquid(spraySpec.workAreaParameters.sprayFillType) then
        local _, _, drift = AgriSystemsBoom.getDrift()
        spec.condition = Condition.addOutside(spec.condition, updateMs, config.engineering.outsidePerHour, drift)
        AgriSystemsBoom.chargeDrift(self, updateMs)
        -- Spray residue eats into paint and seals until somebody washes the machine.
        if spec.condition.outside >= AgriSystemsSprayHygiene.TUNING.outsideDamageFrom then
            damagePerHour = config.engineering.outsideDamagePerHour * spec.condition.outside / 100
        end
    end
    if config.modules.sprayerCleaning and productClass ~= nil then
        spec.cleaning = Cleaning.applySpraying(spec.cleaning, productClass, updateMs, config.residue)
        if config.wearEnabled ~= false and isLiquid(spraySpec.workAreaParameters.sprayFillType) then
            spec.condition = Condition.applyBlockage(
                spec.condition, NOZZLE_GROUP, updateMs,
                config.engineering.blockagePerHour * safeNumber(config.wearRateMultiplier, 0, 3, 1),
                Cleaning.getCompartmentResidue(spec.cleaning, "filters")
            )
        end
    end

    -- The pump works against blocked nozzles: neglect ends up on the native repair bill.
    local blockage = Condition.getAverageBlockage(spec.condition) or 0
    if blockage >= AgriSystemsSprayHygiene.TUNING.blockageDamageFrom and isLiquid(spraySpec.workAreaParameters.sprayFillType) then
        damagePerHour = damagePerHour + config.engineering.damagePerHour * blockage / 100
    end
    if config.wearEnabled ~= false and damagePerHour > 0 and self.addDamageAmount ~= nil
        and (self.getUsageCausesDamage == nil or self:getUsageCausesDamage()) then
        self:addDamageAmount(damagePerHour * updateMs / 3600000)
    end
    markStateDirty(self, spec)
end

-- Initial server-to-client snapshot for newly connected clients.
function Spec:onWriteStream(streamId, connection)
    if not self.isServer then
        return
    end

    local spec = self[SPEC_TABLE_NAME]
    if spec ~= nil then
        writeState(streamId, spec)
    end
end

function Spec:onReadStream(streamId, connection)
    if self.isServer then
        return
    end

    local spec = self[SPEC_TABLE_NAME]
    if spec ~= nil then
        readState(streamId, spec)
    end
end

-- Incremental server-to-client synchronization. The vehicle dirty mask controls
-- when the bounded state snapshot is sent; no state is sent every frame.
function Spec:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection == nil or type(connection.getIsServer) ~= "function"
        or connection:getIsServer() then
        return
    end

    local spec = self[SPEC_TABLE_NAME]
    local hasDirtyState = spec ~= nil and spec.dirtyFlag ~= nil
        and bit32.band(dirtyMask, spec.dirtyFlag) ~= 0
    if streamWriteBool(streamId, hasDirtyState) and spec ~= nil then
        writeState(streamId, spec)
    end
end

function Spec:onReadUpdateStream(streamId, timestamp, connection)
    if connection == nil or type(connection.getIsServer) ~= "function"
        or not connection:getIsServer() then
        return
    end

    local hasUpdate = streamReadBool(streamId)
    local spec = self[SPEC_TABLE_NAME]
    if hasUpdate and spec ~= nil then
        readState(streamId, spec)
        self:raiseActive() -- a parked vehicle must still start and stop its flushing effect
    end
end

function Spec:saveToXMLFile(xmlFile, key, usedModNames)
    if not self.isServer then
        return
    end

    local spec = self[SPEC_TABLE_NAME]
    if spec == nil then
        return
    end

    local base = key
    xmlFile:setValue(base .. "#schemaVersion", 1)
    xmlFile:setValue(base .. "#condition", spec.condition.condition)
    xmlFile:setValue(base .. "#wear", spec.condition.wear)
    xmlFile:setValue(base .. "#calibration", spec.condition.calibration)
    xmlFile:setValue(base .. "#outside", spec.condition.outside)
    for number, place in ipairs(getReplacedPlaces(spec)) do
        local nozzleKey = string.format("%s.replacedNozzle(%d)", base, number - 1)
        xmlFile:setValue(nozzleKey .. "#place", place)
        xmlFile:setValue(nozzleKey .. "#blockage", spec.condition.replacedNozzles[place])
    end

    local index = 0
    for groupId, blockage in pairs(spec.condition.nozzleBlockage) do
        local groupIndex = tonumber(groupId)
        if groupIndex ~= nil and groupIndex >= 1 and groupIndex <= MAX_NOZZLE_GROUPS then
            local groupKey = string.format("%s.nozzleGroup(%d)", base, index)
            xmlFile:setValue(groupKey .. "#index", math.floor(groupIndex))
            xmlFile:setValue(groupKey .. "#blockage", blockage)
            index = index + 1
        end
    end

    index = 0
    for compartment, residues in pairs(spec.cleaning.residues) do
        for productClass, amount in pairs(residues) do
            if index >= MAX_RESIDUE_ENTRIES then
                break
            end
            local residueKey = string.format("%s.residue(%d)", base, index)
            xmlFile:setValue(residueKey .. "#compartment", compartment)
            xmlFile:setValue(residueKey .. "#productClass", productClass)
            xmlFile:setValue(residueKey .. "#amount", amount)
            index = index + 1
        end
    end
    local active = spec.cleaning.activeAction
    if active ~= nil then
        local actionKey = base .. ".activeAction"
        xmlFile:setValue(actionKey .. "#name", active.name)
        xmlFile:setValue(actionKey .. "#remainingMs", math.floor(active.remainingMs))
        xmlFile:setValue(actionKey .. "#durationMs", active.durationMs)
        xmlFile:setValue(actionKey .. "#farmId", active.farmId)
    end
end
