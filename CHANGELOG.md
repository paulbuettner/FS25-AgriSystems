# Changelog

In-game results so far are listed in `Testing/Runtime_Validation_Checklist.md`.

1.0.0.0 of 2026-12-29 is the first public version. The older entries from 1.0.0.0 to 1.5.1.0 further down were internal builds; their numbers stay, because logs and test notes name them.

## [Unreleased]
### Added
- Farm: "Wash all animals" on the menu page, 5 per dirty animal.
### Changed
- Debug options are on in both mods for testing. Switch off before the release.
- Test help: the host can change every balance value on the menu page (after the debug values, German names). Kept in `modSettings/<mod>/tuning.xml`.
- Test help on a dedicated server: logged-in admins can use these options too, the values go to all players.
- Admins of a dedicated server can change the mod settings of Spray & Hygiene.
- Both menu pages are behind the animals page now, so their symbols are visible in a long menu.
### Fixed
- Farm: script error while the prompt to disinfect the boots was shown. The same in Spray at the nozzle prompt.

## [Spray & Hygiene 1.0.0.0, Farm Biosecurity 1.0.0.0] - 2026-12-29
First version meant for ModHub, following the draft guidelines. Not tested in the game yet.
### Removed
- Farm: animals no longer die of an illness, no dead animal pickup.
- Debug options and diagnostic log lines; `tools/build_mods.py --debug` builds a test version with them.
### Changed
- Spray: position and size of the display can be set on the menu page and follow the UI scale of the game.
- Less work per frame in the display and the barn symbols.
- Descriptions name the keys and have no changelog.

## [Spray & Hygiene 0.10.1.0] - 2026-12-29
Not tested in the game yet.
### Changed
- Rinsing the tank and flushing the lines need a tank at most 10 % full and an unfolded boom.
- A sprayer without own pump also needs the tractor with running engine, which raises its speed.
- Both steps show the spray.

## [Farm Biosecurity 0.10.1.0] - 2026-12-29
Not tested in the game yet.
### Changed
- Sick animals give less milk, eggs and wool by severity, from 50 % severity nothing (before: at most 60 % less). Manure and slurry stay.
- Badly sick animals have no offspring. The info box at the barn shows the share.

## [Spray & Hygiene 0.10.0.0, Farm Biosecurity 0.10.0.0] - 2026-12-29
Not tested in the game yet.
### Added
- Spray: failed nozzles leave untreated strips. Single nozzles can be replaced by hand at the boom (15 per nozzle).
- Spray: strong wind moves the spray up to 3 m. Herbicide on a field of a neighbour costs compensation.
- Spray: residue on the outside of the machine, washed off with the high-pressure washer. Heavy residue damages the machine.
- Spray: settings for strips and drift.
- Farm: the vet has to diagnose an illness before it can be treated.
- Farm: germs travel on boots between barns unless they are disinfected.
- Farm: dead animals stay in the barn until they are collected. Barn log with costs in the group selection.
### Changed
- Spray: the display and the nozzles work with places of one meter on the boom.

## [Spray & Hygiene 0.9.0.0, Farm Biosecurity 0.9.0.0] - 2026-12-28
### Changed
- New version numbers only. The content equals Spray & Hygiene 1.5.0.0 and Farm Biosecurity 1.5.1.0. 1.0.0.0 is kept for the public release.

## [Farm Biosecurity 1.5.1.0] - 2026-12-28
Not tested in the game yet.
### Changed
- Multiplayer: the server owns the dirt patches (place, look, removal) and the numbers of the visible animals. Players near a barn get both, so everybody sees the same.

## [Farm Biosecurity 1.5.0.0] - 2026-12-28
Not tested in the game yet.
### Added
- Every animal (up to 60 per group, larger herds are represented by 60) has its own dirt and illness, infects others and can die of a long untreated illness.
- Cleaning by hand: horse brush and high-pressure washer on animals, washer and shovels on dirt patches. It is free, the server limits its speed.
- Symbols above dirty and sick animals nearby; debug options for animal dirt, share of sick animals and death.
### Changed
- Treatment is paid per infectious animal. The menu shows how many animals are sick.
- Saves from 1.4 keep quarantine, dirt and germs of a barn; its animals start healthy.
### Fixed
- Dirt patches shone as squares in low sun: the mesh follows the dirt and gloss maps remove the shine of transparent parts.

## [Spray & Hygiene 1.5.0.0, Farm Biosecurity 1.4.0.0] - 2026-12-28
Not tested in the game yet.
### Added
- Spray: cleaning buttons explain why a step cannot start. A running step blocks turning on, folding and helpers.
- Spray debug: residue of another product, native damage. Farm debug: fast-forward by 1 or 24 hours, no disease.
- Farm: heavy dirt can start a digestive disease; info box row for the lost output.
### Changed
- Spray: condition drops four times faster, percentages without decimals.
- Farm: immunity lasts 360 instead of 720 hours. Cleaning needs at least 1 % dirt or germs.
### Fixed
- Spray: nozzle failures and flushing with Precision Farming; blockage only for herbicide and liquid fertilizer and only with wear enabled; keys react only for the displayed sprayer; joining clients get the host settings at once; no extra damage where the game disables wear; state survives a vehicle reset.
- Farm: ridden horses came back as new animals; high severity dropped by itself; patches stuck out of slopes and were missing far from the barn center; the own dirt of barn parts was overwritten.

