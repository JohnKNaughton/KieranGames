# Writing needed

Placeholders the user will replace. Format: file:line | context | placeholder

- scripts/beegee_song.gd:20 | Dolphin Disco Isle karaoke subtitles: lyrics for The Disco Dolphins' original song "Shimmy on the Seafoam" (stage marquee), shown on screen while the band plays the disco theme. Rows are [start bar, "line"] (32-bar loop at 106 bpm, 4 beats/bar; a line shows until the next row's bar). Write your own words; do not paste real song lyrics | `~ ~ ~` (all 8 rows; the user chose to keep these for now)
- scripts/zoo_island.gd:30 (ISLAND_NAME) + scripts/world_islands.gd SMALL entry "Puddlewick Zoo" (cell 1,1) | Marine zoo & aquarium island name, also on the gate sign, aquarium/Tilly lines, Old Rudder's (1,1) line and the "zoo" side quest row in story.gd. Search the project for "Puddlewick" to rename everywhere | `Puddlewick Zoo` (placeholder)

Resolved 2026-11-27:
- Title tagline: left blank.
- Credits: "Made by Kieran and family!" (title-screen credits and the end-game signpost); the [CREDITS BODY] and [CREDITS SIGN-OFF] placeholders were removed.
- Asparagus islet: keep "Spearington Isle".
