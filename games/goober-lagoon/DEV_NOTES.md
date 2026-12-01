# ZAA: how we build it (notes for future sessions)

Zeldo Air Amplifier is a family-and-friends Wind Waker-style sailing adventure. It's built entirely from GDScript, with no asset files: models, music, sound and voices are all generated in code. It's played on a TV with PS5-style controllers, solo or in couch co-op.

## Folders and the pipeline
- `VIBECODINGFRIENDS/ZeldoAirAmplifier_dev`: the only place agents edit. It is not a git repo.
- `VIBECODINGFRIENDS/ZeldoAirAmplifier`: the playtest copy. The Desktop shortcut "ZAA Playtest" runs it. Only the lead copies tested builds into it.
- `KieranGames/games/zeldo-air-amplifier`: the git home, on `main`. Never commit `Play.bat` (it contains a local user path), `.godot/` or `*.import`.
- To ship a build:
  1. Copy dev to a scratch snapshot and rename `config/name` to "... STAGE" so it doesn't touch real saves.
  2. Import, then run the parse check.
  3. Run all four suites in parallel.
  4. If they're green, copy `scripts/` and `scenes/` into the playtest folder, restoring the name "Zeldo Air Amplifier".
  5. Do a muted boot check.
  6. Copy into KieranGames, commit and push.
- Always snapshot. Agents keep editing dev, so a live folder is never a stable test target.

## Running Godot (the user's rule: ALWAYS MUTED)
- Godot: the Godot 4.6.2 console exe from your local install (the "ZAA Playtest" shortcut points at it; see Play.bat).
- Every launch uses `--audio-driver Dummy`. Add `--headless` unless you need pixels (screenshots).
- Parse check: `--headless --audio-driver Dummy --path <proj> --quit` (exit 0, no "SCRIPT ERROR").
- Suites, each printing `==== X TEST DONE ====`:

  | Suite | Last green count | Notes |
  |---|---|---|
  | `res://scenes/story_test.tscn` | 1046 / 0 | whole game; give it a 30-min timeout |
  | `res://scenes/side_test.tscn` | 685 / 0 | |
  | `res://scenes/engine_test.tscn` | 0 failed | |
  | `res://scenes/audio_test.tscn` | 0 failed | |

  Smaller focused suites: `coop_test`, `ux_test`, `photo_test`.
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
  - Tools make things easier, never possible: everything is approachable early.
- Keep frame rates high on the user's iGPU laptop (Intel Arc 140V): MultiMesh, baking, LODs, animate only near the camera, no real lights for effects.

## State at the end of 2026-11-28
- Shipped and green: the build described in `KieranGames` commit history. It includes:
  - the Windmere spiral city with its cathedral
  - the Moonwell Orrery dungeon
  - couch co-op for up to 8 players
  - photo mode and house decorating
  - the Northern War Front
  - Dolphin Disco Isle with its Disco Pearls
  - horse stunts
  - island extras and the UX pass
- **Unfinished: the visual clarity / gentle overworld pass.** It was interrupted by the account's weekly usage limit. Its partial edits exist ONLY in the dev copy and were NOT shipped.
  - Next session: run the parse check and all suites on dev first, then either finish that pass (see BACKLOG.md) or revert the unfinished parts.
- Open ideas are in `BACKLOG.md`.
