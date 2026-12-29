-- Shows neglect in the world: dirt patches on the floor, dirty animals and barn parts, and
-- warning symbols above barns and single animals. Client side only, the server decides in
-- AgriSystemsBarnWorld.lua which animal is dirty and where the patches lie.
AgriSystemsBarnVisuals = {}

local Visuals = AgriSystemsBarnVisuals
local Mod = AgriSystemsFarmBiosecurity
local World = AgriSystemsBarnWorld
local MOD_NAME = g_currentModName
local SPEC_TABLE_NAME = "spec_agriSystemsBiosecurity"
local PATCH_FILENAME = Utils.getFilename("Assets/dirtPatches.i3d", g_currentModDirectory)
local REFRESH_MS = 3000
local VIEW_DISTANCE = 200
local ASK_SERVER_MS = 10000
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
    for _, node in pairs(data.patchNodes) do delete(node) end
    self.barns[barn] = nil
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
        if Mod.DEBUG then
            Logging.info("[%s][DIAG] visible dirt on %s: %s", MOD_NAME, typeName, tostring(isSupported))
        end
    end
end

function Visuals:showAnimalDirt(animal)
    local data, state = self.barns[animal.barn], World.getAnimalState(animal)
    if data == nil or state == nil or animal.hasOwnDirt then return end
    -- Meshes are searched once per animal.
    local shapes = data.animalShapes[animal.animalId] or findAnimalShapes(animal.node)
    data.animalShapes[animal.animalId] = shapes
    for _, shape in ipairs(shapes) do
        if entityExists(shape) then setShaderParameter(shape, "dirt", state.dirt, nil, nil, nil, false) end
    end
    self:logSupport(animal.groupId, #shapes > 0)
end

-- Shows exactly the patches the server knows.
function Visuals:showPatches(data, patches)
    if self.patchRoot == nil then return end
    local current = {}
    for _, patch in ipairs(patches) do
        current[patch.id] = true
        if data.patchNodes[patch.id] == nil then
            local node = clone(getChildAt(self.patchRoot, (patch.variant - 1) % getNumOfChildren(self.patchRoot)), false, false, false)
            link(getRootNode(), node)
            -- Overlapping patches need different heights, otherwise they flicker.
            setWorldTranslation(node, patch.x, patch.y + 0.02 + patch.id % 24 * 0.0005, patch.z)
            -- Any direction that lies in the floor plane.
            local dx, dz = math.sin(patch.angle), math.cos(patch.angle)
            local ny = math.sqrt(math.max(0.01, 1 - patch.nx * patch.nx - patch.nz * patch.nz))
            setDirection(node, dx, -(patch.nx * dx + patch.nz * dz) / ny, dz, patch.nx, ny, patch.nz)
            setScale(node, patch.scale, 1, patch.scale)
            data.patchNodes[patch.id] = node
        end
    end
    for id, node in pairs(data.patchNodes) do
        if not current[id] then
            delete(node)
            data.patchNodes[id] = nil
        end
    end
end

-- Shows the known state again, cheap enough for every change.
function Visuals:showBarn(barn, data)
    local spec = barn[SPEC_TABLE_NAME]
    data.state = spec.state
    local dirt = Mod.Simulation.getBarn(spec.state).dirt
    if data.dirt ~= dirt then
        data.dirt = dirt
        for _, part in ipairs(data.parts) do
            if entityExists(part.node) then
                setShaderParameter(part.node, "scratches_dirt_snow_wetness", nil, math.max(part.ownDirt, dirt), nil, nil, false)
            end
        end
    end
    for _, animal in ipairs(data.animals) do
        if entityExists(animal.node) then self:showAnimalDirt(animal) end
    end
    self:showPatches(data, spec.patches)
end

function Visuals:refreshBarn(barn)
    local data = self.barns[barn]
    if data == nil then
        data = {patchNodes = {}, animalShapes = {}, animals = {}, parts = {}, askMs = 0}
        for _, node in ipairs(collectShapes(barn.rootNode, "scratches_dirt_snow_wetness", {}, {left = MAX_NODES})) do
            local _, ownDirt = getShaderParameter(node, "scratches_dirt_snow_wetness")
            table.insert(data.parts, {node = node, ownDirt = ownDirt or 0})
        end
        self.barns[barn] = data
        if Mod.DEBUG then
            Logging.info("[%s][DIAG] %s: %d parts can get dirty", MOD_NAME, barn:getName(), #data.parts)
        end
    end
    data.askMs = data.askMs - REFRESH_MS
    if g_server == nil and data.askMs <= 0 then
        data.askMs = ASK_SERVER_MS
        g_client:getServerConnection():sendEvent(AgriSystemsBarnAnimalsEvent.new(barn))
    end
    data.animals = World:scan(barn)
    local seen = {}
    for _, animal in ipairs(data.animals) do seen[animal.animalId] = true end
    for animalId in pairs(data.animalShapes) do
        if not seen[animalId] then data.animalShapes[animalId] = nil end
    end
    self:showBarn(barn, data)
end

function Visuals:update(dt)
    if g_client == nil or g_currentMission == nil then return end
    for barn, data in pairs(self.barns) do
        if data.state ~= barn[SPEC_TABLE_NAME].state then self:showBarn(barn, data) end
    end
    self.timer = (self.timer or 0) - dt
    if self.timer > 0 then return end
    self.timer = REFRESH_MS
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return end
    self.near = {}
    local cx, cy, cz = getWorldTranslation(camera)
    for _, barn in ipairs(g_currentMission.placeableSystem.placeables) do
        if barn[SPEC_TABLE_NAME] ~= nil and barn.rootNode ~= nil and barn:getIsSynchronized() then
            local x, y, z = getWorldTranslation(barn.rootNode)
            if MathUtil.vector3Length(x - cx, y - cy, z - cz) < VIEW_DISTANCE then
                self:refreshBarn(barn)
                local slot, textKey = Visuals.getSign(barn[SPEC_TABLE_NAME].state)
                table.insert(self.near, {barn = barn, x = x, y = y, z = z, slot = slot, textKey = textKey})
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

-- draw() runs every frame and must not build strings or tables.
local UVS, NONE = {}, {}

local function drawSign(symbol, slot, textKey, x, y, z)
    local sx, sy, sz = project(x, y, z)
    if slot == nil or sz > 1 or sx <= 0 or sx >= 1 or sy <= 0 or sy >= 1 then return end
    new2DLayer()
    UVS[slot] = UVS[slot] or AgriSystemsBiosecurityGui.getSlotUVs(slot)
    symbol:setUVs(UVS[slot])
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
            drawSign(self.symbol, entry.slot, entry.textKey, entry.x, entry.y + SYMBOL_HEIGHT, entry.z)
            local data = self.barns[barn]
            for _, animal in ipairs(data ~= nil and data.animals or NONE) do
                local state = animal.index ~= nil and entityExists(animal.node) and World.getAnimalState(animal) or nil
                if state ~= nil then
                    local x, y, z = getWorldTranslation(animal.node)
                    if MathUtil.vector3Length(x - cx, y - cy, z - cz) < ANIMAL_SYMBOL_DISTANCE then
                        local slot, textKey = Visuals.getAnimalSign(state)
                        drawSign(self.symbol, slot, textKey, x, y + ANIMAL_SYMBOL_HEIGHT, z)
                    end
                end
            end
        end
    end
end

addModEventListener(Visuals)
