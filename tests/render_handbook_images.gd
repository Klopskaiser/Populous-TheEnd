extends SceneTree

## HANDBOOK IMAGES (2026-12-12) — renders the pictures the handbook shows next to its
## entries (Handbook.image_tag): buildings, golemins, vehicles and some spell effects
## as 3D models in a 3/4 view, the foot units and the shamans from their sprite sheets
## (front-right view, tinted in the first tribe colour, scaled to fill the height). NOT part of the suite.
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens and closes):
##   godot --path . -s res://tests/render_handbook_images.gd [-- <output dir> [<groups>]]
## Without an output dir the images go to res://assets/handbook/ (overwritten). Then
## run `--headless --import` once. Rerun this after a model or sprite changed.
## <groups> (comma list, default all): sprites, animals, shaman, buildings, models, spells,
## trees, scenes, land, weather, world.
##
## Since 2026-12-12 also the four tree types (tree_*.png) and shots from a real map
## (group "world", camera like the game at 55 degrees, opaque): the effects of volcano,
## firestorm, lightning, the green circle of tree growth and (since 2026-12-22) the opened fog of Göttervision (spell_*.png), cast with the
## real spells, and the ground types for the handbook's terrain page (terrain_*.png).
##
## Since 2026-12-25 every spell has a picture (group "scenes": landbridge, earthquake, flatten,
## sink, hypnosis with warriors under its sign, stampede), the animals (animal_*.png), the thorn
## bushes, the question mark for "a shaman" (shaman.png: she is always one of the six), more
## ground (group "land") and the weather (weather_*.png).
##
## Every image is OUT_SIZE x OUT_SIZE with a transparent background; the 3D subjects
## are framed by an orthographic camera fitted to their visible meshes, so big and
## small buildings fill the picture alike.

const OUT_SIZE: int = 256
const RENDER_SIZE: int = 768
## Camera from the front right: the door of a building faces south (+z) at orientation 0.
const YAW_DEG: float = 35.0
const PITCH_DEG: float = 32.0
## Margin around the fitted subject (share of the picture).
const MARGIN: float = 0.08
## The same in the second pass, which fits to the drawn pixels.
const FIT_MARGIN: float = 0.04

const BUILDINGS: Dictionary = {
	&"hut": "res://scenes/buildings/hut.tscn",
	&"warrior_camp": "res://scenes/buildings/warrior_camp.tscn",
	&"firewarrior_camp": "res://scenes/buildings/firewarrior_camp.tscn",
	&"temple": "res://scenes/buildings/temple.tscn",
	&"training_hall": "res://scenes/buildings/training_hall.tscn",
	&"forester": "res://scenes/buildings/forester.tscn",
	&"workshop": "res://scenes/buildings/workshop.tscn",
	&"airship_wharf": "res://scenes/buildings/airship_wharf.tscn",
	&"watchtower": "res://scenes/buildings/watchtower.tscn",
	&"wood_depot": "res://scenes/buildings/wood_depot.tscn",
	&"ritual_chamber": "res://scenes/buildings/ritual_chamber.tscn",
	&"reincarnation_site": "res://scenes/buildings/reincarnation_site.tscn",
	&"totem": "res://scenes/buildings/totem.tscn",
	&"sawmill": "res://scenes/buildings/sawmill.tscn",
	&"reinforced_watchtower": "res://scenes/buildings/reinforced_watchtower.tscn",
	&"steam_factory": "res://scenes/buildings/steam_factory.tscn",
	&"animal_farm": "res://scenes/buildings/animal_farm.tscn",
	&"nature_grove": "res://scenes/buildings/nature_grove.tscn",
}
const MODELS: Dictionary = {
	&"golem": "res://scenes/units/golem.tscn",
	&"demon_golem": "res://scenes/units/demon_golem.tscn",
	&"genesis_golem": "res://scenes/units/genesis_golem.tscn",
	&"angel_golem": "res://scenes/units/angel_golem.tscn",
	&"siege": "res://scenes/units/siege_engine.tscn",
	&"fireram": "res://scenes/units/fire_ram.tscn",
	&"airship": "res://scenes/units/airship.tscn",
	&"flak": "res://scenes/units/crossbow_flak.tscn",
	&"steam_tank_crossbow": "res://scenes/units/steam_tank_crossbow.tscn",
	&"steam_tank_cannon": "res://scenes/units/steam_tank_cannon.tscn",
}
const TREES: Dictionary = {
	&"tree_standard": TreeResource.TreeType.STANDARD, &"tree_leaf": TreeResource.TreeType.LEAF,
	&"tree_bamboo": TreeResource.TreeType.BAMBOO, &"tree_palm": TreeResource.TreeType.PALM,
	&"tree_fern": TreeResource.TreeType.FERN, &"tree_thorn": TreeResource.TreeType.THORN,
	&"tree_magic_thorn": TreeResource.TreeType.MAGIC_THORN,
}
## Picture -> [sprite kind, colour it is multiplied with]. The plague animals of the spell
## Stampede are the same sprites in AnimalRenderer.TINT_PLAGUE.
const ANIMALS: Dictionary = {
	&"animal_deer": [&"deer", Color.WHITE], &"animal_stag": [&"stag", Color.WHITE],
	&"animal_monkey": [&"monkey", Color.WHITE], &"animal_plague": [&"stag", Color(1.0, 0.62, 0.55)],
}
## Loaded at run time: these use autoloads, which do not exist yet when this script compiles.
const ANIMAL_MANAGER: String = "res://scripts/core/animal_manager.gd"
const ANIMAL_RENDERER: String = "res://scripts/ui/animal_renderer.gd"
const WEATHER_VIEW: String = "res://scripts/ui/weather_view.gd"
## The world shots: map, its seed, the game's camera pitch.
const WORLD_SEED: int = 7
const WORLD_PITCH_DEG: float = 55.0
const SPRITES: Array[StringName] = [
	&"brave", &"warrior", &"stag_warrior", &"firewarrior", &"preacher", &"technician",
	&"shaman_werewolf", &"shaman_harpy", &"shaman_fox_mage", &"shaman_lamia",
	&"shaman_dragon_maid", &"shaman_fairy_queen",
]

