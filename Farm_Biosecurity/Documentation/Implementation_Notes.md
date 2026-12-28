# Farm Biosecurity — Implementation Notes

## Version 1.1.0.0
- `scripts/core/Simulation.lua`: hourly barn simulation as pure functions. All rates are in `scripts/core/Config.lua`.
- `scripts/placeable/AgriSystemsHusbandry.lua`: holds the state in the husbandry itself, saves it and sends it to clients through a dirty flag.
- `scripts/events/AgriSystemsBiosecurityActionEvent.lua`: carries action name and cohort only. Farm, funds, rules and costs are checked on the server.
- `scripts/gui/`: menu page with barn and cohort selection, score, hygiene and footer buttons.

## Rules of the simulation
- All clusters of one subtype in a husbandry form one cohort, identified by `subType.name`.
- A new cohort enters quarantine and carries a disease with the configured arrival risk. Animals already present when the mod is added are adopted without either.
- Infection only comes from an infectious cohort in the same barn or from a contaminated barn. Quarantine and cleanliness lower the risk.
- Recovered cohorts lose their immunity after 720 in-game hours.
- Quarantine ends on request, after its duration, in a clean barn and only when the cohort is not visibly sick.
- Disinfection needs a clean barn and takes effect at the next full hour.
- The menu shows incubating cohorts as healthy on purpose.

## Limitations
- Not tested in the game.
- Buying more animals of a subtype that is already in the barn does not count as an arrival.
- The game's own animals are not affected; productivity and health stay native.
- Vehicles, equipment and visitors are not modeled.
- No clinical accuracy is claimed.
