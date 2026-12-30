-- Decides which nozzles of a boom fail at a given blockage. Pure and deterministic,
-- so every player sees the same nozzles fail without extra network traffic.
-- The boom is divided into places of one meter, numbered from one side to the other.
-- replaced: {[place] = blockage of the boom when this nozzle was replaced}
AgriSystemsSprayHygiene = AgriSystemsSprayHygiene or {}
AgriSystemsSprayHygiene.NozzleModel = {}

local Nozzle = AgriSystemsSprayHygiene.NozzleModel
local CENTER = 33

Nozzle.MAX_PLACES = 64

-- Blockage at which the first nozzle starts to sputter.
function Nozzle.getFirstSymptom()
    local tuning = AgriSystemsSprayHygiene.TUNING
    return tuning.nozzleFirstFailure - tuning.nozzleSputterRange
end

-- Blockage (0..100) at which this nozzle stops. The golden ratio spreads failures over the boom.
function Nozzle.getFailurePoint(place)
    local tuning = AgriSystemsSprayHygiene.TUNING
    return tuning.nozzleFirstFailure + (place * 0.618034) % 1 * (tuning.nozzleLastFailure - tuning.nozzleFirstFailure)
end

-- x: distance in meters from the middle of the machine.
function Nozzle.getPlace(x)
    return math.max(1, math.min(Nozzle.MAX_PLACES, math.floor(x) + CENTER))
end

-- Middle of a place in meters.
function Nozzle.getPlaceCenter(place)
    return place - CENTER + 0.5
end

-- First and last place of a boom between two distances. Tiny overlaps at the ends do not count.
function Nozzle.getPlaces(x1, x2)
    local left, right = math.min(x1, x2), math.max(x1, x2)
    if right - left < 0.5 then return Nozzle.getPlace(left), Nozzle.getPlace(left) end
    return Nozzle.getPlace(left + 0.25), Nozzle.getPlace(right - 0.25)
end

-- Distance to the failure in points of blockage, 0 or less when the nozzle has failed.
local function getMargin(place, blockage, replaced)
    return Nozzle.getFailurePoint(place) - ((blockage or 0) - (replaced ~= nil and replaced[place] or 0))
end

function Nozzle.hasFailed(place, blockage, replaced)
    return (blockage or 0) > 0 and getMargin(place, blockage, replaced) <= 0
end

function Nozzle.hasSymptom(place, blockage, replaced)
    return (blockage or 0) > 0 and getMargin(place, blockage, replaced) < AgriSystemsSprayHygiene.TUNING.nozzleSputterRange
end

-- Returns whether one visible part of the spray, that covers some places, is on right now.
-- It goes off for good when more than half of its nozzles have failed and sputters before.
-- A machine with a single spray effect only sputters, it would look switched off otherwise.
function Nozzle.isSpraying(first, last, blockage, replaced, timeMs, canStop)
    local tuning = AgriSystemsSprayHygiene.TUNING
    local failed, symptoms, margin = 0, 0, tuning.nozzleSputterRange
    for place = first, last do
        if Nozzle.hasFailed(place, blockage, replaced) then failed = failed + 1 end
        if Nozzle.hasSymptom(place, blockage, replaced) then
            symptoms = symptoms + 1
            margin = math.min(margin, getMargin(place, blockage, replaced))
        end
    end
    if symptoms == 0 then return true end
    if canStop and failed * 2 > last - first + 1 then return false end
    local onShare = 0.3 + 0.5 * math.max(0, margin) / tuning.nozzleSputterRange
    return (timeMs + first * 373) % tuning.nozzleSputterPeriodMs < tuning.nozzleSputterPeriodMs * onShare
end

function Nozzle.hasSymptoms(first, last, blockage, replaced)
    for place = first, last do
        if Nozzle.hasSymptom(place, blockage, replaced) then return true end
    end
    return false
end

-- Share of failed nozzles (0..1) for the display.
function Nozzle.getFailedShare(first, last, blockage, replaced)
    local failed = 0
    for place = first, last do
        if Nozzle.hasFailed(place, blockage, replaced) then failed = failed + 1 end
    end
    return failed / (last - first + 1)
end

-- Parts of a boom that still spray, as shares {from, to} of the way from x1 to x2.
function Nozzle.getWorkingParts(x1, x2, blockage, replaced)
    local parts, width = {}, x2 - x1
    if math.abs(width) < 0.5 then
        return Nozzle.hasFailed(Nozzle.getPlace(math.min(x1, x2)), blockage, replaced) and parts or {{0, 1}}
    end
    local first, last = Nozzle.getPlaces(x1, x2)
    local step = width > 0 and 1 or -1
    if step < 0 then first, last = last, first end
    local isOpen = false
    for place = first, last, step do
        if Nozzle.hasFailed(place, blockage, replaced) then
            isOpen = false
        else
            local center = Nozzle.getPlaceCenter(place)
            -- The outer places reach to the end of the boom.
            local from = place == first and 0 or math.max(0, (center - step * 0.5 - x1) / width)
            local to = place == last and 1 or math.min(1, (center + step * 0.5 - x1) / width)
            if isOpen then parts[#parts][2] = to else table.insert(parts, {from, to}) end
            isOpen = true
        end
    end
    return parts
end
