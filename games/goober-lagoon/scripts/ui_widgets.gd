extends RefCounted
## Custom-drawn HUD widgets (health gems, stamina wheel, item slot, prompts,
## reticles, boss bar, save badge, map...). hud.gd builds and positions them.

const UI := preload("res://scripts/ui_kit.gd")


static func _hud_busy() -> bool:
	var h = Game.hud
	return h == null or h.dialog_active or h.menu_open or h.map_open or h.title_open


## Health Gems: chunky ruby diamonds. Pop when healed, flash + shake when hit.
class GemBar extends Control:
	var shown := -1
	var max_shown := -1
	var fx: Array = []          # per gem: [kind ("hit"/"heal"), time]
	var shake := 0.0

	func _process(delta: float) -> void:
		var h: int = Game.health
		if shown < 0:
			shown = h
			max_shown = Game.max_gems
		if Game.max_gems != max_shown:
			for i in range(max_shown, Game.max_gems):
				_mark(i, "heal")
			max_shown = Game.max_gems
		if h != shown:
			var lo := mini(h, shown)
			var hi := maxi(h, shown)
			for half in range(lo, hi):
				_mark(half / 2, "hit" if h < shown else "heal")
			if h < shown:
				shake = 0.35
			shown = h
		shake = maxf(0.0, shake - delta)
		queue_redraw()

	func _mark(i: int, kind: String) -> void:
		while fx.size() <= i:
			fx.append(["", -10.0])
		fx[i] = [kind, Game.now()]

	func _draw() -> void:
		var n: int = Game.max_gems
		var s := 38.0
		var gap := 5.0
		var per_row := 10
		var t := Game.now()
		var off := Vector2(sin(t * 70.0), cos(t * 53.0)) * 5.0 * (shake / 0.35)
		var low := Game.health <= 2 and Game.health > 0
		for i in n:
			var row: int = i / per_row
			var col: int = i % per_row
			var c := Vector2(col * (s + gap) + s * 0.5 + 4.0, row * (s + gap) + s * 0.5 + 4.0) + off
			var fill: int = clampi(Game.health - i * 2, 0, 2)
			var k := 1.0
			var flash := Color(0, 0, 0, 0)
			if i < fx.size():
				var age: float = t - float(fx[i][1])
				if age < 0.45:
					var e := 1.0 - age / 0.45
					if fx[i][0] == "heal":
						k = 1.0 + 0.45 * sin(e * PI)
						flash = Color(1, 1, 1, e * 0.8)
					else:
						k = 1.0 + 0.25 * e
						flash = Color(1, 0.95, 0.9, e)
			if low and i == (Game.health - 1) / 2:
				k *= 1.0 + 0.12 * maxf(0.0, sin(t * 9.0))
			_gem(c, s * k, fill, flash)

	func _gem(c: Vector2, s: float, fill: int, flash: Color) -> void:
		var h := s * 0.5
		var pts := UI.gem_points(c, h)
		var outer := UI.gem_points(c, h + 3.5)
		draw_colored_polygon(outer, UI.INK)
		draw_colored_polygon(pts, Color(0.22, 0.12, 0.2))
		var red := Color("ff2d55")
		if fill == 2:
			draw_colored_polygon(pts, red)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.78, 0), c + Vector2(0, h * 0.1)]), Color("ff6f8a"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, h), c + Vector2(h * 0.78, 0), c + Vector2(0, h * 0.1)]), Color("c4123a"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.1, -h * 0.72), c + Vector2(-h * 0.55, -h * 0.05), c + Vector2(-h * 0.3, -h * 0.05)]), Color(1, 1, 1, 0.75))
		elif fill == 1:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h), c + Vector2(0, h), c + Vector2(-h * 0.78, 0)]), red)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.1, -h * 0.72), c + Vector2(-h * 0.55, -h * 0.05), c + Vector2(-h * 0.3, -h * 0.05)]), Color(1, 1, 1, 0.75))
		if flash.a > 0.0:
			draw_colored_polygon(pts, flash)


## Stamina wheel: floats beside Wren whenever stamina isn't full (big while climbing).
class StaminaWheel extends Control:
	var alpha := 0.0
	var pos := Vector2.ZERO

	func _process(delta: float) -> void:
		var p = Game.player
		var want := 0.0
		var climbing := false
		if p != null and is_instance_valid(p) and not UI_busy():
			climbing = bool(p.get("is_climbing")) if p.get("is_climbing") != null else false
			if Game.stamina < Game.max_stamina - 0.5 or Game.exhausted or climbing:
				want = 1.0
		alpha = move_toward(alpha, want, delta * (6.0 if want > alpha else 2.0))
		if alpha > 0.0 and p != null and is_instance_valid(p) and Game.rig != null and Game.rig.cam != null:
			var cam: Camera3D = get_viewport().get_camera_3d()
			var wp: Vector3 = p.global_position + Vector3(0, 1.3, 0)
			if cam != null and not cam.is_position_behind(wp):
				var sp := cam.unproject_position(wp) + Vector2(70, -50)
				sp = sp.clamp(Vector2(60, 60), size - Vector2(60, 60))
				pos = sp if pos == Vector2.ZERO else pos.lerp(sp, 1.0 - exp(-18.0 * delta))
		queue_redraw()

	func UI_busy() -> bool:
		var h = Game.hud
		return h == null or h.dialog_active or h.menu_open or h.map_open or h.title_open

	func _draw() -> void:
		if alpha <= 0.01 or pos == Vector2.ZERO:
			return
		var p = Game.player
		var climbing := false
		if p != null and is_instance_valid(p) and p.get("is_climbing") != null:
			climbing = bool(p.get("is_climbing"))
		var r := 30.0 if climbing else 24.0
		# inner ring = first 100 stamina; Stamina Vessels add an outer ring (BotW style)
		var k := clampf(Game.stamina / 100.0, 0.0, 1.0)
		var extra := maxf(Game.max_stamina - 100.0, 0.0)
		var ke := clampf((Game.stamina - 100.0) / 100.0, 0.0, 1.0)
		var a := alpha
		var col := Color("5fe36b")
		if Game.stamina / maxf(Game.max_stamina, 1.0) < 0.3:
			col = Color("ffd23f")
		if Game.exhausted:
			col = Color("ff5a4a") if int(Game.now() * 6.0) % 2 == 0 else Color("b03030")
		col.a = a
		var outer := r + 6.0
		if extra > 0.0:
			outer = r + 16.0
		draw_circle(pos, outer + 1.0, Color(UI.INK, 0.75 * a))
		draw_arc(pos, r, 0, TAU, 48, Color(0.25, 0.3, 0.25, a), 11.0, true)
		if k > 0.001:
			draw_arc(pos, r, -PI * 0.5, -PI * 0.5 + TAU * k, 48, col, 11.0, true)
		if extra > 0.0:
			var span := TAU * clampf(extra / 100.0, 0.0, 1.0)
			draw_arc(pos, r + 11.0, -PI * 0.5, -PI * 0.5 + span, 40, Color(0.25, 0.3, 0.25, a), 7.0, true)
			if ke > 0.001:
				draw_arc(pos, r + 11.0, -PI * 0.5, -PI * 0.5 + TAU * ke, 40, col, 7.0, true)
		draw_arc(pos, outer, 0, TAU, 48, Color(UI.INK, a), 2.5, true)


## Horse stamina: golden spur rowels (riding only).
class SpurBar extends Control:
	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var p = Game.player
		if p == null or not is_instance_valid(p) or p.get("riding") == null:
			return
		var h = p.riding
		var n: int = h.MAX_SPURS
		var s := 32.0
		var gap := 8.0
		var gal: bool = h.gallop_t > 0.0
		for i in n:
			var c := Vector2(i * (s + gap) + s * 0.5 + 4.0, s * 0.5 + 2.0)
			var fill := clampf(float(h.spurs) - i, 0.0, 1.0)
			_rowel(c, s * 0.5, UI.INK, 1.25)
			_rowel(c, s * 0.5, Color(0.25, 0.22, 0.3), 1.0)
			if fill >= 1.0:
				var col := Color("ffd23f")
				if gal and i == int(floor(h.spurs)):
					col = Color("fff3a0")
				_rowel(c, s * 0.5, col, 1.0)
				draw_circle(c, s * 0.14, Color("b07a1a"))
			elif fill > 0.0:
				draw_arc(c, s * 0.3, -PI * 0.5, -PI * 0.5 + TAU * fill, 20, Color("ffd23f"), 4.0)

	func _rowel(c: Vector2, r: float, col: Color, k: float) -> void:
		var pts := PackedVector2Array()
		for j in 16:
			var a := j * TAU / 16.0 - PI * 0.5
			var rr := r * k if j % 2 == 0 else r * 0.45 * k
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, col)


