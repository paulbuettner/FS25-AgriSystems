# Farm Biosecurity — Implementation Notes

State of version 0.9.0.0.

## Files
- `scripts/core/Simulation.lua`: hourly barn simulation as pure functions. All rates are in `scripts/core/Config.lua`.
- `scripts/placeable/AgriSystemsHusbandry.lua`: holds the state in the husbandry itself, saves it and sends it to clients through a dirty flag.
- `scripts/AgriSystemsBarnWorld.lua`: dirt patches and animal numbers. The server decides them, so all players see the same.
- `scripts/AgriSystemsBarnVisuals.lua`: shows patches, dirty animals and warning symbols on each machine.
- `scripts/AgriSystemsHandTools.lua`: cleaning by hand with horse brush, high-pressure washer and shovel.
- `scripts/events/`: `AgriSystemsBiosecurityActionEvent` carries the action name, cohort, animal number and worked place. `AgriSystemsBarnAnimalsEvent` carries the animal numbers. Farm, funds, rules and costs are checked on the server.
- `scripts/gui/`: menu page with barn and cohort selection, score, hygiene, debug values and footer buttons.

## Rules of the simulation
- All clusters of one subtype in a husbandry form one cohort, identified by `subType.name`.
- Every animal has its own dirt and illness. A cohort holds at most 60 entries; in larger herds one entry stands for several animals.
- A new cohort enters quarantine, and one of its animals may carry a disease. Animals already present when the mod is added are adopted without either.
- A cohort that leaves and returns within 24 hours, such as a ridden horse, keeps its record.
- Infection comes from an infectious animal, a contaminated barn or heavy dirt. Quarantine and cleanliness lower the risk.
- Recovered animals lose their immunity after 360 in-game hours.
- An untreated illness can kill in its second half.
- Quarantine ends on request, after its duration, in a clean barn and only when no animal of the cohort is visibly sick.
- Disinfection needs a clean barn and takes effect after one in-game hour.
- Sick animals lower the output of the barn.

## Limitations
- Confirmed in-game results are listed in `Testing/Runtime_Validation_Checklist.md`. Everything else is untested in the game.
- Buying more animals of a subtype that is already in the barn does not count as an arrival.
- Native health and reproduction values are not changed.
- Vehicles, equipment and visitors are not modeled.
- No clinical accuracy is claimed.
