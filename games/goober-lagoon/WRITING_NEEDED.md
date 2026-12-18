# Writing needed

Placeholders the user will replace. Format: file:line | context | placeholder

- scripts/beegee_song.gd:20 | Dolphin Disco Isle karaoke subtitles: lyrics for The Disco Dolphins' original song "Shimmy on the Seafoam" (stage marquee), shown on screen while the band plays the disco theme. Rows are [start bar, "line"] (32-bar loop at 106 bpm, 4 beats/bar; a line shows until the next row's bar). Write your own words; do not paste real song lyrics | `~ ~ ~` (all 8 rows; the user chose to keep these for now)
- scripts/zoo_island.gd:30 (ISLAND_NAME) + scripts/world_islands.gd SMALL entry "Puddlewick Zoo" (cell 1,1) | Marine zoo & aquarium island name, also on the gate sign, aquarium/Tilly lines, Old Rudder's (1,1) line and the "zoo" side quest row in story.gd. Search the project for "Puddlewick" to rename everywhere | `Puddlewick Zoo` (placeholder)

Trivia Murder Party 0 (JohnBOX's first real game, added 2026-12-02; all placeholders, rewrite freely):
- scripts/tmp0_host.gd:14 (NAME) | The host's name: an over-the-top talking tombstone in a top hat, monocle and curly moustache (shown on his speech bubble) | `Sir Gravesby`
- scripts/tmp0_host.gd:21-37 (LINES) | Everything the host says, by moment. Tags: {nick} = 3-letter nickname, {who} = character name, {n} = player count. A list = one picked at random | `hello` lobby opens empty; `back` lobby reopened / after Start; `empty` last player removed; `join` a player is added; `rename` / `recast` name or character changed; `remove` a player removed; `full` the 12th player joins (the max-12 joke); `need_one` Start with nobody; `leave_ask` Back asks first
- scripts/tmp0_host.gd:33-36 | The Start beat, in order: `greet_intro` opening line; `greet_player` one per player (by nickname + character); `greet_gag` the "game isn't built yet" gag, shown in order (line 1 proud, line 2 shocked, the rest sheepish; a sad slide whistle plays on the first sheepish line); `greet_outro` before returning to the lobby | see the file
- scripts/tmp0_host.gd:140 | The pun engraved on the host's tombstone | `R.S.V.P.`

JohnBOX placeholder games' toy pages (added 2026-12-03; every joke is a placeholder, rewrite freely; on-screen labels like "Taste it" or "Judge it!" are UI, not jokes). Each game's jokes sit in one block between "WRITING NEEDED" and a dashed line at the top of its file:
- Is It Soup?: scripts/jb_soup.gd:9-26 | FOODS: each pantry food's label, verdict (SOUP / NOT SOUP / ???) and Judge Ladle's ruling; LINES: hello (page opens), appeal (verdict flipped), appeal_empty / appeal_jelly (nothing to flip), taste / taste_empty | see the file
- Draw a Horse: scripts/jb_horse.gd:11-26 | RATINGS: [what Judge Hoofington says, his score card]; LINES: hello, empty + empty_card (judging a blank canvas), start (pen picked up), times_up (the nine-second timer), clear, ink ({ink} = colour name) | see the file
- The Potato Knows: scripts/jb_potato.gd:11-25 | QUESTIONS: the question, then [LIAR! or TRUTH, reaction] for Yes and for No; LINES: plead ("I plead the fries"), poke / poke_full (another eye opens), butter, next | see the file
- Grandma's Group Chat: scripts/jb_chat.gd:10-20 | REPLIES: the reply button, what autocorrect turns it into, Grandma's answer; LINES: start (her first two messages), thumbs_after (after the 47 thumbs), call (what she says when you call) | see the file

Veggie rescue quest (added 2026-12-06; all placeholders, rewrite freely):
- scripts/house_decor.gd:95 (vr_totem) + scripts/veggie_rescue.gd:493 | The keepsake you get after the homecoming party: its name (Decorate catalogue + the "You got..." line) and catalogue description | `Homecoming Totem` / `Carved by thirty grateful veggies. The carrots did the eyes.`
- scripts/veggie_rescue_party.gd:648 | Title of the original party tune played during the homecoming party | `Sprouts Come Home`
- scripts/veggie_rescue_party.gd:251-278 | The homecoming party cutscene: Granny Allium's big thank-you, Chief Tuberius, Splash, Old Rudder's grumble, Wren's last line | see the file
- scripts/veggie_rescue_data.gd:45-99 | Stranded veggies' lines (beach camps / sea buoys), "Lead them home" replies, the funny per-island chart clues (ISLE_JOKES / SEA_JOKES) and Granny Allium's intro | see the file
- scripts/veggie_rescue_party.gd (WELCOME HOME! sign) | The banner on the Homecoming Post where veggies are dropped off | `WELCOME HOME!`

Resolved 2026-11-27:
- Title tagline: left blank.
- Credits: "Made by Kieran and family!" (title-screen credits and the end-game signpost); the [CREDITS BODY] and [CREDITS SIGN-OFF] placeholders were removed.
- Asparagus islet: keep "Spearington Isle".

BIOSLOP (the co-op run-and-gun, added 2026-12-16; placeholders, rewrite freely):
- scripts/bs_title.gd (TAGLINE) | The line under the big BIOSLOP logo on its title screen (blank = no tagline, like Goober's) | `` (blank)
- scripts/bs_cards.gd (ENDING_TITLE, ENDING_TEXT) | The final ending card after Mission 6 (The Slop Core), before high-score entry | `THE SLOP IS STOPPED!` / `[ENDING TEXT GOES HERE]`
- scripts/bs_cards.gd (game over line) | The small line under GAME OVER | `The slop wins... this time.`
- scripts/bs_awards.gd (CATALOG, FALLBACKS, podium header) | The end-of-run trophy names and one-line blurbs (24 trophies + 4 "nobody left out" ones), and the header `TROPHY TIME!` / `PILLOW BRAWL TROPHIES!`. The names are quirky placeholders, so rename freely | e.g. `Professional Napper` / `Most naps taken mid-battle.`

- BIOSLOP / RIDES (2026-12-17): the Slop Camel is a real robot camel now, so its ride blurb in `scripts/bs_vehicles.gd` changed from "A robot ostrich. Nobody knows why it's called a camel." to a placeholder: "A robot camel. Two humps, one seat, zero manners." Rewrite it if you like. M5's radio line now says "Spare robot camel for whoever is left over."

- BIOSLOP / lobby difficulty hint (2026-12-17): the line in the EASY/ARCADE box tells the lead player how to switch difficulty. Placeholder now: "P1: ▼ to change" (or "P1: ▲▼ to change" when hats are off). It used to say "P1: ▼ on the hero row", which QA found cryptic. Reword it in your voice if you like; keep it short (it sits in the box's top-left corner).
- **RIDES (2026-12-17), Dune rides (placeholders, rename freely):**
  - Ride names: "Old Mouthy" (sandworm) and "Flapcopter" (dragonfly ornithopter). They're in `bs_vehicles.gd` KINDS "name".
  - Blurbs (KINDS "blurb"):
    - Old Mouthy: "A sandworm the size of a bus. Mostly mouth. Very friendly."
    - Flapcopter: "A dragonfly you sit in. Flaps a lot, complains never."
  - Pop-up barks:
    - Old Mouthy: "CHOMP!", "SURPRISE CHOMP!", "OLD MOUTHY!" (thumper summon), "ALL ABOARD THE WORM!", "BURP!" (victory). These are in `bs_veh_old_mouthy.gd`.
    - Flapcopter: "BZZZT!".

- **LEVELS-C (2026-12-17), Dune chapter D2 "SPICE CITADEL" (mission id 9; placeholders, rename freely):**
  - Mission card title and subtitle: `SPICE CITADEL` / `the Baron's refinery`. These are in `scripts/bs_m9.gd` (title, subtitle).
  - Boss name: `BEEFO`, the Baron's beefy nephew, who drives a giant spice harvester. His lines are in `scripts/bs_boss_beefo.gd` (`say(...)`):
    - phase lines: "Uncle says I'm not allowed to lose...", "BEEFO... IS... ANGRY!"
    - drone call: "GET 'EM, DRONEYS!"
    - dizzy lines: "Ow. My scoop." and others.
    - defeat line: "UNCLE BARON! WAIT FOR MEEEE!"
  - Signs (Label3D/neon in `bs_m9.gd`):
    - `SPICE CITADEL` (the gate arch)
    - `DUNE BUDDIES ONLY (and friends)` (the cave hideout)
    - `THE SANDY SPOON CANTINA` (the spaceport cantina with a four-alien horn band)
    - `FEAR IS THE SNACK-KILLER` (a mist-room neon)
    - `NO SANDWORMS PAST THIS POINT`
    - `HANGAR 9: BEEFO'S`
    - the slow-shot hint signs near the start
  - Speaker names: `DUNE BUDDY`, `CANTINA ALIEN`, `SPICE CULTIST`, `SPACEPORT P.A.`, `SLOP BARON`, `MISSION CONTROL`.
  - Barks: every `say` line in `bs_m9.gd`, e.g. the Dune Buddy's shield-belt tip, the cantina "These aren't the goons you're looking for..." and the Baron's suspensor exit "Ta-ta, heroes!...".
- **DUNEFOES (2026-12-17), desert foes and the worm-sign drop-in (`scripts/bs_dune_foe.gd`, `scripts/bs_worm_sign.gd`; placeholders, rename freely):**
  - Foe names (wave ids stay the same): `shield goon`, `shield trooper`, `sand trout`, `spice cultist`, `harvester drone`, `thopter goon`, plus each KINDS `blurb` line.
  - Shield popups (`TIP`, `HINT`, `_fizzle`): `THE SLOW SHOT GETS THROUGH!`, `BONK IT! BOMB IT!`, `FIZZLE!`.
  - Cultist chants (`CHANTS`): `Spiiice!`, `Snack sea!`, `Blue eyes!`, `The spice must snack!`, `Boing!`, `Worm worm worm!`, `Spice nice!`.
  - Worm sign popups (`warn`, `chomp`, `_cancel`): `WORM SIGN! HOP!`, `CHOMP!`, `PHEW!` (hopped out of it), `SAFE!` (reached a rock).
- **LEVELS-A (2026-12-17), Dune chapter D1 "THE DUNE SEA" (mission id 8, `scripts/bs_m8.gd`; placeholders, rename freely):**
  - Mission title and subtitle (`_init`): `THE DUNE SEA` / `walk without rhythm`.
  - The friendly giant sand worm: `Old Mouthy` (in barks, the THUMPER sign and the finale; the ride itself is named in `bs_vehicles.gd`, see RIDES above).
  - The crashed ship's name on the wreck (`_crash_site`): `S.S. MIRACLE SLOP (PARKED)`.
  - Signs (`_signs`, `_geyser`, `_make_thumper`): `WALK WITHOUT RHYTHM`, `ROCKS = SAFE / SAND = WORM`, `HOP TO BREAK YOUR RHYTHM`, `SPICE HARVESTING ZONE`, `THE DUNE SEA (no swimming)`, `SPICE BLOW (hop on, hold on)`, `THUMPER (touch me)`.
  - Foe and boss-bar names: the harvester crawler's side, `BARON SPICE CO.`, and the finale bar, `THE BARON'S SPICE CONVOY`.
  - Pop-ups: `THUMP!`, `OM NOM xN!`, `HARVESTER DOWN!`, plus the finale's `BUUUURP!` (when Old Mouthy burps the hats off) and `pop!` (each hat landing back on). (The worm-sign pop-ups, such as "WORM SIGN! HOP!", now come from DUNEFOES' shared `bs_worm_sign.gd`; see DUNEFOES.)
  - Speaker names: `HQ`, `DUNE BUDDY`, `BARON`.
  - The background worm-tease bark (first sand field): "...did the horizon just WAVE at us? That was Old Mouthy. He's shy. Mostly."
  - Barks: every `_say` / `main.say` line in `bs_m8.gd`, e.g. "The sand is LISTENING. Walk without rhythm!", "Do not eat the spice. Do not SNIFF the spice." and "Hold on to something! (He doesn't have handles.)".
- **RIDES (2026-12-17, QA6):** Old Mouthy's pop-up "NOT TODAY!" appears when someone tries the ride kamikaze (hold ○+✕) during the D1 finale. He refuses and chomps instead. It's in `scripts/bs_veh_old_mouthy.gd`; placeholder.
- **LEVELS-C (2026-12-17, QA6): Beefo fight signs** (placeholders in `scripts/bs_boss_beefo.gd`, `_sign(...)` calls in `_build`):
  - `HIT HIM NOW!` with a ▼ arrow: bobs over Beefo's open hatch while he's dizzy (his weak moment).
  - `SAFE!`: floats over the pocket by the left wall that his scoop sweep can't reach.
  - Keep both very short: they have to read on a TV from the sofa.
- **FUNWEAPONS (2026-12-17), throwaway fun weapons** (all placeholders, rename freely). The names, short names (the counter over the hero), HUD badges and pickup callouts are in the `WEAPONS` table at the top of `scripts/bs_funweapons.gd` (`name`, `short`, `badge`, `call`):
  - `POOL NOODLE` / NOODLE / NDL / "BOINGY BOINGY!"
  - `BOOMER-CHICKEN` / CHICKEN / BKK / "BAWK-A-RANG!"
  - `MEGA BOUNCY BALL` / BOUNCY / BNC / "BOING BOING BOING!"
  - `PLUNGER YANKER` / PLUNGER / YNK / "COME HERE, YOU!"
  - `BUBBLE TRAPPER` / BUBBLES / BUB / "BLUB BLUB!"
  - `WHOOPEE MINES` / WHOOPEE / PFT / "PRANK TIME!"
  - `SQUEAKY HAMMER` / HAMMER / SQK / "SQUEAK SQUEAK!"
  - `PARTY CANNON` / PARTY / PTY / "IT'S A PARTY!"
  - `DUCKY TURRET` / DUCKY / DUK / "QUACK SQUAD!"
  - rare: `DISCO DOOM BALL` / DISCO / DSC / "BOOGIE TIME!"
  - rare: `SLOPNADO` / SLOPNADO / NDO / "WHOOOOOSH!"
  - rare: `RAINBOW MEGA-BEAM` / MEGA-BEAM / MEGA / "ALL THE COLOURS!"
  - Pop-ups in `bs_funweapons.gd`: `BACK TO <GUN>!`, `TOSSED IT!`, `TIME'S UP!`, `BOING!`, `RETURN TO SENDER!` (a batted-back shot), `YOINK!`, `BLUB!`, `POP!`, `PFFFRRT!`, `SQUEAK!`, `PARTY!`, `QUACK!`, `BOOGIE!`. The stand's sign is `FUN!` (`_build_stand`), and a rare crate's label adds `★ RARE ★` (`scripts/bs_fun_item.gd`).

## Jumps (lead, 2026-12-17)
- scripts/bs_player.gd `_move` | the triple jump pop-up | "WAHOO!"

## How to play card (CORE, 2026-12-17): scripts/bs_lobby.gd `HELP_ROWS` / `_draw_help` / `_draw`
- The lobby hint under the cards: "△ / H: HOW TO PLAY"
- The card title: "HOW TO PLAY"; the column heads: "CONTROLLER" and "KEYBOARD"
- Rows (what | controller | keyboard):
  - "MOVE + AIM" | "stick / d-pad" | "WASD / arrows"
  - "AIM IN PLACE" | "hold L1" | "hold Shift"
  - "FIRE" | "□  (or R1 / R2)" | "J"
  - "JUMP" | "✕" | "K / Space"
  - "DOUBLE JUMP" | "✕ in the air" | "K in the air"
  - "BACKFLIP" | "hold back + ✕ in the air" | "hold back + K in the air"
  - "TRIPLE JUMP" | "✕ again right at the top" | "K again right at the top"
  - "GOO GRENADE" | "○" | "L"
  - "HOP IN / OUT OF RIDES" | "△" | "I"
  - "FUN WEAPONS" | "grab a crate, □ to use" | "grab a crate, J to use"
  - "TOSS A FUN WEAPON" | "double-tap △" | "double-tap I"
- The close line: "△ / H or ○ / Esc: close   (you can still join and ready up)"
- **LEVELS-C (2026-12-17, QA7):** the D2 slow-shot sign (`scripts/bs_m9.gd`, `_part_a`) is now 2 short lines, "THE SLOW SHOT / GETS THROUGH!", with a smaller 2-line note under it: "goo bombs · heavy · rockets / flame · bonks · ride rams". Placeholder; keep it about this short so it fits the screen.

## Desert dares (CORE, 2026-12-17, user Q62 C): scripts/bs_dares.gd `MISSION[8]` / `MISSION[9]`
- D1 (mission 8) "WALK WITHOUT RHYTHM": "Not one WORM SIGN all chapter. Hop, hop, rock, hop!"
- D1 (mission 8) "WORM FOOD": "Get chomped by the worm sign 3 times. It doesn't hurt. Much."
- D2 (mission 9) "SLOW AND STEADY": "Pop 5 shield goons. Remember: the slow shot gets through!"
- Fail reasons on the dare chip: "WORM SIGN!", "chomped 1 of 3", "2 of 5 shields"
