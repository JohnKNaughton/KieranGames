# Goober Lagoon

A toon-shaded sailing adventure in the spirit of Wind Waker, made by Kieran and family.
Wren sails Old Rudder, a grumpy talking boat with a carved seal figurehead, across a sea of islands to rescue her brother Rook. A second, southern sea holds party islands: Pikpik Island, Monkeysphere Island and Fall Dudes.
The title screen also includes JohnBOX Games, BIOSLOP, and Shard of Eternity (a 5-realm dark-fantasy 3D action-adventure with puzzles, side-quest dungeons, voiced characters, and handcrafted Blender `.glb` assets in `assets/soe/`).

Goober Lagoon itself is built from code (`scripts/`); Shard of Eternity loads its runtime `.glb` meshes from `assets/soe/` and its bundled character/boss voices from `assets/soe_voices/`.

## Run it
1. Install [Godot 4.6](https://godotengine.org/download).
2. Open `project.godot` in Godot, or run: `godot --path gooberlagoonwinter2026`

Keyboard/mouse and PS5/Xbox controllers are supported, including couch co-op for up to 8 players.

## Tests
- `godot --path . res://scenes/story_test.tscn` plays the whole story start to finish.
- `res://scenes/side_test.tscn`, `res://scenes/engine_test.tscn` and `res://scenes/audio_test.tscn` cover side content, movement and audio. Run them with `--headless --audio-driver Dummy`.
- Focused suites: `coop_test`, `ux_test`, `spout_test`, `photo_test`, `pikpik_test` and `reset_dialog_test` (run that one on its own).
