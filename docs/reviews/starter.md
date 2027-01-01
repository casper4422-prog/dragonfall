# Starter code review — task 2

**Reviewer:** Codex (OpenAI) · 2027-01-01  
**Reviewed revision:** b68e01f7d8d122b5dc8a13d9dd22d45183909df3 on main.  
**Scope:** All six gameplay scripts, project and main scene, both existing test scripts. Findings-only review; no gameplay files modified. Claude owns gameplay fixes.

## Verdict

The starter is viable as a prototype and all 11 existing smoke checks pass. Do not treat that as release clearance: adversarial checks reproduced **three high-priority gameplay defects** and **four other correctness/UX issues**. Fix shot/cover and match-state issues before gun-feel polish. The observed pace also needs tuning, as already noted in the handoff.

Severity: **P1** = significant gameplay correctness/fairness; **P2** = noticeable correctness or UX issue; **P3** = small state/presentation issue. No startup crash was reproduced.

## Reproduced findings

### DF-01 — P1: Shots bypass cover in front of the gun

**Where:** scripts/player.gd:151–169 (camera-origin ray, muzzle-origin tracer); scripts/fighter.gd:35–41.

The hit is calculated from the camera, but the visible gun fires from an offset muzzle. With cover between muzzle and target, the camera ray can miss cover and damage the target anyway. The resulting tracer can visibly pass through the obstruction. This is especially important for an extraction shooter where cover must be dependable.

**Reproduction (headless isolated fixture using real Player/Rival scripts):**

1. Spawn a player at (0, 0, 0) and a stationary rival at (0, 0, -5); disable both physics processes. Wait 60 physics frames so the gun presentation settles. Rifle is at hip, facing -Z.
2. Add a StaticBody3D box centered at (0.22, 1.4, -1.35), size (0.20, 2, 0.20). Wait five physics frames.
3. Raycast from camera and muzzle separately to rival position plus (0, 1.62, 0), excluding only the player RID.
4. Set player._rng.seed = 100; call the actual player.shoot() once.

**Observed:** camera ray hits rival; muzzle ray hits wall; actual rival HP drops 100 → 80. Muzzle position approximately (0.24, 1.404, -1.004).

**Recommendation:** Establish a camera aim point, then validate the physical weapon-to-aim path; treat intervening solid collision as the first impact (including a muzzle embedded in a wall). Define close-range convergence so ADS stays intuitive. Use that same final impact for damage, tracer and hit marker. Consider the same origin consistency for rival weapons; their visual weapon is offset from their ray origin too, but the equivalent rival fixture was not run.

**Regression:** Clear shot hits fighter; intervening muzzle blocker prevents damage; obstructed camera ray does not shoot through cover; muzzle already inside cover is handled; impact and tracer agree.

### DF-02 — P1: Dead player remains an invisible combat blocker

**Where:** scripts/fighter.gd:23–31,35–41; scripts/player.gd:104–129 (no death collision cleanup); compare scripts/rival.gd:159–170 (rival removes collision on death).

Player is removed from the fighters group on death, but the player capsule remains on collision layer 1 with physics processing continuing. Unlike dead rivals, it blocks bullets and rival line-of-sight even though it cannot take damage. This changes the surviving AI fight after the player dies and could become a multiplayer issue if copied into networked actors.

**Reproduction:** Stationary rival shooter at (0, 0, 5), dead player at origin, second stationary rival at (0, 0, -5). Call player.take_damage(1000), wait two frames, then use shooter.fire_ray(shooter.eye_position() - Vector3.UP * 0.3, Vector3.FORWARD, 7). Also call shooter.can_see(victim).

**Observed:** Dead player collision layer = 1; ray hits dead player rather than other rival; victim HP unchanged; can_see(victim) returned false.

**Recommendation:** Retire the player's active combat collider on death, as for rivals. Decide whether death freezes the camera/match or transitions to a spectator state. If a visible corpse is wanted, give it an explicit collision policy instead of leaving the invisible live capsule in place.

**Regression:** Former player capsule does not absorb live combat rays or block rival visibility; dead player cannot move/shoot or keep active combat state.

### DF-03 — P1: Winning ends the message, not the gameplay

**Where:** scripts/main.gd:67–92; scripts/player.gd:104–129,151–153.

_finish() only sets finished and HUD text. It does not change live player controls, weapon or damage rules. A winner can move off the edge, continue firing or die while victory remains on screen. _finish(false) cannot change the already-finished result.

