-- Shows neglect in the world: dirt patches on the floor, dirty animals and barn parts, and
-- warning symbols above barns and single animals. Client side only.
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
Visuals.FLOOR_MASK = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.ROAD + CollisionFlag.BUILDING
local MAX_NODES = 4000
local MAX_ANIMAL_NODES = 800
local SYMBOL_HEIGHT = 7
local ANIMAL_SYMBOL_HEIGHT, ANIMAL_SYMBOL_DISTANCE = 2, 25
local DIRTY_ANIMAL = 0.5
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

-- While somebody cleans by hand, every patch that was there stands for the same share of the dirt.
-- Otherwise a few patches in a small herd would hardly react to the work.
local function getPatchLimit(data, dirt)
    local limit, start = Visuals.getNumPatches(dirt), data.cleaning
    if start ~= nil then
        limit = math.min(limit, math.ceil(start.count * (dirt - FIRST_PATCH_DIRT) / (start.dirt - FIRST_PATCH_DIRT)))
    end
    return math.max(0, limit)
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

-- Barn, cohort and engine id of the animal a collision node belongs to, nil for anything else.
local function resolveAnimal(node)
    local husbandryId, animalId = getAnimalFromCollisionNode(node)
    if husbandryId == nil or husbandryId == 0 or animalId == nil then return nil end
    local clusterHusbandry = g_currentMission.husbandrySystem:getClusterHusbandryById(husbandryId)
    local barn = clusterHusbandry ~= nil and clusterHusbandry:getPlaceable() or nil
    local cluster = barn ~= nil and barn[SPEC_TABLE_NAME] ~= nil and clusterHusbandry:getClusterByAnimalId(animalId) or nil
    local subType = cluster ~= nil and g_currentMission.animalSystem:getSubTypeByIndex(cluster:getSubTypeIndex()) or nil
    if subType == nil then return nil end
    -- Horses show their own dirt from the base game.
    return {barn = barn, groupId = subType.name, animalId = animalId, node = node, hasOwnDirt = cluster.changeDirt ~= nil}
end

function Visuals:onAnimalOverlap(node)
    local animal = resolveAnimal(node)
    if animal ~= nil and animal.barn == self.current and not self.seen[animal.animalId] then
        self.seen[animal.animalId] = true
        table.insert(self.animals, animal)
    end
    return true
end

-- Every visible animal keeps its number in the simulated herd while it is there.
-- shortcut: numbers belong to this machine, so players in multiplayer see different animals dirty.
local function assignNumbers(data, animals, state)
    local slots, used = {}, {}
    for _, animal in ipairs(animals) do
        local index = data.slots[animal.animalId]
        local record = state.groups[animal.groupId]
        used[animal.groupId] = used[animal.groupId] or {}
        if index ~= nil and record ~= nil and index <= #record.animals then
            slots[animal.animalId], used[animal.groupId][index] = index, true
        end
    end
    for _, animal in ipairs(animals) do
        local record = state.groups[animal.groupId]
        if slots[animal.animalId] == nil and record ~= nil and #record.animals > 0 then
            local index = 1
            while used[animal.groupId][index] and index < #record.animals do index = index + 1 end
            slots[animal.animalId], used[animal.groupId][index] = index, true
        end
        animal.index = slots[animal.animalId]
    end
    data.slots = slots
end

local function getAnimalState(animal)
    local record = animal.barn[SPEC_TABLE_NAME].state.groups[animal.groupId]
    return record ~= nil and record.animals[animal.index] or nil
end

-- The animal of an own barn that a tool points at, with its simulated state.
function Visuals:getAnimal(node, farmId)
    if node == nil or node == 0 or not entityExists(node) then return nil end
    local animal = resolveAnimal(node)
    if animal == nil or animal.barn:getOwnerFarmId() ~= farmId then return nil end
    local data = self.barns[animal.barn]
    animal.index = data ~= nil and data.slots[animal.animalId] or nil
    animal.state = animal.index ~= nil and getAnimalState(animal) or nil
    return animal.state ~= nil and animal or nil
end

