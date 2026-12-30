-- Small panel while driving a sprayer: condition, nozzles, residues and the most urgent hint.
AgriSystemsSprayerHud = {}

local Hud = AgriSystemsSprayerHud
local Mod = AgriSystemsSprayHygiene
local MOD_NAME = g_currentModName
local SEARCH_MS = 500
local WIDTH, ROW_HEIGHT, PADDING, TEXT_SIZE = 0.15, 0.022, 0.006, 0.0115
local MARGIN = 0.01
-- Choices of the menu: position in percent of the free screen, size as a factor on the UI scale.
Hud.POSITIONS, Hud.SIZES = {}, {0.75, 1, 1.25, 1.5, 1.75, 2}
for percent = 0, 100, 5 do table.insert(Hud.POSITIONS, percent / 100) end
local GOOD, MEDIUM, BAD = {0.25, 0.45, 0.02}, {0.85, 0.35, 0.02}, {0.6, 0.04, 0.02}
-- Own display of this player, not part of the savegame.
Hud.prefs = {x = 1, y = 0.6, size = 1}

local function getPrefsFolder()
    return getUserProfileAppPath ~= nil and getUserProfileAppPath() .. "modSettings/" .. MOD_NAME .. "/" or nil
end

local function clampPref(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

function Hud:loadMap()
    local folder = getPrefsFolder()
    if folder == nil or not fileExists(folder .. "hud.xml") then return end
    local xmlFile = XMLFile.load("AgriSystemsSprayerHud", folder .. "hud.xml")
    if xmlFile == nil then return end
    self.prefs.x = clampPref(xmlFile:getFloat("hud#x", self.prefs.x), 0, 1)
    self.prefs.y = clampPref(xmlFile:getFloat("hud#y", self.prefs.y), 0, 1)
    self.prefs.size = clampPref(xmlFile:getFloat("hud#size", self.prefs.size), self.SIZES[1], self.SIZES[#self.SIZES])
    xmlFile:delete()
end

function Hud:setPref(key, value)
    self.prefs[key] = value
    local folder = getPrefsFolder()
    if folder == nil then return end
    createFolder(getUserProfileAppPath() .. "modSettings/")
    createFolder(folder)
    local xmlFile = XMLFile.create("AgriSystemsSprayerHud", folder .. "hud.xml", "hud")
    if xmlFile == nil then return end
    for name, pref in pairs(self.prefs) do xmlFile:setFloat("hud#" .. name, pref) end
    xmlFile:save()
    xmlFile:delete()
end

function Hud:update(dt)
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 then return end
    self.timer = SEARCH_MS
    self.vehicle, self.spec = nil, nil
    -- A joining client asks once for the settings of the host.
    if not self.hasSettings and g_server == nil and g_client ~= nil then
        self.hasSettings = true
        AgriSystemsSettingsEvent.synchronize()
    end
    if g_currentMission ~= nil and g_client ~= nil then
        self.vehicle, self.spec = AgriSystemsSprayHygieneMenuPage.getCurrentSprayer()
        self.drift, self.hitsNeighbour = 0, false
        if self.vehicle ~= nil and AgriSystemsBoom.isLiquid(self.vehicle:getFillUnitFillType(self.vehicle:getSprayerFillUnitIndex())) then
            self.drift = select(3, AgriSystemsBoom.getDrift())
            self.hitsNeighbour = self.vehicle:getIsTurnedOn() and AgriSystemsBoom.getHitsNeighbour(self.vehicle)
        end
    end
    self:buildPanel()
end

-- Returns text, color and progress (nil without a running cleaning) for the last row.
-- drift: distance in meters that the wind moves the spray.
function Hud.getHint(vehicle, spec, drift, hitsNeighbour)
    local Cleaning = Mod.SprayerCleaning
    local active = spec.cleaning.activeAction
    if active ~= nil then
        local waiting = (active.name == "rinseTank" or active.name == "flushLines")
            and vehicle.getAgriSystemsPumpObstacle ~= nil and vehicle:getAgriSystemsPumpObstacle() or nil
        if waiting ~= nil then
            return g_i18n:getText(waiting, MOD_NAME), BAD, 1 - active.remainingMs / active.durationMs
        end
        return string.format(g_i18n:getText("ags_hud_cleaning", MOD_NAME), math.ceil(active.remainingMs / 1000)),
            GOOD, 1 - active.remainingMs / active.durationMs
    end
    local product = vehicle:getAgriSystemsProductClass()
    if product ~= nil and Cleaning.getForeignResidue(spec.cleaning, product) >= Mod.TUNING.foreignWarning then
        return g_i18n:getText("ags_hud_foreign_residue", MOD_NAME), BAD
    end
    if hitsNeighbour then return g_i18n:getText("ags_hud_neighbour", MOD_NAME), BAD end
    local blockage, replaced = Mod.SprayerCondition.getAverageBlockage(spec.condition) or 0, spec.condition.replacedNozzles
    local first, last = AgriSystemsBoom.getPlaces(vehicle)
    if Mod.NozzleModel.hasSymptoms(first, last, blockage, replaced) then
        local share = Mod.NozzleModel.getFailedShare(first, last, blockage, replaced)
        if share > 0 then
            return string.format(g_i18n:getText("ags_hud_nozzles_failed", MOD_NAME), math.ceil(share * 100)), BAD
        end
        return g_i18n:getText("ags_hud_nozzles_sputter", MOD_NAME), MEDIUM
    end
    if drift >= 0.5 then return string.format(g_i18n:getText("ags_hud_wind", MOD_NAME), drift), MEDIUM end
    if spec.condition.outside >= 50 then return g_i18n:getText("ags_hud_outside", MOD_NAME), MEDIUM end
    return nil
end

local function drawBar(x, y, width, height, share, color)
    drawFilledRect(x, y, width, height, 1, 1, 1, 0.08)
    if share > 0 then
        drawFilledRect(x, y, width * math.min(1, share), height, color[1], color[2], color[3], 0.9)
    end
end

local function getColor(quality)
    return quality >= 0.66 and GOOD or quality >= 0.33 and MEDIUM or BAD
end

function Hud:buildPanel()
    local spec = self.spec
    self.rows, self.hint = nil, nil
    if Mod.CONFIG == nil or spec == nil then return end
    local residue = 0
    for _, compartment in ipairs({"tank", "lines", "filters"}) do
        residue = math.max(residue, math.min(1, Mod.SprayerCleaning.getCompartmentResidue(spec.cleaning, compartment)))
    end
    local blockage = (Mod.SprayerCondition.getAverageBlockage(spec.condition) or 0) / 100
    local rows = {
        {"ags_hud_condition", spec.condition.condition / 100, spec.condition.condition / 100},
        {"ags_hud_blockage", blockage, 1 - blockage},
        {"ags_hud_residue", residue, 1 - residue}
    }
    for _, row in ipairs(rows) do
        row.label = g_i18n:getText(row[1], MOD_NAME)
        row.text = string.format("%d %%", math.floor(row[2] * 100 + 0.5))
    end
    self.rows = rows
    self.hint, self.hintColor, self.progress = Hud.getHint(self.vehicle, spec, self.drift or 0, self.hitsNeighbour)
    local uiScale = g_gameSettings ~= nil and g_gameSettings:getValue(GameSettings.SETTING.UI_SCALE) or 1
    self.scale = uiScale * self.prefs.size
end

function Hud:draw()
    local config, vehicle, rows = Mod.CONFIG, self.vehicle, self.rows
    if config == nil or config.enabled == false or not config.showHud or rows == nil
        or vehicle.isDeleted or g_gui:getIsGuiVisible() then
        return
    end

    new2DLayer()
    local scale = self.scale
    local width, rowHeight, padding = WIDTH * scale, ROW_HEIGHT * scale, PADDING * scale
    local height = padding * 2 + rowHeight * (#rows + (self.hint ~= nil and 1 or 0))
    local x = MARGIN + self.prefs.x * (1 - 2 * MARGIN - width)
    local y = MARGIN + self.prefs.y * (1 - 2 * MARGIN - height)
    local top = y + height
    drawFilledRect(x, y, width, height, 0.006, 0.008, 0.009, 0.6)
    drawFilledRect(x, top - 0.002 * scale, width, 0.002 * scale, GOOD[1], GOOD[2], GOOD[3], 1)

    local textSize = getCorrectTextSize(TEXT_SIZE * scale)
    local left, right = x + padding, x + width - padding
    local rowY = top - padding - rowHeight
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    for index = 1, #rows do
        local row = rows[index]
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(left, rowY + rowHeight * 0.3, textSize, row.label)
        setTextAlignment(RenderText.ALIGN_RIGHT)
        renderText(right, rowY + rowHeight * 0.3, textSize, row.text)
        drawBar(x + width * 0.45, rowY + rowHeight * 0.33, width * 0.3, rowHeight * 0.3, row[2], getColor(row[3]))
        rowY = rowY - rowHeight
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    if self.hint ~= nil then
        local color = self.hintColor
        drawFilledRect(x, y, width * (self.progress or 1), rowHeight + padding * 0.5, color[1], color[2], color[3], 0.45)
        renderText(left, rowY + rowHeight * 0.2, textSize, self.hint)
    end
end

function Hud:deleteMap()
    self.vehicle, self.spec, self.rows, self.hasSettings = nil, nil, nil, nil
end

addModEventListener(Hud)
