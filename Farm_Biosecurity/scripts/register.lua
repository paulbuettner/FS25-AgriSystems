local modName = g_currentModName or "FS25_AgriSystems_FarmBiosecurity"
local modDirectory = g_currentModDirectory
local shortName = "agriSystemsHusbandry"
local qualifiedName = modName .. "." .. shortName

-- Inside a mod environment FS25 stores specializations under "<modName>.<name>".
-- Look the key up instead of assuming it, so both forms work.
local function resolveSpecializationName()
    for _, name in ipairs({qualifiedName, shortName}) do
        if g_placeableSpecializationManager:getSpecializationByName(name) ~= nil then
            return name
        end
    end
    return nil
end

if resolveSpecializationName() == nil then
    g_placeableSpecializationManager:addSpecialization(
        shortName,
        "AgriSystemsHusbandry",
        Utils.getFilename("scripts/placeable/AgriSystemsHusbandry.lua", modDirectory),
        nil
    )
end

local specializationKey = resolveSpecializationName()
AgriSystemsFarmBiosecurity.HUSBANDRY_SPEC_NAME = specializationKey
if specializationKey == nil then
    Logging.error("[%s] Failed to register husbandry specialization '%s'", modName, shortName)
end

local function injectIntoHusbandryTypes(typeManager)
    if typeManager.typeName ~= "placeable" or specializationKey == nil then
        return
    end

    for typeName, typeEntry in pairs(typeManager.types) do
        if SpecializationUtil.hasSpecialization(PlaceableHusbandryAnimals, typeEntry.specializations)
            and typeEntry.specializationsByName[specializationKey] == nil then
            typeManager:addSpecialization(typeName, specializationKey)
        end
    end
end

-- Inject before validation so the new specialization is validated as well.
if not AgriSystemsFarmBiosecurity.registrationHookInstalled then
    TypeManager.validateTypes = Utils.prependedFunction(
        TypeManager.validateTypes,
        injectIntoHusbandryTypes
    )
    AgriSystemsFarmBiosecurity.registrationHookInstalled = true
end
