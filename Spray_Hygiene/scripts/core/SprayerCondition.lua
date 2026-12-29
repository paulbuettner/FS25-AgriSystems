AgriSystemsSprayHygiene = AgriSystemsSprayHygiene or {}
AgriSystemsSprayHygiene.SprayerCondition = {}

local Condition = AgriSystemsSprayHygiene.SprayerCondition

local function clamp(value, minimum, maximum, fallback)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return fallback
    end

    return math.max(minimum, math.min(maximum, value))
end

local function copyGroups(groups)
    local result = {}
    if type(groups) ~= "table" then
        return result
    end

    for groupId, blockage in pairs(groups) do
        if type(groupId) == "string" or type(groupId) == "number" then
            result[tostring(groupId)] = clamp(blockage, 0, 100, 0)
        end
    end

    return result
end

function Condition.createState()
    return {
        condition = 100,
        wear = 0,
        calibration = 100,
        outside = 0, -- spray residue on the machine itself, 0..100
        nozzleBlockage = {},
        replacedNozzles = {} -- blockage of the boom when the nozzle at this place was replaced
    }
end

function Condition.validateState(candidate)
    local state = Condition.createState()
    if type(candidate) ~= "table" then
        return state
    end

    state.condition = clamp(candidate.condition, 0, 100, 100)
    state.wear = clamp(candidate.wear, 0, 100, 0)
    state.calibration = clamp(candidate.calibration, 0, 100, 100)
    state.outside = clamp(candidate.outside, 0, 100, 0)
    state.nozzleBlockage = copyGroups(candidate.nozzleBlockage)
    for place, blockage in pairs(type(candidate.replacedNozzles) == "table" and candidate.replacedNozzles or {}) do
        if type(place) == "number" and place >= 1 and place <= 64 and place == math.floor(place) then
            local value = clamp(blockage, 0, 100, 0)
            state.replacedNozzles[place] = value > 0 and value or nil
        end
    end
    return state
end

-- Called by the server-side observer after successful native spraying.
-- This model never reads or changes native fill levels or spray usage.
function Condition.applyOperatingTime(state, elapsedMs, wearPerHour, calibrationFactor)
    local result = Condition.validateState(state)
    local elapsedHours = clamp(elapsedMs, 0, 3600000, 0) / 3600000
    local loss = clamp(wearPerHour, 0, 10, 0) * elapsedHours
    local calibrationLoss = clamp(calibrationFactor, 0, 10, 0.5) * loss
    result.condition = math.max(0, result.condition - loss)
    result.wear = math.min(100, result.wear + loss)
    result.calibration = math.max(0, result.calibration - calibrationLoss)
    return result
end

function Condition.applyWork(state, workedAreaHa, lossPerHectare)
    local result = Condition.validateState(state)
    local area = clamp(workedAreaHa, 0, 1000000, 0)
    local loss = clamp(lossPerHectare, 0, 10, 0)
    local degradation = math.min(100, area * loss)

    result.condition = math.max(0, result.condition - degradation)
    result.wear = math.min(100, result.wear + degradation)
    result.calibration = math.max(0, result.calibration - degradation * 0.5)

    return result
end

function Condition.setNozzleBlockage(state, groupId, blockage)
    local result = Condition.validateState(state)
    if groupId == nil then
        return result
    end

    blockage = clamp(blockage, 0, 100, 0)
    result.nozzleBlockage[tostring(groupId)] = blockage
    for place, value in pairs(result.replacedNozzles) do
        result.replacedNozzles[place] = blockage > 0 and math.min(value, blockage) or nil
    end
    return result
end

-- The new nozzle starts clean, the others keep their blockage.
function Condition.replaceNozzle(state, place)
    local result = Condition.validateState(state)
    result.replacedNozzles[place] = Condition.getAverageBlockage(result)
    return result
end

-- Spray residue on the outside, more of it in the wind.
function Condition.addOutside(state, elapsedMs, perHour, driftMeters)
    local result = Condition.validateState(state)
    local hours = clamp(elapsedMs, 0, 3600000, 0) / 3600000
    result.outside = math.min(100, result.outside + clamp(perHour, 0, 100, 0) * hours * (1 + clamp(driftMeters, 0, 10, 0) / 3))
    return result
end

function Condition.washOutside(state, share)
    local result = Condition.validateState(state)
    result.outside = math.max(0, result.outside - clamp(share, 0, 1, 0) * 100)
    return result
end

-- effectiveness is the removed share of the blockage (0..1), applied to all groups.
function Condition.cleanNozzles(state, effectiveness)
    local result = Condition.validateState(state)
    local factor = 1 - clamp(effectiveness, 0, 1, 0)
    for groupId, blockage in pairs(result.nozzleBlockage) do
        local remaining = blockage * factor
        result.nozzleBlockage[groupId] = remaining < 0.1 and 0 or remaining
    end
    for place, blockage in pairs(result.replacedNozzles) do
        result.replacedNozzles[place] = blockage * factor >= 0.1 and blockage * factor or nil
    end
    return result
end

-- filterResidue (0..1) speeds up blockage: dirty filters let particles pass.
function Condition.applyBlockage(state, groupId, elapsedMs, blockagePerHour, filterResidue)
    local elapsedHours = clamp(elapsedMs, 0, 3600000, 0) / 3600000
    local growth = clamp(blockagePerHour, 0, 100, 0) * elapsedHours * (1 + clamp(filterResidue, 0, 1, 0))
    local previous = Condition.validateState(state).nozzleBlockage[tostring(groupId)] or 0
    return Condition.setNozzleBlockage(state, groupId, previous + growth)
end

-- Returns nil while no nozzle data exists.
function Condition.getAverageBlockage(state)
    local total, count = 0, 0
    for _, blockage in pairs(Condition.validateState(state).nozzleBlockage) do
        total = total + blockage
        count = count + 1
    end
    return count > 0 and total / count or nil
end

function Condition.service(state, restoredCondition, restoredCalibration)
    local result = Condition.validateState(state)
    result.condition = clamp(restoredCondition, result.condition, 100, result.condition)
    result.calibration = clamp(restoredCalibration, result.calibration, 100, result.calibration)
    result.wear = 100 - result.condition
    return result
end

function Condition.getCoverageFactor(state, minimumCoverage)
    local result = Condition.validateState(state)
    local minimum = clamp(minimumCoverage, 0, 1, 0.5)
    local conditionFactor = 0.65 + 0.35 * (result.condition / 100)
    local calibrationFactor = 0.8 + 0.2 * (result.calibration / 100)
    local averageBlockage = Condition.getAverageBlockage(result) or 0
    local blockageFactor = 1 - (averageBlockage / 100) * 0.5
    local rawFactor = conditionFactor * calibrationFactor * blockageFactor

    return math.max(minimum, math.min(1, rawFactor))
end
