-- Where the boom is and what reaches the ground: failed nozzles leave untreated strips and
-- strong wind moves the spray. The native function still does all the work, it only gets
-- other areas. Fill level, spray usage and workAreaParameters stay untouched.
AgriSystemsBoom = {}

local Boom = AgriSystemsBoom
local Mod = AgriSystemsSprayHygiene
local SPEC_TABLE_NAME = "spec_" .. (g_currentModName or "FS25_AgriSystems_SprayHygiene") .. ".agriSystemsSprayer"
local PRECISION_SPRAYER = "spec_FS25_precisionFarming.extendedSprayer"
local BILL_STEP = 25

-- Only these products go through fine nozzles, spreaders and slurry tools do not block.
function Boom.isLiquid(fillType)
    return fillType == FillType.HERBICIDE or fillType == FillType.LIQUIDFERTILIZER
end

local function getLocalX(vehicle, node)
    local x = worldToLocal(vehicle.rootNode, getWorldTranslation(node))
    return x
end

local function getSprayAreas(vehicle)
    local areas, sprayType = {}, vehicle:getActiveSprayType()
    for _, area in ipairs(vehicle.spec_workArea ~= nil and vehicle.spec_workArea.workAreas or {}) do
        if area.type == WorkAreaType.SPRAYER
            and (area.sprayType == nil or sprayType == nil or area.sprayType == sprayType.index) then
            table.insert(areas, area)
        end
    end
    return areas
end

-- Both ends of the boom in meters from the middle of the machine, nil without a boom.
function Boom.getEnds(vehicle)
    local left, right = math.huge, -math.huge
    for _, area in ipairs(getSprayAreas(vehicle)) do
        local x1, x2 = getLocalX(vehicle, area.start), getLocalX(vehicle, area.width)
        left, right = math.min(left, x1, x2), math.max(right, x1, x2)
    end
    if left > right then return nil end
    return left, right
end

function Boom.getPlaces(vehicle)
    local left, right = Boom.getEnds(vehicle)
    if left == nil then return 1, 1 end
    return Mod.NozzleModel.getPlaces(left, right)
end

-- World position of a nozzle place on the ground side of the boom, nil outside of the boom.
function Boom.getPlacePosition(vehicle, place)
    local center = Mod.NozzleModel.getPlaceCenter(place)
    for _, area in ipairs(getSprayAreas(vehicle)) do
        local x1, x2 = getLocalX(vehicle, area.start), getLocalX(vehicle, area.width)
        if center >= math.min(x1, x2) - 0.5 and center <= math.max(x1, x2) + 0.5 then
            local share = math.abs(x2 - x1) > 0.01 and math.max(0, math.min(1, (center - x1) / (x2 - x1))) or 0
            local sx, sy, sz = getWorldTranslation(area.start)
            local wx, wy, wz = getWorldTranslation(area.width)
            return sx + (wx - sx) * share, sy + (wy - sy) * share, sz + (wz - sz) * share
        end
    end
    return nil
end

-- Offset by the wind in meters (x, z) and its length.
function Boom.getDrift()
    local config, environment = Mod.CONFIG, g_currentMission.environment
    local weather = environment ~= nil and environment.weather or nil
    local updater = weather ~= nil and weather.windUpdater or nil
    if config == nil or config.enabled == false or config.windDriftEnabled == false
        or updater == nil or updater.getCurrentValues == nil then return 0, 0, 0 end
    return Mod.SprayDrift.getOffset(updater:getCurrentValues())
end

-- Whether the spray lands on a field behind the border of the worked land that belongs to somebody else.
function Boom.getHitsNeighbour(vehicle)
    local dx, dz, distance = Boom.getDrift()
    if distance <= 0 then return false end
    for _, area in ipairs(getSprayAreas(vehicle)) do
        for _, node in ipairs({area.start, area.width}) do
            local x, y, z = getWorldTranslation(node)
            local here = g_farmlandManager:getFarmlandIdAtWorldPosition(x, z)
            local there = g_farmlandManager:getFarmlandIdAtWorldPosition(x + dx, z + dz)
            if there ~= here and g_farmlandManager:getFarmlandOwner(there) ~= vehicle:getActiveFarm()
                and FSDensityMapUtil.getFieldDataAtWorldPosition(x + dx, y, z + dz) then
                return true
            end
        end
    end
    return false