var _out_dir: String = "res://assets/handbook"
var _camera: Camera3D = null
## Square render target sharing the root's 3D world: the window itself is not square
## (project stretch), and resizing its picture to a square squashed every subject.
var _view: SubViewport = null
var _stage: Node3D = null
var _keep: Array = []
var _written: PackedStringArray = PackedStringArray()
var _groups: PackedStringArray = PackedStringArray(["sprites", "animals", "shaman", "buildings", "models",
	"spells", "trees", "scenes", "land", "weather", "world"])
var _world_env: WorldEnvironment = null
var _sun: DirectionalLight3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_groups = args[1].split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_view = SubViewport.new()
	_view.size = Vector2i(RENDER_SIZE, RENDER_SIZE)
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_view.world_3d = root.get_world_3d()
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.76, 0.86)
	env.ambient_light_energy = 0.8
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	_world_env = world_env
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 20.0, 0.0)
	sun.light_energy = 1.1
	root.add_child(sun)
	_sun = sun
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 4000.0
	_view.add_child(_camera)
	_camera.make_current()
	_stage = Node3D.new()
	root.add_child(_stage)
	_run()


func _run() -> void:
	await process_frame
	if _groups.has("sprites"):
		for kind in SPRITES:
			_sprite(kind)
	if _groups.has("animals"):
		for id in ANIMALS.keys():
			_animal(id)
	if _groups.has("shaman"):
		await _question_mark(&"shaman")
	if _groups.has("buildings"):
		await _buildings()
	if _groups.has("models"):
		for id in MODELS.keys():
			await _model(id)
	if _groups.has("spells"):
		await _spells()
	if _groups.has("trees"):
		await _trees()
	if _groups.has("scenes"):
		await _scenes()
	if _groups.has("land"):
		await _land()
	if _groups.has("weather"):
		await _weather()
	if _groups.has("world"):
		await _world()   # last: its terrain would stand behind the framed subjects
	print("Handbuch-Bilder (%d) in %s:\n  %s" % [_written.size(),
		ProjectSettings.globalize_path(_out_dir), "\n  ".join(_written)])
	quit()


# --- Sprites ------------------------------------------------------------------------

## The idle drawing from the front right, tinted like the renderer does
## (rgb * mix(1, tribe colour, mask)), cropped and scaled up to fill the picture.
func _sprite(kind: StringName) -> void:
	var base: StringName = UnitSpriteLibrary.base_kind(kind)
	var source: StringName = kind
	var manifest: Dictionary = UnitSpriteLibrary.manifest_of(kind)
	var cut: Dictionary = UnitSpriteLibrary._cut_sheet(kind, "idle", manifest, -1)
	if cut.is_empty() and base != kind:
		source = base
		manifest = UnitSpriteLibrary.manifest_of(base)
		cut = UnitSpriteLibrary._cut_sheet(base, "idle", manifest, -1)
	if cut.is_empty():
		push_warning("Kein idle-Sheet fuer %s" % kind)
		return
	var frame: Image = ((cut.views as Dictionary)[&"front_right"] as Array)[0] as Image
	frame = frame.duplicate()
	frame.convert(Image.FORMAT_RGBA8)
	var masks: Dictionary = cut.view_masks
	var mask: Image = null
	if masks.has(&"front_right"):
		mask = (masks[&"front_right"] as Array)[0] as Image
	var tint: Color = Unit.TRIBE_COLORS[0]
	for y in range(frame.get_height()):
		for x in range(frame.get_width()):
			var c: Color = frame.get_pixel(x, y)
			if c.a < 0.5:
				frame.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var m: float = mask.get_pixel(x, y).r if mask != null else 1.0
			frame.set_pixel(x, y, Color(c.r * lerpf(1.0, tint.r, m),
				c.g * lerpf(1.0, tint.g, m), c.b * lerpf(1.0, tint.b, m), 1.0))
	_save(_fill(frame), kind)
	if source != kind:
		print("  %s: aus %s" % [kind, source])


