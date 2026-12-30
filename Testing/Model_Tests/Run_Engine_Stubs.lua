-- Run from repository root with Lua 5.1+:
-- lua Testing/Model_Tests/Run_Engine_Stubs.lua
-- Loads the engine-facing scripts against minimal FS25 stubs. The stubs mirror the
-- public GDN signatures only; this does not certify behavior in the real game.

local function noop() end

-- Engine stubs ---------------------------------------------------------------
bit32 = bit32 or {band = function(a, b) return (a == b) and a or 0 end}
Logging = {info = noop, warning = noop, xmlWarning = noop,
    error = function(m, ...) error(string.format(m, ...)) end}
Sprayer, PlaceableHusbandryAnimals = {}, {}
MoneyType = {VEHICLE_RUNNING_COSTS = 1, NEW_ANIMALS_COST = 2}
FillType = {UNKNOWN = 1, WATER = 2, HERBICIDE = 3, LIQUIDFERTILIZER = 4}
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
MessageType = {}
InputAction = {MENU_BACK = "back", MENU_ACTIVATE = "activate", MENU_EXTRA_1 = "extra1", MENU_EXTRA_2 = "extra2",
    MENU_CANCEL = "cancel", AGS_CLEAN_SPRAYER = "clean", AGS_TOGGLE_HUD = "hud"}
GS_PRIO_NORMAL, ClassIds = 3, {SHAPE = 1}
FSBaseMission = {INGAME_NOTIFICATION_OK = "ok", INGAME_NOTIFICATION_INFO = "info", INGAME_NOTIFICATION_CRITICAL = "critical"}
TabbedMenuFrameElement = {
    new = function(_, mt) return setmetatable({}, mt) end,
    setMenuButtonInfo = function(self, info) self.buttons = info end,
    setMenuButtonInfoDirty = noop, initialize = noop, onFrameOpen = noop, update = noop
}
local function newElement()
    return {
        state = 1, setCalls = 0, size = {1, 1}, parent = {size = {1, 1}},
        setText = function(self, text) self.text = text end,
        setTexts = function(self, texts) self.texts = texts end,
        setState = function(self, state) self.state, self.setCalls = state, self.setCalls + 1 end,
        setVisible = function(self, visible) self.visible = visible end,
        setDisabled = function(self, disabled) self.disabled = disabled end,
        setSize = function(self, x) self.size[1] = x end,
        setImageColor = noop
    }
end
-- Every id and handler referenced by the XML must fit the page.
local function loadPage(class, path)
    local page = class.new()
    local gui = assert(io.open(path)):read("*a")
    for id in string.gmatch(gui, ' id="([^"]+)"') do page[id] = newElement() end
    for handler in string.gmatch(gui, 'onClick="([^"]+)"') do assert(page[handler], "missing handler " .. handler) end
    return page
end
local connectionToServer = {getIsServer = function() return true end}
local connectionToClient = {getIsServer = function() return false end}
g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, v) return v .. " EUR" end}
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, i) return i == 3 and "HERBICIDE" or nil end,
    getFillTypeTitleByIndex = function(_, i) return "Title" .. i end
}
XMLValueType = setmetatable({}, {__index = function(_, k) return k end})
SpecializationUtil = {
    hasSpecialization = function(spec, list)
        for _, s in ipairs(list) do if s == spec then return true end end
        return false
    end,
    registerEventListener = function(t, name) t.listeners[name] = true end,
    registerFunction = noop, registerOverwrittenFunction = noop
}
Utils = {
    getFilename = function(f, dir) return dir .. f end,
    prependedFunction = function(old, new) return function(...) new(...) return old(...) end end,
    appendedFunction = function(old, new) return function(...) old(...) new(...) end end
}
function addModEventListener() end
function Class(members, base)
    members.superClass = function() return base end
    return {__index = function(_, k)
        if members[k] ~= nil then return members[k] end
        return base ~= nil and base[k] or nil
    end}
end

-- FIFO stream which fails on type mismatches between writer and reader.
local stream = {}
local function channel(kind)
    _G["streamWrite" .. kind] = function(_, v)
        assert(v ~= nil, "nil written as " .. kind)
        table.insert(stream, {kind, v})
        return v
    end
    _G["streamRead" .. kind] = function()
        local e = assert(table.remove(stream, 1), "stream underflow")
        assert(e[1] == kind, "stream mismatch: wrote " .. e[1] .. ", read " .. kind)
        return e[2]
    end
end
for _, k in ipairs({"Float32", "UInt8", "UInt16", "UIntN", "String", "Bool"}) do channel(k) end

-- XML stub: typed accessors work without schema, getValue/setValue need one.
local files = {}
local function newXml(data, schema)
    local x = {data = data}
    function x:setValue(k, v) assert(schema, "setValue without schema: " .. k) data[k] = v end
    function x:getValue(k, d)
        assert(schema, "getValue without schema: " .. k)
        if data[k] == nil then return d end
        return data[k]
    end
    for _, t in ipairs({"Bool", "Float"}) do
        x["set" .. t] = function(_, k, v) data[k] = v end
        x["get" .. t] = function(_, k, d) if data[k] == nil then return d end return data[k] end
    end
    function x:hasProperty(p)
        for k in pairs(data) do if string.sub(k, 1, #p) == p then return true end end
        return false
    end
    function x:iterator(p)
        local i = -1
        return function()
            i = i + 1
            local key = string.format("%s(%d)", p, i)
            if self:hasProperty(key) then return i + 1, key end
        end
    end
    function x:save() return true end
    function x:delete() end
    return x
end
XMLFile = {
    create = function(_, path, _, schema) files[path] = {} return newXml(files[path], schema) end,
    load = function(_, path, schema) return newXml(files[path], schema) end
}
function fileExists(p) return files[p] ~= nil end

-- Spray & Hygiene ------------------------------------------------------------
g_server, g_currentModDirectory = {}, "Spray_Hygiene/"
g_currentModName = "FS25_AgriSystems_SprayHygiene"
FSCareerMissionInfo = {saveToXMLFile = noop}
print = noop
for _, f in ipairs({"core/Config", "core/SprayerCondition", "core/SprayerCleaning", "core/NozzleModel", "core/SprayDrift",
    "core/FieldContamination", "core/StateStore", "AgriSystemsSprayHygiene", "core/Tuning", "AgriSystemsBoom", "vehicle/AgriSystemsSprayer", "events/AgriSystemsSettingsEvent", "events/AgriSystemsSprayTuningEvent",
    "gui/AgriSystemsSprayHygieneMenuPage", "gui/AgriSystemsSprayerHud", "AgriSystemsNozzleService"}) do
    dofile("Spray_Hygiene/scripts/" .. f .. ".lua")
end
assert(rawget(_G, "Page_mt") == nil, "menu page leaks a global")

-- Nodes are plain tables with a position. Machines look along z, so x is the way along the boom.
WorkAreaType = {SPRAYER = 1}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x * x + z * z) end}
function createTransformGroup() return {x = 0, z = 0} end
function getRootNode() return {x = 0, z = 0} end
link, delete = noop, noop
function getWorldTranslation(node) return node.x, 0, node.z end
function setWorldTranslation(node, x, _, z) node.x, node.z = x, z end
function worldToLocal(node, x, y, z) return x - node.x, y, z - node.z end
function localToLocal(node, root) return node.x - root.x, 0, node.z - root.z end
local wind = {0, 0, 0}
local farmlandBorder = 1000 -- land with a higher x belongs to a neighbour
g_farmlandManager = {
    getFarmlandIdAtWorldPosition = function(_, x) return x > farmlandBorder and 2 or 1 end,
    getFarmlandOwner = function(_, id) return id == 1 and 1 or 0 end
}
FSDensityMapUtil = {getFieldDataAtWorldPosition = function() return true end}

local mod = AgriSystemsSprayHygiene
g_currentMission = {
    missionInfo = {savegameDirectory = "save1"},
    money = 1000,
    getMoney = function(self) return self.money end,
    addMoney = function(self, v) self.money = self.money + v end,
    userManager = {getUserByConnection = function(_, c) return c.user end},
    getFarmId = function() return 1 end,
    environment = {weather = {windUpdater = {getCurrentValues = function() return wind[1], wind[2], wind[3], 1 end}}},
    vehicleSystem = {vehicles = {}},
    activatableObjectsSystem = {
        addActivatable = function(self, object) self.object = object end,
        removeActivatable = function(self) self.object = nil end
    }
}
g_farmManager = {
    updateFarmStats = noop,
    getFarmByUserId = function(_, id) return {farmId = id == 7 and 1 or 2} end
}

-- Settings survive save and reload.
mod:loadMap()
mod.CONFIG.wearEnabled = false
mod.CONFIG.wearRateMultiplier = 2.5
mod.CONFIG.showHud = false
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo)
mod:deleteMap()
mod:loadMap()
assert(mod.CONFIG.wearEnabled == false and mod.CONFIG.wearRateMultiplier == 2.5 and mod.CONFIG.showHud == false, "settings not restored")

