---
name: analyze-fs25-log
description: Analyze a Farming Simulator 25 log.txt from an in-game test of the AgriSystems mods. Use when the user provides a log or reports in-game errors or missing behavior.
---

1. Note the game version, map and active mods from the start of the log.
2. Search for `AgriSystems`, then for `Error`, `Warning` and `LUA call stack`. Separate our entries from those of other mods.
3. Check the expected lines:
   - Spray: `vehicle type registration: eligible=… added=…`, `specialization onLoad`, `In-game menu page registered successfully`, `Loaded savegame settings` after a reload.
   - Biosecurity: `Husbandry specialization added to N placeable types` with N above 0.
4. Map each call stack to file and line in this repository. The first error is usually the cause, later ones follow from it.
5. Verify the engine side with the skill `fs25-api-check`, fix it, then run `test-and-build`.
6. Record confirmed in-game results in the checklist or roadmap. A missing error is not proof that a feature works.
