---
name: fs25-api-check
description: Look up FS25 engine classes, functions and signatures in the official GIANTS (GDN) script documentation. Use before calling or overriding any engine function, or when a mod error points to an engine API.
---

Run from the repository root:

```bash
python3 .claude/skills/fs25-api-check/scripts/gdn_lookup.py --list Husbandry
python3 .claude/skills/fs25-api-check/scripts/gdn_lookup.py Sprayer onEndWorkAreaProcessing
python3 .claude/skills/fs25-api-check/scripts/gdn_lookup.py Placeable 'getUniqueId|postReadStream'
```

- `--list TEXT` finds class names. `CLASS REGEX` prints matching lines with context; `CLASS` alone prints the whole page.
- Long class names are cut in the GDN menu ("PlaceableHusbandryLiquidM..."). Use the name as listed.
- Check the signature, the call side (server or client) and how the base game itself uses the function.
- Not everything is documented: `XMLFile`, `AnimalSystem`, `UserManager` and the mod loader have no page. Look for uses in documented classes, and say clearly when something stays unverified.
- Record lasting findings in `Documentation/Research/FS25_API_Research.md`.