local Spec = AgriSystemsSprayer
local specKey = "spec_" .. g_currentModName .. ".agriSystemsSprayer"
local function newSprayer(isServer, savegame)
    local v = {isServer = isServer, spec_sprayer = {workAreaParameters = {}}, active = 0, rootNode = {x = 0, z = 0}}
    v.spec_workArea = {workAreas = {{type = 1, start = {x = 12, z = 0}, width = {x = -12, z = 0}, height = {x = 12, z = -2}}}}
    function v:getActiveSprayType() return nil end
    function v:getActiveFarm() return 1 end
    function v:getLastSpeed() return 10 end
    v.getAgriSystemsNozzleObstacle = Spec.getAgriSystemsNozzleObstacle
    v.requestAgriSystemsCleaningAction = Spec.requestAgriSystemsCleaningAction
    function v:getIsSynchronized() return true end
    function v:getOwnerFarmId() return 1 end
    function v:getNextDirtyFlag() return 1 end
    function v:raiseDirtyFlags() end
    v.getAgriSystemsCleaningObstacle = Spec.getAgriSystemsCleaningObstacle
    v.getAgriSystemsPumpObstacle, v.getAgriSystemsFlushObstacle = Spec.getAgriSystemsPumpObstacle, Spec.getAgriSystemsFlushObstacle
    function v:getSprayerFillUnitIndex() return 1 end
    function v:raiseActive() self.active = self.active + 1 end
    Spec.onLoad(v, savegame)
    return v, v[specKey]
end
local function connection(userId) return {user = {getId = function() return userId end}} end

local vehicle, spec = newSprayer(true)
assert(not Spec.requestAgriSystemsCleaningAction(vehicle, "rinseTank", nil), "charged for a clean tank")
assert(g_currentMission.money == 1000)
spec.cleaning = mod.SprayerCleaning.addResidue(spec.cleaning, "tank", "HERBICIDE", 0.8)
assert(not Spec.requestAgriSystemsCleaningAction(vehicle, "rinseTank", connection(8)), "foreign farm accepted")
assert(Spec.requestAgriSystemsCleaningAction(vehicle, "rinseTank", connection(7)), "own farm client rejected")
assert(g_currentMission.money == 998)
local before = vehicle.active
Spec.onUpdateTick(vehicle, 16.5)
assert(vehicle.active > before, "vehicle may fall asleep while cleaning")
assert(spec.cleaning.activeAction.remainingMs == 29983.5, "sub-millisecond time lost")

-- Active action survives a full residue table; stream layout matches.
for i = 1, 60 do
    spec.cleaning = mod.SprayerCleaning.addResidue(spec.cleaning, "lines", "CLASS" .. i, 0.5)
end
spec.condition.nozzleBlockage["1"], spec.condition.outside = 50, 40
spec.condition = mod.SprayerCondition.replaceNozzle(spec.condition, 30)
local saved, saveKey = {}, "vehicles.vehicle(0)"
Spec.saveToXMLFile(vehicle, newXml(saved, true), saveKey .. "." .. g_currentModName .. ".agriSystemsSprayer")
local _, reloaded = newSprayer(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(reloaded.cleaning.activeAction ~= nil, "active cleaning lost on save")
assert(reloaded.condition.replacedNozzles[30] == 50 and reloaded.condition.outside == 40, "nozzles or outside lost on save")

local client, clientSpec = newSprayer(false)
Spec.onWriteStream(vehicle, 0)
Spec.onReadStream(client, 0)
assert(#stream == 0, "sprayer stream not fully consumed")
assert(clientSpec.cleaning.activeAction.name == "rinseTank")
assert(clientSpec.condition.replacedNozzles[30] == 50 and clientSpec.condition.outside == 40)
spec.condition = mod.SprayerCondition.createState()

-- Real spraying fills residues and blockage; the workshop restores the machine.
mod.CONFIG.wearEnabled = true
local worker, workerSpec = newSprayer(true)
worker.spec_sprayer.workAreaParameters = {isActive = true, sprayFillType = FillType.HERBICIDE}
for _ = 1, 120 do Spec.onEndWorkAreaProcessing(worker, 500, true) end
assert(workerSpec.cleaning.residues.tank.HERBICIDE > 0, "spraying leaves no residue")
assert(workerSpec.condition.nozzleBlockage["1"] > 0 and workerSpec.condition.condition < 100)
worker.spec_sprayer.workAreaParameters.sprayFillType = FillType.WATER
Spec.onEndWorkAreaProcessing(worker, 1000, true)
assert(workerSpec.cleaning.residues.tank.WATER == nil, "water counted as residue")
local repaired = false
Spec.repairVehicle(worker, function() repaired = true end)
assert(repaired and workerSpec.condition.condition == 100, "repair not applied")

-- Host settings reach clients unchanged.
mod.CONFIG.wearRateMultiplier, mod.CONFIG.wearEnabled, mod.CONFIG.stripsEnabled = 2, false, false
AgriSystemsSettingsEvent.new():writeStream(0, connectionToClient)
mod.CONFIG = mod.Config.createDefaults()
AgriSystemsSettingsEvent.emptyNew():readStream(0, connectionToServer)
assert(#stream == 0 and mod.CONFIG.wearRateMultiplier == 2 and mod.CONFIG.wearEnabled == false
    and mod.CONFIG.stripsEnabled == false and mod.CONFIG.windDriftEnabled, "settings not synchronized")
-- An admin client changes a setting on the server, everybody else does not.
g_currentMission.userManager = {getUserByConnection = function(_, c) return c.user end}
for _, isAdmin in ipairs({false, true}) do
    local from = {getIsServer = function() return false end, sendEvent = function() end,
        user = {getIsMasterUser = function() return isAdmin end}}
    local broadcast = g_server.broadcastEvent
    g_server.broadcastEvent = function() end
    mod.CONFIG.wearEnabled = true
    AgriSystemsSettingsEvent.new("wearEnabled", 0):writeStream(0, connectionToServer)
    AgriSystemsSettingsEvent.emptyNew():readStream(0, from)
    g_server.broadcastEvent = broadcast
    assert(#stream == 0 and mod.CONFIG.wearEnabled == not isAdmin, "admin check of the settings")
end

-- Settings page: every id exists, options are only set on a change, clients cannot edit.
local sprayPage = loadPage(AgriSystemsSprayHygieneMenuPage, "Spray_Hygiene/gui/AgriSystemsSprayHygieneMenuPage.xml")
mod.CONFIG = mod.Config.createDefaults()
g_server.broadcastEvent = noop
sprayPage:initialize()
sprayPage:onFrameOpen()
assert(sprayPage.optModEnabled.state == 2 and not sprayPage.optModEnabled.disabled)
local calls = sprayPage.optModEnabled.setCalls
sprayPage:refresh()
assert(sprayPage.optModEnabled.setCalls == calls, "refresh disturbs the switches")
sprayPage.optWearEnabled.state = 1
sprayPage:onClickWearEnabled()
sprayPage:refresh()
assert(mod.CONFIG.wearEnabled == false and sprayPage.optWearEnabled.state == 1, "switch jumps back")
assert(sprayPage.txtCondition.text == "-" and not sprayPage.boxCleaning.visible)
vehicle.getAgriSystemsProductClass = function() return "HERBICIDE" end
g_currentMission.controlledVehicle = vehicle
sprayPage:refresh()
assert(sprayPage.txtCondition.text == "100 %" and sprayPage.barCondition.size[1] == 1)
assert(sprayPage.boxCleaning.visible and sprayPage.txtLines.text == "100 %")
-- Debug options set the chosen value and show the current one.
vehicle.setAgriSystemsDebugValue = Spec.setAgriSystemsDebugValue
for state, key in ipairs({"Condition", "Calibration", "Blockage", "Tank", "Lines", "Filters", "Outside"}) do
    sprayPage.optDebugValue.state, sprayPage.optDebugLevel.state = state, 7
    sprayPage:onClickDebugLevel()
    assert(sprayPage["txt" .. key].text == "60 %" and sprayPage.optDebugLevel.state == 7, "debug option ignored: " .. key)
end
assert(spec.condition.wear == 40 and not sprayPage.optDebugLevel.disabled)
sprayPage.optDebugValue.state = 1
sprayPage.optDebugLevel.state = 11
sprayPage:onClickDebugLevel()
assert(sprayPage.txtCondition.text == "100 %")
Spec.setAgriSystemsDebugValue(vehicle, "foreign", 50)
assert(mod.SprayerCleaning.getForeignResidue(spec.cleaning, "HERBICIDE") == 0.5, "foreign residue not set")
dofile("Spray_Hygiene/scripts/events/AgriSystemsCleaningActionEvent.lua")
-- A click that cannot start a step says why and starts nothing.
local dialog
InfoDialog = {show = function(text) dialog = text end}
local function clickCleaning()
    dialog = nil
    sprayPage:refresh()
    assert(not sprayPage.buttons[2].disabled)
    sprayPage.buttons[2].callback()
    return dialog
end
assert(clickCleaning() == "ags_clean_running")
local runningAction = spec.cleaning.activeAction
spec.cleaning.activeAction = nil
vehicle.getIsTurnedOn = function() return true end
assert(clickCleaning() == "ags_clean_turn_off")
assert(not Spec.requestAgriSystemsCleaningAction(vehicle, "rinseTank", nil), "cleaning starts while the sprayer is on")
vehicle.getIsTurnedOn = nil
g_currentMission.money = 0
assert(clickCleaning() == "ags_clean_no_money" and spec.cleaning.activeAction == nil)
g_currentMission.money = 998
-- A running step blocks switching on, folding and helpers.
local function yes() return true end
assert(Spec.getCanBeTurnedOn(vehicle, yes) and Spec.getIsFoldAllowed(vehicle, yes) and Spec.getCanImplementBeUsedForAI(vehicle, yes))
spec.cleaning.activeAction = runningAction
local foldAllowed, foldWarning = Spec.getIsFoldAllowed(vehicle, yes)
assert(not foldAllowed and foldWarning == "ags_clean_wait" and Spec.getTurnedOnNotAllowedWarning(vehicle, noop) == "ags_clean_wait")
assert(not Spec.getCanBeTurnedOn(vehicle, yes) and not Spec.getCanImplementBeUsedForAI(vehicle, yes))
Spec.setAgriSystemsDebugValue(client, "condition", 0)
assert(clientSpec.condition.condition == 100, "client changes a value")
local host = g_server
g_server, g_client = nil, {getServerConnection = function() return {sendEvent = noop} end}
sprayPage:onFrameOpen()
assert(sprayPage.optModEnabled.disabled and sprayPage.txtSettingsStatus.text == "ags_settings_host_only")
g_server, g_client = host, nil

-- Failed nozzles: only the visible effects change, and a native restart is corrected again.
local function newEffects(count)
    local effects = {}
    for i = 1, count do effects[i] = {on = false, isRunning = function(self) return self.on end} end
    return effects
end
g_effectManager = {
    startEffect = function(_, e) e.on = true end, stopEffect = function(_, e) e.on = false end, setEffectTypeInfo = noop,
    startEffects = function(_, list) for _, e in ipairs(list) do e.on = true end end,
    stopEffects = function(_, list) for _, e in ipairs(list) do e.on = false end end
}
local function nativeUpdateEffects(self)
    local state = Spec.getAreEffectsVisible(self, function() return self.nativeSpraying end)
    if state ~= self.spec_sprayer.lastEffectsState then
        for _, e in ipairs(self.spec_sprayer.effects) do e.on = state end
        self.spec_sprayer.lastEffectsState = state
    end
end
local function countOn(effects)
    local count = 0
    for _, e in ipairs(effects) do if e.on then count = count + 1 end end
    return count
end
local notes = {}
g_currentMission.addIngameNotification = function(_, kind, text) notes[#notes + 1] = {kind, text} end
g_currentMission.showBlinkingWarning = function(_, text) notes[#notes + 1] = {"blink", text} end
g_time = 0
local boom, boomSpec = newSprayer(true)
boom.isClient, boom.nativeSpraying, boom.fillType = true, true, FillType.HERBICIDE
boom.spec_sprayer.effects = newEffects(12)
function boom:getName() return "Boom" end
function boom:getActiveSprayType() return nil end
function boom:getSprayerFillUnitIndex() return 1 end
function boom:getFillUnitFirstSupportedFillType() return FillType.HERBICIDE end
function boom:getFillUnitFillType() return self.fillType end
function boom:getFillUnitLastValidFillType() return self.fillType end
function boom:getAgriSystemsProductClass() return "HERBICIDE" end
function boom:updateSprayerEffects() nativeUpdateEffects(self) end
function boom:getIsTurnedOn() return self.nativeSpraying end
boom:updateSprayerEffects()
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 12, "clean nozzles fail")
boomSpec.condition.nozzleBlockage["1"] = 60
Spec.onUpdate(boom, 200)
local failing = countOn(boom.spec_sprayer.effects)
assert(failing > 0 and failing < 12, "blocked nozzles keep spraying")
boom.nativeSpraying = false
boom:updateSprayerEffects()
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 0, "nozzles spray while the machine is off")
boom.nativeSpraying = true
boom:updateSprayerEffects()
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == failing, "failed nozzles come back after a restart")
boom.spec_variableWorkWidth = {sections = {{isActive = false, effects = boom.spec_sprayer.effects}}}
for _, e in ipairs(boom.spec_sprayer.effects) do e.on = false end
boomSpec.condition.nozzleBlockage["1"] = 0
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 0, "closed section restarted")
boom.spec_variableWorkWidth = nil
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == failing or countOn(boom.spec_sprayer.effects) > 0)