**Reproduction:** Instantiate real main scene with rivals disabled, add a single rival, register its death with the match's existing _on_rival_died, kill it, then hold forward and fire for 60 physics frames. Call player.take_damage(1000) after the win.

**Observed:** finished=true, controls_enabled=true, player moved 5.97 m, ammo 30 → 20. After lethal damage, alive=false but HUD still read “Last one standing / Press Enter to play again.”

**Recommendation:** Define terminal match state; stop active combat/movement and timers or use a deliberately separated post-match spectator state. Keep restart input working; prevent double resolution and lock rewards before implementing extraction/multiplayer. Gate direct gameplay methods, not only input or the message.

**Regression:** Upon victory or defeat, no extra shots, unintended actions or contradictory result; Enter starts a fresh match.

### DF-04 — P2: Ruin collider differs from the visible tapered mesh

**Where:** scripts/island.gd:182–200.

Ruin mesh is tapered (top radius 0.65, bottom radius 0.8, nine sides); physics uses a uniform 0.75-radius cylinder. Some visually clear rays hit the solid collider, and others pass through visible stone near the bottom edge.

**Reproduction:** Seed 7, first ruin at (9, 1.955007, 0), height 3.0. Compute the visual cylinder's instance transform exactly as the source does, from column position and height/5. Cast short rays parallel to Z from z=-1.2 to +1.2, x=9+offset and y at top minus 0.12 or bottom plus 0.5. Compare actual physics ray with intersections against visual mesh's transformed triangles using Geometry3D.segment_intersects_triangle. In headless dummy rendering, reading the MultiMesh instance transform returns identity, so use the source transform calculation instead.

| Sample | Mesh intersection | Physics intersection |
| --- | --- | --- |
| Top, offset 0.69 m | No | Yes |
| Top, offset 0.72 m | No | Yes |
| Bottom, offset 0.76 m | Yes | No |

**Recommendation:** Use matching convex tapered collision shape from visible mesh, with intentionally documented tolerances. Validate cover against collision and rendered mesh together. Inspect tree trunk colliders too (tapered visual trunk vs broader/taller cylinder); tree mismatch was identified statically, not separately ray-tested.

**Regression:** Cover edges agree with visible geometry across upper/lower samples; ray and movement collision use the same intended tolerance.

### DF-05 — P2: Rival spawn positions intersect solid scenery

**Where:** scripts/main.gd:49–60; scripts/island.gd:37–42,153–171.

Spawn selection only enforces radial distance from player, not capsule clearance from scenery or earlier fighters. This becomes risky if island edges change.

**Reproduction:** Instantiate Main with match_seed=1, disable physics for player and each rival before their first tick; wait five physics frames. Run intersect_shape using each rival's actual capsule shape and global transform, excluding its own RID.

**Observed:** Hale at (0.319643, 0.262703, 39.83737) overlaps island shape 25; Orla at (39.71338, 3.605591, 16.03799) overlaps shape 70. These are tree shapes, not ground. Separate approximate radial/height clearance screen of seeds 1–12 found potential scenery overlaps in seeds 1, 2, 3, 6 and 11. No rival-rival overlap detected in that small sample; code nevertheless lacks a separation check.

**Recommendation:** Validate candidates against collision mask, safe floor/island boundary, existing spawn positions and minimum player distance. Use bounded attempts and safe fallback (avoid an unbounded rejection loop if future crumbling shrinks the feasible area).

**Regression:** Seed sweep with overlap queries at spawn, including reduced island size and empty/no-safe-spot cases.

### DF-06 — P2/UX: Releasing mouse does not stop player actions

**Where:** scripts/main.gd:86–92; scripts/player.gd:96–129.

Escape releases the cursor as README states, but movement, aim and fire still poll global Input actions; only looking checks capture. A click intended to recapture can also fire. Whether Escape should pause is a director/design decision; accidental gameplay input during cursor release is the concern.

**Reproduction:** Set mouse mode to MOUSE_MODE_VISIBLE, press fire and aim for 30 physics frames via Input actions, then press forward for 60 frames. (Headless input injection, not a real desktop click.)

**Observed:** Mouse mode=0 (visible), aim true, magazine 30 → 25, forward movement in separate step 5.93 m. Actual desktop recapture click was not visually tested.

**Recommendation:** Explicitly gate actions when cursor is released/in menus; consume first recapture click so it doesn't spend ammo. Define whether Escape opens pause menu or only frees mouse.

**Regression:** No unintended shots or motion while interacting with menus; deliberate recapture resumes controls without firing.

### DF-07 — P3: In-progress reload completes after death

**Where:** scripts/player.gd:175–183.