## `frame` cropped to its drawing and scaled up to the picture's height, standing on the
## lower edge.
func _fill(frame: Image) -> Image:
	var used: Rect2i = frame.get_used_rect()
	var crop: Image = frame.get_region(used)
	# Fill the picture's height (the handbook shows it scaled down anyway, so a
	# fractional nearest-neighbour factor costs nothing visible).
	var factor: float = float(OUT_SIZE) * (1.0 - MARGIN) / float(maxi(used.size.x, used.size.y))
	crop.resize(roundi(used.size.x * factor), roundi(used.size.y * factor), Image.INTERPOLATE_NEAREST)
	var out: Image = Image.create(OUT_SIZE, OUT_SIZE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()),
		Vector2i((OUT_SIZE - crop.get_width()) / 2, OUT_SIZE - crop.get_height() - 4))
	return out


## The first frame of "walk" from the front right (the head is up; "eat" looks at the grass).
func _animal(id: StringName) -> void:
	var dir: String = "res://assets/animals/%s/" % ANIMALS[id][0]
	var tint: Color = ANIMALS[id][1]
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "manifest.json"))
	var size: Vector2i = Vector2i(int(manifest.frame_width), int(manifest.frame_height))
	var sheet: Image = (load(dir + "walk.png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var row: int = PlaceholderSprites.VIEWS.find(&"front_right")
	var frame: Image = sheet.get_region(Rect2i(Vector2i(0, row * size.y), size))
	for y in range(size.y):
		for x in range(size.x):
			var c: Color = frame.get_pixel(x, y)
			frame.set_pixel(x, y, Color(0, 0, 0, 0) if c.a < 0.5 \
				else Color(c.r * tint.r, c.g * tint.g, c.b * tint.b))
	_save(_fill(frame), id)


## A big golden "?" (user spec 2026-12-25): "the shaman" is always one of the six below her.
func _question_mark(id: StringName) -> void:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(OUT_SIZE, OUT_SIZE)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var label: Label = Label.new()
	label.text = "?"
	label.size = Vector2(OUT_SIZE, OUT_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 210)
	label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	label.add_theme_color_override("font_outline_color", Color(0.16, 0.11, 0.05))
	label.add_theme_constant_override("outline_size", 22)
	view.add_child(label)
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	var img: Image = view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_save(img, id)
	view.queue_free()


# --- Buildings ----------------------------------------------------------------------

func _buildings() -> void:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	root.add_child(bm)
	bm.set_physics_process(false)
	bm.set_process(false)
	_keep = [nav, tribe, wpm, um, td]
	var placed: Dictionary = {}
	var i: int = 0
	for id in BUILDINGS.keys():
		var cell: Vector2i = Vector2i(16 + (i % 4) * 28, 16 + (i / 4) * 28)
		var b: Building = bm.place(load(BUILDINGS[id]) as PackedScene, tribe, cell, 0, true)
		if b == null:
			push_warning("Gebaeude %s nicht platziert" % id)
		else:
			placed[id] = b
		i += 1
	await _wait(0.5)
	for id in placed.keys():
		for other in placed.values():
			(other as Node3D).visible = other == placed[id]
		await _shoot(placed[id], id)
	for b in placed.values():
		(b as Node3D).visible = false


# --- Golemins and vehicles ----------------------------------------------------------

func _model(id: StringName) -> void:
	_clear_stage()
	var unit: Node3D = (load(MODELS[id]) as PackedScene).instantiate() as Node3D
	_stage.add_child(unit)
	unit.position = Vector3.ZERO
	await _wait(0.2)
	if unit is CrewedVehicle:
		(unit as CrewedVehicle).facing = Vector3(0.0, 0.0, 1.0)
		(unit as CrewedVehicle)._tick_visual(0.0)
		(unit as CrewedVehicle)._paint_flag(Unit.TRIBE_COLORS[0])
	await _wait(0.2)
	await _shoot(unit, id)


# --- Spell effects ------------------------------------------------------------------

func _spells() -> void:
	_clear_stage()
	var holder: Node3D = Node3D.new()
	_stage.add_child(holder)
	var funnel: TornadoVisual = TornadoVisual.new()
	funnel.setup(Balance.TORNADO_RADIUS, 12.0, Vector3.ZERO)
	holder.add_child(funnel)
	await _wait(1.0)
	await _shoot(holder, &"spell_tornado")

	_clear_stage()
	var big: Node3D = Node3D.new()
	_stage.add_child(big)
	var main: TornadoVisual = TornadoVisual.new()
	main.setup(Balance.SUPERTORNADO_RADIUS, 26.0, Vector3.ZERO)
	big.add_child(main)
	for k in range(Balance.SUPERTORNADO_SATELLITE_COUNT):
		var a: float = TAU * float(k) / float(Balance.SUPERTORNADO_SATELLITE_COUNT)
		var sat_holder: Node3D = Node3D.new()
		sat_holder.position = Vector3(cos(a), 0.0, sin(a)) * Balance.SUPERTORNADO_RADIUS * 1.6
		big.add_child(sat_holder)
		var sat: TornadoVisual = TornadoVisual.new()
		sat.setup(Balance.TORNADO_RADIUS, 10.0, sat_holder.position)
		sat_holder.add_child(sat)
	await _wait(1.0)
	await _shoot(big, &"spell_supertornado")

	_clear_stage()
	var swarm_holder: Node3D = Node3D.new()
	swarm_holder.position = Vector3(0.0, 1.5, 0.0)
	_stage.add_child(swarm_holder)
	var look: SwarmLook = SwarmLook.create(Balance.SWARM_RADIUS, 1.5, swarm_holder.get_instance_id())
	swarm_holder.add_child(look)
	look.step(swarm_holder.position, Vector3(1.0, 0.0, 0.3), 1.0, Balance.SWARM_LIFETIME)
	await _wait(0.6)
	await _shoot(swarm_holder, &"spell_swarm")

	_clear_stage()
	var ball: FireballLook = FireballLook.create(1.0)
	_stage.add_child(ball)
	await _wait(0.6)
	await _shoot(ball, &"spell_fireball")


# --- Trees (2026-12-12) ------------------------------------------------------------

## Every tree type fully grown, framed like the buildings; a type with variants shows them all
## side by side.
func _trees() -> void:
	for id in TREES.keys():
		_clear_stage()
		var group: Node3D = Node3D.new()
		_stage.add_child(group)
		var looks: Array = Balance.TREE_TYPE_PARAMS[TREES[id]].get("variants", [""])
		for i in range(looks.size()):
			var tree: TreeResource = TreeManager.TREE_SCENE.instantiate() as TreeResource
			tree.type = TREES[id]
			tree.set_stage(Balance.TREE_TYPE_PARAMS[TREES[id]].max_stage)
			# The cell decides the look: build the tree on a fitting one, then move it into the picture.
			while looks[i] != "" and tree.model_path() != looks[i]:
				tree.position.x += 1.0
			group.add_child(tree)
			tree.position = Vector3(3.0 * (float(i) - 0.5 * float(looks.size() - 1)), 0.0, 0.0)
		await _wait(0.2)
		await _shoot(group, id)
	_clear_stage()


# --- Spell scenes, ground and weather (2026-12-25) ----------------------------------------

## The spells that need units, animals or a stretch of coast. Each gets a fresh world, so none
## stands in the ground another one has torn up.
func _scenes() -> void:
	# Landbridge: from the shaman on the beach straight out over the water.
	var w: Dictionary = await _build_world(MapGenerator.DEFAULT_MAP)
	var td: TerrainData = w.td
	var shore: Array[Vector3] = _find_shore(td, 15.0)
	var tribe: Tribe = w.tribe
	tribe.shaman_kind = ShamanKind.WEREWOLF
	tribe.shaman = _spawn(w, "shaman", 0, shore[0], shore[1] - shore[0])
	(LandbridgeSpell.new() as Spell).execute(tribe, shore[1], w.ctx)
	await _tick_world(w.um, w.trees, td, LandbridgeSpell.DURATION + 0.3)
	await _shoot_world(shore[0].lerp(shore[1], 0.5), 30.0, &"spell_landbridge")
	_end_world(w)

	# Earthquake: the scarp open, its lava still running.
	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	var at: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c), 9)
	(EarthquakeSpell.new() as Spell).execute(w.tribe, at, w.ctx)
	await _tick_world(w.um, w.trees, td, EarthquakeSpell.DURATION + 0.4)
	await _shoot_world(at, 19.0, &"spell_earthquake")
	_end_world(w)

	# Flatten: a square cut into the near flank of a hill raised for it (the maps have no slope
	# on which the cut shows from every side).
	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	at = _find_open_grass(td, w.trees, 10)
	await _raise_hill(w, at + Vector3(0.0, 0.0, -6.0), 11.0, 8.0)
	at.y = td.get_height(at.x, at.z)
	(FlattenSpell.new() as Spell).execute(w.tribe, at, w.ctx)
	await _tick_world(w.um, w.trees, td, FlattenSpell.DURATION + 0.5)
	await _shoot_world(at, 25.0, &"spell_flatten")
	_end_world(w)

	# Sink: a stretch of coast that runs full of water.
	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	shore = _find_shore(td, 8.0)
	at = shore[0] - (shore[1] - shore[0]).normalized() * 5.0
	at.y = td.get_height(at.x, at.z)
	(SinkSpell.new() as Spell).execute(w.tribe, at, w.ctx)
	await _tick_world(w.um, w.trees, td, SinkSpell.DURATION + 0.5)
	await _shoot_world(at, 25.0, &"spell_sink")
	_end_world(w)

	# Hypnosis: enemy warriors that have changed sides, its sign over their heads. Close up:
	# the handbook shows the picture small.
	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	at = _find_open_grass(td, w.trees, 9)
	for p in [Vector2(-1.5, -1.1), Vector2(0.1, -1.4), Vector2(1.6, -0.9), Vector2(-0.8, 0.7),
			Vector2(0.9, 0.9)]:
		_spawn(w, "warrior", 1, at + Vector3(p.x, 0.0, p.y), Vector3(0.6, 0.0, 1.0))
	(HypnosisSpell.new() as Spell).execute(w.tribe, at, w.ctx)
	await _wait(0.5)
	await _shoot_world(at + Vector3(0.0, 1.5, 0.0), 6.8, &"spell_hypnosis")
	_end_world(w)

	# Stampede: the plague makes for the trees.
	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	at = _find_trees(td, w.trees, 6)
	for k in range(2):   # two charges: one alone is thin in so small a picture
		(StampedeSpell.new() as Spell).execute(w.tribe, at, w.ctx)
	await _tick_world(w.um, w.trees, td, 2.0, w.animals)
	var mid: Vector3 = _densest(w.animals.animals, 5.0)
	await _shoot_world(mid, 9.0, &"spell_stampede")
	_end_world(w)


