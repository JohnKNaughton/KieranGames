extends RefCounted
## DOUBLE JUMP, BACKFLIP and TRIPLE JUMP (user, 2026-12-17), in bs_player._move.
##   ✕ in the air            -> double jump (once per airtime; wall slides give it back)
##   ✕ in the air + hold back -> a slightly higher backwards somersault
##   ✕ right at the top of the double jump OR backflip -> a bigger forward-flipping triple jump;
##   a press outside that window uses the chance up.
## Runs on a long test floor built high above M1 so nothing gets in the way.

const Kit = preload("res://scripts/bs_kit.gd")
const FY := 60.0      # test floor top
const FX0 := 30.0
const FX1 := 130.0


static func _land(t, p) -> bool:
	var ok: bool = await t.wait_until(func(): return p.on_ground, 400)
	await t.wait_phys(2)   # the next step's _move refreshes the air jump
	return ok


static func _fresh(t, p, x: float) -> void:
	t.hold(0, "left", false)
	t.hold(0, "right", false)
	t.hold(0, "jump", false)
	p.invuln = 999.0
	t.main.cam.reset(Vector3(x, FY + 3.0, 0))
	t.put(0, Vector3(x, FY + 0.3, 0))
	await _land(t, p)
	await t.wait_phys(6)


## Press ✕ (a fresh press) and keep it held, like a full-height jump.
static func _jump(t) -> void:
	t.hold(0, "jump", false)
	await t.wait_phys(1)
	t.hold(0, "jump", true)
	await t.wait_phys(2)


static func run(t) -> void:
	await t.start(1, "easy", 0)
	var m = t.main
	var p = t.player(0)
	var floor_body = Kit.block(m.mission, FX0, FY - 2.0, FX1 - FX0, 2.0, Kit.style("beach"))
	await _fresh(t, p, 50.0)
	t.ok(p.on_ground and p.air_jumps == 1, "standing on the ground: one air jump ready (%d)" % p.air_jumps)

	# plain double jump
	await _jump(t)
	await t.wait_until(func(): return p.velocity.y < 4.0 and not p.on_ground, 120)
	var dj0: int = p.double_jumps
	var y_before: float = p.global_position.y
	await _jump(t)
	t.ok(p.double_jumps == dj0 + 1 and p.velocity.y > 8.0, "✕ in the air is a double jump (vy %.1f)" % p.velocity.y)
	var vy_dj: float = p.JUMP_V * p.DJ_V
	await t.wait_until(func(): return p.velocity.y < 6.0, 120)
	await _jump(t)   # well before the top: mistimed triple, and no second double jump
	t.ok(p.double_jumps == dj0 + 1 and p.triple_jumps == 0 and p.velocity.y < 6.0, "no third jump off a mistimed press (vy %.1f)" % p.velocity.y)
	t.ok(p.global_position.y > y_before, "the double jump went higher than the first")
	t.hold(0, "jump", false)
	t.ok(await _land(t, p) and p.air_jumps == 1, "landing gives the air jump back")

	# backflip: running right, double jump while holding left
	await _fresh(t, p, 50.0)
	t.hold(0, "right", true)
	await t.wait_phys(20)
	await _jump(t)
	await t.wait_phys(6)
	t.hold(0, "right", false)
	t.hold(0, "left", true)
	var bf0: int = p.backflips
	await _jump(t)
	t.ok(p.backflips == bf0 + 1, "holding back + ✕ in the air does a backflip")
	t.ok(p.velocity.x < -3.0 and p.facing == 1, "the backflip carries you backwards while still facing forward (vx %.1f, facing %d)" % [p.velocity.x, p.facing])
	t.ok(p.velocity.y + 1.3 > vy_dj + 0.5, "the backflip launches higher than a double jump (~%.1f vs %.1f)" % [p.velocity.y + 1.3, vy_dj])
	t.ok(p._flip_t > 0.0 and p._flip_back, "the hero somersaults")
	await t.wait_phys(10)
	var rolled: bool = p.model != null and absf(p.model.transform.basis.y.x) > 0.3
	t.ok(rolled, "the model visibly rolls mid-flip")
	t.hold(0, "left", false)
	t.hold(0, "jump", false)
	await _land(t, p)
	await t.wait_phys(2)
	t.ok(p.model == null or absf(p.model.transform.basis.y.x) < 0.05, "upright again after landing")

	# triple jump: nail the top of the double jump
	await _fresh(t, p, 40.0)
	t.hold(0, "right", true)
	await _jump(t)
	await t.wait_until(func(): return p.velocity.y < 4.0 and not p.on_ground, 120)
	await _jump(t)
	var top: bool = await t.wait_until(func(): return absf(p.velocity.y) <= 1.5, 120)
	var tj0: int = p.triple_jumps
	await _jump(t)
	t.ok(top and p.triple_jumps == tj0 + 1, "✕ at the top of the double jump is a TRIPLE JUMP")
	t.ok(p.velocity.y > p.JUMP_V * 1.1, "the triple jump is the biggest jump (vy %.1f vs jump %.1f)" % [p.velocity.y, p.JUMP_V])
	t.ok(p._flip_t > 0.0 and not p._flip_back, "the triple jump does a forward flip")
	await t.wait_until(func(): return p.velocity.y < 2.0, 120)
	await _jump(t)
	t.ok(p.triple_jumps == tj0 + 1 and p.velocity.y < 2.0, "no fourth jump")
	t.hold(0, "right", false)
	t.hold(0, "jump", false)
	await _land(t, p)

	# triple jump off a backflip
	await _fresh(t, p, 90.0)
	t.hold(0, "right", true)
	await t.wait_phys(15)
	await _jump(t)
	await t.wait_phys(6)
	t.hold(0, "right", false)
	t.hold(0, "left", true)
	var bf1: int = p.backflips
	await _jump(t)
	var bf_ok: bool = p.backflips == bf1 + 1
	var top2: bool = await t.wait_until(func(): return absf(p.velocity.y) <= 1.5, 120)
	var tj1: int = p.triple_jumps
	await _jump(t)
	t.ok(bf_ok and top2 and p.triple_jumps == tj1 + 1, "the backflip chains into a triple jump too")
	t.hold(0, "left", false)
	t.hold(0, "jump", false)
	t.ok(await _land(t, p) and p.air_jumps == 1 and not p._tj_ready, "landing resets the chain")
	floor_body.queue_free()
