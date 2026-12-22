class_name CameraRig extends Node3D

## Free-rotating RTS camera. Node structure (built in main.tscn):
##   CameraRig (this, yaw)  ->  Pitch (Node3D)  ->  Camera3D (pulled back by boom)
##
## Controls: WASD pan (camera-relative), screen-edge scroll, Q/E yaw rotation,
## mouse-wheel zoom (boom distance clamped; close in the camera tilts towards a side
## view, see near_boom). The rig's Y follows the terrain
## height beneath it so the camera stays above the ground.

@export var pan_speed: float = 40.0
@export var edge_scroll_speed: float = 40.0
@export var edge_margin: int = 8            # px from screen edge that triggers scroll
@export var rotate_speed: float = 1.8       # radians/second
@export var zoom_step: float = 4.0
@export var min_boom: float = 8.0
@export var max_boom: float = 90.0
## One extra zoom stage beyond max_boom (user request 2026-11-16): at max_boom one
## more wheel tick jumps out to max_boom * far_boom_factor, one tick back returns to
## max_boom. 1.0 or less switches the stage off. The audio distances in AudioSlots
## are calibrated against this farthest boom (test_audio_priority).
@export var far_boom_factor: float = 1.3
@export var pitch_degrees: float = -55.0
## Near range below min_boom (user request 2026-12-22, for the campaign's cutscenes, on
## the wheel too): from min_boom in to near_boom the camera tilts from pitch_degrees to
## near_pitch_degrees and looks near_focus_height metres above the ground instead of at
## the feet, so the figures are seen from the side. From min_boom outwards the view is
## the one it always was. near_boom 0 (or min_boom and more) switches the range off.
@export var near_boom: float = 4.0
@export var near_pitch_degrees: float = -20.0
@export var near_focus_height: float = 1.0
@export var near_zoom_step: float = 0.5
## The tilted camera keeps this far above the ground (metres); on a slope that rises
## behind it it tilts less, at most back to pitch_degrees.
@export var near_ground_clearance: float = 0.8
@export var height_offset: float = 0.0      # extra Y above terrain
@export var edge_scroll_enabled: bool = true

## How far past the disc's rim the rig may pan, so the edge can be viewed head-on
## instead of clinging to the screen border.
const PAN_RIM_OVERSHOOT: float = 12.0

var _boom: float = 45.0
## Main menu background (user spec 2026-12-12): with an orbit speed other than 0
## the rig ignores every input and only turns about itself at this many radians
## per second (start_orbit); the camera circles the battle at the rig's position.
var orbit_speed: float = 0.0

@onready var _pitch: Node3D = $Pitch
@onready var _camera: Camera3D = $Pitch/Camera3D


func _ready() -> void:
	_pitch.rotation_degrees.x = pitch_degrees
	_apply_boom()


## Cutscenes of the campaign missions (2026-12-20): while locked the rig takes no pan,
## turn or zoom input; MissionDirector moves it through set_view().
var input_locked: bool = false


func boom() -> float:
	return _boom


## How far into the near range the view at `p_boom` is: 0 from min_boom outwards, 1 at
## near_boom, eased at both ends. Pure, so it is testable without a node.
static func near_share(p_boom: float, near: float, lo: float) -> float:
	if near <= 0.0 or near >= lo or p_boom >= lo:
		return 0.0
	return smoothstep(0.0, 1.0, (lo - p_boom) / (lo - near))


## Puts the view at `pos` (ground point) and `p_boom` metres out, at once. Works while
## the tree is paused too (a frozen cutscene), so it follows the ground itself.
func set_view(pos: Vector3, p_boom: float) -> void:
	global_position.x = pos.x
	global_position.z = pos.z
	_boom = p_boom
	if is_node_ready():
		_apply_boom()
	_clamp_to_terrain()


func _process(delta: float) -> void:
	if orbit_speed != 0.0:
		rotation.y = wrapf(rotation.y + orbit_speed * delta, -PI, PI)
		_clamp_to_terrain()
		return
	if input_locked:
		_clamp_to_terrain()
		return
	_handle_rotation(delta)
	_handle_pan(delta)
	_clamp_to_terrain()


## Turns the rig into the menu's orbit camera: no input any more, `boom` metres
## out at `pitch` degrees, turning by `speed` radians per second. `side_shift`
## moves the picture sideways (Camera3D.h_offset, metres; negative = the rig's
## point appears right of the screen centre, beside a centred menu panel).
func start_orbit(speed: float, boom: float, pitch: float, side_shift: float = 0.0) -> void:
	orbit_speed = speed
	edge_scroll_enabled = false
	_boom = boom
	pitch_degrees = pitch
	if is_node_ready():
		_pitch.rotation_degrees.x = pitch_degrees
		_camera.h_offset = side_shift
		_apply_boom()


func _unhandled_input(event: InputEvent) -> void:
	if orbit_speed != 0.0 or input_locked:
		return
	if event.is_action_pressed("camera_zoom_in"):
		_zoom(-1)
	elif event.is_action_pressed("camera_zoom_out"):
		_zoom(1)