## Ground the terrain page had no picture for: open water, a slope too steep to walk, decoration.
func _land() -> void:
	var w: Dictionary = await _build_world(MapGenerator.DEFAULT_MAP)
	var td: TerrainData = w.td
	var shore: Array[Vector3] = _find_shore(td, 14.0)
	await _shoot_world(shore[0].lerp(shore[1], 0.35), 20.0, &"terrain_water")
	var decor: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c) and GroundDecor.grass_count(td, c, WORLD_SEED) >= 2, 3)
	await _shoot_world(decor, 9.0, &"terrain_decor")
	_end_world(w)
	w = await _build_world("plateau")
	td = w.td
	await _shoot_world(_find_slope(td, 6.0, 30.0), 30.0, &"terrain_slope")
	_end_world(w)


## The same spot in fog, rain and storm, drawn by the game's own WeatherView.
func _weather() -> void:
	var w: Dictionary = await _build_world(MapGenerator.DEFAULT_MAP)
	var td: TerrainData = w.td
	var shore: Array[Vector3] = _find_shore(td, 14.0)
	var at: Vector3 = shore[0] - (shore[1] - shore[0]).normalized() * 3.0
	var env: Environment = _world_env.environment
	var ambient: float = env.ambient_light_energy
	var sun: float = _sun.light_energy
	env.ambient_light_energy = ambient * 1.5   # the views darken it: keep a small picture readable
	_sun.light_energy = sun * 1.5
	var weather: Weather = Weather.new()
	_stage.add_child(weather)
	var look: Node3D = load(WEATHER_VIEW).new()
	_view.add_child(look)   # it asks its viewport for the camera
	var middle: float = float(td.size) * 0.5
	look.setup(weather, _world_env, _sun, Vector2(middle, middle), td.rim_radius())
	for kind in [Weather.Kind.FOG, Weather.Kind.RAIN, Weather.Kind.STORM]:
		weather.set_weather(kind, 0.0)
		var beam: LightningSpell.LightningBeam = null
		if kind == Weather.Kind.STORM:
			beam = LightningSpell.LightningBeam.new()
			beam.position = at + Vector3(-2.0, 0.0, -1.5)
			_stage.add_child(beam)
		_aim_world(at, 24.0)
		await _wait(0.1)
		await _shoot_world(at, 24.0, StringName("weather_" + String(Weather.IDS[kind])))
		if is_instance_valid(beam):
			beam.queue_free()
	look.free()
	_world_env.environment = env
	env.ambient_light_energy = ambient
	_sun.light_energy = sun
	_sun.light_color = Color.WHITE
	_sun.shadow_opacity = 1.0
	_end_world(w)


