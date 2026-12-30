-- In-game menu page: barn selection, hygiene, score and animal cohorts.
AgriSystemsBiosecurityMenuPage = {}

local Page = AgriSystemsBiosecurityMenuPage
local Page_mt = Class(Page, TabbedMenuFrameElement)
local Mod = AgriSystemsFarmBiosecurity
local Simulation = Mod.Simulation
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local MAX_ROWS = 8
local REFRESH_MS = 500

function Page.new()
    local self = Page:superClass().new(nil, Page_mt)
    self.name = "menuAgriSystemsBiosecurity"
    self.btnBack = {inputAction = InputAction.MENU_BACK}
    self:setMenuButtonInfo({self.btnBack})
    self.husbandries = {}
    self.groupIds = {}
    return self
end

function Page:onFrameOpen()
    Page:superClass().onFrameOpen(self)
    self.optDebugValue:setVisible(Mod.DEBUG)
    self.optDebugLevel:setVisible(Mod.DEBUG)
    self.refreshTimer = 0
    self:refresh()
end

function Page:update(dt)
    Page:superClass().update(self, dt)
    self.refreshTimer = (self.refreshTimer or 0) + dt
    if self.refreshTimer >= REFRESH_MS then
        self.refreshTimer = 0
        self:refresh()
    end
end

local function getOwnHusbandries()
    local result, farmId = {}, g_currentMission:getFarmId()
    for _, placeable in ipairs(g_currentMission.placeableSystem.placeables) do
        if placeable[SPEC_TABLE_NAME] ~= nil and placeable:getOwnerFarmId() == farmId then
            table.insert(result, placeable)
        end
    end
    return result
end

local function indexOf(list, value)
    for index, entry in ipairs(list) do
        if entry == value then return index end
    end
    return 1
end

-- Rebuilding option texts resets the element, so only do it when they changed.
local function setOptions(element, texts, index)
    local signature = table.concat(texts, "|")
    if element.agsSignature ~= signature then
        element.agsSignature = signature
        element:setTexts(texts)
    end
    if element.state ~= index then element:setState(index) end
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

function Page:onClickHusbandry()
    self.selectedHusbandry = self.husbandries[self.optHusbandry.state]
    self.selectedGroupId = nil
    self.showLog = false
    self:refresh()
end

function Page:onClickCohort()
    self.selectedGroupId = self.groupIds[self.optCohort.state]
    self.showLog = self.selectedGroupId == nil
    self:refresh()
end

function Page:onClickDebugValue()
    self:refresh()
end

