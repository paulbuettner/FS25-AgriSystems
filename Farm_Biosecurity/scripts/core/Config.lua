AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.Config = {}

local Config = AgriSystemsFarmBiosecurity.Config

-- Every value as {default, minimum, maximum}. Rates are per in-game hour.
local VALUES = {
    quarantine = {
        durationHours = {48, 1, 720},
        hygieneThreshold = {0.7, 0, 1},
        transmissionFactor = {0.3, 0, 1}
    },
    disease = {
        arrivalRisk = {0.1, 0, 1},
        baseRate = {0.03, 0, 1},
        dirtInfectionRate = {0.0015, 0, 1}, -- at full dirt, falls with the square of the dirt
        sheddingPerHour = {0.03, 0, 1},
        immunityHours = {360, 1, 100000},
        productivityLoss = {0.6, 0, 1} -- at full severity in the whole barn
    },
    hygiene = {
        dirtPerHour = {0.003, 0, 1},
        dirtPerHourFullBarn = {0.006, 0, 1},
        fullBarnAnimals = {50, 1, 10000},
        contaminationDecay = {0.01, 0, 1},
        dirtRemoval = {0.9, 0, 1},
        disinfectionEffectiveness = {0.85, 0, 1},
        requiredDirtThreshold = {0.2, 0, 1},
        contactHours = {1, 0, 24},
        dirtyThreshold = {0.5, 0, 1}
    },
    costs = {
        cleanBarn = {150, 0, 100000},
        disinfectBarn = {250, 0, 100000},
        treatGroup = {25, 0, 100000} -- per animal
    },
    scoreWeights = {
        quarantine = {0.3, 0, 1},
        disease = {0.4, 0, 1},
        barnHygiene = {0.3, 0, 1}
    }
}

local function clamp(value, minimum, maximum, fallback)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return fallback
    end
    return math.max(minimum, math.min(maximum, value))
end

function Config.validate(candidate)
    local result = {}
    candidate = type(candidate) == "table" and candidate or {}
    for section, values in pairs(VALUES) do
        local source = type(candidate[section]) == "table" and candidate[section] or {}
        result[section] = {}
        for key, range in pairs(values) do
            result[section][key] = clamp(source[key], range[2], range[3], range[1])
        end
    end
    return result
end

function Config.createDefaults()
    return Config.validate(nil)
end
