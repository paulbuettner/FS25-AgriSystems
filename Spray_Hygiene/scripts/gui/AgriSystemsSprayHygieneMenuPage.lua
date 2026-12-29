AgriSystemsSprayHygieneMenuPage = AgriSystemsSprayHygieneMenuPage or {}

local Page = AgriSystemsSprayHygieneMenuPage
Page.CLASS_NAME = "AgriSystemsSprayHygieneMenuPage"
Page.MENU_PAGE_NAME = "menuAgriSystemsSprayHygiene"
Page.SPRAYER_SPEC_TABLE = "spec_" .. (g_currentModName or "FS25_AgriSystems_SprayHygiene") .. ".agriSystemsSprayer"
Page._diagnosedVehicles = setmetatable({}, {__mode = "k"})
local Page_mt = Class(Page, TabbedMenuFrameElement)

-- Footer buttons, handled natively for mouse, keyboard and gamepad.
local CLEANING_BUTTONS = {
    {input = "MENU_ACTIVATE", action = "rinseTank", text = "ags_cleaning_rinse_tank"},
    {input = "MENU_EXTRA_1", action = "flushLines", text = "ags_cleaning_flush_lines"},
    {input = "MENU_EXTRA_2", action = "cleanFilters", text = "ags_cleaning_clean_filters"}
}
local FOREIGN_RESIDUE_WARNING = 0.05
local DEBUG_VALUES = {"condition", "calibration", "blockage", "tank", "lines", "filters", "outside", "foreign", "damage"}
local WEAR_RATE_VALUES = {0.5, 1.0, 1.5, 2.0, 2.5, 3.0}

function Page.new()
    local self = Page:superClass().new(nil, Page_mt)
    self.name = Page.MENU_PAGE_NAME
    self.btnBack = {inputAction = InputAction.MENU_BACK}
    self:setMenuButtonInfo({self.btnBack})
    return self
end

function Page:initialize()
    Page:superClass().initialize(self)
    self:refresh()
end

local function getConfig()
    return AgriSystemsSprayHygiene ~= nil and AgriSystemsSprayHygiene.CONFIG or nil
end

-- Setting an option again would disturb running input, so only do it on a change.
local function setOption(element, state)
    if element.state ~= state then element:setState(state) end
end

-- quality: 1 is good, 0 is bad. Colors are linear RGB.
local function setBar(element, share, quality)
    share = math.max(0, math.min(1, share or 0))
    element:setVisible(share > 0)
    element:setSize(element.parent.size[1] * share)
    if quality >= 0.66 then
        element:setImageColor(nil, 0.25, 0.45, 0.02, 0.28)
    elseif quality >= 0.33 then
        element:setImageColor(nil, 0.85, 0.35, 0.02, 0.28)
    else
        element:setImageColor(nil, 0.6, 0.04, 0.02, 0.28)
    end
end

local function getWearRateIndex(value)
    local bestIndex, bestDistance = 1, math.huge
    for index, rate in ipairs(WEAR_RATE_VALUES) do
        local distance = math.abs((tonumber(value) or 1) - rate)
        if distance < bestDistance then
            bestIndex, bestDistance = index, distance
        end
    end
    return bestIndex
end

function Page:refreshSettings()
    local c = getConfig()
    if c == nil then return end
    setOption(self.optModEnabled, c.enabled ~= false and 2 or 1)
    setOption(self.optWearEnabled, c.wearEnabled ~= false and 2 or 1)
    setOption(self.optCalibrationEnabled, c.calibrationEnabled ~= false and 2 or 1)
    setOption(self.optStrips, c.stripsEnabled ~= false and 2 or 1)
    setOption(self.optWindDrift, c.windDriftEnabled ~= false and 2 or 1)
    setOption(self.optWearRate, getWearRateIndex(c.wearRateMultiplier or 1))
end

function Page:changeSetting(key, value)
    local c = getConfig()
    if c == nil or g_server == nil then return end
    c[key] = value
    AgriSystemsSettingsEvent.synchronize()
end

function Page:onClickModEnabled()
    self:changeSetting("enabled", self.optModEnabled.state == 2)
end

function Page:onClickWearEnabled()
    self:changeSetting("wearEnabled", self.optWearEnabled.state == 2)
end

function Page:onClickCalibrationEnabled()
    self:changeSetting("calibrationEnabled", self.optCalibrationEnabled.state == 2)
end

function Page:onClickStrips()
    self:changeSetting("stripsEnabled", self.optStrips.state == 2)
end