## A unit of `kind` (scene name) for tribe `tribe_id` at `at`, looking along `facing`.
func _spawn(w: Dictionary, kind: String, tribe_id: int, at: Vector3, facing: Vector3) -> Unit:
	at.y = (w.td as TerrainData).get_height(at.x, at.z)
	var u: Unit = (w.um as UnitManager).spawn_unit(
		load("res://scenes/units/%s.tscn" % kind) as PackedScene, tribe_id, at)
	u.facing = Vector3(facing.x, 0.0, facing.z).normalized()
	return u


## [beach point, point `reach` metres out in the water], the water to the right or the front
## of the picture and the beach backed by land.
func _find_shore(td: TerrainData, reach: float) -> Array[Vector3]:
	var best: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var best_score: float = -INF
	for z in range(4, td.size - 4, 2):
		for x in range(4, td.size - 4, 2):
			var c: Vector2i = Vector2i(x, z)
			if not td.is_sand(c) or not td.is_walkable(c):
				continue
			var from: Vector3 = Vector3(float(x) + 0.5, 0.0, float(z) + 0.5)
			for dir: Vector3 in [Vector3(1, 0, 0), Vector3(0.8, 0, 0.6), Vector3(0.8, 0, -0.6)]:
				var score: float = 0.0
				for m in range(1, int(reach) + 7):
					var p: Vector3 = from + dir * float(m)
					if not td.has_ground(p.x, p.z):
						score -= 10.0
						continue
					if td.get_height(p.x, p.z) < TerrainData.SEA_LEVEL and m >= 2:
						score += 1.0
					var back: Vector3 = from - dir * float(m)
					if td.get_height(back.x, back.z) > TerrainData.SEA_LEVEL:
						score += 0.5
				if score > best_score:
					best_score = score
					best = [from, from + dir * reach]
	for i in range(2):
		best[i].y = maxf(td.get_height(best[i].x, best[i].z), TerrainData.SEA_LEVEL)
	return best