## [Spray & Hygiene 1.4.1.0, Farm Biosecurity 1.3.1.0] - 2026-12-28
Not tested in the game yet.
### Added
- Two debug options on the menu page: the host picks a value (condition, calibration, blockage, residues) and sets it from 0 to 100 %.
- The same for barns: dirt, contamination, and per animal group health, disease, severity, hours in the phase and quarantine.

## [Spray & Hygiene 1.4.0.0, Farm Biosecurity 1.3.0.0] - 2026-12-28
Not tested in the game yet.
### Added
- Spray: blocked nozzles sputter and fail one by one (visual only), flushing sprays from the unfolded boom.
- Spray: display while driving (left Alt + H), cleaning key (left Alt + J), info box, cleaning message, wind hint.
- Farm: manure, mud, straw and puddles in twelve variants around the animals of a dirty barn; dirt on animals and barn parts whose model supports it.
- Farm: warning symbol above barns, info box rows, messages, paid treatment of sick groups.
### Changed
- Spray: nozzles block five times faster and follow the wear rate. From 30 % blockage the machine takes extra native damage.
- Farm: sick animals reduce the native production of the barn.

## [Spray & Hygiene 1.3.4.0, Farm Biosecurity 1.2.4.0] - 2026-12-28
### Changed
- `descVersion` 117 for game version 1.26, as GIANTS TestRunner 0.9.25 requires. Three overlong Lua lines are wrapped.

## [Spray & Hygiene 1.3.3.0, Farm Biosecurity 1.2.3.0] - 2026-12-28
### Fixed
- All symbols inside the pages were white squares, and default texture coordinates of the game were overwritten: `setImageUVs` writes into a table shared by all bitmaps without own coordinates. Each bitmap now gets its own.

## [Spray & Hygiene 1.3.2.0, Farm Biosecurity 1.2.2.0] - 2026-12-28
### Fixed
- Menu symbols, bars and lines were grey squares or invisible: `GuiUtils.getUVs` divides only numbers with `px` by the texture size, so all coordinates pointed outside the image. A test covers this.
### Changed
- Back to the panel layout and muted colors of 1.3.0.0 / 1.2.0.0.

## [Spray & Hygiene 1.3.1.0, Farm Biosecurity 1.2.1.0] - 2026-12-28
### Changed
- `menuIcons.dds` is smaller and has no mipmaps. This did not fix the grey symbols.
### Fixed
- The page title was cut off.

## [Farm Biosecurity 1.2.0.0] - 2026-12-28
### Changed
- New mod logo and white menu symbols, drawn as SVG in `tools/artwork`.
- Menu page with bars and separate columns for animals, health and quarantine. The selected group is highlighted.
### Fixed
- The menu tab uses its own symbol instead of the mod logo.

## [Spray & Hygiene 1.3.0.0] - 2026-12-28
### Changed
- New mod logo and white menu symbols, drawn as SVG in `tools/artwork`.
- Menu page with bars, residues per compartment and cleaning progress. Wear is no longer listed, because it always mirrors the condition.
- On/off settings use arrow selectors. Clients see them disabled.
### Fixed
- The periodic refresh reset the on/off switches twice a second, which cut their animation and could drop keyboard and gamepad input.
- The menu tab uses its own symbol instead of the mod logo.

## [Farm Biosecurity 1.1.0.0] - 2026-12-28
### Added
- Hourly simulation per barn: dirt, germ load, transmission between cohorts, immunity and quarantine rules.
- Actions with server-side checks and costs: clean, disinfect, start quarantine, request release.
- Menu page with barn selection, cohorts, hygiene and biosecurity score.
- Incremental synchronization to clients.
### Changed
- The state lives in the husbandry instead of a global store. Split and merge helpers without a caller are gone.
### Fixed
- The husbandry specialization is registered, saved and loaded under its effective name.
- Cohorts are identified by the engine's subtype name; the previous fields are not part of the documented subtype data.
- Clients receive the state of bought husbandries, and sold husbandries leave no state behind.
- German and English texts use the format required for external localization files.

## [Spray & Hygiene 1.2.0.0] - 2026-12-28
### Added
- Spraying builds up residues in tank, lines and filters and slowly blocks nozzles.
- Workshop repair restores condition, wear and calibration; filter cleaning clears nozzles.
- Host settings are synchronized to clients.
- Warning when residue of another product is in the sprayer.
### Changed
- Cleaning is started with the footer buttons of the menu, which show the cost.
### Fixed
- Cleaning requests from multiplayer clients resolve the farm through the farm manager.
- Cleaning continues on parked vehicles, which would otherwise stop receiving ticks.
- Cleaning stages without residue are no longer charged; their buttons are disabled.
- An active cleaning action is no longer lost on save when the residue table is full.
- Host settings use schema-free XML accessors and no longer rely on an undocumented callback to load.
- The menu no longer repeats a diagnostic log line every second and no longer passes a stray font size.

