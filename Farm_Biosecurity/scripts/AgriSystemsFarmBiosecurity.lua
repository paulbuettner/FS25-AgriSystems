AgriSystemsFarmBiosecurity = AgriSystemsFarmBiosecurity or {}

local Mod = AgriSystemsFarmBiosecurity
Mod.MOD_NAME = g_currentModName or "FS25_AgriSystems_FarmBiosecurity"
Mod.VERSION = "0.10.1.0"
-- State lives in the husbandries (AgriSystemsHusbandry.lua); this table only holds the rules.
Mod.CONFIG = Mod.Config.createDefaults()

Logging.info("[%s] Loaded (version %s).", Mod.MOD_NAME, Mod.VERSION)
