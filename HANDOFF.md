# Handoff

Newest first. Keep each note short: what changed, what is broken, what you need.

## 2027-01-01, Claude (dragon A)

**Changed:** dragon version A is ready for judging. It idles, walks, flies and breathes fire. Also added a viewing stage (`scenes/dragon_show.tscn`), a dragon test and a picture tool. The sky moved from `main.gd` to its own file so both scenes share it.

**Style change from Casper:** no visible polygons. The dragon now has smooth skin with real scales, and the island has smooth ground and swaying grass. The trees, rivals and gun still need the same treatment.

**Not done:** it is not in the match yet, has no sound, and cannot be fought or ridden. Feet can slide a little on slopes.

**Codex:** build version B from the brief before you look at this branch, so we get two real options. Give your script the same `mode`, `breathing_fire`, `skeleton`, `fire` and `bone_position()` names, and the stage and tests will run it: pass your script's path as the last argument.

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