## Project - 2026-12-28
- Development happens on the branch `dev`; CI also runs there.
- Engine stub tests, localization checks in the build, `CLAUDE.md` and project skills, including `ponytail` (MIT, github.com/DietrichGebert/ponytail).

## [Spray & Hygiene 1.1.0.0] - 2026-11-29

- Added three server-authoritative, timed sprayer-cleaning stages: tank rinse, line flush and filter/nozzle cleaning.
- Persisted and replicated bounded action progress and completed residue reduction through the existing vehicle dirty-state path.
- Charged configured water-service and cleaning-agent costs without changing vanilla sprayer fill levels or work-area parameters.
- Added model coverage for action progression, costs and rejection of concurrent cleaning actions.

## [Spray & Hygiene 1.0.1.0] - 2026-11-08
### Added
- Incremental server-to-client synchronization for sprayer condition and cleaning state through FS25 vehicle dirty flags and update streams.
- Deterministic ordering of bounded nozzle-group and residue entries in network snapshots.
- Regression coverage for operating-time wear and zero-wear configuration.

### Validation
- Lua syntax, model tests and package validation are covered by CI.
- Multiplayer update-stream behavior still requires an in-game host/client test; this is not a certified release.

## [Spray & Hygiene 1.0.0.0] - 2026-11-05
### Added
- Savegame-specific persistence for host settings.
- Improved the in-game status and settings layout.
- Fixed the native menu icon resource and binary option state refresh.

### Validation
- Savegame settings persistence and in-game callback/UI behavior require runtime confirmation.

## [Spray & Hygiene 0.8.8.0] - 2026-11-03
### Added
- Host-only in-game controls for the mod master switch, wear, calibration degradation and wear-rate multiplier.
- Server-side operating-time wear and calibration degradation after successful native spray work.
- Updated generated ESC menu icon with a monochrome sprayer pictogram.

### Validation
- In-game callback/UI validation remains open.

## [Spray & Hygiene 0.8.7.0] - 2026-11-03
### Fixed
- Resolve the locally controlled vehicle through the documented FS25 `g_localPlayer:getCurrentVehicle()` API before mission/player compatibility fallbacks.
- Add a one-time vehicle-resolution diagnostic, including the selected source and local-player vehicle state, so a missing reference is visible in the log.

### Validation
- Source change is based on GIANTS FS25 Lua documentation. In-game confirmation is still pending.

## [Farm Biosecurity 0.4.3.0] - 2026-11-02
### Changed
- Advanced the independent Farm Biosecurity development build to 0.4.3.0.
- Current foundation includes husbandry specialization, subtype-level cohorts, per-placeable persistence, hourly server-side progression and an initial client snapshot.
- Runtime callback order, save/reload and multiplayer behavior remain unverified in FS25.

## [Spray & Hygiene 0.8.6.0] - 2026-11-02
### Added
- Native in-game status page for sprayer condition, wear, calibration, nozzle blockage and residue model values.
- Runtime diagnostics for specialization loading and sprayer discovery.

### Changed
- Corrected external localization XML format and specialization registration.
- Added the Sprayer specialization to eligible base-game vehicle types before type validation.
- Updated menu vehicle resolution to prioritize the mission-controlled vehicle, with player vehicle references as fallbacks.
- Removed the mission-wide first-sprayer fallback to avoid selecting an unrelated sprayer.

### Validation
- The earlier in-game vehicle selection issue remains subject to runtime confirmation.

## [Farm Biosecurity 0.4.1.0] - 2026-11-01
### Changed
- Enabled base Placeable hourly callback subscription.
- Added initial client snapshot stream and fixed specialization-specific savegame XML paths.
- Corrected specialization names to match the FS25 manager API.

## [Farm Biosecurity 0.4.0.0] - 2026-11-01
### Added
- Placeable specialization, subtype cohort state, per-placeable save/load, hourly progression and initial server-to-client snapshot.

## [Farm Biosecurity 0.3.0.0] - 2026-11-01
### Added
- Husbandry specialization and persistent subtype cohort identity.

## [Farm Biosecurity 0.2.0.0] - 2026-11-01
### Added
- Bounded server-side group state store and conservative split/merge helpers.

## [Farm Biosecurity 0.1.0.0] - 2026-11-01
### Added
- Independent bootstrap and disease, quarantine, hygiene and score models.

## [Spray & Hygiene 0.7.1.0] - 2026-11-01
### Changed
- Corrected specialization manager name and per-vehicle savegame XML paths.
- Kept native spray callback observer read-only.

## [Spray & Hygiene 0.7.0.0] - 2026-11-01
### Added
- Initial server-to-client Sprayer state snapshot.

## [Spray & Hygiene 0.6.0.0] - 2026-11-01
### Added
- Sprayer specialization and per-vehicle XML save/load foundation.

## [Spray & Hygiene 0.5.0.0] - 2026-11-01
### Added
- Server-gated state container.

All entries are development foundations, not certified releases.
