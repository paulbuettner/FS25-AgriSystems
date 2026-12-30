-- Test help, remove together with the debug options before the release: every balance value can be
-- changed on the menu page. Kept in modSettings/<mod>/tuning.xml, for all savegames.
-- Host and admins change them; the server sends its values to all players.
AgriSystemsFarmBiosecurity.Tuning = {}

local Mod = AgriSystemsFarmBiosecurity
local Tuning = Mod.Tuning
Tuning.ENTRIES = {
    {"Quarantäne: Dauer (h)", "quarantine", "durationHours"},
    {"Quarantäne: nötige Sauberkeit (0-1)", "quarantine", "hygieneThreshold"},
    {"Quarantäne: Restübertragung (0-1)", "quarantine", "transmissionFactor"},
    {"Krankheit: Risiko bei Zukauf (0-1)", "disease", "arrivalRisk"},
    {"Krankheit: Grundrisiko", "disease", "baseRate"},
    {"Krankheit: Risiko durch Schmutz", "disease", "dirtInfectionRate"},
    {"Krankheit: Keimausstoß je Stunde", "disease", "sheddingPerHour"},
    {"Krankheit: Immunität (h)", "disease", "immunityHours"},
    {"Kein Ertrag ab Schweregrad", "disease", "noOutputSeverity"},
    {"Kein Nachwuchs ab Schweregrad", "disease", "breedingStopSeverity"},
    {"Tiere: Schmutz je Stunde", "animals", "dirtPerHour"},
    {"Bürsten: Wirkung", "care", "brushAnimal"},
    {"Tier waschen: Wirkung", "care", "washAnimal"},
    {"Boden waschen: Wirkung", "care", "washFloor"},
    {"Boden schieben: Wirkung", "care", "scrapeFloor"},
    {"Stall: Schmutz je Stunde", "hygiene", "dirtPerHour"},
    {"Voller Stall: Schmutz je Stunde", "hygiene", "dirtPerHourFullBarn"},
    {"Voller Stall ab Tieren", "hygiene", "fullBarnAnimals"},
    {"Keime: Abbau je Stunde", "hygiene", "contaminationDecay"},
    {"Stallreinigung: Wirkung (0-1)", "hygiene", "dirtRemoval"},
    {"Keime je Stiefelpaar", "hygiene", "bootContamination"},
    {"Desinfektion: Wirkung (0-1)", "hygiene", "disinfectionEffectiveness"},
    {"Desinfektion: max. Schmutz (0-1)", "hygiene", "requiredDirtThreshold"},
    {"Desinfektion: Einwirkzeit (h)", "hygiene", "contactHours"},
    {"Stall gilt als schmutzig ab (0-1)", "hygiene", "dirtyThreshold"},
    {"Kosten: Stallreinigung", "costs", "cleanBarn"},
    {"Kosten: Tierwäsche je Tier", "costs", "washHerd"},
    {"Kosten: Desinfektion", "costs", "disinfectBarn"},
    {"Kosten: Behandlung je Tier", "costs", "treatGroup"},
    {"Kosten: Untersuchung", "costs", "examineGroup"},
    {"Punktzahl: Gewicht Quarantäne", "scoreWeights", "quarantine"},
    {"Punktzahl: Gewicht Gesundheit", "scoreWeights", "disease"},
    {"Punktzahl: Gewicht Stallhygiene", "scoreWeights", "barnHygiene"},
    {"Atemwege: Inkubation (h)", "", "respiratoryIncubationHours", 1, 100000},
    {"Atemwege: ansteckend (h)", "", "respiratoryInfectiousHours", 1, 100000},
    {"Atemwege: Erholung (h)", "", "respiratoryRecoveryHours", 1, 100000},
    {"Atemwege: Ansteckungskraft (0-1)", "", "respiratoryInfectiousness", 0, 1},
    {"Atemwege: Schweregrad (0-1)", "", "respiratorySeverity", 0, 1},
    {"Verdauung: Inkubation (h)", "", "digestiveIncubationHours", 1, 100000},
    {"Verdauung: ansteckend (h)", "", "digestiveInfectiousHours", 1, 100000},
    {"Verdauung: Erholung (h)", "", "digestiveRecoveryHours", 1, 100000},
    {"Verdauung: Ansteckungskraft (0-1)", "", "digestiveInfectiousness", 0, 1},
    {"Verdauung: Schweregrad (0-1)", "", "digestiveSeverity", 0, 1},
    {"Allgemein: Inkubation (h)", "", "genericIncubationHours", 1, 100000},
    {"Allgemein: ansteckend (h)", "", "genericInfectiousHours", 1, 100000},
    {"Allgemein: Erholung (h)", "", "genericRecoveryHours", 1, 100000},
    {"Allgemein: Ansteckungskraft (0-1)", "", "genericInfectiousness", 0, 1},
    {"Allgemein: Schweregrad (0-1)", "", "genericSeverity", 0, 1},
    {"Ansteckung im sauberen Stall (0-1)", "", "cleanInfectionShare", 0, 1},
    {"Tiere verschmutzen: Grundtempo", "", "animalDirtBase", 0, 100},
    {"Tiere verschmutzen: Zuschlag Stallschmutz", "", "animalDirtFromBarn", 0, 100},
    {"Verlassene Gruppe merken (h)", "", "maxAwayHours", 1, 100000},
    {"Schild schmutzige Tiere ab (0-1)", "", "dirtyAnimal", 0, 1},
    {"Stiefel nehmen Keime auf ab (0-1)", "", "germyBarn", 0, 1},
    {"Stiefel bleiben verkeimt (ms)", "", "germyBootsMs", 0, 100000000},
}

