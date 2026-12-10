extends SceneTree

## BUILDING DECAY — renders the inner-skeleton stages (user spec 2026-12-07) to PNG
## stills (NOT part of the suite). Build and destruction share the stages: shell tiles
## fall off and show the skeleton, in stage 3 the top third of the beams is gone.
## Kinds: fireram (default), watchtower, ritual (stone circle: loses stones, no beams),
## and since 2026-12-10 every village building: hut, hut1 .. hut4 (hut upgrade stages;
## a hut is only ever built at stage 0, so their build row calls show_build_stage
## directly), warrior_camp, firewarrior_camp, temple, forester, workshop, airship_wharf,
## reincarnation, training_hall. Spacing follows the footprint.
##
## Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_building_decay.gd -- <output dir> [kind]
## Without an output dir the stills land in user://building_decay/.
##
## Stills (camera like the game: pitch -55 degrees):
##   zerfall_1_bau            plot, build stages 1-4, finished
##   zerfall_2_schaden        destruction stages 0-3
##   zerfall_3_hinten         the same from the north (camera turned with Q/E)
##   zerfall_4_stufe1..3      close-ups of destruction stages 1-3
##   zerfall_5_standard       destruction row at the game's standard zoom (boom 45)
##   zerfall_6_flug           shards in flight: 0->1, 1->3, destroyed from 1
##   zerfall_7_boden          the same shards lying on the ground

const PITCH_DEG: float = 55.0
const SCENES: Dictionary = {
	"fireram": "res://scenes/buildings/fire_ram_workshop.tscn",
	"watchtower": "res://scenes/buildings/watchtower.tscn",
	"ritual": "res://scenes/buildings/ritual_chamber.tscn",
	"hut": "res://scenes/buildings/hut.tscn",
	"hut1": "res://scenes/buildings/hut.tscn",
	"hut2": "res://scenes/buildings/hut.tscn",
	"hut3": "res://scenes/buildings/hut.tscn",
	"hut4": "res://scenes/buildings/hut.tscn",
	"warrior_camp": "res://scenes/buildings/warrior_camp.tscn",
	"firewarrior_camp": "res://scenes/buildings/firewarrior_camp.tscn",
	"temple": "res://scenes/buildings/temple.tscn",
	"forester": "res://scenes/buildings/forester.tscn",
	"workshop": "res://scenes/buildings/workshop.tscn",
	"airship_wharf": "res://scenes/buildings/airship_wharf.tscn",
	"reincarnation": "res://scenes/buildings/reincarnation_site.tscn",
	"training_hall": "res://scenes/buildings/training_hall.tscn",
}
const BUILD: Array[float] = [0.0, 0.1, 0.35, 0.6, 0.85, 1.0]

