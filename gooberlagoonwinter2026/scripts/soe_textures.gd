extends RefCounted
## Shard of Eternity: high-resolution (256x256) procedural medieval textures, Sobel normal maps,
## cloth/velvet weaves, and illustrated 96x96 Sierra-style Character Portrait medallions!

static var _textures: Dictionary = {}
static var _normals: Dictionary = {}
static var _roughness: Dictionary = {}
static var _materials: Dictionary = {}
static var _portraits: Dictionary = {}
static var _face_textures: Dictionary = {}


static func clear_cache() -> void:
	_materials.clear()
	_normals.clear()
	_roughness.clear()
	_textures.clear()
	_portraits.clear()
	_face_textures.clear()


static func get_texture(tex_name: String) -> ImageTexture:
	if not _textures.has(tex_name):
		_generate_pair(tex_name)
	return _textures[tex_name]


static func get_normal(tex_name: String) -> ImageTexture:
	if not _normals.has(tex_name):
		_generate_pair(tex_name)
	return _normals[tex_name]


static func get_roughness(tex_name: String) -> ImageTexture:
	if not _roughness.has(tex_name):
		_generate_pair(tex_name)
	return _roughness[tex_name]


static func make_material(
	tex_name: String,
	tint: Color = Color.WHITE,
	roughness: float = 0.86,
	metallic: float = 0.0,
	uv_scale: Vector3 = Vector3.ONE,
	triplanar: bool = false,
	normal_scale: float = 0.76
) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%.2f|%s|%s|%.2f" % [tex_name, tint.to_html(), roughness, metallic, str(uv_scale), str(triplanar), normal_scale]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_texture(tex_name)
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.roughness_texture = get_roughness(tex_name)
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic = metallic
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	mat.uv1_world_triplanar = triplanar
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal_scale > 0.01:
		mat.normal_enabled = true
		mat.normal_texture = get_normal(tex_name)
		mat.normal_scale = normal_scale
	_materials[key] = mat
	return mat