-- Factors of the default; a value whose default is 0 gets the fixed steps instead.
local FACTORS = {0, 0.1, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3, 5, 10, 20, 50, 100}
local ZERO_STEPS = {0, 1, 5, 10, 25, 50, 100, 250, 500, 1000}

-- {label, section, key} for a config value, plus {minimum, maximum} for a fixed value.
for _, entry in ipairs(Tuning.ENTRIES) do
    entry.id = (entry[4] ~= nil and "fixed" or entry[2]) .. "." .. entry[3]
    if entry[4] == nil then
        entry.default = Mod.Config.createDefaults()[entry[2]][entry[3]]
    else
        entry.default = Mod.TUNING[entry[3]]
    end
end

local function getTable(entry)
    if entry[4] ~= nil then return Mod.TUNING end
    return Mod.CONFIG[entry[2]]
end

local function clamp(entry, value)
    if entry[4] ~= nil then return math.max(entry[4], math.min(entry[5], value)) end
    -- The config knows its own ranges.
    return Mod.Config.validate({[entry[2]] = {[entry[3]] = value}})[entry[2]][entry[3]]
end

-- The file keeps single precision floats, so compare and store six digits.
local function round(value)
    return tonumber(string.format("%.6g", value))
end

function Tuning.get(entry)
    return getTable(entry)[entry[3]]
end

function Tuning.getLevels(entry)
    local levels, seen = {}, {}
    local function add(value)
        value = round(clamp(entry, value))
        if not seen[value] then
            seen[value] = true
            table.insert(levels, value)
        end
    end
    for _, step in ipairs(entry.default == 0 and ZERO_STEPS or FACTORS) do
        add(entry.default == 0 and step or entry.default * step)
    end
    add(entry.default)
    add(Tuning.get(entry)) -- a value written into the file by hand
    table.sort(levels)
    return levels
end

local function getFile()
    if getUserProfileAppPath == nil then return nil end
    return getUserProfileAppPath() .. "modSettings/" .. Mod.MOD_NAME .. "/", "tuning.xml"
end

-- Only changed values are written, so new defaults of an update still arrive.
function Tuning.save()
    local folder, name = getFile()
    if folder == nil then return end
    createFolder(getUserProfileAppPath() .. "modSettings/")
    createFolder(folder)
    local xmlFile = XMLFile.create("AgriSystemsTuning", folder .. name, "tuning")
    if xmlFile == nil then return end
    for _, entry in ipairs(Tuning.ENTRIES) do
        if Tuning.get(entry) ~= entry.default then
            xmlFile:setFloat("tuning." .. entry.id .. "#value", Tuning.get(entry))
        end
    end
    xmlFile:save()
    xmlFile:delete()
