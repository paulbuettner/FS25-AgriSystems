-- Hourly barn simulation. Pure functions over one husbandry state:
--   {groups = {[cohortId] = <record>}, hygiene = {surfaces},
--    away = {[cohortId] = {record = <record>, hours}}} (away exists on the server only)
-- record: {animals = {{dirt, disease}, ...}, quarantine, numAnimals, deaths}
-- Every function returns a new state and leaves its input untouched.
AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.Simulation = {}

local Simulation = AgriSystemsFarmBiosecurity.Simulation
local Disease = AgriSystemsFarmBiosecurity.DiseaseModel
local Quarantine = AgriSystemsFarmBiosecurity.Quarantine
local Hygiene = AgriSystemsFarmBiosecurity.Hygiene
local SURFACE = "barn"
local MAX_LOG = 8 -- the rows of the menu
local MAX_GROUPS = 64
-- shortcut: larger herds are represented by 60 animals, raise it if one needs every single chicken.
local MAX_ANIMALS = 60
local MAX_AWAY_HOURS = 24
local MIN_LOAD = 0.01 -- below this the menu shows 0 or 1 %, so nobody should pay for it
-- Contaminated surfaces are modeled as the faecal-oral route.
local SURFACE_DISEASE = "digestive"

Simulation.ACTIONS = {cleanBarn = true, disinfectBarn = true, startQuarantine = true, requestRelease = true,
    treatGroup = true, examineGroup = true, removeCarcasses = true, trackGerms = true, brushAnimal = true, washAnimal = true, washFloor = true, scrapeFloor = true}
Simulation.CARE_ACTIONS = {brushAnimal = "animal", washAnimal = "animal", washFloor = "floor", scrapeFloor = "floor"}