end

-- Server, about once per second of spraying: the neighbour sends a bill for herbicide on the field.
function Boom.chargeDrift(vehicle, elapsedMs)
    local spec, config = vehicle[SPEC_TABLE_NAME], Mod.CONFIG
    if vehicle.spec_sprayer.workAreaParameters.sprayFillType ~= FillType.HERBICIDE
        or not Boom.getHitsNeighbour(vehicle) then return end
    local _, _, distance = Boom.getDrift()
    local area = distance * vehicle:getLastSpeed() / 3.6 * elapsedMs / 1000
    spec.driftBill = (spec.driftBill or 0) + area * config.drift.compensationPerSquareMeter
    if spec.driftBill >= BILL_STEP then
        g_farmManager:updateFarmStats(vehicle:getActiveFarm(), "expenses", spec.driftBill)
        g_currentMission:addMoney(-spec.driftBill, vehicle:getActiveFarm(), MoneyType.VEHICLE_RUNNING_COSTS, true, true)
        spec.driftBill = 0
    end
end

local function createNodes(spec)
    local nodes = {}
    for _, name in ipairs({"start", "width", "height"}) do
        nodes[name] = createTransformGroup("agsSpray_" .. name)
        link(getRootNode(), nodes[name])
    end
    spec.areaNodes = nodes
    return nodes
end

function Boom.deleteNodes(spec)
    for _, node in pairs(spec.areaNodes or {}) do delete(node) end
    spec.areaNodes = nil
end

-- Runs on the server and, for nearby clients, on their machine as the native function does.
function Boom.processArea(vehicle, superFunc, workArea, dt)
    local config, spec = Mod.CONFIG, vehicle[SPEC_TABLE_NAME]
    local parameters, precision = vehicle.spec_sprayer.workAreaParameters, vehicle[PRECISION_SPRAYER]
    -- Precision Farming writes its nitrogen and lime maps for the whole boom, so both must match there.
    if config == nil or config.enabled == false or spec == nil or not Boom.isLiquid(parameters.sprayFillType)
        or (precision ~= nil and (precision.isFertilizing or precision.isLiming)) then
        return superFunc(vehicle, workArea, dt)
    end
    local dx, dz, distance = Boom.getDrift()
    local parts = {{0, 1}}
    if config.stripsEnabled ~= false then
        parts = Mod.NozzleModel.getWorkingParts(
            getLocalX(vehicle, workArea.start), getLocalX(vehicle, workArea.width),
            Mod.SprayerCondition.getAverageBlockage(spec.condition) or 0, spec.condition.replacedNozzles)
    end
    if distance <= 0 and #parts == 1 and parts[1][1] == 0 and parts[1][2] == 1 then
        return superFunc(vehicle, workArea, dt)
    end

    local nodes = spec.areaNodes or createNodes(spec)
    local sx, sy, sz = getWorldTranslation(workArea.start)
    local wx, wy, wz = getWorldTranslation(workArea.width)
    local hx, hy, hz = getWorldTranslation(workArea.height)
    local part = setmetatable(
        {start = nodes.start, width = nodes.width, height = nodes.height},
        {__index = workArea, __newindex = workArea}
    )
    -- With every nozzle failed the native function still has to run, or no product would be used:
    -- it gets an area without any size.
    local isDry = #parts == 0
    if isDry then parts = {{0, 0}} end
    local changedArea, totalArea = 0, 0
    for _, range in ipairs(parts) do
        local from, to = range[1], range[2]
        local ox, oy, oz = (wx - sx) * from, (wy - sy) * from, (wz - sz) * from
        setWorldTranslation(nodes.start, sx + ox + dx, sy + oy, sz + oz + dz)
        setWorldTranslation(nodes.width, sx + (wx - sx) * to + dx, sy + (wy - sy) * to, sz + (wz - sz) * to + dz)
        if isDry then
            setWorldTranslation(nodes.height, sx + dx, sy, sz + dz)
        else
            setWorldTranslation(nodes.height, hx + ox + dx, hy + oy, hz + oz + dz)
        end
        local changed, total = superFunc(vehicle, part, dt)
        changedArea, totalArea = changedArea + (changed or 0), totalArea + (total or 0)
    end
    return changedArea, totalArea
end
