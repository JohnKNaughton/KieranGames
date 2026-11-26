"""Start a new arcade game.

    python new_game.py "Space Goats" --by "Sam, Alex" --tags "action,2-player"

Copies games/_template/ to games/space-goats/ and adds an entry to
games/games.json, so it shows up at games/ straight away. Then edit
games/space-goats/index.html, commit and push.

Options:
  --by     who made it with you (shown as "made with ...")
  --desc   one-line description for the arcade card
  --tags   comma-separated tags (used for the filter chips)
  --emoji  big character shown on the card when there's no thumbnail
"""

import argparse
import datetime
import json
import re
import shutil
import sys
from pathlib import Path

GAMES = Path(__file__).resolve().parent / "games"
TEMPLATE = GAMES / "_template"
LIST = GAMES / "games.json"


def slugify(name):
    name = re.sub(r"['’]", "", name.lower())  # "Sam's" -> "sams", not "sam-s"
    return re.sub(r"[^a-z0-9]+", "-", name).strip("-")[:50] or "game"


def main():
    p = argparse.ArgumentParser(description="Start a new arcade game.")
    p.add_argument("title")
    p.add_argument("--by", default="")
    p.add_argument("--desc", default="")
    p.add_argument("--tags", default="")
    p.add_argument("--emoji", default="")
    a = p.parse_args()

    folder = slugify(a.title)
    dest = GAMES / folder
    if dest.exists():
        sys.exit(f"games/{folder}/ already exists. Pick another name.")

    shutil.copytree(TEMPLATE, dest)
    page = dest / "index.html"
    title_html = a.title.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    page.write_text(page.read_text(encoding="utf-8").replace("__TITLE__", title_html), encoding="utf-8")

    games = json.loads(LIST.read_text(encoding="utf-8")) if LIST.exists() else []
    entry = {
        "title": a.title,
        "folder": folder,
        "date": datetime.date.today().isoformat(),
        "by": a.by,
        "desc": a.desc,
        "tags": [t.strip() for t in a.tags.split(",") if t.strip()],
        "thumb": "",
        "emoji": a.emoji,
    }
    games.insert(0, entry)
    LIST.write_text(json.dumps(games, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Created games/{folder}/index.html and added it to games/games.json.")
    print(f"Preview: python editor.py, then open http://127.0.0.1:8765/games/{folder}/")


if __name__ == "__main__":
    main()