var _out_dir: String = "user://building_decay"
var _camera: Camera3D = null
var _keep: Array = []
var _um: UnitManager = null
var _scene: PackedScene = null
## Hut upgrade stage for hut1 .. hut4 (0 = every other kind).
var _hut_stage: int = 0
## Cells between two buildings of a row and metres of camera boom per row (both
## grow with the footprint; 6 cells and factor 1 for the 3 x 6 workshop).
var _step: int = 6
var _scale: float = 1.0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	var kind: String = args[1] if args.size() > 1 else "fireram"
	_scene = load(SCENES.get(kind, SCENES["fireram"]))
	if kind.begins_with("hut") and kind.length() == 4:
		_hut_stage = int(kind.substr(3))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.6, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	_um = UnitManager.new()
	_um.setup(td, nav, [tribe] as Array[Tribe], null, wpm)
	# In the tree so the shards render; ticked by hand below, not by the simulation.
	root.add_child(_um)
	_um.set_physics_process(false)
	_um.set_process(false)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, _um, wpm)
	root.add_child(bm)
	bm.set_physics_process(false)
	_keep = [nav, tribe, wpm]
	# Row A (z 20): build stages. Row B: destruction stages 0-3. Row C: shards.
	var first: Building = _staged(bm, tribe, Vector2i(20, 20), BUILD[0])
	var fp: int = maxi(first.footprint.x, first.footprint.y)
	_step = maxi(6, fp + 3)
	_scale = float(_step) / 6.0
	var row: int = maxi(20, _step + 6)
	var zb: int = 20 + row
	var zc: int = zb + row
	for i in range(1, BUILD.size()):
		_staged(bm, tribe, Vector2i(20 + i * _step, 20), BUILD[i])
	var damaged: Array[Building] = []
	for s in range(4):
		var b: Building = _staged(bm, tribe, Vector2i(20 + _step + s * _step, zb), 1.0)
		_damage(b, s)
		damaged.append(b)
	var flying: Array[Building] = []
	for i in range(3):
		flying.append(_staged(bm, tribe, Vector2i(20 + _step + i * _step, zc), 1.0))
	_damage(flying[1], 1)
	_damage(flying[2], 1)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	# The shards of the set-up damage have to fall and sink before the stills.
	await _tick_shards(BuildingShards.MAX_TIME)

	var half: float = float(fp) * 0.5
	_aim(Vector3(20.0 + 2.5 * _step + half, 5.0, 20.0 + half), 30.0 * _scale)
	await _wait(0.4)
	await _shot("zerfall_1_bau")
	var mid_b: Vector3 = Vector3(20.0 + 2.5 * _step + half, 5.0, zb + half)
	_aim(mid_b, 24.0 * _scale)
	await _wait(0.2)
	await _shot("zerfall_2_schaden")
	_aim(mid_b, 24.0 * _scale, PI)
	await _wait(0.2)
	await _shot("zerfall_3_hinten")
	for s in range(1, 4):
		_aim(damaged[s].center_world(), 9.0 * _scale, 0.5)
		await _wait(0.2)
		await _shot("zerfall_4_stufe%d" % s)
	_aim(mid_b, 45.0 * _scale)
	await _wait(0.2)
	await _shot("zerfall_5_standard")

	# Shards: 0 -> 1, 1 -> 3 and destroyed from stage 1.
	_damage(flying[0], 1)
	_damage(flying[1], 3)
	flying[2].take_damage(flying[2].health + 1)
	_aim(Vector3(20.0 + 2.0 * _step + half, 5.0, zc + half), 17.0 * _scale)
	await _tick_shards(0.32)
	await _shot("zerfall_6_flug")
	await _tick_shards(1.0)
	await _shot("zerfall_7_boden")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _staged(bm: BuildingManager, tribe: Tribe, cell: Vector2i, progress: float) -> Building:
	var b: Building = bm.place(_scene, tribe, cell, 0, false)
	if _hut_stage > 0:
		return _staged_hut(b, progress)
	if progress <= 0.0:
		return b
	for c in b._flatten_remaining.keys():
		b.work_flatten(c, 100.0)
	b._flush_deformation()
	b.wood_delivered = b.wood_cost
	if progress >= 1.0:
		b.finish_construction()
		return b
	b.add_build_progress(progress)
	return b


## hut1 .. hut4: finished and upgraded; a build stage (never built like this in the
## game) is shown straight on the skeleton, the bare plot as the finished hut.
func _staged_hut(b: Building, progress: float) -> Building:
	for c in b._flatten_remaining.keys():
		b.work_flatten(c, 100.0)
	b._flush_deformation()
	b.wood_delivered = b.wood_cost
	b.finish_construction()
	(b as Hut).upgrade_instantly(_hut_stage)
	if progress > 0.0 and progress < 1.0 and b._skeleton != null:
		b._skeleton.show_build_stage(1 + clampi(int(progress * 4.0), 0, 3))
	return b


## Brings a finished building to destruction stage `stage` (from its current one).
func _damage(b: Building, stage: int) -> void:
	var target_hp: int = b.max_health - int(ceil(Building.STAGE_DAMAGE * float(b.max_health) * float(stage)))
	if b.health > target_hp:
		b.take_damage(b.health - target_hp)


func _tick_shards(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		_um._tick_projectiles(1.0 / 60.0)
		t += 1.0 / 60.0
		await process_frame


func _aim(pivot: Vector3, boom: float, yaw: float = 0.0) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.look_at_from_position(pivot + back * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