function Page:onClickWindDrift()
    self:changeSetting("windDriftEnabled", self.optWindDrift.state == 2)
end

function Page:onClickWearRate()
    self:changeSetting("wearRateMultiplier", WEAR_RATE_VALUES[self.optWearRate.state] or 1)
end

function Page:onClickDebugValue()
    self:refresh()
end

function Page:onClickDebugLevel()
    local vehicle = self._lastSelectedSprayer
    if g_server == nil or vehicle == nil then return end
    vehicle:setAgriSystemsDebugValue(DEBUG_VALUES[self.optDebugValue.state], (self.optDebugLevel.state - 1) * 10)
    self:refresh()
end

-- Shows the current value of the sprayer in steps of ten.
function Page:refreshDebug(vehicle, spec)
    local isDisabled = g_server == nil or spec == nil
    if self._isDebugDisabled ~= isDisabled then
        self._isDebugDisabled = isDisabled
        self.optDebugValue:setDisabled(isDisabled)
        self.optDebugLevel:setDisabled(isDisabled)
    end
    if spec == nil then return end
    local name = DEBUG_VALUES[self.optDebugValue.state]
    local percent = spec.condition[name]
    if name == "blockage" then
        percent = AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(spec.condition) or 0
    elseif name == "damage" then
        percent = vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() * 100 or 0
    elseif name == "foreign" then
        percent = math.min(100, 100 * AgriSystemsSprayHygiene.SprayerCleaning.getForeignResidue(
            spec.cleaning, vehicle:getAgriSystemsProductClass() or "HERBICIDE"))
    elseif percent == nil then
        percent = math.min(100, AgriSystemsSprayHygiene.SprayerCleaning.getCompartmentResidue(spec.cleaning, name) * 100)
    end
    setOption(self.optDebugLevel, math.floor(percent / 10 + 0.5) + 1)
end

function Page:requestCleaningAction(actionName)
    local vehicle = self._lastSelectedSprayer
    if vehicle == nil or AgriSystemsCleaningActionEvent == nil then return end
    local obstacle = vehicle:getAgriSystemsCleaningObstacle(actionName)
    if obstacle ~= nil then
        InfoDialog.show(g_i18n:getText(obstacle))
        return
    end
    AgriSystemsCleaningActionEvent.sendEvent(vehicle, actionName)
end

-- The menu rebuilds its footer when marked dirty, so only do that on a change.
function Page:refreshCleaningButtons(spec)
    local model, config = AgriSystemsSprayHygiene.SprayerCleaning, getConfig()
    local buttons, signature = {self.btnBack}, ""
    for _, entry in ipairs(CLEANING_BUTTONS) do
        local cost = model.getActionCost(model.getActionDefinition(entry.action, config))
        table.insert(buttons, {
            inputAction = InputAction[entry.input],
            text = string.format("%s (%s)", g_i18n:getText(entry.text), g_i18n:formatMoney(cost, 0, true, true)),
            disabled = spec == nil, -- otherwise a click explains why it does not work
            callback = function() self:requestCleaningAction(entry.action) end
        })
        signature = signature .. tostring(spec == nil)
    end
    if signature ~= self._buttonSignature then
        self._buttonSignature = signature
        self:setMenuButtonInfo(buttons)
        self:setMenuButtonInfoDirty()
    end
end

local function formatPercent(value)
    if type(value) ~= "number" then return "-" end
    return string.format("%d %%", math.floor(value + 0.5))
end

-- percent is nil without a sprayer.
function Page:showValue(key, percent, highIsGood)
    local share = (percent or 0) / 100
    setBar(self["bar" .. key], share, highIsGood and share or 1 - share)
    self["txt" .. key]:setText(formatPercent(percent))
end

local function getControlledVehicle()
    local localPlayer = g_localPlayer
    if localPlayer ~= nil and type(localPlayer.getCurrentVehicle) == "function" then
        local vehicle = localPlayer:getCurrentVehicle()
        if vehicle ~= nil then return vehicle, "g_localPlayer:getCurrentVehicle" end
    end
    local mission = g_currentMission
    if mission ~= nil then
        if mission.controlledVehicle ~= nil then return mission.controlledVehicle, "mission.controlledVehicle" end
        local player = mission.player
        if player ~= nil then
            if player.currentVehicle ~= nil then return player.currentVehicle, "mission.player.currentVehicle" end
            if type(player.getCurrentVehicle) == "function" then
                local vehicle = player:getCurrentVehicle()
                if vehicle ~= nil then return vehicle, "mission.player:getCurrentVehicle" end
            end
        end
    end
    return nil, "none"