function Page:onClickDebugLevel()
    local target = Mod.DebugValues.TARGETS[self.optDebugValue.state]
    if target == nil then
        Mod.Tuning.choose(self.optDebugValue.state - #Mod.DebugValues.TARGETS, self.optDebugLevel.state)
        self:refresh()
        return
    end
    if not Mod.Tuning.isAllowed() or self.selectedHusbandry == nil then return end
    AgriSystemsBioTuningEvent.sendEvent({object = self.selectedHusbandry, name = target.name,
        group = self.selectedGroupId, level = self.optDebugLevel.state})
    self:refresh()
end

local function getDebugText(target, value)
    if target.name == "status" or target.name == "disease" then
        return g_i18n:getText("agsBio_" .. target.name .. "_" .. value)
    elseif target.name == "quarantineHours" and value == 0 then
        return g_i18n:getText("agsBio_debug_none")
    elseif target.name == "advanceHours" then
        return value == 0 and "< 24 h    1 h >" or string.format("+%d h", value)
    elseif target.name == "quarantineHours" or target.name == "phaseHours" then
        return string.format("%d h", value)
    end
    return string.format("%d %%", value * 100 + 0.5)
end

-- Two options for the host: which value, and its level. They always show the current state.
function Page:refreshDebug(spec)
    local names, levels = {}, {}
    for index, target in ipairs(Mod.DebugValues.TARGETS) do
        names[index] = g_i18n:getText("agsBio_debug_" .. target.name)
    end
    for _, name in ipairs(Mod.Tuning.getNames()) do table.insert(names, name) end
    local targetIndex = math.min(#names, self.optDebugValue.state or 1)
    if Mod.DebugValues.TARGETS[targetIndex] == nil then
        setOptions(self.optDebugValue, names, targetIndex)
        setOptions(self.optDebugLevel, Mod.Tuning.getLevelTexts(targetIndex - #Mod.DebugValues.TARGETS))
        local isDisabled = not Mod.Tuning.isAllowed()
        local signature = tostring(isDisabled) .. tostring(isDisabled)
        if self.debugSignature ~= signature then
            self.debugSignature = signature
            self.optDebugValue:setDisabled(isDisabled)
            self.optDebugLevel:setDisabled(isDisabled)
        end
        return
    end
    local target = Mod.DebugValues.TARGETS[targetIndex]
    for index, value in ipairs(target.values) do levels[index] = getDebugText(target, value) end
    setOptions(self.optDebugValue, names, targetIndex)
    setOptions(self.optDebugLevel, levels,
        spec ~= nil and Mod.DebugValues.getIndex(spec.state, target, self.selectedGroupId, spec.clockHours) or 1)

    local isDisabled = not Mod.Tuning.isAllowed() or spec == nil
    local isLevelDisabled = isDisabled or (target.isGroup == true and self.selectedGroupId == nil)
    if self.debugSignature ~= tostring(isDisabled) .. tostring(isLevelDisabled) then
        self.debugSignature = tostring(isDisabled) .. tostring(isLevelDisabled)
        self.optDebugValue:setDisabled(isDisabled)
        self.optDebugLevel:setDisabled(isLevelDisabled)
    end
end

function Page:requestAction(actionName)
    if self.selectedHusbandry ~= nil then
        AgriSystemsBiosecurityActionEvent.sendEvent(self.selectedHusbandry, actionName, self.selectedGroupId)
    end
end

function Page:refreshButtons(state)
    local record = state ~= nil and state.groups[self.selectedGroupId] or nil
    local quarantineAction = record ~= nil and record.quarantine ~= nil and "requestRelease" or "startQuarantine"
    local buttons, signature = {self.btnBack}, ""
    -- Only the vet's diagnosis allows a treatment.
    local sickAction = record ~= nil and not record.diagnosed and Simulation.getNumSick(record) > 0
        and "examineGroup" or "treatGroup"
    for _, entry in ipairs({
        {InputAction.MENU_ACTIVATE, "cleanBarn"},
        {InputAction.MENU_EXTRA_1, "disinfectBarn"},
        {InputAction.MENU_EXTRA_2, quarantineAction},
        {InputAction.MENU_CANCEL, sickAction},
        {InputAction.MENU_ACCEPT, "washHerd"}
    }) do
        local actionName = entry[2]
        local text, cost = g_i18n:getText("agsBio_action_" .. actionName), 0
        if state ~= nil then cost = Simulation.getCost(state, actionName, self.selectedGroupId, Mod.CONFIG) end
        if cost > 0 then text = string.format("%s (%s)", text, g_i18n:formatMoney(cost, 0, true, true)) end
        local available = state ~= nil and Simulation.canRunAction(state, actionName, self.selectedGroupId, Mod.CONFIG)
            and g_currentMission:getMoney(self.selectedHusbandry:getOwnerFarmId()) >= cost
        table.insert(buttons, {
            inputAction = entry[1],
            text = text,
            disabled = not available,
            callback = function() self:requestAction(actionName) end
        })
        signature = signature .. text .. tostring(available)
    end
    if signature ~= self.buttonSignature then
        self.buttonSignature = signature
        self:setMenuButtonInfo(buttons)
        self:setMenuButtonInfoDirty()
    end
end

local function formatPercent(value)
    return string.format("%d %%", math.floor(value * 100 + 0.5))
end

-- An incubating cohort looks healthy, so the menu must not give it away.
local function getStatusText(id, record)
    local disease = Simulation.getDisease(id, record)
    local status = disease.status
    if status == "incubating" then status = "susceptible" end
    if Simulation.getNumSick(record) > 0 then
        return string.format("%s (%s)", AgriSystemsHusbandry.getSickText(record),
            g_i18n:getText(record.diagnosed and "agsBio_disease_" .. (disease.diseaseId or "generic")
                or "agsBio_disease_unknown"))
    end
    return g_i18n:getText("agsBio_status_" .. status)
end

local function getQuarantineText(record, clockHours)
    if record.quarantine == nil then return "" end
    local hours = math.ceil(Mod.Quarantine.getRemainingHours(record.quarantine, clockHours))
    local key = "agsBio_quarantine_waiting"
    if hours > 0 then
        key = "agsBio_quarantine_remaining"
    elseif Simulation.getNumSick(record) > 0 then
        key = "agsBio_quarantine_sick"
    elseif not record.quarantine.hygieneCompliant then
        key = "agsBio_quarantine_dirty"
    elseif record.quarantine.releaseRequested then
        key = "agsBio_quarantine_releasing"
    end
    local text = g_i18n:getText(key)
    return hours > 0 and string.format(text, hours) or text
end

local function getLogText(entry)
    local title = entry.groupId ~= "" and AgriSystemsHusbandry.getCohortTitle(entry.groupId) or ""
    return string.format(g_i18n:getText("agsBio_log_" .. entry.name), title)
end

local function getHintKey(barn, state)
    if next(state.groups) == nil then return "agsBio_hint_empty" end
    if barn.pendingDisinfectantEffectiveness > 0 then return "agsBio_hint_disinfecting" end
    if barn.contamination > 0 and barn.dirt > Mod.CONFIG.hygiene.requiredDirtThreshold then
        return "agsBio_hint_clean_first"
    end
    return "agsBio_hint_default"
end

function Page:refresh()
    self.husbandries = getOwnHusbandries()
    local index = indexOf(self.husbandries, self.selectedHusbandry)
    self.selectedHusbandry = self.husbandries[index]
    local spec = self.selectedHusbandry ~= nil and self.selectedHusbandry[SPEC_TABLE_NAME] or nil
    local state = spec ~= nil and spec.state or nil

    local names = {}
    for number, placeable in ipairs(self.husbandries) do
        names[number] = string.format("%d. %s", number, placeable:getName())
    end
    self.groupIds = state ~= nil and Simulation.getGroupIds(state) or {}
    local groupIndex = indexOf(self.groupIds, self.selectedGroupId)
    self.selectedGroupId = self.groupIds[groupIndex]
    local titles = {}
    for number, id in ipairs(self.groupIds) do titles[number] = AgriSystemsHusbandry.getCohortTitle(id) end
    -- The barn log is the last entry of the group selection.
    if state ~= nil then
        table.insert(titles, g_i18n:getText("agsBio_log_title"))
        -- A barn without animals has nothing else to show, and a single option cannot be clicked.
        if #self.groupIds == 0 then self.showLog = true end
        if self.showLog then groupIndex, self.selectedGroupId = #titles, nil end
    end

    setOptions(self.optHusbandry, #names > 0 and names or {"-"}, index)
    setOptions(self.optCohort, #titles > 0 and titles or {"-"}, groupIndex)
    self:refreshButtons(state)
    local isLog = self.showLog == true and state ~= nil
    self.txtHeadName:setText(g_i18n:getText(isLog and "agsBio_column_time" or "agsBio_column_group"))
    self.txtHeadStatus:setText(g_i18n:getText(isLog and "agsBio_column_event" or "agsBio_column_status"))
    self.txtHeadQuarantine:setText(g_i18n:getText(isLog and "agsBio_column_cost" or "agsBio_column_quarantine"))
    self:refreshDebug(spec)

    for row = 1, MAX_ROWS do
        local id = self.groupIds[row]
        local record = id ~= nil and state.groups[id] or nil
        self["rowCohort" .. row]:setVisible(record ~= nil and id == self.selectedGroupId)
        self["txtName" .. row]:setText(record ~= nil and string.format("%s (%d)", titles[row], record.numAnimals) or "")
        self["txtStatus" .. row]:setText(record ~= nil and getStatusText(id, record) or "")
        self["txtQuarantine" .. row]:setText(record ~= nil and getQuarantineText(record, spec.clockHours) or "")
        if self.showLog and state ~= nil then
            local entry = state.log[row]
            self["rowCohort" .. row]:setVisible(false)
            self["txtName" .. row]:setText(entry ~= nil
                and string.format(g_i18n:getText("agsBio_log_ago"), math.max(0, spec.clockHours - entry.hour)) or "")
            self["txtStatus" .. row]:setText(entry ~= nil and getLogText(entry) or "")
            self["txtQuarantine" .. row]:setText(entry ~= nil and entry.cost > 0
                and g_i18n:formatMoney(entry.cost, 0, true, true) or "")
        end
    end
    if state == nil then
        for _, key in ipairs({"Score", "Dirt", "Contamination"}) do
            self["txt" .. key]:setText("-")
            setBar(self["bar" .. key], 0, 1)
        end
        self.txtHint:setText(g_i18n:getText("agsBio_hint_no_barn"))
        return
    end
    local barn = Simulation.getBarn(state)
    local score = Mod.BiosecurityScore.calculate(Simulation.getComponents(state, Mod.CONFIG), Mod.CONFIG.scoreWeights)
    self.txtScore:setText(string.format("%d / 100", score))
    setBar(self.barScore, score / 100, score / 100)
    self.txtDirt:setText(formatPercent(barn.dirt))
    setBar(self.barDirt, barn.dirt, 1 - barn.dirt)
    self.txtContamination:setText(formatPercent(barn.contamination))
    setBar(self.barContamination, barn.contamination, 1 - barn.contamination)
    self.txtHint:setText(g_i18n:getText(getHintKey(barn, state)))
end
