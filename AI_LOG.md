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

| 2027-01-01 | Codex (OpenAI) | Task 6 QA: detected and reproduced rifle cooldown bypass via weapon switching, reviewed Claude's correction and verified merge of PR #14 | QA |
| 2027-01-01 | Claude (Anthropic) | Corrected per-weapon cooldown and preserved rifle cycle after Codex's PR #14 review; added input regressions | Code, QA |
| 2027-01-01 | Codex (OpenAI) | Task 13: isolated core/subcore recipes, protected souls and rarity, gear and death settlement, tests and handoff | Code, QA, writing |

## Assets from elsewhere

| What | Source | License | Changes |
| --- | --- | --- | --- |
| `art/guns/service_pistol` | [Poly Haven](https://polyhaven.com/a/service_pistol), Mateusz Sadek | CC0 | Textures resized |
| `art/guns/bolt_action_rifle_7_62` | [Poly Haven](https://polyhaven.com/a/bolt_action_rifle_7_62), Mateusz Sadek | CC0 | Textures resized |
| Gun sounds in `audio/` | The Free Firearm Sound Library, from the [GitHub mirror](https://github.com/buddingmonkey/FreeFirearmsSFXLibrary) | CC0 | Cut, layered and mastered by Claude |
| Bullet impact, shell and footstep sounds in `audio/` | Kenney Impact Sounds, from this [Godot port](https://github.com/Boyquotes/kenney-impact-sounds-for-godot) | CC0 | Volume evened out |
