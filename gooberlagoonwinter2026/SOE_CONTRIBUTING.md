# Updating Shard of Eternity (`TesslerGame` Branch)

Welcome! The **`TesslerGame`** branch lets you update **Shard of Eternity by Lee Tessler** directly inside **Goober Lagoon (and more!)** without conflicting with the other games in the suite.

## 1. Quick Start

```bash
git clone https://github.com/JohnKNaughton/KieranGames.git
cd KieranGames
git checkout TesslerGame
```

Before starting a new update, pull any latest changes from `main`:

```bash
git fetch origin
git merge origin/main
```

## 2. Files You Control

To keep merges into `main` completely conflict-free, keep all edits on `TesslerGame` inside Shard of Eternity's files (enforced automatically by `.github/workflows/tessler-branch-guard.yml`):

- `gooberlagoonwinter2026/scenes/shard_of_eternity.tscn` (main scene)
- `gooberlagoonwinter2026/scenes/soe_*.tscn` (test & shot scenes)
- `gooberlagoonwinter2026/scripts/soe_*.gd` (all Shard of Eternity GDScript code)
- `gooberlagoonwinter2026/assets/soe/**` (3D `.glb` models, textures, and `game_meta.json`)
- `gooberlagoonwinter2026/assets/soe_voices/**` (spoken `.mp3` dialogue & combat clips)
- `gooberlagoonwinter2026/assets/launcher_previews/shard_1.webp` & `shard_2.webp` (the 2 animated 10-frame 296x166 preview strips on the launcher info card)

> **Please do not edit** shared Goober Lagoon, JohnBox, or BIOSLOP files (such as `hud.gd`, `main.gd`, or `project.godot`) on `TesslerGame`—if you ever need a shared launcher change, just ask Kieran!

## 3. Updating Your Launcher Info Card ("Last updated" & Version)

You can update your game's launcher card **without touching `hud.gd`** by editing:

`gooberlagoonwinter2026/assets/soe/game_meta.json`

```json
{
  "version": "v1.1",
  "updated": "Jan 5, 2027",
  "desc": "Your updated description here."
}
```

The top-level launcher automatically reads `assets/soe/game_meta.json` and displays **`Last updated: <updated> • <version>`** on your card.

## 4. Running & Testing Locally (Godot 4.6)

- **Launch the full multi-game suite**:
  ```bash
  godot --path gooberlagoonwinter2026
  ```
- **Launch Shard of Eternity directly**:
  ```bash
  godot --path gooberlagoonwinter2026 res://scenes/shard_of_eternity.tscn
  ```
- **Run the Shard of Eternity automated roundtrip test suite**:
  ```bash
  godot --headless --audio-driver Dummy --path gooberlagoonwinter2026 res://scenes/soe_roundtrip_test.tscn
  ```

## 5. Publishing Your Update

```bash
git add gooberlagoonwinter2026/
git commit -m "Shard of Eternity: <summary of your update>"
git push origin TesslerGame
```

Then open a Pull Request from **`TesslerGame` -> `main`** on GitHub! Once the automatic scope check passes, Kieran can merge it straight into the main game.
