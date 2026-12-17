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
