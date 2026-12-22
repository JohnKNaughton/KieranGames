extends RefCounted
## TRIVIA SURVIVAL ISLAND — Bespoke Pastel Botanical / Sunlit Postcard Art & UI Kit!
## Completely distinct from every other game in Goober Lagoon:
## Soft watercolor washes, warm paper stationery cards, delicate cocoa-plum ink,
## sunlit tropical silhouettes, seafoam/blush/lavender/buttercream palette,
## and refined editorial serif + clean rounded sans typography.

# ---- Signature Pastel Palette ----
const INK := Color("3b2f47")          # Warm cocoa-plum ink (never harsh pure black!)
const INK_SOFT := Color("6e5f7e")     # Muted lavender-taupe for captions & metadata
const INK_FAINT := Color("9e90ae")    # Subtle placeholder / hint ink

const PAPER := Color("fffaf4")        # Sunlit warm cotton paper
const PAPER_WARM := Color("fdf2e7")   # Cream postcard tint
const PAPER_ALT := Color("f7eff8")    # Soft lilac-white card tint
const BORDER_SOFT := Color("e5d7e8")  # Delicate stationery hairline

const SKY_TOP := Color("f7e4ee")      # Soft rosewater dawn sky
const SKY_MID := Color("fdf1e2")      # Warm apricot cream horizon
const SKY_LOW := Color("dff2ee")      # Powdery seafoam lagoon haze

const MINT := Color("a3e4cf")         # Seafoam mint (Start / Success / Island)
const MINT_SOFT := Color("ddf7ee")
const MINT_DEEP := Color("2e7c6a")

const PEACH := Color("fbc1b1")        # Warm coral-blush (Question Bank / Highlight)
const PEACH_SOFT := Color("fee7df")
const PEACH_DEEP := Color("b85449")

const BUTTER := Color("fce49e")       # Sunlit buttercream marigold (Focus / Gold)
const BUTTER_SOFT := Color("fff6d6")
const BUTTER_DEEP := Color("9a6f1c")

const LAVENDER := Color("d5c4f4")     # Wisteria pastel (Tags / Secondary)
const LAVENDER_SOFT := Color("efe8fc")
const LAVENDER_DEEP := Color("654c98")

const PERIWINKLE := Color("b9dcf7")   # Powder sky blue (Unanswered / Info)
const PERIWINKLE_SOFT := Color("e4f2fd")
const PERIWINKLE_DEEP := Color("3e6f9e")

const ROSE := Color("f6b2c4")         # Dusty rose (Incorrect / Warning)
const ROSE_SOFT := Color("fde6ec")
const ROSE_DEEP := Color("aa415d")

const SAGE := Color("b8dfc0")         # Botanical palm & foliage sage
const TERRACOTTA := Color("e49f8b")   # Sun-baked pastel island roof

static var _f_display: SystemFont
static var _f_ui: SystemFont
static var _f_body: SystemFont


## Editorial serif display font — immediately gives Trivia Survival Island its own refined identity!
static func font_display() -> Font:
	if _f_display == null:
		_f_display = SystemFont.new()
		_f_display.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman"])
		_f_display.font_weight = 700
	return _f_display


## Clean rounded-feel semibold sans for tabs, pills, and buttons.
static func font_ui() -> Font:
	if _f_ui == null:
		_f_ui = SystemFont.new()
		_f_ui.font_names = PackedStringArray(["Segoe UI", "Calibri", "Arial"])
		_f_ui.font_weight = 700
	return _f_ui


## Airy readable body font for long trivia questions & answers.
static func font_body() -> Font:
	if _f_body == null:
		_f_body = SystemFont.new()
		_f_body.font_names = PackedStringArray(["Segoe UI", "Calibri", "Arial"])
		_f_body.font_weight = 500
	return _f_body


## Soft editorial paper card with subtle warm drop shadow and optional top highlight strip.
static func card_style(bg: Color = PAPER, border: Color = BORDER_SOFT, radius: int = 24, bw: int = 2, shadow_a: float = 0.11) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(INK.r, INK.g, INK.b, shadow_a)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5)
	sb.anti_aliasing = true
	return sb


static func draw_card(ci: CanvasItem, r: Rect2, bg: Color = PAPER, border: Color = BORDER_SOFT, radius: int = 24, bw: int = 2, shadow_a: float = 0.11) -> void:
	ci.draw_style_box(card_style(bg, border, radius, bw, shadow_a), r)


