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
FillType = {UNKNOWN = 1, WATER = 2, HERBICIDE = 3}
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
MessageType = {}
InputAction = {MENU_BACK = "back", MENU_ACTIVATE = "activate", MENU_EXTRA_1 = "extra1", MENU_EXTRA_2 = "extra2"}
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
for _, f in ipairs({"core/Config", "core/SprayerCondition", "core/SprayerCleaning", "core/SprayDrift",
    "core/FieldContamination", "core/StateStore", "AgriSystemsSprayHygiene", "vehicle/AgriSystemsSprayer", "events/AgriSystemsSettingsEvent",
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
    userManager = {getUserByConnection = function(_, c) return c.user end},
    getFarmId = function() return 1 end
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
mod.CONFIG.wearRateMultiplier, mod.CONFIG.wearEnabled = 2, false
AgriSystemsSettingsEvent.new():writeStream(0, connectionToClient)
mod.CONFIG = mod.Config.createDefaults()
AgriSystemsSettingsEvent.emptyNew():readStream(0, connectionToServer)
assert(#stream == 0 and mod.CONFIG.wearRateMultiplier == 2 and mod.CONFIG.wearEnabled == false, "settings not synchronized")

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
assert(sprayPage.txtCondition.text == "100,0 %" and sprayPage.barCondition.size[1] == 1)
assert(sprayPage.boxCleaning.visible and sprayPage.txtLines.text == "100,0 %")
local host = g_server
g_server, g_client = nil, {getServerConnection = function() return {sendEvent = noop} end}
sprayPage:onFrameOpen()
assert(sprayPage.optModEnabled.disabled and sprayPage.txtSettingsStatus.text == "ags_settings_host_only")
g_server, g_client = host, nil

-- Farm Biosecurity -----------------------------------------------------------
g_currentModName, g_currentModDirectory = "FS25_AgriSystems_FarmBiosecurity", "Farm_Biosecurity/"
for _, f in ipairs({"Config", "DiseaseModel", "Quarantine", "Hygiene", "BiosecurityScore", "Simulation"}) do
    dofile("Farm_Biosecurity/scripts/core/" .. f .. ".lua")
end
dofile("Farm_Biosecurity/scripts/AgriSystemsFarmBiosecurity.lua")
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
dofile("Farm_Biosecurity/scripts/events/AgriSystemsBiosecurityActionEvent.lua")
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
    return {{getSubTypeIndex = function() return 1 end, getNumAnimals = function() return count end}}
end
local function newBarn(isServer, savegame)
    local p = {isServer = isServer, clusters = herd(5), dirty = 0}
    function p:getNextDirtyFlag() return 1 end
    function p:raiseDirtyFlags() self.dirty = self.dirty + 1 end
    function p:getClusters() return self.clusters end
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
g_currentMission.money = 100
assert(not H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, nil), "cleaning without funds")
assert(bio.Simulation.getBarn(barnSpec.state).dirt > 0)
g_currentMission.money = 1000
assert(not H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, connection(8)), "foreign farm accepted")
assert(H.requestAgriSystemsBiosecurityAction(barn, "cleanBarn", nil, connection(7)))
assert(g_currentMission.money == 850)

-- Save and reload.
saved, saveKey = {}, "placeables.placeable(0)"
H.saveToXMLFile(barn, newXml(saved, true), saveKey .. "." .. bioName)
local loaded, loadedSpec = newBarn(true, {xmlFile = newXml(saved, true), key = saveKey})
assert(loadedSpec.clockHours == 1 and loadedSpec.state.groups.COW_HOLSTEIN.quarantine.active, "state not restored")
H.onHusbandryAnimalsUpdate(loaded, loaded.clusters)
assert(loadedSpec.state.groups.COW_HOLSTEIN.numAnimals == 5)
loaded.clusters = {}
H.onHourChanged(loaded, 2)
assert(loadedSpec.state.groups.COW_HOLSTEIN == nil, "sold cohort stays")

-- Mod added to a running game: existing animals are no arrivals.
local old, oldSpec = newBarn(true, {xmlFile = newXml({}, true), key = saveKey})
H.onHusbandryAnimalsUpdate(old, old.clusters)
assert(oldSpec.state.groups.COW_HOLSTEIN.quarantine == nil, "existing stock put into quarantine")

-- Initial and incremental streams.
local clientBarn, clientBarnSpec = newBarn(false)
H.onWriteStream(barn, 0, connectionToClient)
H.onReadStream(clientBarn, 0, connectionToServer)
assert(#stream == 0 and clientBarnSpec.state.groups.COW_HOLSTEIN.quarantine.active)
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
page.buttons[4].callback()
assert(barnSpec.state.groups.COW_HOLSTEIN.quarantine.releaseRequested)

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
    dofile(folder .. "/scripts/gui/" .. guiScript .. ".lua")
    _G[guiScript]:loadMap()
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

io.write("Engine stub tests: PASS\n")
