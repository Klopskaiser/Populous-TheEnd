extends SceneTree

## VILLAGE MODELS — renders the village buildings (hut in all five upgrade stages,
## warrior camp, firewarrior camp, temple, forester, workshop, airship wharf,
## reincarnation site, training hall) to PNG stills (NOT part of the suite). It runs
## with the placeholder meshes as well as with own models under
## assets/models/buildings/<kind>.glb (hut.glb, hut1.glb .. hut4.glb, ...); the
## console lists which kind came from a model. After adding or rebuilding models run
## `--headless --import` once, then:
##   godot --path . -s res://tests/diag_village_models.gd -- <output dir>
## WITHOUT --headless (it needs a real renderer). Without an output dir the stills
## land in user://village_models/.
## A second argument `arbeit` shows every building AT WORK: the work effects
## (BuildingWorkFx: chimney smoke, sparks, flames, ...) are switched on and given
## WORK_WARMUP seconds to develop before the first still.
##
## The village: two rows per tribe, entrances towards the south. Front row: hut
## stages 0-4, forester, reincarnation site, training hall. Back row: warrior camp,
## firewarrior camp, temple, workshop, airship wharf and, for comparison, the finished
## fire-ram workshop, ritual chamber and watchtower. Tribe 0 (blue) stands in the
## south, tribe 1 (red) in the same order behind it, some of the red ones turned by
## 90 degrees (RED_TURNED). A yellow 1.44 m post (a unit sprite) stands east of every
## blue building. Rows are laid out from the footprints, so changed footprints or
## added kinds do not overlap.
##
## Stills (camera like the game: pitch -55 degrees; <kind> = hut, hut1 .. hut4,
## warrior_camp, firewarrior_camp, temple, forester, workshop, airship_wharf,
## reincarnation_site, training_hall):
##   1_dorf             the whole village from the south
##   2_hut_stufen       the five blue hut stages side by side
##   2_<kind>           close-up of the blue one from the front
##   3_<kind>_hinten    close-up from behind (camera yaw 180 degrees): the red one,
##                      or the blue one where the red one is turned
##   4_standard_sued, 5_standard_ost, 6_standard_nord
##                      the game's default zoom (CameraRig boom 45) over the whole
##                      village from the south, the east and the north (Q/E yaw);
##                      each also as <name>_ausschnitt_<n>: tiles over all buildings
##                      (left to right, top to bottom), blown up 3x (nearest, so the
##                      pixels stay honest)

const PITCH_DEG: float = 55.0
const UNIT_HEIGHT: float = 1.44
const SCENE_DIR: String = "res://scenes/buildings/"
const STANDARD_BOOM: float = 45.0
## Free cells between neighbours in a row, between the two rows of a tribe and
## between the tribes. The row gaps keep the close-up camera clear of the next row.
const GAP: int = 4
const ROW_GAP: int = 8
const TRIBE_GAP: int = 10
## Middle of the rows (x) and south edge of the blue front row (z), in cells of the
## default 128 x 128 disc.
const ROW_CENTRE_X: int = 64
const SOUTH_EDGE_Z: int = 90
## The bottom edge of the frame meets the ground 0.61 x boom in front of the pivot;
## the village may reach this far (x boom) towards the camera before the pivot moves.
const NEAR_REACH: float = 0.45
const CLOSE_MARGIN: float = 1.45
const CLOSE_MIN_BOOM: float = 7.0
const CUT_SIZE: Vector2i = Vector2i(640, 360)
## Seconds the work effects run before the first still (`arbeit`): one smoke life.
const WORK_WARMUP: float = 6.0
const CUT_ZOOM: int = 3

## [scene file, hut upgrade stage (-1 = not a hut)]. The key of a building is its
## scene file, for an upgraded hut "hut<stage>" (like its asset kind).
const FRONT_ROW: Array = [
	["hut", 0], ["hut", 1], ["hut", 2], ["hut", 3], ["hut", 4],
	["forester", -1], ["reincarnation_site", -1], ["training_hall", -1],
]
const BACK_ROW: Array = [
	["warrior_camp", -1], ["firewarrior_camp", -1], ["temple", -1], ["workshop", -1],
	["airship_wharf", -1], ["fire_ram_workshop", -1], ["ritual_chamber", -1],
	["watchtower", -1],
]
## Finished buildings that only stand there for comparison (no close-ups).
const REFERENCE: Array[String] = ["fire_ram_workshop", "watchtower", "ritual_chamber"]
## Orientation (0..3 = entrance S/E/N/W) of the red buildings that are turned.
const RED_TURNED: Dictionary = {
	"hut1": 1, "hut3": 3, "forester": 1, "warrior_camp": 1, "temple": 3,
	"workshop": 1, "fire_ram_workshop": 1,
}

