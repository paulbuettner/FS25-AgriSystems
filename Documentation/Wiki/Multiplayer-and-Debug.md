**English** · [[Deutsch|Mehrspieler-und-Debug]]

## Multiplayer

Both mods are built for multiplayer, but this has **not been tested in the game yet**. Reports are very welcome.

- Everyone needs the same version of the mods.
- The host decides all values. All players should see the same dirty and sick animals, the same dirt patches and the same failed nozzles.
- Every player carries germs on their own boots.
- Cleaning, treatment and new nozzles are paid by the farm that owns the machine or barn.
- Only the host can change the settings and debug values. On a dedicated server nobody can change them in the menu yet.
- Every player can switch the sprayer display on or off.

## Debug options

The released mods have no debug options. They only exist in a test build: `python3 tools/build_mods.py --debug`.

On both menu pages the host can choose a value and set it directly. This saves hours of waiting when you test.

**Spray & Hygiene:** condition, calibration, nozzle blockage, residues in tank, lines and filters, residue of another product, residue on the outside, damage.

**Farm Biosecurity:** dirt and germ load of the barn. For the selected animal group: dirt, share of sick animals, health, disease, severity, hours in the current phase and remaining quarantine. You can also fast-forward the barn.

> [!WARNING]
> Debug values change your real savegame.

## Quick tests

| To see | Set |
|---|---|
| Sputtering and failed nozzles | Nozzle blockage to 50 %, then spray |
| Untreated strips | Nozzle blockage to 60 %, spray, then check the field map |
| Dirt patches in the barn | Dirt to 100 % |
| A single outbreak | Share of sick animals to 20 %, then fast-forward |
