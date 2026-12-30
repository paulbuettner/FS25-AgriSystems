# Runtime Validation — User Test Gate

Do not use a valuable save without a backup.

## Confirmed by user logs
Numbers from 1.0 to 1.5 are internal builds before 0.9.0.0.

2026-12-28, game 1.26.0.0, mapUS, single player, both mods together (Spray 1.2.0.0, Farm 1.1.0.0):

- Both mods load without errors, warnings or Lua call stacks of their own.
- Sprayer specialization added to 13 vehicle types, husbandry specialization to 14 placeable types.
- Three sprayers loaded with the specialization; an attached sprayer is found from the tractor.
- Both menu pages register. Saving twice completed.

Second run the same day with Spray 1.3.0.0 / Farm 1.2.0.0:

- No errors from the mods. Settings and sprayer values survive a restart (log and user report).
- Residues build up while spraying (screenshot). The menu symbols were grey squares, in 1.3.1.0 / 1.2.1.0 invisible together with bars and lines. Since 1.3.2.0 / 1.2.2.0 tab and header symbols, bars, lines and row highlight are correct; symbols inside the pages were still white squares. Changed in 1.3.3.0 / 1.2.3.0, not retested yet.
- Biosecurity page (1.2.1.0): barn, score, cohort and remaining quarantine of new animals are shown.

GIANTS TestRunner 0.9.25 with Spray 1.3.3.0 / Farm 1.2.3.0: 14 of 15 modules pass for both. The only error was `descVersion` 116 instead of 117, changed in 1.3.4.0 / 1.2.4.0 and not rerun yet.

GIANTS TestRunner 0.9.25 (game 1.26.0.0, Editor 10.0.14), 2026-12-29, both 0.10.1.0:

- Spray 14 of 15, Farm 11 of 15 modules pass. `descVersion` is no longer reported.
- Both: version below 1.0.0.0 is rejected. Expected until the public version.
- Farm: `dirtPatches.i3d` has no binary `.shapes` file (I3DCheck and EditorCheck). ShaderCheckEditor: its material configuration (alpha blend, diffuse, gloss, decal) is not in the shader cache, which only matters on consoles.
- After that run the mesh was saved as binary (`dirtPatches.i3d.shapes`). Rerun: Farm 13 of 15, I3DCheck and EditorCheck pass; only the version and the shader cache remain. The user then confirmed that the dirt patches look right in game, and that the patch edges shining in the sun are gone.

2026-12-29, both 0.10.1.0, single player (log; user report "everything worked", without listing single features; multiplayer not tested):

- No errors or Lua call stacks from the mods. The only warning of ours is the known non-binary mesh in `dirtPatches.i3d`.
- Both menu pages register; 13 vehicle and 14 placeable types; three sprayers load; settings and game save.
- Vantage 4300: 9 separately controlled nozzles. Cow barn with feeding robot: 73 parts can get dirty, pasture: 0.

Still open: cleaning and disease.

New in Spray 1.4.0.0 / Farm 1.3.0.0, all untested:
- Quick way since 1.4.1.0: set the blockage with the debug options on the menu page.
- Spray until blockage passes 12 %: nozzles sputter, later fail one by one. The log line `separately controlled nozzles` tells how many parts the model offers.
- Flush the lines with the boom unfolded: it sprays and stops afterwards. Left Alt + J starts cleaning, left Alt + H toggles the display.
- Barn values can be set with the debug options on the biosecurity page (since 1.3.1.0).
- Do not clean a barn for some days, or set its dirt: patches, warning symbol and message appear, cleaning removes the patches. Check that patches lie flat, are not black and do not flicker.
- The log lines `visible dirt on <animal>: true/false` and `parts can get dirty` tell which models support dirt.
- Outbreak: message, less milk, treatment button and its price.

Seen by the user on 2026-12-28 (version not stated): dirt patches appear under a cow on the pasture. Fault, changed in Farm 1.5.0.0 but not retested: in low sun the whole square of a patch shines, so its edges are visible.

New in Spray 1.5.0.0 / Farm 1.4.0.0, all untested:
- Click a cleaning button while the sprayer is on, without money and during a cleaning step: a message names the reason.
- During a cleaning step try to turn on, fold and hire a helper: all are refused, the first two with a message.
- With Precision Farming: nozzles fail and flushing is visible.
- Fast-forward the barn with the debug option; ride a horse and bring it back: no new quarantine.

Log of the same evening with Spray 1.4.1.0 / Farm 1.3.1.0: no errors or call stacks. `COW_ANGUS` supports visible dirt, the cow pasture has no parts that can get dirty, the Vantage 4300 offers 9 separately controlled nozzles. The game warns once about the non-binary meshes of `dirtPatches.i3d`.

2026-12-30, both 1.0.0.0 test build with debug options and the value menu, game 1.26.0.0, single player with other mods (log only, no user report on features):
- No errors, warnings or call stacks from the mods. Both menu pages register; 13 vehicle and 14 placeable types; the game saves.
- UX 5201 Super: 39 separately controlled nozzles (logged only once nozzles start to fail). Lely cow barn with feeding robot: 25 parts can get dirty, five cow breeds support visible dirt.
- GIANTS TestRunner 0.9.25 (Editor 10.0.14): Spray 15 of 15, Farm 14 of 15. Only ShaderCheckEditor fails for Farm (`dirtPatches.i3d`, decal material not in the shader cache, consoles only).

