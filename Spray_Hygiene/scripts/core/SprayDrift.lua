-- Strong wind carries the spray sideways, so it lands beside the place under the boom.
AgriSystemsSprayHygiene = AgriSystemsSprayHygiene or {}
AgriSystemsSprayHygiene.SprayDrift = {}

local Drift = AgriSystemsSprayHygiene.SprayDrift

local function toFinite(value)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return 0 end
    return value
end

-- Offset in meters (x, z) and its length. The direction is where the wind blows to.
function Drift.getOffset(directionX, directionZ, speedMps)
    directionX, directionZ = toFinite(directionX), toFinite(directionZ)
    local length = math.sqrt(directionX * directionX + directionZ * directionZ)
    local tuning = AgriSystemsSprayHygiene.TUNING
    local distance = math.min(tuning.driftMaxOffset, (toFinite(speedMps) - tuning.driftCalmMps) * tuning.driftMetersPerMps)
    if length < 0.000001 or distance <= 0 then return 0, 0, 0 end
    return directionX / length * distance, directionZ / length * distance, distance
end
