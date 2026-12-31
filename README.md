<p align="center"><img src="Documentation/images/banner.png" alt="AgriSystems for Farming Simulator 25: Spray & Hygiene and Farm Biosecurity"></p>

<p align="center">
  <a href="https://github.com/paulbuettner/FS25-AgriSystems/actions"><img src="https://github.com/paulbuettner/FS25-AgriSystems/actions/workflows/model-tests.yml/badge.svg?branch=dev" alt="Build status"></a>
  <img src="https://img.shields.io/badge/Farming%20Simulator-25-2f7d32" alt="Farming Simulator 25">
  <img src="https://img.shields.io/badge/platform-PC%20%2F%20Mac-1b86a8" alt="PC and Mac">
  <img src="https://img.shields.io/badge/status-in%20testing-f08a12" alt="Status: in testing">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-555" alt="MIT license"></a>
</p>

Two independent script mods for Farming Simulator 25. They make two jobs matter that the game mostly ignores: looking after your sprayer and keeping your animal barns healthy. Use either one alone or both together.

> [!NOTE]
> **Version 1.0.0.0, not yet on ModHub.** Loading, menus, saving and residues of an earlier build are confirmed in single player. Multiplayer works so far (user report, 2026-12-30). The newest changes still need a test in the game. Back up your savegame first.

## The mods

<table>
<tr>
<td width="140" valign="top"><img src="Documentation/images/logo_spray.png" width="128" alt="Spray & Hygiene logo"></td>
<td valign="top">

### Spray & Hygiene
**Neglect your sprayer and you will see it in the spray.**

- Spraying wears the machine, its calibration drifts, and residues build up in tank, lines and filters.
- Blocked nozzles sputter, fail one by one and leave untreated strips. Replace them by hand at the boom.
- Strong wind moves the spray. Herbicide on your neighbour's field costs compensation.
- Residue on the outside comes off with the high-pressure washer.
- Rinse the tank, flush the lines or clean the filters. Each step takes time and money.
- A small display shows the state while you drive and warns about residues of another product.
- Application rate and consumption stay as in the base game. Strips and drift can be switched off.

</td>
</tr>
<tr>
<td width="140" valign="top"><img src="Documentation/images/logo_biosecurity.png" width="128" alt="Farm Biosecurity logo"></td>
<td valign="top">

### Farm Biosecurity
**A dirty barn looks dirty, and sick animals cost you.**

- Manure, mud, straw and puddles spread around the animals until you clean the barn.
- New animals can bring diseases that spread between groups and through the barn.
- Quarantine, cleaning, disinfection and treatment keep outbreaks under control. Only the vet names the disease.
- Germs travel on your boots to the next barn unless you disinfect them.
- A barn log shows what happened and what it cost.
- Single animals get dirty and sick first and infect others. They never die from it.
- Clean them with the horse brush or the high-pressure washer, and the floor with the washer or a shovel.
- The sicker an animal, the less it produces, down to nothing. Badly sick ones have no offspring. Messages and symbols above the barn tell you when to act.
- Health values of the animals stay as in the base game.

</td>
</tr>
</table>

<p align="center"><img src="Documentation/images/dirt_textures.png" alt="Four of the twelve dirt textures: manure, mud, straw and puddle"><br><sub>Four of the twelve dirt textures for barn floors</sub></p>

## Try a test build

1. Open the latest successful run under [Actions](https://github.com/paulbuettner/FS25-AgriSystems/actions) and download `FS25-AgriSystems-development-builds`. You need to be signed in to GitHub.
2. Unpack the download once. It contains two ZIPs, one per mod.
3. Put these two ZIPs **without unpacking them** into your FS25 `mods` folder.
4. Activate the mods when you load your savegame. Each one adds its own page to the in-game menu.

| Key | In a vehicle with a sprayer |
|---|---|
| Left Alt + J | Start the most important cleaning step |
| Left Alt + H | Switch the display on or off |

## Kurz auf Deutsch

Zwei unabhängige Skript-Mods für den Landwirtschafts-Simulator 25. **Spritzen & Hygiene** lässt Spritzen verschleißen und Düsen ausfallen, die dann unbehandelte Streifen hinterlassen, dazu Abdrift bei Wind und Außenwäsche. **Hof-Biosicherheit** bringt sichtbar schmutzige Ställe, Krankheiten, Tierarzt, Quarantäne, Stiefelhygiene und ein Stallprotokoll. Menüs und Texte gibt es auf Deutsch, Englisch und Französisch. Version 1.0.0.0 ist noch nicht im ModHub.

## Report a bug / Fehler melden

**English:** [Open an issue](https://github.com/paulbuettner/FS25-AgriSystems/issues/new?template=bug_report.yml) (you need a free GitHub account). Add:

1. A short description in English or German: what did you do, and what happened?
2. Your `log.txt`, dragged into the form. On Windows it is in `Documents\My Games\FarmingSimulator2025`. Copy it right after the problem, the next game start overwrites it.
3. Your game version (shown in the main menu) and the mod version.

**Deutsch:** [Öffne ein Issue](https://github.com/paulbuettner/FS25-AgriSystems/issues/new?template=bug_report.yml) (dafür brauchst du ein kostenloses GitHub-Konto). Gib an:

1. Eine kurze Beschreibung auf Deutsch oder Englisch: Was hast du gemacht, und was ist passiert?
2. Deine `log.txt`, einfach ins Formular ziehen. Unter Windows liegt sie in `Dokumente\My Games\FarmingSimulator2025`. Kopiere sie direkt nach dem Fehler, beim nächsten Spielstart wird sie überschrieben.
3. Deine Spielversion (steht im Hauptmenü) und die Mod-Version.

Issues are public. Remove private data from the log first. / Issues sind öffentlich. Entferne vorher private Daten aus dem Log.

## For developers

```bash
lua5.1 Testing/Model_Tests/Run_Spray_Hygiene.lua
lua5.1 Testing/Model_Tests/Run_Farm_Biosecurity.lua
lua5.1 Testing/Model_Tests/Run_Engine_Stubs.lua
python3 tools/build_mods.py --clean
```

The ZIPs land in `Releases/`. Development happens on the branch `dev`.

| Path | Content |
|---|---|
| `Spray_Hygiene/`, `Farm_Biosecurity/` | The two mods |
| `Testing/` | Model tests, engine stubs and the [in-game checklist](Testing/Runtime_Validation_Checklist.md) |
| `Documentation/` | [Roadmap](Documentation/Development_Roadmap.md), architecture and API research |
| `tools/` | Build script and sources of the artwork |

More: [Wiki](https://github.com/paulbuettner/FS25-AgriSystems/wiki) (sources in `Documentation/Wiki/`) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md)

## License

MIT, see [LICENSE](LICENSE). Not affiliated with GIANTS Software.
