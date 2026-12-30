**English** · [[Deutsch|Spritzen-und-Hygiene]]

<img src="https://raw.githubusercontent.com/paulbuettner/FS25-AgriSystems/main/Documentation/images/logo_spray.png" width="128" alt="Spray & Hygiene">

Works with vehicles that use the sprayer function of the base game. Values only change while the machine is really spraying.

## What wears and builds up

| Value | What happens | How to fix it |
|---|---|---|
| Condition | Falls by about 3 points per hour of spraying | Repair in the workshop |
| Calibration | Falls half as fast as the condition | Repair in the workshop |
| Residues | Collect in tank, lines and filters, separately for each product | Three cleaning steps |
| Nozzle blockage | About 20 points per hour of spraying, up to twice as fast with dirty filters | Clean filters/nozzles |

The numbers apply to a wear rate of 1. An hour means real spraying time, not game time. Nozzles only block with herbicide and liquid fertilizer.

Condition and calibration are shown but do not change the spray yet.

## Blocked nozzles

- A nozzle first sputters, then fails.
- They fail one after another: the first at 12 % blockage at the earliest, the last at 95 % at the latest.
- How finely this shows depends on the vehicle model. Some models can only switch whole sections. A sprayer with a single spray effect only sputters.
- From 30 % blockage on, spraying also damages the machine. You pay for that in the workshop.
- **Failed nozzles leave untreated strips.** Application rate and consumption stay as in the base game. With Precision Farming this only applies to herbicide. Can be switched off in the settings.
- You can replace single nozzles: machine off, boom unfolded, walk to the nozzle and press the activate key (15 per nozzle).

## Wind and drift

From 11 km/h of wind the spray is moved, at most 3 m. Herbicide on a field of your neighbour costs compensation. The display warns you. Can be switched off in the settings.

## Washing the outside

Spraying leaves residue on the outside of the machine. From 50 % it causes workshop damage. Wash it off with the high-pressure washer.

## Cleaning

| Step | Duration | Cost | Effect |
|---|---|---|---|
| Rinse tank | 30 s | 2 | Removes 50 % of the residues in the tank |
| Flush lines | 45 s | 28 | Removes 75 % of the residues in the lines |
| Clean filters/nozzles | 60 s | about 61 | Removes 90 % of filter residues and nozzle blockage |

- The sprayer must be off. While cleaning runs, you cannot turn it on, fold it or hand it to a helper. A message tells you why.
- **Rinsing the tank and flushing the lines** need a tank at most 10 % full and an unfolded boom. The sprayer sprays while doing so.
- Sprayers on a tractor without own pump need the running engine. Its speed rises for the PTO. If you stop it, the flush waits.
- Water is part of the price. You do not need to fill any.

## Residues of another product

You can move the display and change its size on the AgriSystems page. Every player sets this for themselves.

If you change the product without cleaning, the display warns you as long as at least 5 % is left. This is only a warning for now; your crops are not harmed.

## Settings

On the menu page the host or an admin can switch the whole mod, wear, calibration loss, untreated strips and wind drift on or off and set the wear rate.
