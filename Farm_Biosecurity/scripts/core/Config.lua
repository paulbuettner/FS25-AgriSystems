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
        baseRate = {0.05, 0, 1},
        dirtInfectionRate = {0.001, 0, 1}, -- per animal at full dirt, falls with the square of the dirt
        deathRate = {0.004, 0, 1}, -- per hour at full severity, in the second half of an untreated illness
        sheddingPerHour = {0.03, 0, 1},
        immunityHours = {360, 1, 100000},
        carcassPerHour = {0.02, 0, 1}, -- germs per dead animal that lies in the barn
        noOutputSeverity = {0.5, 0.01, 1}, -- this sick an animal gives nothing at all, below it less
        breedingStopSeverity = {0.3, 0, 1} -- this sick an animal has no offspring
    },
    animals = {
        dirtPerHour = {0.004, 0, 1}
    },
    -- Dirt removed per half second of work by hand.
    care = {
        brushAnimal = {0.04, 0, 1},
        washAnimal = {0.08, 0, 1},
        washFloor = {0.01, 0, 1},
        scrapeFloor = {0.02, 0, 1}
    },
    hygiene = {
        dirtPerHour = {0.003, 0, 1},
        dirtPerHourFullBarn = {0.006, 0, 1},
        fullBarnAnimals = {50, 1, 10000},
        contaminationDecay = {0.01, 0, 1},
        dirtRemoval = {0.9, 0, 1},
        bootContamination = {0.1, 0, 1}, -- germs one pair of dirty boots brings into a barn
        disinfectionEffectiveness = {0.85, 0, 1},
        requiredDirtThreshold = {0.2, 0, 1},
        contactHours = {1, 0, 24},
        dirtyThreshold = {0.5, 0, 1}
    },
    costs = {
        cleanBarn = {150, 0, 100000},
        disinfectBarn = {250, 0, 100000},
        treatGroup = {25, 0, 100000}, -- per infectious animal
        examineGroup = {80, 0, 100000},
        removeCarcasses = {60, 0, 100000} -- per dead animal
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
