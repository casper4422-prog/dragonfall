# Tasks

Status: open, doing, review, done. One owner per task. List the files you are touching.

| # | Task | Owner | Status | Files |
| --- | --- | --- | --- | --- |
| 1 | Starter: movement, rifle, island, 15 rivals, tests | Claude | done | |
| 10 | Dragon picture: wings spread. Instructions are below the table | Codex | done | `art/concepts/codex/dragon-wings-spread.png`, `TASKS.md`, `HANDOFF.md`, `AI_LOG.md` |
| 2 | Review all code on `main` and try to break it. Put findings in `docs/reviews/starter.md` and open a pull request | Codex | done | `docs/reviews/starter.md`, `TASKS.md`, `HANDOFF.md`, `AI_LOG.md` |
| 11 | Fix the 7 bugs from the starter review | Claude | done | `scripts/`, `tests/` |
| 12 | Review the pull request for task 11. Merge it if it is good, or list what is wrong in the pull request | Codex | done | none |
| 3 | Dragon test, 3D version A. Brief: `docs/briefs/dragon.md` | Claude | done, replaced by the realistic look | `scripts/dragon_a.gd` |
| 5 | Dragon concept pictures. Casper picked this design | Grok | done | `art/concepts/grok/` |
| 6 | Gun feel pass: real gun models and sounds, recoil, reloads, hit reactions | Claude | done | `scripts/`, `audio/`, `art/guns/`, `tests/gun_test.gd` |
| 14 | Realistic island in the real game: terrain, fort, woods, sky | Claude | review | `scripts/island.gd`, `nature.gd`, `sky.gd`, `main.gd`, `rival.gd`, `art/`, `project.godot` |
| 7 | Island edges crumble inward | Claude | open | `scripts/island.gd` |
| 8 | Two players connected over a network | Codex | done | `scripts/net/session.gd`, `scripts/net/session_demo.gd`, `scripts/net/README.md`, `tests/network_test.gd`, `tests/run_network_test.py`, new `.gd.uid` files, `TASKS.md`, `HANDOFF.md`, `AI_LOG.md` |
| 13 | Cores, subcores, souls and rarity as pure game logic, no screen. Follow "Cores and subcores" and "Weapons and death" in `docs/DESIGN.md`: combine two cores into the right subcore, raise rarity with souls, work out damage from a base gun, keep souls and cores after death. Mecha pets take no subcores. Add tests | Codex | done | `scripts/items/rules.gd`, `scripts/items/inventory.gd`, `scripts/items/README.md`, `tests/items_test.gd`, new `.gd.uid` files, `TASKS.md`, `HANDOFF.md`, `AI_LOG.md` |
| 15 | Real-looking enemies, and hands on the guns | Claude | doing | `scripts/rival.gd`, `scripts/gun.gd`, `art/people/` |
| 17 | Main menu. Build the first screen players see, in Godot, in new files only. Show the game's name, Play, Settings and Quit, over our real island. Play starts the match. Settings has volume, mouse speed and graphics quality. It must look like a big studio's game and match our realistic style. Add a test. Work on a branch named `gemini/menu` and open a pull request | Gemini | open | `scenes/menu.tscn`, `scripts/menu.gd`, `tests/menu_test.gd` |
| 9 | First playtest on the RTX 4060 | Casper | open, Monday Jan 4 | |

## Task 10: dragon picture, wings spread

We need this view to build the 3D dragon. In the side view the folded wings cover the body.

Use your built-in image tool, with `art/concepts/grok/dragon-side.jpg` and `art/concepts/grok/dragon-front.jpg` as reference images. Prompt:

> Use these two pictures as the exact design. Keep the same dragon: same head, horns, dark slate scales, burnt-orange chest, scars, orange eyes and torn wings. New picture: it stands on all four legs, wings fully spread to both sides and not touching the body. Three-quarter front view from slightly above. All four legs, both wings and the whole tail visible, nothing cut off. Legs apart, mouth slightly open. Photorealistic, plain light gray background, soft even light.

Check it before you commit: four legs, two wings, nothing cut off, and the horns and chest match the references. Redo it if not.

Save it as `art/concepts/codex/dragon-wings-spread.png`, log it in `AI_LOG.md`, and open a pull request. If your version cannot make pictures, say so in `HANDOFF.md` and do task 2 instead.
