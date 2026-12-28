-- Hourly barn simulation. Pure functions over one husbandry state:
--   {groups = {[cohortId] = {disease, quarantine, numAnimals}}, hygiene = {surfaces},
--    away = {[cohortId] = {record = <group>, hours}}} (away exists on the server only)
-- Every function returns a new state and leaves its input untouched.
AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.Simulation = {}

local Simulation = AgriSystemsFarmBiosecurity.Simulation
local Disease = AgriSystemsFarmBiosecurity.DiseaseModel
local Quarantine = AgriSystemsFarmBiosecurity.Quarantine
local Hygiene = AgriSystemsFarmBiosecurity.Hygiene
local SURFACE = "barn"
local MAX_GROUPS = 64
local MAX_AWAY_HOURS = 24
local MIN_LOAD = 0.01 -- below this the menu shows 0 or 1 %, so nobody should pay for it
-- Contaminated surfaces are modeled as the faecal-oral route.
local SURFACE_DISEASE = "digestive"

Simulation.ACTIONS = {cleanBarn = true, disinfectBarn = true, startQuarantine = true, requestRelease = true,
    treatGroup = true}

local function toCount(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.floor(math.max(0, math.min(65535, value)))
end

function Simulation.createState()
    return {groups = {}, away = {}, hygiene = Hygiene.createState()}
end

local function validateRecord(id, record)
    local disease = type(record) == "table" and Disease.validateGroupState(record.disease) or nil
    if disease == nil or disease.groupId ~= id then return nil end
    return {
        disease = disease,
        quarantine = Quarantine.validateState(record.quarantine),
        numAnimals = toCount(record.numAnimals)
    }
end

function Simulation.validateState(candidate)
    local result = Simulation.createState()
    if type(candidate) ~= "table" then return result end
    result.hygiene = Hygiene.validateState(candidate.hygiene)
    local count = 0
    for id, record in pairs(type(candidate.groups) == "table" and candidate.groups or {}) do
        local valid = validateRecord(id, record)
        if valid ~= nil and count < MAX_GROUPS then
            result.groups[id] = valid
            count = count + 1
        end
    end
    for id, entry in pairs(type(candidate.away) == "table" and candidate.away or {}) do
        local valid = type(entry) == "table" and validateRecord(id, entry.record) or nil
        if valid ~= nil and toCount(entry.hours) < MAX_AWAY_HOURS then
            result.away[id] = {record = valid, hours = toCount(entry.hours)}
        end
    end
    return result
end

local function isQuarantined(record)
    return record.quarantine ~= nil and record.quarantine.active
end

-- Sorted ids keep random rolls, streams and the menu order deterministic.
function Simulation.getGroupIds(state)
    local ids = {}
    for id in pairs(state.groups) do table.insert(ids, id) end
    table.sort(ids)
    return ids
end

-- counts: {[cohortId] = animals}. Unknown cohorts are arrivals: they enter
-- quarantine and may carry a disease. With adopt they count as existing stock.
function Simulation.addCohorts(state, counts, now, config, random, adopt)
    local result = Simulation.validateState(state)
    local changed = false
    local newIds = {}
    for id, count in pairs(counts) do
        local record = result.groups[id]
        if record == nil then
            if toCount(count) > 0 then table.insert(newIds, id) end
        elseif record.numAnimals ~= toCount(count) then
            record.numAnimals = toCount(count)
            changed = true
        end
    end
    table.sort(newIds)
    for _, id in ipairs(newIds) do
        local disease, away = Disease.createGroupState(id), result.away[id]
        if away ~= nil then
            result.groups[id], result.away[id] = away.record, nil
            result.groups[id].numAnimals = toCount(counts[id])
            changed = true
        elseif disease ~= nil and #Simulation.getGroupIds(result) < MAX_GROUPS then
            local quarantine = nil
            if not adopt then
                quarantine = Quarantine.createState(id, now, config.quarantine.durationHours)
                if random() < config.disease.arrivalRisk then
                    local profiles = Disease.getProfileIds()
                    disease = Disease.applyExposure(disease, profiles[math.min(#profiles, math.floor(random() * #profiles) + 1)], 1)
                end
            end
            result.groups[id] = {disease = disease, quarantine = quarantine, numAnimals = toCount(counts[id])}
            changed = true
        end
    end
    return result, changed
end

-- Cohorts without animals leave the barn. Ridden horses come back soon, so their record waits
-- for a day; after that the same subtype counts as new.
function Simulation.removeEmptyCohorts(state, counts)
    local result, changed = Simulation.validateState(state), false
    for _, id in ipairs(Simulation.getGroupIds(result)) do
        if toCount(counts[id]) == 0 then
            result.away[id] = {record = result.groups[id], hours = 0}
            result.groups[id] = nil
            changed = true
        end
    end
    return result, changed
end

local function advanceSurface(result, now, config)
    local animals = 0
    for _, record in pairs(result.groups) do animals = animals + record.numAnimals end
    result.hygiene = Hygiene.completeDisinfection(result.hygiene, SURFACE, now)

    local surface = Hygiene.getSurface(result.hygiene, SURFACE)
    local dirt = surface.dirt
    if animals > 0 then
        local occupancy = math.min(1, animals / config.hygiene.fullBarnAnimals)
        dirt = dirt + config.hygiene.dirtPerHour
            + occupancy * (config.hygiene.dirtPerHourFullBarn - config.hygiene.dirtPerHour)
    end
    local contamination = surface.contamination * (1 - config.hygiene.contaminationDecay)
    for _, record in pairs(result.groups) do
        if record.disease.status == "infectious" then
            contamination = contamination + config.disease.sheddingPerHour
                * Disease.getProfile(record.disease.diseaseId).infectiousness
        end
    end
    if contamination < MIN_LOAD / 2 then contamination = 0 end
    result.hygiene = Hygiene.setLoad(result.hygiene, SURFACE, dirt, contamination)
end

local function exposeCohort(id, record, sources, surface, config, random)
    -- Dirt helps pathogens to survive; a clean barn still leaves some risk.
    local hygieneFactor = 0.3 + 0.7 * surface.dirt
    for _, source in ipairs(sources) do
        if source.id ~= id then
            local route = (source.quarantined or isQuarantined(record)) and config.quarantine.transmissionFactor or 1
            local risk, infected = Disease.evaluateExposure(
                Disease.getProfile(source.diseaseId).infectiousness, 1, route,
                hygieneFactor, 1, config.disease.baseRate, random()
            )
            if infected then return Disease.applyExposure(record.disease, source.diseaseId, risk) end
        end
    end
    if surface.contamination > 0 then
        local risk, infected = Disease.evaluateExposure(
            Disease.getProfile(SURFACE_DISEASE).infectiousness, surface.contamination, 1,
            hygieneFactor, 1, config.disease.baseRate, random()
        )
        if infected then return Disease.applyExposure(record.disease, SURFACE_DISEASE, risk) end
    end
    if surface.dirt > 0 then
        local risk, infected = Disease.evaluateExposure(
            1, surface.dirt * surface.dirt, 1, 1, 1, config.disease.dirtInfectionRate, random()
        )
        if infected then return Disease.applyExposure(record.disease, SURFACE_DISEASE, risk) end
    end
    return record.disease
end

-- Infection starts from an infectious cohort, a contaminated barn or a neglected dirty one.
function Simulation.advanceHour(state, now, config, random)
    local result = Simulation.validateState(state)
    advanceSurface(result, now, config)
    local surface = Hygiene.getSurface(result.hygiene, SURFACE)
    local ids = Simulation.getGroupIds(result)

    local sources = {}
    for _, id in ipairs(ids) do
        local record = result.groups[id]
        if record.disease.status == "infectious" then
            table.insert(sources, {id = id, diseaseId = record.disease.diseaseId, quarantined = isQuarantined(record)})
        end
    end

    local compliant = Hygiene.getCleanliness(result.hygiene, SURFACE) >= config.quarantine.hygieneThreshold
    for _, id in ipairs(ids) do
        local record = result.groups[id]
        if record.disease.status == "susceptible" then
            record.disease = exposeCohort(id, record, sources, surface, config, random)
        else
            record.disease = Disease.advance(record.disease, 1, config.disease.immunityHours)
        end
        if isQuarantined(record) then
            record.quarantine = Quarantine.setHygieneCompliance(record.quarantine, compliant)
            -- A visibly sick cohort stays in quarantine even when the time is over.
            if not Disease.isSick(record.disease) then
                record.quarantine = Quarantine.advance(record.quarantine, now)
            end
            if not record.quarantine.active then record.quarantine = nil end
        end
    end
    for id, away in pairs(result.away) do
        away.hours = away.hours + 1
        away.record.disease = Disease.advance(away.record.disease, 1, config.disease.immunityHours)
        if away.hours >= MAX_AWAY_HOURS then result.away[id] = nil end
    end
    return result
end

-- Medicine is paid per animal, everything else has a fixed price.
function Simulation.getCost(state, actionName, groupId, config)
    local cost = config.costs[actionName] or 0
    if actionName ~= "treatGroup" then return cost end
    local record = groupId ~= nil and state.groups[groupId] or nil
    return record ~= nil and cost * record.numAnimals or 0
end

function Simulation.canRunAction(state, actionName, groupId, config)
    local surface = Hygiene.getSurface(state.hygiene, SURFACE)
    if actionName == "cleanBarn" then
        return surface.dirt >= MIN_LOAD
    elseif actionName == "disinfectBarn" then
        return surface.contamination >= MIN_LOAD and surface.pendingDisinfectantEffectiveness == 0
            and surface.dirt <= config.hygiene.requiredDirtThreshold
    end
    local record = groupId ~= nil and state.groups[groupId] or nil
    if record == nil then return false end
    if actionName == "startQuarantine" then
        return not isQuarantined(record)
    elseif actionName == "requestRelease" then
        return isQuarantined(record) and not record.quarantine.releaseRequested
    elseif actionName == "treatGroup" then
        return record.disease.status == "infectious"
    end
    return false
end

-- Returns the new state and whether the action was carried out.
function Simulation.runAction(state, actionName, groupId, now, config)
    local result = Simulation.validateState(state)
    if not Simulation.canRunAction(result, actionName, groupId, config) then return result, false end
    if actionName == "cleanBarn" then
        result.hygiene = Hygiene.cleanDirt(result.hygiene, SURFACE, config.hygiene.dirtRemoval)
    elseif actionName == "disinfectBarn" then
        result.hygiene = Hygiene.disinfect(
            result.hygiene, SURFACE, config.hygiene.disinfectionEffectiveness,
            config.hygiene.requiredDirtThreshold, now, config.hygiene.contactHours
        )
    elseif actionName == "startQuarantine" then
        result.groups[groupId].quarantine = Quarantine.createState(groupId, now, config.quarantine.durationHours)
    elseif actionName == "treatGroup" then
        result.groups[groupId].disease = Disease.treat(result.groups[groupId].disease)
    else
        result.groups[groupId].quarantine = Quarantine.requestRelease(result.groups[groupId].quarantine)
    end
    return result, true
end

function Simulation.getBarn(state)
    return Hygiene.getSurface(state.hygiene, SURFACE), Hygiene.getCleanliness(state.hygiene, SURFACE)
end

function Simulation.setBarnLoad(hygiene, dirt, contamination)
    return Hygiene.setLoad(hygiene, SURFACE, dirt, contamination)
end

-- Share of the output that remains (0..1). Sick animals give less, by severity and number.
function Simulation.getProductivity(state, config)
    local total, loss = 0, 0
    for _, record in pairs(state.groups) do
        total = total + record.numAnimals
        if Disease.isSick(record.disease) then loss = loss + record.numAnimals * record.disease.severity end
    end
    return total > 0 and 1 - config.disease.productivityLoss * loss / total or 1
end

-- What a farmer should be told after the state changed from old to new.
function Simulation.getEvents(old, new, config)
    local events = {}
    for _, id in ipairs(Simulation.getGroupIds(new)) do
        local before, after = old.groups[id], new.groups[id]
        if before ~= nil then
            local wasSick, isSick = Disease.isSick(before.disease), Disease.isSick(after.disease)
            if isSick and not wasSick then
                table.insert(events, {name = "outbreak", groupId = id})
            elseif wasSick and not isSick then
                table.insert(events, {name = "recovered", groupId = id})
            end
            if isQuarantined(before) and not isQuarantined(after) then
                table.insert(events, {name = "released", groupId = id})
            end
        end
    end
    local threshold = config.hygiene.dirtyThreshold
    if Simulation.getBarn(old).dirt < threshold and Simulation.getBarn(new).dirt >= threshold then
        table.insert(events, {name = "dirty"})
    end
    return events
end

-- Score inputs. Without animals only barn hygiene can be measured.
function Simulation.getComponents(state, config)
    local _, cleanliness = Simulation.getBarn(state)
    local total, healthy, contained = 0, 0, 0
    for _, record in pairs(state.groups) do
        local sick = Disease.isSick(record.disease)
        local compliant = isQuarantined(record) and cleanliness >= config.quarantine.hygieneThreshold
        total = total + 1
        if not sick then healthy = healthy + 1 end
        if compliant or (not sick and not isQuarantined(record)) then contained = contained + 1 end
    end
    return {
        barnHygiene = cleanliness,
        disease = total > 0 and healthy / total or nil,
        quarantine = total > 0 and contained / total or nil
    }
end