end

local function getAttachedImplements(vehicle)
    if vehicle == nil then return {} end
    if type(vehicle.getAttachedImplements) == "function" then
        local implements = vehicle:getAttachedImplements()
        if type(implements) == "table" then return implements end
    end
    if type(vehicle.attachedImplements) == "table" then return vehicle.attachedImplements end
    return {}
end

local function findAgriSystemsSprayer(vehicle, visited, depth)
    if vehicle == nil or depth > 8 or visited[vehicle] then return nil, nil end
    visited[vehicle] = true
    local spec = vehicle[Page.SPRAYER_SPEC_TABLE]
    local attachments = getAttachedImplements(vehicle)
    if not Page._diagnosedVehicles[vehicle] then
        Page._diagnosedVehicles[vehicle] = true
        local attachmentCount = 0
        for _ in pairs(attachments) do attachmentCount = attachmentCount + 1 end
        Logging.info(string.format(
            "[AgriSystems Spray & Hygiene][DIAG] menu scan: vehicle=%s typeName=%s agriSpec=%s nativeSprayerSpec=%s attachments=%d",
            tostring(vehicle.configFileName or vehicle.typeName or "unknown"),
            tostring(vehicle.typeName or "unknown"), tostring(spec ~= nil),
            tostring(vehicle.spec_sprayer ~= nil), attachmentCount
        ))
    end
    -- A slurry barrel hands the work over to its attached tool.
    local barrel = vehicle.spec_manureBarrel
    if spec ~= nil and (barrel == nil or barrel.attachedTool == nil) then return vehicle, spec end
    for _, attachment in pairs(attachments) do
        local implement = attachment ~= nil and (attachment.object or attachment) or nil
        if type(implement) == "table" or type(implement) == "userdata" then
            local foundVehicle, foundSpec = findAgriSystemsSprayer(implement, visited, depth + 1)
            if foundSpec ~= nil then return foundVehicle, foundSpec end
        end
    end
    return nil, nil
end

-- Also used by the display while driving.
function Page.getCurrentSprayer()
    return findAgriSystemsSprayer(getControlledVehicle(), {}, 0)
end

local function getVehicleName(vehicle)
    if vehicle == nil then return g_i18n:getText("ags_menu_no_vehicle") end
    if type(vehicle.getName) == "function" then
        local name = vehicle:getName()
        if type(name) == "string" and name ~= "" then return name end
    end
    return vehicle.typeName or g_i18n:getText("ags_menu_unknown_vehicle")
end

function Page:onFrameOpen()
    Page:superClass().onFrameOpen(self)
    self._refreshTimer = 0
    local isHost = g_server ~= nil
    for _, option in ipairs({self.optModEnabled, self.optWearEnabled, self.optCalibrationEnabled, self.optWearRate,
        self.optStrips, self.optWindDrift}) do
        option:setDisabled(not isHost)
    end
    self.txtSettingsStatus:setText(g_i18n:getText(isHost and "ags_settings_saved_on_save" or "ags_settings_host_only"))
    if not isHost then
        AgriSystemsSettingsEvent.synchronize()
    end
    self:refresh()
end

function Page:onFrameClose()
    Page:superClass().onFrameClose(self)
end

function Page:update(dt)
    Page:superClass().update(self, dt)
    self._refreshTimer = (self._refreshTimer or 0) + (dt or 0)
    if self._refreshTimer >= 500 then
        self._refreshTimer = 0
        self:refresh()
    end
end

