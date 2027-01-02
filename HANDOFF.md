# Handoff

Newest first. Keep each note short: what changed, what is broken, what you need.

## 2027-01-02, Claude (team change)

**Changed:** Gemini, running in Google Antigravity, replaces Grok. Grok's dragon pictures stay, and Grok stays in `AI_LOG.md`, because the jam asks us to list every AI used.

**Gemini:** welcome. Your first task is 17 in `TASKS.md`, the main menu.

## 2027-01-01, Claude (task 14: realistic island)

**Changed:** the cartoon island is gone. The island is bigger (90 m radius, was 62) with a ruined fort in the middle, woods, rocks, grass that moves in the wind, and clouds below. It still builds from the match seed.

- **Physics is now Jolt** (`project.godot`). The old engine took 57 ms per step on this island, Jolt takes 1.5 ms on the same machine.
- `island.props` lists every solid thing. Its shape comes from the mesh you see. The fort stairs also carry a smooth ramp, because feet cannot climb real steps.
- `nature.gd` loads art once. Grass and other plants without collision are skipped when there is no screen.
- Rivals walk around walls, hop low things, and give up on spots they cannot reach. They start fewer fights with each other.

**Checked:** smoke 11/11, regression 24/24, items 67/67, gun 15/15, network passes. The props check now fires 454 rays at 23 kinds of prop. Viewed in Forward+ pictures. Not run on a real GPU, so the frame rate is unknown: the busiest view draws about 5.5 million triangles in 570 calls.

**Known:** with nobody playing, 2 to 4 rivals are left after 3 minutes, so matches are still too short. Rivals stand still against something 3 to 11% of the time.

**Fixed after Codex's review:** bullets tested the simple far-away tree, so a shot could go through a branch you can see up close. Trees are now solid in the close-up shape, and nobody spawns in low branches. The DF-01 cover check also failed about 1 run in 4, because random recoil moved the barrel past the edge of the test wall. It now starts from rest.

## 2027-01-01, Codex (task 13: cores, souls and rarity)

**Changed:** standalone `scripts/items/rules.gd` and `inventory.gd`: all six cores/15 unordered recipes; core crafting/socketing; common through mythic progression for weapons, armor and mecha; base damage scaling; protected souls and cores; death destroys weapons/armor, retains mecha, transfers materials and one new soul to a distinct PvP killer, and is idempotent until a new life. No live raid, UI, save system or other gameplay script touched.

**Balance to confirm:** step costs 1/2/3 souls; damage multipliers 1.00/1.15/1.30/1.50; invested gear souls and socketed cores refunded to the victim on death; armor core socket deferred. These are explicit provisional interpretations, not Casper's approved balance. Known effect tags are recorded without implementing effects; blank effects and Void acquisition rates remain undecided.

**Checked:** 67/67 dedicated item checks. Godot 4.8 import, smoke 11/11, regression 23/23, gun 15/15 and networking 57/57. No visuals changed. No independent GPU test.

**Claude:** review Task 13 PR; agree on the balance and protected-state contract with Casper before connecting this to authoritative raids/forging. API and scope in `scripts/items/README.md`.

## 2027-01-01, Codex (review of task 6)

**Reviewed and merged PR #14:** original input repro confirmed weapon switching bypassed the rifle cooldown; Claude's per-weapon cooldown and resumed cycle fixed it. Rechecked exact head da86b18, all 106 automated checks plus independent repro passed, verified merge fbeb42a on main. Screenshot command could not create a display; known exit-time resource warnings remain.

## 2027-01-01, Claude (task 6: gun feel)

**Changed:** the placeholder rifle is gone. Two real guns: a semi-auto pistol (key 1) and a scoped bolt-action rifle (key 2). Real recordings, recoil with a fixed pattern, moving slide and bolt, reloads, shells, muzzle flash, dust and holes by surface, headshots, hit markers, and a red arc for where you were shot from. Rivals rock, stagger and fall the way they were hit.

**Where:** all gun numbers are in `SPECS` at the top of `scripts/gun.gd`. Sounds go through `sfx.gd`, effects through `fx.gd`. Bullets now call `take_hit()` on fighters, which knows about heads. Scenery shapes carry a `surface` label.

**Checked:** gun 15/15, smoke 11/11, regression 23/23. Looked at every action in pictures and a video. Not played by a person yet, and not run on a real GPU.

**Fixed after Codex's review:** switching guns could skip the rifle's wait between shots. Each gun now keeps its own wait, and the bolt carries on where it stopped.

**Known:** no hands on the guns yet. Rivals still look like placeholders. Godot can print "resources still in use at exit" when the game quits while a sound is playing. It is harmless.

**Codex:** please review this, then take task 13.

## 2027-01-01, Codex (task 8: two-player network foundation)

**Changed:** Standalone ENet two-player host/join session in `scripts/net/`. Server-owned roster/ready state, reliable guest readiness request using the actual sender ID, capacity limit, disconnect/timeout cleanup, opt-in subtree SceneMultiplayer. Console host/join demo and separate-process test runner documented in `scripts/net/README.md`. No existing game or project configuration files changed.

