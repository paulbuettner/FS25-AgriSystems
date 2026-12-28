-- Shared world state of a barn, so every player sees the same: the server decides where dirt
-- patches lie and which visible animal has which number in the simulated herd.
AgriSystemsBarnWorld = {}

local World = AgriSystemsBarnWorld
local Mod = AgriSystemsFarmBiosecurity
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local UPDATE_MS = 3000
local ANIMAL_RADIUS = 150
local MAX_PATCHES = 24
local PATCH_SPACING = 1.6
local FIRST_PATCH_DIRT = 0.1
local MATCH_DISTANCE = 1.5
local MIN_MATCH_SHARE = 0.8
World.NUM_VARIANTS = 12 -- shapes in dirtPatches.i3d
World.FLOOR_MASK = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.ROAD + CollisionFlag.BUILDING

-- Animals ---------------------------------------------------------------------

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

function World:onAnimalOverlap(node)
    local animal = resolveAnimal(node)
    if animal ~= nil and animal.barn == self.current and not self.seen[animal.animalId] then
        self.seen[animal.animalId] = true
        table.insert(self.animals, animal)
    end
    return true
end

-- Every visible animal keeps its number while it is there, new ones take the lowest free number.
local function assignNumbers(spec, animals)
    local slots, used = {}, {}
    for _, animal in ipairs(animals) do
        local index, record = spec.slots[animal.animalId], spec.state.groups[animal.groupId]
        used[animal.groupId] = used[animal.groupId] or {}
        if index ~= nil and record ~= nil and index <= #record.animals then
            slots[animal.animalId], used[animal.groupId][index] = index, true
        end
    end
    for _, animal in ipairs(animals) do
        local record = spec.state.groups[animal.groupId]
        if slots[animal.animalId] == nil and record ~= nil and #record.animals > 0 then
            local index = 1
            while used[animal.groupId][index] and index < #record.animals do index = index + 1 end
            slots[animal.animalId], used[animal.groupId][index] = index, true
        end
        animal.index = slots[animal.animalId]
    end
    spec.slots = slots
end

-- All visible animals of a barn with their numbers.
function World:scan(barn)
    local x, y, z = getWorldTranslation(barn.rootNode)
    self.current, self.seen, self.animals = barn, {}, {}
    overlapSphere(x, y, z, ANIMAL_RADIUS, "onAnimalOverlap", self, CollisionFlag.ANIMAL, true, true, true, false)
    self.current = nil
    -- Engine ids follow the order of creation, so even without the server all machines count alike.
    table.sort(self.animals, function(a, b) return a.animalId < b.animalId end)
    assignNumbers(barn[SPEC_TABLE_NAME], self.animals)
    return self.animals
end

function World.getAnimalState(animal)
    local record = animal.barn[SPEC_TABLE_NAME].state.groups[animal.groupId]
    return record ~= nil and record.animals[animal.index] or nil
end

-- The animal of an own barn that a tool points at, with its simulated state.
function World:getAnimal(node, farmId)
    if node == nil or node == 0 or not entityExists(node) then return nil end
    local animal = resolveAnimal(node)
    if animal == nil or animal.barn:getOwnerFarmId() ~= farmId then return nil end
    animal.index = animal.barn[SPEC_TABLE_NAME].slots[animal.animalId]
    animal.state = animal.index ~= nil and World.getAnimalState(animal) or nil
    return animal.state ~= nil and animal or nil
end

-- What the server tells a player: number and place of every visible animal.
function World:getPlaces(barn)
    local places = {}
    for _, animal in ipairs(self:scan(barn)) do
        if animal.index ~= nil and #places < 255 then
            local x, _, z = getWorldTranslation(animal.node)
            table.insert(places, {groupId = animal.groupId, index = animal.index, x = x, z = z})
        end
    end
    return places
end

-- Takes over the numbers of the server for animals that stand at the same place. If most of them
-- stand elsewhere, places say nothing about the animals and the order of creation stays in charge.
function World:applyPlaces(barn, places)
    if #places == 0 or barn.rootNode == nil then return end
    local animals, slots, numMatches = self:scan(barn), {}, 0
    for _, place in ipairs(places) do
        local best, bestDistance = nil, MATCH_DISTANCE
        for _, animal in ipairs(animals) do
            if animal.groupId == place.groupId and slots[animal.animalId] == nil then
                local x, _, z = getWorldTranslation(animal.node)
                local distance = MathUtil.vector2Length(x - place.x, z - place.z)
                if distance < bestDistance then best, bestDistance = animal, distance end
            end
        end
        if best ~= nil then slots[best.animalId], numMatches = place.index, numMatches + 1 end
    end
    if numMatches < MIN_MATCH_SHARE * #places then return end
    barn[SPEC_TABLE_NAME].slots = slots
end

-- Floor -----------------------------------------------------------------------

-- Number of patches: none in a clean barn, all of them at full dirt.
function World.getNumPatches(dirt)
    if dirt <= FIRST_PATCH_DIRT then return 0 end
    return math.ceil((dirt - FIRST_PATCH_DIRT) / (1 - FIRST_PATCH_DIRT) * MAX_PATCHES)
