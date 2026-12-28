-- Shows neglect in the world: dirt patches on the floor, dirty animals and barn parts,
-- and a warning symbol above barns with sick animals or heavy dirt. Client side only.
AgriSystemsBarnVisuals = {}

local Visuals = AgriSystemsBarnVisuals
local Mod = AgriSystemsFarmBiosecurity
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local PATCH_FILENAME = Utils.getFilename("Assets/dirtPatches.i3d", g_currentModDirectory)
local REFRESH_MS = 3000
local VIEW_DISTANCE = 200
local ANIMAL_RADIUS = 150
local MAX_PATCHES = 24
local PATCH_SPACING = 1.6
local FIRST_PATCH_DIRT = 0.1
local FLOOR_MASK = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.ROAD + CollisionFlag.BUILDING
local MAX_NODES = 4000
local MAX_ANIMAL_NODES = 800
local SYMBOL_HEIGHT = 7
local SLOT_DIRT, SLOT_SICK = 3, 4

Visuals.barns = {}
Visuals.loggedTypes = {}

function Visuals:loadMap()
    if g_client == nil then return end
    self.symbol = Overlay.new(AgriSystemsBiosecurityGui.ICON_FILENAME, 0, 0, 0.022, 0.022 * g_screenAspectRatio)
    self.patchRequest = g_i3DManager:loadSharedI3DFileAsync(PATCH_FILENAME, false, false, self.onPatchLoaded, self, nil)
end

function Visuals:onPatchLoaded(i3dNode, failedReason, args)
    if i3dNode == 0 then
        Logging.warning("[%s] Dirt patches are not available: %s could not be loaded", MOD_NAME, PATCH_FILENAME)
        return
    end
    self.patchRoot = i3dNode
    self.numVariants = getNumOfChildren(i3dNode)
end

function Visuals:deleteMap()
    for barn in pairs(self.barns) do self:removeBarn(barn) end
    if self.symbol ~= nil then self.symbol:delete() end
    if self.patchRoot ~= nil then delete(self.patchRoot) end
    if self.patchRequest ~= nil then g_i3DManager:releaseSharedI3DFile(self.patchRequest) end
    self.symbol, self.patchRoot, self.patchRequest = nil, nil, nil
    self.loggedTypes = {}
end

function Visuals:removeBarn(barn)
    local data = self.barns[barn]
    if data == nil then return end
    for _, patch in ipairs(data.patches) do delete(patch.node) end
    self.barns[barn] = nil
end

-- Number of visible patches: none in a clean barn, all of them at full dirt.
function Visuals.getNumPatches(dirt)
    if dirt <= FIRST_PATCH_DIRT then return 0 end
    return math.ceil((dirt - FIRST_PATCH_DIRT) / (1 - FIRST_PATCH_DIRT) * MAX_PATCHES)
end

local function collectShapes(node, parameter, shapes, budget)
    budget.left = budget.left - 1
    if budget.left < 0 then return shapes end
    if getHasClassId(node, ClassIds.SHAPE) and getHasShaderParameter(node, parameter) then table.insert(shapes, node) end
    for i = 0, getNumOfChildren(node) - 1 do collectShapes(getChildAt(node, i), parameter, shapes, budget) end
    return shapes
end

-- The collision node is only a part of the animal, so climb until the mesh is found.
local function findAnimalShapes(node)
    local world, budget = getRootNode(), {left = MAX_ANIMAL_NODES}
    for _ = 1, 4 do
        local shapes = collectShapes(node, "dirt", {}, budget)
        if #shapes > 0 then return shapes end
        local parent = getParent(node)
        if parent == 0 or parent == world then return shapes end
        node = parent
    end
    return {}
end

-- Tells in the log once per animal type whether its model can get dirty.
function Visuals:logSupport(typeName, isSupported)
    if not self.loggedTypes[typeName] and self.loggedTypes[typeName] ~= isSupported then
        self.loggedTypes[typeName] = isSupported
        Logging.info("[%s][DIAG] visible dirt on %s: %s", MOD_NAME, typeName, tostring(isSupported))
    end
end

