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
local NOZZLE_GROUP = 1 -- the whole boom is modeled as one group

local function safeNumber(value, minimum, maximum, fallback)
    if type(value) ~= "number" or value ~= value
        or value == math.huge or value == -math.huge then
        return fallback
    end
    return math.max(minimum, math.min(maximum, value))
end

local function writeState(streamId, spec)
    streamWriteFloat32(streamId, spec.condition.condition)
    streamWriteFloat32(streamId, spec.condition.wear)
    streamWriteFloat32(streamId, spec.condition.calibration)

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
        nozzleBlockage = {}
    }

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
    SpecializationUtil.registerFunction(vehicleType, "setAgriSystemsDebugValue", Spec.setAgriSystemsDebugValue)
    SpecializationUtil.registerFunction(vehicleType, "getAgriSystemsProductClass", Spec.getAgriSystemsProductClass)
end

-- No effect on vehicle types without the native Wearable specialization.
function Spec.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "repairVehicle", Spec.repairVehicle)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAreEffectsVisible", Spec.getAreEffectsVisible)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateSprayerEffects", Spec.updateSprayerEffects)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", Spec.showInfo)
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

function Spec.registerEventListeners(vehicleType)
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

    Logging.info(string.format(
        "[AgriSystems Spray & Hygiene][DIAG] specialization onLoad: vehicle=%s typeName=%s specKey=%s nativeSprayerSpec=%s",
        tostring(self.getName ~= nil and self:getName() or self.configFileName or "unknown"),
        tostring(self.typeName or "unknown"),
        SPEC_TABLE_NAME,
        tostring(self.spec_sprayer ~= nil)
    ))

    if not self.isServer or savegame == nil or savegame.resetVehicles then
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
        nozzleBlockage = {}
    }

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

local function getRequestFarmId(vehicle, connection)
    local ownerFarmId = type(vehicle.getOwnerFarmId) == "function" and vehicle:getOwnerFarmId() or 0
    if connection == nil then
        return ownerFarmId
    end
    local mission = g_currentMission
    local users = mission ~= nil and mission.userManager or nil
    local user = users ~= nil and users:getUserByConnection(connection) or nil
    -- The farm membership lives on the farm, not on the user object.
    local farm = user ~= nil and g_farmManager ~= nil and g_farmManager:getFarmByUserId(user:getId()) or nil
    if farm == nil or farm.farmId ~= ownerFarmId then
        return nil
    end
    return ownerFarmId
end

-- Called only by the network event. The server recomputes the plan and cost;
-- neither a client-provided duration nor residue value can affect the result.
function Spec:requestAgriSystemsCleaningAction(actionName, connection)
    if not self.isServer then return false end
    local config = AgriSystemsSprayHygiene ~= nil and AgriSystemsSprayHygiene.CONFIG or nil
    local spec = self[SPEC_TABLE_NAME]
    if config == nil or config.enabled == false or config.modules == nil
        or config.modules.sprayerCleaning ~= true or spec == nil then
        return false
    end
    local spraySpec = self.spec_sprayer
    if spraySpec ~= nil and spraySpec.workAreaParameters ~= nil and spraySpec.workAreaParameters.isActive == true then
        return false
    end
    local farmId = getRequestFarmId(self, connection)
    if farmId == nil then return false end
    local updated, action = AgriSystemsSprayHygiene.SprayerCleaning.startAction(
        spec.cleaning, actionName, config, farmId,
        AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(spec.condition)
    )
    if action == nil then return false end
    local cost = AgriSystemsSprayHygiene.SprayerCleaning.getActionCost(action)
    local mission = g_currentMission
    if mission == nil or type(mission.getMoney) ~= "function" or mission:getMoney(farmId) < cost then
        return false
    end
    if cost > 0 then
        if g_farmManager ~= nil and type(g_farmManager.updateFarmStats) == "function" then
            g_farmManager:updateFarmStats(farmId, "expenses", cost)
        end
        mission:addMoney(-cost, farmId, MoneyType.VEHICLE_RUNNING_COSTS, true)
    end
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
            local numChildren = effect.node ~= nil and getNumOfChildren(effect.node) or 0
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
    return nozzles, vehicle.spec_sprayer.lastEffectsState == true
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

