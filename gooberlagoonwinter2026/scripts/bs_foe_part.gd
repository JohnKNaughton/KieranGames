extends Node3D
## A hittable piece of a boss (FOES). Joins "bs_hittable" (team 1) and forwards
## damage to its boss: boss.part_hit(part, dmg, at, kind, from).
##   box: Rect2 in the part's LOCAL XY (relative to its global position, unrotated)
##   mul: damage multiplier (weak point 1.5-2, armour 0.3)
##   hp:  > 0 = this part breaks on its own (boss.part_broken(part)); -1 = never
##   touch: overlapping heroes get hurt

var boss: Node = null
var part_id := ""
var box := Rect2(-1, -1, 2, 2)
var mul := 1.0
var hp := -1.0
var max_hp := -1.0
var touch := false
var team := 1
var alive := true
var enabled := true
var touch_dmg := 0.0   # heroes read this (bs_player._touch_damage): the boss sets 1.0 only during telegraphed attacks


static func make(boss_node: Node3D, parent: Node3D, id: String, box_r: Rect2, at: Vector3, m: float = 1.0, part_hp: float = -1.0, hurts: bool = false) -> Node3D:
	var p: Node3D = load("res://scripts/bs_foe_part.gd").new()
	p.name = "Part_" + id
	p.boss = boss_node
	p.part_id = id
	p.box = box_r
	p.mul = m
	p.hp = part_hp
	p.max_hp = part_hp
	p.touch = hurts
	p.position = at
	parent.add_child(p)
	return p


func _ready() -> void:
	add_to_group("bs_hittable")
	add_to_group("bs_enemy")
	add_to_group("bs_boss_part")


func bs_box() -> Rect2:
	if not alive or not enabled:
		return Rect2(global_position.x, global_position.y, 0, 0)
	var p := global_position
	return Rect2(p.x + box.position.x, p.y + box.position.y, box.size.x, box.size.y)


func bs_hit(dmg: float, at: Vector3, kind: String, from: Node) -> void:
	if not alive or not enabled or boss == null or not is_instance_valid(boss):
		return
	var d := dmg * mul
	if hp > 0.0:
		hp -= dmg
		if hp <= 0.0:
			hp = 0.0
			alive = false
			remove_from_group("bs_hittable")
			boss.part_hit(self, d, at, kind, from)
			if is_instance_valid(boss):
				boss.part_broken(self)
			return
	boss.part_hit(self, d, at, kind, from)


func kill() -> void:
	alive = false
	remove_from_group("bs_hittable")
	remove_from_group("bs_enemy")
