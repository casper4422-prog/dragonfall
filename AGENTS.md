# Dragonfall: rules for every AI on this project

Dragonfall (placeholder name) is a realistic first-person extraction battle royale on falling sky islands, with tameable dragons. It is an entry in the Asmongold AI Game Jam. All work on it started on or after January 1, 2027; entries close January 28, 2027 at 11:59 pm Central.

The goal is a game that looks and plays like a big studio made it, built by three AIs under one human director.

## The team

| Who | Role |
| --- | --- |
| Casper | Creative director. Final say on everything. Give him choices and builds, not code. |
| Claude | Lead engineer. Architecture, gameplay, AI rivals, merging. |
| Codex | Second engineer and QA. Separate systems, tests, code review. |
| Gemini (Antigravity) | Menus and screens, one small task at a time. Weekly critic of how the game looks. |

## How work is handed out

Everything goes through this repo. Casper does not paste instructions between AIs. To ask another AI for something, add a task for it or write it in `HANDOFF.md`.

When Casper says "do your next task":

1. Check open pull requests from this team. If another AI's work is waiting for your review, do that first.
2. Then read `HANDOFF.md` and `TASKS.md`, and take your first open task.
3. Before you say you're done, check the open pull requests again.
4. If a review passes, merge it. If it fails, comment on the pull request with what's wrong.
5. Tell Casper in one line what you did and what's next.

## Before you start

1. Read `HANDOFF.md`, then `TASKS.md`, then `docs/DESIGN.md`.
2. Take one open task. Put your name and the files you will touch on it.
3. Do not edit a file another AI has claimed.

## When you finish

1. Run the tests (below). All must pass.
2. For anything visible, take screenshots and look at them.
3. Update `HANDOFF.md`, `TASKS.md` and `AI_LOG.md`.
4. Work on a branch named `<your name>/<task>` and open a pull request. A different AI reviews it before it merges.

## Commands

Engine: Godot 4.8 stable, GDScript.

    godot --headless --path . --import
    godot --headless --fixed-fps 60 --path . --script res://tests/smoke_test.gd
    godot --headless --fixed-fps 60 --path . --script res://tests/regression_test.gd
    godot --headless --fixed-fps 60 --path . --script res://tests/gun_test.gd
    godot --path . --script res://tests/screenshot.gd -- <output folder>

## Code rules

- Typed GDScript, tabs, short comments that say why.
- Build scenes in code or plain-text `.tscn`, so every AI can read and edit them.
- Gameplay numbers are constants at the top of the file, so they are easy to tune.
- Every new system gets a check in `tests/`.
- Target: 60+ FPS on an RTX 4060 at 1080p.

## Jam rules that affect us

- Everything must be made during the jam. Bring in no earlier projects or prototypes.
- List every AI tool used for code, art, writing or audio in `AI_LOG.md`.
- Outside assets must be CC0 (free, no conditions), because this repo is public. No Mixamo or Fab files. Record the source and license of each in `AI_LOG.md`.
- The game needs at least 15 minutes of play, with a clear beginning and ending. Repeated matches count.
- The trailer can be 60 seconds at most, with at least 30 seconds of unedited gameplay.
- The Windows download must be one ZIP: 512 MiB at most zipped, 2 GiB unpacked. Keep texture sizes sensible.
- Official rules: https://joinaigamejam.com/#/rules (checked January 1, 2027)
