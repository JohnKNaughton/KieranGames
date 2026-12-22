extends SceneTree
## Dev probe: times voice-bank synthesis and (optionally) writes WAVs to listen to.
## godot --headless --path . -s res://scripts/audio_probe.gd -- [--out=<dir>]

const V = preload("res://scripts/audio_voice.gd")


func _init() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var t0 := Time.get_ticks_usec()
	var n := 0
	for id in V.CAST.keys():
		var t1 := Time.get_ticks_usec()
		var b := V.build_bank(V.CAST[id], hash(id) & 0xffff)
		n += 1
		print("%-18s %5.1f ms" % [id, (Time.get_ticks_usec() - t1) / 1000.0])
		if out != "":
			DirAccess.make_dir_recursive_absolute(out)
			var syl: Array = b["syl"]
			for i in 3:
				(syl[i] as AudioStreamWAV).save_to_wav(out.path_join("%s_%d.wav" % [id.replace(" ", "_"), i]))
			if b["greet"] != null:
				(b["greet"] as AudioStreamWAV).save_to_wav(out.path_join("%s_greet.wav" % id.replace(" ", "_")))
	print("total %d banks %.1f ms" % [n, (Time.get_ticks_usec() - t0) / 1000.0])
	for s in ["Wren", "Harbormaster Dulcie", "Pancake", "★ New friend!", "Carved in the wall", "Rook's message", "Some Random Sailor", "GULLHAVEN DOCK", "Name your monkey!", "Monkey Crown", "The Walrus Wall", "Hip Hop Hippos", "Beak Squad", "Sea Dog Cap", "Old Moonbeam", "Bandit", "Spout"]:
		print(s, " -> ", V.profile_for(s)[0])
	quit()