function Visuals:onAnimalOverlap(node)
    local husbandryId, animalId = getAnimalFromCollisionNode(node)
    if husbandryId == nil or animalId == nil or self.seen[animalId] then return true end
    local clusterHusbandry = g_currentMission.husbandrySystem:getClusterHusbandryById(husbandryId)
    if clusterHusbandry == nil or clusterHusbandry:getPlaceable() ~= self.current then return true end
    self.seen[animalId] = true
    table.insert(self.animalNodes, node)
    local cluster = clusterHusbandry:getClusterByAnimalId(animalId)
    -- Horses have their own dirt in the base game.
    if cluster == nil or cluster.changeDirt ~= nil then return true end
    local subType = g_currentMission.animalSystem:getSubTypeByIndex(cluster:getSubTypeIndex())
    local typeName = subType ~= nil and subType.name or "UNKNOWN"
    local cache = self.barns[self.current].animalShapes
    local shapes = cache[node] or findAnimalShapes(node)
    self.currentShapes[node] = shapes
    for _, shape in ipairs(shapes) do
        if entityExists(shape) then setShaderParameter(shape, "dirt", self.currentDirt, nil, nil, nil, false) end
    end
    self:logSupport(typeName, #shapes > 0)
    return true
end

function Visuals:onFloorHit(node, x, y, z, distance, nx, ny, nz)
    -- Patches follow the slope, but walls and steep banks stay clean.
    if node ~= 0 and ny > 0.9 then self.floor = {y = y, nx = nx, ny = ny, nz = nz} end
    return false
end

-- Animals leave their dirt where they stand, so patches never appear outside the barn.
function Visuals:addPatch(data, animalNode)
    local x, y, z = getWorldTranslation(animalNode)
    for _, patch in ipairs(data.patches) do
        if MathUtil.vector2Length(patch.x - x, patch.z - z) < PATCH_SPACING then return end
    end
    self.floor = nil
    raycastClosest(x, y + 0.5, z, 0, -1, 0, 4, "onFloorHit", self, FLOOR_MASK)
    local floor = self.floor
    if floor == nil then return end
    local variant = math.random(self.numVariants) - 1
    local node = clone(getChildAt(self.patchRoot, variant), false, false, false)
    link(getRootNode(), node)
    local scale = 1 + math.random() * 0.9
    setWorldTranslation(node, x, floor.y + 0.02 + #data.patches * 0.0005, z)
    -- Any direction that lies in the floor plane.
    local angle = math.random() * math.pi * 2
    local dx, dz = math.sin(angle), math.cos(angle)
    setDirection(node, dx, -(floor.nx * dx + floor.nz * dz) / floor.ny, dz, floor.nx, floor.ny, floor.nz)
    setScale(node, scale, 1, scale)
    table.insert(data.patches, {node = node, x = x, z = z})
end

function Visuals:refreshBarn(barn, x, y, z)
    local data = self.barns[barn]
    if data == nil then
        data = {patches = {}, animalShapes = {}}
        data.parts = {}
        for _, node in ipairs(collectShapes(barn.rootNode, "scratches_dirt_snow_wetness", {}, {left = MAX_NODES})) do
            local _, ownDirt = getShaderParameter(node, "scratches_dirt_snow_wetness")
            table.insert(data.parts, {node = node, ownDirt = ownDirt or 0})
        end
        self.barns[barn] = data
        Logging.info("[%s][DIAG] %s: %d parts can get dirty", MOD_NAME, barn:getName(), #data.parts)
    end
    local dirt = Mod.Simulation.getBarn(barn[SPEC_TABLE_NAME].state).dirt
    if data.dirt ~= dirt then
        data.dirt = dirt
        for _, part in ipairs(data.parts) do
            if entityExists(part.node) then
                setShaderParameter(part.node, "scratches_dirt_snow_wetness", nil, math.max(part.ownDirt, dirt), nil, nil, false)
            end
        end
    end

    self.current, self.currentDirt, self.seen, self.animalNodes = barn, dirt, {}, {}
    self.currentShapes = {}
    overlapSphere(x, y, z, ANIMAL_RADIUS, "onAnimalOverlap", self, CollisionFlag.ANIMAL, true, true, true, false)
    -- Keep only animals that are still there. Their meshes are searched once.
    data.animalShapes = self.currentShapes
    self.current = nil

    local numPatches = Visuals.getNumPatches(dirt)
    if self.patchRoot ~= nil then
        for _, node in ipairs(self.animalNodes) do
            if #data.patches >= numPatches then break end
            self:addPatch(data, node)
        end
    end
    for index, patch in ipairs(data.patches) do setVisibility(patch.node, index <= numPatches) end
end

function Visuals:update(dt)
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 or g_client == nil or g_currentMission == nil then return end
    self.timer = REFRESH_MS
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return end
    self.near = {}
    local cx, cy, cz = getWorldTranslation(camera)
    for _, barn in ipairs(g_currentMission.placeableSystem.placeables) do
        if barn[SPEC_TABLE_NAME] ~= nil and barn.rootNode ~= nil and barn:getIsSynchronized() then
            local x, y, z = getWorldTranslation(barn.rootNode)
            if MathUtil.vector3Length(x - cx, y - cy, z - cz) < VIEW_DISTANCE then
                self:refreshBarn(barn, x, y, z)
                table.insert(self.near, {barn = barn, x = x, y = y, z = z})
            end
        end
    end
end

-- Returns the atlas slot and text for the symbol above a barn, nil when all is well.
function Visuals.getSign(state)
    for _, record in pairs(state.groups) do
        if Mod.DiseaseModel.isSick(record.disease) then return SLOT_SICK, "agsBio_sign_sick" end
    end
    if Mod.Simulation.getBarn(state).dirt >= Mod.CONFIG.hygiene.dirtyThreshold then return SLOT_DIRT, "agsBio_sign_dirty" end
    return nil
end

function Visuals:draw()
    if self.symbol == nil or self.near == nil or g_gui:getIsGuiVisible() then return end
    for _, entry in ipairs(self.near) do
        local barn = entry.barn
        if barn.rootNode ~= nil and barn:getOwnerFarmId() == g_currentMission:getFarmId() then
            local slot, textKey = Visuals.getSign(barn[SPEC_TABLE_NAME].state)
            local sx, sy, sz = project(entry.x, entry.y + SYMBOL_HEIGHT, entry.z)
            if slot ~= nil and sz <= 1 and sx > 0 and sx < 1 and sy > 0 and sy < 1 then
                new2DLayer()
                self.symbol:setUVs(AgriSystemsBiosecurityGui.getSlotUVs(slot))
                if slot == SLOT_SICK then
                    self.symbol:setColor(0.8, 0.05, 0.02, 0.9)
                else
                    self.symbol:setColor(0.85, 0.35, 0.02, 0.9)
                end
                self.symbol:setPosition(sx - self.symbol.width * 0.5, sy)
                self.symbol:render()
                setTextAlignment(RenderText.ALIGN_CENTER)
                setTextColor(1, 1, 1, 1)
                renderText(sx, sy - 0.014, getCorrectTextSize(0.012), g_i18n:getText(textKey, MOD_NAME))
                setTextAlignment(RenderText.ALIGN_LEFT)
            end
        end
    end
end

addModEventListener(Visuals)
