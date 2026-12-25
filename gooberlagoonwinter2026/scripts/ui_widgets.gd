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


## Sea chart: ONE chart that grows with the world. Its extent is worked out
## from the built islands (Game.island_names; the secret row once it's open):
## the bounding box of those squares, with every square of a row >= 0 inside it
## drawn as sea, so empty rows below the last built island never show.
## It opens zoomed on where you are. A compass-needle pointer snaps square to
## square (left stick / D-pad, via drive()); a label beside it names the main
## islands in the hovered square plus its chart code ("B7"). The right stick
## pans, L2 / R2 zoom, and the view follows the pointer near the edges.
## △ (keyboard C) "Find me" snaps the view and pointer back to your square.
## When the goal star or "you" is panned out of the window, a small arrow at
## the window's edge points toward it.
## `embedded` = drawn inside the pause menu (no dimmer / close hint).
## MARKER HOOK (for other systems, e.g. a quest's icons): put any node in the
## group "chart_marker" and give it `func chart_markers() -> Array` returning
## Dictionaries: {"pos": Vector3 world position (required),
##   "label": String (optional: added to the hover label when the pointer is on
##            that square, e.g. "Stranded veggies!"),
##   "color": Color (optional dot colour, default orange),
##   "draw": Callable(ci: CanvasItem, at: Vector2, cell: float) (optional:
##           draws your own icon instead of the dot; `at` = its spot on the chart)}.
## Return only what the player may see (spoilers are the provider's call). The
## chart asks when it opens / moves and once a second, so it's cheap.
## Older hooks still work: draw_chart(ci, o, cell) helpers use ci.on_sheet(w)
## and ci._w2m(w, o, cell).
## Perf: the squares are drawn by MapPane, which only redraws when the view
## moves (or once a second); MapTop (pointer, label, pulsing marks, edge
## arrows, the beegee sparkle and the Orrery swirl) is cheap and redraws every
## frame.
class MapView extends Control:
	var font: Font
	var embedded := false
	var cursor := Vector2i(0, 4)       # the hovered square
	var zoom := 120.0                  # px per square
	var view := Vector2(2.5, 2.5)      # chart point (in squares) at the window's middle
	var view_goal := Vector2(2.5, 2.5) # where `view` eases to (pointer follow)
	var win := Rect2()                 # the chart window (MapPane) inside this control
	var pane: Control
	var top: Control
	var _ext := Rect2i(0, 0, 5, 5)     # bounding box of the built squares
	var _cells := {}                   # Vector2i -> true: every square drawn on the chart
	var _cur := Vector2(0.5, 4.5)      # pointer centre (squares), eased toward the cursor
	var _need_open := true
	var _drawn := Vector3.INF          # view + zoom the pane last drew
	var _tick := 0.0
	var _live_cells: Array = []        # squares with a small animated mark (the beegee sparkle)
	var _c_held := false               # keyboard C ("Find me") was down last frame
	var edge_arrows: Array = []        # (tests) what got an edge arrow last frame: "goal" / "you"

	const PAN_SPEED := 6.0             # squares per second at full stick
	const MAX_ZOOM := 230.0
	const CHART_ALL_EXPLORED := true   # entire archipelago starts revealed & readable
	const NORTH_ICS := [Color("2fa3a0"), Color("ff8ad8"), Color("7a3fa0")]   # the secret row B0..D0

	func _cell_seen(c: Vector2i) -> bool:
		return CHART_ALL_EXPLORED or Game.visited.has(c)

	func _init() -> void:
		pane = MapPane.new()
		pane.mv = self
		pane.clip_contents = true
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pane)
		top = MapTop.new()
		top.mv = self
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.add_child(top)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
			_need_open = true
		elif what == NOTIFICATION_RESIZED:
			_layout()
			if not _need_open:
				view = _clamp_view(view, zoom)
				view_goal = _clamp_view(view_goal, zoom)

	# ------------------------------------------------------------ extent

	## Squares that hold a built island (the secret row only once it's open).
	static func built_cells() -> Array:
		var out: Array = []
		var north: bool = Game.flag("north_front_open")
		for k in Game.island_names.keys():
			var c: Vector2i = k
			if c.y < 0 and not north:
				continue
			out.append(c)
		return out

	func refresh_extent() -> void:
		_cells.clear()
		var built: Array = built_cells()
		if built.is_empty():
			built = [Vector2i(0, 0)]
		var lo: Vector2i = built[0]
		var hi: Vector2i = built[0]
		for k in built:
			var c: Vector2i = k
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
			_cells[c] = true
		_ext = Rect2i(lo, hi - lo + Vector2i.ONE)
		_live_cells.clear()
		for k in built:
			if str(Game.island_kinds.get(k, "")) == "beegee":
				_live_cells.append(k)
		for y in range(maxi(lo.y, 0), hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				_cells[Vector2i(x, y)] = true

	func extent() -> Rect2i:
		if _cells.is_empty():
			refresh_extent()
		return _ext

	func chart_cells() -> Array:
		if _cells.is_empty():
			refresh_extent()
		return _cells.keys()

	func on_chart(c: Vector2i) -> bool:
		if _cells.is_empty():
			refresh_extent()
		return _cells.has(c)

	## Is this world point on the chart? (the draw_chart helpers ask too)
	func on_sheet(w: Vector3) -> bool:
		return on_chart(Game.cell_of(w))

	func nearest_cell(c: Vector2i) -> Vector2i:
		if on_chart(c):
			return c
		var best := c
		var bd := INF
		for k in _cells:
			var d := Vector2(k - c).length_squared()
			if d < bd:
				bd = d
				best = k
		return best

	static func chart_code(c: Vector2i) -> String:
		return "%s%d" % [String.chr(65 + c.x) if c.x >= 0 else "?", c.y + 1]

	## What the hover label says about a square: its chart code, the names of
	## its main islands, and what activities live there.
	func cell_info(c: Vector2i) -> Dictionary:
		var names := PackedStringArray()
		var kind: String = Game.island_kinds.get(c, "small")
		var seen: bool = _cell_seen(c)
		if not Game.island_names.has(c):
			names.append("Open sea" if seen else "???")
		elif seen or kind in CUSTOM_KINDS:
			for s in str(Game.island_names[c]).split(" & "):
				names.append(s)
		else:
			names.append("???")
		for ex in EXTRA_MARKS:   # hand-placed islets the chart always names
			var n: Node3D = _extra_node(str(ex[1]))
			if n != null and Game.cell_of(n.global_position) == c:
				names.append(str(ex[0]))
		var extra := PackedStringArray()
		for m in chart_markers():
			if Game.cell_of(m["pos"]) == c and str(m.get("label", "")) != "":
				extra.append(str(m["label"]))
		var acts := PackedStringArray()
		if seen:
			var Act = load("res://scripts/activities.gd")
			for nm in names:
				for row in Act.of(nm):
					if acts.size() < 4:
						var k := str(row[1])
						var mark := "✓ " if (k != "" and Act.done(k)) else "• "
						acts.append(mark + str(row[0]))
		return {"code": chart_code(c), "names": names, "marks": extra, "acts": acts}

	## Every marker from the "chart_marker" group (see MARKER HOOK above).
	func chart_markers() -> Array:
		var out: Array = []
		if not is_inside_tree():
			return out
		for n in get_tree().get_nodes_in_group("chart_marker"):
			if not is_instance_valid(n) or not n.has_method("chart_markers"):
				continue
			for m in n.call("chart_markers"):
				if m is Dictionary and (m as Dictionary).get("pos") is Vector3:
					out.append(m)
		return out

	# ------------------------------------------------------------ view

	func _layout() -> void:
		if embedded:
			win = Rect2(6.0, 4.0, maxf(size.x - 124.0, 100.0), maxf(size.y - 78.0, 100.0))
		else:
			win = Rect2(150.0, 96.0, maxf(size.x - 300.0, 100.0), maxf(size.y - 232.0, 100.0))
		pane.position = win.position
		pane.size = win.size
		top.position = Vector2.ZERO
		top.size = win.size
		queue_redraw()

	func min_zoom() -> float:
		var e := extent()
		return minf(MAX_ZOOM, minf(win.size.x / (e.size.x + 0.55), win.size.y / (e.size.y + 0.55)))

	func default_zoom() -> float:
		return min_zoom()

	func _clamp_view(v: Vector2, z: float) -> Vector2:
		var half := win.size / (2.0 * z)
		var e := Rect2(Vector2(extent().position), Vector2(_ext.size)).grow(0.3)
		var out := v
		for ax in 2:
			if e.size[ax] <= half[ax] * 2.0:
				out[ax] = e.get_center()[ax]
			else:
				out[ax] = clampf(v[ax], e.position[ax] + half[ax], e.end[ax] - half[ax])
		return out

	## The part of the chart in the window, in squares (where the view is heading).
	func view_rect() -> Rect2:
		var half := win.size / (2.0 * zoom)
		return Rect2(view_goal - half, half * 2.0)

	## Is the whole square inside the window (at the view's goal)?
	func cell_in_view(c: Vector2i) -> bool:
		return view_rect().grow(0.001).encloses(Rect2(Vector2(c), Vector2.ONE))

	## Open zoomed out to show the entire archipelago at once, with the pointer
	## resting on the player's current square.
	func open_here() -> void:
		_need_open = false
		_layout()
		refresh_extent()
		var c := Vector2i(0, 4)
		var p = Game.player
		if p != null and is_instance_valid(p):
			c = Game.cell_of(p.global_position)
		cursor = nearest_cell(c)
		zoom = default_zoom()
		var e := extent()
		var full_center := Vector2(e.position) + Vector2(e.size) * 0.5
		view = _clamp_view(full_center, zoom)
		view_goal = view
		_cur = Vector2(cursor) + Vector2(0.5, 0.5)
		_drawn = Vector3.INF
		queue_redraw()

	## "Find me": the pointer and the view snap back to the player's square
	## (the zoom stays as it is).
	func recentre() -> void:
		var c := cursor
		var p = Game.player
		if p != null and is_instance_valid(p):
			c = Game.cell_of(p.global_position)
		cursor = nearest_cell(c)
		view_goal = _clamp_view(Vector2(cursor) + Vector2(0.5, 0.5), zoom)
		view = view_goal
		_cur = Vector2(cursor) + Vector2(0.5, 0.5)

	## Keep the cursor's square (plus a little room) in the window.
	func _follow() -> void:
		var half := win.size / (2.0 * zoom)
		var m := 0.55
		var c := Vector2(cursor)
		for ax in 2:
			var lo: float = c[ax] + 1.0 + m - half[ax]
			var hi: float = c[ax] - m + half[ax]
			if lo > hi:
				view_goal[ax] = c[ax] + 0.5
			else:
				view_goal[ax] = clampf(view_goal[ax], lo, hi)
		view_goal = _clamp_view(view_goal, zoom)

	## Step the pointer one square (skipping gaps in the chart's outline).
	func move_cursor(d: Vector2i) -> bool:
		var e := extent()
		var n := cursor
		for i in maxi(e.size.x, e.size.y):
			n += d
			if not e.has_point(n):
				return false
			if _cells.has(n):
				cursor = n
				_follow()
				return true
		return false

	func pan_by(dv: Vector2) -> void:
		view_goal = _clamp_view(view_goal + dv, zoom)
		view = _clamp_view(view + dv, zoom)
		# the pointer stays on screen: hop it to the nearest square in view
		if not cell_in_view(cursor):
			var vr := view_rect()
			var best := cursor
			var bd := INF
			for k in _cells:
				var kc: Vector2i = k
				if not cell_in_view(kc):
					continue
				var d := (Vector2(kc) + Vector2(0.5, 0.5)).distance_squared_to(vr.get_center())
				d = minf(d, (Vector2(kc) - Vector2(cursor)).length_squared())
				if d < bd:
					bd = d
					best = kc
			cursor = best

	## Zoom by factor `f`, keeping the pointer where it is on screen.
	func zoom_by(f: float) -> void:
		var nz := clampf(zoom * f, min_zoom(), MAX_ZOOM)
		if is_equal_approx(nz, zoom):
			return
		var anchor := Vector2(cursor) + Vector2(0.5, 0.5)
		var s := (anchor - view) * zoom
		zoom = nz
		view = _clamp_view(anchor - s / nz, nz)
		view_goal = view
		_follow()

	## hud.gd calls this every frame the chart has the controls.
	func drive(h) -> void:
		if _need_open:
			open_here()
		var dt := get_process_delta_time()
		var dx := 0
		var dy := 0
		if h._navp("nav_left"):
			dx = -1
		elif h._navp("nav_right"):
			dx = 1
		if h._navp("nav_up"):
			dy = -1
		elif h._navp("nav_down"):
			dy = 1
		var moved := false
		if dx != 0:
			moved = move_cursor(Vector2i(dx, 0))
		if dy != 0:
			moved = move_cursor(Vector2i(0, dy)) or moved
		if moved:
			UI.play_ui("move")
		var c_down := Input.is_key_pressed(KEY_C)
		if Game.pressed("interact") or (c_down and not _c_held):
			recentre()
			UI.play_ui("move")
		_c_held = c_down
		var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
		# the arrow keys are nav keys too: on a keyboard they only move the pointer
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT):
			stick.x = 0.0
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN):
			stick.y = 0.0
		if stick.length() > 0.15:
			pan_by(stick * PAN_SPEED * dt)
		var zi := Input.get_action_strength("fire") - Input.get_action_strength("aim")
		if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
			zi += 1.0
		if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
			zi -= 1.0
		if absf(zi) > 0.1:
			zoom_by(exp(zi * 1.8 * dt))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if _need_open and size.x > 1.0:
			open_here()
		view = view.lerp(view_goal, 1.0 - exp(-10.0 * delta))
		if view.distance_to(view_goal) < 0.002:
			view = view_goal
		var goal := Vector2(cursor) + Vector2(0.5, 0.5)
		_cur = _cur.lerp(goal, 1.0 - exp(-18.0 * delta))
		if _cur.distance_to(goal) < 0.002:
			_cur = goal
		_tick += delta
		var key := Vector3(view.x, view.y, zoom)
		if key != _drawn or _tick > 1.0:
			if _tick > 1.0:
				_tick = 0.0
				refresh_extent()
				queue_redraw()
			_drawn = key
			pane.queue_redraw()
		top.queue_redraw()

	## Pane-local position of A1's top-left corner (cell (0,0)), for world positions.
	func origin() -> Vector2:
		return win.size * 0.5 - view * zoom

	# ------------------------------------------------------------ drawing: frame (this control)

	func _draw() -> void:
		if font == null:
			font = UI.font()
		if win.size.x < 2.0:
			_layout()
		var ink := Color("fff7e0") if not embedded else UI.CREAM
		if not embedded:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
			UI.draw_text(self, UI.font_title(), Vector2(0.0, 62.0), "SEA CHART", 42, Color("fff7e0"), 8, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_wind_arrow(Vector2(win.end.x + (70.0 if not embedded else 58.0), win.position.y + 40.0))
		var legend := "▲ you    ★ objective    ◯ open Keep    ✓ cleared    ◆ Wind Sigil    ● horse    · landmark"
		draw_string(font, Vector2(0.0, win.end.y + (34.0 if not embedded else 26.0)), legend, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, ink)
		_hint_row(win.end.y + (80.0 if not embedded else 56.0), 30.0 if not embedded else 24.0)

	## The tiny control hint (and "close" on the full-screen chart).
	func _hint_row(y: float, gh: float) -> void:
		var fs := int(gh * 0.66)
		var items: Array = hint_items(Game.using_pad)
		for pass_i in 2:
			var x := 0.0
			if pass_i == 1:
				x = (size.x - _hint_w) * 0.5
			for it in items:
				var a: String = it[0]
				var t: String = it[1]
				if a != "":
					if pass_i == 1:
						UI.draw_glyph(self, a, Vector2(x, y), gh)
					x += UI.glyph_width(a, gh) + 6.0
				if t != "":
					if pass_i == 1:
						UI.draw_text(self, font, Vector2(x, y + fs * 0.36), t, fs, Color.WHITE, 5)
					x += font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 26.0
			if pass_i == 0:
				_hint_w = x - 26.0

	var _hint_w := 0.0

	## The hint row's [action glyph, text] items.
	func hint_items(pad: bool) -> Array:
		var items: Array = []
		if pad:
			items = [["move", "Point"], ["camera", "Pan"], ["aim", ""], ["fire", "Zoom"], ["interact", "Find me"]]
		else:
			items = [["nav", "Point"], ["", "- / =  Zoom"], ["", "C  Find me"]]
		if not embedded:
			items.append(["map", "Close"])
		return items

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

	# ------------------------------------------------------------ drawing: the squares (MapPane)

	func _draw_pane(ci: Control) -> void:
		if font == null:
			font = UI.font()
		if _cells.is_empty():
			refresh_extent()
		var cell := zoom
		var o := origin()
		var screen := Rect2(Vector2.ZERO, win.size).grow(cell + 24.0)
		var vis: Array = []
		for k in _cells:
			var kc: Vector2i = k
			if screen.has_point(o + (Vector2(kc) + Vector2(0.5, 0.5)) * cell):
				vis.append(kc)
		# the parchment frame: the union of the chart's squares
		for kc in vis:
			ci.draw_rect(Rect2(o + Vector2(kc) * cell - Vector2(18, 18), Vector2(cell + 36.0, cell + 36.0)), Color("7a4a24"))
		for kc in vis:
			ci.draw_rect(Rect2(o + Vector2(kc) * cell - Vector2(12, 12), Vector2(cell + 24.0, cell + 24.0)), Color("e9d9ae"))
		for kc in vis:
			_draw_cell(ci, kc, Rect2(o + Vector2(kc) * cell, Vector2(cell, cell)), cell)
		# ink outline along the chart's outer edge
		var navy := Color("1d2540")
		for kc in vis:
			var r := Rect2(o + Vector2(kc) * cell, Vector2(cell, cell))
			if not _cells.has(kc + Vector2i(0, -1)):
				ci.draw_line(r.position, Vector2(r.end.x, r.position.y), navy, 3.0)
			if not _cells.has(kc + Vector2i(0, 1)):
				ci.draw_line(Vector2(r.position.x, r.end.y), r.end, navy, 3.0)
			if not _cells.has(kc + Vector2i(-1, 0)):
				ci.draw_line(r.position, Vector2(r.position.x, r.end.y), navy, 3.0)
			if not _cells.has(kc + Vector2i(1, 0)):
				ci.draw_line(Vector2(r.end.x, r.position.y), r.end, navy, 3.0)
		_keeps(ci, o, cell)
		_landmarks(ci, o, cell)
		if Game.flag("citadel_risen") and on_sheet(Game.hud.CITADEL_POS):
			var cp := _w2m(Game.hud.CITADEL_POS, o, cell)
			var s := cell * 0.2
			ci.draw_colored_polygon(PackedVector2Array([cp + Vector2(-s, s * 0.6), cp + Vector2(-s * 0.5, -s * 0.4), cp + Vector2(0, -s * 1.3), cp + Vector2(s * 0.5, -s * 0.4), cp + Vector2(s, s * 0.6)]), Color("2a1640"))
			ci.draw_arc(cp, s * 1.3, 0, TAU, 32, Color("c070ff"), 3.0)
			ci.draw_string(font, cp + Vector2(-cell * 0.5, s * 1.3 + 14), "Gloam Citadel", HORIZONTAL_ALIGNMENT_CENTER, cell, 13, Color("2a1640"))
		if Game.horse_with != "":
			for h in get_tree().get_nodes_in_group("horse"):
				if str(h.get("id")) == Game.horse_with and h is Node3D:
					if not on_sheet((h as Node3D).global_position):
						break
					var hp := _w2m((h as Node3D).global_position, o, cell)
					ci.draw_circle(hp, 9.0, navy)
					ci.draw_circle(hp, 7.0, Color("c8843a"))
					ci.draw_string(font, hp + Vector2(-30, -12), "Horse", HORIZONTAL_ALIGNMENT_CENTER, 60, 13, navy)
					break
		load("res://scripts/ship_upgrades.gd").draw_chart(ci, o, cell)   # Crow's Nest: chests
		load("res://scripts/dungeon_orrery.gd").draw_chart(ci, o, cell)   # the Moonwell Orrery whirlpool (dungeon2 agent)
		load("res://scripts/activities.gd").draw_chart(ci, o, cell)   # UX agent: activity badges on visited islands
		for m in chart_markers():   # the MARKER HOOK
			var wpos: Vector3 = m["pos"]
			if not on_sheet(wpos):
				continue
			var at := _w2m(wpos, o, cell)
			var dc = m.get("draw")
			if dc is Callable and (dc as Callable).is_valid():
				(dc as Callable).call(ci, at, cell)
			else:
				ci.draw_circle(at, 9.0, navy)
				ci.draw_circle(at, 6.5, m.get("color", Color("ff9a3c")))

	func _gui_input(event: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if event is InputEventMouseMotion:
			var lp: Vector2 = event.position - win.position
			if Rect2(Vector2.ZERO, win.size).has_point(lp):
				var sq := Vector2i(floori((lp.x - origin().x) / zoom), floori((lp.y - origin().y) / zoom))
				if _cells.has(sq) and sq != cursor:
					cursor = sq
					top.queue_redraw()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom_by(1.16)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom_by(1.0 / 1.16)

	func _draw_cell(ci: Control, key: Vector2i, rect: Rect2, cell: float) -> void:
		var seen: bool = _cell_seen(key)
		var kind: String = Game.island_kinds.get(key, "small")
		var empty: bool = not Game.island_names.has(key)   # open sea
		ci.draw_rect(rect.grow(-2), Color("5aa9e6") if seen else Color("8fb8d6"))
		if not seen:
			# unexplored: cross-hatched fog
			for i in 4:
				var y := rect.position.y + (i + 0.5) * cell / 4.0
				ci.draw_line(Vector2(rect.position.x + 6, y), Vector2(rect.end.x - 6, y), Color(1, 1, 1, 0.18), 2.0)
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
			"cats":
				ic = Color("f4a261")
				rad = cell * 0.2
			"skater":
				ic = Color("36d8ff")
				rad = cell * 0.22
			"mirrors":
				ic = Color("ff2a3c")
				rad = cell * 0.22
			"katamari":
				ic = Color("ff66cc")
				rad = cell * 0.22
			"crazycab":
				ic = Color("ffe600")
				rad = cell * 0.22
		if key.y < 0 and key.x >= 1 and key.x <= 3:   # the secret row keeps its own colours
			ic = NORTH_ICS[key.x - 1]
			rad = cell * 0.18
		# the hand-made islands are always on the chart, named
		var star: bool = kind in CUSTOM_KINDS
		if empty and seen:
			_waves(ci, rect.get_center(), cell)
		elif not empty and (seen or star or kind == "keep" or kind == "hub" or kind == "home"):
			ci.draw_circle(rect.get_center(), rad + 3.0, Color("1d2540"))
			ci.draw_circle(rect.get_center(), rad, ic)   # (the beegee sparkle: _live_marks, every frame)
		var nm := "Open sea" if seen else "???"
		if not empty:
			nm = str(Game.island_names.get(key, "???")) if seen or star else "???"
		_cell_name(ci, rect, nm, cell)
		var cfs := int(clampf(cell * 0.09, 11.0, 16.0))
		ci.draw_string(font, rect.position + Vector2(5, cfs + 4), chart_code(key), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(0.11, 0.15, 0.25, 0.55))

	## The three Keeps' state.
	func _keeps(ci: Control, o: Vector2, cell: float) -> void:
		var story = Game.hud.STORY
		for k in story.KEEPS:
			var kc: Vector2i = story.CELLS[k]
			if not on_chart(kc):
				continue
			var kr := Rect2(o + Vector2(kc.x, kc.y) * cell, Vector2(cell, cell))
			var ctr := kr.get_center()
			if Game.flag("sigil_" + k):
				_sigil(ci, ctr + Vector2(cell * 0.28, -cell * 0.28), cell * 0.1)
				ci.draw_string(font, ctr + Vector2(-cell * 0.5, cell * 0.12), "✓", HORIZONTAL_ALIGNMENT_CENTER, cell, int(cell * 0.4), Color("7dff7a"))
			elif Game.flag("keeps_open"):
				ci.draw_arc(ctr, cell * 0.3, 0, TAU, 32, Color("ff5a4a"), 3.0)
				ci.draw_string(font, ctr + Vector2(-cell * 0.5, -cell * 0.32), "OPEN", HORIZONTAL_ALIGNMENT_CENTER, cell, 14, Color("c02a20"))
			else:
				ci.draw_string(font, ctr + Vector2(-cell * 0.5, 6), "sealed", HORIZONTAL_ALIGNMENT_CENTER, cell, 14, Color("e8dcff"))

	## A visited empty square: just a few little waves.
	func _waves(ci: Control, c: Vector2, cell: float) -> void:
		for w in [Vector2(-0.17, -0.12), Vector2(0.15, -0.02), Vector2(-0.08, 0.13)]:
			for k in 2:
				var at: Vector2 = c + (w + Vector2(0.07 * (k * 2 - 1), 0.0)) * cell
				ci.draw_arc(at, cell * 0.07, 0.15 * PI, 0.85 * PI, 10, Color(1, 1, 1, 0.55), 2.5)

	var _titles: Array = []
	var _titles_loaded := false

	## Landmark islets (side_content.gd TITLES): named once their square is visited.
	func _landmarks(ci: Control, o: Vector2, cell: float) -> void:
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
			var seen: bool = _cell_seen(Game.cell_of(wp))
			ci.draw_circle(mp, 6.0, Color("1d2540"))
			ci.draw_circle(mp, 4.0, Color("e9d9ae") if seen else Color(1, 1, 1, 0.5))
			if seen and cell >= 106.0:
				ci.draw_string(font, mp + Vector2(-60, -9), str(row[0]), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color("1d2540"))
		# hand-placed islets that live inside another island's square
		for ex in EXTRA_MARKS:
			var n: Node3D = _extra_node(str(ex[1]))
			if n == null or not on_sheet(n.global_position):
				continue
			var ep := _w2m(n.global_position, o, cell)
			var eseen: bool = _cell_seen(Game.cell_of(n.global_position))
			ci.draw_circle(ep, 6.0, Color("1d2540"))
			ci.draw_circle(ep, 4.0, Color("e9d9ae") if eseen else Color(1, 1, 1, 0.5))
			if cell >= 106.0:
				ci.draw_string(font, ep + Vector2(-60, 19), str(ex[0]), HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color("1d2540"))   # below the dot: the square's own name sits just above

	const CUSTOM_KINDS := ["veggie", "beegee", "volley", "horse", "monkey", "siege", "monkeysphere", "pikpik", "falldudes", "cats", "skater", "mirrors", "katamari", "crazycab"]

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
	func _cell_name(ci: Control, rect: Rect2, nm: String, cell: float) -> void:
		var lines: PackedStringArray = nm.split(" & ")
		var w := cell - 8.0
		var base := int(clampf(cell * 0.105, 11.0, 20.0))
		var y := rect.position.y + cell - 10.0 - (lines.size() - 1) * (base + 1)
		for ln in lines:
			var fsz := base
			while fsz > 8 and font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > w:
				fsz -= 1
			ci.draw_string(font, Vector2(rect.position.x + 4, y), ln, HORIZONTAL_ALIGNMENT_CENTER, w, fsz, Color("1d2540"))
			y += base + 1

	func _w2m(w: Vector3, o: Vector2, cell: float) -> Vector2:
		return o + Vector2((w.x + Game.CELL * 2.5) / Game.CELL, (w.z + Game.CELL * 2.5) / Game.CELL) * cell

	func _star(ci: Control, c: Vector2, r: float) -> void:
		var pts := PackedVector2Array()
		for j in 10:
			var a := j * TAU / 10.0 - PI * 0.5
			pts.append(c + Vector2(cos(a), sin(a)) * (r if j % 2 == 0 else r * 0.45))
		ci.draw_colored_polygon(pts, Color("ffd23f"))
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color("1d2540"), 2.0, true)

	func _sigil(ci: Control, c: Vector2, r: float) -> void:
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		ci.draw_colored_polygon(pts, Color("7fe0ff"))
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, Color("1d2540"), 2.0, true)

	# ------------------------------------------------------------ drawing: pointer + live marks (MapTop)

	## The small animated marks, drawn every frame on MapTop (the squares
	## themselves are cached on MapPane): the beegee disco-ball sparkle and the
	## Orrery whirlpool's swirl.
	func _live_marks(ci: Control, o: Vector2, cell: float) -> void:
		var t := Game.now()
		var screen := Rect2(Vector2.ZERO, win.size).grow(cell * 0.3)
		for k in _live_cells:
			var kc: Vector2i = k
			if not _cell_seen(kc):
				continue
			var bc := o + (Vector2(kc) + Vector2(0.5, 0.5)) * cell
			if not screen.has_point(bc):
				continue
			var rad := cell * 0.18
			var a := t * 0.8   # the mirror ball turns
			var u := Vector2(cos(a), sin(a)) * rad
			var v := Vector2(-u.y, u.x)
			ci.draw_line(bc - u, bc + u, Color("8a7fc8"), 1.5)
			ci.draw_line(bc - v, bc + v, Color("8a7fc8"), 1.5)
			var tw := 0.5 + 0.5 * sin(t * 4.0)
			ci.draw_circle(bc + Vector2(0.6, -0.6) * rad * 0.55, 1.5 + 2.0 * tw, Color(1, 1, 1, 0.6 + 0.4 * tw))
		load("res://scripts/dungeon_orrery.gd").draw_chart_live(ci, o, cell)

	## A small arrow at the window's edge pointing at `at` (pane-local) when it
	## is out of view. Returns true if it drew one.
	func _edge_arrow(ci: Control, at: Vector2, col: Color, rim: Color, star: bool) -> bool:
		var r := Rect2(Vector2.ZERO, win.size)
		if not at.is_finite() or r.grow(-6.0).has_point(at):
			return false
		var c := r.get_center()
		var d := at - c
		if d.length() < 1.0:
			return false
		var half := r.size * 0.5 - Vector2(30.0, 30.0)
		var k := INF
		if absf(d.x) > 0.001:
			k = half.x / absf(d.x)
		if absf(d.y) > 0.001:
			k = minf(k, half.y / absf(d.y))
		var n := d.normalized()
		var sd := Vector2(-n.y, n.x)
		var e := c + d * k + n * 3.0 * sin(Game.now() * 5.0)
		var tip := e + n * 16.0
		var pts := PackedVector2Array([tip, e - n * 4.0 + sd * 12.0, e - n * 4.0 - sd * 12.0])
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, rim, 6.0, true)
		ci.draw_colored_polygon(pts, col)
		var badge := e - n * 17.0
		if star:
			_star(ci, badge, 10.0)
		else:
			ci.draw_circle(badge, 9.0, rim)
			ci.draw_circle(badge, 6.5, col)
		return true

	func _draw_top(ci: Control) -> void:
		if font == null:
			font = UI.font()
		var cell := zoom
		var o := origin()
		var navy := Color("1d2540")
		var ex := Rect2(o + Vector2(_ext.position) * cell, Vector2(_ext.size) * cell)
		_live_marks(ci, o, cell)
		edge_arrows.clear()
		var goal_at := Vector2.INF
		var you_at := Vector2.INF
		var tgt: Vector3 = Game.hud.objective_target() if Game.hud != null else Vector3.INF
		if tgt != Vector3.INF:
			var tc := Game.cell_of(tgt)
			if on_chart(tc):
				var pulse := 1.0 + 0.12 * sin(Game.now() * 5.0)
				goal_at = o + Vector2(tc.x, tc.y) * cell + Vector2(cell * 0.16, cell * 0.16)
				_star(ci, goal_at, cell * 0.11 * pulse)
		var p = Game.player
		if p and is_instance_valid(p):
			var wp: Vector3 = p.global_position
			var mp := _w2m(wp, o, cell)
			if not on_sheet(wp):   # off the built chart (open sea further out): pinned to its edge
				mp = Vector2(clampf(mp.x, ex.position.x + 10.0, ex.end.x - 10.0), clampf(mp.y, ex.position.y + 10.0, ex.end.y - 10.0))
			var yaw: float = Game.boat.rotation.y if p.in_boat else p.model.rotation.y
			var f := Vector2(sin(yaw), cos(yaw))
			var side := Vector2(f.y, -f.x)
			var pulse2 := 1.0 + 0.1 * sin(Game.now() * 6.0)
			ci.draw_circle(mp, 20.0 * pulse2, Color(1, 1, 1, 0.25))
			ci.draw_colored_polygon(PackedVector2Array([mp + f * 14, mp - f * 9 + side * 9, mp - f * 9 - side * 9]), Color("e0453a"))
			ci.draw_polyline(PackedVector2Array([mp + f * 14, mp - f * 9 + side * 9, mp - f * 9 - side * 9, mp + f * 14]), Color.WHITE, 2.0)
			you_at = mp
		# panned away from the goal / from "you": an arrow at the edge points back
		if _edge_arrow(ci, goal_at, Color("ffd23f"), navy, true):
			edge_arrows.append("goal")
		if _edge_arrow(ci, you_at, Color("e0453a"), Color.WHITE, false):
			edge_arrows.append("you")
		# the hovered square
		var cc := o + _cur * cell
		var r := Rect2(cc - Vector2(cell, cell) * 0.5, Vector2(cell, cell))
		var t := Game.now()
		ci.draw_rect(r.grow(-3.0), Color(1.0, 1.0, 0.85, 0.14 + 0.08 * sin(t * 5.0)))
		ci.draw_rect(r.grow(1.0), navy, false, 9.0)
		ci.draw_rect(r.grow(1.0), Color("ffd23f"), false, 5.0)
		# the label: chart code + the square's main islands + what's here (activities)
		var info: Dictionary = cell_info(cursor)
		var names: PackedStringArray = info["names"]
		var marks: PackedStringArray = info["marks"]
		var acts: PackedStringArray = info.get("acts", PackedStringArray())
		var fs_code := 28 if not embedded else 24
		var fs_name := 25 if not embedded else 21
		var fs_act := 17 if not embedded else 15
		var tf := UI.font_title()
		var lw := tf.get_string_size(str(info["code"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_code).x
		for nm in names:
			lw = maxf(lw, font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name).x)
		for nm in marks:
			lw = maxf(lw, font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name).x)
		for ac in acts:
			lw = maxf(lw, font.get_string_size(ac, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_act).x)
		lw += 36.0
		var act_h := (8.0 + acts.size() * (fs_act + 5.0)) if not acts.is_empty() else 0.0
		var lh := 18.0 + fs_code + 6.0 + (names.size() + marks.size()) * (fs_name + 7.0) + act_h + 8.0
		var sx := 1.0
		var lx := r.end.x + 44.0
		if lx + lw > win.size.x - 8.0:
			sx = -1.0
			lx = r.position.x - 44.0 - lw
		if lx < 8.0:   # zoomed right in: no room either side, sit inside the window
			sx = 1.0
			lx = clampf(cc.x + cell * 0.2, 8.0, maxf(8.0, win.size.x - lw - 8.0))
		var ly := clampf(cc.y - lh * 0.5, 8.0, maxf(8.0, win.size.y - lh - 8.0))
		# the compass-needle pointer, nose on the square's island
		var dir := Vector2(sx, 0.5).normalized()
		var tip := cc + dir * (cell * 0.2 + 3.0 * sin(t * 6.0))
		var tail := tip + dir * 50.0
		var nrm := Vector2(-dir.y, dir.x)
		var mid := tip + dir * 22.0
		ci.draw_colored_polygon(PackedVector2Array([tip, mid + nrm * 9.0, mid - nrm * 9.0]), Color("e0453a"))
		ci.draw_colored_polygon(PackedVector2Array([mid + nrm * 9.0, tail, mid - nrm * 9.0]), Color("fff7e0"))
		ci.draw_polyline(PackedVector2Array([tip, mid + nrm * 9.0, tail, mid - nrm * 9.0, tip]), navy, 3.0, true)
		ci.draw_circle(mid, 5.0, navy)
		ci.draw_circle(mid, 3.2, Color("ffd23f"))
		var lr := Rect2(lx, ly, lw, lh)
		UI.draw_rr(ci, lr.grow(4.0), Color("fff7e0"), 16.0)
		UI.draw_rr(ci, lr, UI.NAVY_SOLID, 13.0)
		var y := ly + 12.0 + fs_code * 0.8
		UI.draw_text(ci, tf, Vector2(lx + 18.0, y), str(info["code"]), fs_code, UI.GOLD, 0)
		y += 6.0
		for nm in names:
			y += fs_name + 7.0
			ci.draw_string(font, Vector2(lx + 18.0, y - 6.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name, UI.CREAM if nm != "???" else Color(UI.CREAM, 0.7))
		for nm in marks:   # MARKER HOOK labels
			y += fs_name + 7.0
			ci.draw_string(font, Vector2(lx + 18.0, y - 6.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_name, Color("ffb35c"))
		if not acts.is_empty():
			y += 6.0
			for ac in acts:
				y += fs_act + 5.0
				var acol := Color("7dff7a") if ac.begins_with("✓") else Color("a8e4ff")
				ci.draw_string(font, Vector2(lx + 18.0, y - 4.0), ac, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_act, acol)


## MapView's chart window: the squares and the static marks, clipped to it.
## Redrawn only when the view moves. The draw_chart helpers draw on it too, so
## it answers on_sheet / _w2m / font for them.
class MapPane extends Control:
	var mv

	var font: Font:
		get:
			return mv.font if mv != null else null

	func on_sheet(w: Vector3) -> bool:
		return mv.on_sheet(w)

	func _w2m(w: Vector3, o: Vector2, cell: float) -> Vector2:
		return mv._w2m(w, o, cell)

	func _draw() -> void:
		if mv != null:
			mv._draw_pane(self)


## MapView's live layer: the pointer, its label, the pulsing goal star and
## "you", their edge arrows, and the small animated marks. Answers on_sheet /
## _w2m like MapPane for the draw_chart_live helpers.
class MapTop extends Control:
	var mv

	func on_sheet(w: Vector3) -> bool:
		return mv.on_sheet(w)

	func _w2m(w: Vector3, o: Vector2, cell: float) -> Vector2:
		return mv._w2m(w, o, cell)

	func _draw() -> void:
		if mv != null:
			mv._draw_top(self)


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
	var show_and_more := true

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
		var dk2 := Color(0.05, 0.03, 0.12, 0.72)
		draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.48), Vector2(s.x, s.y * 0.48), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([clr, clr, dk2, dk2]))
		logo_a = clampf(t / 0.55, 0.0, 1.0)
		if logo_a <= 0.0:
			return
		var a := ease(logo_a, 0.6)
		var cx := s.x * 0.5
		var cy := s.y * 0.20 + sin(t * 0.9) * 3.5 + (1.0 - a) * 20.0
		var f := UI.font_title()
		# wind swirls behind the wordmark
		for j in 3:
			var rr := 180.0 + j * 26.0
			var a0 := t * (0.25 + j * 0.07) + j * 2.0
			draw_arc(Vector2(cx, cy - 10.0), rr, a0, a0 + 2.2, 40, Color(1, 0.93, 0.75, 0.18 * a), 6.0 - j, true)
		# sail emblem
		var sc := Vector2(cx, cy - 112.0)
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-8, -50), sc + Vector2(44, 22), sc + Vector2(-8, 22)]), Color(UI.INK, a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-4, -42), sc + Vector2(36, 18), sc + Vector2(-4, 18)]), Color(Color("fff7e0"), a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-14, -38), sc + Vector2(-42, 22), sc + Vector2(-14, 22)]), Color(UI.INK, a))
		draw_colored_polygon(PackedVector2Array([sc + Vector2(-12, -30), sc + Vector2(-35, 18), sc + Vector2(-12, 18)]), Color(Color("ffb35c"), a))
		draw_line(sc + Vector2(-48, 28), sc + Vector2(52, 28), Color(UI.INK, a), 11.0)
		draw_line(sc + Vector2(-44, 28), sc + Vector2(48, 28), Color(Color("c8843a"), a), 5.0)
		# "GOOBER": chunky letters, each bobbing and tilting on its own beat
		var big := 128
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
			var bob := sin(t * 2.2 + i * 0.9) * 5.5 * a
			var tilt := sin(t * 1.6 + i * 1.3) * 0.055
			draw_set_transform(Vector2(x + cw * 0.5, cy + 36.0 + bob), tilt, Vector2.ONE)
			var lp := Vector2(-cw * 0.5, 0)
			draw_string_outline(f, lp + Vector2(0, 10), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 28, Color(0.1, 0.05, 0.2, 0.5 * a))
			draw_string_outline(f, lp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 24, Color(UI.INK, a))
			draw_string(f, lp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(cols[i % cols.size()], a))
			x += cw + gap
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# "LAGOON": a second chunky line riding a little wave
		var sub := "LAGOON"
		var fs2 := 72
		var w2 := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var p2 := Vector2(cx - w2 * 0.5, cy + 114.0)
		var wave := PackedVector2Array()
		for i in 33:
			var wx := cx - w2 * 0.62 + w2 * 1.24 * i / 32.0
			wave.append(Vector2(wx, p2.y + 20.0 + sin(i * 0.8 - t * 3.0) * 4.5))
		draw_polyline(wave, Color(UI.INK, a), 13.0, true)
		draw_polyline(wave, Color(Color("5fd0f0"), a), 6.0, true)
		draw_string_outline(f, p2 + Vector2(0, 7), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 20, Color(0.1, 0.05, 0.2, 0.5 * a))
		draw_string_outline(f, p2, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 17, Color(UI.INK, a))
		draw_string(f, p2, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(Color("8fe6ff"), a))
		if show_and_more:
			var more := "(and more games vibecoded over the 2026 holidays!)"
			var fs3 := 28
			var w3 := f.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x
			var p3 := Vector2(cx - w3 * 0.5, cy + 176.0 + sin(t * 2.4) * 2.5)
			draw_string_outline(f, p3 + Vector2(0, 4), more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, 11, Color(0.1, 0.05, 0.2, 0.55 * a))
			draw_string_outline(f, p3, more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, 9, Color(UI.INK, a))
			draw_string(f, p3, more, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color(Color("ffe07a"), a))