local function toCount(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.floor(math.max(0, math.min(65535, value)))
end

local function clampShare(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.max(0, math.min(1, value))
end

function Simulation.createState()
    return {groups = {}, away = {}, hygiene = Hygiene.createState(), carcasses = 0, log = {}}
end

local function newAnimal(id)
    return {dirt = 0, disease = Disease.createGroupState(id)}
end

-- Keeps one entry per animal, up to the limit.
local function fitAnimals(record, id)
    local count = math.min(MAX_ANIMALS, record.numAnimals)
    while #record.animals > count do table.remove(record.animals) end
    while #record.animals < count do table.insert(record.animals, newAnimal(id)) end
end

local function validateRecord(id, record)
    if type(record) ~= "table" or Disease.createGroupState(id) == nil then return nil end
    local result = {
        animals = {},
        quarantine = Quarantine.validateState(record.quarantine),
        numAnimals = toCount(record.numAnimals),
        deaths = toCount(record.deaths),
        diagnosed = record.diagnosed == true -- the vet has named the illness
    }
    for index, animal in ipairs(type(record.animals) == "table" and record.animals or {}) do
        if index > MAX_ANIMALS then break end
        local disease = type(animal) == "table" and Disease.validateGroupState(animal.disease) or nil
        table.insert(result.animals, {
            dirt = type(animal) == "table" and clampShare(animal.dirt) or 0,
            disease = disease or Disease.createGroupState(id)
        })
    end
    return result
end

function Simulation.validateState(candidate)
    local result = Simulation.createState()
    if type(candidate) ~= "table" then return result end
    result.hygiene = Hygiene.validateState(candidate.hygiene)
    result.carcasses = toCount(candidate.carcasses)
    for _, entry in ipairs(type(candidate.log) == "table" and candidate.log or {}) do
        if #result.log < MAX_LOG and type(entry) == "table" and type(entry.name) == "string" then
            table.insert(result.log, {name = entry.name, hour = tonumber(entry.hour) or 0,
                groupId = type(entry.groupId) == "string" and entry.groupId or "", count = toCount(entry.count),
                cost = math.max(0, tonumber(entry.cost) or 0)})
        end
    end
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

-- Newest first, for the barn log in the menu.
local function addLog(state, name, hour, groupId, count, cost)
    table.insert(state.log, 1,
        {name = name, hour = hour, groupId = groupId or "", count = count or 0, cost = cost or 0})
    state.log[MAX_LOG + 1] = nil
end

-- How many real animals one entry stands for.
local function getWeight(record)
    return #record.animals > 0 and record.numAnimals / #record.animals or 0
end

-- Real animals whose illness passes the check.
local function countAnimals(record, check)
    local count = 0
    for _, animal in ipairs(record.animals) do if check(animal.disease) then count = count + 1 end end
    return math.floor(count * getWeight(record) + 0.5)
end

local function isInfectious(disease)
    return disease.status == "infectious"
end

function Simulation.getNumSick(record)
    return countAnimals(record, Disease.isSick)
end

-- The most serious illness of a cohort, for the display.
local SEVERITY_ORDER = {susceptible = 1, recovered = 2, incubating = 3, recovering = 4, infectious = 5}
function Simulation.getDisease(id, record)
    local worst = nil
    for _, animal in ipairs(record.animals) do
        if worst == nil or SEVERITY_ORDER[animal.disease.status] > SEVERITY_ORDER[worst.status] then worst = animal.disease end
    end
    return worst or Disease.createGroupState(id)
end

function Simulation.getAnimalDirt(record)
    local sum = 0
    for _, animal in ipairs(record.animals) do sum = sum + animal.dirt end
    return #record.animals > 0 and sum / #record.animals or 0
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
            fitAnimals(record, id)
            changed = true
        end
    end
    table.sort(newIds)
    for _, id in ipairs(newIds) do
        local record, away = nil, result.away[id]
        if away ~= nil then
            record, result.away[id] = away.record, nil
        elseif #Simulation.getGroupIds(result) < MAX_GROUPS then
            record = validateRecord(id, {})
            if record ~= nil and not adopt then
                record.quarantine = Quarantine.createState(id, now, config.quarantine.durationHours)
            end
        end
        if record ~= nil then
            record.numAnimals = toCount(counts[id])
            fitAnimals(record, id)
            -- One of the new animals may bring a disease along.
            if away == nil and not adopt and random() < config.disease.arrivalRisk then
                local profiles = Disease.getProfileIds()
                local carrier = record.animals[math.min(#record.animals, math.floor(random() * #record.animals) + 1)]
                carrier.disease = Disease.applyExposure(carrier.disease,
                    profiles[math.min(#profiles, math.floor(random() * #profiles) + 1)], 1)
            end
            result.groups[id] = record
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
            -- A cohort that died out is gone for good.
            if #result.groups[id].animals > 0 then
                result.away[id] = {record = result.groups[id], hours = 0}
            end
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
    -- Dead animals that lie in the barn spread germs until somebody collects them.
    local contamination = surface.contamination * (1 - config.hygiene.contaminationDecay)
        + config.disease.carcassPerHour * result.carcasses
    local isShedding = result.carcasses > 0
    for _, record in pairs(result.groups) do
        for _, animal in ipairs(record.animals) do
            if isInfectious(animal.disease) then
                isShedding = true
                contamination = contamination + config.disease.sheddingPerHour * getWeight(record) / animals
                    * Disease.getProfile(animal.disease.diseaseId).infectiousness
            end
        end
    end
    if not isShedding and contamination < MIN_LOAD / 2 then contamination = 0 end
    result.hygiene = Hygiene.setLoad(result.hygiene, SURFACE, dirt, contamination)
end

-- Animals get dirty at their own pace, faster on a dirty floor.
local function advanceAnimalDirt(record, barnDirt, config)
    for index, animal in ipairs(record.animals) do
        local pace = 0.4 + 1.2 * ((index * 0.618034) % 1)
        animal.dirt = math.min(1, animal.dirt + config.animals.dirtPerHour * pace * (0.5 + 1.5 * barnDirt))
    end
end

-- Infection pressure on one cohort: every infectious animal counts by its share of the barn.
local function getPressure(id, state, sources, total, config)
    local pressure, record = 0, state.groups[id]
    for _, source in ipairs(sources) do
        local route = 1
        if source.id ~= id and (isQuarantined(record) or isQuarantined(state.groups[source.id])) then
            route = config.quarantine.transmissionFactor
        end
        pressure = pressure + Disease.getProfile(source.diseaseId).infectiousness * source.weight * route / total
    end
    return pressure
end

local function exposeAnimal(animal, pressure, sources, surface, config, random)
    -- Dirt helps pathogens to survive; a clean barn still leaves some risk.
    local dirt = (animal.dirt + surface.dirt) / 2
    local hygieneFactor = 0.3 + 0.7 * dirt
    local function try(diseaseId, infectiousness, intensity, factor, rate)
        local risk, infected = Disease.evaluateExposure(infectiousness, intensity, 1, factor, 1, rate, random())
        if infected then animal.disease = Disease.applyExposure(animal.disease, diseaseId, risk) end
        return infected
    end
    if pressure > 0 then
        local source = sources[math.min(#sources, math.floor(random() * #sources) + 1)]
        if try(source.diseaseId, pressure, 1, hygieneFactor, config.disease.baseRate) then return end
    end
    if surface.contamination > 0 and try(SURFACE_DISEASE, Disease.getProfile(SURFACE_DISEASE).infectiousness,
        surface.contamination, hygieneFactor, config.disease.baseRate) then return end
    if dirt > 0 then try(SURFACE_DISEASE, 1, dirt * dirt, 1, config.disease.dirtInfectionRate) end
end

-- Only a long untreated illness kills, dirty animals more often.
local function isDying(animal, config, random)
    local disease = animal.disease
    if not isInfectious(disease) or disease.elapsedHours * 2 < Disease.getPhaseHours(disease) then return false end
    return random() < config.disease.deathRate * disease.severity * (1 + animal.dirt)
end

-- Returns the new state and the number of real animals that died.
function Simulation.killAnimal(state, id, index)
    local result = Simulation.validateState(state)
    local record = result.groups[id]
    if record == nil or record.animals[index] == nil then return result, 0 end
    local count = math.min(record.numAnimals, math.max(1, math.floor(getWeight(record) + 0.5)))
    -- The last one takes the free place, so all others keep their number.
    record.animals[index] = record.animals[#record.animals]
    table.remove(record.animals)
    record.numAnimals = record.numAnimals - count
    record.deaths = record.deaths + count
    result.carcasses = toCount(result.carcasses + count)
    fitAnimals(record, id)
    return result, count
end

-- Infection starts from an infectious animal, a contaminated barn or neglected dirt.
-- Second result: {[cohortId] = animals that died}. The caller removes them from the barn.
function Simulation.advanceHour(state, now, config, random)
    local result = Simulation.validateState(state)
    advanceSurface(result, now, config)
    local surface = Hygiene.getSurface(result.hygiene, SURFACE)
    local ids = Simulation.getGroupIds(result)

    local sources, total = {}, 0
    for _, id in ipairs(ids) do
        local record = result.groups[id]
        total = total + record.numAnimals
        for _, animal in ipairs(record.animals) do
            if isInfectious(animal.disease) then
                table.insert(sources, {id = id, diseaseId = animal.disease.diseaseId, weight = getWeight(record)})
            end
        end
    end

    local compliant = Hygiene.getCleanliness(result.hygiene, SURFACE) >= config.quarantine.hygieneThreshold
    local dying = {}
    for _, id in ipairs(ids) do
        local record = result.groups[id]
        local pressure = getPressure(id, result, sources, total, config)
        advanceAnimalDirt(record, surface.dirt, config)
        for index, animal in ipairs(record.animals) do
            if animal.disease.status == "susceptible" then
                exposeAnimal(animal, pressure, sources, surface, config, random)
            else
                animal.disease = Disease.advance(animal.disease, 1, config.disease.immunityHours)
                if isDying(animal, config, random) then table.insert(dying, {id = id, index = index}) end
            end
        end
        if isQuarantined(record) then
            record.quarantine = Quarantine.setHygieneCompliance(record.quarantine, compliant)
            -- A visibly sick cohort stays in quarantine even when the time is over.
            if Simulation.getNumSick(record) == 0 then
                record.quarantine = Quarantine.advance(record.quarantine, now)
            end
            if not record.quarantine.active then record.quarantine = nil end
        end
    end
    for id, away in pairs(result.away) do
        away.hours = away.hours + 1
        for _, animal in ipairs(away.record.animals) do
            animal.disease = Disease.advance(animal.disease, 1, config.disease.immunityHours)
        end
        if away.hours >= MAX_AWAY_HOURS then result.away[id] = nil end
    end

    local deaths = {}
    -- From the back, so the numbers of the others stay valid.
    for i = #dying, 1, -1 do
        local count
        result, count = Simulation.killAnimal(result, dying[i].id, dying[i].index)
        deaths[dying[i].id] = (deaths[dying[i].id] or 0) + count
    end
    for _, id in ipairs(Simulation.getGroupIds(result)) do
        local record = result.groups[id]
        if Simulation.getNumSick(record) == 0 then record.diagnosed = false end
    end
    for _, event in ipairs(Simulation.getEvents(state, result, config)) do
        if event.name ~= "dirty" then addLog(result, event.name, now, event.groupId, event.count) end
    end
    return result, deaths
end

-- Medicine is paid per infectious animal, the pickup per dead one, work by hand is free,
-- everything else has a fixed price.
function Simulation.getCost(state, actionName, groupId, config)
    local cost = config.costs[actionName] or 0
    if actionName == "removeCarcasses" then return cost * (state.carcasses or 0) end
    if actionName ~= "treatGroup" then return cost end
    local record = groupId ~= nil and state.groups[groupId] or nil
    return record ~= nil and cost * countAnimals(record, isInfectious) or 0
end

function Simulation.canRunAction(state, actionName, groupId, config, index)
    local surface = Hygiene.getSurface(state.hygiene, SURFACE)
    if actionName == "cleanBarn" then
        return surface.dirt >= MIN_LOAD
    elseif actionName == "disinfectBarn" then
        return surface.contamination >= MIN_LOAD and surface.pendingDisinfectantEffectiveness == 0
            and surface.dirt <= config.hygiene.requiredDirtThreshold
    elseif Simulation.CARE_ACTIONS[actionName] == "floor" then
        return surface.dirt > 0
    elseif actionName == "removeCarcasses" then
        return (state.carcasses or 0) > 0
    elseif actionName == "trackGerms" then
        return next(state.groups) ~= nil
    end
    local record = groupId ~= nil and state.groups[groupId] or nil
    if record == nil then return false end
    if actionName == "startQuarantine" then
        return not isQuarantined(record)
    elseif actionName == "requestRelease" then
        return isQuarantined(record) and not record.quarantine.releaseRequested
    elseif actionName == "examineGroup" then
        return not record.diagnosed and Simulation.getNumSick(record) > 0
    elseif actionName == "treatGroup" then
        return record.diagnosed == true and countAnimals(record, isInfectious) > 0
    elseif Simulation.CARE_ACTIONS[actionName] == "animal" then
        return record.animals[index] ~= nil and record.animals[index].dirt > 0
    end
    return false
end

-- Returns the new state and whether the action was carried out.
function Simulation.runAction(state, actionName, groupId, now, config, index)
    local result = Simulation.validateState(state)
    if not Simulation.canRunAction(result, actionName, groupId, config, index) then return result, false end
    if Simulation.CARE_ACTIONS[actionName] == nil and actionName ~= "requestRelease" then
        addLog(result, actionName, now, groupId, actionName == "removeCarcasses" and result.carcasses or 0,
            Simulation.getCost(result, actionName, groupId, config))
    end
    local care = Simulation.CARE_ACTIONS[actionName]
    if care == "floor" then
        local surface = Hygiene.getSurface(result.hygiene, SURFACE)
        result.hygiene = Hygiene.setLoad(result.hygiene, SURFACE, surface.dirt - config.care[actionName], surface.contamination)
    elseif care == "animal" then
        local animal = result.groups[groupId].animals[index]
        animal.dirt = math.max(0, animal.dirt - config.care[actionName])
    elseif actionName == "cleanBarn" then
        result.hygiene = Hygiene.cleanDirt(result.hygiene, SURFACE, config.hygiene.dirtRemoval)
    elseif actionName == "disinfectBarn" then
        result.hygiene = Hygiene.disinfect(
            result.hygiene, SURFACE, config.hygiene.disinfectionEffectiveness,
            config.hygiene.requiredDirtThreshold, now, config.hygiene.contactHours
        )
    elseif actionName == "startQuarantine" then
        result.groups[groupId].quarantine = Quarantine.createState(groupId, now, config.quarantine.durationHours)
    elseif actionName == "removeCarcasses" then
        result.carcasses = 0
    elseif actionName == "trackGerms" then
        local surface = Hygiene.getSurface(result.hygiene, SURFACE)
        result.hygiene = Hygiene.setLoad(result.hygiene, SURFACE, surface.dirt,
            surface.contamination + config.hygiene.bootContamination)
    elseif actionName == "examineGroup" then
        result.groups[groupId].diagnosed = true
    elseif actionName == "treatGroup" then
        for _, animal in ipairs(result.groups[groupId].animals) do animal.disease = Disease.treat(animal.disease) end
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

-- Share of the animals (0..1), of one group or the whole barn, that remains after the loss
-- of each sick one.
local function getRemaining(state, groupId, getLoss)
    local total, loss = 0, 0
    for id, record in pairs(state.groups) do
        if groupId == nil or id == groupId then
            total = total + record.numAnimals
            for _, animal in ipairs(record.animals) do
                if Disease.isSick(animal.disease) then loss = loss + getWeight(record) * getLoss(animal.disease.severity) end
            end
        end
    end
    return total > 0 and math.max(0, 1 - loss / total) or 1
end

-- Share of milk, eggs and wool that remains: the sicker an animal, the less it gives, down to none.
function Simulation.getProductivity(state, config)
    local full = config.disease.noOutputSeverity
    return getRemaining(state, nil, function(severity) return math.min(1, severity / full) end)
end

-- Share of the animals that are well enough to have offspring.
function Simulation.getFertileShare(state, groupId, config)
    return getRemaining(state, groupId, function(severity)
        return severity >= config.disease.breedingStopSeverity and 1 or 0
    end)
end

-- What a farmer should be told after the state changed from old to new.
function Simulation.getEvents(old, new, config)
    local events = {}
    for _, id in ipairs(Simulation.getGroupIds(new)) do
        local before, after = old.groups[id], new.groups[id]
        if before ~= nil then
            local wasSick, isSick = Simulation.getNumSick(before) > 0, Simulation.getNumSick(after) > 0
            local died = after.deaths - before.deaths
            if isSick and not wasSick then
                table.insert(events, {name = "outbreak", groupId = id})
            elseif wasSick and not isSick and died <= 0 then
                table.insert(events, {name = "recovered", groupId = id})
            end
            if died > 0 then table.insert(events, {name = "died", groupId = id, count = died}) end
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
        local numSick = Simulation.getNumSick(record)
        local sick = numSick > 0
        local compliant = isQuarantined(record) and cleanliness >= config.quarantine.hygieneThreshold
        total = total + 1
        healthy = healthy + 1 - (record.numAnimals > 0 and numSick / record.numAnimals or 0)
        if compliant or (not sick and not isQuarantined(record)) then contained = contained + 1 end
    end
    return {
        barnHygiene = cleanliness,
        disease = total > 0 and healthy / total or nil,
        quarantine = total > 0 and contained / total or nil
    }
end