## Golem overdrive (user trial 2026-12-10): beyond the far stage the wheel zooms on by
## OVERDRIVE_ZOOM_FACTOR per tick up to overdrive_max_boom (0 = off), so a 1-km golem fits
## on screen; the far plane is pushed out with it. Since 2026-12-15 only while a golem in the
## overdrive stands taller than 80 m (Main._tick_overdrive_zoom switches it on and off).
const OVERDRIVE_ZOOM_FACTOR: float = 1.4
## Seconds the view takes back to the far stage when the extra zoom goes away.
const OVERDRIVE_ZOOM_BACK_TIME: float = 0.6
var overdrive_max_boom: float = 0.0


func enable_overdrive_zoom(p_max_boom: float) -> void:
	overdrive_max_boom = p_max_boom
	if _camera != null:
		_camera.far = maxf(_camera.far, p_max_boom * 3.0)


## Takes the extra zoom away again; a view beyond the far stage glides back to it.
func disable_overdrive_zoom() -> void:
	if overdrive_max_boom <= 0.0:
		return
	overdrive_max_boom = 0.0
	var far_boom: float = maxf(max_boom, max_boom * far_boom_factor)
	if _boom <= far_boom + 0.001:
		return
	if _glide != null:
		_glide.kill()
	var from_boom: float = _boom
	_glide = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_method(func(t: float) -> void:
		_boom = lerpf(from_boom, far_boom, t)
		_apply_boom(), 0.0, 1.0, OVERDRIVE_ZOOM_BACK_TIME)


## Golem overdrive, the end (WorldBreak): glides the view to `pos` and `boom` over `time`
## seconds (eased), e.g. out to the whole 1-km golem, then back in to the rift. A new call
## replaces the running glide.
var _glide: Tween = null


func glide_to(pos: Vector3, boom: float, time: float) -> void:
	if _glide != null:
		_glide.kill()
	if boom > overdrive_max_boom and boom > max_boom * far_boom_factor:
		enable_overdrive_zoom(boom)
	var from_pos: Vector2 = Vector2(global_position.x, global_position.z)
	var to_pos: Vector2 = Vector2(pos.x, pos.z)
	var from_boom: float = _boom
	_glide = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_method(func(t: float) -> void:
		var p: Vector2 = from_pos.lerp(to_pos, t)
		global_position.x = p.x
		global_position.z = p.y
		_boom = lerpf(from_boom, boom, t)
		_apply_boom(), 0.0, 1.0, maxf(time, 0.01))


func _zoom(dir: int) -> void:
	var far_boom: float = maxf(max_boom, max_boom * far_boom_factor)
	if overdrive_max_boom > far_boom:
		if dir > 0 and _boom >= far_boom - 0.001:
			_boom = minf(_boom * OVERDRIVE_ZOOM_FACTOR, overdrive_max_boom)
			_apply_boom()
			return
		if dir < 0 and _boom > far_boom + 0.001:
			_boom = maxf(_boom / OVERDRIVE_ZOOM_FACTOR, far_boom)
			_apply_boom()
			return
	_boom = next_boom(_boom, dir, zoom_step, min_boom, max_boom, far_boom_factor,
		near_boom, near_zoom_step)
	_apply_boom()
	_apply_tilt()


## Boom after one wheel tick (`dir` +1 = out, -1 = in). Between `lo` and `hi` it
## moves in `step`s; from `hi` one more tick out reaches the far stage `hi * far`,
## and one tick in from there goes back to `hi`. With 0 < `near` < `lo` it goes on
## below `lo` in `near_step`s down to `near` (the tilted near range); `lo` itself is
## always a stop, both ways. Pure, so it is testable without a node.
static func next_boom(boom: float, dir: int, step: float, lo: float, hi: float,
		far: float, near: float = 0.0, near_step: float = 0.5) -> float:
	var far_boom: float = maxf(hi, hi * far)
	if near > 0.0 and near < lo:
		if dir < 0 and boom <= lo + 0.001:
			return maxf(boom - near_step, near)
		if dir > 0 and boom < lo - 0.001:
			return minf(boom + near_step, lo)
	if dir > 0:
		if boom >= hi - 0.001:
			return far_boom
		return minf(boom + step, hi)
	if boom > hi + 0.001:
		return hi
	return maxf(boom - step, lo)


## Save game (2026-11-23): where the player was looking.
func save_view() -> Dictionary:
	return {"pos": global_position, "yaw": rotation.y, "boom": _boom}


func load_view(data: Dictionary) -> void:
	if data.has("pos"):
		global_position = data["pos"]
	rotation.y = float(data.get("yaw", rotation.y))
	_boom = float(data.get("boom", _boom))
	if is_node_ready():
		_apply_boom()


func _apply_boom() -> void:
	# Camera sits behind the pitch pivot along its local +Z, then looks forward.
	_camera.position = Vector3(0.0, 0.0, _boom)


## Tilts the camera for the near range (see near_boom). Outside of it nothing is
## touched, except once on the way out, which restores the ordinary view.
var _tilted: bool = false


