extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND climbable chain / rope / ladder (PLAYGROUND). Hangs at x from y_top
## down to y_bottom. Jump into it (or stand under it and push UP) to grab on; up/down
## climbs; at the top, keep pushing UP to hop off onto the ledge above (put a platform or
## ground with its top at ~y_top next to it). ✕ jumps off (toward the stick side);
## down + ✕ drops; pushing DOWN at the bottom lets go. Shooting works while climbing.
## Several heroes can share it. Node position = (x, y_top). Pose "climb".
## `look`: "chain" | "rope" | "vine" (only the skin differs).

const GRAB_DX := 0.6
const CLIMB := 4.6

var y_top := 6.0
var y_bottom := 0.0
var look := "chain"
var hold_pose := "climb"
var riders := {}               # hero -> grip y
var grabs := 0                 # (tests)
var tops := 0
var _climb := {}               # hero -> metres climbed since the last rattle (AUDIO)


func _ready() -> void:
	process_physics_priority = 10
	add_to_group("bs_gizmo")
	_build()


func player_dropped(p: Node) -> void:
	riders.erase(p)
	_climb.erase(p)


func _physics_process(delta: float) -> void:
	tick_cool(delta)
	var x := global_position.x
	for p in riders.keys():
		if not is_instance_valid(p) or p.get("held_by") != self:
			riders.erase(p)
	var i := 0
	for p in riders.keys():
		var p3 := p as Node3D
		var mv := stick(p)
		var gy := float(riders[p])
		var fc := float(p.get("facing")) if p.get("facing") != null else 1.0
		if pressed(p, "jump_p"):
			riders.erase(p)
			var vel := Vector3(0, -1.0, 0)
			if mv.y > -0.6:
				var dx := signf(mv.x) if absf(mv.x) > 0.3 else fc * 0.6
				vel = Vector3(dx * 6.5, 11.5, 0)
			p.release(vel)
			p.set("_jump_held", false)   # a tap gives the full fling (no jump-cut)
			cool(p, 0.35)
			sfx("jump", p3.global_position)
			continue
		if absf(mv.y) > 0.3:
			gy += signf(mv.y) * CLIMB * delta
			var cs := float(_climb.get(p, 0.0)) + CLIMB * delta
			if cs >= 0.7:
				cs = 0.0
				sfx("chain_rattle", p3.global_position + Vector3(0, 1.9, 0))
			_climb[p] = cs
		var hi := y_top - 0.15
		var lo := y_bottom + 0.25
		if gy >= hi and mv.y > 0.5:
			riders.erase(p)
			p.release(Vector3(fc * 2.5, 14.0, 0))   # hop off the top onto the ledge
			cool(p, 0.5)
			tops += 1
			sfx("jump", p3.global_position)
			continue
		if gy <= lo and mv.y < -0.5:
			riders.erase(p)
			p.release(Vector3(0, -1.0, 0))
			cool(p, 0.5)
			continue
		gy = clampf(gy, lo, hi)
		riders[p] = gy
		var off := grip_offset(p)
		var z := [0.0, -0.45, 0.45, -0.9][i % 4] as float
		p3.global_position = Vector3(x, gy, 0) - off + Vector3(0, 0, z)
		p.set("velocity", Vector3.ZERO)
		i += 1
	for p in heroes():
		if riders.has(p) or busy(p) or cooling(p):
			continue
		var p3 := p as Node3D
		var hand := p3.global_position + Vector3(0, 1.9, 0)
		if absf(hand.x - x) > GRAB_DX or hand.y < y_bottom or hand.y > y_top + 0.4:
			continue
		var up := stick(p).y > 0.5
		if bool(p.get("on_ground")) and not up:
			continue
		if not p.has_method("grab") or not p.grab(self):
			continue
		riders[p] = clampf(hand.y, y_bottom + 0.25, y_top - 0.15)
		grabs += 1
		sfx("land", p3.global_position)
		sfx("chain_rattle", hand)


func _build() -> void:
	var b := mb()
	var h := y_top - y_bottom
	var c := Color(0.62, 0.64, 0.7)
	match look:
		"rope":
			c = Color(0.72, 0.56, 0.34)
			mcyl(b, 0.08, 0.08, h, Vector3(0, -h * 0.5, 0), c)
			var n := int(h / 0.6)
			for k in n:
				mball(b, 0.12, Vector3(0, -0.3 - float(k) * 0.6, 0), c.darkened(0.15), Vector3(1, 0.7, 1))
		"vine":
			c = Color(0.36, 0.7, 0.3)
			mcyl(b, 0.09, 0.09, h, Vector3(0, -h * 0.5, 0), c)
			var n2 := int(h / 0.7)
			for k in n2:
				var sd := 1.0 if k % 2 == 0 else -1.0
				mball(b, 0.18, Vector3(sd * 0.2, -0.35 - float(k) * 0.7, 0.05), c.lightened(0.15), Vector3(1.4, 0.5, 0.8))
		_:
			var n3 := int(h / 0.34)
			for k in n3:
				var rot := Vector3(0, 90 if k % 2 == 0 else 0, 90)
				GM.add(b, Toon.torus_mesh(0.07, 0.17), GM.xf(Vector3(0, -0.17 - float(k) * 0.34, 0), rot, Vector3(1, 1.5, 1)), c)
	mbox(b, Vector3(0.7, 0.3, 0.9), Vector3(0, 0.1, 0), col("rock", Color(0.5, 0.45, 0.4)))
	commit(b, self)
	glow_ball(self, 0.08, Color(1, 1, 0.85), Vector3(0.0, -0.6, 0.2), 2.5)
