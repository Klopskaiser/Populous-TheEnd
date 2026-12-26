class_name ShamanStage extends SubViewportContainer

## The shaman of the chosen campaign in 3D (user spec 2026-12-22): on a floating rock, in
## her idle clips, in between one of her other clips in random order (the werewolf takes up a
## trail, howls, stretches, scratches herself, swipes, bows to play, whets her claws and chases her tail; the harpy
## scratches the ground, calls, flies on the spot, preens, displays, stretches, snaps at a fly and nods off; the fairy queen waves in the air and lands for a
## pirouette, a stretch and an arabesque, turns a somersault, sneaks up and preens a wing; the dragon maid has eight, among them a small flame; the
## lamia strokes her tail, threatens, dances, jumps on her coiled tail like a spring, strikes and
## yawns with her jaw unhinged; the fox mage tosses her foxfire, lets three flames circle, curls up, hides behind her tail, pounces like
## after a mouse, grooms and twirls, all user spec 2026-12-24 and 2026-12-26). They may differ from the sprites and run longer (user spec
## 2026-12-23). The idle comes in three parts (user spec 2026-12-24): two calm ones, of which often only
## one runs, and a small action of its own (she taps her claws, polishes a sole) that comes only now and
## then, or it wears off. Every clip starts and ends in the pose the idle clip starts with, so they follow each other in any order without a jump. Models come from tools/einheiten/menue.py.
## Dragging with the left mouse button turns her together with her rock (user spec 2026-12-23).

const MODELS: Dictionary = {
	ShamanKind.WEREWOLF: "models/shamans/werewolf_wild.glb",
	ShamanKind.LAMIA: "models/shamans/lamia.glb",
	ShamanKind.DRAGON_MAID: "models/shamans/dragon_maid_graceful.glb",
	ShamanKind.FAIRY_QUEEN: "models/shamans/fairy_queen.glb",
	ShamanKind.HARPY: "models/shamans/harpy.glb",
	ShamanKind.FOX_MAGE: "models/shamans/fox_mage.glb",
}
## Smaller than built, or the tuft of the harpy and the fairy queen's raised arms leave the picture.
const SIZES: Dictionary = {ShamanKind.FAIRY_QUEEN: 0.84, ShamanKind.HARPY: 0.95}
const CLIP_IDLE: String = "idle"
## The parts of her idle that nobody should notice; each can run alone.
const CALM_IDLES: Array[String] = [CLIP_IDLE, "idle_c"]
## The part with a small action, always alone.
const LIVELY_IDLE: String = "idle_b"
## It fills one pause out of this many, drawn anew each time (user spec 2026-12-24: not so often).
const LIVELY_EVERY: Vector2i = Vector2i(4, 6)
const CLIP_GESTURE: String = "gesture"
## What she does between two pauses, in random order; a model has only some of them.
const EXTRAS: Array[String] = ["track", "scratch", "wave", "pirouette", "claws", "stalk", "gesture", "turn", "ember",
	"flutter", "tail", "threat", "dance", "spring", "yawn", "stretch",
	"toss", "pounce", "groom", "twirl", "itch", "swipe", "preen", "display", "arabesque",
	"playbow", "whet", "strike", "ring", "snap", "doze", "tumble", "sneak",
	"chase", "curl", "peek"]
## How often both calm parts run in one pause, otherwise only one. With a single extra always
## both, or she would repeat it every few seconds.
const BOTH_IDLES_CHANCE: float = 0.35
## The poses already match; this only softens the change of speed.
const BLEND: float = 0.25
## Fur shells over the skin (campaign_fur.gdshader). More = denser, and slower.
const FUR_SHELLS: int = 12
## She looks to the middle of the screen.
const TURN: float = 0.52
## Radians per pixel of a drag: a pull across the stage is a good half turn.
const DRAG_TURN: float = 0.010
## Let go while moving, she turns on for a moment: share of the speed left after one second.
const SPIN_KEEP: float = 0.02
const SPIN_MAX: float = 6.0
## The picture is larger than the part that takes the mouse, or the harpy's wings and tuft leave it
## when she flies (user spec 2026-12-23), and the tail of the dragon maid when she whirls round: pixels left and right, and above.
const MARGIN: Vector2 = Vector2(230, 130)
## Camera of the part without the margin: its opening angle and the height it was set up for.
const FOV: float = 23.0
const VIEW_HEIGHT: float = 760.0
const CAMERA_DISTANCE: float = 5.5

