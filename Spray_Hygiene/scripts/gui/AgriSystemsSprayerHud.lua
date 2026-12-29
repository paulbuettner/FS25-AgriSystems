-- Small panel while driving a sprayer: condition, nozzles, residues and the most urgent hint.
AgriSystemsSprayerHud = {}

local Hud = AgriSystemsSprayerHud
local Mod = AgriSystemsSprayHygiene
local MOD_NAME = g_currentModName
local SEARCH_MS = 500
local WIDTH, ROW_HEIGHT, PADDING, TEXT_SIZE = 0.15, 0.022, 0.006, 0.0115
local RIGHT, TOP = 0.99, 0.62
local GOOD, MEDIUM, BAD = {0.25, 0.45, 0.02}, {0.85, 0.35, 0.02}, {0.6, 0.04, 0.02}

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
    if product ~= nil and Cleaning.getForeignResidue(spec.cleaning, product) >= 0.05 then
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

local function drawBar(x, y, width, share, color)
    local height = ROW_HEIGHT * 0.32
    drawFilledRect(x, y, width, height, 1, 1, 1, 0.08)
    if share > 0 then
        drawFilledRect(x, y, width * math.min(1, share), height, color[1], color[2], color[3], 0.9)
    end
end

local function getColor(quality)
    return quality >= 0.66 and GOOD or quality >= 0.33 and MEDIUM or BAD
end

function Hud:draw()
    local config, vehicle, spec = Mod.CONFIG, self.vehicle, self.spec
    if config == nil or config.enabled == false or not config.showHud or spec == nil
        or vehicle.isDeleted or g_gui:getIsGuiVisible() then
        return
    end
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
    local hint, hintColor, progress = Hud.getHint(vehicle, spec, self.drift or 0, self.hitsNeighbour)

    new2DLayer()
    local height = PADDING * 2 + ROW_HEIGHT * (#rows + (hint ~= nil and 1 or 0))
    local x, y = RIGHT - WIDTH, TOP - height
    drawFilledRect(x, y, WIDTH, height, 0.006, 0.008, 0.009, 0.6)
    drawFilledRect(x, TOP - 0.002, WIDTH, 0.002, GOOD[1], GOOD[2], GOOD[3], 1)

    local textSize = getCorrectTextSize(TEXT_SIZE)
    local left, right = x + PADDING, x + WIDTH - PADDING
    local rowY = TOP - PADDING - ROW_HEIGHT
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    for _, row in ipairs(rows) do
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(left, rowY + ROW_HEIGHT * 0.3, textSize, g_i18n:getText(row[1], MOD_NAME))
        setTextAlignment(RenderText.ALIGN_RIGHT)
        renderText(right, rowY + ROW_HEIGHT * 0.3, textSize, string.format("%d %%", math.floor(row[2] * 100 + 0.5)))
        drawBar(x + WIDTH * 0.45, rowY + ROW_HEIGHT * 0.33, WIDTH * 0.3, row[2], getColor(row[3]))
        rowY = rowY - ROW_HEIGHT
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    if hint ~= nil then
        drawFilledRect(x, y, WIDTH * (progress or 1), ROW_HEIGHT + PADDING * 0.5, hintColor[1], hintColor[2], hintColor[3], 0.45)
        renderText(left, rowY + ROW_HEIGHT * 0.2, textSize, hint)
    end
end

function Hud:deleteMap()
    self.vehicle, self.spec, self.hasSettings = nil, nil, nil
end

addModEventListener(Hud)
