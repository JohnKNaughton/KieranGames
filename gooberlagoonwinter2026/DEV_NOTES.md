# Goober Lagoon: how we build it (notes for future sessions)

Goober Lagoon ("Goober" for short; it was called Zeldo Air Amplifier / ZAA until 2026-11-30) is a family-and-friends Wind Waker-style sailing adventure. It's built entirely from GDScript, with no asset files: models, music, sound and voices are all generated in code. It's played on a TV with PS5-style controllers, solo or in couch co-op.

## Folders and the pipeline
- `VIBECODINGFRIENDS/GooberLagoon_dev`: the only place agents edit. It is not a git repo.
- `VIBECODINGFRIENDS/GooberLagoon`: the playtest copy. The Desktop shortcut "Goober Playtest" runs it. Only the lead copies tested builds into it.
- `KieranGames/gooberlagoonwinter2026`: the git home, on `main`. Never commit `Play.bat` (it contains a local user path), `.godot/` or `*.import`.
- To ship a build:
  1. Copy dev to a scratch snapshot and rename `config/name` to "... STAGE" so it doesn't touch real saves.
  2. Import, then run the parse check.
  3. Run all four suites in parallel.
  4. If they're green, copy `scripts/` and `scenes/` into the playtest folder, restoring the name "Goober Lagoon". Copy project.godot too (dev's says "Goober Lagoon DEV").
  5. Do a muted boot check.
  6. Copy into KieranGames, commit and push.
- Always snapshot. Agents keep editing dev, so a live folder is never a stable test target.

## Running Godot (the user's rule: ALWAYS MUTED)
- Godot: the Godot 4.6.2 console exe from your local install (the "Goober Playtest" shortcut points at it; see Play.bat).
- Every launch uses `--audio-driver Dummy`. Add `--headless` unless you need pixels (screenshots).
- Parse check: `--headless --audio-driver Dummy --path <proj> --quit` (exit 0, no "SCRIPT ERROR").
  - This does NOT load BIOSLOP's `bs_*.gd` scripts (they're only loaded inside `scenes/bioslop.tscn`).
  - Check each of them with `--headless --audio-driver Dummy --path <proj> --check-only --script res://scripts/<file>.gd`, or run `scenes/bs_test.tscn`.
- BIOSLOP: read `BIOSLOP.md` (the contract, user decisions and Status notes) and `BIOSLOP_QUESTIONS.md`.
  - Suite: `scenes/bs_test.tscn`. Always run it with `--fixed-fps 60`: without the flag it runs in real time, so it's about 10x slower and the timing checks can't measure below 16.7 ms.
    - The whole suite takes about 3 minutes with no `--steps`. To run part of it, pick from `--steps=core,shell,heroes,audio,foes,rides,levels_a,levels_b,levels_c,play,grotto,snacks,meta,bots,input,arena,ghost,awards,dares,hats`.
  - Bot playtests: `scenes/bs_playtest.tscn -- --mission=N --bots=1..4 --diff=easy|arcade`.
- Static funcs must never be named `reload`: a static `reload()` overrides `Script.reload` and wipes the script's static state.
- Suites, each printing `==== X TEST DONE ====`:

  | Suite | Last green count | Notes |
  |---|---|---|
  | `res://scenes/story_test.tscn` | 1735 / 0 | whole game; give it a 30-min timeout |
  | `res://scenes/side_test.tscn` | 1373 / 0 | |
  | `res://scenes/engine_test.tscn` | 0 failed | |
  | `res://scenes/audio_test.tscn` | 0 failed | |

  Smaller focused suites (last green): `coop_test` 64/0, `ux_test` 56/0, `spout_test` 26/0, `photo_test` 26/0, `pikpik_test` 58/0 (the whole Pikpik island played at 4x), `reset_dialog_test` 292/0 (run it ALONE: parallel copies share one save; it exits 139 at shutdown, see BACKLOG). Fast filter: `side_test.tscn -- --steps=isles,trivia` (add `--give=all` to give every item).
