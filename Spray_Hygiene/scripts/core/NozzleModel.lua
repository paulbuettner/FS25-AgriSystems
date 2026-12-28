-- Decides which nozzles of a boom fail at a given blockage. Pure and deterministic,
-- so every player sees the same nozzles fail without extra network traffic.
AgriSystemsSprayHygiene = AgriSystemsSprayHygiene or {}
AgriSystemsSprayHygiene.NozzleModel = {}

local Nozzle = AgriSystemsSprayHygiene.NozzleModel
local FIRST_FAILURE = 12
local LAST_FAILURE = 95
local SPUTTER_RANGE = 12
local SPUTTER_PERIOD_MS = 1400

Nozzle.FIRST_SYMPTOM = FIRST_FAILURE - SPUTTER_RANGE

-- Blockage (0..100) at which this nozzle stops. The golden ratio spreads failures over the boom.
function Nozzle.getFailurePoint(index)
    return FIRST_FAILURE + (index * 0.618034) % 1 * (LAST_FAILURE - FIRST_FAILURE)
end

-- Returns whether the nozzle sprays right now. It sputters before it fails for good.
-- A machine with a single spray effect only sputters, it would look switched off otherwise.
function Nozzle.isSpraying(index, count, blockage, timeMs)
    if type(blockage) ~= "number" or blockage <= 0 then return true end
    local missing = Nozzle.getFailurePoint(index) - blockage
    if missing >= SPUTTER_RANGE then return true end
    if missing <= 0 and count > 1 then return false end
    local onShare = 0.3 + 0.5 * math.max(0, missing) / SPUTTER_RANGE
    return (timeMs + index * 373) % SPUTTER_PERIOD_MS < SPUTTER_PERIOD_MS * onShare
end

-- Whether at least one nozzle of this boom sputters or has failed.
function Nozzle.hasSymptoms(count, blockage)
    for index = 1, count do
        if Nozzle.getFailurePoint(index) - (blockage or 0) < SPUTTER_RANGE then return true end
    end
    return false
end

-- Share of failed nozzles (0..1) for the display.
function Nozzle.getFailedShare(count, blockage)
    if count <= 1 then return 0 end
    local failed = 0
    for index = 1, count do
        if Nozzle.getFailurePoint(index) <= (blockage or 0) then failed = failed + 1 end
    end
    return failed / count
end