static func _generate_pair(tex_name: String) -> void:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var hmap := PackedFloat32Array()
	hmap.resize(sz * sz)

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_octaves = 4
	noise.seed = hash(tex_name) & 0x7FFFFFFF

	var detail := FastNoiseLite.new()
	detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail.fractal_octaves = 2
	detail.frequency = 0.22
	detail.seed = (hash(tex_name + "_d") & 0x7FFFFFFF)

	var norm_strength := 2.2

	match tex_name:
		"valley_grass":
			noise.frequency = 0.045
			norm_strength = 1.6
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					var blade := float(((x * 23 + y * 59) ^ (x * 7 + y * 13)) & 15) / 15.0
					var c := Color(0.10, 0.20, 0.14).lerp(Color(0.24, 0.36, 0.21), n)
					c = c.lerp(Color(0.18, 0.28, 0.14), d * 0.35)
					c = c.lerp(Color(0.08, 0.14, 0.10), blade * 0.18)
					# Tiny scattered wild clover / moon-dew specks
					if ((x * 73 + y * 131) & 255) == 7:
						c = c.lerp(Color(0.45, 0.52, 0.36), 0.45)
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = n * 0.45 + d * 0.35 + blade * 0.20

		"cobblestone":
			noise.frequency = 0.065
			norm_strength = 2.5
			var tile_h := 32
			var tile_w := 32
			for y in sz:
				for x in sz:
					var row := int(y / tile_h)
					var shift := ((row * 17) % tile_w)
					var sx := (x + shift) % sz
					var col_i := int(sx / tile_w)
					var ox := sx % tile_w
					var oy := y % tile_h
					# Slight organic corner rounding per stone
					var cx := absf(float(ox) - float(tile_w - 1) * 0.5) / (float(tile_w) * 0.5)
					var cy := absf(float(oy) - float(tile_h - 1) * 0.5) / (float(tile_h) * 0.5)
					var round_dist := maxf(cx, cy) * 0.72 + sqrt(cx * cx + cy * cy) * 0.24
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					var jitter := (noise.get_noise_2d(x * 1.8, y * 1.8)) * 0.055
					if round_dist + jitter > 0.90:
						var mc := Color(0.09, 0.12, 0.11).lerp(Color(0.16, 0.26, 0.16), n * 0.75)
						img.set_pixel(x, y, mc)
						hmap[y * sz + x] = 0.10 + d * 0.08
					else:
						var bevel := clampf((0.90 - (round_dist + jitter)) / 0.18, 0.0, 1.0)
						var dome := sqrt(maxf(0.0, 1.0 - (cx * cx + cy * cy) * 0.42))
						var cid := float(((col_i * 37 + row * 71) ^ (col_i * 11)) & 31) / 31.0
						var warm_shift := float(((col_i * 19 + row * 43) & 15)) / 15.0
						var base_a := Color(0.25, 0.28, 0.35).lerp(Color(0.32, 0.30, 0.34), warm_shift * 0.55)
						var base_b := Color(0.46, 0.48, 0.54).lerp(Color(0.50, 0.47, 0.44), warm_shift * 0.35)
						var sc := base_a.lerp(base_b, cid * 0.52 + n * 0.32 + d * 0.16)
						sc = sc.darkened((1.0 - bevel) * 0.30)
						img.set_pixel(x, y, sc)
						hmap[y * sz + x] = 0.38 + bevel * 0.36 + dome * 0.16 + d * 0.10

		"castle_stone":
			noise.frequency = 0.05
			norm_strength = 2.6
			for y in sz:
				for x in sz:
					var row := int(y / 42)
					var ox := (x + (row % 2) * 32) % 64
					var oy := y % 42
					var ex := mini(ox, 63 - ox)
					var ey := mini(oy, 41 - oy)
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					if ex <= 2 or ey <= 2:
						img.set_pixel(x, y, Color(0.09, 0.11, 0.15))
						hmap[y * sz + x] = 0.10 + d * 0.05
					else:
						var bev := clampf(float(mini(ex, ey) - 2) / 5.0, 0.0, 1.0)
						var blk := float(((int((x + (row % 2) * 32) / 64) * 43 + row * 29) & 15)) / 15.0
						var c := Color(0.24, 0.27, 0.35).lerp(Color(0.48, 0.50, 0.57), blk * 0.46 + n * 0.38 + d * 0.16)
						if n > 0.66:
							c = c.lerp(Color(0.14, 0.27, 0.16), (n - 0.66) * 1.8)
						c = c.darkened((1.0 - bev) * 0.24)
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.42 + bev * 0.36 + d * 0.20

		"timber_wall":
			# Crisp medieval Tudor half-timber beams over smooth warm stippled lime plaster!
			noise.frequency = 0.05
			norm_strength = 1.7
			var half := int(sz / 2)
			for y in sz:
				for x in sz:
					var outer_v: bool = x < 16 or x >= sz - 16
					var outer_h: bool = y < 16 or y >= sz - 16
					var mid_v: bool = absi(x - half) < 10
					var mid_h: bool = absi(y - half) < 9
					# Subtle corner Tudor braces inside upper quadrants
					var diag_a: bool = y < half and absi(x - y) < 8 and x > 14 and x < half - 8
					var diag_b: bool = y < half and absi((sz - 1 - x) - y) < 8 and x > half + 8 and x < sz - 14
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var grain_h := (detail.get_noise_2d(x * 0.35, y * 1.9) + 1.0) * 0.5
					var grain_v := (detail.get_noise_2d(x * 1.9, y * 0.35) + 1.0) * 0.5
					if outer_v or outer_h or mid_v or mid_h or diag_a or diag_b:
						var g := grain_h if (outer_h or mid_h) else grain_v
						var wc := Color(0.15, 0.10, 0.07).lerp(Color(0.28, 0.19, 0.12), n * 0.45 + g * 0.55)
						img.set_pixel(x, y, wc)
						hmap[y * sz + x] = 0.78 + g * 0.12
					else:
						# Soft lime-wash stucco plaster with subtle stipple (zero stretched streaks!)
						var stp := (detail.get_noise_2d(x * 1.4, y * 1.4) + 1.0) * 0.5
						var pc := Color(0.62, 0.57, 0.49).lerp(Color(0.78, 0.73, 0.64), n * 0.72 + stp * 0.28)
						# Gentle ambient shadow right along timber edges
						var near_beam: bool = (
							x < 22 or x >= sz - 22 or y < 22 or y >= sz - 22
							or absi(x - half) < 14 or absi(y - half) < 13
						)
						if near_beam:
							pc = pc.darkened(0.14)
						img.set_pixel(x, y, pc)
						hmap[y * sz + x] = 0.36 + stp * 0.035

		"slate_roof":
			noise.frequency = 0.075
			norm_strength = 2.4
			for y in sz:
				for x in sz:
					var row := int(y / 24)
					var ox := (x + (row % 2) * 12) % 24
					var oy := y % 24
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					var overlap := float(oy) / 23.0
					var shade := 0.50 if oy <= 2 else (0.76 if ox <= 1 else 0.84 + overlap * 0.22)
					var c := Color(0.13, 0.16, 0.25).lerp(Color(0.28, 0.32, 0.44), n * 0.68 + d * 0.32) * shade
					if n > 0.72:
						c = c.lerp(Color(0.15, 0.28, 0.19), 0.34)
					c.a = 1.0
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = 0.18 + overlap * 0.68 + d * 0.10

		"petrified_stone":
			noise.frequency = 0.075
			norm_strength = 2.0
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					var vein: float = absf(noise.get_noise_2d(x * 1.9 + 40.0, y * 1.9))
					var c := Color(0.44, 0.48, 0.55).lerp(Color(0.70, 0.73, 0.79), n * 0.68 + d * 0.32)
					var h := 0.56 + d * 0.18
					if vein < 0.048:
						c = c.lerp(Color(0.18, 0.21, 0.28), 0.78)
						h = 0.16
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"cloth_weave":
			# Fine medieval woven wool tunic & cloak fabric!
			noise.frequency = 0.08
			norm_strength = 1.1
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var warp := 0.5 + 0.5 * sin(float(x) * 1.57)
					var weft := 0.5 + 0.5 * sin(float(y) * 1.57)
					var weave := (warp * 0.5 + weft * 0.5) if ((x / 2 + y / 2) % 2 == 0) else (1.0 - warp * 0.4)
					var c := Color(0.72, 0.74, 0.78).lerp(Color(0.98, 0.98, 1.0), weave * 0.45 + n * 0.55)
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = 0.48 + weave * 0.18

		"star_velvet":
			# Wizard Aldric's starry deep-indigo embroidered velvet robe!
			noise.frequency = 0.07
			norm_strength = 1.0
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var c := Color(0.16, 0.12, 0.36).lerp(Color(0.30, 0.22, 0.58), n)
					var h := 0.50 + n * 0.08
					# Woven celestial gold stars & moons in repeating motif
					var gx := (x % 64) - 32
					var gy := (y % 64) - 32
					var star_d := mini(absi(gx), absi(gy))
					var star_r := absi(gx) + absi(gy)
					if (star_d <= 1 and star_r < 11) or (star_r <= 4):
						c = Color(0.96, 0.80, 0.34)
						h = 0.82
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"dark_wood":
			noise.frequency = 0.04
			norm_strength = 2.0
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x * 0.38, y * 2.2) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x * 0.25, y * 2.6) + 1.0) * 0.5
					var plank := (x % 42) <= 1
					var c := Color(0.19, 0.12, 0.08).lerp(Color(0.39, 0.26, 0.16), n * 0.65 + d * 0.35)
					var h := 0.56 + d * 0.24
					if plank:
						c *= 0.44
						c.a = 1.0
						h = 0.12
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"bark":
			noise.frequency = 0.065
			norm_strength = 2.8
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x * 2.2, y * 0.35) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x * 2.8, y * 0.55) + 1.0) * 0.5
					var ridge := pow(n, 1.35)
					var c := Color(0.13, 0.09, 0.07).lerp(Color(0.31, 0.22, 0.16), ridge * 0.72 + d * 0.28)
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = ridge * 0.75 + d * 0.25

		"rune_stone":
			noise.frequency = 0.06
			norm_strength = 2.5
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					var border := (x > 16 and x < 24) or (x > sz - 24 and x < sz - 16)
					var glyph := (y % 64 > 20 and y % 64 < 40) and (absi(x - int(sz / 2)) < 34) and (((x + y) % 13) < 4)
					var c := Color(0.18, 0.20, 0.27).lerp(Color(0.35, 0.38, 0.48), n * 0.7 + d * 0.3)
					var h := 0.58 + d * 0.22
					if border or glyph:
						c = c.lerp(Color(0.74, 0.62, 0.34), 0.62)
						h = 0.18
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"marsh_stone":
			noise.frequency = 0.06
			norm_strength = 2.6
			for y in sz:
				for x in sz:
					var row := int(y / 36)
					var ox := (x + (row % 2) * 24) % 48
					var oy := y % 36
					var ex := mini(ox, 47 - ox)
					var ey := mini(oy, 35 - oy)
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					if ex <= 2 or ey <= 2:
						img.set_pixel(x, y, Color(0.06, 0.14, 0.12))
						hmap[y * sz + x] = 0.10
					else:
						var bev := clampf(float(mini(ex, ey) - 2) / 5.0, 0.0, 1.0)
						var c := Color(0.16, 0.24, 0.24).lerp(Color(0.32, 0.42, 0.36), n * 0.65 + d * 0.35)
						if n > 0.56:
							c = c.lerp(Color(0.12, 0.38, 0.24), (n - 0.56) * 1.8)
						c = c.darkened((1.0 - bev) * 0.25)
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.42 + bev * 0.36 + d * 0.20

		"bog_wood":
			noise.frequency = 0.045
			norm_strength = 2.2
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x * 0.35, y * 2.1) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x * 0.25, y * 2.4) + 1.0) * 0.5
					var plank := (x % 36) <= 1
					var c := Color(0.14, 0.16, 0.14).lerp(Color(0.28, 0.30, 0.24), n * 0.62 + d * 0.38)
					var h := 0.55 + d * 0.24
					if plank:
						c *= 0.42
						c.a = 1.0
						h = 0.12
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"obsidian_brick":
			noise.frequency = 0.06
			norm_strength = 2.6
			for y in sz:
				for x in sz:
					var row := int(y / 36)
					var ox := (x + (row % 2) * 28) % 56
					var oy := y % 36
					var ex := mini(ox, 55 - ox)
					var ey := mini(oy, 35 - oy)
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					if ex <= 2 or ey <= 2:
						img.set_pixel(x, y, Color(0.28, 0.10, 0.04).lerp(Color(0.62, 0.24, 0.06), n * 0.6))
						hmap[y * sz + x] = 0.12
					else:
						var bev := clampf(float(mini(ex, ey) - 2) / 5.0, 0.0, 1.0)
						var c := Color(0.11, 0.10, 0.12).lerp(Color(0.26, 0.22, 0.22), n * 0.65 + d * 0.35)
						c = c.darkened((1.0 - bev) * 0.28)
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.44 + bev * 0.36 + d * 0.18

		"molten_magma":
			noise.frequency = 0.055
			norm_strength = 1.6
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x * 1.4, y * 1.4) + 1.0) * 0.5
					var crack := clampf(pow(n * 0.72 + d * 0.28, 1.6), 0.0, 1.0)
					var c := Color(0.16, 0.06, 0.04).lerp(Color(0.95, 0.34, 0.06), crack)
					if crack > 0.68:
						c = c.lerp(Color(1.0, 0.84, 0.30), (crack - 0.68) * 3.0)
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = 1.0 - crack * 0.65

		"glacier_ice":
			noise.frequency = 0.05
			norm_strength = 2.0
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x * 1.6, y * 1.6) + 1.0) * 0.5
					var crack: float = absf(noise.get_noise_2d(x * 1.8 + 30.0, y * 1.8))
					var c := Color(0.42, 0.68, 0.86).lerp(Color(0.84, 0.94, 1.0), n * 0.65 + d * 0.35)
					var h := 0.56 + d * 0.20
					if crack < 0.042:
						c = c.lerp(Color(0.20, 0.44, 0.68), 0.68)
						h = 0.20
					img.set_pixel(x, y, c)
					hmap[y * sz + x] = h

		"frost_marble":
			noise.frequency = 0.05
			norm_strength = 2.2
			for y in sz:
				for x in sz:
					var ox := x % 64
					var oy := y % 64
					var ex := mini(ox, 63 - ox)
					var ey := mini(oy, 63 - oy)
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var d := (detail.get_noise_2d(x, y) + 1.0) * 0.5
					if ex <= 2 or ey <= 2:
						img.set_pixel(x, y, Color(0.32, 0.48, 0.64))
						hmap[y * sz + x] = 0.14
					else:
						var c := Color(0.66, 0.78, 0.88).lerp(Color(0.90, 0.96, 1.0), n * 0.70 + d * 0.30)
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.55 + d * 0.24

		"gold_marble":
			noise.frequency = 0.045
			norm_strength = 2.0
			for y in sz:
				for x in sz:
					var ox := x % 64
					var oy := y % 64
					var ex := mini(ox, 63 - ox)
					var ey := mini(oy, 63 - oy)
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					var vein: float = absf(noise.get_noise_2d(x * 1.5 + 15.0, y * 1.5))
					if ex <= 2 or ey <= 2:
						img.set_pixel(x, y, Color(0.84, 0.66, 0.28))
						hmap[y * sz + x] = 0.22
					else:
						var c := Color(0.84, 0.80, 0.74).lerp(Color(0.97, 0.95, 0.90), n)
						if vein < 0.045:
							c = c.lerp(Color(0.92, 0.74, 0.32), 0.72)
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.62 + n * 0.18

		"stained_glass":
			norm_strength = 1.6
			for y in sz:
				for x in sz:
					var lead := (x % 42) <= 3 or (y % 42) <= 3 or absi((x % 42) - (y % 42)) <= 1
					if lead:
						img.set_pixel(x, y, Color(0.08, 0.08, 0.12))
						hmap[y * sz + x] = 0.88
					else:
						var pane := (int(x / 42) + int(y / 42)) % 3
						var glow_g := 0.85 + 0.15 * sin(float(x % 42) * 0.15) * sin(float(y % 42) * 0.15)
						var c := (Color(0.96, 0.74, 0.26) if pane == 0 else (Color(0.56, 0.34, 0.94) if pane == 1 else Color(0.28, 0.70, 0.98))) * glow_g
						c.a = 1.0
						img.set_pixel(x, y, c)
						hmap[y * sz + x] = 0.34

		_:
			noise.frequency = 0.07
			for y in sz:
				for x in sz:
					var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
					img.set_pixel(x, y, Color(0.3, 0.32, 0.38).lerp(Color(0.46, 0.48, 0.54), n))
					hmap[y * sz + x] = n

	# Derive tangent-space Normal Map + micro-variation Roughness Map from heightmap!
	var nimg := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rimg := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var wet_surface := tex_name in ["cobblestone", "slate_roof", "rune_stone", "stained_glass", "marsh_stone", "bog_wood", "obsidian_brick", "glacier_ice", "frost_marble", "gold_marble"]
	for y in sz:
		var ym := (y - 1 + sz) % sz
		var yp := (y + 1) % sz
		for x in sz:
			var xm := (x - 1 + sz) % sz
			var xp := (x + 1) % sz
			var h_c := hmap[y * sz + x]
			var dx := (hmap[y * sz + xp] - hmap[y * sz + xm]) * norm_strength
			var dy := (hmap[yp * sz + x] - hmap[ym * sz + x]) * norm_strength
			var v := Vector3(-dx, -dy, 1.0).normalized()
			nimg.set_pixel(x, y, Color(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, v.z * 0.5 + 0.5, 1.0))
			# Raised stone domes catch subtle moonlight sheen while recessed mortar stays matte!
			var rv := clampf((0.96 - h_c * 0.36) if wet_surface else (0.98 - h_c * 0.16), 0.38, 1.0)
			rimg.set_pixel(x, y, Color(rv, rv, rv, 1.0))

	img.generate_mipmaps()
	nimg.generate_mipmaps()
	rimg.generate_mipmaps()
	_textures[tex_name] = ImageTexture.create_from_image(img)
	_normals[tex_name] = ImageTexture.create_from_image(nimg)
	_roughness[tex_name] = ImageTexture.create_from_image(rimg)


