-- Test help, remove together with the debug options before the release: every balance value can be
-- changed on the menu page. Kept in modSettings/<mod>/tuning.xml, for all savegames.
-- Host and admins change them; the server sends its values to all players.
AgriSystemsSprayHygiene.Tuning = {}

local Mod = AgriSystemsSprayHygiene
local Tuning = Mod.Tuning
Tuning.ENTRIES = {
    {"Verschleiß je Stunde", "engineering", "wearPerHour"},
    {"Verstopfung je Stunde", "engineering", "blockagePerHour"},
    {"Pumpenschaden je Stunde", "engineering", "damagePerHour"},
    {"Außenschmutz je Stunde", "engineering", "outsidePerHour"},
    {"Außenschaden je Stunde", "engineering", "outsideDamagePerHour"},
    {"Kosten je Düse", "engineering", "nozzleCost"},
    {"Rückstand Tank je Stunde", "residue", "tankPerHour"},
    {"Rückstand Leitungen je Stunde", "residue", "linesPerHour"},
    {"Rückstand Filter je Stunde", "residue", "filtersPerHour"},
    {"Abdrift-Entschädigung je m²", "drift", "compensationPerSquareMeter"},
    {"Wasserpreis je Liter", "cleaning", "waterCostPerLiter"},
    {"Tank spülen: Wirkung (0-1)", "cleaning", "rinseEffectiveness"},
    {"Tank spülen: Dauer (ms)", "cleaning", "rinseTankDurationMs"},
    {"Tank spülen: Wasser (l)", "cleaning", "rinseTankWaterLiters"},
    {"Tank spülen: Mittelkosten", "cleaning", "rinseTankAgentCost"},
    {"Leitungen spülen: Wirkung (0-1)", "cleaning", "flushEffectiveness"},
    {"Leitungen spülen: Dauer (ms)", "cleaning", "flushLinesDurationMs"},
    {"Leitungen spülen: Wasser (l)", "cleaning", "flushLinesWaterLiters"},
    {"Leitungen spülen: Mittelkosten", "cleaning", "flushLinesAgentCost"},
    {"Filter reinigen: Wirkung (0-1)", "cleaning", "filterEffectiveness"},
    {"Filter reinigen: Dauer (ms)", "cleaning", "cleanFiltersDurationMs"},
    {"Filter reinigen: Wasser (l)", "cleaning", "cleanFiltersWaterLiters"},
    {"Filter reinigen: Mittelkosten", "cleaning", "cleanFiltersAgentCost"},
    {"Abdrift ab Wind (m/s)", "", "driftCalmMps", 0, 100},
    {"Abdrift je m/s (m)", "", "driftMetersPerMps", 0, 50},
    {"Abdrift maximal (m)", "", "driftMaxOffset", 0, 100},
    {"Abdrift-Rechnung ab (€)", "", "driftBillStep", 1, 100000},
    {"Erste Düse fällt aus ab (%)", "", "nozzleFirstFailure", 0, 100},
    {"Letzte Düse fällt aus ab (%)", "", "nozzleLastFailure", 0, 100},
    {"Düsen stottern vorher (%)", "", "nozzleSputterRange", 0.1, 100},
    {"Stotter-Takt (ms)", "", "nozzleSputterPeriodMs", 100, 100000},
    {"Kalibrierverlust je Verschleiß", "", "calibrationLossFactor", 0, 10},
    {"Außenschaden ab Schmutz (%)", "", "outsideDamageFrom", 0, 100},
    {"Pumpenschaden ab Verstopfung (%)", "", "blockageDamageFrom", 0, 100},
    {"Spülen bis Tankfüllung (0-1)", "", "flushMaxFill", 0, 1},
    {"Fremdmittel-Warnung ab (0-1)", "", "foreignWarning", 0, 3},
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
    if g_server ~= nil and g_server.broadcastEvent ~= nil then g_server:broadcastEvent(AgriSystemsSprayTuningEvent.new()) end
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
        AgriSystemsSprayTuningEvent.sendEvent(nil)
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
        AgriSystemsSprayTuningEvent.sendEvent({index = index, value = Tuning.getLevels(entry)[state]})
    elseif state > 1 then
        AgriSystemsSprayTuningEvent.sendEvent({index = index, value = 0})
    end
end

if addModEventListener ~= nil then addModEventListener(Tuning) end