function Page:refresh()
    self:refreshSettings()
    local controlledVehicle, vehicleSource = getControlledVehicle()
    if not self._loggedInitialVehicleState then
        self._loggedInitialVehicleState = true
        local localPlayer = g_localPlayer
        local isInVehicle = "unavailable"
        if localPlayer ~= nil and type(localPlayer.getIsInVehicle) == "function" then
            isInVehicle = tostring(localPlayer:getIsInVehicle())
        end
        Logging.info(string.format(
            "[AgriSystems Spray & Hygiene][DIAG] initial vehicle state: localPlayer=%s isInVehicle=%s controlledVehicle=%s source=%s missionControlledVehicle=%s missionPlayer=%s",
            tostring(localPlayer ~= nil), isInVehicle,
            tostring(controlledVehicle ~= nil and (controlledVehicle.configFileName or controlledVehicle.typeName or "unknown") or "none"),
            tostring(vehicleSource), tostring(g_currentMission ~= nil and g_currentMission.controlledVehicle ~= nil),
            tostring(g_currentMission ~= nil and g_currentMission.player ~= nil)
        ))
    end
    local vehicle, spec = findAgriSystemsSprayer(controlledVehicle, {}, 0)
    if self._lastControlledVehicle ~= controlledVehicle then
        self._lastControlledVehicle = controlledVehicle
        self._lastSelectedSprayer = vehicle
        self._loggedEmptyScan = false
        Logging.info(string.format(
            "[AgriSystems Spray & Hygiene][DIAG] controlled vehicle changed: vehicle=%s source=%s sprayer=%s",
            tostring(controlledVehicle ~= nil and (controlledVehicle.configFileName or controlledVehicle.typeName or "unknown") or "none"),
            tostring(vehicleSource), tostring(vehicle ~= nil and (vehicle.configFileName or vehicle.typeName or "unknown") or "none")
        ))
    elseif self._lastSelectedSprayer ~= vehicle then
        self._lastSelectedSprayer = vehicle
        Logging.info(string.format("[AgriSystems Spray & Hygiene][DIAG] selected sprayer changed: vehicle=%s",
            tostring(vehicle ~= nil and (vehicle.configFileName or vehicle.typeName or "unknown") or "none")))
    end
    if spec == nil and controlledVehicle ~= nil then
        if not self._loggedEmptyScan then
            self._loggedEmptyScan = true
            Logging.info(string.format(
                "[AgriSystems Spray & Hygiene][DIAG] no AgriSystems sprayer on currently controlled vehicle: vehicle=%s specKey=%s",
                tostring(controlledVehicle.configFileName or controlledVehicle.typeName or "unknown"), Page.SPRAYER_SPEC_TABLE
            ))
        end
    elseif spec ~= nil then
        self._loggedEmptyScan = false
        if self._lastLoggedFoundSprayer ~= vehicle then
            self._lastLoggedFoundSprayer = vehicle
            Logging.info(string.format("[AgriSystems Spray & Hygiene][DIAG] menu selected current sprayer: vehicle=%s",
                tostring(vehicle.configFileName or vehicle.typeName or "unknown")))
        end
    else
        self._loggedEmptyScan = false
        self._lastLoggedFoundSprayer = nil
    end

    self:refreshCleaningButtons(spec)
    self:refreshDebug(vehicle, spec)

    local displayVehicle = vehicle or controlledVehicle
    self.txtVehicleName:setText(getVehicleName(displayVehicle))
    local condition = spec ~= nil and spec.condition or nil
    local cleaning = spec ~= nil and spec.cleaning or nil
    local blockage = condition ~= nil and AgriSystemsSprayHygiene.SprayerCondition.getAverageBlockage(condition) or nil
    if condition ~= nil then blockage = blockage or 0 end
    self:showValue("Condition", condition ~= nil and condition.condition or nil, true)
    self:showValue("Calibration", condition ~= nil and condition.calibration or nil, true)
    self:showValue("Blockage", blockage, false)
    self:showValue("Outside", condition ~= nil and condition.outside or nil, false)
    for key, compartment in pairs({Tank = "tank", Lines = "lines", Filters = "filters"}) do
        local residue = nil
        if cleaning ~= nil then
            -- Several products add up, so a compartment can exceed its scale.
            residue = math.min(100, AgriSystemsSprayHygiene.SprayerCleaning.getCompartmentResidue(cleaning, compartment) * 100)
        end
        self:showValue(key, residue, false)
    end

    local active = cleaning ~= nil and cleaning.activeAction or nil
    self.boxCleaning:setVisible(active ~= nil)
    if spec == nil then
        self.txtStatus:setText(g_i18n:getText("ags_menu_select_sprayer"))
    elseif active ~= nil then
        setBar(self.barCleaning, 1 - active.remainingMs / active.durationMs, 1)
        local waiting = (active.name == "rinseTank" or active.name == "flushLines")
            and vehicle.getAgriSystemsPumpObstacle ~= nil and vehicle:getAgriSystemsPumpObstacle() or nil
        self.txtStatus:setText(waiting ~= nil and g_i18n:getText(waiting)
            or string.format(g_i18n:getText("ags_cleaning_in_progress"), math.ceil(active.remainingMs / 1000)))
    else
        local product = vehicle:getAgriSystemsProductClass()
        local mixed = product ~= nil
            and AgriSystemsSprayHygiene.SprayerCleaning.getForeignResidue(cleaning, product) >= FOREIGN_RESIDUE_WARNING
        self.txtStatus:setText(g_i18n:getText(mixed and "ags_menu_status_foreign_residue" or "ags_menu_status_live_wear"))
    end
end
