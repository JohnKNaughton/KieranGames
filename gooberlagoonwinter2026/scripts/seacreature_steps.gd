extends RefCounted
## Checks for the friendly sea giants (sea_giants.gd) and the "Friends of the
## Deep" side quest. Driven by side_steps.gd:
##   await preload("res://scripts/seacreature_steps.gd").run(T)

const Story = preload("res://scripts/story.gd")
const IDS := ["humpback", "blue", "turtle", "manta", "sunfish"]


static func _land_at(space: PhysicsDirectSpaceState3D, x: float, z: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 120.0, z), Vector3(x, -12.0, z), 1)
	var hit := space.intersect_ray(q)
	return not hit.is_empty() and float(hit.position.y) > -4.0


static func _park(T, g, side: float) -> void:
	g.act = ""            # not mid-dive / mid-leap (a diving giant can't talk)
	g.act_t = 0.0
	g.next_act = 60.0
	g.sink = 0.0
	g.pitch = 0.0
	g.place_root(false, 1.0)
	var at: Vector3 = g.global_position + g.global_transform.basis.x * side
	at.y = 0.0
	T.boat.unlocked = true
	T.boat.global_position = at
	T.boat.rotation.y = g.rotation.y
	T.boat.speed = 0.0
	T.boat.sail_up = false
	if not T.player.in_boat:
		T.boat.board()
	await T._wait_for(func(): return T.player.in_boat, 3.0)
	T.boat.global_position = at
	T.boat.speed = 0.0
	await T._wait_for(func(): return Vector2(T.player.global_position.x - at.x, T.player.global_position.z - at.z).length() < 4.0, 2.0)
	# Wren rides the boat on its physics tick, so snap the camera only once she
	# has followed it; then wait (on conditions, not frames) until the giant
	# counts as near the camera and the post-dialog input debounce is over.
	# Headless frames are tiny, so the rig's lerp alone can take ages to arrive.
	Game.rig.snap()
	await T._wait_for(func(): return g.near and Game.can_act(), 3.0)