- Test waits count physics steps and game time, never process frames or wall-clock time (headless runs uncapped, and a loaded machine runs fewer physics steps per second). Wait on a condition, not a frame count; that one rule fixed most of the flaky tests on 2026-11-30.
- Camera: `scenes/cam_shots.tscn -- --camshot=<dir>` is a hands-off camera tour. Big props that may block the view can opt into fading with `add_to_group("cam_fade")`.
- Screenshots: `-- --shot=<dir> --only=<prefix>`. Read the PNGs: looking is how you catch real problems.
- Perf: `-- --perf [--perfview=a,b]`. Boot timing: `-- --boottime --bootquit`.
- Staged boot (main.gd `_boot_run`, world_islands.gd `_boot_steps`): a normal launch builds only what the title flyover at Gullhaven's dock can see, then the rest of the world one step per frame behind the title. Starting a game calls `main.finish_boot()`. Tests (main under a test scene), Continue, `--shot`, `--perf` and `-- --syncboot` build everything in `_ready` as before. New world content: add it as a step in `_boot_steps` (mark it near only if it's visible from the home dock), and keep far scripts `load()`ed at build time, not `preload()`ed by world_islands.gd.
- If the user is playtesting, launch nothing.

## Briefing agents (what kept quality high)
Each brief is self-contained. Include:
- The dev path, the muted rule, the parse and suite commands, and a private scratchpad subfolder (never delete other folders).
- GDScript gotchas:
  - `:=` can't infer from Variant, so use explicit types.
  - No `static var` inside inner classes. It caused a crash on exit, and engine_test guards against it.
  - Inner classes can't call outer static funcs; use preload consts.
  - Don't name methods `_get` or `_set`.
- Ownership: who else is active and in which files. Keep edits to shared files surgical and re-read them before each edit. Put new systems in new files and wire them in last, so dev always parses.
- Reuse the existing helpers instead of reinventing them:
  - `char_models.gd` PUBLIC KIT: the clean, cute face and outline style
  - `GfxMesh.bake` / `bake_direct`, with auto-LOD
  - `cine.gd` for cutscenes, with hold-to-skip
  - `minigame_ui.gd` for the start card, score widget, results card and retry/leave
  - `activities.gd register()`
  - `Music.register_theme`
  - `Sfx` voice, play and emitter groups
  - `Story`: SIDE_QUESTS, SHARDS, give_shard
  - `Ocean.height_at`