var _out_dir: String = "user://village_models"
var _at_work: bool = false
var _camera: Camera3D = null
var _keep: Array = []
var _blue: Dictionary = {}   # key -> Building
var _red: Dictionary = {}
var _village_centre: Vector3 = Vector3.ZERO
var _village_size: Vector2 = Vector2.ZERO   # extent along x and z


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	_at_work = args.size() > 1 and args[1] == "arbeit"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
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
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	root.add_child(bm)
	bm.set_physics_process(false)
	root.add_child(wpm)
	_keep = [nav, tribes, wpm, um]

	# South to north: blue front, blue back, red front, red back.
	var z: int = SOUTH_EDGE_Z
	z = _place_row(bm, tribes[0], FRONT_ROW, z, {}, _blue) - ROW_GAP
	z = _place_row(bm, tribes[0], BACK_ROW, z, {}, _blue) - TRIBE_GAP
	z = _place_row(bm, tribes[1], FRONT_ROW, z, RED_TURNED, _red) - ROW_GAP
	_place_row(bm, tribes[1], BACK_ROW, z, RED_TURNED, _red)
	_measure_village(td)
	for key in _blue:
		var b: Building = _blue[key]
		_post(b.center_world() + Vector3(float(b.footprint.x) * 0.5 + 0.5, 0.0, 0.0))
		print("%-20s %s" % [key, "model" if b._has_custom_model else "placeholder"])

	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)

	if _at_work:
		for b in _blue.values() + _red.values():
			if (b as Building)._work_fx != null:
				(b as Building)._work_fx.set_working(true, 0.0)
		await _wait(WORK_WARMUP)

	_aim_village(38.0, 0.0)
	await _wait(0.5)
	await _shot("1_dorf")

	var first: Vector3 = (_blue["hut"] as Building).center_world()
	var last: Vector3 = (_blue["hut4"] as Building).center_world()
	_aim((first + last) * 0.5 + Vector3(0.0, 1.5, 0.0), 0.42 * (last.x - first.x) + 4.0)
	await _wait(0.2)
	await _shot("2_hut_stufen")
	for key in _blue:
		if key in REFERENCE:
			continue
		_aim_close(_blue[key], 0.0)
		await _wait(0.15)
		await _shot("2_%s" % key)
	for key in _blue:
		if key in REFERENCE:
			continue
		var red: Building = _red[key]
		_aim_close(red if red.orientation == 0 else _blue[key], PI)
		await _wait(0.15)
		await _shot("3_%s_hinten" % key)

	for v in [["4_standard_sued", 0.0], ["5_standard_ost", 90.0], ["6_standard_nord", 180.0]]:
		_aim_village(STANDARD_BOOM, deg_to_rad(v[1]))
		await _wait(0.15)
		var img: Image = await _shot(v[0])
		_cut_outs(v[0], img)
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Places one row finished, centred on ROW_CENTRE_X, the south edges on `south_z`,
## GAP free cells between neighbours. `turned` maps a key to its orientation.
## Fills `into` (key -> Building) and returns the z of the row's north edge.
func _place_row(bm: BuildingManager, tribe: Tribe, row: Array, south_z: int,
		turned: Dictionary, into: Dictionary) -> int:
	var plan: Array = []   # [key, scene, stage, orientation, turned footprint]
	var width: int = -GAP
	var depth: int = 0
	for entry in row:
		var file: String = entry[0]
		var stage: int = entry[1]
		var key: String = file if stage <= 0 else "%s%d" % [file, stage]
		var scene: PackedScene = load(SCENE_DIR + file + ".tscn")
		var turn: int = turned.get(key, 0)
		var probe: Building = scene.instantiate() as Building
		var size: Vector2i = probe.footprint
		probe.free()
		if turn % 2 == 1:
			size = Vector2i(size.y, size.x)
		plan.append([key, scene, stage, turn, size])
		width += size.x + GAP
		depth = maxi(depth, size.y)
	var x: int = ROW_CENTRE_X - width / 2
	for p in plan:
		var size: Vector2i = p[4]
		var b: Building = _finished(bm, p[1], tribe, Vector2i(x, south_z - size.y), p[3])
		if b is Hut and int(p[2]) > 0:
			# Through the real upgrade path: it rebuilds the model (_rebuild_visuals).
			(b as Hut).upgrade_instantly(p[2])
		into[p[0]] = b
		x += size.x + GAP
	return south_z - depth


func _finished(bm: BuildingManager, scene: PackedScene, tribe: Tribe, cell: Vector2i,
		orientation: int) -> Building:
	var b: Building = bm.place(scene, tribe, cell, orientation, false)
	for c in b._flatten_remaining.keys():
		b.work_flatten(c, 100.0)
	b._flush_deformation()
	b.wood_delivered = b.wood_cost
	b.finish_construction()
	return b