-- Precision Farming: updateSprayerEffects is empty and its own flag tells whether it sprays.
local nativeUpdate = boom.updateSprayerEffects
local precisionKey = "spec_FS25_precisionFarming.extendedSprayer"
boom.updateSprayerEffects, boom.spec_sprayer.lastEffectsState = noop, false
boom[precisionKey] = {lastSprayerEffectState = true}
for _, e in ipairs(boom.spec_sprayer.effects) do e.on = true end
boomSpec.condition.nozzleBlockage["1"] = 60
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == failing, "nozzles do not fail with Precision Farming")
boom[precisionKey].lastSprayerEffectState = false
g_effectManager:stopEffects(boom.spec_sprayer.effects)
boomSpec.condition.nozzleBlockage["1"] = 0
boomSpec.cleaning.activeAction = {name = "flushLines", remainingMs = 1000, durationMs = 1000, farmId = 1}
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 12, "flushing is invisible with Precision Farming")
boomSpec.cleaning.activeAction = nil
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 0)
boom[precisionKey], boom.updateSprayerEffects = nil, nativeUpdate
boom:updateSprayerEffects()

-- Keys of a sprayer that is not on the display do nothing.
local numNotes = #notes
Spec.actionEventClean(boom)
assert(#notes == numNotes)
g_currentMission.controlledVehicle = boom

-- Flushing shows the spray, its end is reported. The key refuses while the sprayer works.
Spec.actionEventClean(boom)
assert(notes[#notes][2] == "ags_clean_turn_off")
boom.nativeSpraying = false
boom:updateSprayerEffects()
boomSpec.cleaning = mod.SprayerCleaning.addResidue(mod.SprayerCleaning.createState(), "lines", "HERBICIDE", 0.9)
boom.requestAgriSystemsCleaningAction = Spec.requestAgriSystemsCleaningAction
function boom:getIsSynchronized() return true end
Spec.actionEventClean(boom)
assert(boomSpec.cleaning.activeAction.name == "flushLines", "key does not start the cleaning")
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 12, "flushing is invisible")
boomSpec.cleaning.activeAction = nil
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 0 and notes[#notes][1] == "ok", "flushing does not end")

-- Flushing needs a nearly empty tank, an unfolded boom and, on a tractor, the running engine.
local fill, unfolded, engine = 0.5, true, false
boom.getFillUnitFillLevelPercentage = function() return fill end
boom.getIsUnfolded = function() return unfolded end
boom.spec_powerConsumer = {ptoRpm = 540}
boom.rootVehicle = {getIsMotorStarted = function() return engine end}
local function native() return false end
boomSpec.cleaning = mod.SprayerCleaning.addResidue(mod.SprayerCleaning.createState(), "tank", "HERBICIDE", 0.9)
assert(Spec.getAgriSystemsCleaningObstacle(boom, "rinseTank") == "ags_clean_tank_full")
assert(not Spec.requestAgriSystemsCleaningAction(boom, "rinseTank"), "flushing a full tank")
fill = 0.1
assert(Spec.getAgriSystemsCleaningObstacle(boom, "rinseTank") == "ags_clean_start_engine")
unfolded = false
assert(Spec.getAgriSystemsCleaningObstacle(boom, "rinseTank") == "ags_clean_unfold")
unfolded, engine = true, true
assert(not Spec.getDoConsumePtoPower(boom, native), "PTO without flushing")
assert(Spec.requestAgriSystemsCleaningAction(boom, "rinseTank"))
assert(Spec.getDoConsumePtoPower(boom, native), "engine speed does not rise")
Spec.onUpdate(boom, 200)
assert(countOn(boom.spec_sprayer.effects) == 12, "rinsing is invisible")
engine = false
local remaining = boomSpec.cleaning.activeAction.remainingMs
Spec.onUpdateTick(boom, 500)
Spec.onUpdate(boom, 200)
assert(boomSpec.cleaning.activeAction.remainingMs == remaining and not Spec.getDoConsumePtoPower(boom, native))
assert(countOn(boom.spec_sprayer.effects) == 0, "spray without pump")
engine = true
Spec.onUpdateTick(boom, 500)
assert(boomSpec.cleaning.activeAction.remainingMs < remaining)
boomSpec.cleaning.activeAction = nil
Spec.onUpdate(boom, 200)
boom.getFillUnitFillLevelPercentage, boom.getIsUnfolded, boom.spec_powerConsumer, boom.rootVehicle = nil, nil, nil, nil

-- Neglected nozzles add native damage; the info box lists the state.
local damage, lines = 0, {}
worker.addDamageAmount = function(_, amount) damage = damage + amount end
workerSpec.condition.nozzleBlockage["1"] = 50
worker.spec_sprayer.workAreaParameters.sprayFillType = FillType.HERBICIDE
mod.CONFIG = mod.Config.createDefaults()
for _ = 1, 10 do Spec.onEndWorkAreaProcessing(worker, 500, true) end
assert(damage > 0 and damage < 0.001, "damage out of range")
Spec.showInfo(worker, noop, {addLine = function(_, title) lines[#lines + 1] = title end})
assert(#lines == 4)

-- What reaches the ground: native areas without the failed places, moved by the wind.
local sprayedParts = {}
local function nativeProcess(_, area)
    sprayedParts[#sprayedParts + 1] = {area.start.x, area.width.x, area.start.z, area.height.z}
    return 1, 2
end
local field, fieldSpec = newSprayer(true)
local fieldArea = field.spec_workArea.workAreas[1]
field.spec_sprayer.workAreaParameters = {isActive = true, sprayFillType = FillType.HERBICIDE}
local function process()
    sprayedParts = {}
    return AgriSystemsBoom.processArea(field, nativeProcess, fieldArea, 16)
end
process()
assert(#sprayedParts == 1 and sprayedParts[1][1] == 12 and sprayedParts[1][2] == -12)
fieldSpec.condition.nozzleBlockage["1"] = 50
local changed, total = process()
assert(#sprayedParts > 1 and changed == #sprayedParts and total == 2 * changed, "failed nozzles leave no strips")
local firstPlace, lastPlace = AgriSystemsBoom.getPlaces(field)
assert(lastPlace - firstPlace + 1 == 24)
local function isTreated(x)
    for _, part in ipairs(sprayedParts) do
        if x <= part[1] and x >= part[2] then return true end
    end
    return false
end
local badPlace = nil
for place = firstPlace, lastPlace do
    local failed = mod.NozzleModel.hasFailed(place, 50, {})
    if failed then badPlace = badPlace or place end
    assert(isTreated(mod.NozzleModel.getPlaceCenter(place)) ~= failed, "strip at the wrong place")
end
field[precisionKey] = {isFertilizing = true}
process()
assert(#sprayedParts == 1, "Precision Farming maps and strips do not match")
field[precisionKey] = nil
mod.CONFIG.stripsEnabled = false
process()
assert(#sprayedParts == 1)
wind = {1, 0, 7} -- two meters to the right
process()
assert(sprayedParts[1][1] == 14 and sprayedParts[1][2] == -10 and sprayedParts[1][4] == -2, "wind does not move the spray")
mod.CONFIG.windDriftEnabled = false
process()
assert(sprayedParts[1][1] == 12)
mod.CONFIG.windDriftEnabled, mod.CONFIG.stripsEnabled = true, true

-- Herbicide on the field of a neighbour costs money, on the own field it does not.
local moneyBefore = g_currentMission.money
for _ = 1, 40 do Spec.onEndWorkAreaProcessing(field, 1000, true) end
assert(g_currentMission.money == moneyBefore, "own land is charged")
farmlandBorder = 13
for _ = 1, 40 do Spec.onEndWorkAreaProcessing(field, 1000, true) end
assert(g_currentMission.money < moneyBefore and g_currentMission.money > moneyBefore - 100, "drift costs are wrong")
farmlandBorder, wind = 1000, {0, 0, 0}

-- All nozzles failed: nothing is treated, but the native function still runs and uses the product.
fieldSpec.condition.nozzleBlockage["1"] = 100
process()
assert(#sprayedParts == 1 and sprayedParts[1][1] == sprayedParts[1][2] and sprayedParts[1][3] == sprayedParts[1][4],
    "no consumption with all nozzles failed")

-- A player at the boom replaces one nozzle, all others stay as they are.
fieldSpec.condition.nozzleBlockage["1"] = 50
g_client, g_currentMission.vehicleSystem.vehicles = {}, {field}
field.spec_sprayer.workAreaParameters.isActive = false
local px = mod.NozzleModel.getPlaceCenter(badPlace)
g_localPlayer = {getIsInVehicle = function() return false end, getPosition = function() return px, 0, 0.5 end}
AgriSystemsNozzleService:update(1000)
assert(g_currentMission.activatableObjectsSystem.object == AgriSystemsNozzleService and AgriSystemsNozzleService.place == badPlace)
moneyBefore = g_currentMission.money
AgriSystemsNozzleService:run()
process()
assert(isTreated(px) and g_currentMission.money == moneyBefore - 15, "nozzle not replaced")
assert(not Spec.requestAgriSystemsCleaningAction(field, "replaceNozzle", nil, badPlace), "good nozzle replaced")
assert(not Spec.requestAgriSystemsCleaningAction(field, "replaceNozzle", nil, 200), "place outside of the boom")
g_localPlayer.getPosition = function() return 500, 0, 0 end
AgriSystemsNozzleService:update(1000)
assert(g_currentMission.activatableObjectsSystem.object == nil)
g_client, g_localPlayer = nil, nil

-- The high-pressure washer also removes the spray residue.
fieldSpec.condition.outside = 60
local washed = 0
Spec.cleanVehicle(field, function(_, amount) washed = washed + amount end, 0.25)
assert(washed == 0.25 and fieldSpec.condition.outside == 35, "washing does not work")
Spec.onDelete(field)

-- Display while driving.
local texts = {}
RenderText = {ALIGN_LEFT = 0, ALIGN_RIGHT = 1, ALIGN_CENTER = 2}
drawFilledRect, new2DLayer, setTextBold, setTextColor, setTextAlignment = noop, noop, noop, noop, noop
getCorrectTextSize = function(size) return size end
renderText = function(_, _, _, text) texts[#texts + 1] = text end
g_gui = {getIsGuiVisible = function() return false end}
g_client = {}
g_currentMission.controlledVehicle = boom
boomSpec.condition.nozzleBlockage["1"] = 60
AgriSystemsSprayerHud:update(1000)
AgriSystemsSprayerHud:draw()
assert(#texts == 7 and texts[7] == "ags_hud_nozzles_failed", "display incomplete")
Spec.actionEventToggleHud(boom)
texts = {}
AgriSystemsSprayerHud:draw()
assert(#texts == 0, "display cannot be switched off")
-- Position and size stay on the screen and survive a restart.
Spec.actionEventToggleHud(boom)
local rects, files, disk, folders = {}, {}, {}, 0
drawFilledRect = function(x, y, w, h) rects[#rects + 1] = {x, y, w, h} end
getUserProfileAppPath = function() return "profile/" end
createFolder = function() folders = folders + 1 end
fileExists = function(path) return disk[path] == true end
local realXmlFile = XMLFile
XMLFile = {
    create = function(_, path) disk[path] = true
        return {setFloat = function(_, key, value) files[key] = value end, save = noop, delete = noop} end,
    load = function() return {getFloat = function(_, key, default) return files[key] or default end, delete = noop} end
}
AgriSystemsSprayerHud:setPref("x", 1)
AgriSystemsSprayerHud:setPref("y", 1)
AgriSystemsSprayerHud:setPref("size", 2)
AgriSystemsSprayerHud:update(1000)
AgriSystemsSprayerHud:draw()
local x, y, w, h = unpack(rects[1])
assert(w > 0.29 and x + w <= 1 and y + h <= 1 and x >= 0 and y >= 0, "display leaves the screen")
AgriSystemsSprayerHud.prefs = {x = 0, y = 0, size = 1}
AgriSystemsSprayerHud:loadMap()
assert(AgriSystemsSprayerHud.prefs.x == 1 and AgriSystemsSprayerHud.prefs.size == 2 and folders > 0, "display position forgotten")
XMLFile, fileExists, getUserProfileAppPath, createFolder = realXmlFile, nil, nil, nil
g_client = nil

-- Farm Biosecurity -----------------------------------------------------------
g_currentModName, g_currentModDirectory = "FS25_AgriSystems_FarmBiosecurity", "Farm_Biosecurity/"
for _, f in ipairs({"Config", "DiseaseModel", "Quarantine", "Hygiene", "BiosecurityScore", "Simulation", "DebugValues"}) do
    dofile("Farm_Biosecurity/scripts/core/" .. f .. ".lua")
end
dofile("Farm_Biosecurity/scripts/AgriSystemsFarmBiosecurity.lua")
dofile("Farm_Biosecurity/scripts/core/Tuning.lua")
dofile("Farm_Biosecurity/scripts/events/AgriSystemsBioTuningEvent.lua")
-- Inside a mod environment the manager prefixes names with the mod name.
g_placeableSpecializationManager = {
    specs = {},
    getSpecializationByName = function(self, n) return self.specs[n] end,
    addSpecialization = function(self, n, _, f)
        dofile(f)
        self.specs[g_currentModName .. "." .. n] = AgriSystemsHusbandry
        return true
    end
}
TypeManager = {validateTypes = noop}
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, ROAD = 4, BUILDING = 8, ANIMAL = 16}
dofile("Farm_Biosecurity/scripts/AgriSystemsBarnWorld.lua")
dofile("Farm_Biosecurity/scripts/register.lua")
dofile("Farm_Biosecurity/scripts/events/AgriSystemsBiosecurityActionEvent.lua")
dofile("Farm_Biosecurity/scripts/events/AgriSystemsBarnAnimalsEvent.lua")
dofile("Farm_Biosecurity/scripts/gui/AgriSystemsBiosecurityMenuPage.lua")
local bio, H = AgriSystemsFarmBiosecurity, AgriSystemsHusbandry
local bioName = g_currentModName .. ".agriSystemsHusbandry"
local entry = {specializations = {PlaceableHusbandryAnimals}, specializationsByName = {}}
local manager = {typeName = "placeable", types = {cowBarn = entry}}
function manager:addSpecialization(t, n)
    if g_placeableSpecializationManager.specs[n] == nil then return false end
    self.types[t].specializationsByName[n] = true
    return true
end
TypeManager.validateTypes(manager)
assert(entry.specializationsByName[bioName], "husbandry specialization not injected")

local subType = {name = "COW_HOLSTEIN", subTypeIndex = 1, fillTypeIndex = 9}
g_currentMission.animalSystem = {
    getSubTypeByIndex = function() return subType end,
    getSubTypeByName = function(_, name) return name == subType.name and subType or nil end
}
local function herd(count)
    return {{getSubTypeIndex = function() return 1 end, getNumAnimals = function() return count end,
        changeNumAnimals = function(_, delta)
            count = count + delta
            if count >= 0 then return 0 end
            local rest = count
            count = 0
            return rest
        end}}
end
local function newBarn(isServer, savegame)
    local p = {isServer = isServer, clusters = herd(5), dirty = 0}
    function p:getNextDirtyFlag() return 1 end
    function p:raiseDirtyFlags() self.dirty = self.dirty + 1 end
    function p:getClusters() return self.clusters end
    function p:getClusterSystem()
        return {updateNow = function()
            if self.clusters[1]:getNumAnimals() == 0 then self.clusters = {} end
            H.onHusbandryAnimalsUpdate(self, self.clusters)
        end}
    end
    function p:getOwnerFarmId() return 1 end
    function p:getName() return "Barn" end
    function p:getIsSynchronized() return true end
    p.requestAgriSystemsBiosecurityAction = H.requestAgriSystemsBiosecurityAction
    H.onLoad(p, savegame)
    return p, p.spec_agriSystemsBiosecurity
end

local barn, barnSpec = newBarn(true)
H.onHusbandryAnimalsUpdate(barn, barn.clusters)
assert(barnSpec.state.groups.COW_HOLSTEIN.quarantine.active, "bought animals not in quarantine")
H.onHourChanged(barn, 1)
assert(barnSpec.clockHours == 1 and barn.dirty == 2)

-- Farm check, funds and costs are decided on the server.
barnSpec.state.hygiene = bio.Hygiene.setLoad(barnSpec.state.hygiene, "barn", 0.3, 0)
g_currentMission.money = 100
assert(not H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, nil), "cleaning without funds")
assert(bio.Simulation.getBarn(barnSpec.state).dirt > 0)
g_currentMission.money = 1000
assert(not H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, connection(8)), "foreign farm accepted")
assert(H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, connection(7)))
assert(g_currentMission.money == 850)

-- Save and reload.
saved, saveKey = {}, "placeables.placeable(0)"
barnSpec.state.groups.COW_HOLSTEIN.animals[3] = {dirt = 0.4, disease = {groupId = "COW_HOLSTEIN",
    status = "infectious", diseaseId = "digestive", elapsedHours = 7, severity = 0.5}}
H.saveToXMLFile(barn, newXml(saved, true), saveKey .. "." .. bioName)
local loaded, loadedSpec = newBarn(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(loadedSpec.clockHours == 1 and loadedSpec.state.groups.COW_HOLSTEIN.quarantine.active, "state not restored")
H.onHusbandryAnimalsUpdate(loaded, loaded.clusters)
assert(loadedSpec.state.groups.COW_HOLSTEIN.numAnimals == 5)
local third = loadedSpec.state.groups.COW_HOLSTEIN.animals[3]
assert(third.dirt == 0.4 and third.disease.diseaseId == "digestive" and third.disease.elapsedHours == 7, "animal not restored")
loaded.clusters = {}
H.onHourChanged(loaded, 2)
assert(loadedSpec.state.groups.COW_HOLSTEIN == nil, "sold cohort stays")
-- Ridden horses return with their old record, also after a reload.
saved = {}
H.saveToXMLFile(loaded, newXml(saved, true), saveKey .. "." .. bioName)
local ridden, riddenSpec = newBarn(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(riddenSpec.state.groups.COW_HOLSTEIN == nil and riddenSpec.state.away.COW_HOLSTEIN.hours == 1)
riddenSpec.state.away.COW_HOLSTEIN.record.quarantine = nil
H.onHusbandryAnimalsUpdate(ridden, ridden.clusters)
assert(riddenSpec.state.groups.COW_HOLSTEIN.quarantine == nil, "returning animals count as new")

-- Mod added to a running game: existing animals are no arrivals.
local old, oldSpec = newBarn(true, {xmlFile = newXml({}, true), key = saveKey})
H.onHusbandryAnimalsUpdate(old, old.clusters)
assert(oldSpec.state.groups.COW_HOLSTEIN.quarantine == nil, "existing stock put into quarantine")

-- Initial and incremental streams.
local clientBarn, clientBarnSpec = newBarn(false)
H.onWriteStream(barn, 0, connectionToClient)
H.onReadStream(clientBarn, 0, connectionToServer)
assert(#stream == 0 and clientBarnSpec.state.groups.COW_HOLSTEIN.quarantine.active)
local sent = clientBarnSpec.state.groups.COW_HOLSTEIN
assert(#sent.animals == 5 and math.abs(sent.animals[3].dirt - 0.4) < 0.01 and sent.animals[3].disease.status == "infectious")
barnSpec.state.groups.COW_HOLSTEIN.animals[3] = {}
H.onHourChanged(barn, 2)
H.onWriteUpdateStream(barn, 0, connectionToClient, 1)
H.onReadUpdateStream(clientBarn, 0, 0, connectionToServer)
assert(#stream == 0 and clientBarnSpec.clockHours == 2, "update stream mismatch")
H.onWriteUpdateStream(barn, 0, connectionToClient, 0)
H.onReadUpdateStream(clientBarn, 0, 0, connectionToServer)
assert(#stream == 0)

-- Menu page: selection, texts and footer buttons. Every referenced id must exist in the XML.
local page = loadPage(AgriSystemsBiosecurityMenuPage, "Farm_Biosecurity/gui/AgriSystemsBiosecurityMenuPage.xml")
g_currentMission.placeableSystem = {placeables = {}}
page:onFrameOpen()
assert(page.txtHint.text == "agsBio_hint_no_barn" and page.buttons[2].disabled)
g_currentMission.placeableSystem.placeables = {{}, barn}
page:refresh()
assert(page.optHusbandry.texts[1] == "1. Barn" and page.optCohort.texts[1] == "Title9")
assert(page.txtName1.text == "Title9 (5)" and page.rowCohort1.visible and page.txtQuarantine1.text ~= "")
assert(page.txtName2.text == "" and not page.rowCohort2.visible)
assert(not page.buttons[2].disabled and page.buttons[3].disabled)
page.buttons[2].callback()
assert(g_currentMission.money == 700, "menu action did not run")
assert(page.buttons[5].disabled and page.buttons[5].inputAction == InputAction.MENU_CANCEL)
page.buttons[4].callback()
assert(barnSpec.state.groups.COW_HOLSTEIN.quarantine.releaseRequested)

-- Debug options: every value of every target can be set and is shown afterwards.
barn.setAgriSystemsDebugValue = H.setAgriSystemsDebugValue
-- Ten animals, so every step of the sick share is possible.
barn.clusters = herd(10)
H.onHusbandryAnimalsUpdate(barn, barn.clusters)
local stateBefore = barnSpec.state
assert(not page.optDebugLevel.disabled)
for index, target in ipairs(bio.DebugValues.TARGETS) do
    for level = #target.values, 1, -1 do
        if target.name == "phaseHours" or target.name == "severity" then
            H.setAgriSystemsDebugValue(barn, "status", "COW_HOLSTEIN", "infectious")
        end
        page.optDebugValue.state = index
        page:onClickDebugValue()
        page.optDebugLevel.state = level
        page:onClickDebugLevel()
        local expected = level
        if target.isCommand then expected = 1 end
        if target.name == "phaseHours" then
            expected = math.min(level, bio.DebugValues.getIndex(barnSpec.state, target, "COW_HOLSTEIN", 0))
        end
        assert(page.optDebugLevel.state == expected, "debug option ignored: " .. target.name .. " " .. level)
        assert(#page.optDebugLevel.texts == #target.values)
    end
end
H.setAgriSystemsDebugValue(barn, "status", "COW_HOLSTEIN", "susceptible")
H.setAgriSystemsDebugValue(barn, "phaseHours", "COW_HOLSTEIN", 48)
assert(barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease.elapsedHours == 0, "phase of a healthy group")
local clock = barnSpec.clockHours
H.setAgriSystemsDebugValue(barn, "advanceHours", nil, 24)
assert(barnSpec.clockHours == clock + 24, "fast-forward ignored")
H.setAgriSystemsDebugValue(barn, "severity", "COW_HOLSTEIN", 0.3)
assert(barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease.status == "infectious", "severity lost on a healthy group")
local clientState = clientBarnSpec.state
H.setAgriSystemsDebugValue(clientBarn, "dirt", nil, 1)
assert(clientBarnSpec.state == clientState, "client changes a value")
barnSpec.state = stateBefore

-- Menu artwork -----------------------------------------------------------------
-- getUVs follows the documented engine code: only "px" values are divided by the size.
GuiUtils = {getUVs = function(str, ref)
    local values = {}
    for part in string.gmatch(str, "%S+") do
        local pixels = string.match(part, "^(.-)px$")
        values[#values + 1] = pixels and tonumber(pixels) / (ref or {1024, 1024})[#values % 2 + 1] or tonumber(part)
    end
    local x, y, w, h = unpack(values)
    return {x, 1 - y - h, x, 1 - y, x + w, 1 - y - h, x + w, 1 - y}
end}
local function checkArtwork(folder, guiScript, pageName)
    -- As in the engine, bitmaps without own coordinates share one table and setImageUVs writes into it.
    local bitmaps, tabUVs, defaultUVs = {}, nil, {0, 0, 0, 1, 1, 0, 1, 1}
    local paging = {addElement = noop, updateAbsolutePosition = noop, updatePageMapping = noop}
    g_inGameMenu = {controlIDs = {}, pagingElement = paging, exposeControlsAsFields = noop, registerPage = noop,
        rebuildTabList = noop, addPageTab = function(_, _, _, uvs) tabUVs = uvs end}
    g_gui = {loadGui = function(_, path, _, guiPage)
        local gui = assert(io.open(path)):read("*a")
        for id in string.gmatch(gui, ' id="([^"]+)"') do guiPage[id] = newElement() end
        for name in string.gmatch(gui, ' name="([^"]+)"') do
            bitmaps[#bitmaps + 1] = {name = name, setImageFilename = function(self, file) self.file = file end,
                overlay = {uvs = defaultUVs},
                setImageUVs = function(self, _, ...) for i, v in ipairs({...}) do self.overlay.uvs[i] = v end end}
        end
        guiPage.getDescendants = function(_, predicate)
            local found = {}
            for _, bitmap in ipairs(bitmaps) do if predicate(bitmap) then found[#found + 1] = bitmap end end
            return found
        end
    end}
    g_currentModDirectory = folder .. "/"
    local animals, settings = {}, {}
    g_inGameMenu.pageAnimals, g_inGameMenu.pageFrames = animals, {animals, settings}
    paging.pages = {{element = animals}, {element = settings}}
    paging.addElement = function(_, element) table.insert(paging.pages, {element = element}) end
    local ownPage
    g_inGameMenu.registerPage = function(menu, element)
        ownPage = element
        table.insert(menu.pageFrames, element)
    end
    dofile(folder .. "/scripts/gui/" .. guiScript .. ".lua")
    _G[guiScript]:loadMap()
    assert(paging.pages[2].element == ownPage and g_inGameMenu.pageFrames[2] == ownPage, "tab not behind animals")
    local count = 0
    for _, bitmap in ipairs(bitmaps) do
        local slot = tonumber(string.match(bitmap.name, "^agsSlot(%d)$"))
        if slot ~= nil then
            count = count + 1
            local left, top = slot % 4 / 4, 1 - math.floor(slot / 4) / 2
            local uvs = bitmap.overlay.uvs
            assert(io.open(bitmap.file)):close()
            assert(uvs[1] >= left and uvs[5] <= left + 0.25 and uvs[5] > uvs[1], pageName .. ": wrong u for slot " .. slot)
            assert(uvs[4] <= top and uvs[2] >= top - 0.5 and uvs[4] > uvs[2], pageName .. ": wrong v for slot " .. slot)
        end
    end
    assert(table.concat(defaultUVs, " ") == "0 0 0 1 1 0 1 1", pageName .. ": changes the defaults of the game")
    assert(count > 10 and tabUVs[1] >= 0 and tabUVs[5] <= 0.25, pageName .. ": artwork is incomplete")
end
checkArtwork("Spray_Hygiene", "AgriSystemsSprayHygieneGui", "spray page")
checkArtwork("Farm_Biosecurity", "AgriSystemsBiosecurityGui", "biosecurity page")

-- Outbreak: message, info box, production, treatment.
notes = {}
barn.isClient, barn.clusters = true, herd(4)
H.onHusbandryAnimalsUpdate(barn, barn.clusters)
local cow = barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease
cow.status, cow.diseaseId, cow.elapsedHours = "incubating", "respiratory", 23.5
H.onHourChanged(barn, 3)
assert(#notes == 1 and notes[1][1] == "critical", "outbreak not reported once")
barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease.severity = 0.5
assert(H.updateProduction(barn, function(_, food) return food end, 0.8) < 0.8, "sick animals produce normally")
local info = {}
H.updateInfo(barn, noop, info)
assert(#info == 5 and info[3].title == "agsBio_outputLoss" and info[4].title == "agsBio_breedingStop" and info[5].accentuate)
-- Offspring: the healthy share of what the base game calculates, and the cluster is restored.
local breeding = setmetatable({getSubTypeIndex = function() return 1 end},
    {__index = {updateReproduction = function() return 8 end}})
local realClusters, born = barn.clusters, nil
barn.clusters = {breeding}
H.onPeriodChanged(barn, function() born = breeding:updateReproduction() end)
assert(born == math.floor(8 * bio.Simulation.getFertileShare(barnSpec.state, "COW_HOLSTEIN", bio.CONFIG) + 0.5))
assert(born < 8 and rawget(breeding, "updateReproduction") == nil, "offspring of sick animals")
barn.clusters = realClusters
g_currentMission.money = 1000
assert(not H.requestAgriSystemsBiosecurityAction(barn, "treatGroup", "COW_HOLSTEIN", connection(7)), "treated without diagnosis")
assert(H.requestAgriSystemsBiosecurityAction(barn, "examineGroup", "COW_HOLSTEIN", connection(7)))
assert(g_currentMission.money == 920 and barnSpec.state.log[1].name == "examineGroup")
g_currentMission.money = 1000
assert(H.requestAgriSystemsBiosecurityAction(barn, "treatGroup", "COW_HOLSTEIN", connection(7)))
assert(g_currentMission.money == 975, "treatment is not paid per sick animal")

-- World effects: patches follow the dirt, sit under animals and vanish after cleaning.
local nodes, world = {}, 1
local function newNode(parent, data)
    data = data or {}
    data.parent, data.children, data.visible = parent, {}, true
    nodes[#nodes + 1] = data
    if parent ~= nil then table.insert(nodes[parent].children, #nodes) end
    return #nodes
end
newNode()
getRootNode = function() return world end
getParent = function(n) return nodes[n].parent or 0 end
getNumOfChildren = function(n) return #nodes[n].children end
getChildAt = function(n, i) return nodes[n].children[i + 1] end
getHasClassId = function(n) return nodes[n].shader ~= nil end
getHasShaderParameter = function(n, name) return nodes[n].shader == name end
getShaderParameter = function(n) return 0, nodes[n].dirt or 0, 0, 0 end
setShaderParameter = function(n, _, x, y) nodes[n].dirt = x or y end
entityExists = function(n) return n ~= nil and nodes[n] ~= nil and not nodes[n].deleted end
delete = function(n) nodes[n].deleted = true end
clone = function(n) assert(nodes[n]) return newNode(nil, {isPatch = true}) end
link, setDirection, setScale, setWorldTranslation = noop, noop, noop, noop
setVisibility = function(n, visible) nodes[n].visible = visible end
getWorldTranslation = function(n) return nodes[n].x or 0, 0, 0 end
raycastClosest = function(x, y, z, _, _, _, _, callback, target) target[callback](target, 5, x, 0, z, 1, 0, 1, 0) end
MathUtil = {vector2Length = function(x, z) return math.sqrt(x * x + z * z) end,
    vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
g_screenAspectRatio, g_client, g_server = 16 / 9, {}, {}
Overlay = {new = function() return {delete = noop} end}
g_i3DManager = {releaseSharedI3DFile = noop, loadSharedI3DFileAsync = function(_, path, _, _, callback, target)
    assert(io.open(path)):close()
    local root = newNode()
    newNode(root)
    newNode(root)
    callback(target, root, 0, nil)
    return 1
end}
g_cameraManager = {getActiveCamera = function() return world end}
barn.rootNode = newNode(world)
local wall = newNode(barn.rootNode, {shader = "scratches_dirt_snow_wetness"})
local animals = {}
for i = 1, 30 do
    local animalRoot = newNode(world)
    animals[i] = {root = animalRoot, collision = newNode(animalRoot, {x = i * 2}), mesh = newNode(animalRoot, {shader = "dirt"})}
end
overlapSphere = function(_, _, _, _, callback, target)
    for _, animal in ipairs(animals) do target[callback](target, animal.collision) end
end
getAnimalFromCollisionNode = function(n) return 1, n end
g_currentMission.husbandrySystem = {getClusterHusbandryById = function()
    return {getPlaceable = function() return barn end,
        getClusterByAnimalId = function() return {getSubTypeIndex = function() return 1 end} end}
end}
g_currentModDirectory = "Farm_Biosecurity/"
dofile("Farm_Biosecurity/scripts/AgriSystemsBarnVisuals.lua")
local V, W = AgriSystemsBarnVisuals, AgriSystemsBarnWorld
V:loadMap()
local function show(dirt)
    barnSpec.state.hygiene = bio.Hygiene.setLoad(barnSpec.state.hygiene, "barn", dirt, 0)
    W:update(10000)
    V:update(10000)
    local count = 0
    for _, node in ipairs(nodes) do if node.isPatch and node.visible and not node.deleted then count = count + 1 end end
    return count
end
assert(show(0) == 0 and nodes[wall].dirt == 0, "clean barn looks dirty")
barnSpec.state.groups.COW_HOLSTEIN.animals[1].dirt, barnSpec.state.groups.COW_HOLSTEIN.animals[2].dirt = 0.9, 0.2
local half = show(0.5)
assert(half == W.getNumPatches(0.5) and half > 5, "wrong number of patches")
assert(nodes[wall].dirt == 0.5, "dirt is invisible")
assert(nodes[animals[1].mesh].dirt == 0.9 and nodes[animals[2].mesh].dirt == 0.2, "animals are not dirty one by one")
assert(show(1) == W.getNumPatches(1))
assert(show(0.05) == 0, "patches stay after cleaning")

-- Cleaning by hand: brush, high-pressure washer and shovel, on the server at most twice per second.
barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease = {}
barnSpec.state = bio.Simulation.validateState(barnSpec.state)
local nativeBrush, nativeWash, texts = 0, 0, {}
HandToolHorseBrush = {onUpdate = function() nativeBrush = nativeBrush + 1 end}
HandToolHPWLance = {onUpdate = function() nativeWash = nativeWash + 1 end}
g_soundManager = {getIsSamplePlaying = function() return false end, playSample = noop, stopSample = noop}
g_inputBinding = {setActionEventText = function(_, _, text) texts[#texts + 1] = text end, setActionEventActive = noop}
setTranslation, g_server, g_time = noop, {}, 1000
localDirectionToWorld = function() return 0, 0, 1 end
dofile("Farm_Biosecurity/scripts/AgriSystemsHandTools.lua")
AgriSystemsHandTools:loadMap()
AgriSystemsHandTools:loadMap()
local target = animals[1].collision
local player = {isOwner = true, farmId = 1, targeter = {getClosestTargetedNodeFromType = function() return target end}}
local function getCow(index) return barnSpec.state.groups.COW_HOLSTEIN.animals[index].dirt end
local function use(class, spec, times)
    local tool = {getCarryingPlayer = function() return player end, raiseDirtyFlags = noop,
        spec_horseBrush = spec, spec_highPressureWasherLance = spec}
    for _ = 1, times do
        g_time = g_time + 500
        class.onUpdate(tool, 500)
    end
end
local brush = {samples = {}, brushNode = 1, originalPos = {0, 0, 0}, isCleaning = false}
use(HandToolHorseBrush, brush, 3)
assert(getCow(1) == 0.9 and nativeBrush == 0 and #texts == 3, "brush cleans without the button")
brush.isCleaning = true
use(HandToolHorseBrush, brush, 3)
V:update(1)
assert(math.abs(getCow(1) - 0.78) < 0.001 and getCow(2) == 0.2 and nodes[animals[1].mesh].dirt == getCow(1), "brush")
assert(not H.requestAgriSystemsBiosecurityAction(barn, "brushAnimal", "COW_HOLSTEIN", nil, 1), "faster than possible")
player.farmId = 2
use(HandToolHorseBrush, brush, 1)
assert(math.abs(getCow(1) - 0.78) < 0.001 and nativeBrush == 1, "foreign animals can be brushed")
player.farmId, target = 1, nil
use(HandToolHorseBrush, brush, 1)
assert(nativeBrush == 2, "horses lost their brush")
local lance, hitNode, hitX = {isActivated = true, raycastNode = 1, washDistance = 10}, animals[2].collision, 0
local floorRay = raycastClosest
raycastClosest = function(x, y, z, _, _, _, _, callback, object) object[callback](object, hitNode, hitX, 0, 0, 1, 0, 1, 0) end
use(HandToolHPWLance, lance, 1)
assert(math.abs(getCow(2) - 0.12) < 0.001 and nativeWash == 1, "washer does not clean animals")
raycastClosest = floorRay
local before = show(1)
raycastClosest = function(x, y, z, _, _, _, _, callback, object) object[callback](object, hitNode, hitX, 0, 0, 1, 0, 1, 0) end
getAnimalFromCollisionNode = function(n) return n ~= world and 1 or 0, n end
hitNode, hitX = world, barnSpec.patches[3].x
local worked = V.barns[barn].patchNodes[barnSpec.patches[3].id]
use(HandToolHPWLance, lance, 4)
assert(math.abs(bio.Simulation.getBarn(barnSpec.state).dirt - 0.96) < 0.001, "washer does not clean the floor")
V:update(1)
assert(#barnSpec.patches < before and nodes[worked].deleted, "the cleaned patch stays")
g_localPlayer = {getCurrentVehicle = function() return {getLastSpeed = function() return 5 end, rootVehicle = {childVehicles = {
    {}, {spec_shovel = {shovelNodes = {{node = newNode(nil, {x = barnSpec.patches[1].x})}}}}}}} end}
g_currentMission.getFarmId = function() return 1 end
g_time = g_time + 500
AgriSystemsHandTools:update(500)
assert(math.abs(bio.Simulation.getBarn(barnSpec.state).dirt - 0.94) < 0.001, "shovel does not clean the floor")
-- Three cows leave three patches, each of them vanishes after a third of the work.
local allAnimals = animals
animals = {allAnimals[1], allAnimals[2], allAnimals[3]}
show(0)
raycastClosest = floorRay
assert(show(1) == 3)
raycastClosest = function(x, y, z, _, _, _, _, callback, object) object[callback](object, hitNode, hitX, 0, 0, 1, 0, 1, 0) end
hitX = barnSpec.patches[2].x
use(HandToolHPWLance, lance, 32)
W:update(10000)
assert(#barnSpec.patches == 2 and math.abs(bio.Simulation.getBarn(barnSpec.state).dirt - 0.7) < 0.03, "work without effect")
g_localPlayer = nil
AgriSystemsHandTools:update(500)
-- Multiplayer: another player sees the same dirty cows and the same patches as the server.
barnSpec.state.groups.COW_HOLSTEIN.animals[1].dirt, barnSpec.state.groups.COW_HOLSTEIN.animals[3].dirt = 0.9, 0.6
show(1)
H.onWriteUpdateStream(barn, 0, connectionToClient, 1)
H.onReadUpdateStream(clientBarn, 0, 0, connectionToServer)
assert(#stream == 0 and #clientBarnSpec.patches == #barnSpec.patches and #barnSpec.patches == 3)
for i, patch in ipairs(barnSpec.patches) do
    for name, value in pairs(patch) do assert(clientBarnSpec.patches[i][name] == value, "other patch: " .. name) end
end
-- The other machine created its animals in another order, so its engine ids differ.
local serverAnimals, clientAnimals, visible = animals, {}, barn
for i = 1, 3 do
    clientAnimals[i] = {collision = newNode(world, {x = serverAnimals[4 - i].collision and nodes[serverAnimals[4 - i].collision].x + 0.3})}
end
g_currentMission.husbandrySystem.getClusterHusbandryById = function()
    return {getPlaceable = function() return visible end,
        getClusterByAnimalId = function() return {getSubTypeIndex = function() return 1 end} end}
end
clientBarn.rootNode = newNode(world)
local function dirtByPlace(place)
    local result = {}
    for _, animal in ipairs(W:scan(place)) do
        result[math.floor(nodes[animal.node].x)] = math.floor(W.getAnimalState(animal).dirt * 10 + 0.5)
    end
    return string.format("%s %s %s", tostring(result[2]), tostring(result[4]), tostring(result[6]))
end
local serverView = dirtByPlace(barn)
visible, animals = clientBarn, clientAnimals
assert(dirtByPlace(clientBarn) ~= serverView, "test is pointless")
-- Question and answer over the network.
NetworkUtil = {writeNodeObject = noop, readNodeObject = noop}
local function transfer(event, receiver, connection)
    event:writeStream(0, connection)
    NetworkUtil.readNodeObject = function() return receiver end
    AgriSystemsBarnAnimalsEvent.emptyNew():readStream(0, connection)
    assert(#stream == 0, "event mismatch")
end
local answer
visible, animals = barn, serverAnimals
transfer(AgriSystemsBarnAnimalsEvent.new(clientBarn), barn, {getIsServer = function() return false end,
    sendEvent = function(_, event) answer = event end})
assert(#answer.places == 3)
visible, animals = clientBarn, clientAnimals
transfer(answer, clientBarn, connectionToServer)
assert(dirtByPlace(clientBarn) == serverView, "players see different animals dirty")
-- Animals at other places: keep the numbers instead of mixing them up.
local slotsBefore = clientBarnSpec.slots
for _, place in ipairs(answer.places) do place.x = place.x + 50 end
W:applyPlaces(clientBarn, answer.places)
assert(clientBarnSpec.slots[clientAnimals[1].collision] == slotsBefore[clientAnimals[1].collision])
visible, animals = barn, serverAnimals

-- Work on the floor sends its place.
local sentEvent = AgriSystemsBiosecurityActionEvent.new(barn, "washFloor", nil, nil, 3.5, -2)
sentEvent:writeStream(0)
local receivedEvent = AgriSystemsBiosecurityActionEvent.emptyNew()
receivedEvent.run = noop
receivedEvent:readStream(0)
assert(#stream == 0 and receivedEvent.x == 3.5 and receivedEvent.z == -2)

-- The barn log survives save and stream.
barnSpec.state = bio.Simulation.runAction(barnSpec.state, "trackGerms", nil, barnSpec.clockHours, bio.CONFIG)
saved = {}
H.saveToXMLFile(barn, newXml(saved, true), saveKey .. "." .. bioName)
local _, again = newBarn(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(#again.state.log == #barnSpec.state.log and #again.state.log > 0)
H.onWriteStream(barn, 0, connectionToClient)
H.onReadStream(clientBarn, 0, connectionToServer)
assert(#stream == 0 and clientBarnSpec.state.log[1].name == barnSpec.state.log[1].name)
assert(again.state.log[1].cost == barnSpec.state.log[1].cost and clientBarnSpec.state.log[1].cost == barnSpec.state.log[1].cost)
-- The log view names its own columns, also for a barn without animals.
g_currentMission.placeableSystem.placeables = {barn}
page.selectedHusbandry, page.showLog = barn, true
page:refresh()
assert(page.txtHeadName.text == "agsBio_column_time" and page.txtStatus1.text ~= "")
local animalsBefore = barnSpec.state
barnSpec.state = bio.Simulation.createState()
barnSpec.state.log, page.showLog = animalsBefore.log, false
page:refresh()
assert(page.showLog and page.txtHeadStatus.text == "agsBio_column_event" and page.txtStatus1.text ~= "")
barnSpec.state, page.showLog = animalsBefore, false
page:refresh()
assert(page.txtHeadName.text == "agsBio_column_group")
g_currentMission.money = 940

-- Boots carry germs from a sick barn to the next one unless they are disinfected.
dofile("Farm_Biosecurity/scripts/AgriSystemsBoots.lua")
local Boots = AgriSystemsBoots
local sickState = barnSpec.state
sickState = bio.DebugValues.set(sickState, "sickShare", "COW_HOLSTEIN", 1, 0, bio.CONFIG)
local clean = bio.Simulation.createState()
clean.groups = {COW_HOLSTEIN = {numAnimals = 1, animals = {{}}}}
local function place(state, x)
    local node = newNode(nil, {x = x})
    return {rootNode = node, getOwnerFarmId = function() return 1 end,
        spec_agriSystemsBiosecurity = {state = bio.Simulation.validateState(state)}}, {animals = {{node = node}}}
end
local sickBarn, sickData = place(sickState, 0)
local cleanBarn, cleanData = place(clean, 100)
V.barns = {[sickBarn] = sickData, [cleanBarn] = cleanData}
local sentTo = {}
local send = AgriSystemsBiosecurityActionEvent.sendEvent
AgriSystemsBiosecurityActionEvent.sendEvent = function(target, name) sentTo[#sentTo + 1] = {target, name} end
g_currentMission.activatableObjectsSystem = {addActivatable = function(self, o) self.object = o end,
    removeActivatable = function(self) self.object = nil end}
g_currentMission.showBlinkingWarning = noop
local at = 0
g_client, g_time = {}, 1000
g_localPlayer = {getIsInVehicle = function() return false end, getPosition = function() return at, 0, 0 end}
local function walk(x) at = x; Boots:update(1000) end
walk(0)
assert(Boots.source == sickBarn and g_currentMission.activatableObjectsSystem.object == nil)
walk(80)
assert(g_currentMission.activatableObjectsSystem.object == Boots, "no chance to disinfect")
Boots:run()
walk(100)
assert(#sentTo == 0 and g_currentMission.activatableObjectsSystem.object == nil, "clean boots carry germs")
walk(0)
walk(100)
assert(#sentTo == 1 and sentTo[1][1] == cleanBarn and sentTo[1][2] == "trackGerms", "germs not carried")
local germs = bio.Simulation.runAction(clean, "trackGerms", nil, 0, bio.CONFIG)
assert(bio.Simulation.getBarn(germs).contamination > 0)
AgriSystemsBiosecurityActionEvent.sendEvent, g_localPlayer = send, nil
V.barns = {}

H.onDelete(barn)
assert(next(V.barns) == nil)
barnSpec.state.groups.COW_HOLSTEIN.animals[1].disease.status = "infectious"
local slot = V.getSign(barnSpec.state)
assert(slot == 4, "sick barn without symbol")
V:deleteMap()

-- Tuning: every value can be set to every offered level, survives a restart and can be reset.
g_server = {}
local store = {}
XMLFile = {
    create = function() store = {} return {setFloat = function(_, k, v) store[k] = tonumber(string.format("%.8g", v)) end, save = noop, delete = noop} end,
    load = function() return {getFloat = function(_, k, d) return store[k] or d end, delete = noop} end
}
function fileExists() return next(store) ~= nil end
function getUserProfileAppPath() return "profile/" end
function createFolder() end
for _, mod in ipairs({AgriSystemsSprayHygiene, AgriSystemsFarmBiosecurity}) do
    local Tuning = mod.Tuning
    mod.CONFIG = mod.Config.createDefaults()
    for index, entry in ipairs(Tuning.ENTRIES) do
        assert(Tuning.get(entry) == entry.default, "no value: " .. entry.id)
        local levels = Tuning.getLevels(entry)
        assert(#levels > 1, "nothing to choose: " .. entry.id)
        for state = 1, #levels do
            Tuning.choose(index, state)
            local texts, current = Tuning.getLevelTexts(index)
            assert(Tuning.get(entry) == levels[state] and texts[current] ~= nil, "level ignored: " .. entry.id)
            Tuning.choose(index, current)
            assert(Tuning.get(entry) == levels[state], "level not shown again: " .. entry.id)
        end
        local kept = Tuning.get(entry)
        mod.CONFIG = mod.Config.createDefaults()
        if entry[4] ~= nil then mod.TUNING[entry[3]] = entry.default end
        Tuning.apply()
        assert(Tuning.get(entry) == kept, "value forgotten: " .. entry.id)
        Tuning.choose(#Tuning.ENTRIES + 1, 2)
        assert(Tuning.get(entry) == entry.default and next(store) == nil, "reset failed: " .. entry.id)
    end
end
local nozzle = AgriSystemsSprayHygiene.NozzleModel
AgriSystemsSprayHygiene.TUNING.nozzleFirstFailure = 0
assert(nozzle.getFirstSymptom() == -12, "tuned nozzle value unused")
AgriSystemsSprayHygiene.TUNING.nozzleFirstFailure = 12
-- The menu pages offer the values after the states.
mod.CONFIG = mod.Config.createDefaults()
sprayPage.optDebugValue.state = 10
sprayPage:refresh()
assert(sprayPage.txtDebugValue.text == mod.Tuning.ENTRIES[1][1] and not sprayPage.optDebugLevel.disabled)
sprayPage.optDebugLevel.state = 1
sprayPage:onClickDebugLevel()
assert(mod.CONFIG.engineering.wearPerHour == 0, "spray menu ignores a value")
page.optDebugValue.state = #bio.DebugValues.TARGETS + 1
page:onClickDebugValue()
page.optDebugLevel.state = 1
page:onClickDebugLevel()
assert(bio.CONFIG.quarantine.durationHours == 1, "farm menu ignores a value")

-- Dedicated server: only an admin changes values, every client gets them.
local bioTuning, sent = bio.Tuning, nil
local function send(event, isFromServer) -- through the stream, as the engine does
    event:writeStream(1, {getIsServer = function() return not isFromServer end})
    local arrived = AgriSystemsBioTuningEvent.emptyNew()
    arrived:readStream(1, {getIsServer = function() return isFromServer end, user = sent,
        sendEvent = function(_, answer) sent = answer end})
end
local function user(isAdmin) return {getIsMasterUser = function() return isAdmin end} end
g_server = {broadcastEvent = function() end}
g_currentMission.userManager = {getUserByConnection = function(_, c) return c.user end}
bio.CONFIG = bio.Config.createDefaults()
local first = bioTuning.ENTRIES[1]
sent = user(false)
send(AgriSystemsBioTuningEvent.new({index = 1, value = 100}), false)
assert(bioTuning.get(first) == first.default, "a player who is no admin changes a value")
sent = user(true)
send(AgriSystemsBioTuningEvent.new({index = 1, value = 100}), false)
assert(bioTuning.get(first) == 100, "admin value ignored")
local barnCall
NetworkUtil = {writeNodeObject = function(_, o) barnCall = o end, readNodeObject = function() return barnCall end}
local target = {getIsSynchronized = function() return true end,
    setAgriSystemsDebugValue = function(self, name, group, value) self.got = name .. group .. value end}
sent = user(true)
send(AgriSystemsBioTuningEvent.new({object = target, name = "dirt", level = 11}), false)
assert(target.got == "dirt1", "admin state change lost")
-- The client asks and takes over the values of the server.
send(AgriSystemsBioTuningEvent.new(), false)
local answer = sent
answer:writeStream(1, {getIsServer = function() return false end})
bio.CONFIG = bio.Config.createDefaults()
AgriSystemsBioTuningEvent.emptyNew():readStream(1, {getIsServer = function() return true end})
assert(bioTuning.get(first) == 100, "client keeps the defaults")
g_server, g_currentMission.isMasterUser = nil, false
assert(not bioTuning.isAllowed())
g_currentMission.isMasterUser = true
assert(bioTuning.isAllowed(), "admin client locked out")

AgriSystemsBoots:update()
AgriSystemsNozzleService:update()

io.write("Engine stub tests: PASS\n")
