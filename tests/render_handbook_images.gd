extends SceneTree

## HANDBOOK IMAGES (2026-12-12) — renders the pictures the handbook shows next to its
## entries (Handbook.image_tag): buildings, golemins, vehicles and some spell effects
## as 3D models in a 3/4 view, the foot units and the shamans from their sprite sheets
## (front-right view, tinted in the first tribe colour, scaled to fill the height). NOT part of the suite.
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens and closes):
##   godot --path . -s res://tests/render_handbook_images.gd [-- <output dir>]
## Without an output dir the images go to res://assets/handbook/ (overwritten). Then
## run `--headless --import` once. Rerun this after a model or sprite changed.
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
}
const MODELS: Dictionary = {
	&"golem": "res://scenes/units/golem.tscn",
	&"demon_golem": "res://scenes/units/demon_golem.tscn",
	&"genesis_golem": "res://scenes/units/genesis_golem.tscn",
	&"siege": "res://scenes/units/siege_engine.tscn",
	&"fireram": "res://scenes/units/fire_ram.tscn",
	&"airship": "res://scenes/units/airship.tscn",
	&"flak": "res://scenes/units/crossbow_flak.tscn",
}
const SPRITES: Array[StringName] = [
	&"brave", &"warrior", &"firewarrior", &"preacher", &"technician", &"shaman",
	&"shaman_werewolf", &"shaman_harpy", &"shaman_fox_mage", &"shaman_lamia",
]

var _out_dir: String = "res://assets/handbook"
var _camera: Camera3D = null
## Square render target sharing the root's 3D world: the window itself is not square
## (project stretch), and resizing its picture to a square squashed every subject.
var _view: SubViewport = null
var _stage: Node3D = null
var _keep: Array = []
var _written: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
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
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 20.0, 0.0)
	sun.light_energy = 1.1
	root.add_child(sun)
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
	for kind in SPRITES:
		_sprite(kind)
	await _buildings()
	for id in MODELS.keys():
		await _model(id)
	await _spells()
	print("Handbuch-Bilder (%d) in %s:\n  %s" % [_written.size(),
		ProjectSettings.globalize_path(_out_dir), "\n  ".join(_written)])
	quit()


# --- Sprites ------------------------------------------------------------------------

## The idle drawing from the front right, tinted like the renderer does
## (rgb * mix(1, tribe colour, mask)), cropped and scaled up to fill the picture.
func _sprite(kind: StringName) -> void:
	var base: StringName = UnitSpriteLibrary.base_kind(kind)
	var source: StringName = kind
	var manifest: Dictionary = AssetLibrary.json("units/%s/manifest.json" % kind)
	var cut: Dictionary = UnitSpriteLibrary._cut_sheet(kind, "idle", manifest, -1)
	if cut.is_empty() and base != kind:
		source = base
		manifest = AssetLibrary.json("units/%s/manifest.json" % base)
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
	_save(out, kind)
	if source != kind:
		print("  %s: aus %s" % [kind, source])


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
	var img: Image = _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_LANCZOS)
	_save(img, name)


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