## Little counter icon (sea glass / arrow / bomb) drawn left of a number label.
class CounterIcon extends Control:
	var kind := "glass"
	var bump := 0.0

	func _process(delta: float) -> void:
		bump = maxf(0.0, bump - delta * 4.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.y * 0.42 * (1.0 + 0.25 * bump)
		match kind:
			"glass":   # the currency: a red ruby
				UI.draw_ruby(self, c, r)
			"arrow":
				UI.draw_item_icon(self, "bow", c, r * 1.1)
			"bomb":
				UI.draw_item_icon(self, "bombs", c, r * 1.15)


## Item slot (top right): a chunky ring with the slotted item and its button.
## Cycling (Game.cycle_slot) pops out a carousel: current item big in the
## middle, neighbours smaller either side, then it tucks back after ~1.5 s.
class ItemSlot extends Control:
	var shown_item := ""
	var pop := 0.0
	var open_k := 0.0
	var open_until := -10.0
	var spin := 0.0
	const SP := 80.0

	## Called by the HUD after a cycle; step = +1 next / -1 previous / 0 just show.
	func show_wheel(step: int) -> void:
		open_until = Game.now() + 1.5
		spin = float(step)
		shown_item = Game.slot_item

	func _process(delta: float) -> void:
		if Game.slot_item != shown_item:
			shown_item = Game.slot_item
			pop = 1.0
		pop = maxf(0.0, pop - delta * 3.0)
		var want := 1.0 if Game.now() < open_until else 0.0
		if want > 0.5 and open_k <= 0.0:
			UI.play_ui("open")
		elif want < 0.5 and open_k >= 1.0:
			UI.play_ui("close")
		open_k = move_toward(open_k, want, delta * (7.0 if want > open_k else 3.5))
		spin = lerpf(spin, 0.0, 1.0 - exp(-14.0 * delta))
		if absf(spin) < 0.002:
			spin = 0.0
		queue_redraw()

	func _draw() -> void:
		if Game.slot_item == "" and not Game.has("sword"):
			return
		var r := 40.0
		var base := Vector2(size.x - r - 10.0, r + 8.0)
		var ok := ease(open_k, -2.0)
		var cc := base + Vector2(-210.0, 40.0) * ok
		# sword button (attack) to the left of the item slot
		if Game.has("sword") and ok < 0.99:
			var c2 := base - Vector2(r * 2.0 + 18.0, -8.0)
			var sa := 1.0 - ok
			if sa > 0.05:
				_ring(c2, r * 0.78, Color("2a3a6a"), sa)
				UI.draw_item_icon(self, "sword", c2, r * 0.6, sa)
				UI.draw_glyph(self, "attack", c2 + Vector2(-UI.glyph_width("attack", 26.0) * 0.5, r * 0.78 + 6.0), 26.0, sa)
		if Game.slot_item == "":
			return
		var list: Array = Game.cycle_items() if Game.has_method("cycle_items") else [Game.slot_item]
		var n := list.size()
		var idx := maxi(list.find(Game.slot_item), 0)
		# carousel backing + neighbours
		if ok > 0.01 and n > 1:
			var half := SP * 2.0 + 70.0
			var sb := UI.panel(Color(0.05, 0.07, 0.18, 0.82 * ok), Color(UI.GOLD, ok), 40, 3, 0)
			sb.shadow_size = 0
			draw_style_box(sb, Rect2(cc + Vector2(-half, -46.0), Vector2(half * 2.0, 92.0)))
			var reach := mini(2, (n - 1) / 2 + (1 if n % 2 == 0 else 0))
			for j in range(-reach, reach + 1):
				if j == 0 or (n % 2 == 0 and j == -reach):
					continue
				var id: String = str(list[(idx + j + n * 4) % n])
				var x := (float(j) + spin) * SP * ok
				var k: float = 0.62 if absf(float(j) + spin) < 1.5 else 0.45
				var al: float = (0.95 if absf(float(j)) < 1.5 else 0.45) * ok
				var pc := cc + Vector2(x, 4.0)
				_ring(pc, r * k, Color("2a3a6a"), al)
				UI.draw_item_icon(self, id, pc, r * 0.7 * k, al)
			var gh := 30.0
			UI.draw_glyph(self, "item_prev", cc + Vector2(-half - UI.glyph_width("item_prev", gh) - 8.0, 0), gh, ok)
			UI.draw_glyph(self, "item_next", cc + Vector2(half + 8.0, 0), gh, ok)
		# current item
		var kk := 1.0 + 0.25 * sin(pop * PI)
		var cur := cc + Vector2(spin * SP * ok, 0)
		_ring(cur, r * kk, Color("1f5f8a"), 1.0)
		UI.draw_item_icon(self, Game.slot_item, cur, r * 0.7 * kk)
		var gw := UI.glyph_width("item", 28.0)
		UI.draw_glyph(self, "item", cur + Vector2(-gw * 0.5, r + 8.0), 28.0)
		var nm: String = str(Game.ITEMS[Game.slot_item][0]) if Game.ITEMS.has(Game.slot_item) else Game.slot_item
		var f := UI.font()
		var fs := 22 if ok < 0.5 else 24   # TV pass: readable item name
		var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		UI.draw_text(self, f, Vector2(minf(cur.x - w * 0.5, size.x - w - 4.0), cur.y + r + 50.0), nm, fs, UI.CREAM, 7)

	func _ring(c: Vector2, r: float, bg: Color, a: float = 1.0) -> void:
		draw_circle(c, r + 5.0, Color(UI.INK, a))
		draw_circle(c, r, Color(bg, a))
		draw_arc(c, r - 3.0, 0, TAU, 48, Color(1, 1, 1, 0.25 * a), 3.0, true)
		draw_arc(c, r + 1.0, PI * 1.1, PI * 1.9, 24, Color(1, 1, 1, 0.35 * a), 3.0, true)


## Context action prompt: [glyph] Verb, as a chunky pill that pops in.
class PromptPill extends Control:
	var text := ""
	var action := "interact"
	var shown := ""
	var t_in := 0.0

	func _process(delta: float) -> void:
		if text != shown:
			shown = text
			t_in = 0.0
		t_in = minf(1.0, t_in + delta * 6.0)
		queue_redraw()

	func _draw() -> void:
		if shown == "" or Game.hud == null or Game.hud.dialog_active or Game.hud.title_open:
			return
		var f := UI.font()
		var fs := 30
		var tw := f.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var gh := 46.0
		var gw := UI.glyph_width(action, gh)
		var w := gw + tw + 56.0
		var h := 66.0
		var k := 0.7 + 0.3 * ease(t_in, -2.0) + 0.06 * sin(t_in * PI)
		var c := size * 0.5
		var rect := Rect2(c - Vector2(w, h) * 0.5 * k, Vector2(w, h) * k)
		draw_set_transform(c, 0.0, Vector2(k, k))
		var sb := UI.panel(UI.NAVY, UI.CREAM, 29, 4, 0)
		sb.shadow_size = 0
		draw_style_box(sb, Rect2(-Vector2(w, h) * 0.5, Vector2(w, h)))
		UI.draw_glyph(self, action, Vector2(-w * 0.5 + 12.0, 0), gh)
		UI.draw_text(self, f, Vector2(-w * 0.5 + 26.0 + gw, f.get_ascent(fs) * 0.5 - 3.0), shown, fs, Color.WHITE, 8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var _unused := rect


class Crosshair extends Control:
	func _draw() -> void:
		var c := size * 0.5
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5)
			draw_line(c + d * 9.0, c + d * 22.0, Color(0, 0, 0, 0.7), 6.0)
			draw_line(c + d * 10.0, c + d * 21.0, Color.WHITE, 2.5)
		draw_arc(c, 14.0, 0, TAU, 32, Color(0, 0, 0, 0.35), 2.0)
		draw_circle(c, 3.5, Color(0, 0, 0, 0.7))
		draw_circle(c, 2.2, Color("ffd23f"))


class Scope extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := size.y * 0.42
		draw_arc(c, r + 1500.0, 0, TAU, 96, Color.BLACK, 3000.0)
		draw_arc(c, r + 10.0, 0, TAU, 96, Color("4a2a14"), 8.0)
		draw_arc(c, r, 0, TAU, 96, Color("b07a3a"), 14.0)
		draw_arc(c, r - 9.0, 0, TAU, 96, Color(0, 0, 0, 0.25), 6.0)
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5)
			draw_line(c + d * (r - 40.0), c + d * (r - 10.0), Color(0, 0, 0, 0.45), 3.0)
		draw_line(c - Vector2(20, 0), c + Vector2(20, 0), Color(0, 0, 0, 0.5), 2.0)
		draw_line(c - Vector2(0, 20), c + Vector2(0, 20), Color(0, 0, 0, 0.5), 2.0)


