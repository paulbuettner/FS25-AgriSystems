-- Strong wind carries the spray sideways, so it lands beside the place under the boom.
AgriSystemsSprayHygiene = AgriSystemsSprayHygiene or {}
AgriSystemsSprayHygiene.SprayDrift = {}

local Drift = AgriSystemsSprayHygiene.SprayDrift
local CALM_MPS = 3
local METERS_PER_MPS = 0.5
local MAX_OFFSET = 3

local function toFinite(value)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return 0 end
    return value
end

-- Offset in meters (x, z) and its length. The direction is where the wind blows to.
function Drift.getOffset(directionX, directionZ, speedMps)
    directionX, directionZ = toFinite(directionX), toFinite(directionZ)
    local length = math.sqrt(directionX * directionX + directionZ * directionZ)
    local distance = math.min(MAX_OFFSET, (toFinite(speedMps) - CALM_MPS) * METERS_PER_MPS)
    if length < 0.000001 or distance <= 0 then return 0, 0, 0 end
    return directionX / length * distance, directionZ / length * distance, distance
end