## The land cell whose square of `half` metres rises most from its near edge to its far one,
## evenly over its width and by no more than `most` metres: a slope the camera looks at.
func _find_slope(td: TerrainData, half: float, most: float) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_rise: float = -INF
	for z in range(12, td.size - 12, 2):
		for x in range(12, td.size - 12, 2):
			var near: float = 0.0
			var far: float = 0.0
			var uneven: float = 0.0
			for i in range(-2, 3):
				var px: float = float(x) + float(i) * half * 0.5
				var h_near: float = td.get_height(px, float(z) + half)
				var h_far: float = td.get_height(px, float(z) - half)
				near += h_near / 5.0
				far += h_far / 5.0
				uneven = maxf(uneven, maxf(absf(h_near - td.get_height(float(x), float(z) + half)),
					absf(h_far - td.get_height(float(x), float(z) - half))))
			var rise: float = far - near - 2.0 * uneven
			if near > TerrainData.SEA_LEVEL + 0.5 and far - near <= most and rise > best_rise:
				best_rise = rise
				best = Vector3(float(x), td.get_height(float(x), float(z)), float(z))
	return best


## A meadow without trees within `radius` cells.
func _find_open_grass(td: TerrainData, trees: TreeManager, radius: int) -> Vector3:
	return _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c) and trees.count_trees_near(
			Vector3(float(c.x), 0.0, float(c.y)), 3.0) == 0, radius)


## A round hill `height` metres high at `at`, through the terrain morph of the spells.
func _raise_hill(w: Dictionary, at: Vector3, radius: float, height: float) -> void:
	var td: TerrainData = w.td
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var lo: Vector2i = Vector2i(int(at.x - radius), int(at.z - radius))
	var span: int = int(radius * 2.0) + 1
	for z in range(lo.y, lo.y + span + 1):
		for x in range(lo.x, lo.x + span + 1):
			var t: float = clampf(1.0 - Vector2(float(x) - at.x, float(z) - at.z).length() / radius, 0.0, 1.0)
			if t > 0.0:
				var i: int = z * td.verts + x
				indices.append(i)
				targets.append(td.heights[i] + height * t * t * (3.0 - 2.0 * t))
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(w.ctx, {"indices": indices, "targets": targets,
		"rect": Rect2i(lo - Vector2i.ONE, Vector2i.ONE * (span + 2))}, 0.2)
	(w.um as UnitManager).register_projectile(morph)
	await _tick_world(w.um, w.trees, td, 0.4)


## Where the most of `animals` stand within `radius` of one of them.
func _densest(animals: Array, radius: float) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var most: int = -1
	for a in animals:
		var sum: Vector3 = Vector3.ZERO
		var count: int = 0
		for b in animals:
			if a.position.distance_to(b.position) <= radius:
				sum += b.position
				count += 1
		if count > most:
			most = count
			best = sum / float(count)
	return best


# --- World shots (2026-12-12) --------------------------------------------------------

## A real map (terrain, decoration, trees) with the spells cast on it through their own
## execute(); the unit manager is not processed, its projectiles are ticked here.
func _world() -> void:
	# The rock band: the plateau has plenty of it (the island hardly any).
	var w: Dictionary = await _build_world("plateau")
	var td: TerrainData = w.td
	var rock: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.cell_height(c) >= TerrainData.GRASS_MAX and td.is_walkable(c), 12)
	await _shoot_world(rock, 18.0, &"terrain_rock")
	_end_world(w)

	w = await _build_world(MapGenerator.DEFAULT_MAP)
	td = w.td
	var trees: TreeManager = w.trees
	var um: UnitManager = w.um
	var tribe: Tribe = w.tribe
	var ctx: SpellContext = w.ctx
	var beach: Vector3 = _find_ground(td, func(c: Vector2i) -> bool: return td.is_sand(c), 5)
	var meadow: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c) and GroundDecor.grass_count(td, c, WORLD_SEED) >= 2, 7)
	var forest: Vector3 = _find_trees(td, trees, 6)
	await _shoot_world(beach, 26.0, &"terrain_sand")
	await _shoot_world(meadow, 22.0, &"terrain_grass")

	# Tree growth: the green circle among trees.
	trees.add_growth_zone(forest)
	trees._rebuild_zone_mesh()
	await _shoot_world(forest, 20.0, &"spell_tree_growth")
	trees.growth_zones.clear()
	trees._rebuild_zone_mesh()

	# Lightning: the bolt into the meadow (the beam lives as long as we need it here).
	var beam: LightningSpell.LightningBeam = LightningSpell.LightningBeam.new()
	beam.position = meadow
	_stage.add_child(beam)
	await _shoot_world(meadow + Vector3(0.0, 9.0, 0.0), 34.0, &"spell_lightning")
	beam.queue_free()

	# Firestorm: the real shower; a single stone is in the air for a fraction of a second,
	# so a handful of its own launches shortly one after the other fill the still.
	var storm_at: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c), 9)
	(FirestormSpell.new() as Spell).execute(tribe, storm_at, ctx)
	await _tick_world(um, trees, td, 1.5)
	var shower: FirestormSpell.FirestormShower = null
	for p in um.projectiles:
		if p is FirestormSpell.FirestormShower:
			shower = p
	for k in range(30):
		if shower != null:
			shower._launch_bolt()
		await _tick_world(um, trees, td, 0.016)
	await _shoot_world(storm_at + Vector3(0.0, 7.0, 0.0), 24.0, &"spell_firestorm")
	await _tick_world(um, trees, td, FirestormSpell.DURATION)

	# Volcano: the mountain risen, the lava welling over the rim.
	var volcano_at: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.is_grass(c) and td.is_walkable(c) \
			and Vector2(c.x - storm_at.x, c.y - storm_at.z).length() > 35.0, 10)
	volcano_at.y = td.get_height(volcano_at.x, volcano_at.z)
	(VolcanoSpell.new() as Spell).execute(tribe, volcano_at, ctx)
	await _tick_world(um, trees, td, VolcanoSpell.DURATION * 2.0 + 3.4)
	volcano_at.y = td.get_height(volcano_at.x, volcano_at.z)
	await _shoot_world(volcano_at, 34.0, &"spell_volcano")

	# Scorched ground: what the lava left behind, around the volcano.
	await _tick_world(um, trees, td, 10.0)
	await _shoot_world(volcano_at, 40.0, &"terrain_scorched")

	# Göttervision (2026-12-22): the real fog over the map, explored ground around the
	# target and the 20 m circle in sight, cast through the spell's own execute().
	var fog: FogOfWar = FogOfWar.new()
	fog.set_physics_process(false)
	_stage.add_child(fog)
	fog.setup(td.size, [tribe] as Array[Tribe], um, null, true)
	ctx.fog = fog
	fog.reveal_area(0, forest, Balance.GOD_VISION_RADIUS * 1.8)
	(GodVisionSpell.new() as Spell).execute(tribe, forest, ctx)
	var fog_view: FogView = FogView.new()
	_stage.add_child(fog_view)
	fog_view.setup(fog, um, null)
	await _wait(0.6)
	await _shoot_world(forest, 75.0, &"spell_god_vision")
	ctx.fog = null
	_end_world(w)