New in 1.0.0.0, all untested:
- Release build: no debug rows on either menu page, no `[DIAG]` lines in the log. A build with `--debug` has both.
- Spray: change position and size of the display on the menu page, also with another UI scale in the game settings. Restart: the values stay.
- Spray: the cleaning buttons and the display still follow the sprayer you sit in.
- Farm: an old savegame with dead animals in a barn loads without errors; a long untreated illness removes no animal.

New in Farm 1.5.0.0, all untested:
- Set the dirt of the barn to 100 %: patches have no shining square edges in low sun and are not cut off.
- Set the dirt of the animals to 100 %: take the horse brush, walk up to a cow. The text with the dirt appears; holding the button cleans this cow only.
- Hose down a cow and a dirt patch with the high-pressure washer. The worked patch vanishes first.
- Drive over patches with a wheel loader or skid steer shovel.
- Set the share of sick animals to 20 %: only some cows carry a symbol, the menu shows their number. Fast-forward: others get infected.
- The brush still works on horses.

New in Farm 1.5.1.0, untested, needs two players:
- Do both see the cows at the same place? The base game creates the visible animals on every machine, its documentation does not tell whether their places are synchronized.
- Both stand at the same dirty barn for 15 seconds: same patches, same animals dirty and sick. One brushes a cow and washes a patch, the other sees the result.
- The second player joins only after animals were sold or died.
- The same on a dedicated server: do patches appear at all?

New in Spray 0.10.0.0 / Farm 0.10.0.0, all untested:
- Set the blockage to 60 % and spray: the field map shows untreated strips behind the dead nozzles, the tank empties as usual. At 100 % nothing is treated, product is still used. A hired helper does not get stuck.
- Machine off, boom unfolded, on foot at a bad nozzle: the activate key replaces it for 15.
- Spray in strong wind next to a neighbour's field: the display shows drift in meters and a warning, herbicide costs money.
- Spray until the outside residue grows, wash it with the high-pressure washer.
- Set sick animals: the menu shows "cause unknown", after "Call the vet" the disease, then treatment is possible.
- Stand between sick animals, walk to another barn: the activate key offers to disinfect the boots. Without it the germ load of that barn rises.
- Barn log as last entry of the group selection: times, events and costs, also after a reload and for a second player.
- The menu pages with the new rows and options have no overlapping text.

New in Farm 0.10.1.0, untested:
- Set sick animals and severity 25 %: about half the milk, eggs or wool of those animals. At 50 % none, manure and slurry still grow.
- Change the month with sick animals in the barn: no or fewer offspring. After recovery offspring come again.

New in Spray 0.10.1.0, untested:
- Tank above 10 %, boom folded or engine off: rinsing and flushing are refused with a message.
- Trailed or mounted sprayer: during both steps the tractor speed rises, the PTO turns and the nozzles spray; the tank level stays.
- Self-propelled sprayer: both steps spray with at most 10 % in the tank and unfolded boom, no tractor needed.
- Stop the engine during a flush: it waits and continues after the start.

Dedicated server, 2026-12-30, two sessions:
- First: both mods load, spray with a MEGA 1200L and the brush used. Found: script error at the boots prompt, spray menu tab off screen, settings greyed out for the admin. Debug options worked for the admin.
- Second, after those fixes: server log without errors, both menu pages register, the saved spray settings load after a restart, the game saves. The fixes themselves are not confirmed by the client yet.

## 1. Build the development ZIPs
1. Pull the branch `dev`.
2. Open PowerShell in the repository root.
3. Run:
   
       .\tools\Build-Mods.ps1 -Clean

4. Confirm that the script creates:
   - Releases/FS25_AgriSystems_SprayHygiene.zip
   - Releases/FS25_AgriSystems_FarmBiosecurity.zip

If the script reports a missing file or localization, stop and send the error.

## 2. Record the game patch
Record the exact Farming Simulator 25 version shown in the game or in the first lines of log.txt. The public GDN LUADOC currently used for source review identifies Script/Engine v1.20.0.0; that is not proof that the local game uses the same patch.

## 3. Test Spray & Hygiene by itself
1. Back up the test save.
2. Enable only AgriSystems Spray & Hygiene.
3. Load the save and check log.txt for errors.
4. Use a sprayer and spray a small test area.
5. Open the AgriSystems page in the game menu: residue and blockage must have grown. Clean once with the footer buttons.
6. Repair the sprayer in the workshop: condition must return to 100 %.
7. Save, exit to menu, reload and inspect log.txt again.
8. Confirm vanilla fill consumption and spray application still behave normally.

## 4. Test Farm Biosecurity by itself
1. Back up the test save.
2. Enable only AgriSystems Farm Biosecurity.
3. Load a save containing at least one animal husbandry.
4. Check log.txt for specialization, XML schema, stream or callback errors.
5. Open the biosecurity page in the game menu and check barn and animal groups.
6. Buy a new animal type: it must appear in quarantine.
7. Advance a few in-game hours, then clean and disinfect the barn.
8. Save, exit to menu, reload and inspect log.txt again.

The current logical cohort model aggregates all engine clusters of the same configured animal subtype within one husbandry. Within a cohort up to 60 animals have their own dirt and illness.

## 5. Send back
The minimum information needed to continue safely:
- Exact FS25 game version/patch.
- Full log.txt from a test with Spray & Hygiene enabled alone.
- Full log.txt from a test with Farm Biosecurity enabled alone.
- Any error message or visible unexpected behavior.

Do not test both mods together first. Isolating them makes load-order and registration errors much easier to identify.

## Not yet covered
Most dedicated-server behaviour, late-join, reconnect, Precision Farming, AI, Courseplay and full save migration tests remain outstanding.
