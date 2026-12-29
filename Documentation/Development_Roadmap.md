# Development Roadmap

## Current status

Both mods have a complete game loop in source: Spray & Hygiene builds up wear, residues and blockage while spraying and offers cleaning and repair; Farm Biosecurity simulates barn hygiene, disease and quarantine per husbandry and offers actions in its own menu page. Models and engine-facing code are covered by local tests against stubs. Confirmed in-game results are listed in `Testing/Runtime_Validation_Checklist.md`. No public release is available.

## Built in 0.10.0.0, game test pending
- [ ] Crop damage by drift is not built.
- [x] Untreated strips and wind drift: the native function gets changed areas, usage stays native.
- [x] Single nozzle replacement, outside washing, vet diagnosis, boot hygiene, barn log (dead animals were removed again in 1.0.0.0 for ModHub).

## Phase 1 — Research and specifications
- [x] Project structure, conventions and technical specifications.
- [x] Public GDN/API research and local FS25 source audit.
- [x] Sprayer processing/PF extension-chain review.
- [x] WindUpdater path and values source-reviewed.
- [x] Animal cluster identity, save/load and merge behavior source-reviewed.
- [x] Farmland mapping clarified.
- [x] Multiplayer authority, persistence and compatibility criteria.

## Phase 2 — Development conventions
- [x] Independent mod namespaces/configuration.
- [x] Standalone Lua model assertion tests.
- [x] GitHub Actions workflow for Lua model tests.
- [x] Independent runtime-only ZIP packaging script with source/localization validation.
- [ ] Confirm installed game patch and matching GIANTS TestRunner.

## Phase 3 — Spray & Hygiene
- [x] Bootstrap, configuration and four pure gameplay models.
- [x] Server-gated state container.
- [x] Sprayer-only specialization and server-side operating-time wear observer.
- [x] Per-vehicle XML schema/save/load code (runtime reload untested).
- [x] Initial server-to-client snapshot.
- [x] Incremental dirty-state update-stream callbacks (source implemented; runtime test pending).
- [ ] Runtime-load, save/reload and multiplayer log validation.
- [ ] Connect condition/coverage to measured spraying work.
- [x] Cleaning actions, costs and UI (source implemented; runtime test pending).
- [x] Residues and nozzle blockage from spraying; workshop repair restores condition.
- [x] Synchronize host settings to clients.
- [x] Nozzle failures, flushing effect, driving display, cleaning key (runtime test pending).
- [ ] Settings for administrators of dedicated servers.
- [x] Wind provider/drift integration (runtime test pending).
- [ ] Mission-level farmland contamination persistence/contact adapter.

## Phase 4 — Farm Biosecurity
- [x] Independent modDesc, localization and bootstrap.
- [x] Disease, contact-exposure, quarantine, hygiene and score models.
- [x] PlaceableHusbandryAnimals-only specialization and persistent placeable identity.
- [x] Subtype-level logical cohorts; no engine cluster IDs persisted.
- [x] Per-placeable save/load for disease, quarantine, hygiene and elapsed game hours.
- [x] Server-side hourly disease/quarantine progression hook.
- [x] Initial server-to-client cohort/hygiene snapshot.
- [ ] Runtime-load, callback-order, save/reload and stream validation.
- [x] Transmission inside a barn, quarantine actions, cleaning and disinfection with costs.
- [x] Incremental dirty-state replication.
- [x] Menu page.
- [x] Sick animals reduce production; treatment action (runtime test pending).
- [x] Visible dirt in the barn and on animals, warning symbols, messages (runtime test pending).
- [x] Dirt and illness per animal, infection from animal to animal, death (runtime test pending).
- [x] Cleaning by hand with brush, high-pressure washer and shovel (runtime test pending).
- [x] Same dirty animals and patches for all players (runtime test pending; needs the game to show animals at the same place on every machine).
- [ ] Re-export `dirtPatches.i3d` with the GIANTS Editor: the game warns about non-binary meshes.
- [ ] Effects on native animal health.
- [ ] Arrivals of a subtype that is already in the barn.
- [ ] Vehicle, equipment and visitor contacts.

## Phase 5 — Validation and release
- [x] Execute pure Lua model tests in GitHub Actions.
- [x] Run PowerShell packaging script in GitHub Actions and generate both mod ZIP artifacts.
- [ ] Manually inspect package contents and test installation in FS25.
- [ ] Test each mod separately in the actual FS25 patch.
- [ ] GIANTS TestRunner matching installed patch.
- [ ] Single-player save migration/regression.
- [ ] Dedicated-server host/client/late-join/reconnect tests.
- [ ] Precision Farming, AI, Courseplay and animal-system compatibility.
- [ ] Performance tests on large farms.
- [ ] Release separate ZIPs only after acceptance tests pass.

## Development rules
- Mods install, run, save and uninstall independently.
- No third shared runtime dependency.
- Server owns gameplay state; clients submit validated intent.
- Disabled modules preserve vanilla behavior.
- Never modify native sprayer consumption in v1.
- No runtime feature is complete until tested on the target patch.