## Lock-on: soft chevron over the candidate; on lock, gold brackets snap in.
class LockMarker extends Control:
	var lock_t := -10.0
	var was_locked: Node = null

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var p = Game.player
		if p == null or not is_instance_valid(p) or Game.rig == null or not Game.rig.cam.current:
			return
		if Game.hud.dialog_active or p.aiming or p.telescope or p.in_boat:
			return
		var locked: bool = p.lock_target != null and is_instance_valid(p.lock_target)
		var n = p.lock_target if locked else p.lock_candidate
		if locked and was_locked != p.lock_target:
			lock_t = Game.now()
		was_locked = p.lock_target if locked else null
		if n == null or not is_instance_valid(n) or not n.is_inside_tree():
			return
		if not locked and not Game.can_act():
			return
		var cam: Camera3D = Game.rig.cam
		var wp: Vector3 = p.lock_point(n) + Vector3(0, 0.7, 0)
		if cam.is_position_behind(wp):
			return
		var sp := cam.unproject_position(wp)
		var t := Game.now()
		var bob := sin(t * 6.0) * 4.0
		var s := 15.0 if locked else 11.0
		var col := Color("ff4a3a") if locked else Color(1, 1, 1, 0.75)
		var tip := sp + Vector2(0, bob - 6.0)
		var pts := PackedVector2Array([tip + Vector2(-s, -s * 1.4), tip + Vector2(0, -s * 0.9), tip + Vector2(s, -s * 1.4), tip])
		draw_colored_polygon(pts, col)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, UI.INK, 3.0, true)
		if locked:
			var c := cam.unproject_position(p.lock_point(n))
			var age := t - lock_t
			var snap := clampf(age / 0.18, 0.0, 1.0)
			var r := lerpf(70.0, 30.0, ease(snap, 0.4)) + sin(t * 8.0) * 2.0
			var rot := t * 1.6 + (1.0 - snap) * 1.2
			for i in 4:
				var a := rot + i * TAU / 4.0
				var d := Vector2.from_angle(a)
				var e := Vector2.from_angle(a + PI * 0.5)
				var corner := c + (d + e).normalized() * r
				var b1 := PackedVector2Array([corner - d * 12.0, corner, corner - e * 12.0])
				draw_polyline(b1, UI.INK, 7.0, true)
				draw_polyline(b1, Color("ffd23f"), 3.5, true)


## Boss health bar along the bottom of the screen.
class BossBar extends Control:
	var shown := 1.0
	var trail := 1.0
	var alpha := 0.0
	var last := ""

	func _process(delta: float) -> void:
		var h = Game.hud
		var want := 0.0
		var nm := ""
		var frac := 1.0
		if h != null:
			nm = h.boss_name
			frac = h.boss_frac
		if nm != "" and not h.dialog_active and not h.menu_open and not h.map_open:
			want = 1.0
		if nm != last:
			last = nm
			shown = frac
			trail = frac
		alpha = move_toward(alpha, want, delta * 3.0)
		shown = move_toward(shown, frac, delta * 2.0)
		if trail < shown:
			trail = shown
		else:
			trail = move_toward(trail, shown, delta * 0.35)
		queue_redraw()

	func _draw() -> void:
		if alpha <= 0.01 or last == "":
			return
		var a := alpha
		var w := minf(size.x - 40.0, 720.0)
		var x0 := (size.x - w) * 0.5
		var bar := Rect2(x0, 34.0, w, 22.0)
		var f := UI.font_title()
		UI.draw_text(self, f, Vector2(x0, 26.0), last, 30, Color(Color("fff7e0"), a), 9, HORIZONTAL_ALIGNMENT_CENTER, w)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.05, 0.12, 0.9 * a)
		sb.border_color = Color(UI.INK, a)
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(11)
		sb.expand_margin_left = 4
		sb.expand_margin_right = 4
		sb.expand_margin_top = 4
		sb.expand_margin_bottom = 4
		draw_style_box(sb, bar)
		draw_rect(Rect2(bar.position, Vector2(w * clampf(trail, 0, 1), bar.size.y)), Color(1, 0.9, 0.75, 0.85 * a))
		draw_rect(Rect2(bar.position, Vector2(w * clampf(shown, 0, 1), bar.size.y)), Color(Color("c070ff"), a))
		draw_rect(Rect2(bar.position, Vector2(w * clampf(shown, 0, 1), bar.size.y * 0.35)), Color(1, 1, 1, 0.3 * a))
		for e: float in [x0 - 10.0, x0 + w + 10.0]:
			var g := UI.gem_points(Vector2(e, bar.get_center().y), 18.0)
			draw_colored_polygon(UI.gem_points(Vector2(e, bar.get_center().y), 22.0), Color(UI.INK, a))
			draw_colored_polygon(g, Color(Color("5b3a7a"), a))


## Spinning sea-glass gem + "Saved" while the game writes the save.
class SaveBadge extends Control:
	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var h = Game.hud
		if h == null or h.save_flash <= 0.0:
			return
		var a := clampf(h.save_flash / 0.5, 0.0, 1.0)
		var c := Vector2(size.x - 120.0, size.y * 0.5)
		var sx := cos(Game.now() * 6.0)
		draw_set_transform(c, 0.0, Vector2(maxf(absf(sx), 0.15), 1.0))
		draw_colored_polygon(UI.gem_points(Vector2.ZERO, 16.0), Color(UI.INK, a))
		draw_colored_polygon(UI.gem_points(Vector2.ZERO, 12.5), Color(Color("3ee6b0") if sx > 0 else Color("1d9d78"), a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		UI.draw_text(self, UI.font(), Vector2(c.x + 24.0, c.y + 8.0), "Saved", 24, Color(UI.SKY, a), 7)


## Bouncing "next" arrow in the corner of the dialog box.
class AdvanceArrow extends Control:
	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, sin(Game.now() * 7.0) * 4.0)
		var pts := PackedVector2Array([c + Vector2(-11, -7), c + Vector2(11, -7), c + Vector2(0, 8)])
		draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -9), c + Vector2(14, -9), c + Vector2(0, 11)]), UI.INK)
		draw_colored_polygon(pts, UI.GOLD)


## Title-card flourish: wavy lines either side of an island name.
class CardDeco extends Control:
	var text_w := 600.0

	func _draw() -> void:
		var cy := size.y * 0.5
		var cx := size.x * 0.5
		var half := text_w * 0.5 + 30.0
		for sgn: float in [-1.0, 1.0]:
			var pts := PackedVector2Array()
			for i in 25:
				var x := cx + sgn * (half + i * 9.0)
				pts.append(Vector2(x, cy + sin(i * 0.9) * 5.0))
			draw_polyline(pts, UI.INK, 7.0, true)
			draw_polyline(pts, UI.CREAM, 3.0, true)
			var e := pts[pts.size() - 1]
			draw_colored_polygon(UI.gem_points(e + Vector2(sgn * 10.0, 0), 11.0), UI.INK)
			draw_colored_polygon(UI.gem_points(e + Vector2(sgn * 10.0, 0), 7.5), UI.GOLD)


## Small compass arrow under the objective text; fades when close. TV pass: it
## only shows while hud.guide_k > 0 (player idle / stuck ~20 s), never nags.
class ObjArrow extends Control:
	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var hud = Game.hud
		var p = Game.player
		if hud == null or p == null or not is_instance_valid(p):
			return
		if hud.dialog_active or hud.menu_open or hud.map_open or hud.title_open or not Game.can_act():
			return
		if Game.rig == null or Game.rig.cam == null:
			return
		var gk: float = float(hud.get("guide_k")) if hud.get("guide_k") != null else 1.0
		if gk <= 0.01:
			return
		var tgt: Vector3 = hud.objective_target()
		if tgt == Vector3.INF:
			return
		var foot: bool = hud.obj_on_foot
		if not p.in_boat and not foot:
			return
		var pp: Vector3 = p.global_position
		var to := Vector3(tgt.x - pp.x, 0.0, tgt.z - pp.z)
		# sailing: fades in past 80 m; walking goals: past 10 m
		var a := clampf((to.length() - 80.0) / 160.0, 0.0, 1.0)
		if foot:
			a = clampf((to.length() - 10.0) / 12.0, 0.0, 1.0)
		a *= gk
		if a <= 0.01:
			return
		var cam: Camera3D = Game.rig.cam
		var b: Basis = cam.global_transform.basis
		var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var right := Vector3(b.x.x, 0, b.x.z).normalized()
		var d := Vector2(to.dot(right), -to.dot(fwd)).normalized()
		var side := Vector2(-d.y, d.x)
		var c := size * 0.5
		var bob := sin(Game.now() * 5.0) * 3.0
		c += d * bob
		var tip := c + d * 32.0
		var pts := PackedVector2Array([tip, c - d * 17.0 + side * 20.0, c - d * 7.0, c - d * 17.0 - side * 20.0])
		draw_colored_polygon(pts, Color(1.0, 0.95, 0.63, 0.95 * a))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color(0.08, 0.05, 0.12, 0.95 * a), 4.5, true)