function Visuals:showAnimalDirt(animal)
    local data, state = self.barns[animal.barn], getAnimalState(animal)
    if data == nil or state == nil or animal.hasOwnDirt then return end
    -- Meshes are searched once per animal.
    local shapes = data.animalShapes[animal.animalId] or findAnimalShapes(animal.node)
    data.animalShapes[animal.animalId] = shapes
    for _, shape in ipairs(shapes) do
        if entityExists(shape) then setShaderParameter(shape, "dirt", state.dirt, nil, nil, nil, false) end
    end
    self:logSupport(animal.groupId, #shapes > 0)
end

-- Own barn with a dirt patch within reach of a point, nil when the floor is clean there.
function Visuals:findPatch(x, y, z, range, farmId)
    for barn, data in pairs(self.barns) do
        if barn:getOwnerFarmId() == farmId then
            for _, patch in ipairs(data.patches) do
                if math.abs(patch.y - y) < 1 and MathUtil.vector2Length(patch.x - x, patch.z - z) < range then return barn end
            end
        end
    end
    return nil
end

-- Removes surplus patches, first the one next to the place where somebody cleans.
function Visuals:trimPatches(barn, x, z)
    local data = self.barns[barn]
    if data == nil then return end
    local dirt = Mod.Simulation.getBarn(barn[SPEC_TABLE_NAME].state).dirt
    if x ~= nil and data.cleaning == nil and data.dirt > FIRST_PATCH_DIRT then
        data.cleaning = {count = #data.patches, dirt = data.dirt}
    elseif x == nil and data.cleaning ~= nil and (dirt <= FIRST_PATCH_DIRT or dirt >= data.cleaning.dirt) then
        data.cleaning = nil
    end
    local numPatches = getPatchLimit(data, dirt)
    while #data.patches > numPatches do
        local best, bestDistance = #data.patches, math.huge
        for index, patch in ipairs(x ~= nil and data.patches or {}) do
            local distance = MathUtil.vector2Length(patch.x - x, patch.z - z)
            if distance < bestDistance then best, bestDistance = index, distance end
        end
        delete(table.remove(data.patches, best).node)
    end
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
    raycastClosest(x, y + 0.5, z, 0, -1, 0, 4, "onFloorHit", self, Visuals.FLOOR_MASK)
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
    table.insert(data.patches, {node = node, x = x, y = floor.y, z = z})
end

function Visuals:refreshBarn(barn, x, y, z)
    local data = self.barns[barn]
    if data == nil then
        data = {patches = {}, animalShapes = {}, slots = {}}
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

    self.current, self.seen, self.animals = barn, {}, {}
    overlapSphere(x, y, z, ANIMAL_RADIUS, "onAnimalOverlap", self, CollisionFlag.ANIMAL, true, true, true, false)
    self.current = nil
    assignNumbers(data, self.animals, barn[SPEC_TABLE_NAME].state)
    data.animals = self.animals
    for animalId in pairs(data.animalShapes) do
        if not self.seen[animalId] then data.animalShapes[animalId] = nil end
    end
    for _, animal in ipairs(data.animals) do self:showAnimalDirt(animal) end

    self:trimPatches(barn)
    if self.patchRoot ~= nil then
        local numPatches = getPatchLimit(data, dirt)
        for _, animal in ipairs(data.animals) do
            if #data.patches >= numPatches then break end
            self:addPatch(data, animal.node)
        end
    end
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
        if Mod.Simulation.getNumSick(record) > 0 then return SLOT_SICK, "agsBio_sign_sick" end
    end
    if Mod.Simulation.getBarn(state).dirt >= Mod.CONFIG.hygiene.dirtyThreshold then return SLOT_DIRT, "agsBio_sign_dirty" end
    return nil
end

function Visuals.getAnimalSign(state)
    if Mod.DiseaseModel.isSick(state.disease) then return SLOT_SICK, "agsBio_sign_sick" end
    if state.dirt >= DIRTY_ANIMAL then return SLOT_DIRT, "agsBio_sign_dirty" end
    return nil
end

local function drawSign(symbol, slot, textKey, x, y, z)
    local sx, sy, sz = project(x, y, z)
    if slot == nil or sz > 1 or sx <= 0 or sx >= 1 or sy <= 0 or sy >= 1 then return end
    new2DLayer()
    symbol:setUVs(AgriSystemsBiosecurityGui.getSlotUVs(slot))
    if slot == SLOT_SICK then
        symbol:setColor(0.8, 0.05, 0.02, 0.9)
    else
        symbol:setColor(0.85, 0.35, 0.02, 0.9)
    end
    symbol:setPosition(sx - symbol.width * 0.5, sy)
    symbol:render()
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(1, 1, 1, 1)
    renderText(sx, sy - 0.014, getCorrectTextSize(0.012), g_i18n:getText(textKey, MOD_NAME))
    setTextAlignment(RenderText.ALIGN_LEFT)
end

function Visuals:draw()
    if self.symbol == nil or self.near == nil or g_gui:getIsGuiVisible() then return end
    local cx, cy, cz = getWorldTranslation(g_cameraManager:getActiveCamera())
    for _, entry in ipairs(self.near) do
        local barn = entry.barn
        if barn.rootNode ~= nil and barn:getOwnerFarmId() == g_currentMission:getFarmId() then
            local slot, textKey = Visuals.getSign(barn[SPEC_TABLE_NAME].state)
            drawSign(self.symbol, slot, textKey, entry.x, entry.y + SYMBOL_HEIGHT, entry.z)
            local data = self.barns[barn]
            for _, animal in ipairs(data ~= nil and data.animals or {}) do
                local state = animal.index ~= nil and entityExists(animal.node) and getAnimalState(animal) or nil
                if state ~= nil then
                    local x, y, z = getWorldTranslation(animal.node)
                    if MathUtil.vector3Length(x - cx, y - cy, z - cz) < ANIMAL_SYMBOL_DISTANCE then
                        slot, textKey = Visuals.getAnimalSign(state)
                        drawSign(self.symbol, slot, textKey, x, y + ANIMAL_SYMBOL_HEIGHT, z)
                    end
                end
            end
        end
    end
end

addModEventListener(Visuals)
