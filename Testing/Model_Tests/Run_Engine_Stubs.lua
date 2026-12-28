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
MoneyType = {VEHICLE_RUNNING_COSTS = 1}
MessageType = {}
InputAction = {}
TabbedMenuFrameElement = {}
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
    return {__index = members}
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
for _, f in ipairs({"core/Config", "core/SprayerCondition", "core/SprayerCleaning", "core/SprayDrift",
    "core/FieldContamination", "core/StateStore", "AgriSystemsSprayHygiene", "vehicle/AgriSystemsSprayer",
    "gui/AgriSystemsSprayHygieneMenuPage"}) do
    dofile("Spray_Hygiene/scripts/" .. f .. ".lua")
end
assert(rawget(_G, "Page_mt") == nil, "menu page leaks a global")

local mod = AgriSystemsSprayHygiene
g_currentMission = {
    missionInfo = {savegameDirectory = "save1"},
    money = 1000,
    getMoney = function(self) return self.money end,
    addMoney = function(self, v) self.money = self.money + v end,
    userManager = {getUserByConnection = function(_, c) return c.user end}
}
g_farmManager = {
    updateFarmStats = noop,
    getFarmByUserId = function(_, id) return {farmId = id == 7 and 1 or 2} end
}

-- Settings survive save and reload.
mod:loadMap()
mod.CONFIG.wearEnabled = false
mod.CONFIG.wearRateMultiplier = 2.5
FSCareerMissionInfo.saveToXMLFile(g_currentMission.missionInfo)
mod:deleteMap()
mod:loadMap()
assert(mod.CONFIG.wearEnabled == false and mod.CONFIG.wearRateMultiplier == 2.5, "settings not restored")

local Spec = AgriSystemsSprayer
local specKey = "spec_" .. g_currentModName .. ".agriSystemsSprayer"
local function newSprayer(isServer, savegame)
    local v = {isServer = isServer, spec_sprayer = {workAreaParameters = {}}, active = 0}
    function v:getOwnerFarmId() return 1 end
    function v:getNextDirtyFlag() return 1 end
    function v:raiseDirtyFlags() end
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
local saved, saveKey = {}, "vehicles.vehicle(0)"
Spec.saveToXMLFile(vehicle, newXml(saved, true), saveKey .. "." .. g_currentModName .. ".agriSystemsSprayer")
local _, reloaded = newSprayer(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(reloaded.cleaning.activeAction ~= nil, "active cleaning lost on save")

local client, clientSpec = newSprayer(false)
Spec.onWriteStream(vehicle, 0)
Spec.onReadStream(client, 0)
assert(#stream == 0, "sprayer stream not fully consumed")
assert(clientSpec.cleaning.activeAction.name == "rinseTank")

-- Farm Biosecurity -----------------------------------------------------------
g_currentModName, g_currentModDirectory = "FS25_AgriSystems_FarmBiosecurity", "Farm_Biosecurity/"
for _, f in ipairs({"Config", "DiseaseModel", "Quarantine", "Hygiene", "BiosecurityScore", "StateStore"}) do
    dofile("Farm_Biosecurity/scripts/core/" .. f .. ".lua")
end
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
dofile("Farm_Biosecurity/scripts/register.lua")
dofile("Farm_Biosecurity/scripts/AgriSystemsFarmBiosecurity.lua")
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

local listeners = {listeners = {}}
H.registerEventListeners(listeners)
assert(listeners.listeners.onDelete, "onDelete not registered")

g_currentMission.animalSystem = {getSubTypeByIndex = function(_, i)
    return ({{name = "COW_HOLSTEIN", typeIndex = 1, subTypeIndex = 1}})[i]
end}
local function newBarn(isServer, uniqueId, savegame)
    local p = {isServer = isServer, getUniqueId = function() return uniqueId end}
    H.onLoad(p, savegame)
    H.onFinalizePlacement(p)
    return p
end
bio:loadMap()
local barn = newBarn(true, "placeable-1")
H.onHusbandryAnimalsUpdate(barn, {{getSubTypeIndex = function() return 1 end, getNumAnimals = function() return 5 end}})
H.onHourChanged(barn, 1)
assert(bio.STATE_STORE:getGroup("placeable-1", "COW_HOLSTEIN") ~= nil, "no cohort created")

saved, saveKey = {}, "placeables.placeable(0)"
H.saveToXMLFile(barn, newXml(saved, true), saveKey .. "." .. bioName)
H.onWriteStream(barn, 0)
H.onDelete(barn)
assert(bio.STATE_STORE:getHusbandryState("placeable-1") == nil, "sold barn stays in the store")

local loaded = newBarn(true, "placeable-1", {xmlFile = newXml(saved, true), key = saveKey})
assert(loaded.spec_agriSystemsBiosecurity.clockHours == 1, "clock not restored")
assert(bio.STATE_STORE:getGroup("placeable-1", "COW_HOLSTEIN") ~= nil, "cohort not restored")

-- Client: bought placeables have no uniqueId there.
bio:deleteMap()
g_server = nil
bio:loadMap()
H.onReadStream(newBarn(false, nil), 0)
assert(#stream == 0, "husbandry stream not fully consumed")
assert(bio.STATE_STORE:getGroup("placeable-1", "COW_HOLSTEIN") ~= nil, "client dropped the snapshot")

io.write("Engine stub tests: PASS\n")