## Sea chart. `embedded` = drawn inside the pause menu (no dimmer / close hint).
## Two sheets: North (A1-E5 and the secret row) and South (A6-E10). It opens on
## the sheet the player is in; hud.gd flips it with nav up / down.
class MapView extends Control:
	var font: Font
	var embedded := false
	var sheet := 0            # 0 = North, 1 = South

	func _notification(what: int) -> void:
		if (what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED) and is_visible_in_tree():
			var p = Game.player
			sheet = sheet_of(p.global_position) if p != null and is_instance_valid(p) else 0

	func sheet_of(w: Vector3) -> int:
		return 1 if w.z >= Game.CELL * 2.5 else 0

	## Is this world point on the sheet being shown? (the draw_chart helpers ask too)
	func on_sheet(w: Vector3) -> bool:
		return sheet_of(w) == sheet

	func flip(to: int) -> void:
		if to != sheet:
			sheet = to
			UI.play_ui("move")
			queue_redraw()

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		if font == null:
			font = UI.font()
		var north: bool = Game.flag("north_front_open")   # northfront agent: the secret row above B1..D1
		var rows := 6.0 if north else 5.0   # (same square size on both sheets)
		north = north and sheet == 0
		var cell := minf((size.y - (90.0 if embedded else 200.0)) / rows, 140.0)
		if embedded:
			cell = minf(cell, (size.x - 40.0) / 5.0)
		var total := cell * 5.0
		var o := size * 0.5 - Vector2(total, total) * 0.5 + Vector2(0, -10 if embedded else 10)
		if north:
			o.y += cell * 0.5
		if not embedded:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
			UI.draw_text(self, UI.font_title(), o + Vector2(0, -36 - (cell if north else 0.0)), "SEA CHART" if sheet == 0 else "SEA CHART: SOUTH", 42, Color("fff7e0"), 8, HORIZONTAL_ALIGNMENT_CENTER, total)
		if north:
			draw_rect(Rect2(o + Vector2(cell - 18, -cell - 18), Vector2(cell * 3.0 + 36, cell + 18)), Color("7a4a24"))
		draw_rect(Rect2(o - Vector2(18, 18), Vector2(total + 36, total + 36)), Color("7a4a24"))
		draw_rect(Rect2(o - Vector2(12, 12), Vector2(total + 24, total + 24)), Color("e9d9ae"))
		if north:
			_north_row(o, cell)
		var cols := "ABCDE"
		for r in 5:
			for c in 5:
				var rect := Rect2(o + Vector2(c, r) * cell, Vector2(cell, cell))
				var key := Vector2i(c, r + sheet * 5)
				var seen: bool = Game.visited.has(key)
				var kind: String = Game.island_kinds.get(key, "small")
				var empty: bool = sheet == 1 and not Game.island_names.has(key)   # southern open sea
				var sea := Color("5aa9e6") if seen else Color("8fb8d6")
				draw_rect(rect.grow(-2), sea)
				if not seen:
					# unexplored: cross-hatched fog
					for i in 4:
						var y := rect.position.y + (i + 0.5) * cell / 4.0
						draw_line(Vector2(rect.position.x + 6, y), Vector2(rect.end.x - 6, y), Color(1, 1, 1, 0.18), 2.0)
				var ic := Color("6cc24a")
				var rad := cell * 0.14
				match kind:
					"hub":
						ic = Color("ffd23f")
						rad = cell * 0.24
					"keep":
						ic = Color("5b3a7a")
						rad = cell * 0.26
					"home":
						ic = Color("6cc24a")
						rad = cell * 0.22
					"beegee":
						ic = Color("d8d0ff")
						rad = cell * 0.18
					"monkey":
						ic = Color("c8843a")
					"veggie":
						ic = Color("ff9a3c")
					"volley":
						ic = Color("f2dc9b")
					"monkeysphere":
						ic = Color("ffe14d")
						rad = cell * 0.2
					"horse":
						ic = Color("a8743f")
					"siege":
						ic = Color("8fd14f")
						rad = cell * 0.18
					"pikpik":
						ic = Color("ff6f4e")
						rad = cell * 0.18
					"falldudes":
						ic = Color("ff9f1c")
						rad = cell * 0.2
				# the hand-made islands are always on the chart, named
				var star: bool = kind in CUSTOM_KINDS
				if empty and seen:
					_waves(rect.get_center(), cell)
				elif not empty and (seen or star or kind == "keep" or kind == "hub" or kind == "home"):
					draw_circle(rect.get_center(), rad + 3.0, Color("1d2540"))
					draw_circle(rect.get_center(), rad, ic)
					if kind == "beegee" and seen:
						# disco ball sparkle
						var bc := rect.get_center()
						draw_line(bc - Vector2(rad, 0), bc + Vector2(rad, 0), Color("8a7fc8"), 1.5)
						draw_line(bc - Vector2(0, rad), bc + Vector2(0, rad), Color("8a7fc8"), 1.5)
						var t := Game.now() * 3.0
						draw_circle(bc + Vector2(cos(t), sin(t)) * rad * 0.55, 2.5, Color.WHITE)
				var nm: String = Game.island_names.get(key, "???") if seen or star else "???"
				if empty and seen:
					nm = "Open sea"
				_cell_name(rect, nm, cell)
				draw_string(font, rect.position + Vector2(5, 15), "%s%d" % [cols[c], key.y + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.11, 0.15, 0.25, 0.55))
		draw_rect(Rect2(o, Vector2(total, total)), Color("1d2540"), false, 3.0)
		_sheet_tabs(o + Vector2(total + 76.0, total * 0.5))
		if sheet == 0:
			_keeps(o, cell)
		var frame_o := o
		o -= Vector2(0.0, total * sheet)   # from here on: where A1's corner falls, for world positions
		_landmarks(o, cell)
		_wind_arrow(frame_o + Vector2(total + 50.0, 40.0))
		if Game.flag("citadel_risen") and on_sheet(Game.hud.CITADEL_POS):
			var cp := _w2m(Game.hud.CITADEL_POS, o, cell)
			var s := cell * 0.2
			draw_colored_polygon(PackedVector2Array([cp + Vector2(-s, s * 0.6), cp + Vector2(-s * 0.5, -s * 0.4), cp + Vector2(0, -s * 1.3), cp + Vector2(s * 0.5, -s * 0.4), cp + Vector2(s, s * 0.6)]), Color("2a1640"))
			draw_arc(cp, s * 1.3, 0, TAU, 32, Color("c070ff"), 3.0)
			draw_string(font, cp + Vector2(-cell * 0.5, s * 1.3 + 14), "Gloam Citadel", HORIZONTAL_ALIGNMENT_CENTER, cell, 13, Color("2a1640"))
		var tgt: Vector3 = Game.hud.objective_target()
		if tgt != Vector3.INF:
			var tc := Game.cell_of(tgt)
			var pulse := 1.0 + 0.12 * sin(Game.now() * 5.0)
			if on_sheet(tgt):
				_star(o + Vector2(tc.x, tc.y) * cell + Vector2(cell * 0.16, cell * 0.16), cell * 0.11 * pulse)
			else:
				# the goal is on the other sheet: star + arrow on that edge of the frame
				var dn := 1.0 if sheet == 0 else -1.0
				var ec := frame_o + Vector2((tc.x + 0.5) * cell, total + 9.0 if sheet == 0 else -9.0)
				var tri := PackedVector2Array([ec + Vector2(11.0, 10.0 * dn), ec + Vector2(1.0, -7.0 * dn), ec + Vector2(21.0, -7.0 * dn)])
				_star(ec + Vector2(-13.0, 0.0), 12.0 * pulse)
				draw_colored_polygon(tri, Color("ffd23f"))
				tri.append(tri[0])
				draw_polyline(tri, Color("1d2540"), 2.0, true)
		if Game.horse_with != "":
			for h in get_tree().get_nodes_in_group("horse"):
				if str(h.get("id")) == Game.horse_with and h is Node3D:
					if not on_sheet((h as Node3D).global_position):
						break
					var hp := _w2m((h as Node3D).global_position, o, cell)
					draw_circle(hp, 9.0, Color("1d2540"))
					draw_circle(hp, 7.0, Color("c8843a"))
					draw_string(font, hp + Vector2(-30, -12), "Horse", HORIZONTAL_ALIGNMENT_CENTER, 60, 13, Color("1d2540"))
					break
		load("res://scripts/ship_upgrades.gd").draw_chart(self, o, cell)   # Crow's Nest: chests
		load("res://scripts/dungeon_orrery.gd").draw_chart(self, o, cell)   # the Moonwell Orrery whirlpool (dungeon2 agent)
		load("res://scripts/activities.gd").draw_chart(self, o, cell)   # UX agent: activity badges on visited islands
		var p = Game.player
		if p and is_instance_valid(p) and on_sheet(p.global_position):
			var wp: Vector3 = p.global_position
			var mp := _w2m(wp, o, cell)
			var yaw: float = Game.boat.rotation.y if p.in_boat else p.model.rotation.y
			var f := Vector2(sin(yaw), cos(yaw))
			var side := Vector2(f.y, -f.x)
			var pulse2 := 1.0 + 0.1 * sin(Game.now() * 6.0)
			draw_circle(mp, 20.0 * pulse2, Color(1, 1, 1, 0.25))
			draw_colored_polygon(PackedVector2Array([mp + f * 14, mp - f * 9 + side * 9, mp - f * 9 - side * 9]), Color("e0453a"))
			draw_polyline(PackedVector2Array([mp + f * 14, mp - f * 9 + side * 9, mp - f * 9 - side * 9, mp + f * 14]), Color.WHITE, 2.0)
		var legend := "▲ you    ★ objective    ◯ open Keep    ✓ cleared    ◆ Wind Sigil    ● horse    · landmark"
		draw_string(font, frame_o + Vector2(-200, total + 42), legend, HORIZONTAL_ALIGNMENT_CENTER, total + 400, 16, Color("fff7e0") if not embedded else UI.CREAM)
		if not embedded:
			var hint := "close"
			var gw := UI.glyph_width("map", 30.0)
			var tw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var x := frame_o.x + total * 0.5 - (gw + 10.0 + tw) * 0.5
			UI.draw_glyph(self, "map", Vector2(x, frame_o.y + total + 76), 30.0)
			UI.draw_text(self, font, Vector2(x + gw + 10.0, frame_o.y + total + 83), hint, 20, Color.WHITE, 5)

	## The three Keeps' state (North sheet only).
	func _keeps(o: Vector2, cell: float) -> void:
		var story = Game.hud.STORY
		for k in story.KEEPS:
			var kc: Vector2i = story.CELLS[k]
			var kr := Rect2(o + Vector2(kc.x, kc.y) * cell, Vector2(cell, cell))
			var ctr := kr.get_center()
			if Game.flag("sigil_" + k):
				_sigil(ctr + Vector2(cell * 0.28, -cell * 0.28), cell * 0.1)
				draw_string(font, ctr + Vector2(-cell * 0.5, cell * 0.12), "✓", HORIZONTAL_ALIGNMENT_CENTER, cell, int(cell * 0.4), Color("7dff7a"))
			elif Game.flag("keeps_open"):
				draw_arc(ctr, cell * 0.3, 0, TAU, 32, Color("ff5a4a"), 3.0)
				draw_string(font, ctr + Vector2(-cell * 0.5, -cell * 0.32), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, cell, 14, Color("c02a20"))
			else:
				draw_string(font, ctr + Vector2(-cell * 0.5, 6), "sealed", HORIZONTAL_ALIGNMENT_CENTER, cell, 14, Color("e8dcff"))

	## A visited empty square of the southern grid: just a few little waves.
	func _waves(c: Vector2, cell: float) -> void:
		for w in [Vector2(-0.17, -0.12), Vector2(0.15, -0.02), Vector2(-0.08, 0.13)]:
			for k in 2:
				var at: Vector2 = c + (w + Vector2(0.07 * (k * 2 - 1), 0.0)) * cell
				draw_arc(at, cell * 0.07, 0.15 * PI, 0.85 * PI, 10, Color(1, 1, 1, 0.55), 2.5)

	## Beside the chart: which of the two sheets this is, and the button to flip.
	func _sheet_tabs(c: Vector2) -> void:
		var nm := ["NORTH", "SOUTH"]
		for i in 2:
			var r := Rect2(c + Vector2(-40.0, -58.0 + i * 62.0), Vector2(80.0, 52.0))
			draw_rect(r.grow(3.0), Color("1d2540"))
			draw_rect(r, Color("ffd23f") if i == sheet else Color("a79c7c"))
			draw_string(font, r.position + Vector2(0, 32), nm[i], HORIZONTAL_ALIGNMENT_CENTER, 80, 17, Color("1d2540"))
		var gw := UI.glyph_width("nav", 30.0)
		UI.draw_glyph(self, "nav", c + Vector2(-gw * 0.5, 96.0), 30.0)
		for d in [-1.0, 1.0]:
			var tip := c + Vector2(gw * 0.5 + 14.0, 96.0 + float(d) * 15.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(8.0, -11.0 * float(d)), tip + Vector2(-8.0, -11.0 * float(d))]), Color("fff7e0"))

	## northfront agent: the three secret squares north of B1..D1 (once open).
	func _north_row(o: Vector2, cell: float) -> void:
		draw_rect(Rect2(o + Vector2(cell - 12, -cell - 12), Vector2(cell * 3.0 + 24, cell + 12)), Color("e9d9ae"))
		var ics := [Color("2fa3a0"), Color("ff8ad8"), Color("7a3fa0")]
		for c in [1, 2, 3]:
			var key := Vector2i(c, -1)
			var rect := Rect2(o + Vector2(c, -1) * cell, Vector2(cell, cell))
			var seen: bool = Game.visited.has(key)
			draw_rect(rect.grow(-2), Color("5aa9e6") if seen else Color("8fb8d6"))
			if not seen:
				for i in 4:
					var y := rect.position.y + (i + 0.5) * cell / 4.0
					draw_line(Vector2(rect.position.x + 6, y), Vector2(rect.end.x - 6, y), Color(1, 1, 1, 0.18), 2.0)
			var rad := cell * 0.18
			draw_circle(rect.get_center(), rad + 3.0, Color("1d2540"))
			draw_circle(rect.get_center(), rad, ics[c - 1])
			_cell_name(rect, str(Game.island_names.get(key, "???")), cell)
			draw_string(font, rect.position + Vector2(5, 15), "%s0" % "ABCDE"[c], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.11, 0.15, 0.25, 0.55))
		draw_rect(Rect2(o + Vector2(cell, -cell), Vector2(cell * 3.0, cell)), Color("1d2540"), false, 3.0)

	func _wind_arrow(c: Vector2) -> void:
		if not ("wind_dir" in Game):
			return
		var d = Game.get("wind_dir")
		if not (d is Vector2) or (d as Vector2).length() < 0.01:
			return
		var v := (d as Vector2).normalized()
		var sd := Vector2(v.y, -v.x)
		draw_circle(c, 30.0, Color("1d2540"))
		draw_circle(c, 27.0, Color("e9d9ae"))
		draw_line(c - v * 18.0, c + v * 8.0, Color("1d2540"), 8.0)
		draw_line(c - v * 18.0, c + v * 8.0, Color("5fb8ff"), 4.0)
		draw_colored_polygon(PackedVector2Array([c + v * 22.0, c + v * 4.0 + sd * 10.0, c + v * 4.0 - sd * 10.0]), Color("5fb8ff"))
		draw_string(font, c + Vector2(-40, 48), "WIND", HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color("fff7e0"))

	var _titles: Array = []
	var _titles_loaded := false

	## Landmark islets (side_content.gd TITLES): named once their square is visited.
	func _landmarks(o: Vector2, cell: float) -> void:
		if not _titles_loaded:
			_titles_loaded = true
			if ResourceLoader.exists("res://scripts/side_content.gd"):
				var sc = load("res://scripts/side_content.gd")
				if sc != null:
					var cm: Dictionary = sc.get_script_constant_map()
					if cm.has("TITLES"):
						_titles = cm["TITLES"]
		for row in _titles:
			var wp = row[1]
			if not (wp is Vector3) or not on_sheet(wp):
				continue
			var mp := _w2m(wp, o, cell)
			var seen: bool = Game.visited.has(Game.cell_of(wp))
			draw_circle(mp, 6.0, Color("1d2540"))
			draw_circle(mp, 4.0, Color("e9d9ae") if seen else Color(1, 1, 1, 0.5))
			if seen:
				draw_string(font, mp + Vector2(-60, -9), str(row[0]), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color("1d2540"))

		# hand-placed islets that live inside another island's square
		for ex in EXTRA_MARKS:
			var n: Node3D = _extra_node(str(ex[1]))
			if n == null or not on_sheet(n.global_position):
				continue
			var ep := _w2m(n.global_position, o, cell)
			var eseen: bool = Game.visited.has(Game.cell_of(n.global_position))
			draw_circle(ep, 6.0, Color("1d2540"))
			draw_circle(ep, 4.0, Color("e9d9ae") if eseen else Color(1, 1, 1, 0.5))
			draw_string(font, ep + Vector2(-60, 19), str(ex[0]), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color("1d2540"))   # below the dot: the square's own name sits just above

	const CUSTOM_KINDS := ["veggie", "beegee", "volley", "horse", "monkey", "siege", "monkeysphere", "pikpik", "falldudes"]

	## [chart name, node name somewhere under the main scene]
	const EXTRA_MARKS := [["Spearington Isle", "AsparagusIslet"]]
	var _extra_cache := {}

	func _extra_node(nm: String) -> Node3D:
		var n = _extra_cache.get(nm)
		if n != null and is_instance_valid(n):
			return n
		if Game.main == null or not is_instance_valid(Game.main):
			return null
		var f: Node = Game.main.find_child(nm, true, false)
		if f is Node3D:
			_extra_cache[nm] = f
			return f
		return null

	## Island name along the bottom of its square: shrinks to fit, and two
	## islands sharing a square ("A & B") go on two lines.
	func _cell_name(rect: Rect2, nm: String, cell: float) -> void:
		var lines: PackedStringArray = nm.split(" & ")
		var w := cell - 8.0
		var base := 13 if cell >= 110.0 else 11
		var y := rect.position.y + cell - 10.0 - (lines.size() - 1) * (base + 1)
		for ln in lines:
			var fsz := base
			while fsz > 8 and font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > w:
				fsz -= 1
			draw_string(font, Vector2(rect.position.x + 4, y), ln, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, Color("1d2540"))
			y += base + 1

	func _w2m(w: Vector3, o: Vector2, cell: float) -> Vector2:
		return o + Vector2((w.x + Game.CELL * 2.5) / Game.CELL, (w.z + Game.CELL * 2.5) / Game.CELL) * cell

	func _star(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for j in 10:
			var a := j * TAU / 10.0 - PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * (r if j % 2 == 0 else r * 0.45))
		draw_colored_polygon(pts, Color("ffd23f"))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color("1d2540"), 2.0, true)

	func _sigil(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(pts, Color("7fe0ff"))
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color("1d2540"), 2.0, true)


