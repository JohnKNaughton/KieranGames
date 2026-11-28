extends Node
## Global wind. Writes Game.wind_dir (unit Vector2 on XZ, the way the wind
## blows) and Game.wind_strength (0..1, 0.5 = normal breeze).
## The heading drifts gently all the time and makes a bigger, smooth turn every
## few minutes; rain freshens it, storms make it strong and gusty.
## Tests can pin the wind with Game.set_meta("wind_lock", true).

var angle := 0.0          # current heading (radians, atan2(z, x))
var target := 0.0         # heading it is turning towards
var shift_t := 0.0
var t := 0.0
var gust := 0.0
var gust_t := 0.0
var called := 0.0         # >0: holding a wind the player called (seconds left)
var swing := 0.0          # >0: fast swing towards a called wind
var wander_k := 1.0


func _init() -> void:
	name = "EngWind"


func _ready() -> void:
	angle = randf() * TAU
	target = angle
	shift_t = randf_range(120.0, 240.0)
	_write(0.5)


func _process(delta: float) -> void:
	if Game.has_meta("wind_lock"):
		return
	t += delta
	var m = Game.main
	var storm: float = float(m.storm_amt) if m and "storm_amt" in m else 0.0
	var wet: float = float(m.weather_amt) if m and "weather_amt" in m else 0.0
	# every few minutes the wind swings round to a new quarter
	shift_t -= delta
	called = maxf(0.0, called - delta)
	swing = maxf(0.0, swing - delta)
	if shift_t <= 0.0:
		shift_t = randf_range(150.0, 300.0) * (0.5 if storm > 0.5 else 1.0)
		target = angle + randf_range(0.5, 2.0) * (1.0 if randf() < 0.5 else -1.0)
	# smooth turn (about a minute for a big swing) plus a slow wander
	angle = lerp_angle(angle, target, 1.0 - exp(-(3.0 if swing > 0.0 else 0.04) * delta))
	var wander := sin(t * 0.031) * 0.12 + sin(t * 0.077 + 1.3) * 0.05
	wander_k = lerpf(wander_k, 0.0 if called > 0.0 else 1.0, 1.0 - exp(-2.0 * delta))
	wander *= wander_k   # a called wind blows true
	# gusts: brief puffs, much stronger and more frequent in a storm
	gust_t -= delta
	if gust_t <= 0.0:
		gust_t = randf_range(2.0, 5.0) * (0.5 if storm > 0.5 else 1.0)
		gust = randf_range(0.0, 0.08 + 0.2 * storm)
	gust = move_toward(gust, 0.0, delta * 0.06)
	var base := 0.5 + 0.06 * sin(t * 0.05) + 0.12 * wet + 0.25 * storm
	if called > 0.0:
		base = 0.5
		gust = minf(gust, 0.05)
	angle = wrapf(angle, -PI, PI)
	var a := angle + wander * (1.0 + storm)
	Game.wind_dir = Vector2(cos(a), sin(a))
	_write(base + gust)


## Summoned wind: swing to `dir` in ~1.5 s, hold it ~3.5 min (Game.call_wind).
func call_wind(dir: Vector2) -> void:
	target = atan2(dir.y, dir.x)
	swing = 1.6
	called = 210.0
	shift_t = 210.0


func _write(s: float) -> void:
	Game.wind_strength = clampf(s, 0.0, 1.0)
	if Game.wind_dir.length() < 0.5:
		Game.wind_dir = Vector2(cos(angle), sin(angle))