# ============================================================================
# ILLUSTRATED 96x96 SIERRA-STYLE CHARACTER PORTRAIT MEDALLIONS (Pure GDScript!)
# ============================================================================
static func get_portrait(kind: String) -> ImageTexture:
	if _portraits.has(kind):
		return _portraits[kind]
	var tex := _render_portrait(kind)
	_portraits[kind] = tex
	return tex


static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a >= 0.99:
		img.set_pixel(x, y, col)
		return
	var dst := img.get_pixel(x, y)
	img.set_pixel(x, y, dst.lerp(Color(col.r, col.g, col.b, 1.0), col.a))


static func _fill_oval(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color, shade_x: float = -0.35, shade_y: float = -0.35) -> void:
	var x0 := maxi(0, int(floor(cx - rx - 1.0)))
	var x1 := mini(img.get_width() - 1, int(ceil(cx + rx + 1.0)))
	var y0 := maxi(0, int(floor(cy - ry - 1.0)))
	var y1 := mini(img.get_height() - 1, int(ceil(cy + ry + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var nx := (float(x) - cx) / maxf(rx, 0.5)
			var ny := (float(y) - cy) / maxf(ry, 0.5)
			var d := nx * nx + ny * ny
			if d <= 1.0:
				var aa := clampf((1.0 - d) * 4.5, 0.0, 1.0)
				var lit := clampf(1.0 + (nx * shade_x + ny * shade_y) * 0.32 - d * 0.14, 0.65, 1.18)
				var c := Color(clampf(col.r * lit, 0.0, 1.0), clampf(col.g * lit, 0.0, 1.0), clampf(col.b * lit, 0.0, 1.0), col.a * aa)
				_blend_px(img, x, y, c)


static func _fill_rect_p(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y0 + h)):
		for x in range(maxi(0, x0), mini(img.get_width(), x0 + w)):
			_blend_px(img, x, y, col)


static func _draw_line_p(img: Image, a: Vector2, b: Vector2, thick: float, col: Color) -> void:
	var steps := maxi(4, int(ceil(a.distance_to(b) * 1.5)))
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		_fill_oval(img, p.x, p.y, thick, thick, col, 0.0, 0.0)


static func _render_portrait(kind: String) -> ImageTexture:
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg_top := Color(0.12, 0.14, 0.26)
	var bg_bot := Color(0.05, 0.06, 0.12)
	if kind == "aldric_living":
		bg_top = Color(0.24, 0.16, 0.42)
		bg_bot = Color(0.08, 0.06, 0.18)
	elif kind == "wishing_well":
		bg_top = Color(0.08, 0.28, 0.24)
		bg_bot = Color(0.04, 0.10, 0.12)
	elif kind == "kieran":
		bg_top = Color(0.14, 0.24, 0.42)
		bg_bot = Color(0.06, 0.09, 0.18)
	elif kind == "spriggan":
		bg_top = Color(0.22, 0.10, 0.16)
		bg_bot = Color(0.06, 0.04, 0.08)
	elif kind == "corvus":
		bg_top = Color(0.08, 0.22, 0.22)
		bg_bot = Color(0.03, 0.07, 0.09)
	elif kind == "morgrim":
		bg_top = Color(0.12, 0.26, 0.20)
		bg_bot = Color(0.04, 0.05, 0.09)
	elif kind == "borin":
		bg_top = Color(0.32, 0.14, 0.06)
		bg_bot = Color(0.10, 0.04, 0.04)
	elif kind == "lyra":
		bg_top = Color(0.14, 0.28, 0.44)
		bg_bot = Color(0.05, 0.09, 0.18)
	elif kind == "ignis":
		bg_top = Color(0.36, 0.12, 0.05)
		bg_bot = Color(0.10, 0.03, 0.03)
	elif kind == "valkor":
		bg_top = Color(0.14, 0.34, 0.48)
		bg_bot = Color(0.04, 0.08, 0.16)
	elif kind == "malakor":
		bg_top = Color(0.28, 0.12, 0.40)
		bg_bot = Color(0.08, 0.04, 0.12)

	# Radial twilight vignette background
	for y in sz:
		var t := float(y) / float(sz)
		var base := bg_top.lerp(bg_bot, t)
		for x in sz:
			var dx := (float(x) - 48.0) / 48.0
			var dy := (float(y) - 44.0) / 48.0
			var halo := exp(-(dx * dx + dy * dy) * 2.2)
			var c := base.lightened(halo * 0.18)
			img.set_pixel(x, y, c)

	var is_stone := kind in ["garrick", "bram", "torin", "aldric_stone", "cat"]

	if kind == "narrator" or kind == "kieran":
		# Glowing Golden Sun-Shard / Starlight Crest emblem!
		var core_col := Color(0.55, 0.88, 1.0) if kind == "kieran" else Color(1.0, 0.84, 0.36)
		var outer_col := Color(0.32, 0.56, 0.96) if kind == "kieran" else Color(0.68, 0.38, 0.92)
		_fill_oval(img, 48, 48, 34, 34, Color(outer_col.r, outer_col.g, outer_col.b, 0.28), 0.0, 0.0)
		_fill_oval(img, 48, 48, 22, 22, Color(core_col.r, core_col.g, core_col.b, 0.35), 0.0, 0.0)
		for y in range(14, 84):
			for x in range(26, 70):
				var dy := absf(float(y) - 48.0) / 34.0
				var dx := absf(float(x) - 48.0) / 18.0
				if dx + dy <= 1.0:
					var facet := 1.15 if x < 48 else 0.82
					var fc := core_col.lerp(Color(1.0, 0.98, 0.88), clampf(1.0 - (dx + dy), 0.0, 1.0) * 0.65)
					_blend_px(img, x, y, Color(clampf(fc.r * facet, 0.0, 1.0), clampf(fc.g * facet, 0.0, 1.0), clampf(fc.b * facet, 0.0, 1.0), 1.0))
	elif kind == "wishing_well":
		# Glowing emerald ripple pool + golden star coins
		_fill_oval(img, 48, 56, 32, 18, Color(0.18, 0.72, 0.58), 0.0, -0.4)
		_fill_oval(img, 48, 56, 22, 11, Color(0.38, 0.94, 0.76, 0.75), 0.0, 0.0)
		_fill_oval(img, 48, 32, 11, 11, Color(1.0, 0.84, 0.32))
		_fill_oval(img, 36, 40, 5, 5, Color(1.0, 0.92, 0.58))
		_fill_oval(img, 62, 38, 4, 4, Color(0.55, 1.0, 0.85))
	elif kind == "cat":
		# Sculpted stone cat portrait (pointed ears, whiskers, stone eyes)
		var st := Color(0.64, 0.68, 0.75)
		var st_d := Color(0.28, 0.32, 0.40)
		_draw_line_p(img, Vector2(28, 44), Vector2(24, 18), 6.0, st)
		_draw_line_p(img, Vector2(68, 44), Vector2(72, 18), 6.0, st)
		_fill_oval(img, 48, 54, 24, 22, st)
		_fill_oval(img, 39, 50, 5, 4, st_d)
		_fill_oval(img, 57, 50, 5, 4, st_d)
		_fill_oval(img, 48, 60, 6, 4, Color(0.50, 0.54, 0.60))
		_draw_line_p(img, Vector2(20, 58), Vector2(36, 60), 1.2, st_d)
		_draw_line_p(img, Vector2(60, 60), Vector2(76, 58), 1.2, st_d)
	elif kind == "spriggan" or kind == "morgrim" or kind == "ignis" or kind == "valkor" or kind == "malakor":
		# Distinct Boss & Foe Portraits: Spriggan, Morgrim (Emerald), Ignis-Vex (Molten), Valkor (Ice), Malakor (Eclipse)!
		var is_morg := kind == "morgrim"
		var is_ignis := kind == "ignis"
		var is_valk := kind == "valkor"
		var is_mal := kind == "malakor"
		var bark := Color(0.16, 0.12, 0.14) if is_ignis else (Color(0.24, 0.44, 0.62) if is_valk else (Color(0.18, 0.12, 0.26) if is_mal else (Color(0.16, 0.26, 0.22) if is_morg else Color(0.32, 0.24, 0.18))))
		var thorn := Color(0.36, 0.16, 0.08) if is_ignis else (Color(0.56, 0.84, 0.98) if is_valk else (Color(0.88, 0.70, 0.28) if is_mal else (Color(0.10, 0.36, 0.26) if is_morg else Color(0.18, 0.34, 0.18))))
		var glow_eye := Color(1.0, 0.56, 0.14) if is_ignis else (Color(0.54, 0.96, 1.0) if is_valk else (Color(1.0, 0.82, 0.34) if is_mal else (Color(0.28, 1.0, 0.72) if is_morg else Color(1.0, 0.36, 0.12))))
		_draw_line_p(img, Vector2(30, 34), Vector2(14, 10), 4.5, thorn)
		_draw_line_p(img, Vector2(66, 34), Vector2(82, 10), 4.5, thorn)
		if is_morg or is_ignis or is_valk or is_mal:
			_draw_line_p(img, Vector2(48, 28), Vector2(48, 8), 4.0, glow_eye)
		_fill_oval(img, 48, 52, 24, 26, bark)
		_fill_rect_p(img, 24, 38, 48, 7, thorn)
		_fill_oval(img, 37, 48, 6, 4, glow_eye, 0.0, 0.0)
		_fill_oval(img, 59, 48, 6, 4, glow_eye, 0.0, 0.0)
		_fill_rect_p(img, 34, 62, 28, 8, Color(0.06, 0.05, 0.07))
		for fx in [37, 44, 51, 58]:
			_fill_rect_p(img, fx, 62, 3, 5, Color(0.86, 0.90, 0.78))
	elif kind == "borin":
		# Master Forgemaster Borin (dwarven brass goggles helm, fiery red braided beard!)
		_fill_oval(img, 48, 92, 36, 22, Color(0.38, 0.18, 0.10))
		_fill_oval(img, 48, 50, 22, 24, Color(0.86, 0.68, 0.56))
		_fill_oval(img, 48, 72, 20, 16, Color(0.68, 0.26, 0.10)) # Fiery braided beard!
		_draw_line_p(img, Vector2(34, 58), Vector2(62, 58), 3.4, Color(0.74, 0.30, 0.12))
		_fill_oval(img, 48, 28, 26, 13, Color(0.44, 0.34, 0.22)) # Forged helm
		_fill_oval(img, 38, 34, 7, 7, Color(0.92, 0.74, 0.30)) # Left brass goggle
		_fill_oval(img, 58, 34, 7, 7, Color(0.92, 0.74, 0.30)) # Right brass goggle
		_fill_oval(img, 38, 34, 4, 4, Color(1.0, 0.68, 0.24), 0.0, 0.0)
		_fill_oval(img, 58, 34, 4, 4, Color(1.0, 0.68, 0.24), 0.0, 0.0)
		for ex in [39, 57]:
			_fill_oval(img, ex, 48, 4.5, 3.2, Color(0.96, 0.95, 0.92), 0.0, 0.0)
			_fill_oval(img, ex, 48, 2.4, 2.4, Color(0.84, 0.42, 0.12), 0.0, 0.0)
	elif kind == "lyra":
		# Astronomer Lyra (frost-cloaked stargazer with silver astrolabe circlet!)
		_fill_oval(img, 48, 92, 36, 24, Color(0.24, 0.42, 0.64))
		_fill_oval(img, 48, 48, 25, 28, Color(0.18, 0.28, 0.46)) # Silver-blue hood
		_fill_oval(img, 48, 50, 19, 22, Color(0.88, 0.76, 0.68))
		_fill_oval(img, 48, 32, 22, 6, Color(0.82, 0.90, 0.98)) # Silver star circlet
		_fill_oval(img, 48, 31, 4.5, 4.5, Color(0.55, 0.96, 1.0), 0.0, 0.0) # Star gem!
		for ex in [39, 57]:
			_fill_oval(img, ex, 48, 4.8, 3.4, Color(0.96, 0.96, 0.98), 0.0, 0.0)
			_fill_oval(img, ex, 48, 2.6, 2.6, Color(0.36, 0.74, 0.96), 0.0, 0.0)
			_blend_px(img, ex - 1, 46, Color.WHITE)
		_draw_line_p(img, Vector2(42, 63), Vector2(54, 63), 1.6, Color(0.76, 0.48, 0.50))
	elif kind == "corvus":
		# Hooded Marsh Ferryman Corvus (lantern glow under weathered cowl!)
		var cowl := Color(0.14, 0.22, 0.24)
		_fill_oval(img, 48, 90, 36, 24, cowl)
		_fill_oval(img, 48, 46, 28, 30, cowl)
		_fill_oval(img, 48, 50, 19, 21, Color(0.76, 0.62, 0.50))
		_fill_oval(img, 48, 70, 14, 11, Color(0.45, 0.48, 0.52)) # Silver-gray trim beard
		_fill_oval(img, 39, 48, 4.5, 3.2, Color(0.95, 0.94, 0.88), 0.0, 0.0)
		_fill_oval(img, 57, 48, 4.5, 3.2, Color(0.95, 0.94, 0.88), 0.0, 0.0)
		_fill_oval(img, 39, 48, 2.5, 2.5, Color(0.32, 0.84, 0.72), 0.0, 0.0)
		_fill_oval(img, 57, 48, 2.5, 2.5, Color(0.32, 0.84, 0.72), 0.0, 0.0)
		_draw_line_p(img, Vector2(33, 42), Vector2(44, 43), 1.8, Color(0.38, 0.40, 0.46))
		_draw_line_p(img, Vector2(52, 43), Vector2(63, 42), 1.8, Color(0.38, 0.40, 0.46))
		_fill_oval(img, 76, 68, 8, 10, Color(1.0, 0.78, 0.30, 0.85), 0.0, 0.0) # Warm lantern glow!
	else:
		# Humanoid Portrait: Rowan, Living/Stone Aldric, Garrick, Bram, Torin!
		var skin := Color(0.62, 0.66, 0.74) if is_stone else Color(0.88, 0.73, 0.60)
		var hair := Color(0.42, 0.46, 0.54) if is_stone else (Color(0.84, 0.86, 0.92) if kind == "aldric_living" else Color(0.24, 0.15, 0.10))
		var cloak := Color(0.46, 0.50, 0.58) if is_stone else (Color(0.28, 0.20, 0.56) if kind == "aldric_living" else Color(0.22, 0.30, 0.46))
		var iris := Color(0.22, 0.25, 0.32) if is_stone else (Color(1.0, 0.82, 0.32) if kind == "aldric_living" else Color(0.26, 0.50, 0.78))

		# Shoulders & Collar
		_fill_oval(img, 48, 92, 34, 22, cloak)
		if kind == "rowan" or kind == "aldric_living":
			_fill_oval(img, 48, 80, 7, 7, Color(0.96, 0.78, 0.30)) # Gold clasp
		# Neck & Face Oval
		_fill_rect_p(img, 41, 66, 14, 14, skin.darkened(0.14))
		_fill_oval(img, 48, 48, 21, 25, skin)
		# Rosy cheek warmth for living characters
		if not is_stone:
			_fill_oval(img, 34, 53, 6, 4, Color(0.88, 0.52, 0.46, 0.24), 0.0, 0.0)
			_fill_oval(img, 62, 53, 6, 4, Color(0.88, 0.52, 0.46, 0.24), 0.0, 0.0)

		# Eyes (Sclera + Iris + Pupil + Catchlight!)
		var sclera := Color(0.52, 0.56, 0.64) if is_stone else Color(0.96, 0.95, 0.92)
		for ex in [39, 57]:
			_fill_oval(img, ex, 46, 5.2, 3.6, sclera, 0.0, 0.0)
			_fill_oval(img, ex, 46, 3.2, 3.2, iris, 0.0, 0.0)
			if not is_stone:
				_fill_oval(img, ex, 46, 1.6, 1.6, Color(0.08, 0.09, 0.12), 0.0, 0.0)
				_blend_px(img, ex - 1, 44, Color(1.0, 1.0, 1.0))
		# Eyebrows
		_draw_line_p(img, Vector2(33, 40), Vector2(44, 41 if kind == "torin" else 39), 1.8, hair)
		_draw_line_p(img, Vector2(52, 41 if kind == "torin" else 39), Vector2(63, 40), 1.8, hair)
		# Nose shadow
		_draw_line_p(img, Vector2(48, 46), Vector2(47, 55), 1.6, skin.darkened(0.18))
		_fill_oval(img, 48, 56, 3.5, 2.2, skin.darkened(0.12))

		# Mouth & Facial Hair / Hats
		if kind == "garrick":
			_fill_oval(img, 48, 63, 5.0, 5.5, Color(0.22, 0.25, 0.32)) # alarmed shout
			_fill_oval(img, 48, 28, 26, 14, Color(0.52, 0.56, 0.64)) # kettle helm dome
			_fill_rect_p(img, 16, 30, 64, 6, Color(0.46, 0.50, 0.58)) # helm brim
			_fill_rect_p(img, 46, 34, 4, 16, Color(0.46, 0.50, 0.58)) # nasal bar
		elif kind == "bram":
			_fill_oval(img, 48, 65, 4.0, 4.2, Color(0.22, 0.25, 0.32)) # surprised O
			_draw_line_p(img, Vector2(35, 60), Vector2(47, 58), 3.0, hair)
			_draw_line_p(img, Vector2(49, 58), Vector2(61, 60), 3.0, hair)
			_fill_oval(img, 48, 22, 24, 14, Color(0.72, 0.76, 0.82)) # baker cap
		elif kind == "torin":
			_fill_oval(img, 48, 69, 17, 14, hair) # heavy braided beard
			_fill_rect_p(img, 26, 28, 44, 6, Color(0.36, 0.38, 0.44)) # headband
		elif kind == "aldric_living" or kind == "aldric_stone":
			_fill_oval(img, 48, 72, 18, 18, hair) # flowing wizard beard
			_draw_line_p(img, Vector2(36, 59), Vector2(48, 57), 2.8, hair)
			_draw_line_p(img, Vector2(48, 57), Vector2(60, 59), 2.8, hair)
			var hat_c := Color(0.42, 0.46, 0.54) if is_stone else Color(0.30, 0.22, 0.64)
			var gold_c := Color(0.56, 0.60, 0.68) if is_stone else Color(0.96, 0.78, 0.30)
			_fill_oval(img, 48, 30, 34, 6, hat_c)
			_fill_rect_p(img, 32, 23, 32, 6, gold_c)
			_draw_line_p(img, Vector2(34, 24), Vector2(54, 6), 8.0, hat_c)
		else:
			# Rowan's noble lip line + layered tousled medieval hair
			_draw_line_p(img, Vector2(42, 62), Vector2(54, 62), 1.5, Color(0.68, 0.44, 0.38))
			_fill_oval(img, 48, 29, 23, 14, hair)
			_fill_oval(img, 28, 39, 7, 14, hair)
			_fill_oval(img, 68, 39, 7, 14, hair)
			_draw_line_p(img, Vector2(32, 28), Vector2(46, 35), 4.5, hair)
			_draw_line_p(img, Vector2(50, 26), Vector2(64, 34), 4.2, hair)

	# Ornate brass bezel frame around portrait
	var gold := Color(0.84, 0.66, 0.32)
	var gold_d := Color(0.46, 0.35, 0.16)
	for i in sz:
		img.set_pixel(i, 0, gold)
		img.set_pixel(i, 1, gold_d)
		img.set_pixel(i, sz - 1, gold)
		img.set_pixel(i, sz - 2, gold_d)
		img.set_pixel(0, i, gold)
		img.set_pixel(1, i, gold_d)
		img.set_pixel(sz - 1, i, gold)
		img.set_pixel(sz - 2, i, gold_d)

	return ImageTexture.create_from_image(img)


# ============================================================================
# PAINTERLY 512x512 WRAPPED 3D CHARACTER FACE TEXTURES (Stylized AA Portrait!)
# UV center (u=0.5, v=0.5) maps straight to front of sculpted anatomical head!
# ============================================================================
static func get_face_texture(style: String, is_stone: bool = false) -> ImageTexture:
	var key := "%s|%s" % [style, str(is_stone)]
	if _face_textures.has(key):
		return _face_textures[key]
	var tex := _render_face_texture(style, is_stone)
	_face_textures[key] = tex
	return tex


static func _draw_curve_p(img: Image, p0: Vector2, p1: Vector2, p2: Vector2, r_start: float, r_mid: float, r_end: float, col: Color) -> void:
	var steps := maxi(10, int(ceil((p0.distance_to(p1) + p1.distance_to(p2)) * 1.6)))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var omt := 1.0 - t
		var pt := p0 * (omt * omt) + p1 * (2.0 * omt * t) + p2 * (t * t)
		var rad := lerpf(r_start, r_mid, t * 2.0) if t < 0.5 else lerpf(r_mid, r_end, (t - 0.5) * 2.0)
		_fill_oval(img, pt.x, pt.y, rad, rad, col, 0.0, 0.0)


static func _render_face_texture(style: String, is_stone: bool) -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)

	var skin := Color(0.56, 0.60, 0.67) if is_stone else Color(0.80, 0.62, 0.50)
	if not is_stone:
		if style == "forgemaster":
			skin = Color(0.80, 0.58, 0.46)
		elif style == "astronomer":
			skin = Color(0.86, 0.72, 0.63)
		elif style == "ferryman":
			skin = Color(0.73, 0.58, 0.46)
		elif style == "wizard_living":
			skin = Color(0.82, 0.67, 0.56)
	var hair_col := Color(0.40, 0.44, 0.52) if is_stone else (
		Color(0.88, 0.90, 0.95) if style == "wizard_living" else (
		Color(0.68, 0.25, 0.10) if style == "forgemaster" else (
		Color(0.44, 0.48, 0.54) if style == "ferryman" else (
		Color(0.24, 0.22, 0.32) if style == "astronomer" else Color(0.22, 0.14, 0.09)))))
	var iris_col := Color(0.24, 0.28, 0.36) if is_stone else (
		Color(0.18, 0.50, 0.84) if style == "hero" else (
		Color(0.96, 0.78, 0.26) if style == "wizard_living" else (
		Color(0.22, 0.72, 0.62) if style == "ferryman" else (
		Color(0.80, 0.42, 0.14) if style == "forgemaster" else Color(0.32, 0.72, 0.96)))))

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.seed = hash("face_" + style) & 0x7FFFFFFF

	# Fast-fill base tone, then render smooth painterly subsurface/AO shading across the face & temples!
	img.fill(hair_col if not is_stone else skin.darkened(0.14))
	var inv_sz := 1.0 / float(sz)
	var y_start := int(sz * 0.24)
	var y_end := int(sz * 0.88)
	var x_start := int(sz * 0.24)
	var x_end := int(sz * 0.76)

	for y in range(y_start, sz):
		var vf := float(y) * inv_sz
		var in_face_y := y <= y_end
		for x in range(x_start, x_end):
			var uf := float(x) * inv_sz
			var n := (noise.get_noise_2d(x, y) + 1.0) * 0.5
			var c := skin.lerp(skin.darkened(0.07), (1.0 - n) * 0.42)

			# Soft natural hairline fade across crown & side temples
			var hair_line := 0.325 + pow((uf - 0.5) * 2.2, 2.0) * 0.035
			if vf < hair_line:
				c = c.lerp(hair_col, clampf((hair_line - vf) * 14.0, 0.0, 0.98))

			# Smooth temple/cheek side falloff & under-jaw ambient depth
			var side_fade := clampf((absf(uf - 0.5) - 0.115) * 2.4, 0.0, 0.26)
			c = c.darkened(side_fade)
			if vf > 0.65:
				c = c.darkened(clampf((vf - 0.65) * 0.72, 0.0, 0.28))

			if not is_stone and in_face_y:
				# Gentle warm forehead/brow-center light & soft cheek subsurface warmth
				var fh_x := (uf - 0.50) / 0.075
				var fh_y := (vf - 0.39) / 0.036
				c = c.lightened(exp(-(fh_x * fh_x + fh_y * fh_y)) * 0.075)

				var dx_l := (uf - 0.402) / 0.056
				var dx_r := (uf - 0.598) / 0.056
				var dy_c := (vf - 0.545) / 0.044
				var blush := maxf(exp(-(dx_l * dx_l + dy_c * dy_c)), exp(-(dx_r * dx_r + dy_c * dy_c)))
				var blush_col := Color(0.84, 0.46, 0.44) if style == "astronomer" else Color(0.80, 0.45, 0.36)
				c = c.lerp(blush_col, blush * (0.24 if style == "astronomer" else 0.19))

				# Soft orbital eye-socket ambient occlusion (replaces harsh lines!)
				var ds_l := (uf - 0.434) / 0.045
				var ds_r := (uf - 0.566) / 0.045
				var dy_s := (vf - 0.452) / 0.034
				var sock := maxf(exp(-(ds_l * ds_l + dy_s * dy_s)), exp(-(ds_r * ds_r + dy_s * dy_s)))
				c = c.darkened(sock * 0.19)

				# Pure painterly sculpted nose shading (zero harsh drawn sticks — blends cleanly with 3D geometry!)
				var nb_x := (uf - 0.50) / 0.011
				var nb_y := (vf - 0.515) / 0.050
				c = c.lightened(exp(-(nb_x * nb_x + nb_y * nb_y)) * 0.12)
				# Subtle side-of-nose soft shading gradients
				var ns_l := (uf - 0.478) / 0.012
				var ns_r := (uf - 0.522) / 0.012
				var ns_y := (vf - 0.522) / 0.040
				var nose_sides := maxf(exp(-(ns_l * ns_l + ns_y * ns_y)), exp(-(ns_r * ns_r + ns_y * ns_y)))
				c = c.darkened(nose_sides * 0.13)
				# Warm rosy tip & soft sculpted underside shadow
				var nt_x := (uf - 0.50) / 0.018
				var nt_y := (vf - 0.562) / 0.014
				c = c.lerp(Color(0.86, 0.54, 0.44), exp(-(nt_x * nt_x + nt_y * nt_y)) * 0.14)
				var dn_x := (uf - 0.50) / 0.026
				var dn_y := (vf - 0.583) / 0.014
				c = c.darkened(exp(-(dn_x * dn_x + dn_y * dn_y)) * 0.24)

				# Subtle philtrum highlight & confident chin / under-lip cleft shadow
				var ph_x := (uf - 0.50) / 0.011
				var ph_y := (vf - 0.605) / 0.014
				c = c.darkened(exp(-(ph_x * ph_x + ph_y * ph_y)) * 0.08)
				var dl_x := (uf - 0.50) / 0.025
				var dl_y := (vf - 0.664) / 0.013
				c = c.darkened(exp(-(dl_x * dl_x + dl_y * dl_y)) * 0.22)
				var ch_x := (uf - 0.50) / 0.032
				var ch_y := (vf - 0.700) / 0.022
				c = c.lightened(exp(-(ch_x * ch_x + ch_y * ch_y)) * 0.08)

			img.set_pixel(x, y, c)

	# ------------------------------------------------------------------
	# EXPRESSIVE STYLIZED AA HERO EYES (512px space: natural almond, upper-lid shadow, luminous iris!)
	# ------------------------------------------------------------------
	var eye_y := 238.0
	var sclera_col := Color(0.64, 0.68, 0.74) if is_stone else Color(0.95, 0.93, 0.90)
	var lash_col := Color(0.22, 0.25, 0.32) if is_stone else Color(0.08, 0.05, 0.04)
	var lid_crease := skin.darkened(0.28)
	var eye_ry := 10.2 if style == "astronomer" else 9.4

	for side: float in [-1.0, 1.0]:
		var ex: float = 256.0 + side * 34.0
		var in_x: float = ex - side * 15.8
		var out_x: float = ex + side * 16.4
		var mid_x: float = ex - side * 1.2

		# Soft curved upper eyelid crease fold
		_draw_curve_p(img, Vector2(in_x + side * 2.5, eye_y - 10.8), Vector2(mid_x, eye_y - 14.8), Vector2(out_x - side * 1.5, eye_y - 10.0), 0.9, 1.8, 1.0, Color(lid_crease.r, lid_crease.g, lid_crease.b, 0.65))

		# Almond sclera with soft warm inner tear-duct corner & natural upper-lid shadow gradient!
		_fill_oval(img, ex, eye_y, 15.6, eye_ry, sclera_col, 0.0, 0.28)
		if not is_stone:
			_fill_oval(img, in_x + side * 2.2, eye_y + 1.0, 2.8, 2.0, Color(0.84, 0.56, 0.52, 0.45), 0.0, 0.0)

		# Deep dark limbal ring + rich multi-tone radial iris + luminous lower crescent + pupil!
		var ir_r := 8.8 if style == "astronomer" else 8.4
		_fill_oval(img, ex, eye_y + 0.5, ir_r + 1.0, ir_r + 0.6, iris_col.darkened(0.58), 0.0, 0.0)
		_fill_oval(img, ex, eye_y + 0.6, ir_r - 0.2, ir_r - 0.5, iris_col, 0.0, 0.34)
		if not is_stone:
			# Luminous sunlit lower iris crescent (signature AA RPG eye warmth!)
			_fill_oval(img, ex, eye_y + 3.2, ir_r * 0.68, ir_r * 0.46, iris_col.lightened(0.32), 0.0, 0.0)
			# Soft upper-eyelid cast shadow across top of sclera & iris (adds huge 3D depth!)
			_fill_oval(img, ex, eye_y - 5.2, 13.5, 4.4, Color(0.10, 0.12, 0.18, 0.36), 0.0, 0.0)
			# Crisp deep pupil
			_fill_oval(img, ex, eye_y + 0.6, 3.9, 3.9, Color(0.04, 0.04, 0.07), 0.0, 0.0)
			# Primary & secondary specular catchlights
			_fill_oval(img, ex - 3.0, eye_y - 2.4, 2.5, 2.2, Color(1.0, 1.0, 1.0, 0.96), 0.0, 0.0)
			_fill_oval(img, ex + 2.8, eye_y + 2.8, 1.2, 1.1, Color(0.88, 0.96, 1.0, 0.68), 0.0, 0.0)

		# Smooth curved tapered upper lashline + subtle lower lash rim
		_draw_curve_p(img, Vector2(in_x, eye_y + 0.6), Vector2(mid_x, eye_y - eye_ry - 1.2), Vector2(out_x, eye_y - 0.8), 1.4, 3.0, 2.2, lash_col)
		var lower_c := skin.darkened(0.30)
		_draw_curve_p(img, Vector2(in_x + side * 3.0, eye_y + eye_ry - 2.2), Vector2(ex, eye_y + eye_ry + 0.6), Vector2(out_x - side * 2.5, eye_y + eye_ry - 2.0), 0.7, 1.3, 0.8, Color(lower_c.r, lower_c.g, lower_c.b, 0.65))

		# Natural feathered curved eyebrows (expressive heroic arch!)
		var brow_lift := -3.0 if style == "baker" else (2.4 if style in ["guard", "blacksmith", "forgemaster"] else 0.0)
		var b_p0 := Vector2(ex - side * 17.2, eye_y - 19.5 + brow_lift)
		var b_p1 := Vector2(ex + side * 4.5, eye_y - 24.5 + brow_lift * 0.35)
		var b_p2 := Vector2(ex + side * 19.5, eye_y - 19.5)
		var b_thick := 3.6 if style == "astronomer" else 4.6
		_draw_curve_p(img, b_p0, b_p1, b_p2, b_thick * 0.88, b_thick, b_thick * 0.42, Color(hair_col.r, hair_col.g, hair_col.b, 0.92))

	# Subtle sculpted soft nostrils (NO harsh vertical nose-side lines!)
	var nos_col := skin.darkened(0.36)
	_fill_oval(img, 248.5, 294.5, 4.4, 2.2, Color(nos_col.r, nos_col.g, nos_col.b, 0.72), 0.0, 0.0)
	_fill_oval(img, 263.5, 294.5, 4.4, 2.2, Color(nos_col.r, nos_col.g, nos_col.b, 0.72), 0.0, 0.0)

	# ------------------------------------------------------------------
	# NATURAL EXPRESSIVE MOUTH & CUPID'S-BOW LIPS (y ~ 326)
	# ------------------------------------------------------------------
	var lip_col := Color(0.42, 0.45, 0.52) if is_stone else (Color(0.72, 0.42, 0.42) if style == "astronomer" else Color(0.66, 0.42, 0.36))
	if style == "guard":
		_fill_oval(img, 256.0, 326.0, 11.5, 11.8, Color(0.16, 0.18, 0.24), 0.0, 0.0)
		_fill_oval(img, 256.0, 326.0, 8.5, 8.8, Color(0.08, 0.09, 0.13), 0.0, 0.0)
	elif style == "baker":
		_fill_oval(img, 256.0, 328.0, 8.6, 8.8, Color(0.16, 0.18, 0.24), 0.0, 0.0)
		_draw_curve_p(img, Vector2(226.0, 316.0), Vector2(242.0, 309.0), Vector2(255.0, 313.0), 3.2, 5.4, 4.6, hair_col)
		_draw_curve_p(img, Vector2(257.0, 313.0), Vector2(270.0, 309.0), Vector2(286.0, 316.0), 4.6, 5.4, 3.2, hair_col)
	else:
		# Upper lip Cupid's bow + warm lower lip fullness + soft lip-parting line + subtle corner smile!
		_fill_oval(img, 251.5, 321.8, 8.8, 3.0, Color(lip_col.r, lip_col.g, lip_col.b, 0.78), 0.0, -0.3)
		_fill_oval(img, 260.5, 321.8, 8.8, 3.0, Color(lip_col.r, lip_col.g, lip_col.b, 0.78), 0.0, -0.3)
		_fill_oval(img, 256.0, 328.6, 12.2, 4.0, Color(lip_col.lightened(0.08).r, lip_col.lightened(0.08).g, lip_col.lightened(0.08).b, 0.80), 0.0, -0.4)
		if not is_stone:
			_fill_oval(img, 256.0, 328.0, 6.2, 1.8, Color(0.96, 0.82, 0.76, 0.28), 0.0, 0.0)
		var part_c := lip_col.darkened(0.42)
		_draw_curve_p(img, Vector2(236.5, 323.5), Vector2(256.0, 326.0), Vector2(275.5, 323.5), 1.2, 2.0, 1.2, Color(part_c.r, part_c.g, part_c.b, 0.90))
		# Soft subtle corner dimples
		_fill_oval(img, 235.5, 323.8, 2.4, 1.8, Color(part_c.r, part_c.g, part_c.b, 0.42), 0.0, 0.0)
		_fill_oval(img, 276.5, 323.8, 2.4, 1.8, Color(part_c.r, part_c.g, part_c.b, 0.42), 0.0, 0.0)
		# Soft lower-lip cast shadow
		var sh_c := skin.darkened(0.30)
		_draw_curve_p(img, Vector2(246.0, 335.2), Vector2(256.0, 336.4), Vector2(266.0, 335.2), 1.0, 1.8, 1.0, Color(sh_c.r, sh_c.g, sh_c.b, 0.55))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
