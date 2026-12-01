# ZAA backlog (sections marked BUILT are done and kept for reference)

## NEXT UP: visual clarity and gentle overworld pass (interrupted 2026-11-28, partial edits in dev only, NOT shipped)
- The user's direction: "like early Nintendo games: grandma could pick up the controller and run around aimlessly and have a good time." The overworld is forgiving, navigable and uncluttered; quests stay meaningful.
- Decisions:
  - Gentle overworld; Keeps, the Citadel and the Orrery keep Classic difficulty. No difficulty toggle.
  - Minimal guidance: hints only when idle or stuck.
- Scope:
  - HUD decluttering, and one message at a time
  - the objective arrow appears only after ~20 s idle
  - fewer and gentler overworld enemies, capped at half a heart of damage
  - no fall, drowning or hazard damage, and a "Whoops!" respawn
  - thin out visual noise per island; make interactables, docks and paths read clearly
  - a camera a newcomer never has to steer
  - TV-sized, high-contrast text
- Known camera blockers: the banana-race START pole by Monkeyshine's dock, and the volcano smoke puffs while gliding.
- Also noted: boot time rose to ~14-17 s (the north front, Orrery and Windmere builds). Build those after the first frame.

## Couch co-op drop-in multiplayer: BUILT 2026-11-28 (coop*.gd). Still to do: helper climbing and wall kicks, glider and horse for helpers, co-op save persistence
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