## Terrain, trees (all grown), decoration and an unprocessed unit manager for `map_id`.
func _build_world(map_id: String) -> Dictionary:
	_clear_stage()
	var td: TerrainData = MapGenerator.create_terrain(map_id, WORLD_SEED)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	_stage.add_child(terrain)
	var bus: Node = root.get_node_or_null("/root/Events")
	if bus != null:
		bus.terrain_deformed.connect(terrain.apply_deformation)
	var nav: NavGrid = NavGrid.new(td)
	var trees: TreeManager = TreeManager.new()
	_stage.add_child(trees)
	trees.set_physics_process(false)
	trees.setup(td, nav)
	var area: float = float(td.size * td.size) / float(MapGenerator.STANDARD_SIZE * MapGenerator.STANDARD_SIZE)
	trees.spawn_trees(int(72.0 * area), WORLD_SEED)
	trees.spawn_groves(int(round(float(Balance.TREE_GROVES_PER_STANDARD_MAP) * area)))
	trees.spawn_palm_groves(int(round(float(Balance.TREE_PALM_GROVES_PER_STANDARD_MAP) * area)))
	for tree: TreeResource in trees.trees:
		tree.set_stage(tree.max_stage())
	var decor: GroundDecor = GroundDecor.new()
	_stage.add_child(decor)
	decor.setup(td, terrain, null, WORLD_SEED)
	decor.build_all_now()
	var tribe: Tribe = Tribe.new(0)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, Tribe.new(1)] as Array[Tribe], null, wpm)
	# The sprite renderers ask their viewport for the camera, so they live in _view.
	var units: UnitRenderer = UnitRenderer.new()
	_view.add_child(units)
	um.unit_renderer = units
	_stage.add_child(um)
	um.set_physics_process(false)   # after add_child: entering the tree turns it on
	um.set_process(false)
	var fx: StatusFxRenderer = StatusFxRenderer.new()
	_view.add_child(fx)
	fx.setup(um)
	var animals: Node = load(ANIMAL_MANAGER).new()
	_stage.add_child(animals)
	animals.set_physics_process(false)
	animals.setup(td, nav, um, null, trees, WORLD_SEED)
	var animal_look: Node3D = load(ANIMAL_RENDERER).new()
	_view.add_child(animal_look)
	animal_look.setup(animals)
	_keep.append_array([td, nav, tribe, wpm])
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.tree_manager = trees
	ctx.wood_pile_manager = wpm
	await _wait(0.5)
	return {"td": td, "terrain": terrain, "bus": bus, "trees": trees, "um": um, "tribe": tribe, "ctx": ctx,
		"animals": animals, "looks": [units, fx, animal_look]}


func _end_world(w: Dictionary) -> void:
	if w.bus != null:
		(w.bus as Node).terrain_deformed.disconnect((w.terrain as Terrain).apply_deformation)
	for look: Node in w.looks:
		look.free()
	_clear_stage()


## Ticks projectiles, trees and the scorch layer like a running match would.
func _tick_world(um: UnitManager, trees: TreeManager, td: TerrainData, seconds: float,
		animals: Node = null) -> void:
	var dt: float = 1.0 / 60.0
	var t: float = 0.0
	while t < seconds:
		um._tick_projectiles(dt)
		trees.tick(dt)
		td.tick_scorch(dt)
		if animals != null:
			animals.tick(dt)
		t += dt
		await process_frame


