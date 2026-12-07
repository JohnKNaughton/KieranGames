# Goober Lagoon backlog (sections marked BUILT are done and kept for reference)

## Open items (as of 2026-12-06)
- Trivia Murder Party 0: the actual game is still to design (the lobby is built). Host lines are placeholders in WRITING_NEEDED.md.
- Crash at shutdown (exit 139, after Godot's "ObjectDB instances leaked" line, no backtrace). Investigated 2026-12-06; it is broader than Embermaw or Reset island: quitting the app while ANY Keep's entry cutscene dialog is up crashes (Thornwood, Galecrag and Embermaw alike), and so does quitting later after Reset island orphaned one. Saves are written before it, so nothing is lost. It comes at the very end of shutdown, so players probably see nothing (not checked on a windowed run). Bisected on a snapshot (a 1-minute repro, `zz_crash_repro`, was kept out of dev):
  - Needs all three together: a coroutine in a world script suspended on `Game.say` (it leaks 1-2 `GDScriptFunctionState`s with refcount 1 at exit), a live `Cine.establish` / `Cine.dolly` cutscene, and Wren inside the Keep. Any two of them exit cleanly. Plain NPC dialogs, Cine without a pending dialog, and the same dialog outside a Keep exit 0. A minimal standalone project with nested awaits on a never-emitted signal doesn't crash.
  - `Cine.abort()` just before quitting does NOT prevent it.
  - It looks like a Godot 4.6.2 teardown-order bug with leaked function states. The only script-side "fix" would be to resume the dialog before quitting, which would run the rest of a cutscene (or, after a reset, the OLD world's cutscene in the new world). That's worse than the crash, so it was left alone. reset_dialog_test still exits 139 after printing its DONE line (read the DONE line, not the exit code).
- Pikpik/Monkeysphere/Fall Dudes: never played with real gamepads or on the Intel Arc iGPU; Monkeysphere's pillar fade is a dither (looks grainy 3-5 m out); Fall Dudes' clumsy residents can be slow on Bonk Alley.
- Real-controller testing of couch co-op: P1's pad being picked from the dialog answer, pad ids changing between sessions, 8 players on the iGPU. Everything so far was simulated.
- Title flyover: the longest boot step is now ~0.2 s (was ~1 s), at the cost of 1-2 s longer building and more small hitches; measured on an RTX 4060, not yet on the Intel Arc iGPU. Script compile is the biggest boot cost.
- JohnBOX noises, the TMP0 host voice and every new island's sounds were never heard by a person (all test runs are muted).
- Windmere: the narrow house-back to outer-wall gaps were probed on 2026-12-03 (smallest 0.40 m): neither Wren nor the camera fits, nothing traps. A slightly wider ledge-grab reach would make eave edges kinder (a suggestion, not requested).
- Sea mines and naval hits keep normal damage (the user's choice, 2026-12-02).

## Visual clarity and gentle overworld pass (BUILT 2026-11-30)
- The user's direction: "like early Nintendo games: grandma could pick up the controller and run around aimlessly and have a good time." Enemy difficulty stays as it is (the user likes it); goobers got variety instead.

## Couch co-op drop-in multiplayer: BUILT 2026-11-28, round 3 on 2026-11-30 (helper climbing and wall kicks, glider flock, horse somersault, saved roster)
- Extra controllers of the same type join as players 2+. Player 1's camera, screen and everything else stay EXACTLY as in single player.
- On joining, a player picks from a cute roster of original characters (not Rook).
- Helpers can run, jump, use the moves, hop on the boat, fight enemies, and collect items into the shared pool. Only upsides, except that damage they take comes out of the shared health pool.
- Non-P1 characters get +20% speed when moving toward or alongside P1, so they can catch up easily.
- Going offscreen rubber-bands them back toward P1 with a cartoon ragdoll toss.
- User's answers (2026-11-28):
  - Up to 8 players total ("4 would be great, 8 would be awesome"). Design for 8 and watch perf.
  - Joining and leaving: from the pause menu (a Co-op tab where P1 adds and removes players and assigns pads).
  - Items: helpers use whatever P1 has EQUIPPED, with UNLIMITED ammo for helpers.
  - Roster: a mix of original characters, including a monkey and a veggie from Veggie Island. Not Rook.
  - Markers: a coloured ground ring plus a small floating "P2"/"P3" tag.
  - Boat: when P1 sails, helpers auto-hop aboard and ride on the deck (and can shoot from it).
  - Collisions: full collision between players.

## Fort Turtlebury: destruction and truce cycle (BUILT 2026-11-28)
- Much more destruction: wall sections and towers crumble into rubble, galleons lose masts and sails, list and sink, trebuchets and siege towers topple, and the town takes cartoon damage (smoke and fires).
- A repeating cycle: BATTLE (everything gets wrecked), then a TRUCE (white flags, a ceasefire horn, and both sides visibly rebuild walls, towers, ships and machines with scaffolding and work crews, maybe even trading tea), then the horn sounds, battle resumes, and it all gets destroyed again. Loop forever.
- Keep it cute and goofy. Destruction must stay cheap: pre-baked damaged variants plus pooled debris.
- The sail-through lane stays safe in every phase.

## Lullaby Island, right middle, cell (4,2) (BUILT 2026-11-28)
- A new custom island at cell (4,2), currently Scarecrow Isle (Crowley). Move Scarecrow Isle into another cell as a tiny neighbour, per the standing rule.
- Cozy and sleepy: fluffy sheep, low drifting clouds you can maybe bounce on, a lazy river you can float along, and other fluffy ambient animals.
- Adorable weather (gentle sun-showers with rainbows, dandelion fluff, soft snowflakes at night) and its own gentle lullaby music (original).
- Note: Hummock the humpback's loop circles Scarecrow Isle, so re-check its route clearance after the island changes.

## Veggie trivia contest, Veggie Survival Island (BUILT)
- A trivia contest between two vegetable tribes, held at a spot on the island that Wren can visit and watch or join.

## AWESOME BATTLE ISLAND, upper middle zone (BUILT as Fort Turtlebury)
- New custom island in the upper-middle grid zone, cell (2,0), currently Frostbite Islet (which holds Gerald's secret nook). Follow the standing rule: move Frostbite Islet into another cell as a tiny neighbour (at most 2-3 per cell) and keep its id and secret.
- Huge battle spectacles that Wren sails *through*: large naval engagements and land engagements between big cartoon armies and navies (original, in-universe factions).
- The centrepiece is a siege:
  - Attackers besiege a massive coastal fortress with naval cannons and trebuchets, firing beautiful glowing flare-like projectiles that light up the night sky.
  - Defenders use varied tactics to hold a fortified harbour and town.
- Cute, clean Wind Waker style (goofy, not grim). Keep it cheap: MultiMesh crowds, projectiles as pooled particles, emissive glow instead of real lights.