## Centre and extent of all footprints together.
func _measure_village(td: TerrainData) -> void:
	var area: Rect2i = (_blue["hut"] as Building).footprint_rect()
	for b in _blue.values() + _red.values():
		area = area.merge((b as Building).footprint_rect())
	var mid: Vector2 = Vector2(area.position) + Vector2(area.size) * 0.5
	_village_centre = Vector3(mid.x, td.get_height(mid.x, mid.y), mid.y)
	_village_size = Vector2(area.size)


## World-space box around the building's model or placeholder meshes.
func _bounds(b: Building) -> AABB:
	var boxes: Array[AABB] = []
	if b._mesh_root != null:
		_collect_boxes(b._mesh_root, boxes)
	if boxes.is_empty():
		var c: Vector3 = b.center_world()
		var half: Vector3 = Vector3(float(b.footprint.x) * 0.5, 0.0, float(b.footprint.y) * 0.5)
		return AABB(c - half, half * 2.0 + Vector3(0.0, 3.0, 0.0))
	var out: AABB = boxes[0]
	for box in boxes:
		out = out.merge(box)
	return out


func _collect_boxes(node: Node, into: Array[AABB]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).visible \
			and (node as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = node
		into.append(mi.global_transform * mi.get_aabb())
	for child in node.get_children():
		_collect_boxes(child, into)


## A thin yellow post as tall as a unit sprite, standing on `foot`.
func _post(foot: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.12, UNIT_HEIGHT, 0.12)
	post.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.9, 0.2)
	post.material_override = mat
	post.position = foot + Vector3(0.0, UNIT_HEIGHT * 0.5, 0.0)
	root.add_child(post)


## yaw 0 looks north from the south; positive yaw swings the camera east.
func _aim(pivot: Vector3, boom: float, yaw: float = 0.0) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.look_at_from_position(pivot + back * boom, pivot, Vector3.UP)


## Frames one building: the boom follows the size of its model, so placeholders and
## taller models both fit.
func _aim_close(b: Building, yaw: float) -> void:
	var box: AABB = _bounds(b)
	var pitch: float = deg_to_rad(PITCH_DEG)
	var across: float = maxf(box.size.x, box.size.z)
	var tall: float = across * sin(pitch) + box.size.y * cos(pitch)
	var boom: float = CLOSE_MARGIN * tall / (2.0 * tan(deg_to_rad(_camera.fov) * 0.5))
	_aim(box.get_center(), maxf(boom, CLOSE_MIN_BOOM), yaw)


## The whole village from `yaw`. The pivot moves towards the camera when the near
## edge of the village would otherwise drop out of the bottom of the frame.
func _aim_village(boom: float, yaw: float) -> void:
	var toward: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var half: float = (absf(toward.x) * _village_size.x + absf(toward.z) * _village_size.y) * 0.5
	_aim(_village_centre + toward * maxf(0.0, half - NEAR_REACH * boom), boom, yaw)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	return img


## Cuts the part of `img` that shows buildings into CUT_SIZE tiles (as many as it
## takes, overlapping evenly) and saves each blown up as <shot_name>_ausschnitt_<n>.
func _cut_outs(shot_name: String, img: Image) -> void:
	var area: Rect2 = Rect2(_camera.unproject_position(_village_centre), Vector2.ZERO)
	for b in _blue.values() + _red.values():
		var box: AABB = _bounds(b)
		for i in range(8):
			area = area.expand(_camera.unproject_position(box.get_endpoint(i)))
	area = area.grow(8.0).intersection(Rect2(Vector2.ZERO, Vector2(img.get_size())))
	var tile: Vector2i = CUT_SIZE.min(img.get_size())
	var cols: int = maxi(1, ceili(area.size.x / float(tile.x)))
	var rows: int = maxi(1, ceili(area.size.y / float(tile.y)))
	var n: int = 0
	for r in range(rows):
		for c in range(cols):
			n += 1
			var corner: Vector2 = area.position + Vector2(
				_spread(area.size.x - float(tile.x), c, cols),
				_spread(area.size.y - float(tile.y), r, rows))
			var at: Vector2i = Vector2i(corner).clamp(Vector2i.ZERO, img.get_size() - tile)
			var cut: Image = img.get_region(Rect2i(at, tile))
			cut.resize(tile.x * CUT_ZOOM, tile.y * CUT_ZOOM, Image.INTERPOLATE_NEAREST)
			cut.save_png(_out_dir.path_join("%s_ausschnitt_%d.png" % [shot_name, n]))


## Offset of tile `i` of `count` when `slack` is the room left beside one tile
## (negative: the area is smaller than a tile, it is centred).
func _spread(slack: float, i: int, count: int) -> float:
	if count <= 1:
		return slack * 0.5
	return slack * float(i) / float(count - 1)