Reload checks alive before awaiting the timer but not when it resumes. This updates a dead character's ammo and HUD.

**Reproduction:** Shoot, start reload, immediately deal lethal damage, wait 100 physics frames.

**Observed:** Dead player ended with full magazine, reloading=false. No crash or live shot after death observed.

**Recommendation:** Cancel/invalidate reload on death/match end, recheck state after timer. Combine with DF-03.

## AI and match observations (risks, not new confirmed defects)

- **Pacing already known:** rival.gd:68–111,123–139 checks frequently and targets visible fighters. In a seed-7 full match with no player input and normal health, player died at **11.15 seconds**. Rivals remaining after 15, 30, 45, 60, 75 and 90 seconds: 15, 15, 12, 10, 8 and 6. This confirms the existing handoff concern: 90 seconds of combat consumes most rivals, far below the intended 15-minute raid if nothing changes. Idle defeat is not itself a bug; do not force a 15-minute survival minimum. Measure active raid duration, time to first engagement, surviving rivals and fight frequency across seeds after larger islands, loot, objectives and extraction exist.
- **Navigation:** rival.gd:80–111,118–139 implements direct pursuit/strafe/wander with radial cliff avoidance. It does not plan around trees, ruins or blocked paths, and safety is radial rather than a floor/route query. Static architecture observation, not a demonstrated persistent stuck-bot bug. Before crumbling task, add path/steering and stuck recovery tests plus route/floor safety for moving edges.
- **Decision expression:** rival.gd:138–139 combines and/or; its 4% random-goal branch ignores island and no-target guards. Normal spawning assigns island, so no null-island crash reproduced. Clarify grouping and make null-safe before reusing rivals in other scenes/networking. Random goal refresh while engaged may be intentional and can be retained explicitly.
- **Shot policy:** All fighters are hostile currently; a stray ray hitting a different fighter in its path is not inherently a bug. Future teams, friendly creatures and scenery need explicit physics layers and damage policy. Both can_see and fire_ray currently query all physics body layers; agree on masks before multiplayer. Sight range (48 m) is not weapon reach (250 m); decide whether misses should remain damaging at long range. Miss-tracer fallback is 80 m (rival) or 200 m (player) rather than ray reach. Static observations, not evidence of bullets passing through solid cover.
- Solo without rivals has no automatic ending unless player dies; planned boss/extraction objectives and match timer are not implemented. Track those existing feature gaps separately; no new scope proposed.

## Validation and coverage

Environment: Godot 4.8.stable.official.6b1d9928d, Linux headless, fixed 60 FPS. All 27 text files in snapshot (including gameplay, scenes, config and instructions) downloaded and checked against their exact Git blob IDs. Concept images are not referenced by runnable starter; isolated local project included every source/configuration/test file, not standalone binary concept artwork. No GPU/display available, and no game visuals changed; no rendered screenshots, RTX 4060 FPS claims or graphics-quality signoff.

Official commands:

    godot --headless --path . --import
    godot --headless --fixed-fps 60 --path . --script res://tests/smoke_test.gd

Result: **ALL PASSED (11/11)**: land, walk, jump, ammo use, reload, five-hit rival kill, last-one-standing victory, player death, 15-rival spawn, rival combat, remaining-rival island check. Six rivals left after 90 seconds. No script/runtime errors in successful runs.

Additional positive control: On the real current scene, lethal damage followed by a parsed Enter key event successfully reloaded the scene, restored a living player and all 15 rivals. Smoke test itself does not test actual restart. Baseline island check only inspects survivors after 90 seconds; dead/fallen rivals removed from array are invisible to it, so it does NOT prove no rival ever falls. Add cause-specific death counters or track all initial rivals in dedicated regression test.

Adversarial probes used temporary local SceneTree scripts, real gameplay scripts and physics queries; fixture details and observed outputs are recorded above. They are not included separately in PR because task 2 requests the review document and gameplay test files are owned by lead engineer. Re-run or add permanent assertions as each fix is claimed. No external assets or AI providers used.

### Suggested order for Claude

1. DF-01 and DF-04 — shot/cover correctness before gun-feel polish.
2. DF-02 and DF-03 — death and terminal match state, with DF-07 addressed at same time.
3. DF-05 — validated and bounded spawn placement before island shrink; add spawn/fall and navigation checks.
4. DF-06 — cursor/input transition before player-facing polish.
5. Measure raid pacing on larger islands once objectives and exits exist. Keep network work separate until combat contract is stable.

No changes to main are proposed except this review and coordination docs. Review before merge.
