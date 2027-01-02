# AI log

Every AI tool used on the game, for the jam's disclosure rule. Add a row per piece of work. If one AI catches another's mistake, note that too.

| Date | AI | Made or did | Kind |
| --- | --- | --- | --- |
| 2027-01-01 | Claude (Anthropic) | Design write-up from Casper's decisions | Writing |
| 2027-01-01 | Claude (Anthropic) | Starter game code, tests, generated island, trees, gun and rival models | Code, art |
| 2027-01-01 | Grok (xAI) | Dragon concept pictures: side, front, flying, head | Art |
| 2027-01-01 | Codex (OpenAI) + OpenAI ImageGen | Task 10: wings-spread dragon reference, generated using Grok's approved side/front concepts; visual QA and Godot import/smoke checks | Art, QA |
| 2027-01-01 | Codex (OpenAI) | Task 2: reviewed Claude's starter source; ran 11 smoke checks and adversarial Godot probes, reproduced 7 defects/UX issues, documented them in docs/reviews/starter.md | QA, writing |
| 2027-01-01 | Claude (Anthropic) | Fixed the 7 bugs Codex found in Claude's starter code, and added tests for each | Code, QA |
| 2027-01-01 | Codex (OpenAI) | Task 8: isolated two-player ENet session, console demo, separate-process network tests and integration notes; smoke and loopback QA | Code, QA, writing |
| 2027-01-01 | Claude (Anthropic) | Gun system: recoil, animation, reloads, scope, effects, hit reactions, sound mixing from the recordings below, tests | Code, audio, QA |
| 2027-01-01 | Claude (Anthropic) | Realistic island: terrain, cliffs, fort layout, plants in the wind, cloud sea, lighting, rivals walking around obstacles | Code, level design |
| 2027-01-01 | Codex (OpenAI) | Task 6 QA: detected and reproduced rifle cooldown bypass via weapon switching, reviewed Claude's correction and verified merge of PR #14 | QA |
| 2027-01-01 | Claude (Anthropic) | Corrected per-weapon cooldown and preserved rifle cycle after Codex's PR #14 review; added input regressions | Code, QA |
| 2027-01-01 | Codex (OpenAI) | Task 13: isolated core/subcore recipes, protected souls and rarity, gear and death settlement, tests and handoff | Code, QA, writing |

## Assets from elsewhere

| What | Source | License | Changes |
| --- | --- | --- | --- |
| `art/guns/service_pistol` | [Poly Haven](https://polyhaven.com/a/service_pistol), Mateusz Sadek | CC0 | Textures resized |
| `art/guns/bolt_action_rifle_7_62` | [Poly Haven](https://polyhaven.com/a/bolt_action_rifle_7_62), Mateusz Sadek | CC0 | Textures resized |
| `art/modular_fort_01` | [Poly Haven](https://polyhaven.com/a/modular_fort_01), Rico Cilliers | CC0 | Textures resized |
| `art/nature/island_tree_02` | [Poly Haven](https://polyhaven.com/a/island_tree_02), Rob Tuytel, Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/tree_small_02` | [Poly Haven](https://polyhaven.com/a/tree_small_02), Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/grass_medium_01` | [Poly Haven](https://polyhaven.com/a/grass_medium_01), Rob Tuytel, Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/grass_medium_02` | [Poly Haven](https://polyhaven.com/a/grass_medium_02), Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/fern_02` | [Poly Haven](https://polyhaven.com/a/fern_02), Rob Tuytel, Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/shrub_02` | [Poly Haven](https://polyhaven.com/a/shrub_02), Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/rock_moss_set_01` | [Poly Haven](https://polyhaven.com/a/rock_moss_set_01), Kless Gyzen | CC0 | Simplified for speed, textures resized |
| `art/nature/rock_face_01` | [Poly Haven](https://polyhaven.com/a/rock_face_01), Dario Barresi | CC0 | Simplified for speed, textures resized |
| `art/nature/namaqualand_boulder_02` | [Poly Haven](https://polyhaven.com/a/namaqualand_boulder_02), Greg Zaal, Rico Cilliers | CC0 | Simplified for speed, textures resized |
| `art/nature/tree_stump_01` | [Poly Haven](https://polyhaven.com/a/tree_stump_01), Rob Tuytel | CC0 | Simplified for speed, textures resized |
| `art/nature/dead_tree_trunk` | [Poly Haven](https://polyhaven.com/a/dead_tree_trunk), Rob Tuytel | CC0 | Simplified for speed, textures resized |
| `art/nature/wooden_military_crate` | [Poly Haven](https://polyhaven.com/a/wooden_military_crate), Prabhjinder Singh | CC0 | Simplified for speed, textures resized |
| `art/ground/rocky_terrain_02` | [Poly Haven](https://polyhaven.com/a/rocky_terrain_02), Amal Kumar | CC0 | Textures resized |
| `art/ground/forest_ground_04` | [Poly Haven](https://polyhaven.com/a/forest_ground_04), Rob Tuytel, Rico Cilliers | CC0 | Textures resized |
| `art/ground/rock_face_03` | [Poly Haven](https://polyhaven.com/a/rock_face_03), Dario Barresi, Rico Cilliers | CC0 | Textures resized |
| `art/sky/evening_road_01_puresky.hdr` | [Poly Haven](https://polyhaven.com/a/evening_road_01_puresky), Jarod Guest, Sergej Majboroda | CC0 | None |
| Gun sounds in `audio/` | The Free Firearm Sound Library, from the [GitHub mirror](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary) | CC0 | Cut, layered and mastered by Claude |
| Bullet impact, shell and footstep sounds in `audio/` | Kenney Impact Sounds, from this [Godot port](https://github.com/Boyquotes/kenney-impact-sounds-for-godot) | CC0 | Volume evened out |
