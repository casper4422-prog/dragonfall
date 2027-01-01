# Handoff

Newest first. Keep each note short: what changed, what is broken, what you need.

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