-- Visual only: the native spray usage and the sprayed area stay untouched.
local function updateNozzles(vehicle, spec)
    local blockage = getBlockage(spec)
    if blockage <= AgriSystemsSprayHygiene.NozzleModel.FIRST_SYMPTOM and next(spec.failedNozzles) == nil then return end
    local nozzles, isSpraying = getNozzles(vehicle)
    if not isSpraying then return end
    spec.numNozzles = #nozzles
    if not spec.nozzlesLogged then
        spec.nozzlesLogged = true
        Logging.info("[AgriSystems Spray & Hygiene][DIAG] %s: %d separately controlled nozzles", vehicle:getName(), #nozzles)
    end
    for index, nozzle in ipairs(nozzles) do
        local works = AgriSystemsSprayHygiene.NozzleModel.isSpraying(index, #nozzles, blockage, g_time)
        if not nozzle.isSwitchedOff and works == (spec.failedNozzles[nozzle.key] == true) then
            spec.failedNozzles[nozzle.key] = not works or nil
            setNozzleSpraying(nozzle, works)
        end
    end
end

-- Flushing the lines pushes water through the nozzles, so show the liquid spray of an unfolded boom.
local function getIsFlushing(vehicle, spec)
    local active = spec.cleaning.activeAction
    if active == nil or active.name ~= "flushLines" then return false end
    if vehicle.getIsUnfolded ~= nil and not vehicle:getIsUnfolded() then return false end
    local fillType = vehicle:getFillUnitLastValidFillType(vehicle:getSprayerFillUnitIndex())
    return fillType == FillType.HERBICIDE or fillType == FillType.LIQUIDFERTILIZER
end

function Spec:getAreEffectsVisible(superFunc)
    local spec = self[SPEC_TABLE_NAME]
    return superFunc(self) or (spec ~= nil and spec.isFlushing == true)
end

-- The native code starts all effects at once, so the failed nozzles have to be applied again.
function Spec:updateSprayerEffects(superFunc, force)
    local before = self.spec_sprayer.lastEffectsState
    superFunc(self, force)
    local spec = self[SPEC_TABLE_NAME]
    if spec ~= nil and (force or before ~= self.spec_sprayer.lastEffectsState) then
        for key in pairs(spec.failedNozzles) do
            if type(key) == "table" then spec.failedNozzles[key] = nil end
        end
    end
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
    local isFlushing = getIsFlushing(self, spec)
    if isFlushing ~= spec.isFlushing then
        spec.isFlushing = isFlushing
        self:updateSprayerEffects()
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

function Spec:actionEventToggleHud()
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
    elseif name == "condition" or name == "calibration" then
        local condition = Condition.validateState(spec.condition)
        condition[name] = percent
        condition.wear = 100 - condition.condition
        spec.condition = condition
    elseif spec.cleaning.residues[name] ~= nil then
        spec.cleaning = Cleaning.cleanCompartment(spec.cleaning, name, 1)
        spec.cleaning = Cleaning.addResidue(spec.cleaning, name, self:getAgriSystemsProductClass() or "HERBICIDE", percent / 100)
    end
    markStateDirty(self, spec)
end

-- Only asks for the most useful step, the server decides.
function Spec:actionEventClean()
    local config, spec = AgriSystemsSprayHygiene.CONFIG, self[SPEC_TABLE_NAME]
    if config == nil or config.enabled == false then return end
    local Cleaning, text = AgriSystemsSprayHygiene.SprayerCleaning, nil
    local actionName = Cleaning.getRecommendedAction(spec.cleaning, getBlockage(spec))
    local cost = Cleaning.getActionCost(Cleaning.getActionDefinition(actionName, config))
    if self.getIsTurnedOn ~= nil and self:getIsTurnedOn() then
        text = "ags_clean_turn_off"
    elseif spec.cleaning.activeAction ~= nil then
        text = "ags_clean_running"
    elseif actionName == nil then
        text = "ags_clean_not_needed"
    elseif g_currentMission:getMoney(self:getOwnerFarmId()) < cost then
        text = "ags_clean_no_money"
    end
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
            spec.condition, updateMs, rate, config.calibrationEnabled ~= false and 0.5 or 0
        )
    end

    local productClass = getProductClass(spraySpec.workAreaParameters.sprayFillType)
    if config.modules.sprayerCleaning and productClass ~= nil then
        spec.cleaning = Cleaning.applySpraying(spec.cleaning, productClass, updateMs, config.residue)
        spec.condition = Condition.applyBlockage(
            spec.condition, NOZZLE_GROUP, updateMs,
            config.engineering.blockagePerHour * safeNumber(config.wearRateMultiplier, 0, 3, 1),
            Cleaning.getCompartmentResidue(spec.cleaning, "filters")
        )
    end

    -- The pump works against blocked nozzles: neglect ends up on the native repair bill.
    local blockage = Condition.getAverageBlockage(spec.condition) or 0
    if config.wearEnabled ~= false and blockage >= 30 and self.addDamageAmount ~= nil then
        self:addDamageAmount(config.engineering.damagePerHour * blockage / 100 * updateMs / 3600000)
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