static func draw_pill(ci: CanvasItem, r: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 2) -> void:
	var rad := int(minf(r.size.x, r.size.y) * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw if border.a > 0.01 else 0)
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(INK.r, INK.g, INK.b, 0.08)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


## Crisp editorial text (zero heavy black comic outlines — uses subtle warm lift or paper shadow!).
static func draw_text(ci: CanvasItem, f: Font, pos: Vector2, text: String, fs: int, col: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, soft_shadow: bool = false) -> void:
	if soft_shadow:
		ci.draw_string(f, pos + Vector2(0, 2), text, align, width, fs, Color(INK.r, INK.g, INK.b, 0.14 * col.a))
	ci.draw_string(f, pos, text, align, width, fs, col)


static func draw_text_centered(ci: CanvasItem, f: Font, center: Vector2, text: String, fs: int, col: Color = INK, soft_shadow: bool = false) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := f.get_ascent(fs)
	var pos := Vector2(center.x - w * 0.5, center.y + asc * 0.36)
	draw_text(ci, f, pos, text, fs, col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, soft_shadow)


static func fmt_int(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		if c > 0 and c % 3 == 0:
			out = "," + out
		out = s[i] + out
		c += 1
	return ("-" + out) if neg else out


static func wrap_text(s: String, f: Font, fs: int, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	if s.strip_edges() == "":
		return out
	var cur := ""
	for word in s.split(" "):
		var cand := word if cur == "" else (cur + " " + word)
		if cur != "" and f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out.append(cur)
			cur = word
		else:
			cur = cand
	if cur != "":
		out.append(cur)
	return out


## Full-screen sunlit pastel island panorama canvas (designed at 1600x900, fills any aspect ratio!).
static func draw_pastel_backdrop(ci: CanvasItem, vp: Vector2, fit: Transform2D, t: float, soft_mode: bool = false) -> void:
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	# 3-stop smooth watercolor sky wash (rosewater -> warm cream -> powdery seafoam)
	var bands := 14
	for i in bands:
		var k0 := float(i) / float(bands)
		var col := SKY_TOP.lerp(SKY_MID, k0 * 2.0) if k0 < 0.5 else SKY_MID.lerp(SKY_LOW, (k0 - 0.5) * 2.0)
		ci.draw_rect(Rect2(0.0, k0 * vp.y, vp.x, vp.y / float(bands) + 2.0), col, true)

	# Switch into 1600x900 design coordinates for delicate scenic art
	ci.draw_set_transform_matrix(fit)
	var alpha_k := 0.55 if soft_mode else 1.0

	# Sunlit watercolor sun & subtle risograph concentric rings (upper-right sky)
	var sun_c := Vector2(1380.0, 155.0)
	ci.draw_circle(sun_c, 165.0, Color(BUTTER.r, BUTTER.g, BUTTER.b, 0.22 * alpha_k))
	ci.draw_circle(sun_c, 108.0, Color(BUTTER.r, BUTTER.g, BUTTER.b, 0.36 * alpha_k))
	ci.draw_circle(sun_c, 64.0, Color(PAPER.r, PAPER.g, PAPER.b, 0.72 * alpha_k))
	ci.draw_arc(sun_c, 136.0 + sin(t * 0.7) * 4.0, 0.0, TAU, 48, Color(PEACH.r, PEACH.g, PEACH.b, 0.30 * alpha_k), 2.0, true)

	# Gentle puffy watercolor clouds drifting slowly across the sky
	for ci_k in 4:
		var cx := fposmod(float(ci_k) * 460.0 + t * (8.0 + float(ci_k) * 2.2), 1920.0) - 160.0
		var cy := 95.0 + float(ci_k % 2) * 72.0 + sin(t * 0.5 + float(ci_k)) * 6.0
		var c_col := Color(PAPER.r, PAPER.g, PAPER.b, 0.62 * alpha_k)
		ci.draw_colored_polygon(_ell(Vector2(cx, cy), 108.0, 26.0, 20), c_col)
		ci.draw_colored_polygon(_ell(Vector2(cx - 42.0, cy - 12.0), 54.0, 24.0, 16), c_col)
		ci.draw_colored_polygon(_ell(Vector2(cx + 38.0, cy - 15.0), 62.0, 26.0, 16), c_col)

	# Distant lavender mountain silhouette (left horizon)
	var mtn_l := PackedVector2Array([
		Vector2(-120.0, 810.0), Vector2(60.0, 685.0), Vector2(215.0, 720.0),
		Vector2(380.0, 650.0), Vector2(560.0, 755.0), Vector2(680.0, 810.0),
	])
	ci.draw_colored_polygon(mtn_l, Color(LAVENDER.r, LAVENDER.g, LAVENDER.b, 0.42 * alpha_k))

	# Distant sunlit sage-mint tropical island (right horizon) with tiny pastel cabana & palms!
	var isl_r := PackedVector2Array([
		Vector2(980.0, 810.0), Vector2(1135.0, 718.0), Vector2(1290.0, 690.0),
		Vector2(1465.0, 712.0), Vector2(1720.0, 810.0),
	])
	ci.draw_colored_polygon(isl_r, Color(SAGE.r, SAGE.g, SAGE.b, 0.48 * alpha_k))
	# Tiny pastel terracotta gazebo / lighthouse on the far island
	if not soft_mode:
		var lx := 1315.0
		var ly := 694.0
		ci.draw_rect(Rect2(lx - 10.0, ly - 34.0, 20.0, 36.0), Color(PAPER.r, PAPER.g, PAPER.b, 0.85), true)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(lx - 15.0, ly - 32.0), Vector2(lx, ly - 52.0), Vector2(lx + 15.0, ly - 32.0),
		]), Color(TERRACOTTA.r, TERRACOTTA.g, TERRACOTTA.b, 0.85))
		# Soft swaying palm silhouette beside it
		var p_sway := sin(t * 1.4) * 5.0
		ci.draw_line(Vector2(lx + 42.0, ly + 2.0), Vector2(lx + 54.0 + p_sway * 0.5, ly - 46.0), Color(MINT_DEEP.r, MINT_DEEP.g, MINT_DEEP.b, 0.36), 5.0, true)
		for a_frond in [-2.6, -1.9, -1.1, -0.35]:
			var fd := Vector2.from_angle(float(a_frond)) * 28.0
			ci.draw_line(Vector2(lx + 54.0 + p_sway * 0.5, ly - 46.0), Vector2(lx + 54.0 + p_sway, ly - 46.0) + fd, Color(MINT_DEEP.r, MINT_DEEP.g, MINT_DEEP.b, 0.36), 4.0, true)

	# Shimmering pastel lagoon waves rolling gently along the bottom!
	for wi in 3:
		var wy := 788.0 + float(wi) * 42.0
		var wcol := Color(PERIWINKLE.r, PERIWINKLE.g, PERIWINKLE.b, (0.36 + float(wi) * 0.14) * alpha_k)
		if wi == 1:
			wcol = Color(MINT.r, MINT.g, MINT.b, 0.42 * alpha_k)
		var pts := PackedVector2Array()
		pts.append(Vector2(-120.0, 960.0))
		for xi in 22:
			var x := -120.0 + float(xi) * 88.0
			var y := wy + sin(x * 0.008 + t * (1.1 - float(wi) * 0.22) + float(wi) * 1.7) * (11.0 - float(wi) * 2.0)
			pts.append(Vector2(x, y))
		pts.append(Vector2(1740.0, 960.0))
		ci.draw_colored_polygon(pts, wcol)

	# Floating delicate pastel petals & soft sparkles drifting diagonally
	var petal_cols := [PEACH, BUTTER, LAVENDER, MINT, PERIWINKLE]
	for pi in 14:
		var px := fposmod(float(pi * 173) + t * (16.0 + float(pi % 4) * 5.0), 1720.0) - 60.0
		var py := fposmod(float(pi * 97) + t * (10.0 + float(pi % 3) * 4.0) + sin(t * 1.5 + float(pi)) * 18.0, 920.0) - 20.0
		var pc: Color = petal_cols[pi % petal_cols.size()]
		var pr := 4.5 + float(pi % 3) * 2.2
		ci.draw_colored_polygon(_ell(Vector2(px, py), pr * 1.35, pr * 0.72, 10), Color(pc.r, pc.g, pc.b, 0.45 * alpha_k))


static func _ell(c: Vector2, rx: float, ry: float, n: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * float(k) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
