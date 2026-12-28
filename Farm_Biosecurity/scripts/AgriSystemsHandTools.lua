-- Cleaning by hand with tools of the base game: the horse brush also works on other animals,
-- the high-pressure washer cleans animals and floors, a shovel scrapes the floor.
-- Runs on the machine of the player, the barn on the server does the actual cleaning.
AgriSystemsHandTools = {}

local Tools = AgriSystemsHandTools
local MOD_NAME = g_currentModName
local Visuals = AgriSystemsBarnVisuals
local STEP_MS = 500
local WASH_RANGE, SHOVEL_RANGE = 1.8, 2.2
local MIN_SHOVEL_SPEED_KMH = 1

local function getAnimalText(key, animal)
    local text = string.format(g_i18n:getText(key, MOD_NAME),
        AgriSystemsHusbandry.getCohortTitle(animal.groupId), math.ceil(animal.state.dirt * 100))
    if AgriSystemsFarmBiosecurity.DiseaseModel.isSick(animal.state.disease) then
        text = string.format("%s, %s", text, g_i18n:getText("agsBio_sign_sick", MOD_NAME))
    end
    return text
end

-- Sends one step of work every half second.
function Tools:work(dt, actionName, barn, animal, x, z)
    self.stepMs = (self.stepMs or 0) + dt
    if self.stepMs < STEP_MS then return end
    self.stepMs = 0
    AgriSystemsBiosecurityActionEvent.sendEvent(barn, actionName, animal ~= nil and animal.groupId or nil,
        animal ~= nil and animal.index or nil)
    if animal ~= nil then
        Visuals:showAnimalDirt(animal)
    else
        Visuals:trimPatches(barn, x, z)
    end
end

-- Same feedback as for a horse: text, moving brush and sound.
local function showBrushing(tool, spec, animal)
    spec.targetedHusbandry = animal.barn
    spec.targetedHusbandryId, spec.targetedClusterId = nil, nil
    if spec.targetedHusbandryIdSent ~= nil then
        spec.targetedHusbandryIdSent, spec.targetedClusterIdSent = nil, nil
        tool:raiseDirtyFlags(spec.dirtyFlag)
    end
    g_inputBinding:setActionEventText(spec.activateActionEventId, getAnimalText("agsBio_brush", animal))
    g_inputBinding:setActionEventActive(spec.activateActionEventId, true)
    local isPlaying = g_soundManager:getIsSamplePlaying(spec.samples.cleaning)
    if spec.isCleaning then
        if spec.brushNode ~= nil then
            local swing = math.sin(g_time * 0.25 * math.pi)
            setTranslation(spec.brushNode, spec.originalPos[1] + swing * 0.005, spec.originalPos[2] + swing * 0.001,
                spec.originalPos[3] + swing * 0.05)
        end
        if not isPlaying then g_soundManager:playSample(spec.samples.cleaning) end
    elseif isPlaying then
        g_soundManager:stopSample(spec.samples.cleaning)
    end
end

function Tools.updateBrush(tool, superFunc, dt)
    local player, spec = tool:getCarryingPlayer(), tool.spec_horseBrush
    local animal = nil
    if player ~= nil and player.isOwner then
        animal = Visuals:getAnimal(player.targeter:getClosestTargetedNodeFromType(HandToolHorseBrush), player.farmId)
    end
    if animal ~= nil and not animal.hasOwnDirt then
        showBrushing(tool, spec, animal)
    else
        superFunc(tool, dt)
    end
    if animal ~= nil and spec.isCleaning then Tools:work(dt, "brushAnimal", animal.barn, animal) end
end

function Tools:onWasherHit(node, x, y, z)
    if node ~= 0 then self.hit = {node = node, x = x, y = y, z = z} end
    return false
end

function Tools.updateWasher(tool, superFunc, dt)
    superFunc(tool, dt)
    local player, spec = tool:getCarryingPlayer(), tool.spec_highPressureWasherLance
    if player == nil or not player.isOwner or not spec.isActivated or spec.targetedVehicleId ~= nil then return end
    local x, y, z = getWorldTranslation(spec.raycastNode)
    local dx, dy, dz = localDirectionToWorld(spec.raycastNode, 0, 0, 1)
    Tools.hit = nil
    raycastClosest(x, y, z, dx, dy, dz, spec.washDistance, "onWasherHit", Tools, CollisionFlag.ANIMAL + Visuals.FLOOR_MASK)
    local hit = Tools.hit
    if hit == nil then return end
    local animal = Visuals:getAnimal(hit.node, player.farmId)
    if animal ~= nil then
        g_inputBinding:setActionEventText(spec.activateActionEventId, getAnimalText("agsBio_wash", animal))
        Tools:work(dt, "washAnimal", animal.barn, animal)
        return
    end
    local barn = Visuals:findPatch(hit.x, hit.y, hit.z, WASH_RANGE, player.farmId)
    if barn ~= nil then Tools:work(dt, "washFloor", barn, nil, hit.x, hit.z) end
end

-- Driving over the dirt with a lowered shovel or bucket scrapes it away.
function Tools:updateShovel(dt)
    local vehicle = g_localPlayer ~= nil and g_localPlayer:getCurrentVehicle() or nil
    if vehicle == nil or vehicle:getLastSpeed() < MIN_SHOVEL_SPEED_KMH then return end
    for _, child in pairs(vehicle.rootVehicle.childVehicles) do
        for _, shovelNode in pairs(child.spec_shovel ~= nil and child.spec_shovel.shovelNodes or {}) do
            local x, y, z = getWorldTranslation(shovelNode.node)
            local barn = Visuals:findPatch(x, y, z, SHOVEL_RANGE, g_currentMission:getFarmId())
            if barn ~= nil then
                self:work(dt, "scrapeFloor", barn, nil, x, z)
                return
            end
        end
    end
end

function Tools:update(dt)
    if g_client ~= nil and g_currentMission ~= nil then self:updateShovel(dt) end
end

-- The engine looks the listener up by name on every call, so replacing the function is enough.
local function hook(class, name, callback)
    if class == nil or class.onUpdate == nil then
        Logging.warning("[%s] Cleaning by hand: %s is not available in this game version", MOD_NAME, name)
        return
    end
    local superFunc = class.onUpdate
    class.onUpdate = function(tool, dt) return callback(tool, superFunc, dt) end
end

function Tools:loadMap()
    if self.isInstalled then return end
    self.isInstalled = true
    hook(HandToolHorseBrush, "HandToolHorseBrush", Tools.updateBrush)
    hook(HandToolHPWLance, "HandToolHPWLance", Tools.updateWasher)
end

addModEventListener(Tools)
