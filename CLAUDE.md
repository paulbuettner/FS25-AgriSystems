# FS25 AgriSystems

Two independent Farming Simulator 25 script mods (Lua 5.1, modDesc 117):

- `Spray_Hygiene/`: sprayer wear, calibration, residues, cleaning actions, in-game menu page.
- `Farm_Biosecurity/`: animal cohorts, disease, quarantine, hygiene, score, in-game menu page.

Status, open work and known limits: `Documentation/Development_Roadmap.md`, `CHANGELOG.md`.

## Commands

Run from the repository root:

```bash
find . -name '*.lua' -print0 | xargs -0 -n1 luac5.1 -p
lua5.1 Testing/Model_Tests/Run_Spray_Hygiene.lua
lua5.1 Testing/Model_Tests/Run_Farm_Biosecurity.lua
lua5.1 Testing/Model_Tests/Run_Engine_Stubs.lua
python3 tools/build_mods.py --clean
```

Missing Lua: `apt-get update && apt-get install -y lua5.1`. CI runs the same steps.
The game itself is not available here. Never call a change game-tested unless the user tested it and reported back.

## Layout of each mod

- `scripts/core/`: pure models without engine calls. They return new state and clamp all input.
- `scripts/vehicle/`, `scripts/placeable/`: specializations (load, save, streams, ticks).
- `scripts/register*`: injects the specialization by hooking `TypeManager.validateTypes`.
- `Farm_Biosecurity/scripts/AgriSystemsBarnWorld.lua`: what every player must see alike (patches, animal numbers). Only the server decides it; never use `math.random` in visuals.
- `scripts/events/`, `scripts/gui/`, `gui/`: network events and menu.
- `translations/l10n_{de,en}.xml`: both languages need the same keys.

## Working style

Use the skill `ponytail` for every programming task (`.claude/skills/`, from github.com/DietrichGebert/ponytail, MIT). The rules below take precedence.

## Rules

- Develop on the branch `dev` only. `main` receives finished states.
- The mods never depend on each other. There is no shared runtime mod.
- The server owns all state. Client events carry intent only; the server checks farm, funds and state.
- Never change native spray usage, fill levels or `workAreaParameters`. Only the sprayed areas may change (strips and drift in `AgriSystemsBoom.lua`, decided by the user).
- Check engine calls against the GIANTS docs before using them (skill `fs25-api-check`). Do not guess fields.
- 1.0.0.0 is the first public version (ModHub). Debug options stay behind the `DEBUG` flag. It is `true` in both `Config.lua` for testing; set it to `false` before the ModHub release (the build warns while it is on) and remove `scripts/core/Tuning.lua` (menu for all balance values) and `scripts/events/*TuningEvent.lua`. A new balance value goes into `Config.lua` and into `Tuning.lua`.
- Wiki pages live in `Documentation/Wiki/`, every page in English and German. A push to `dev` publishes them; edits made in the GitHub wiki are overwritten.
- A new version goes into `modDesc.xml` (also its changelog text), `Mod.VERSION` and `CHANGELOG.md`; the build compares the first two.
- `tools/build_mods.py` checks for literal code markers. If a refactoring breaks one, update the marker deliberately.

## Engine pitfalls already hit here

- Inside a mod, specializations are stored as `<modName>.<name>`. This key is also the savegame node and the `spec_` table name.
- `XMLFile` `getValue`/`setValue` need a schema. Without one use `getBool`, `setFloat` etc.
- Read a player's farm with `g_farmManager:getFarmByUserId(user:getId())`.
- Animal subtypes are identified across saves by `subType.name`.
- Bought placeables have no `uniqueId` on clients.
- Parked vehicles stop ticking. Timed work must call `self:raiseActive()` on every tick.
- Stream reads must match writes in order and type, also on early exits.
- External l10n files use `<text name="" text=""/>`, not `<de>`/`<en>` children.
- `GuiUtils.getUVs` divides by the texture size only for numbers with `px` (`"0px 0px 64px 64px"`).
- `BitmapElement:setImageUVs` writes into the shared `Overlay.DEFAULT_UVS` if the bitmap has no own UVs. Assign a new `overlay.uvs` table instead.
- `string.gsub` returns two values. Wrap it in parentheses when returning or passing it on.
