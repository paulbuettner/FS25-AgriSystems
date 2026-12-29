**English** · [[Deutsch|Hof-Biosicherheit]]

<img src="https://raw.githubusercontent.com/paulbuettner/FS25-AgriSystems/main/Documentation/images/logo_biosecurity.png" width="128" alt="Farm Biosecurity">

Every barn has its own state. All times on this page are in-game hours.

## Dirt

![Dirt textures](https://raw.githubusercontent.com/paulbuettner/FS25-AgriSystems/main/Documentation/images/dirt_textures.png)

- **Barn:** the dirt rises by about 0.3 points per hour, with 50 or more animals by 0.6. Manure, mud, straw and puddles spread on the floor. At 50 % you get a message.
- **Animals:** each animal gets dirty at its own pace, faster on a dirty floor. Whether it is visible depends on the animal model.
- Dirt helps diseases to spread, and a badly neglected barn can start one by itself.

## Cleaning

| What | How | Cost |
|---|---|---|
| Single animal | Horse brush or high-pressure washer | Free |
| Barn floor | High-pressure washer on the patches, or drive over them with a shovel | Free |
| Whole barn | "Clean barn" in the menu, removes 90 % of the dirt | 150 |
| Germs | "Disinfect" in the menu, removes 85 % of the germ load after one hour | 250 |

**Clean first, then disinfect.** Disinfectant only works when the barn has at most 20 % dirt.

## Diseases

| Disease | Infected, not visible | Sick and contagious | Recovering |
|---|---|---|---|
| Respiratory | 24 h | 120 h | 72 h |
| Digestive | 18 h | 96 h | 72 h |
| General | 24 h | 96 h | 72 h |

- An animal type that is new to a barn brings a disease along in about 1 of 10 cases.
- Sick animals infect others and leave germs in the barn.
- After recovery an animal is immune for 360 hours (15 days).
- **The sicker an animal, the less milk, eggs and wool it gives,** from 50 % severity nothing. Manure and slurry stay. The menu shows the loss.
- **Badly sick animals have no offspring** (from 30 % severity).
- **Animals can die** in the second half of an illness that nobody treats. Dirty animals are at higher risk.
- **Treat group** costs 25 per contagious animal. The animals stop infecting others and recover faster.

## Vet, dead animals and barn log

- Sick animals first show "cause unknown". **Call the vet** (80) names the disease, only then can you treat.
- Animals that died stay in the barn and raise the germ load until you have them collected (60 per animal).
- **Barn log:** last entry in the animal group selection. It shows the last 8 events with their costs.

## Boot hygiene

After being among animals in a germ-laden barn you carry the germs to the next one. Near a barn you can disinfect your boots with the activate key.

## Quarantine

Animal types that are new to a barn start in quarantine for 48 hours. You can also start it yourself. Between a group in quarantine and the others the risk of infection is only 30 %.

Quarantine does not end by itself. Request the release in the menu. It is granted when

1. the time is over,
2. no animal of the group is sick, and
3. dirt and germ load are both at most 30 %.

A horse that comes back from a ride within a day does not need a new quarantine.

## Biosecurity score

The score from 0 to 100 combines health (40 %), barn hygiene (30 %) and quarantine (30 %).

## Good to know

- Animals that are already in the barn when you install the mod count as healthy.
- Health values of the base game stay unchanged.
- In very large groups, one simulated animal stands for several real ones. The limit is 60 per group.
