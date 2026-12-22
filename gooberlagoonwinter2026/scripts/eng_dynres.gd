extends Node
## Dynamic resolution: keeps the GPU inside a 60 fps budget. When the
## measured GPU time stays over budget, the 3D view renders at a lower scale
## (FSR 1 upscaling, the HUD stays sharp); when there's headroom again it
## climbs back to native. Never goes below MIN_SCALE.
## Off with -- --nodynres, during --shot/--perf runs, or when
## Game.settings["dyn_res"] is false (for a settings toggle).

const BUDGET_MS := 15.0       # above this for a while -> step down
const HEADROOM_MS := 10.5     # below this for a while -> step up
const MIN_SCALE := 0.7
const STEP_DOWN := 0.1
const STEP_UP := 0.05

var vp: Viewport
var vrid: RID
var acc := 0.0
var n := 0
var over_t := 0.0
var under_t := 0.0
var scale := 1.0
var active := true


func _init() -> void:
	name = "EngDynRes"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--nodynres" or a == "--perf" or a.begins_with("--shot"):
			active = false
	if DisplayServer.get_name() == "headless":
		active = false
	vp = get_viewport()
	vrid = vp.get_viewport_rid()
	if active:
		RenderingServer.viewport_set_measure_render_time(vrid, true)


func _enabled() -> bool:
	if not active:
		return false
	var s = Game.get("settings")
	if s is Dictionary and s.has("dyn_res"):
		return bool(s["dyn_res"])
	return true


func _process(delta: float) -> void:
	if not _enabled():
		if scale != 1.0:
			_apply(1.0)
		return
	var g := RenderingServer.viewport_get_measured_render_time_gpu(vrid)
	if g <= 0.0:
		return
	acc += g
	n += 1
	if n < 20:
		return
	var avg := acc / n
	var dt := delta * n
	acc = 0.0
	n = 0
	if avg > BUDGET_MS:
		over_t += dt
		under_t = 0.0
	elif scale < 1.0 and avg * pow((scale + STEP_UP) / scale, 2.0) < HEADROOM_MS:
		under_t += dt
		over_t = 0.0
	else:
		over_t = 0.0
		under_t = 0.0
	if over_t > 1.5 and scale > MIN_SCALE + 0.001:
		over_t = 0.0
		_apply(maxf(MIN_SCALE, scale - STEP_DOWN))
	elif under_t > 4.0 and scale < 1.0:
		under_t = 0.0
		_apply(minf(1.0, scale + STEP_UP))


func _apply(s: float) -> void:
	scale = s
	if OS.is_debug_build():
		print("DYNRES 3D scale -> %.2f" % s)
	if s >= 0.999:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = s
