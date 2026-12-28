-- Test help for the host: reads and sets single values of a barn state.
AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.DebugValues = {}

local Debug = AgriSystemsFarmBiosecurity.DebugValues
local Simulation = AgriSystemsFarmBiosecurity.Simulation
local Disease = AgriSystemsFarmBiosecurity.DiseaseModel
local Quarantine = AgriSystemsFarmBiosecurity.Quarantine
local PERCENT = {0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1}

-- Order of the menu option. Targets with "isGroup" need a selected animal group.
-- The barn itself carries out the targets with "isCommand", they jump back to the first value.
Debug.TARGETS = {
    {name = "dirt", values = PERCENT},
    {name = "contamination", values = PERCENT},
    {name = "animalDirt", isGroup = true, values = PERCENT},
    {name = "sickShare", isGroup = true, values = PERCENT},
    {name = "status", isGroup = true, values = {"susceptible", "incubating", "infectious", "recovering", "recovered"}},
    {name = "disease", isGroup = true, values = {"none", unpack(Disease.getProfileIds())}},
    {name = "severity", isGroup = true, values = PERCENT},
    {name = "phaseHours", isGroup = true, values = {0, 6, 12, 23, 48, 71, 95, 119, 240, 719}},
    {name = "quarantineHours", isGroup = true, values = {0, 1, 6, 12, 24, 48, 72, 168}}, -- 0: no quarantine
    {name = "advanceHours", isCommand = true, values = {0, 1, 24}},
    {name = "kill", isGroup = true, isCommand = true, values = {0, 1}}
}

local function setSick(disease, status)
    disease.status = status
    disease.elapsedHours = 0
    disease.diseaseId = disease.diseaseId or "respiratory"
    disease.severity = Disease.getProfile(disease.diseaseId).severity
end

local function setIllness(animal, groupId, name, value, config)
    local disease = animal.disease
    if name == "status" then
        if value == "infectious" or value == "recovering" then
            setSick(disease, value)
        else
            disease.status, disease.elapsedHours, disease.severity = value, 0, 0
            if value == "incubating" then disease.diseaseId = disease.diseaseId or "respiratory" end
        end
    elseif name == "disease" and value == "none" then
        animal.disease = Disease.createGroupState(groupId)
    elseif name == "disease" then
        disease.diseaseId = value
        if disease.status == "susceptible" or disease.status == "recovered" then setSick(disease, "infectious") end
    elseif name == "severity" then
        if value > 0 and not Disease.isSick(disease) then setSick(disease, "infectious") end
        disease.severity = value
    elseif name == "phaseHours" and disease.status ~= "susceptible" then
        -- Stop one hour before the next phase, so the change can be watched.
        disease.elapsedHours = math.min(value, Disease.getPhaseHours(disease, config.disease.immunityHours) - 1)
    end
end

-- Returns a new state. Illness values apply to all animals of the group and make healthy ones sick.
function Debug.set(state, name, groupId, value, now, config)
    local result = Simulation.validateState(state)
    local barn = Simulation.getBarn(result)
    if name == "dirt" then
        result.hygiene = Simulation.setBarnLoad(result.hygiene, value, barn.contamination)
        return result
    elseif name == "contamination" then
        result.hygiene = Simulation.setBarnLoad(result.hygiene, barn.dirt, value)
        return result
    end
    local record = groupId ~= nil and result.groups[groupId] or nil
    if record == nil then return result end
    if name == "quarantineHours" then
        record.quarantine = value > 0 and Quarantine.createState(groupId, now, value) or nil
        return Simulation.validateState(result)
    end
    local numSick = name == "sickShare" and math.ceil(value * #record.animals) or 0
    for index, animal in ipairs(record.animals) do
        if name == "animalDirt" then
            animal.dirt = value
        elseif name == "sickShare" then
            setIllness(animal, groupId, "status", index <= numSick and "infectious" or "susceptible", config)
        else
            setIllness(animal, groupId, name, value, config)
        end
    end
    return Simulation.validateState(result)
end

-- Position of the current value in the list of its target, for numbers the nearest one.
function Debug.getIndex(state, target, groupId, now)
    local current = 0
    if target.isCommand then
        return 1
    elseif not target.isGroup then
        current = Simulation.getBarn(state)[target.name]
    else
        local record = groupId ~= nil and state.groups[groupId] or nil
        if record == nil then return 1 end
        if target.name == "quarantineHours" then
            current = record.quarantine ~= nil and math.max(1, Quarantine.getRemainingHours(record.quarantine, now)) or 0
        elseif target.name == "animalDirt" then
            current = Simulation.getAnimalDirt(record)
        elseif target.name == "sickShare" then
            current = record.numAnimals > 0 and Simulation.getNumSick(record) / record.numAnimals or 0
        else
            local fields = {status = "status", disease = "diseaseId", severity = "severity", phaseHours = "elapsedHours"}
            current = Simulation.getDisease(groupId, record)[fields[target.name]] or "none"
        end
    end
    local best, bestDistance = 1, math.huge
    for index, value in ipairs(target.values) do
        if value == current then return index end
        if type(value) == "number" and math.abs(value - current) < bestDistance then
            best, bestDistance = index, math.abs(value - current)
        end
    end
    return best
end
