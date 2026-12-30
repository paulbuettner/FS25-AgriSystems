-- Germs travel on boots from a sick or dirty barn to the next one, unless the player disinfects
-- them at a barn first. Every player tracks the own boots, the server only adds the germs.
AgriSystemsBoots = {}

local Boots = AgriSystemsBoots
local Mod = AgriSystemsFarmBiosecurity
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local CHECK_MS = 500
local TOUCH_DISTANCE = 4 -- this close to an animal you are in the barn
local BARN_DISTANCE = 25

local function isGermy(state)
    if Mod.Simulation.getBarn(state).contamination >= Mod.TUNING.germyBarn then return true end
    for _, record in pairs(state.groups) do
        if Mod.Simulation.getNumSick(record) > 0 then return true end
    end
    return false
end

-- The own barn whose animals the player stands at, and the distance to the closest own barn.
function Boots.findBarn(x, z)
    local touched, nearest, farmId = nil, math.huge, g_currentMission:getFarmId()
    for barn, data in pairs(AgriSystemsBarnVisuals.barns) do
        if barn.rootNode ~= nil and barn:getOwnerFarmId() == farmId then
            local bx, _, bz = getWorldTranslation(barn.rootNode)
            nearest = math.min(nearest, MathUtil.vector2Length(bx - x, bz - z))
            for _, animal in ipairs(data.animals) do
                if entityExists(animal.node) then
                    local ax, _, az = getWorldTranslation(animal.node)
                    if MathUtil.vector2Length(ax - x, az - z) < TOUCH_DISTANCE then touched = barn end
                end
            end
        end
    end
    return touched, nearest
end

function Boots:update(dt)
    if dt == nil then return end -- the activatable objects system calls this too, without dt
    if g_client == nil or g_currentMission == nil or g_localPlayer == nil then return end
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 then return end
    self.timer = CHECK_MS
    local isOnFoot = not g_localPlayer:getIsInVehicle()
    local touched, nearest = nil, math.huge
    if isOnFoot then
        local x, _, z = g_localPlayer:getPosition()
        touched, nearest = Boots.findBarn(x, z)
    end
    if self.source ~= nil and g_time - self.since > Mod.TUNING.germyBootsMs then self.source = nil end
    if touched ~= nil then
        if self.source ~= nil and self.source ~= touched then
            AgriSystemsBiosecurityActionEvent.sendEvent(touched, "trackGerms")
            self.source = nil
        end
        if isGermy(touched[SPEC_TABLE_NAME].state) then self.source, self.since = touched, g_time end
    end
    self.distance = nearest
    local isShown = self.source ~= nil and touched == nil and nearest < BARN_DISTANCE
    if isShown ~= (self.isRegistered == true) then
        self.isRegistered = isShown
        if isShown then
            self.activateText = g_i18n:getText("agsBio_boots_clean", MOD_NAME)
            g_currentMission.activatableObjectsSystem:addActivatable(self)
        else
            g_currentMission.activatableObjectsSystem:removeActivatable(self)
        end
    end
end

-- Interface of the activatable objects system.
function Boots:getIsActivatable()
    return self.source ~= nil
end

function Boots:getDistance(x, y, z)
    return self.distance or math.huge
end

function Boots:run()
    self.source, self.timer = nil, 0
    g_currentMission:showBlinkingWarning(g_i18n:getText("agsBio_boots_done", MOD_NAME), 2000)
end

function Boots:deleteMap()
    self.source, self.isRegistered = nil, nil
end

addModEventListener(Boots)
