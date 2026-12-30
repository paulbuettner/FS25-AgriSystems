-- Replacing a single nozzle: walk up to a bad one on the unfolded boom and press the activate key.
AgriSystemsNozzleService = {}

local Service = AgriSystemsNozzleService
local Mod = AgriSystemsSprayHygiene
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_" .. (g_currentModName or "FS25_AgriSystems_SprayHygiene") .. ".agriSystemsSprayer"
local SEARCH_MS = 300
local REACH, SEARCH_RADIUS = 2, 40

-- The bad nozzle closest to a point, nil when none is within reach.
function Service.findNozzle(x, z, farmId)
    local best, bestPlace, bestDistance = nil, nil, REACH
    for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
        local spec = vehicle[SPEC_TABLE_NAME]
        if spec ~= nil and vehicle.rootNode ~= nil and vehicle:getOwnerFarmId() == farmId
            and (vehicle.getIsUnfolded == nil or vehicle:getIsUnfolded()) then
            local vx, _, vz = getWorldTranslation(vehicle.rootNode)
            if MathUtil.vector2Length(vx - x, vz - z) < SEARCH_RADIUS then
                local blockage = Mod.SprayerCondition.getAverageBlockage(spec.condition) or 0
                local first, last = AgriSystemsBoom.getPlaces(vehicle)
                for place = first, last do
                    if Mod.NozzleModel.hasSymptom(place, blockage, spec.condition.replacedNozzles) then
                        local nx, _, nz = AgriSystemsBoom.getPlacePosition(vehicle, place)
                        local distance = nx ~= nil and MathUtil.vector2Length(nx - x, nz - z) or math.huge
                        if distance < bestDistance then best, bestPlace, bestDistance = vehicle, place, distance end
                    end
                end
            end
        end
    end
    return best, bestPlace, bestDistance
end

function Service:update(dt)
    if dt == nil then return end -- the activatable objects system calls this too, without dt
    if g_client == nil or g_currentMission == nil or g_localPlayer == nil then return end
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 then return end
    self.timer = SEARCH_MS
    local config, vehicle, place, distance = Mod.CONFIG, nil, nil, nil
    if config ~= nil and config.enabled ~= false and not g_localPlayer:getIsInVehicle() then
        local x, _, z = g_localPlayer:getPosition()
        vehicle, place, distance = Service.findNozzle(x, z, g_currentMission:getFarmId())
    end
    self.vehicle, self.place, self.distance = vehicle, place, distance
    if vehicle ~= nil then
        self.activateText = string.format(g_i18n:getText("ags_nozzle_replace", MOD_NAME),
            g_i18n:formatMoney(config.engineering.nozzleCost, 0, true, true))
    end
    if (vehicle ~= nil) ~= (self.isRegistered == true) then
        self.isRegistered = vehicle ~= nil
        if self.isRegistered then
            g_currentMission.activatableObjectsSystem:addActivatable(self)
        else
            g_currentMission.activatableObjectsSystem:removeActivatable(self)
        end
    end
end

-- Interface of the activatable objects system.
function Service:getIsActivatable()
    return self.vehicle ~= nil and not self.vehicle.isDeleted
end

function Service:getDistance(x, y, z)
    return self.distance or math.huge
end

function Service:run()
    if not self:getIsActivatable() then return end
    local text = self.vehicle:getAgriSystemsNozzleObstacle(self.place)
    if text ~= nil then
        g_currentMission:showBlinkingWarning(g_i18n:getText(text, MOD_NAME), 2000)
    else
        AgriSystemsCleaningActionEvent.sendEvent(self.vehicle, "replaceNozzle", self.place)
        self.timer = SEARCH_MS
    end
end

function Service:deleteMap()
    self.vehicle, self.isRegistered = nil, nil
end

addModEventListener(Service)