## Looping animated gameplay filmstrip preview (horizontal N-frame sprite strip).
class AnimPreview extends Control:
	var tex: Texture2D = null
	var frames := 10
	var fps := 7.5
	var phase := 0.0

	func _process(_d: float) -> void:
		if visible and tex != null:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.05, 0.12, 0.95), true)
		if tex != null and frames > 0:
			var fi := int(floor((Game.now() + phase) * fps)) % frames
			var fw := float(tex.get_width()) / float(frames)
			var fh := float(tex.get_height())
			var src := Rect2(fi * fw, 0.0, fw, fh)
			var inner := Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
			draw_texture_rect_region(tex, inner, src)
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), Color(UI.GOLD, 0.85), false, 2.5)


## Corner loading wheel (0% -> 100%) shown on the Goober Lagoon page while the archipelago loads.
class LoadWheel extends Control:
	var target_pct := 0.0
	var display_pct := 0.0

	func reset(pct: float = 0.0) -> void:
		target_pct = clampf(pct, 0.0, 1.0)
		display_pct = target_pct
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		var tgt := clampf(target_pct, 0.0, 1.0)
		if tgt >= 0.999:
			display_pct = minf(1.0, display_pct + maxf(delta * 2.2, (1.0 - display_pct) * minf(1.0, delta * 12.0)))
			if display_pct > 0.995:
				display_pct = 1.0
		else:
			display_pct = lerpf(display_pct, tgt, minf(1.0, delta * 10.0))
			if tgt > display_pct and tgt - display_pct < 0.004:
				display_pct = tgt
		queue_redraw()

	func _draw() -> void:
		var ready := display_pct >= 0.999
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.20, 0.90)
		sb.border_color = Color("6ce89e") if ready else Color(UI.GOLD, 0.88)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(16)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := Vector2(32.0, size.y * 0.5)
		var r := 16.0
		# Track ring + dark ink outline
		draw_arc(c, r, 0.0, TAU, 36, Color(UI.INK, 0.92), 8.5, true)
		draw_arc(c, r, 0.0, TAU, 36, Color(0.18, 0.24, 0.42, 0.95), 5.0, true)
		# Progress sweep from 12 o'clock clockwise (0% -> 100%)
		var sweep := clampf(display_pct, 0.0, 1.0) * TAU
		var arc_col := Color("6ce89e") if ready else UI.GOLD
		if sweep > 0.02:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + sweep, maxi(6, int(ceil(sweep * 8.0))), arc_col, 5.2, true)
		if ready:
			# Crisp checkmark inside completed wheel
			var ck := PackedVector2Array([c + Vector2(-6.5, 0.5), c + Vector2(-1.5, 5.5), c + Vector2(7.5, -5.0)])
			draw_polyline(ck, Color("6ce89e"), 3.2, true)
		else:
			# Lively spinning sky-cyan comet highlight while loading
			var spin := fmod(Game.now() * 4.4, TAU)
			draw_arc(c, r, spin, spin + 0.95, 14, Color(Color("8fe6ff"), 0.85), 2.8, true)
		# Label + 0..100% readout
		var pct_i := clampi(int(round(display_pct * 100.0)), 0, 100)
		if not ready and pct_i >= 100:
			pct_i = 99
		var f_lbl := UI.font()
		var f_num := UI.font_title()
		var title_txt := "SEA READY!" if ready else "LOADING SEA"
		var title_col := Color("9effc4") if ready else UI.GOLD_SOFT
		draw_string_outline(f_lbl, Vector2(60.0, 24.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, UI.INK)
		draw_string(f_lbl, Vector2(60.0, 24.0), title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, title_col)
		var pct_txt := "%d%%" % pct_i
		var pct_col := Color("ffffff") if ready else Color("ffe89a")
		draw_string_outline(f_num, Vector2(60.0, 48.0), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, UI.INK)
		draw_string(f_num, Vector2(60.0, 48.0), pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, pct_col)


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
