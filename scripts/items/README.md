# Task 13: protected item progression

Pure GDScript data and logic, no HUD or changes to the live raid. IDs are lowercase.
`rules.gd` contains the six basic cores, all 15 unordered recipes, four known effect
tags and four rarity tiers. Void is marked as the rarest subcore; drop rates and
blank effects are not decided by DESIGN.md and are not invented here.

`inventory.gd` owns one player's materials, protected soul/core stash and registered
gear. The future authoritative game awards basic cores from PvE, registers forged
gear, and calls `resolve_death(killer)` only for a confirmed death; pass no killer
for environmental/PvE death. A distinct killer gets carried materials and a new
soul, not any of the victim's existing souls/cores/upgrades. Repeated death calls
are ignored until `begin_life()`. Gear is destroyed on death; socketed cores and
spent souls are returned to the victim's stash, and mecha pets (including their
investments) survive. A replacement gun starts common/plain and can be reforged
using those recovered resources. Crafting consumes one of each distinct basic core;
socketing moves an existing core out of the stash and replacing/unsocketing returns
it. Mecha accept basic cores only; armor has rarity but no elemental socket until
its rules are decided. The future crafting station owns material costs.

**Balance proposals, not director-approved:** each rarity step costs 1, 2, then 3
souls; damage scales by 1.00, 1.15, 1.30, 1.50 from the supplied base damage. All
numbers are centralized in `rules.gd`. Cores supply elemental IDs, not an invented
damage multiplier. No effects, loot drops, armor mitigation, resource persistence
to disk, or PvP authority have been wired up. Refunds on death are an explicit
interpretation of souls/cores surviving while gear is destroyed; confirm with Casper.

Run:
```
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . --script res://tests/items_test.gd
```