## Row of [glyph] label hints (e.g. menu footers): items = [[action, text], ...]
class GlyphRow extends Control:
	var items: Array = []
	var align := 0.5        # 0 left, 0.5 centre, 1 right
	var gh := 30.0
	var fs := 19
	var backing := false    # TV pass: solid pill behind the row (HUD hints)

	func set_items(a: Array) -> void:
		items = a
		queue_redraw()

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var f := UI.font()
		var total := 0.0
		for it in items:
			total += UI.glyph_width(str(it[0]), gh) + 8.0 + f.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 26.0
		total -= 26.0
		var x := (size.x - total) * align
		var cy := size.y * 0.5
		if backing and not items.is_empty():
			UI.draw_backing(self, Rect2(x - 16.0, cy - gh * 0.5 - 7.0, total + 32.0, gh + 14.0))
		for it in items:
			x += UI.draw_glyph(self, str(it[0]), Vector2(x, cy), gh) + 8.0
			UI.draw_text(self, f, Vector2(x, cy + f.get_ascent(fs) * 0.5 - 3.0), str(it[1]), fs, Color.WHITE, 7 if backing else 5)
			x += f.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 26.0


## One selectable menu row: optional item icon, text, right-aligned tag.
## Hover selects it (hud connects `hovered`); clicks arrive as normal "confirm".
class ListRow extends Control:
	signal hovered
	signal clicked
	var text := ""
	var icon_id := ""
	var tag := ""
	var selected := false
	var centered := false
	var fs := 24
	var dim := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void: hovered.emit())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()

	func _process(_d: float) -> void:
		if selected:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if selected:
			var sb := UI.panel(Color(1.0, 0.82, 0.25, 0.18), UI.GOLD, 12, 3, 0)
			sb.shadow_size = 0
			draw_style_box(sb, r)
		var f := UI.font()
		var x := 14.0
		if icon_id != "":
			UI.draw_item_icon(self, icon_id, Vector2(x + 16.0, size.y * 0.5), 16.0, 0.5 if dim else 1.0)
			x += 44.0
		var col := UI.GOLD if selected else (UI.DIM if dim else Color.WHITE)
		var ty := size.y * 0.5 + f.get_ascent(fs) * 0.5 - fs * 0.12
		if centered:
			var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			x = (size.x - tw) * 0.5
			if selected:
				var bob := sin(Game.now() * 6.0) * 3.0
				_pointer(Vector2(x - 26.0 + bob, size.y * 0.5))
		elif selected:
			_pointer(Vector2(size.x - 18.0 + sin(Game.now() * 6.0) * 2.0, size.y * 0.5), true)
		UI.draw_text(self, f, Vector2(x, ty), text, fs, col, 6)
		if tag != "":
			var tf := 15
			var tw2 := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x
			var tr := Rect2(size.x - tw2 - 52.0, size.y * 0.5 - 12.0, tw2 + 16.0, 24.0)
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color("1f5f8a")
			sb2.set_corner_radius_all(12)
			draw_style_box(sb2, tr)
			draw_string(f, Vector2(tr.position.x + 8.0, tr.get_center().y + 5.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tf, Color.WHITE)

	func _pointer(c: Vector2, left: bool = false) -> void:
		var d := -1.0 if left else 1.0
		var pts := PackedVector2Array([c + Vector2(-8 * d, -9), c + Vector2(8 * d, 0), c + Vector2(-8 * d, 9)])
		draw_colored_polygon(PackedVector2Array([c + Vector2(-11 * d, -12), c + Vector2(11 * d, 0), c + Vector2(-11 * d, 12)]), UI.INK)
		draw_colored_polygon(pts, UI.GOLD)


## A settings row: label on the left, slider or < value > on the right.
class SettingRow extends Control:
	signal hovered
	signal clicked(frac: float)
	var text := ""
	var value := ""
	var frac := -1.0          # >= 0 draws a slider
	var header := false
	var selected := false
	const VAL_X := 0.52

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void:
			if not header:
				hovered.emit())

	func _gui_input(e: InputEvent) -> void:
		if header:
			return
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var x0 := size.x * VAL_X + 34.0
			var x1 := size.x - 34.0 - 62.0
			clicked.emit(clampf((e.position.x - x0) / maxf(x1 - x0, 1.0), -1.0, 2.0))

	func _process(_d: float) -> void:
		if selected:
			queue_redraw()

	func _draw() -> void:
		var f := UI.font()
		if header:
			UI.draw_text(self, f, Vector2(6, size.y - 7.0), text.to_upper(), 16, UI.SKY, 5)
			draw_line(Vector2(f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0, size.y - 12.0), Vector2(size.x - 6.0, size.y - 12.0), Color(UI.SKY, 0.35), 2.0)
			return
		if selected:
			var sb := UI.panel(Color(1.0, 0.82, 0.25, 0.16), UI.GOLD, 10, 2, 0)
			sb.shadow_size = 0
			draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var fs := 20
		var ty := size.y * 0.5 + f.get_ascent(fs) * 0.5 - 3.0
		var col := UI.GOLD if selected else Color.WHITE
		UI.draw_text(self, f, Vector2(14, ty), text, fs, col, 5)
		var vx := size.x * VAL_X
		var vw := size.x - vx
		if value == "" and frac < 0.0:
			return
		_arrow(Vector2(vx + 14.0, size.y * 0.5), -1.0, selected)
		_arrow(Vector2(size.x - 14.0, size.y * 0.5), 1.0, selected)
		if frac >= 0.0:
			var bx := vx + 34.0
			var bw := vw - 68.0 - 62.0
			var by := size.y * 0.5
			draw_line(Vector2(bx, by), Vector2(bx + bw, by), UI.INK, 12.0)
			draw_line(Vector2(bx, by), Vector2(bx + bw, by), Color(0.25, 0.28, 0.4), 7.0)
			draw_line(Vector2(bx, by), Vector2(bx + bw * clampf(frac, 0, 1), by), UI.GOLD if selected else UI.SKY, 7.0)
			var kc := Vector2(bx + bw * clampf(frac, 0, 1), by)
			draw_circle(kc, 10.0, UI.INK)
			draw_circle(kc, 7.0, Color.WHITE)
			UI.draw_text(self, f, Vector2(bx + bw + 4.0, ty), value, 18, col, 5, HORIZONTAL_ALIGNMENT_CENTER, 62.0)
		else:
			UI.draw_text(self, f, Vector2(vx + 30.0, ty), value, fs, col, 5, HORIZONTAL_ALIGNMENT_CENTER, vw - 60.0)

	func _arrow(c: Vector2, d: float, on: bool) -> void:
		var col := UI.GOLD if on else Color(1, 1, 1, 0.35)
		draw_colored_polygon(PackedVector2Array([c + Vector2(6 * d, 0), c + Vector2(-5 * d, -8), c + Vector2(-5 * d, 8)]), col)