static func run(T) -> void:
	var mgr = Game.main.get_node_or_null("SeaGiants")
	T.check("sea giants: manager built", mgr != null)
	if mgr == null:
		return
	T.check("sea giants: five giants, one per kind", mgr.giants.size() == 5 and IDS.all(func(i): return mgr.giant(i) != null))
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	# --- routes: well clear of land and of the naval patrol zones
	for id in IDS:
		var g = mgr.giant(id)
		var clr: float = mgr.route_land_clearance(g, 40.0)
		var zc: float = mgr.route_zone_clearance(g)
		T.check("sea giants: %s route clear of land (%.0f m) and naval zones (%.0f m)" % [id, clr, zc], clr >= 24.0 and zc >= 25.0)
	# --- simulated time: sample each giant over 15 minutes of swimming
	var was_frozen: bool = mgr.frozen
	mgr.frozen = true
	for id in IDS:
		var g = mgr.giant(id)
		var s0: float = g.s
		var bad := 0
		var moved := 0.0
		var prev := Vector2(g.pos_at(g.s))
		for k in 450:
			g.advance(2.0)
			var p: Vector2 = g.pos_at(g.s)
			moved += p.distance_to(prev)
			prev = p
			var fwd: Vector2 = g.tangent_at(g.s)
			for o in [Vector2.ZERO, fwd * g.half_len, -fwd * g.half_len, Vector2(fwd.y, -fwd.x) * 8.0, Vector2(-fwd.y, fwd.x) * 8.0]:
				var q: Vector2 = p + o
				if _land_at(space, q.x, q.y):
					bad += 1
		g.s = s0
		T.check("sea giants: %s swims its loop (%.0f m in 15 min) without touching land" % [id, moved], bad == 0 and moved > 700.0, "%d land hits" % bad)
	# --- riding the swell: the root sits on Ocean.height_at near the camera
	var hb = mgr.giant("humpback")
	await _park(T, hb, 30.0)
	await T.frames(3)
	var oy: float = load("res://scripts/ocean.gd").height_at(hb.global_position.x, hb.global_position.z)
	T.check("sea giants: humpback near, visible and riding the swell", hb.near and hb.visible and absf(hb.global_position.y - oy) < 0.05)
	var far_hidden := true
	for g in mgr.giants:
		if g.global_position.distance_to(T.player.global_position) > 520.0 and g.visible:
			far_hidden = false
	T.check("sea giants: far-away giants are hidden", far_hidden)
	# --- talking from the boat (fresh quest state)
	var keep_hat := str(Game.flags.get("cosmetic_worn", ""))
	var keep_glass: int = Game.glass
	for id in IDS:
		Game.flags.erase("deep_met_" + id)
	for f in ["sq_deep", "sq_deep_done", "cos_spout_cap"]:
		Game.flags.erase(f)
	var tu = mgr.giant("turtle")
	await _park(T, tu, 10.0)
	await T._wait_for(func(): return T.player._boat_talk_target() == tu.talk_pt and str(T.hud.prompt_pill.text) == "Talk: Mossback", 3.0)
	var tgt = T.player._boat_talk_target()
	T.check("sea giants: 'Talk' target while sailing beside Mossback", tgt == tu.talk_pt, str(tgt))
	T.check("sea giants: prompt reads 'Talk: Mossback'", str(T.hud.prompt_pill.text) == "Talk: Mossback", str(T.hud.prompt_pill.text))
	Input.action_press("interact")
	await T.frames(3)
	Input.action_release("interact")
	var started: bool = await T._wait_for(func(): return mgr.talking == tu or Game.flag("deep_met_turtle"), 2.0)
	if started and mgr.talking == tu:
		await T._wait_for(func(): return tu.speed_k < 1.0, 2.0)   # condition, not a frame count
		T.check("sea giants: Mossback slows down while talking", tu.speed_k < 1.0, "k=%.3f talking=%s paused=%s" % [tu.speed_k, mgr.talking == tu, T.get_tree().paused])
	await T.idle()
	T.check("sea giants: pressing interact from the boat talks to Mossback", started and Game.flag("deep_met_turtle"))
	T.check("sea giants: first meeting starts Friends of the Deep", Story.quest_state("deep") == "active")
	T.boat.global_position = tu.global_position + tu.global_transform.basis.x * 40.0
	await T.frames(4)
	T.check("sea giants: no Talk target 40 m away", T.player._boat_talk_target() == null)
	# --- quest: meet the rest, then Hummock pays out
	for id in ["blue", "manta", "sunfish"]:
		Game.set_flag("deep_met_" + id)
	T.check("sea giants: 4/5 met, quest not done yet", mgr.met_count() == 4 and Story.quest_state("deep") == "active")
	await _park(T, hb, 10.0)
	var cam3: Camera3D = T.player.get_viewport().get_camera_3d()
	var why := "near=%s can_talk=%s talking=%s can_act=%s act=%s sink=%.2f dist=%.1f | proc=%s canproc=%s paused=%s lock=%d unlock_in=%.2f cam=%s camdist=%.0f" % [hb.near, hb.can_talk(), mgr.talking, Game.can_act(), hb.act, hb.sink, hb.global_position.distance_to(T.player.global_position), mgr.is_processing(), mgr.can_process(), T.get_tree().paused, Game.lock_count, Game.unlock_time - Game.now(), (cam3.get_path() if cam3 else "none"), (cam3.global_position.distance_to(hb.global_position) if cam3 else -1.0)]
	await T.talk(hb.talk_pt)
	await T.idle()
	T.check("sea giants: meeting Hummock last completes the quest", Story.quest_state("deep") == "done" and mgr.met_count() == 5, why + " quest=%s met=%d" % [Story.quest_state("deep"), mgr.met_count()])
	T.check("sea giants: reward is the Spout Cap + rubies", Game.flag("cos_spout_cap") and Game.glass == keep_glass + mgr.REWARD_RUBIES, "glass %d -> %d" % [keep_glass, Game.glass])
	T.check("sea giants: quest shows in the journal", Story.side_quests().any(func(q): return q["id"] == "deep" and q["state"] == "done"))
	await T.talk(hb.talk_pt)
	T.check("sea giants: talking again gives no second reward", Game.glass == keep_glass + mgr.REWARD_RUBIES)
	# tidy up
	Game.flags["cosmetic_worn"] = keep_hat
	Story.refresh_hat()
	mgr.frozen = was_frozen
	if T.player.in_boat:
		T.boat.occupied = false
		T.player.exit_boat(T.home.spawn_point())