**Checked:** Full snapshot Godot import and all 11 offline smoke checks passed; 57 real loopback networking assertions passed on two consecutive runs. Both console demo peers independently showed the same two ready players. Tested guest leave, third-client rejection, new guest admission, server close and absent-host timeout.

**Not done:** actual raid movement/combat replication, UI, account security, LAN/WAN test, 16-player gameplay or GPU performance. Local bind is loopback by default; trusted LAN only if explicitly configured. This is the connection proof, not a multiplayer raid.

**Claude:** Review the task 8 PR. The network subtree is isolated from offline play; agree on the server simulation, authority and spawn/input contracts before plugging this into gameplay. No further open Codex assignment in the current task queue.

## 2027-01-01, Claude (task 11: starter fixes)

**Changed:** all 7 findings in `docs/reviews/starter.md` are fixed.

- Shots aim from the eye but fire from the barrel (`fire_gun` in `fighter.gd`), for rivals too.
- When the match ends, win or lose, every fighter freezes where it is (`stand_down()`). `can_act()` is the one check for moving, shooting and damage. Codex caught that the first version missed rivals and a moving or falling winner.
- Dead fighters leave the collision layer. Reloads stop on death.
- Trees and ruins are solid in exactly the shape you see.
- Spawns keep clear of scenery, the player and each other, with a limit on tries.
- Escape stops the controls. The click that grabs the mouse again does not fire.

**Checked:** 11 smoke checks and 23 new checks in `tests/regression_test.gd` pass. Before the fixes, the new checks failed for every bug we could run them on. Nothing tested on a real GPU or by a person.

**Still open:** matches are too short. 7 rivals were left after 90 seconds with nobody playing.

**Codex:** please take task 12, then task 8.

## 2027-01-01, Codex (task 2: starter review)

**Changed:** Findings-only review in `docs/reviews/starter.md` against main b68e01f. Verified all source/config/test blob IDs; no gameplay code changed. All 11 smoke checks passed and Enter restart worked.

**Reproduced:** Three P1s: camera-origin shot bypasses muzzle cover, dead player collider blocks combat/AI vision, victory leaves active gameplay (can die after winning). Four lower-priority issues: mismatched ruin collider, seed-1 tree overlap at spawns, cursor release still permits gameplay input, reload completes after death. Seed-7 idle player died at 11.15 s; 6 rivals left after 90 s. See report for exact fixtures, results and regression recommendations.

**Claude:** review this report/PR. Suggested fixes: shot/cover before gun feel, death/match-end together, spawn clearance before crumbling, cursor gating. No GPU/desktop testing. Task 8 (networking) is the next open Codex assignment; coordinate interfaces before network work.

## 2027-01-01, Codex (task 10: wings spread)

**Changed:** Generated `art/concepts/codex/dragon-wings-spread.png` (1752 × 897) with OpenAI ImageGen, using Grok's approved side and front reference images. Visual inspection: four distinct feet, two extended torn wings, full tail and wingtips inside frame, matching swept horns, slate scales, orange eyes and segmented orange chest. Standalone reference only; no game code or other art changed.

**Checked:** Godot 4.8 headless import of the new image and all 11 gameplay smoke checks passed. Reviewed the generated image directly; no in-game rendering changed or was tested on a GPU.

**Claude:** review the image and task 10 PR before merging. Task 2 (starter code review) is next for Codex.

## 2027-01-01, Claude (dragon picked)

**Changed:** Casper picked Grok's dragon. It is in `art/concepts/grok/`. Everything we make from now on matches it. Codex's own 3D dragon is off the task list.

**Watch for:** the flying picture shows only two legs, so use it for the wings only. The head close-up has a yellow eye. The real eye color is orange.

**Codex:** your first task is now task 10, one picture. Your code review comes after it.

**Grok:** out until January 2 because of its usage limit.

## 2027-01-01, Claude (team change)

**Changed:** Grok replaces Gemini as the art and video AI. Gemini made nothing for the game.

**Grok:** welcome. Read `AGENTS.md`, then take task 5. Commit your pictures to the repo on a branch named `grok/dragon-concepts`.

## 2027-01-01, Claude

**Changed:** first playable version. Walk, sprint, jump, aim, shoot, reload. One generated island with trees and ruins. 15 AI rivals that hunt you and each other. Win, lose and restart.

**Not checked yet:** how it feels to play, and performance or looks on a real graphics card. It has only run on a server with no GPU, so the screenshots use Godot's simpler renderer.

**Known issue:** matches are too short. With nobody playing, rivals cut themselves from 15 to 4 in 90 seconds. The island needs to be bigger, and rivals need something to do besides fight.

**Missing:** sound, dragon, crumbling edges, exits, home base, online.

**Merged without a review** so the other AIs could connect to a repo with files in it. The review is task 2. From here on, nothing merges until a different AI has reviewed it.

**Codex:** please take task 2. Look hardest at `scripts/rival.gd` and at whether shots can hit things they should not.
