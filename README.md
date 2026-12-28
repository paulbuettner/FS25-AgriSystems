# FS25 AgriSystems

**Realistic and modular gameplay systems for Farming Simulator 25.**

AgriSystems is an open-source modding project focused on deeper agricultural processes, realistic mechanics and interconnected farm-management systems.

The project contains two independent FS25 script mods. Each mod is designed to install, run, save and uninstall without depending on the other.

> **Project status: Early implementation**
>
> Both mods have a complete game loop in source, covered by local tests against engine stubs. Loading, menus, saving and residues are confirmed in single player; the newest features are not. No public release is available.

## Projects

### 1. AgriSystems Spray & Hygiene
Makes looking after the sprayer part of the job.

- **Wear and calibration:** both get worse while spraying; a workshop repair restores them.
- **Residues and nozzles:** residues build up in tank, lines and filters, and nozzles slowly block.
- **Cleaning:** rinse tank, flush lines, clean filters and nozzles, each with duration and cost.
- **Visible while playing:** blocked nozzles fail one by one, flushing sprays, a small display shows the state while driving.
- **Menu page:** machine state, warning about residues of another product, host settings.

Native application rate, consumption and yield stay unchanged. Spray drift and field contamination exist as models only and are not connected to the game yet.

### 2. AgriSystems Farm Biosecurity
Adds disease, quarantine and hygiene to animal barns.

- **Hygiene:** barns get dirty and collect germs; clean first, then disinfect.
- **Disease:** new animals can bring diseases, which spread between animal groups and through the barn.
- **Quarantine:** animal types new to a barn start in quarantine; release is requested by the player.
- **Visible while playing:** manure, mud, straw and puddles, dirty animals where the model supports it, warning symbols.
- **Consequences:** sick animals produce less; treatment is paid per animal.
- **Menu page:** state of each barn, its animal groups and a biosecurity score.

Animals are grouped by subtype within each barn. Native animal health and reproduction stay unchanged.

## Development status

| Area | Status |
|---|---|
| Public API research and specifications | Complete at source-review level |
| Spray & Hygiene gameplay models | Implemented; cleaning-action model executed locally |
| Spray & Hygiene specialization/save/network foundation | Implemented in source; runtime test pending |
| Farm Biosecurity simulation, actions and menu | Implemented; runtime test pending |
| Farm Biosecurity save/network integration | Implemented; runtime test pending |
| Standalone Lua model tests | Executed successfully in GitHub Actions CI |
| Independent ZIP packaging script | Executed successfully in GitHub Actions CI; build artifacts generated |
| GIANTS TestRunner / in-game validation | Pending |
| Public releases | None |

See Documentation/Development_Roadmap.md, CHANGELOG.md and the individual mod Implementation Notes.

## Development principles
- **Realism:** bounded gameplay models, no unsupported physical or veterinary accuracy claims.
- **Modularity:** independent systems and configuration.
- **Performance:** event-driven work and bounded update intervals; no global per-frame scans.
- **Multiplayer:** server-authoritative simulation and validated client requests.
- **Compatibility:** preserve native FS25 behavior and avoid overwriting other mods' extension chains.
- **Transparency:** distinguish source-reviewed behavior from runtime-tested behavior.

## Repository layout
- Spray_Hygiene/ — independent mod source, configuration, documentation and tests.
- Farm_Biosecurity/ — independent mod source, configuration, documentation and tests.
- Core/ — development-time shared conventions/source only; not a required third mod.
- Documentation/ — project architecture, research and roadmap.
- Testing/ — test plans and standalone model tests.
- tools/ — build and validation scripts.

## Build and testing
GitHub Actions tests and builds both mods on every push to `dev` and `main`. The ZIPs are in the artifact `FS25-AgriSystems-development-builds` of each run. GitHub packs them into one outer ZIP: unpack that one, then put the two inner ZIPs into the FS25 `mods` folder without unpacking them.

Local build from the repository root:

    python3 tools/build_mods.py --clean

Target platform is Farming Simulator 25 on PC/Mac. Multiplayer and dedicated-server support are design goals, not certified until tested in-game. Console script-mod support is not promised.

## Contributors

- [Codex](https://github.com/codex)

## License
MIT. See LICENSE.
