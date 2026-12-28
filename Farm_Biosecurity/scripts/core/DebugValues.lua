-- Test help for the host: reads and sets single values of a barn state.
AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.DebugValues = {}

local Debug = AgriSystemsFarmBiosecurity.DebugValues
local Simulation = AgriSystemsFarmBiosecurity.Simulation
local Disease = AgriSystemsFarmBiosecurity.DiseaseModel
local Quarantine = AgriSystemsFarmBiosecurity.Quarantine
local PERCENT = {0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1}

-- Order of the menu option. Targets with "isGroup" need a selected animal group.
Debug.TARGETS = {
    {name = "dirt", values = PERCENT},
    {name = "contamination", values = PERCENT},
    {name = "status", isGroup = true, values = {"susceptible", "incubating", "infectious", "recovering", "recovered"}},
    {name = "disease", isGroup = true, values = {"none", unpack(Disease.getProfileIds())}},
    {name = "severity", isGroup = true, values = PERCENT},
    {name = "phaseHours", isGroup = true, values = {0, 6, 12, 23, 48, 71, 95, 119, 240, 719}},
    {name = "quarantineHours", isGroup = true, values = {0, 1, 6, 12, 24, 48, 72, 168}}, -- 0: no quarantine
    {name = "advanceHours", values = {0, 1, 24}} -- fast-forward, carried out by the barn itself
}

local function setSick(disease, status)
    disease.status = status
    disease.elapsedHours = 0
    disease.diseaseId = disease.diseaseId or "respiratory"
    disease.severity = Disease.getProfile(disease.diseaseId).severity
end

-- Returns a new state. Illness values on a healthy group make it sick, they would be lost otherwise.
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
    local disease = record.disease
    if name == "status" then
        if value == "infectious" or value == "recovering" then
            setSick(disease, value)
        else
            disease.status, disease.elapsedHours, disease.severity = value, 0, 0
            if value == "incubating" then disease.diseaseId = disease.diseaseId or "respiratory" end
        end
    elseif name == "disease" and value == "none" then
        record.disease = Disease.createGroupState(groupId)
    elseif name == "disease" then
        disease.diseaseId = value
        if disease.status == "susceptible" or disease.status == "recovered" then setSick(disease, "infectious") end
    elseif name == "severity" then
        if value > 0 and not Disease.isSick(disease) then setSick(disease, "infectious") end
        disease.severity = value
    elseif name == "phaseHours" and disease.status ~= "susceptible" then
        -- Stop one hour before the next phase, so the change can be watched.
        disease.elapsedHours = math.min(value, Disease.getPhaseHours(disease, config.disease.immunityHours) - 1)
    elseif name == "quarantineHours" then
        record.quarantine = value > 0 and Quarantine.createState(groupId, now, value) or nil
    end
    return Simulation.validateState(result)
end

-- Position of the current value in the list of its target, for numbers the nearest one.
function Debug.getIndex(state, target, groupId, now)
    local current
    if not target.isGroup then
        current = Simulation.getBarn(state)[target.name] or 0
    else
        local record = groupId ~= nil and state.groups[groupId] or nil
        if record == nil then return 1 end
        if target.name == "quarantineHours" then
            current = record.quarantine ~= nil and math.max(1, Quarantine.getRemainingHours(record.quarantine, now)) or 0
        else
            local fields = {status = "status", disease = "diseaseId", severity = "severity", phaseHours = "elapsedHours"}
            current = record.disease[fields[target.name]] or "none"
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