end

function Tuning.apply()
    local folder, name = getFile()
    if not Mod.DEBUG or Mod.CONFIG == nil or folder == nil or not fileExists(folder .. name) then return end
    local xmlFile = XMLFile.load("AgriSystemsTuning", folder .. name)
    if xmlFile == nil then return end
    for _, entry in ipairs(Tuning.ENTRIES) do
        local value = xmlFile:getFloat("tuning." .. entry.id .. "#value", entry.default)
        if value ~= entry.default then getTable(entry)[entry[3]] = round(clamp(entry, value)) end
    end
    xmlFile:delete()
end

-- Whether this player may change values.
function Tuning.isAllowed()
    return g_server ~= nil or (g_currentMission ~= nil and g_currentMission.isMasterUser == true)
end

-- Server side. getIsMasterUser is not in the GDN documentation, published mods use it the same way.
function Tuning.isAdmin(connection)
    if connection == nil then return true end
    local user = g_currentMission.userManager:getUserByConnection(connection)
    return user ~= nil and user:getIsMasterUser() == true
end

-- Server: index behind the last entry resets all. Everybody gets the new values.
function Tuning.set(index, value)
    if not Mod.DEBUG or Mod.CONFIG == nil then return end
    local entry = Tuning.ENTRIES[index]
    if entry ~= nil and value == value then -- not NaN
        getTable(entry)[entry[3]] = round(clamp(entry, value))
    elseif index == #Tuning.ENTRIES + 1 then
        for _, each in ipairs(Tuning.ENTRIES) do getTable(each)[each[3]] = each.default end
    end
    Tuning.save()
    if g_server ~= nil and g_server.broadcastEvent ~= nil then g_server:broadcastEvent(AgriSystemsBioTuningEvent.new()) end
end

-- Client: the values of the server, also again after something rebuilt the config.
function Tuning.receive(values)
    Tuning.received = values or Tuning.received
    if Tuning.received == nil or Mod.CONFIG == nil then return end
    for index, entry in ipairs(Tuning.ENTRIES) do
        local value = Tuning.received[index]
        if value ~= nil then getTable(entry)[entry[3]] = round(value) end
    end
end

function Tuning:loadMap()
    Tuning.asked, Tuning.received = false, nil
    Tuning.apply()
end

-- A joining client asks once.
function Tuning:update()
    if not Tuning.asked and Mod.DEBUG and g_server == nil and g_client ~= nil then
        Tuning.asked = true
        AgriSystemsBioTuningEvent.sendEvent(nil)
    end
end

-- Menu: the entries, followed by "reset all".
function Tuning.getNames()
    local names = {}
    for index, entry in ipairs(Tuning.ENTRIES) do names[index] = entry[1] end
    table.insert(names, "Alle Werte zurücksetzen")
    return names
end

function Tuning.getLevelTexts(index)
    local entry = Tuning.ENTRIES[index]
    if entry == nil then return {"< >", "Zurücksetzen", "Zurücksetzen"}, 1 end
    local texts, current = {}, 1
    for i, value in ipairs(Tuning.getLevels(entry)) do
        texts[i] = string.format(value == entry.default and "%.6g (Standard)" or "%.6g", value)
        if value == Tuning.get(entry) then current = i end
    end
    return texts, current
end

function Tuning.choose(index, state)
    if not Tuning.isAllowed() or Mod.CONFIG == nil then return end
    local entry = Tuning.ENTRIES[index]
    if entry ~= nil then
        AgriSystemsBioTuningEvent.sendEvent({index = index, value = Tuning.getLevels(entry)[state]})
    elseif state > 1 then
        AgriSystemsBioTuningEvent.sendEvent({index = index, value = 0})
    end
end

if addModEventListener ~= nil then addModEventListener(Tuning) end