var _viewport: SubViewport = null
## Carries her and the rock; dragging turns it.
var _turntable: Node3D = null
var _figure: Node3D = null
var _player: AnimationPlayer = null
var _extras: Array[String] = []
var _calm: Array[String] = []
var _has_lively: bool = false
## Pauses until the lively part comes, that one included.
var _until_lively: int = 0
## The clips that come next: the rest of the pause and the extra after it.
var _queue: Array[String] = []
## The extras left in this round: each comes once before one comes again.
var _round: Array[String] = []
var _last_extra: String = ""
## The calm part that ran last; the next pause begins with the other one.
var _last_calm: String = ""
## Her own dice: the picture must not touch the random numbers of the game.
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _dragging: bool = false
var _spin: float = 0.0          # rad/s


func _init() -> void:
	_rng.randomize()
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.handle_input_locally = false
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_turntable = Node3D.new()
	_viewport.add_child(_turntable)
	_build_stage()


func show_shaman(kind: StringName) -> void:
	if _figure != null:
		_figure.queue_free()
		_figure = null
		_player = null
	_extras.clear()
	_calm.clear()
	_queue.clear()
	_round.clear()
	_last_extra = ""
	_last_calm = ""
	_turntable.rotation.y = 0.0
	_stop_drag()
	_spin = 0.0
	if not MODELS.has(kind):
		return
	_figure = AssetLibrary.instantiate_model(MODELS[kind])
	if _figure == null:
		return
	_figure.rotation.y = TURN
	_figure.scale = Vector3.ONE * float(SIZES.get(kind, 1.0))
	_turntable.add_child(_figure)
	for node in _figure.find_children("*", "MeshInstance3D", true, false):
		_dress(node as MeshInstance3D)
	var players: Array[Node] = _figure.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	_player = players[0]
	for clip in EXTRAS:
		if _player.has_animation(clip):
			_extras.append(clip)
	for clip in CALM_IDLES:
		if _player.has_animation(clip):
			_calm.append(clip)
	_has_lively = _player.has_animation(LIVELY_IDLE)
	_until_lively = _rng.randi_range(LIVELY_EVERY.x, LIVELY_EVERY.y)
	for clip in _player.get_animation_list():
		_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	_player.animation_finished.connect(_on_clip_finished)
	if _player.has_animation(EmberBreath.CLIP):
		_add_ember()
	if not _calm.is_empty():
		_player.play(_next_clip())


## The flame of the dragon maid; it follows the clip by itself.
func _add_ember() -> void:
	var skeletons: Array[Node] = _figure.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var ember: EmberBreath = EmberBreath.new()
	ember.player = _player
	skeletons[0].add_child(ember)


## A body with fur gets its shells, one with skin or scales shows the colours of its points, the
## wings of the fairy queen shimmer; the other parts keep the materials of the model.
func _dress(inst: MeshInstance3D) -> void:
	for s in range(inst.mesh.get_surface_count()):
		var mat: Material = inst.mesh.surface_get_material(s)
		if mat != null and mat.resource_name.begins_with("campaign_fur"):
			inst.set_surface_override_material(s, fur_material(FUR_SHELLS))
		elif mat is BaseMaterial3D and mat.resource_name.begins_with("koerper"):
			(mat as BaseMaterial3D).vertex_color_use_as_albedo = true
		elif mat is BaseMaterial3D and mat.resource_name.begins_with("fee_fluegel"):
			inst.set_surface_override_material(s, wing_material((mat as BaseMaterial3D).albedo_texture))
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func wing_material(picture: Texture2D) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/fairy_wing.gdshader")
	mat.set_shader_parameter("picture", picture)
	return mat


## Skin plus `shells` layers, chained through next_pass.
static func fur_material(shells: int) -> ShaderMaterial:
	var shader: Shader = load("res://shaders/campaign_fur.gdshader")
	var next: ShaderMaterial = null
	for i in range(shells, -1, -1):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("shell", float(i) / shells)
		mat.next_pass = next
		next = mat
	return next


func _on_clip_finished(_clip: StringName) -> void:
	play_clip(_next_clip())


## A pause, then an extra, then the next pause.
func _next_clip() -> String:
	if _queue.is_empty():
		_queue.append_array(_draw_pause())
		if not _extras.is_empty():
			_queue.append(_draw_extra())
	return _queue.pop_front() if not _queue.is_empty() else CLIP_IDLE