func _apply_tilt() -> void:
	var share: float = near_share(_boom, near_boom, min_boom)
	if share <= 0.0 and not _tilted:
		return
	_tilted = share > 0.0
	_pitch.position.y = near_focus_height * share
	var pitch: float = lerpf(pitch_degrees, near_pitch_degrees, share)
	if _tilted and not _clear_of_ground(pitch):
		# Steepen until the ground behind is out of the way (bisection: smooth while
		# the view moves over uneven ground).
		var flat: float = pitch
		pitch = pitch_degrees
		for i in range(8):
			var mid: float = (flat + pitch) * 0.5
			if _clear_of_ground(mid):
				pitch = mid
			else:
				flat = mid
	_pitch.rotation_degrees.x = pitch


## Whether the camera at `pitch` degrees, and the way from it to the point it looks at,
## stays near_ground_clearance above the ground (less near the focus point itself).
func _clear_of_ground(pitch: float) -> bool:
	var td: TerrainData = GameState.terrain_data
	if td == null:
		return true
	var angle: float = deg_to_rad(-pitch)
	var back: Vector3 = global_transform.basis.z
	var focus: Vector3 = global_position + Vector3(0.0, _pitch.position.y, 0.0)
	for t: float in [0.4, 0.7, 1.0]:
		var p: Vector3 = focus + back * (cos(angle) * _boom * t)
		p.y += sin(angle) * _boom * t
		var at: Vector2 = TerrainData.clamp_into_world(td, p.x, p.z)
		var ground: float = maxf(td.get_height(at.x, at.y), TerrainData.SEA_LEVEL)
		if p.y < ground + near_ground_clearance * t:
			return false
	return true


func _handle_rotation(delta: float) -> void:
	var dir: float = 0.0
	if Input.is_action_pressed("camera_rotate_left"):
		dir += 1.0
	if Input.is_action_pressed("camera_rotate_right"):
		dir -= 1.0
	if dir != 0.0:
		rotation.y += dir * rotate_speed * delta


func _handle_pan(delta: float) -> void:
	var input: Vector2 = Vector2.ZERO  # x = right, y = forward
	if Input.is_action_pressed("camera_forward"):
		input.y += 1.0
	if Input.is_action_pressed("camera_back"):
		input.y -= 1.0
	if Input.is_action_pressed("camera_right"):
		input.x += 1.0
	if Input.is_action_pressed("camera_left"):
		input.x -= 1.0

	input += _edge_scroll_vector()

	if input == Vector2.ZERO:
		return
	input = input.limit_length(1.0)
	# Camera-relative on the XZ plane (yaw only).
	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var motion: Vector3 = (right * input.x + forward * input.y) * pan_speed * delta
	global_position += motion
	# Keep the rig on the DISC (phase 10j), with a little overshoot so the rim does
	# not have to sit right at the screen edge to be looked at. A negative margin
	# clamps to radius + overshoot, so no extra helper is needed.
	var td: TerrainData = GameState.terrain_data
	if td != null:
		var inside: Vector2 = TerrainData.clamp_into_world(
			td, global_position.x, global_position.z, -PAN_RIM_OVERSHOOT)
		global_position.x = inside.x
		global_position.z = inside.y


func _edge_scroll_vector() -> Vector2:
	if not edge_scroll_enabled:
		return Vector2.ZERO
	# While a selection box is being dragged, the camera must hold still —
	# panning shifts the screen-space box off the units mid-drag.
	if SelectionManager.drag_active:
		return Vector2.ZERO
	# No window in headless mode -> skip.
	if DisplayServer.get_name() == "headless":
		return Vector2.ZERO
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2.ZERO
	var mouse: Vector2 = vp.get_mouse_position()
	var size: Vector2 = vp.get_visible_rect().size
	# Ignore if the cursor is outside the window.
	if mouse.x < 0 or mouse.y < 0 or mouse.x > size.x or mouse.y > size.y:
		return Vector2.ZERO
	var v: Vector2 = Vector2.ZERO
	if mouse.x < edge_margin:
		v.x -= 1.0
	elif mouse.x > size.x - edge_margin:
		v.x += 1.0
	if mouse.y < edge_margin:
		v.y += 1.0
	elif mouse.y > size.y - edge_margin:
		v.y -= 1.0
	# Scale edge scroll relative to pan (applied via pan_speed later).
	return v * (edge_scroll_speed / maxf(pan_speed, 0.001))


func _clamp_to_terrain() -> void:
	var td: TerrainData = GameState.terrain_data
	if td == null:
		return
	# Over the overshoot ring there is no ground, and get_height() would report the
	# clamped rim height by accident. Sample the radially clamped point instead, so
	# the camera keeps the rim's altitude rather than dropping to sea level when it
	# looks in from outside. The sea-level floor also keeps the rig 40 m above the
	# disc's underside, which is what makes it unreachable from any legal camera.
	var sample: Vector2 = TerrainData.clamp_into_world(
		td, global_position.x, global_position.z)
	var ground: float = td.get_height(sample.x, sample.y)
	global_position.y = maxf(ground, TerrainData.SEA_LEVEL) + height_offset
	_apply_tilt()