- **Where new islands go (the user's rule, 2026-12-02):** every new standard island goes in the SOUTH grid, a second 5x5 directly below the first (cells (0..4, 5..9); chart A6-E10). Fill it starting at the cell straight south of Gullhaven, (0,5), then the empty cell closest to it: (0,5) Pikpik Island, then (1,5), (0,6), (1,6), (2,5), (0,7)... Don't squeeze new islands into the old grid or move its small islands for them any more; the "takes a cell" rule below is history.
- Custom islands follow the same pattern. Look at beegee/zoo/lullaby/battle in `world_islands.gd`. When an island takes a cell, the small island already there moves next door, keeping its `id` and `secret_id`, with at most 2-3 per cell.
- Economy rules: Gem Shards only in sets of 4 (economy_steps checks this). The currency is rubies, written with `{cur}` or `Game.cur(n)`.
- Ask agents for a final report with test counts, files touched and known issues. Route every failure to the agent who owns that area.
- Give agents an absolute deadline in local time. Agents can stall, and the machine can sleep. When that happens, check the time, re-check that dev parses, and resume the agent with SendMessage.
- Five to eight agents at once is the practical maximum before account usage limits hit.

## The user's taste and rules
- Ask frequent multiple-choice design questions, always with a "Skip / You decide" option. Keep working while you wait.
- Do only what's asked. Offer extras, but don't add them unasked.
- Quirky NPC dialogue is fine. The user writes the "important" text: credits ("Made by Kieran and family!"), the title tagline (blank) and lyrics. Keep placeholders in `WRITING_NEEDED.md`.
- Everything is ORIGINAL. No real people, real song lyrics or recreated franchise characters (BeeGee Island became The Disco Dolphins).
- **Visual clarity is a must**, like early Nintendo games: grandma-friendly, uncluttered, readable from the couch.
  - The overworld is gentle; dungeons keep Classic Zelda difficulty.
  - Guidance stays minimal: hints only when idle or stuck.
  - Tools make things easier but are never required: everything is approachable early.
- Keep frame rates high on the user's iGPU laptop (Intel Arc 140V): MultiMesh, baking, LODs, animate only near the camera, no real lights for effects.

## Things that are easy to get wrong
- Names: the game is **Goober Lagoon**, the talking boat is **Old Rudder** (a carved seal figurehead; he was "Crankshaw"), the overworld crabs and gulls are the **goobers**. Internal ids such as `crankshaw_face` and `talk_crankshaw` kept their old names on purpose.
- Controls at the helm: ✕ hops (triple hop like on foot), ○ raises and lowers the sail, D-pad ↓ fires the harpoon. On foot with Spout equipped: R1 fires, D-pad ↓ switches nozzles; without Spout, R1 is sprint.
- Island name cards show only near an island: register new islands with `Game.add_island_spot(name, centre, radius)`.
- Overworld falls, drowning and hazards do a "Whoops!" back to the last safe step with no damage (`Game.hazard()`, `player.whoops()`); dungeons (`Game.in_dungeon(pos)`) keep classic damage. Enemy difficulty stays as it is: the user likes it.
- Interactables get the shared bobbing icon from `interact_cue.gd` automatically (anything with `npc_name`); use `set_meta("cue", ...)` or `set_meta("no_cue", true)` to adjust.
- Toasts go through one queue in hud.gd (`toast(text, time, prio)`); don't build a second message system.
- Staged boot: see above. Windmere builds in 14 steps (`windmere.build_steps`).
- The sea chart is ONE chart that grows to fit every cell in `Game.island_names` (no North/South sheets any more; `MapView`/`MapPane`/`MapTop` in ui_widgets.gd). Stick pointer with hover names, △ "Find me", edge arrows. Other systems add chart icons via the group `"chart_marker"` + `chart_markers()` (see the comment at the top of MapView); the old `draw_chart(ci, o, cell)` hooks still work.
- Old Rudder can carry two extras at once: the veggie sidecar (veggie_rescue_sidecar.gd, one side) and an adopted cat on deck (cats_adopt.gd, visual only, no colliders).

## State on 2026-12-18: BIOSLOP wrapped up (the user: "lets get this wrapped up for good")
- Shipped build 14, the LAST BIOSLOP build: every suite green on the first run (bs 2743/0, core alone 165/0, stress 1.90 ms, story 1735/0, side 1373/0, reset_dialog 292/0, plus the rest).
  - What it adds over build 13:
    - The M6 drizzle-grotto hatch pocket gives a gentle current out (`bs_m6._hatch_pocket`).
    - Harvester drones: they hover at most 6.5 m up and to the side, give a 0.8 s aim-line warning (1.0 s on easy), fire on a locked line, and only one volley at a time (bs_dune_foe.gd).
  - Wrap-up answers: M7 pods, hat unlocks and brawl round rules all stay as they are.
  - Left for the user: the WRITING_NEEDED.md placeholders and the remaining optional BIOSLOP_QUESTIONS.

## State on 2026-12-17 (overnight)
- Shipped build 13 (commit 62aa3bb, FINAL for now; the user is winding BIOSLOP down: "totally awesome and fun for 4 people on controllers/pc mix"). Build 12 was frozen and tested, but not shipped.
  - Results: bs 2735/0 (after the high-five fix), core alone 165/0, stress 2.16 ms, story 1735/0, side 1373/0, reset_dialog 292/0, plus every other Goober suite.
  - BOTS final sweep: 54/54 CLEAR plus 2 fullruns COMPLETE, 0 softlocks, 0 errors. The one stuck spot is the old M6 grotto water step (x≈306). The A/B check showed the arcade death count is noise; jumps and fun weapons don't cause it.
  - QA8 final lockout pass: L 0. Its S-1 (party-cannon rocket jump chaining in lowgrav) is fixed: once per airtime, `fun_rj_used`. M-2 is fixed: boss/airship parts are never moved by toys.
  - What builds 12-13 add since build 11:
    - FUNWEAPONS: 12 throwaway weapons, from parachute crates, FUN! stands and foe drops (bs_funweapons.gd, bs_fun_item.gd).
    - Jumps: double jump, backflip (hold back) and a timed triple jump at the top (bs_player `_move`, bs_steps_jumps.gd); bots use them.
    - The QA7 clarity pass (ART, plus LEVELS-A V-3 and LEVELS-C V-2/V-7).
    - The lobby HOW TO PLAY card (△ / H).
    - Hats per player slot (save v2 with migration).
    - D1: a worm tease and the burp finale.
    - Desert dares.
    - The high-five cooldown always drains (bs_snack_fx; a stale cooldown failed "high-five fries" in full runs).
  - Known flakes: "cats perf" (median about 2.1 ms vs 2 ms under load) and "veggie rescue … BoatWhistle" (seen once in build 12, with no non-bs change).
  - For later: WRITING_NEEDED.md (all placeholder text) and BIOSLOP_QUESTIONS 57-63 (open, with defaults in use).
- Shipped build 11 (commit 73981f8): all suites green on the exact build.
  - Results: bs 2578/0, core alone 165/0, stress 2.90 ms, side 1373/0 on a re-run alone (the parallel run's cats-perf check read 2.18 ms against its 2 ms limit; a known flake).
  - Adds the QA6 Dune fixes (`scratchpad/qa6/QA_REPORT6.md`):
    - The sand trout bites only through its own limiter (touch_dmg 0).
    - One worm-sign rule, via the shared `bs_worm_sign.gd` that D1 now uses: walking on sand fills the meter, and a hop, rock or ride cancels the warning; ignoring it gets a chomp with no damage.
    - The D1 crawler pin fix (parks at x276, a space-aware shove) and an earlier harvester hint.
    - Old Mouthy: holding ◀ can't stall it, and it has no kamikaze ("NOT TODAY!" chomp).
    - Bigger "△ HOP IN" ride cues.
    - D2: the Baron escapes after Beefo, Beefo shoves heroes out from behind the hull, a "HIT HIM NOW!" sign shows when he's open, and the sweep leaves a 5 m "SAFE!" pocket.
- Shipped build 10 (commit 32de282): every suite green on the first run, on an idle machine.
  - Results: bs 2558/0, core alone 165/0, story 1735/0, side 1373/0, reset_dialog 292/0, plus the rest.
  - Stress: 2.57 ms per frame, so build 9's 2× frame time was machine load.
  - Adds ART round 3, GROTTO's Upperton deco, LEVELS-A's M3 gantry steps, the filled M3 pocket under the pad and the M4 roof guard, plus BOTS' re-board cooldown and climb planner fixes.
- Shipped build 9 (commit 7727d8b): all suites green on the exact build.
  - Results: bs 2558/0, core alone 165/0, reset_dialog 292/0.
  - story 1735/0 and side 1373/0, both on a re-run alone. In the parallel run, story's boat-flip and cats-perf checks and side's cats steps failed or timed out under machine load. side's cats steps flaked once more on the first re-run, with no non-bs file changed since build 8.
  - What build 9 adds:
    - Two Dune-parody chapters, in campaign order M1 → D1 "THE DUNE SEA" (id 8) → M2 → D2 "SPICE CITADEL" (id 9, boss BEEFO) → M3 …; `bs_save.ORDER`, save format v3.
    - The rides Old Mouthy and Flapcopter, the desert foes plus worm sign, and grotto friend #20 Dusty Dewdrop.
    - The big-TV camera (BASE_DIST 23.5, MAX_DIST 35).
    - The Metal Slug-inspired art kit (`bs_art.gd`, `Kit.Art.dress`), plus the dunes and spaceport backdrops.
    - Save and menu lockout fixes: hats and friends saves, the keyboard always counts on menus, and the draft idle timer counts from the last input.
  - In dev, NOT in build 9 (they go into build 10):
    - ART round 3 touch-ups and GROTTO's Upperton deco.
    - LEVELS-A's M3 gantry steps and the filled pocket under the pad, plus the M4 breach roof guard.
    - BOTS' re-board cooldown (M2 sub swapping) and climb planner fix (M3 pad).
  - Re-check stress and frame time on an idle machine: the BOTS sweep saw about 2× median frame time vs build 8, possibly load.
- Shipped build 8 (commit 51aac2f): all suites green on the exact build (bs 2268/0).
  - Build 8 adds the QA round 5 lockout fixes (`scratchpad/qa5/QA_REPORT5.md`):
    - `main.menu_devices()`: any present device can drive any menu.
    - The lobby drops or reclaims a lost pad's slot.
    - Brawl screens and pause accept any device.
    - Draft and dare cards wait for pause and close on quit.
    - Saves use .bak and .tmp fallbacks with type checks.
    - The draft has an idle timeout.
    - The bs_player held-step null check.
    - Bots ride the jet pods.
  - Rule for new screens: read input through `main.menu_devices(captured)`, never a raw captured device list.
- Shipped build 7 (commit 6157a1e). All suites green on the exact build: bs 2206/0, and the Goober suites have the same counts as before.
  - What build 7 adds (QA round 4, fun and pacing; `scratchpad/qa4/QA_REPORT4.md`):
    - The M6 Slop finale is on foot, after a spit-out from the mech.
    - Bathysphere, Station Eye, Moonie and Munch are fairer.
    - Mini-arenas get second batches for 3-4 heroes.
    - The M2 Gulper chase is longer, and the M2 Drop spawns foes in view.
    - The M3 climb and rocket ending have foes.
    - A grotto visit holds the camera for at most 10 s (30 s while chatting).
    - The cloche roof loop is fixed.
    - The GO arrow points up and down.
  - In dev, NOT in build 7: the bs_player `_held_step` null check after `_touch_damage` (a zip hero killed by a touch), and possibly BOTS' latest jet-pod and shaft-escape edits in bs_bot. These go into build 8.
- Shipped build 6 (commit 9599590): all suites green on the exact build (bs 2181/0, core alone 165/0, Goober suites same counts as build 5).
  - What build 6 adds (QA round 3, `scratchpad/qa3/QA_REPORT3.md`):
    - Score pops and every world word avoid tags and the HUD band.
    - Bosses fade for riders.
    - Signs moved under the panels.
    - Clouds stay behind heroes in the rocket outro.
    - The dare chip shrinks beside the boss bar.
    - Menus use bigger text.
    - The Hot Potato holder is marked.
    - The brawl timer fades.
    - The brawl bonk target is 6/8/10 by player count.
    - BOTS fixes: the M7 loop, the 2-hero ride standoff, and hill runaways.
  - Ship copy now uses robocopy `/XF *.uid` (dev has no uids) and writes project.godot without a BOM.
- Shipped build 5 (commit b12b231): all suites green on the exact build.
  - story 1735/0, side 1373/0, coop 64/0, ux 56/0, spout 26/0, photo 26/0, pikpik 58/0, reset_dialog 292/0; engine and audio 0 failed.
  - bs 2172/0; core alone 165/0.
  - What build 5 adds:
    - Brawl balance: bots walk to goals, the hill targets scale, there are hill routes, and potato bots no longer freeze.
    - A robot Slop Camel.
    - Shared world-popup layout (bs_fx.text).
    - QA round 2 clarity fixes for M1–M6.
    - The M6 grotto trapdoor softlock is fixed.
- Ship gotchas:
  - Dev has no `.uid` files. The stage `--import` makes new random ones for changed scripts, so revert `.uid` diffs in KieranGames.
  - PowerShell `Set-Content -Encoding utf8` adds a BOM to project.godot. Restore it from git, or write it without a BOM.
  - Don't commit BIOSLOP.md or BIOSLOP_QUESTIONS.md to KieranGames; they're dev-only.
- "meta: Pocket Goo" failed twice in one agent's loaded full run, but passed alone, after arena, and in the full stage5 run. It's probably flaky under load; watch for it.
- Shipped build 4 to the playtest folder and KieranGames `main` (commit d000205).
  - BIOSLOP: full bs_test 2162/0 on the exact build.
  - Goober suites: all green on build 3. Build 4 changed only 3 bs_ files since then.
- What build 4 adds:
  - Pillow Brawl round 2: modes, arenas and bots.
  - A clarity pass from a fresh-eyes QA report (`scratchpad/qa/QA_REPORT.md`, 37 items, nearly all fixed).
  - A camera framing pass, with the HUD-safe bands set in bs_camera.gd.
  - Script prewarm under the mission card.
  - Ride separation.
- The single SIGSEGV seen in 45+ bot runs was not reproduced in 60 retries. It happened while about 25 Godot processes were running, and no crash handler output was printed.

## State at the end of 2026-12-16
- Shipped to the playtest folder and KieranGames `main` (commit 32fa912). Every suite passed on that exact build:

  | Suite | Result |
  |---|---|
  | story | 1735/0 |
  | side | 1373/0 |
  | engine | 0 failed |
  | audio | 0 failed |
  | coop | 64/0 |
  | ux | 56/0 |
  | spout | 26/0 |
  | photo | 26/0 |
  | pikpik | 58/0 |
  | reset_dialog | 292/0 |
  | BIOSLOP | 2039 pass, plus core 165/0 with `--fixed-fps 60` |
- New: **BIOSLOP**, a 1-4 player co-op run-and-gun on the Goober title. Read `BIOSLOP.md` first: it has the contract, the user's decisions and the Status log.
  - Missions M1-M6, plus M7 as the true finale.
  - Snacks, the Lab, grottos, rides, bosses and bots.
  - The party round: Pillow Brawl, awards, dares, the ghost, hats, and the keyboard as a player.
- Open: `BIOSLOP_QUESTIONS.md` has about 59 questions, each with a default already in the game. Walk the user through them.
- Bots playtest runner: `scenes/bs_playtest.tscn -- --mission=N --bots=1..4 --diff=easy|arcade`. It reports deaths by real cause (`last_hit_kind`/`last_hit_by`). Bots get stuck in grotto rooms and on swing bars sometimes, but that's the bots, not a softlock.
- Agents' test runs can hang. Before a ship run, list the Godot processes and stop only stale ones started by this session.

## State at the end of 2026-12-06
- Shipped and green on the exact build (story 1735/0, side 1373/0, engine, audio, coop 64/0, ux 56/0, spout 26/0, photo 26/0, pikpik 58/0, reset_dialog 292/0).
- New:
  - "Cats of various sizes" (south cell (1,6), `cats_*.gd`): jungle half + desert half (pyramid with a tomb, river, sphinxes), 100 unique named cats from house-cat to 44 m, a size-pitched meow on first sighting, "Cats seen N/100", a Gem Container for all 100, then the Cat Adoption Office (one cat rides Old Rudder at true size; "Send home" from the boat)
  - stranded veggies rescue (`veggie_rescue*.gd`): 10 random groups per adventure, followers, the sidecar, drop-off with Granny Allium (who also marks up to 3 missing groups and gives clues), the homecoming party finale, the Homecoming Totem keepsake, a journal row
  - the growing sea chart (above)
  - Rook screams as the Gloamwing carries him off, fading out (`rook_scream` in sfx_content.gd, `_scream_away` in home_island.gd)
  - fixes: pad lost during a dialog pauses, boat-hop test flakes, Pikpik throw cursor order, Monkeysphere slerp log flood
- Open items are in `BACKLOG.md`.

## State at the end of 2026-11-30
- Shipped and green (all four suites plus the focused ones) to the playtest folder and KieranGames `main`. That day's round added:
  - the rename to Goober Lagoon, a new title logo, and Old Rudder's seal makeover
  - the visual-clarity / gentle-overworld pass: HUD declutter and one-message queue, bigger TV text, idle-only guidance, the newcomer camera, landing flags and stone paths, one interact cue, less clutter, "Whoops!" respawns, and goober variety
  - Windmere rebuilt as a parkour city (rooftops, sky bridges, aqueduct, zip lines, rooftop folk, the Sky Road Dash)
  - the new Spout water pack (4 nozzles, a tank, a gauge) and boat hops (triple hop with a barrel roll)
  - co-op round 3 (helper climbing, glider flock, horse somersault, saved roster), a faster staged boot, the quit-crash fix, and a flaky-test cleanup
- Open items are in `BACKLOG.md`.

## State at the end of 2026-12-03
- Shipped to the playtest folder and KieranGames `main` (all green on the exact build: story 1593/0, side 1231/0, engine, audio, coop 64/0, ux 56/0, spout 26/0, photo 26/0, pikpik 58/0, reset_dialog 289/0, title flow 2/2, driven Reset island runs).
- New since 2026-12-02:
  - the south 5x5 grid (rows 5-9; chart North/South sheets). Filled so far: (0,5) Pikpik Island, (1,5) Monkeysphere Island, (0,6) Fall Dudes
  - Pikpik Island: squad command (3 types, Pods, gates, 12 treasures, Old Lintwick, the Great Jar). Contract between pikpik_mode/squad (core) and pikpik_island/tasks/foes (level) is in the files' headers
  - Monkeysphere Island: everyone rolls in balls, free roam, bananas. `split_views.gd` is the shared 1-8 player split screen (only one open at a time)
  - Fall Dudes: a 10-stage climbing course in puffy suits, nets catch falls, silly weapons. Uses split_views
  - all three island modes share the takeover hooks `player.pik`, `camera_rig.pik`, `pik.hides_hud`, `pik.helper_ball()`
  - pause menu > System > "Reset island" (`island_reset.gd`, `Game.reset_island()`): saves, reloads the world, Wren at the helm just off the nearest island. The pause menu now opens over a dialog (System tab only) so Reset can rescue a stuck dialog. `cine.gd abort()` clears a cutscene on any reload
  - saves record only calm moments (no lock, cutscene, dialog or Cine for 1 s); a save mid-beat writes the last calm snapshot, so a beat replays instead of half-saving. Activities that hold the lock for long save at their own checkpoints (`Game.checkpoint()`, used by house decorating)
  - Old Rudder's third hop is bigger (~4.6 m) and is a full front flip, end over end (boat_jump.gd `flip`), not a barrel roll; riders flip with the hull
  - JohnBOX: the four placeholder games each open a silly toy page (`jb_page.gd` base, `jb_soup/horse/potato/chat.gd`; jokes are placeholders in WRITING_NEEDED.md)
  - JohnBOX: Trivia Murder Party 0 lobby (`tmp0_*.gd`): 1-12 players, 3-letter names, 16-character cast, host Sir Gravesby; Start greets everyone then a "not built yet" gag. The real game reads `tmp0_lobby.players` ([{nick, cast_id}]) from `_begin_greet()`
  - fixes: Oona's opening nudge no longer shows late (`hud.toast(..., keep)` drops stale nudges), leftover button presses no longer act in a freshly opened menu, glider landings on knee-high lips, banner tweens, several flaky tests made condition-based
- Open items are in `BACKLOG.md`.

## State at the end of 2026-12-02
- Shipped and green (story 1183/0, side 822/0, engine, audio, coop 64/0, ux 48/0, spout 26/0, photo 26/0, and a driven title-screen run 3/3) to the playtest folder and KieranGames `main`. That round added:
  - the title screen: "Start new Goober Lagoon adventure" (each new adventure is its own save file), Load Runs (the three most recent runs), and the JohnBOX Games party menu with four placeholder games (`johnbox.gd`)
  - Bubble Bath, a couch co-op minigame (`bubble_bath.gd`)
  - a smoother title flyover (the longest boot step went from ~1 s to ~0.2 s), Old Rudder's lid, the Spout pack on co-op helpers
  - two fixes for awaits that crashed when the world reloaded (`main._boot_tick`, `isle_extras._late_snap`) and two race fixes in the co-op tests
- **In the dev copy only, NOT shipped and NOT tested together** (the session's agents were cut off by a sign-in expiry, some mid-edit):
  - the south 5x5 grid (rows 5-9, chart North/South sheets), finished and tested alone
  - pause menu > System > "Reset island" (`island_reset.gd`, `Game.reset_island()`), finished and tested alone (90/0 in a driven run); also adds `is_inside_tree()` guards in landmarks, activities and world_bombs
  - Monkeysphere Island (1,5) and the shared split screen `split_views.gd`, finished (side 1109/0, story 1470/0 on a dev snapshot)
  - Pikpik Island (0,5): the core (squad, camera, controls) is finished; the level was in its final pass (fix the Nav.clear() first-sample height jam in pikpik_squad.gd, then every gate and treasure with the real squad)
  - Fall Dudes (0,6): part-built, interrupted mid-edit
  - Trivia Murder Party 0 lobby (JohnBOX's first real game, `tmp0_*.gd`): part-built, interrupted
  - Next session: parse check on dev first, then finish or set aside the interrupted pieces, then one combined snapshot with all suites.