## One calm part of the idle or both, never the same one twice running; now and then the lively one.
func _draw_pause() -> Array[String]:
	if _has_lively:
		_until_lively -= 1
		if _until_lively <= 0:
			_until_lively = _rng.randi_range(LIVELY_EVERY.x, LIVELY_EVERY.y)
			return [LIVELY_IDLE]
	var parts: Array[String] = _calm.duplicate()
	_shuffle(parts)
	if parts.size() > 1 and parts[0] == _last_calm:
		parts.reverse()
	if _extras.size() > 1 and _rng.randf() >= BOTH_IDLES_CHANCE:
		parts.resize(1)
	_last_calm = parts[parts.size() - 1]
	return parts


## Each extra once per round, and a new round does not begin with the last one of the old.
func _draw_extra() -> String:
	if _round.is_empty():
		_round = _extras.duplicate()
		_shuffle(_round)
		if _round.size() > 1 and _round[0] == _last_extra:
			_round.append(_round.pop_front())
	_last_extra = _round.pop_front()
	return _last_extra


## Array.shuffle() would use the random numbers of the game.
func _shuffle(clips: Array[String]) -> void:
	for i in range(clips.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: String = clips[i]
		clips[i] = clips[j]
		clips[j] = swap


## Plays one of her clips right away (also for the picture check).
func play_clip(clip: String) -> void:
	if _player != null and _player.has_animation(clip):
		_player.play(clip, BLEND)


## The margin lets the mouse through to the planets.
func _has_point(point: Vector2) -> bool:
	return Rect2(MARGIN.x, MARGIN.y, size.x - 2.0 * MARGIN.x, size.y - MARGIN.y).has_point(point)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_spin = 0.0
			mouse_default_cursor_shape = Control.CURSOR_DRAG
		else:
			_stop_drag()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		# A release outside the window never arrives.
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_stop_drag()
			return
		turn_by(event.relative.x * DRAG_TURN)
		_spin = clampf(event.velocity.x * DRAG_TURN, -SPIN_MAX, SPIN_MAX)
		accept_event()


func _stop_drag() -> void:
	_dragging = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Turns her and the rock; pulled to the right, her front follows the mouse.
func turn_by(angle: float) -> void:
	_turntable.rotation.y = wrapf(_turntable.rotation.y + angle, -PI, PI)


func _process(delta: float) -> void:
	if _dragging:
		# Held still before letting go: no swing.
		_spin = move_toward(_spin, 0.0, SPIN_MAX * 4.0 * delta)
	elif _spin != 0.0:
		turn_by(_spin * delta)
		_spin *= pow(SPIN_KEEP, delta)
		if absf(_spin) < 0.02:
			_spin = 0.0


## The viewport stops drawing while the menu is hidden; so does she.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _player != null:
		_player.active = is_visible_in_tree()


func _build_stage() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.52, 0.78)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	_viewport.add_child(world)

	var camera: Camera3D = Camera3D.new()
	# The margin above opens the angle and moves the middle up, she keeps her size and place.
	var half: float = tan(deg_to_rad(FOV) * 0.5)
	camera.fov = rad_to_deg(2.0 * atan(half * (VIEW_HEIGHT + MARGIN.y) / VIEW_HEIGHT))
	camera.v_offset = CAMERA_DISTANCE * half * MARGIN.y / VIEW_HEIGHT
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0.0, 1.16, CAMERA_DISTANCE))
	camera.current = true
	_viewport.add_child(camera)

	# The sun of the map stands to the right of her, cold light comes from behind.
	_light(Vector3(-0.75, -0.62, -0.55), Color(1.0, 0.88, 0.72), 1.05, true)
	_light(Vector3(0.80, -0.25, 0.75), Color(0.42, 0.58, 1.0), 0.75, false)
	_light(Vector3(0.50, -0.10, -0.80), Color(0.55, 0.60, 0.85), 0.16, false)

	var rock: DiscPlanet = DiscPlanet.new()
	rock.build_pedestal(0.50)
	_turntable.add_child(rock)


func _light(direction: Vector3, tint: Color, energy: float, shadow: bool) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.shadow_blur = 0.5
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 9.0
	light.basis = Basis.looking_at(direction.normalized(), Vector3.UP)
	_viewport.add_child(light)