## Title screen art over the live world: soft vignette and the logo fading in.
class TitleArt extends Control:
	var t0 := 0.0
	var logo_a := 0.0

	func _ready() -> void:
		t0 = Game.now()

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var t := Game.now() - t0
		var s := size
		# vignette: smooth darker bands top and bottom so text always reads
		var dk := Color(0.05, 0.03, 0.12, 0.5)
		var clr := Color(0.05, 0.03, 0.12, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y * 0.3), Vector2(0, s.y * 0.3)]), PackedColorArray([dk, dk, clr, clr]))
		var dk2 := Color(0.05, 0.03, 0.12, 0.7)
		draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([clr, clr, dk2, dk2]))
		logo_a = clampf((t - 0.6) / 1.6, 0.0, 1.0)
		if logo_a <= 0.0:
			return
		var a := ease(logo_a, 0.6)
		var cx := s.x * 0.5
		var cy := s.y * 0.25 + sin(t * 0.9) * 4.0 + (1.0 - a) * 30.0
		var f := UI.font_title()
		# wind swirls behind the wordmark
		for j in 3:
			var rr := 190.0 + j * 28.0
			var a0 := t * (0.25 + j * 0.07) + j * 2.0
			draw_arc(Vector2(cx, cy - 10.0), rr, a0, a0 + 2.2, 40, Color(1, 0.93, 0.75, 0.18 * a), 6.0 - j, true)
		# sail emblem
		var sc := Vector2(cx, cy - 118.0)
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-8, -52), sc + Vector2(46, 24), sc + Vector2(-8, 24)]), Color(UI.INK, a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-4, -44), sc + Vector2(38, 19), sc + Vector2(-4, 19)]), Color(Color("fff7e0"), a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-14, -40), sc + Vector2(-44, 24), sc + Vector2(-14, 24)]), Color(UI.INK, a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-12, -32), sc + Vector2(-37, 19), sc + Vector2(-12, 19)]), Color(Color("ffb35c"), a))
		draw_line(sc + Vector2(-50, 30), sc + Vector2(54, 30), Color(UI.INK, a), 11.0)
		draw_line(sc + Vector2(-46, 30), sc + Vector2(50, 30), Color(Color("c8843a"), a), 5.0)
		# "GOOBER": chunky letters, each bobbing and tilting on its own beat
		var big := 136
		var word := "GOOBER"
		var cols: Array = [Color("ffd23f"), Color("ff9a5c"), Color("ffd23f"), Color("7ee0c0"), Color("ffd23f"), Color("ff9a5c")]
		var gap := 6.0
		var ww := -gap
		for i in word.length():
			ww += f.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + gap
		var x := cx - ww * 0.5
		for i in word.length():
			var ch := word[i]
			var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			var bob := sin(t * 2.2 + i * 0.9) * 6.0 * a
			var tilt := sin(t * 1.6 + i * 1.3) * 0.06
			draw_set_transform(Vector2(x + cw * 0.5, cy + 40.0 + bob), tilt, Vector2.ONE)
			var lp := Vector2(-cw * 0.5, 0)
			draw_string_outline(f, lp + Vector2(0, 10), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 28, Color(0.1, 0.05, 0.2, 0.5 * a))
			draw_string_outline(f, lp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 24, Color(UI.INK, a))
			draw_string(f, lp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(cols[i % cols.size()], a))
			x += cw + gap
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# "LAGOON": a second chunky line riding a little wave
		var sub := "LAGOON"
		var fs2 := 76
		var w2 := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var p2 := Vector2(cx - w2 * 0.5, cy + 124.0)
		var wave := PackedVector2Array()
		for i in 33:
			var wx := cx - w2 * 0.62 + w2 * 1.24 * i / 32.0
			wave.append(Vector2(wx, p2.y + 22.0 + sin(i * 0.8 - t * 3.0) * 5.0))
		draw_polyline(wave, Color(UI.INK, a), 13.0, true)
		draw_polyline(wave, Color(Color("5fd0f0"), a), 6.0, true)
		draw_string_outline(f, p2 + Vector2(0, 7), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 20, Color(0.1, 0.05, 0.2, 0.5 * a))
		draw_string_outline(f, p2, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 17, Color(UI.INK, a))
		draw_string(f, p2, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(Color("8fe6ff"), a))
		var tag := ""   # tagline left blank (user choice)
		var f2 := UI.font_regular()
		var w3 := f2.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string_outline(f2, Vector2(cx - w3 * 0.5, cy + 176.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(UI.INK, a * 0.9))
		draw_string(f2, Vector2(cx - w3 * 0.5, cy + 176.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(UI.SKY, a))


## Heart-piece style Health Gem made of 4 quarter shards; `pieces` = 0..3 (4 = full).
class ShardGem extends Control:
	var pieces := 0

	func _draw() -> void:
		var c := size * 0.5
		var h := minf(size.x, size.y) * 0.46
		var top := c + Vector2(0, -h)
		var rgt := c + Vector2(h * 0.78, 0)
		var bot := c + Vector2(0, h)
		var lft := c + Vector2(-h * 0.78, 0)
		draw_colored_polygon(UI.gem_points(c, h + 4.0), UI.INK)
		draw_colored_polygon(UI.gem_points(c, h), Color(0.22, 0.12, 0.2))
		var quads := [[top, rgt], [rgt, bot], [bot, lft], [lft, top]]
		for i in 4:
			if i < pieces:
				var q: Array = quads[i]
				draw_colored_polygon(PackedVector2Array([c, q[0], q[1]]), Color("ff2d55") if i % 2 == 0 else Color("e01e48"))
		draw_line(top, bot, UI.INK, 2.5)
		draw_line(lft, rgt, UI.INK, 2.5)


## Text with inline button glyphs: "Hold {aim} to aim" draws a real L2 / RMB icon.
## Wraps to `max_w`; sets its own minimum height. `center` centres each line.
class GlyphText extends Control:
	var text := ""
	var fs := 20
	var max_w := 360.0
	var color := Color.WHITE
	var center := false
	var outline := 5
	var backing := false    # TV pass: solid rounded panel behind the text (toasts)
	const ACTIONS := ["interact", "jump", "roll", "attack", "item", "aim", "fire", "sprint", "menu", "map", "recenter", "lock_on", "move", "camera", "confirm", "cancel", "tab_prev", "tab_next", "nav", "skip", "crouch", "nozzle", "spout", "item_prev", "item_next"]

	func set_text(t: String) -> void:
		text = t
		_layout(true)
		queue_redraw()

	func _process(_d: float) -> void:
		if visible and text != "":
			queue_redraw()

	## Returns [[kind ("w"/"g"), value, x, y], ...] and sets minimum size.
	func _layout(apply: bool) -> Array:
		var f := UI.font()
		var gh := fs * 1.45
		var line_h := gh + 6.0
		var out: Array = []
		var line: Array = []
		var x := 0.0
		var y := line_h * 0.5
		var space := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		for para in text.split("\n"):
			for raw in para.split(" ", false):
				var parts: Array = []     # [kind, val, w]
				var tok: String = raw
				# split "({aim})," into "(", glyph, "),"; several glyphs per token are fine
				var rest := tok
				while rest != "":
					var o := rest.find("{")
					var k := rest.find("}", o + 1) if o >= 0 else -1
					if o >= 0 and k > o + 1 and rest.substr(o + 1, k - o - 1) in ACTIONS:
						if o > 0:
							var pre := rest.substr(0, o)
							parts.append(["w", pre, f.get_string_size(pre, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x])
						var act := rest.substr(o + 1, k - o - 1)
						parts.append(["g", act, UI.glyph_width(act, gh) + 2.0])
						rest = rest.substr(k + 1)
					else:
						parts.append(["w", rest, f.get_string_size(rest, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x])
						rest = ""
				var w := 0.0
				for pp in parts:
					w += float(pp[2])
				if x > 0.0 and x + w > max_w:
					_flush(line, out, x - space)
					line = []
					x = 0.0
					y += line_h
				for pp in parts:
					line.append([pp[0], pp[1], x, y])
					x += float(pp[2])
				x += space
			_flush(line, out, x - space)
			line = []
			x = 0.0
			y += line_h
		if apply:
			custom_minimum_size = Vector2(max_w, maxf(y - line_h * 0.5, 0.0))
		return out

	func _flush(line: Array, out: Array, w: float) -> void:
		var off := (max_w - w) * 0.5 if center else 0.0
		for it in line:
			it[2] = float(it[2]) + off
			out.append(it)

	func _draw() -> void:
		var f := UI.font()
		var gh := fs * 1.45
		var items := _layout(false)
		if backing and not items.is_empty():
			var x0 := INF
			var x1 := -INF
			var y0 := INF
			var y1 := -INF
			for it in items:
				var w: float = (UI.glyph_width(str(it[1]), gh) + 2.0) if it[0] == "g" else f.get_string_size(str(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				x0 = minf(x0, float(it[2]))
				x1 = maxf(x1, float(it[2]) + w)
				y0 = minf(y0, float(it[3]))
				y1 = maxf(y1, float(it[3]))
			UI.draw_backing(self, Rect2(x0 - 26.0, y0 - gh * 0.5 - 10.0, x1 - x0 + 52.0, y1 - y0 + gh + 20.0))
		for it in items:
			if it[0] == "g":
				UI.draw_glyph(self, str(it[1]), Vector2(float(it[2]), float(it[3])), gh)
			else:
				UI.draw_text(self, f, Vector2(float(it[2]), float(it[3]) + f.get_ascent(fs) * 0.5 - 2.0), str(it[1]), fs, color, outline)


## Spinning icon in the item-get ribbon: an item, a Gem Shard or a full Gem.
class FanfareIcon extends Control:
	var kind := ""        # "item" | "shard" | "gem" | ""
	var id := ""
	var pieces := 0

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		if kind == "":
			return
		var c := size * 0.5
		var t := Game.now()
		var r := minf(size.x, size.y) * 0.5
		for i in 8:
			var a := t * 0.8 + i * TAU / 8.0
			draw_line(c + Vector2.from_angle(a) * r * 0.55, c + Vector2.from_angle(a) * r * 1.0, Color(1, 0.9, 0.5, 0.35), 4.0)
		draw_circle(c, r * 0.62, UI.INK)
		draw_circle(c, r * 0.56, Color("2a3a6a"))
		var sx := cos(t * 2.2)
		draw_set_transform(c, 0.0, Vector2(maxf(absf(sx), 0.2), 1.0))
		match kind:
			"item":
				UI.draw_item_icon(self, id, Vector2.ZERO, r * 0.5)
			"gem", "shard":
				var h := r * 0.42
				draw_colored_polygon(UI.gem_points(Vector2.ZERO, h + 3.0), UI.INK)
				draw_colored_polygon(UI.gem_points(Vector2.ZERO, h), Color(0.22, 0.12, 0.2))
				var top := Vector2(0, -h)
				var rgt := Vector2(h * 0.78, 0)
				var bot := Vector2(0, h)
				var lft := Vector2(-h * 0.78, 0)
				var quads := [[top, rgt], [rgt, bot], [bot, lft], [lft, top]]
				var n := 4 if kind == "gem" else pieces
				for i in 4:
					if i < n:
						var q: Array = quads[i]
						draw_colored_polygon(PackedVector2Array([Vector2.ZERO, q[0], q[1]]), Color("ff2d55") if i % 2 == 0 else Color("e01e48"))
				if kind == "shard":
					draw_line(top, bot, UI.INK, 2.0)
					draw_line(lft, rgt, UI.INK, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Wind compass (always) + sailing gauge (in the boat): N-up compass with the
## wind arrow and strength swirls, Old Rudder's heading, speed and tailwind bars.
## Glows gold while the boat runs with the wind.
class SailGauge extends Control:
	var alpha := 0.0
	var boat_k := 0.0
	var wang := 0.0          # smoothed wind angle (screen space, N up)
	var wstr := 0.0
	var has_w := false
	var swing := 0.0         # flashes when the wind changes direction

	static func wind() -> Vector3:
		## x, y = world XZ direction the wind blows toward; z = strength 0..1
		if not ("wind_dir" in Game):
			return Vector3.ZERO
		var d = Game.get("wind_dir")
		var st = Game.get("wind_strength") if "wind_strength" in Game else 1.0
		if not (d is Vector2) or (d as Vector2).length() < 0.01:
			return Vector3.ZERO
		var v := (d as Vector2).normalized()
		return Vector3(v.x, v.y, clampf(float(st), 0.0, 1.0))

	func _process(delta: float) -> void:
		var p = Game.player
		var pv: bool = p != null and is_instance_valid(p)
		var on: bool = pv and p.in_boat and Game.boat != null
		var wv := wind()
		var has_wind := wv != Vector3.ZERO
		if has_wind:
			var target := atan2(wv.y, wv.x)
			if not has_w:
				wang = target
				has_w = true
			var diff := absf(angle_difference(wang, target))
			if diff > 0.35:
				swing = 1.0
			wang = lerp_angle(wang, target, 1.0 - exp(-3.5 * delta))
			wstr = lerpf(wstr, wv.z, 1.0 - exp(-3.0 * delta))
		swing = maxf(0.0, swing - delta * 1.2)
		alpha = move_toward(alpha, 1.0 if (on or (pv and has_wind)) else 0.0, delta * 4.0)
		boat_k = move_toward(boat_k, 1.0 if on else 0.0, delta * 4.0)
		if alpha > 0.0:
			queue_redraw()

	func _draw() -> void:
		if alpha <= 0.01:
			return
		var b = Game.boat if Game.boat != null and is_instance_valid(Game.boat) else null
		var a := alpha * (0.75 + 0.25 * boat_k)
		var full := minf(size.x, size.y) * 0.5 - 8.0
		var r := lerpf(full * 0.72, full, boat_k)
		var c := Vector2(full + 8.0, size.y - r - 8.0)
		var w := wind()
		var wdir := Vector2.from_angle(wang)
		w.z = wstr
		var t := Game.now()
		# downwind glow: boat heading lines up with the wind
		var down := 0.0
		if b != null and boat_k > 0.0 and w != Vector3.ZERO:
			var hd := Vector2(sin(float(b.rotation.y)), cos(float(b.rotation.y)))
			down = clampf((hd.dot(wdir) - 0.55) / 0.35, 0.0, 1.0) * boat_k * clampf(absf(float(b.speed)) / 6.0, 0.0, 1.0)
		if down > 0.0:
			draw_circle(c, r + 12.0 + sin(t * 6.0) * 2.0, Color(1.0, 0.85, 0.3, 0.35 * down * a))
		if swing > 0.0:
			draw_arc(c, r + 10.0 + (1.0 - swing) * 14.0, 0, TAU, 48, Color(0.37, 0.72, 1.0, swing * a), 4.0, true)
		draw_circle(c, r + 6.0, Color(UI.INK, 0.85 * a))
		draw_circle(c, r, Color(Color("e9d9ae"), a))
		draw_arc(c, r - 4.0, 0, TAU, 48, Color(Color("ffd23f") if down > 0.5 else Color("7a4a24"), a), 3.0, true)
		var f := UI.font()
		for d in [["N", -PI * 0.5], ["E", 0.0], ["S", PI * 0.5], ["W", PI]]:
			var pos: Vector2 = c + Vector2.from_angle(float(d[1])) * (r - 13.0)
			draw_string(f, pos + Vector2(-5, 5), str(d[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13 if boat_k < 0.5 else 15, Color(Color("1d2540") if d[0] != "N" else Color("c02a20"), a))
		# wind arrow (blue, through the centre) + strength swirls at its tail
		if w != Vector3.ZERO:
			var side := Vector2(wdir.y, -wdir.x)
			var tip := c + wdir * (r - 20.0)
			var tail := c - wdir * (r - 22.0)
			draw_line(tail, tip - wdir * 8.0, Color(UI.INK, a), 9.0)
			draw_line(tail, tip - wdir * 8.0, Color(Color("5fb8ff"), a), 5.0)
			var head := PackedVector2Array([tip + wdir * 4.0, tip - wdir * 12.0 + side * 10.0, tip - wdir * 12.0 - side * 10.0])
			draw_colored_polygon(PackedVector2Array([tip + wdir * 7.0, tip - wdir * 14.0 + side * 13.0, tip - wdir * 14.0 - side * 13.0]), Color(UI.INK, a))
			draw_colored_polygon(head, Color(Color("5fb8ff"), a))
			var n := int(ceil(w.z * 3.0))
			for i in n:
				var sc := tail + side * ((i - (n - 1) * 0.5) * 9.0) - wdir * 6.0
				var a0 := wdir.angle() + PI * 0.5 + fmod(t * 3.0 + i, TAU) * 0.0
				draw_arc(sc, 5.0, a0, a0 + PI * 1.4, 10, Color(Color("5fb8ff"), a), 2.5, true)
		# boat heading (red) while sailing
		if b != null and boat_k > 0.01:
			var yaw: float = b.rotation.y
			var dir := Vector2(sin(yaw), cos(yaw))
			var sd := Vector2(dir.y, -dir.x)
			var tp := c + dir * (r - 30.0)
			var pts := PackedVector2Array([tp, c - dir * 9.0 + sd * 8.0, c - dir * 3.0, c - dir * 9.0 - sd * 8.0])
			draw_colored_polygon(pts, Color(Color("e0453a"), a * boat_k))
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, Color(UI.INK, a * boat_k), 2.0, true)
		draw_circle(c, 4.0, Color(UI.INK, a))
		if b == null or boat_k <= 0.01:
			return
		# speed + tailwind bars to the right
		var ab := a * boat_k
		var x0 := c.x + r + 16.0
		var max_spd: float = (16.0 + Game.sail_level * 5.0) * (float(b.upgrade_speed_mult()) if b.has_method("upgrade_speed_mult") else 1.0)
		var spd := clampf(absf(float(b.speed)) / (max_spd * 1.35), 0.0, 1.0)
		var boost := clampf(float(b.get("boost")) if b.get("boost") != null else 0.0, 0.0, 1.0)
		var bw := size.x - x0 - 6.0
		UI.draw_text(self, f, Vector2(x0, c.y - 17.0), "SPEED", 19, Color(UI.SKY, ab), 6)
		_bar(Rect2(x0, c.y - 10.0, bw, 12.0), spd, Color(Color("9ad7f5"), ab), ab)
		var bc := Color("ffd23f") if boost < 0.99 else Color("fff3a0").lerp(Color("ffd23f"), 0.5 + 0.5 * sin(t * 10.0))
		UI.draw_text(self, f, Vector2(x0, c.y + 23.0), "TAILWIND" if down < 0.5 else "WITH THE WIND!", 19, Color(UI.GOLD, ab), 6)
		_bar(Rect2(x0, c.y + 30.0, bw, 12.0), maxf(boost, down), Color(bc, ab), ab)

	func _bar(rc: Rect2, k: float, col: Color, a: float) -> void:
		draw_rect(rc.grow(3.0), Color(UI.INK, 0.85 * a))
		draw_rect(rc, Color(0.2, 0.22, 0.32, a))
		draw_rect(Rect2(rc.position, Vector2(rc.size.x * k, rc.size.y)), col)