end

-- While somebody cleans by hand, every patch that was there stands for the same share of the dirt.
-- Otherwise a few patches in a small herd would hardly react to the work.
local function getPatchLimit(spec, dirt)
    local limit, start = World.getNumPatches(dirt), spec.cleaning
    if start ~= nil then
        limit = math.min(limit, math.ceil(start.count * (dirt - FIRST_PATCH_DIRT) / (start.dirt - FIRST_PATCH_DIRT)))
    end
    return math.max(0, limit)
end

-- Barn of a farm with a dirt patch within reach of a point, nil when the floor is clean there.
function World:findPatch(x, y, z, range, farmId)
    for _, barn in ipairs(g_currentMission.placeableSystem.placeables) do
        local spec = barn[SPEC_TABLE_NAME]
        if spec ~= nil and barn:getOwnerFarmId() == farmId then
            for _, patch in ipairs(spec.patches) do
                if math.abs(patch.y - y) < 1 and MathUtil.vector2Length(patch.x - x, patch.z - z) < range then return barn end
            end
        end
    end
    return nil
end

-- Server: removes surplus patches. After work by hand (place and dirt before it) the nearest goes first.
function World:trimPatches(barn, x, z, dirtBefore)
    local spec = barn[SPEC_TABLE_NAME]
    local dirt = Mod.Simulation.getBarn(spec.state).dirt
    if x ~= nil and spec.cleaning == nil and dirtBefore > FIRST_PATCH_DIRT then
        spec.cleaning = {count = #spec.patches, dirt = dirtBefore}
    elseif x == nil and spec.cleaning ~= nil and (dirt <= FIRST_PATCH_DIRT or dirt >= spec.cleaning.dirt) then
        spec.cleaning = nil
    end
    local numPatches = getPatchLimit(spec, dirt)
    while #spec.patches > numPatches do
        local best, bestDistance = #spec.patches, math.huge
        for index, patch in ipairs(x ~= nil and spec.patches or {}) do
            local distance = MathUtil.vector2Length(patch.x - x, patch.z - z)
            if distance < bestDistance then best, bestDistance = index, distance end
        end
        table.remove(spec.patches, best)
        barn:raiseDirtyFlags(spec.dirtyFlag)
    end
    return numPatches
end

function World:onFloorHit(node, x, y, z, distance, nx, ny, nz)
    -- Patches follow the slope, but walls and steep banks stay clean.
    if node ~= 0 and ny > 0.9 then self.floor = {y = y, nx = nx, nz = nz} end
    return false
end

-- Animals leave their dirt where they stand, so patches never appear outside the barn.
local function addPatch(self, barn, spec, animalNode)
    local x, y, z = getWorldTranslation(animalNode)
    for _, patch in ipairs(spec.patches) do
        if MathUtil.vector2Length(patch.x - x, patch.z - z) < PATCH_SPACING then return end
    end
    self.floor = nil
    raycastClosest(x, y + 0.5, z, 0, -1, 0, 4, "onFloorHit", self, World.FLOOR_MASK)
    if self.floor == nil then return end
    spec.lastPatchId = ((spec.lastPatchId or 0) + 1) % 65536
    table.insert(spec.patches, {
        id = spec.lastPatchId, variant = math.random(World.NUM_VARIANTS), scale = 1 + math.random() * 0.9,
        angle = math.random() * math.pi * 2, x = x, y = self.floor.y, z = z, nx = self.floor.nx, nz = self.floor.nz
    })
    barn:raiseDirtyFlags(spec.dirtyFlag)
end

function World.writePatches(streamId, patches)
    streamWriteUInt8(streamId, #patches)
    for _, patch in ipairs(patches) do
        streamWriteUInt16(streamId, patch.id)
        streamWriteUInt8(streamId, patch.variant)
        for _, name in ipairs({"scale", "angle", "x", "y", "z", "nx", "nz"}) do streamWriteFloat32(streamId, patch[name]) end
    end
end

function World.readPatches(streamId)
    local patches = {}
    for i = 1, streamReadUInt8(streamId) do
        local patch = {id = streamReadUInt16(streamId), variant = streamReadUInt8(streamId)}
        for _, name in ipairs({"scale", "angle", "x", "y", "z", "nx", "nz"}) do patch[name] = streamReadFloat32(streamId) end
        patches[i] = patch
    end
    return patches
end

function World:update(dt)
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 or g_server == nil or g_currentMission == nil then return end
    self.timer = UPDATE_MS
    for _, barn in ipairs(g_currentMission.placeableSystem.placeables) do
        local spec = barn[SPEC_TABLE_NAME]
        if spec ~= nil and barn.rootNode ~= nil then
            local numPatches = self:trimPatches(barn)
            if #spec.patches < numPatches then
                for _, animal in ipairs(self:scan(barn)) do
                    if #spec.patches >= numPatches then break end
                    addPatch(self, barn, spec, animal.node)
                end
            end
        end
    end
end

addModEventListener(World)
