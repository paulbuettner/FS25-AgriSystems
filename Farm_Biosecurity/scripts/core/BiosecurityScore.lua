AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}
AgriSystemsFarmBiosecurity.BiosecurityScore = {}

local Score = AgriSystemsFarmBiosecurity.BiosecurityScore

local function clamp(value)
    if type(value) ~= "number" or value ~= value then return 0 end
    return math.max(0, math.min(1, value))
end

-- Weighted 0..100 score. Components (0..1) without a measurement are left out
-- instead of counting as zero.
function Score.calculate(components, weights)
    local sum, weightSum = 0, 0
    for name, weight in pairs(weights) do
        if components[name] ~= nil then
            sum = sum + clamp(components[name]) * clamp(weight)
            weightSum = weightSum + clamp(weight)
        end
    end
    if weightSum <= 0 then return 0 end
    return math.floor(sum / weightSum * 100 + 0.5)
end
