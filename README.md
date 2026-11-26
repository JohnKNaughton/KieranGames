# POLYREME and other games by Kieran

Live at https://johnknaughton.github.io/KieranGames/

All text, links, screenshots and clips live in `content.json`.

To edit with drag and drop: run `python editor.py` in this folder, open
http://127.0.0.1:8765/?edit, then commit and push to publish.

## The Arcade (`games/`)

Quick games made in an afternoon live in `games/`, one folder per game, and
are listed at https://johnknaughton.github.io/KieranGames/games/

Start a new one:

    python new_game.py "Space Goats" --by "Sam, Alex" --tags "action,2-player" --desc "Goats. In space."

That copies `games/_template/` into `games/space-goats/` and adds it to
`games/games.json`. Build the game in `games/space-goats/index.html` (add any
other files it needs to that folder), preview with `python editor.py` at
http://127.0.0.1:8765/games/, then commit and push.

Each entry in `games/games.json` can have:

| field    | what it does                                                     |
|----------|------------------------------------------------------------------|
| `title`  | name on the card                                                 |
| `folder` | folder inside `games/` (the Play link)                           |
| `url`    | use instead of `folder` to link a game hosted somewhere else     |
| `date`   | `YYYY-MM-DD`; newest is shown first                              |
| `by`     | shown as "made with ..."                                         |
| `desc`   | one-line description                                             |
| `tags`   | list of tags; these become the filter chips                      |
| `thumb`  | screenshot path relative to `games/`, e.g. `space-goats/thumb.png` |
| `emoji`  | big character on the card when there's no thumbnail              |
| `hidden` | `true` to keep it off the arcade while it's unfinished           |

`_template/` starts with an underscore so GitHub Pages doesn't publish it.
