AgriSystemsBiosecurityGui = AgriSystemsBiosecurityGui or {}
local Gui = AgriSystemsBiosecurityGui

local MOD_DIR = g_currentModDirectory or ""
local PAGE_NAME = "menuAgriSystemsBiosecurity"
-- gui/menuIcons.dds holds 4x2 white symbols of 64 px, drawn in tools/artwork.
-- getUVs divides by the reference size only for numbers with "px".
local ICON_FILENAME = Utils.getFilename("gui/menuIcons.dds", MOD_DIR)
Gui.ICON_FILENAME = ICON_FILENAME
local ATLAS_SIZE = {256, 128}

function Gui.getSlotUVs(slot)
    local x, y = slot % 4 * 64, math.floor(slot / 4) * 64
    -- The inset keeps neighboring slots out of filtered edges.
    return GuiUtils.getUVs(string.format("%dpx %dpx 62px 62px", x + 1, y + 1), ATLAS_SIZE)
end

local function applyArtwork(page)
    local bitmaps = page:getDescendants(function(element)
        return type(element.name) == "string" and string.match(element.name, "^agsSlot%d$") ~= nil
    end)
    for _, bitmap in ipairs(bitmaps) do
        bitmap:setImageFilename(ICON_FILENAME)
        -- setImageUVs would write into Overlay.DEFAULT_UVS, which all bitmaps without own UVs share.
        bitmap.overlay.uvs = Gui.getSlotUVs(tonumber(string.sub(bitmap.name, -1)))
    end
end

-- Other mods add tabs too and the last ones are off screen, so ours goes right behind the animals page.
local function moveBehindAnimals(page)
    local menu = g_inGameMenu
    local function move(list, getElement)
        local from, to
        for i, entry in ipairs(list or {}) do
            if getElement(entry) == page then from = i end
            if getElement(entry) == menu.pageAnimals then to = i + 1 end
        end
        if from ~= nil and to ~= nil and to < from then table.insert(list, to, table.remove(list, from)) end
    end
    if menu.pageAnimals == nil then return end
    move(menu.pagingElement.pages, function(entry) return entry.element end)
    move(menu.pageFrames, function(entry) return entry end)
    menu.pagingElement:updatePageMapping()
end

function Gui:loadMap()
    if self.registered then
        return
    end

    if g_gui == nil or g_inGameMenu == nil then
        Logging.warning("[AgriSystems Farm Biosecurity] In-game menu is not available during loadMap; page registration skipped.")
        return
    end

    local page = AgriSystemsBiosecurityMenuPage.new()
    local xmlFilename = Utils.getFilename("gui/AgriSystemsBiosecurityMenuPage.xml", MOD_DIR)

    g_gui:loadGui(xmlFilename, PAGE_NAME, page, true)
    applyArtwork(page)

    g_inGameMenu.controlIDs[PAGE_NAME] = nil
    g_inGameMenu[PAGE_NAME] = page
    g_inGameMenu.pagingElement:addElement(page)
    g_inGameMenu:exposeControlsAsFields(PAGE_NAME)

    g_inGameMenu.pagingElement:updateAbsolutePosition()
    g_inGameMenu.pagingElement:updatePageMapping()

    g_inGameMenu:registerPage(page, nil, function()
        return true
    end)

    g_inGameMenu:addPageTab(page, ICON_FILENAME, Gui.getSlotUVs(0))
    moveBehindAnimals(page)
    g_inGameMenu:rebuildTabList()

    page:initialize()

    self.registered = true
    Logging.info("[AgriSystems Farm Biosecurity] In-game menu page registered successfully.")
end

function Gui:deleteMap()
    self.registered = false
end

addModEventListener(Gui)
