**English** · [[Deutsch|Spritzen-und-Hygiene]]

# Spray & Hygiene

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
- **The effect is visual.** Application rate, consumption and yield stay as in the base game, so the area behind a failed nozzle still counts as sprayed.

## Cleaning

| Step | Duration | Cost | Effect |
|---|---|---|---|
| Rinse tank | 30 s | 2 | Removes 50 % of the residues in the tank |
| Flush lines | 45 s | 28 | Removes 75 % of the residues in the lines |
| Clean filters/nozzles | 60 s | about 61 | Removes 90 % of filter residues and nozzle blockage |

- The sprayer must be off. While cleaning runs, you cannot turn it on, fold it or hand it to a helper. A message tells you why.
- When you flush the lines with the boom unfolded, you see it spray.
- Water is part of the price. You do not need to fill any.

## Residues of another product

If you change the product without cleaning, the display warns you as long as at least 5 % is left. This is only a warning for now; your crops are not harmed.

## Settings

On the menu page the host can switch the whole mod, wear and calibration loss on or off and set the wear rate.
