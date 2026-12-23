class_name ShamanStage extends SubViewportContainer

## The shaman of the chosen campaign in 3D (user spec 2026-12-22): on a floating rock, in
## her idle clip, now and then a gesture (the werewolf howls). Models come from
## tools/einheiten/menue.py; a shaman without one leaves the rock empty.

const MODELS: Dictionary = {
	ShamanKind.WEREWOLF: "models/shamans/werewolf_wild.glb",
}
const CLIP_IDLE: String = "idle"
const CLIP_GESTURE: String = "gesture"
## Seconds between two gestures, and before the first one.
const GESTURE_PAUSE: float = 24.0
const FIRST_GESTURE: float = 9.0
const BLEND: float = 0.5
## Fur shells over the skin (campaign_fur.gdshader). More = denser, and slower.
const FUR_SHELLS: int = 12
## She looks to the middle of the screen.
const TURN: float = 0.52

var _viewport: SubViewport = null
var _figure: Node3D = null
var _player: AnimationPlayer = null
var _next_gesture: float = FIRST_GESTURE


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.handle_input_locally = false
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_build_stage()


func show_shaman(kind: StringName) -> void:
	if _figure != null:
		_figure.queue_free()
		_figure = null
		_player = null
	_next_gesture = FIRST_GESTURE
	if not MODELS.has(kind):
		return
	_figure = AssetLibrary.instantiate_model(MODELS[kind])
	if _figure == null:
		return
	_figure.rotation.y = TURN
	_viewport.add_child(_figure)
	for node in _figure.find_children("*", "MeshInstance3D", true, false):
		_dress(node as MeshInstance3D)
	var players: Array[Node] = _figure.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	_player = players[0]
	if _player.has_animation(CLIP_IDLE):
		_player.get_animation(CLIP_IDLE).loop_mode = Animation.LOOP_LINEAR
		_player.play(CLIP_IDLE)


## The body gets its fur; the other parts keep the materials of the model.
func _dress(inst: MeshInstance3D) -> void:
	for s in range(inst.mesh.get_surface_count()):
		var mat: Material = inst.mesh.surface_get_material(s)
		if mat != null and mat.resource_name.begins_with("campaign_fur"):
			inst.set_surface_override_material(s, fur_material(FUR_SHELLS))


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


func _process(delta: float) -> void:
	if _player == null or not is_visible_in_tree():
		return
	_next_gesture -= delta
	if _next_gesture <= 0.0 and _player.has_animation(CLIP_GESTURE):
		_next_gesture = GESTURE_PAUSE
		_player.play(CLIP_GESTURE, BLEND)
		_player.queue(CLIP_IDLE)


## Plays the gesture with the next frame (picture check).
func gesture() -> void:
	_next_gesture = 0.0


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
	camera.fov = 23.0
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0.0, 1.16, 5.5))
	camera.current = true
	_viewport.add_child(camera)

	# The sun of the map stands to the right of her, cold light comes from behind.
	_light(Vector3(-0.75, -0.62, -0.55), Color(1.0, 0.88, 0.72), 1.05, true)
	_light(Vector3(0.80, -0.25, 0.75), Color(0.42, 0.58, 1.0), 0.75, false)
	_light(Vector3(0.50, -0.10, -0.80), Color(0.55, 0.60, 0.85), 0.16, false)

	var rock: DiscPlanet = DiscPlanet.new()
	rock.build_pedestal(0.50)
	_viewport.add_child(rock)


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