## Perspective shot from the game's camera angle, `boom` metres from `pivot`; square
## and opaque (the ground fills it).
func _shoot_world(pivot: Vector3, boom: float, name: StringName) -> void:
	_aim_world(pivot, boom)
	for i in range(8):   # the sprite renderers turn to the camera over a few frames
		await RenderingServer.frame_post_draw
	var img: Image = _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)   # opaque
	img.convert(Image.FORMAT_RGBA8)
	img.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_LANCZOS)
	_save(img, name)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL


func _aim_world(pivot: Vector3, boom: float) -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 45.0
	var pitch: float = deg_to_rad(WORLD_PITCH_DEG)
	_camera.look_at_from_position(pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


## Centre of the cell with the most matching cells within `radius` around it (coarse scan).
func _find_ground(td: TerrainData, wanted: Callable, radius: int) -> Vector3:
	var best: Vector2i = TerrainData.center_cell(td)
	var best_score: int = -1
	for z in range(radius, td.size - radius, 3):
		for x in range(radius, td.size - radius, 3):
			var score: int = 0
			for dz in range(-radius, radius + 1, 2):
				for dx in range(-radius, radius + 1, 2):
					if wanted.call(Vector2i(x + dx, z + dz)):
						score += 1
			if score > best_score:
				best_score = score
				best = Vector2i(x, z)
	var wx: float = float(best.x) + 0.5
	var wz: float = float(best.y) + 0.5
	return Vector3(wx, td.get_height(wx, wz), wz)


## Meadow spot with the most firs and leaf trees around it.
func _find_trees(td: TerrainData, trees: TreeManager, radius: int) -> Vector3:
	var cells: Dictionary = {}
	for tree: TreeResource in trees.trees:
		if tree.type == TreeResource.TreeType.STANDARD or tree.type == TreeResource.TreeType.LEAF:
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					cells[Vector2i(int(floor(tree.position.x)) + dx, int(floor(tree.position.z)) + dz)] = true
	return _find_ground(td, func(c: Vector2i) -> bool:
		return cells.has(c) and GroundDecor.grass_count(td, c, WORLD_SEED) >= 1, radius)


# --- Camera and output --------------------------------------------------------------

## Frames `subject` (its visible meshes) with the orthographic camera from the 3/4
## view, renders and saves it.
func _shoot(subject: Node3D, name: StringName) -> void:
	var box: AABB = _visible_aabb(subject)
	if box.size == Vector3.ZERO:
		push_warning("%s: nichts Sichtbares" % name)
		return
	var yaw: float = deg_to_rad(YAW_DEG)
	var pitch: float = deg_to_rad(PITCH_DEG)
	var dir: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var center: Vector3 = box.get_center()
	var dist: float = box.size.length() * 2.0 + 20.0
	_camera.look_at_from_position(center + dir * dist, center, Vector3.UP)
	# Fit: the box corners in camera space give the picture's extent.
	var inv: Transform3D = _camera.global_transform.affine_inverse()
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for c in range(8):
		var p: Vector3 = inv * box.get_endpoint(c)
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var mid: Vector2 = (lo + hi) * 0.5
	_camera.global_position += _camera.global_basis.x * mid.x + _camera.global_basis.y * mid.y
	_camera.size = maxf(hi.x - lo.x, hi.y - lo.y) / (1.0 - 2.0 * MARGIN)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	# Second pass (2026-12-25): the box of a skinned model is far bigger than what is drawn (the
	# golemins filled half the picture), so fit once more to the pixels.
	var seen: Rect2i = _drawn_rect(_view.get_texture().get_image())
	if seen.has_area():
		var per_px: float = _camera.size / float(RENDER_SIZE)
		var off: Vector2 = (Vector2(seen.get_center()) - Vector2.ONE * float(RENDER_SIZE) * 0.5) * per_px
		_camera.global_position += _camera.global_basis.x * off.x - _camera.global_basis.y * off.y
		_camera.size = float(maxi(seen.size.x, seen.size.y)) * per_px / (1.0 - 2.0 * FIT_MARGIN)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_LANCZOS)
	_save(img, name)


## The part of `img` something is drawn in, without the faint rim of a blob shadow.
func _drawn_rect(img: Image) -> Rect2i:
	img.convert(Image.FORMAT_RGBA8)
	var solid: BitMap = BitMap.new()
	solid.create_from_image_alpha(img, 0.25)
	var mask: Image = solid.convert_to_image()   # L8, white where solid
	mask.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = mask.get_data()
	for i in range(0, data.size(), 4):
		data[i + 3] = data[i]
	return Image.create_from_data(mask.get_width(), mask.get_height(), false,
		Image.FORMAT_RGBA8, data).get_used_rect()


## World AABB of every visible GeometryInstance3D under `node`.
func _visible_aabb(node: Node) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for child in n.get_children():
			stack.append(child)
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g == null or not g.is_visible_in_tree():
			continue
		var local: AABB = g.get_aabb()
		if local.size == Vector3.ZERO:
			continue
		var world: AABB = g.global_transform * local
		if first:
			out = world
			first = false
		else:
			out = out.merge(world)
	return out


func _clear_stage() -> void:
	for child in _stage.get_children():
		child.free()


func _save(img: Image, name: StringName) -> void:
	var path: String = _out_dir.path_join("%s.png" % name)
	img.save_png(path)
	_written.append(path.get_file())


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
