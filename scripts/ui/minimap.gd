class_name Minimap extends Control

## Round, north-fixed minimap. The terrain is rendered once from TerrainData
## into an ImageTexture (height colour steps matching the terrain vertex
## colours, water dark) and refreshed partially on Events.terrain_deformed.
## An overlay in _draw() adds unit dots (tribe colour), building squares,
## tree dots and the camera marker; the overlay redraw is throttled (~0.2 s)
## and iterates the existing manager lists (never one object per unit per
## frame). Left click / drag moves the camera to the clicked spot.
##
## Coordinate mapping is exposed as static, headless-testable functions
## (world_to_map / map_to_world); pixels/points outside the inscribed circle
## are clipped so the map reads as round without a shader.

## Redraw interval for the moving overlay (dots + camera marker).
const OVERLAY_INTERVAL: float = 0.2
## Half the height of the goal diamond, pixels.
const GOAL_SIZE: float = 5.0

# Height colour steps — kept consistent with Terrain._color_for_height so the
# minimap matches the 3D terrain.
const SAND_TOP: float = TerrainData.GRASS_MIN
const ROCK_BOTTOM: float = TerrainData.GRASS_MAX
const COLOR_SAND: Color = Color(0.83, 0.74, 0.50)
const COLOR_GRASS: Color = Color(0.29, 0.55, 0.24)
const COLOR_ROCK: Color = Color(0.45, 0.44, 0.42)
# Matched to Terrain.COLOR_WATER / COLOR_WATER_HIGHLIGHT so world and minimap
# agree. The depth ramp below stays DELIBERATELY — the 3D sea is flat and opaque
# now, but the minimap needs it to keep channels and lakes readable.
# 2026-12-05: follows the darker, saturated royal-blue sea (rendered ~0.08/0.20/0.72).
const COLOR_WATER: Color = Color(0.06, 0.16, 0.62)
const COLOR_WATER_DEEP: Color = Color(0.02, 0.06, 0.36)
## Burnt ground (TerrainData.scorch) at full level; fades to the height colour.
const COLOR_SCORCH: Color = Color(0.13, 0.11, 0.10)

## Round island mask (default). Square maps (phase 7i) set this false so the
## corners — where players can start — are not clipped away.
var round_mask: bool = true

var _terrain_data: TerrainData = null
var _unit_manager: UnitManager = null
var _building_manager: BuildingManager = null
var _tree_manager: TreeManager = null
var _camera_rig: Node3D = null
## Campaign missions: where the goal marker stands (Vector3.INF: none), asked at every redraw.
var goal_marker: Callable = Callable()

var _texture: ImageTexture = null
var _image: Image = null
var _overlay_timer: float = 0.0
var _dragging: bool = false
## TerrainData.scorch_version the image shows, and the burnt cells painted for it.
var _scorch_seen: int = 0
var _scorch_drawn: Dictionary[int, bool] = {}
## Fog of war (2026-12-20): the player's darkness grid (FogOfWar.player_overlay) and the
## fog version it shows.
var _fog_tex: ImageTexture = null
var _fog_version: int = -1


## The sea's colours on this map (WorldLook); set before setup().
var water_color: Color = COLOR_WATER
var water_deep_color: Color = COLOR_WATER_DEEP
## The world's ground colour and its strength (WorldLook.ground_tint).
var ground_tint: Color = Color.WHITE
var ground_tint_strength: float = 0.0


func setup(p_terrain_data: TerrainData, p_unit_manager: UnitManager,
		p_building_manager: BuildingManager, p_tree_manager: TreeManager,
		p_camera_rig: Node3D, p_round_mask: bool = true) -> void:
	_terrain_data = p_terrain_data
	round_mask = p_round_mask
	_unit_manager = p_unit_manager
	_building_manager = p_building_manager
	_tree_manager = p_tree_manager
	_camera_rig = p_camera_rig
	_build_terrain_image()
	var events: Node = get_node_or_null("/root/Events")
	if events != null and not events.terrain_deformed.is_connected(_on_terrain_deformed):
		events.terrain_deformed.connect(_on_terrain_deformed)
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_overlay_timer -= delta
	if _overlay_timer <= 0.0:
		_overlay_timer = OVERLAY_INTERVAL
		_refresh_scorch()
		_refresh_fog()
		queue_redraw()


## The active fog of war, or null (no fog: everything is drawn as before).
static func _active_fog() -> FogOfWar:
	var fog: FogOfWar = FogOfWar.active
	return fog if fog != null and fog.enabled and fog.player_overlay != null else null


func _refresh_fog() -> void:
	var fog: FogOfWar = _active_fog()
	if fog == null or fog.version == _fog_version:
		return
	_fog_version = fog.version
	var img: Image = fog.player_overlay.duplicate() as Image
	if round_mask and _terrain_data != null:
		# The fog grid is square: clear it outside the disc, the corners stay transparent.
		if _fog_outside == null or _fog_outside.get_width() != img.get_width():
			_build_fog_outside(fog)
		img.blit_rect_mask(_fog_clear, _fog_outside, Rect2i(Vector2i.ZERO, img.get_size()),
			Vector2i.ZERO)
	if _fog_tex == null:
		_fog_tex = ImageTexture.create_from_image(img)
	else:
		_fog_tex.update(img)


## Masks of the fog cells off the disc (alpha 1) and a fully transparent fill.
var _fog_outside: Image = null
var _fog_clear: Image = null


func _build_fog_outside(fog: FogOfWar) -> void:
	var n: int = fog.grid_w
	_fog_outside = Image.create_empty(n, n, false, Image.FORMAT_LA8)
	_fog_clear = Image.create_empty(n, n, false, Image.FORMAT_LA8)
	for z in range(n):
		for x in range(n):
			var cell: Vector2i = Vector2i(int((float(x) + 0.5) * fog.cell_m),
				int((float(z) + 0.5) * fog.cell_m))
			if cell.x >= _terrain_data.size or cell.y >= _terrain_data.size \
					or not _terrain_data.in_disc(cell):
				_fog_outside.set_pixel(x, z, Color(1, 1, 1, 1))


## Burnt ground (2026-12-10) shows dark on the map and fades with the ground.
## Repaints only the burnt cells plus the ones that recovered since the last pass.
func _refresh_scorch() -> void:
	if _image == null or _terrain_data == null \
			or _terrain_data.scorch_version == _scorch_seen:
		return
	_scorch_seen = _terrain_data.scorch_version
	var n: int = _terrain_data.size
	var now: Dictionary[int, bool] = {}
	for idx: int in _terrain_data.scorch_cells():
		now[idx] = true
		@warning_ignore("integer_division")
		_image.set_pixel(idx % n, idx / n, _cell_color(idx % n, idx / n))
	for idx: int in _scorch_drawn:
		if not now.has(idx):
			@warning_ignore("integer_division")
			_image.set_pixel(idx % n, idx / n, _cell_color(idx % n, idx / n))
	_scorch_drawn = now
	_texture.update(_image)


# --- Static mapping / colour (headless-testable) ----------------------------

## World XZ (metres, 0..world_size) -> map pixel (0..map_size), clamped.
static func world_to_map(world_xz: Vector2, map_size: float, world_size: float) -> Vector2:
	if world_size <= 0.0:
		return Vector2.ZERO
	return Vector2(
		clampf(world_xz.x / world_size, 0.0, 1.0) * map_size,
		clampf(world_xz.y / world_size, 0.0, 1.0) * map_size)


## Map pixel (0..map_size) -> world XZ (metres, 0..world_size).
static func map_to_world(map_xz: Vector2, map_size: float, world_size: float) -> Vector2:
	if map_size <= 0.0:
		return Vector2.ZERO
	return Vector2(
		clampf(map_xz.x / map_size, 0.0, 1.0) * world_size,
		clampf(map_xz.y / map_size, 0.0, 1.0) * world_size)


## Height -> minimap colour. Below the sea line is dark water (depth-tinted for
## readability, unlike the flat 3D sea); above it follows the same
## sand/grass/rock ramp as the terrain vertex colours. The terrain's wet-shore
## band is intentionally NOT mirrored here — the minimap wants a crisp coast.
## `water` / `water_deep`: the map's own sea colours (WorldLook).
static func height_to_color(h: float, water: Color = COLOR_WATER,
		water_deep: Color = COLOR_WATER_DEEP) -> Color:
	if h <= TerrainData.SEA_LEVEL:
		var d: float = clampf((TerrainData.SEA_LEVEL - h) / TerrainData.SEA_LEVEL, 0.0, 1.0)
		return water.lerp(water_deep, d)
	if h < SAND_TOP:
		return COLOR_SAND
	if h < ROCK_BOTTOM:
		var t: float = (h - SAND_TOP) / (ROCK_BOTTOM - SAND_TOP)
		return COLOR_SAND.lerp(COLOR_GRASS, clampf(t * 2.0, 0.0, 1.0))
	return COLOR_GRASS.lerp(COLOR_ROCK, clampf((h - ROCK_BOTTOM) / 6.0, 0.0, 1.0))


# --- Terrain image ----------------------------------------------------------

func _build_terrain_image() -> void:
	if _terrain_data == null:
		return
	var n: int = _terrain_data.size
	_image = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for z in range(n):
		for x in range(n):
			_image.set_pixel(x, z, _cell_color(x, z))
	_texture = ImageTexture.create_from_image(_image)


## Colour for a cell, transparent outside the disc. Asks TerrainData.in_disc()
## rather than keeping a private copy of the circle formula (phase 10j): the
## minimap and the gameplay disc are now the same thing, and two formulas would
## eventually disagree by a cell.
func _cell_color(x: int, z: int) -> Color:
	if round_mask and not _terrain_data.in_disc(Vector2i(x, z)):
		return Color(0, 0, 0, 0)
	var col: Color = height_to_color(_terrain_data.cell_height(Vector2i(x, z)),
		water_color, water_deep_color)
	if ground_tint_strength > 0.0:
		var h: float = _terrain_data.cell_height(Vector2i(x, z))
		if h > TerrainData.SEA_LEVEL:
			# Height still reads: the pit darker, the hills lighter.
			var shade: Color = ground_tint * clampf(0.72 + (h - 3.0) * 0.045, 0.7, 1.35)
			col = col.lerp(Color(shade, 1.0), ground_tint_strength)
	var burn: float = _terrain_data.scorch_level(Vector2i(x, z))
	if burn > 0.0:
		col = col.lerp(COLOR_SCORCH, burn)
	return col


func _on_terrain_deformed(rect: Rect2i) -> void:
	if _image == null or _terrain_data == null:
		return
	var x0: int = clampi(rect.position.x, 0, _terrain_data.size - 1)
	var z0: int = clampi(rect.position.y, 0, _terrain_data.size - 1)
	var x1: int = clampi(rect.position.x + rect.size.x, 0, _terrain_data.size)
	var z1: int = clampi(rect.position.y + rect.size.y, 0, _terrain_data.size)
	for z in range(z0, z1):
		for x in range(x0, x1):
			_image.set_pixel(x, z, _cell_color(x, z))
	_texture.update(_image)
	queue_redraw()


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	var s: float = minf(size.x, size.y)
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, Vector2(s, s)), false)
	# Gold rim — circle for round maps, square frame for the square maps.
	if round_mask:
		draw_arc(Vector2(s * 0.5, s * 0.5), s * 0.5 - 1.0, 0.0, TAU, 48,
			UiTheme.GOLD, 2.0, true)
	else:
		draw_rect(Rect2(Vector2.ONE, Vector2(s - 2.0, s - 2.0)), UiTheme.GOLD, false, 2.0)
	var world: float = float(_terrain_data.size)
	var center: Vector2 = Vector2(s * 0.5, s * 0.5)
	var radius: float = s * 0.5

	# Trees (dark green), then buildings (squares), then units (dots on top).
	if _tree_manager != null:
		_refresh_trees(int(s), world)
		if _tree_tex != null:
			draw_texture_rect(_tree_tex, Rect2(Vector2.ZERO, Vector2(s, s)), false)
	# Fog of war (2026-12-20): never seen dark, seen before dimmed; enemy buildings only
	# once seen (ghosts of the destroyed ones included), enemy units only in sight.
	var fog: FogOfWar = _active_fog()
	if fog != null:
		if _fog_tex == null:
			_refresh_fog()
		var fog_px: float = s * fog.extent() / world
		draw_texture_rect(_fog_tex, Rect2(Vector2.ZERO, Vector2(fog_px, fog_px)), false)
		for rec in fog.memory_of(fog.player_tribe):
			if FogOfWar.is_ghost(rec):
				_draw_square(_to_map(rec["pos"], s, world), center, radius,
					_tribe_color(rec["tribe"]))
	if _building_manager != null:
		for b: Building in _building_manager.buildings:
			if fog != null and (b._destroyed or not fog.player_shows_building(b)):
				continue
			var col: Color = _tribe_color(b.tribe_id)
			_draw_square(_to_map(b.center_world(), s, world), center, radius, col)
	if _unit_manager != null:
		for u: Unit in _unit_manager.units:
			if u.state == Unit.State.DEAD:
				continue
			if fog != null and fog.hides_unit(u):
				continue
			_draw_point(_to_map(u.position, s, world), center, radius,
				_tribe_color(u.tribe_id), 2.0)

	# The mission's goal: a golden diamond, held at the rim when it lies outside.
	var goal: Vector3 = goal_marker.call() if goal_marker.is_valid() else Vector3.INF
	if goal != Vector3.INF:
		var g: Vector2 = _to_map(goal, s, world)
		if round_mask:
			g = center + (g - center).limit_length(radius - GOAL_SIZE - 1.0)
		for ring in [[GOAL_SIZE + 1.5, Color(0, 0, 0, 0.75)], [GOAL_SIZE, UiTheme.GOLD]]:
			var r: float = ring[0]
			draw_colored_polygon(PackedVector2Array([g + Vector2(0, -r), g + Vector2(r, 0),
				g + Vector2(0, r), g + Vector2(-r, 0)]), ring[1])

	# Camera view marker.
	if _camera_rig != null:
		var m: Vector2 = _to_map(_camera_rig.global_position, s, world)
		if _inside(m, center, radius):
			draw_circle(m, 4.0, Color(1, 1, 1, 0.9), false, 1.5)


## The trees as one picture (2026-12-22: up to 8000 of them, one draw_rect each was too
## many): one pixel per tree at the size of the map on screen, painted anew when trees came
## or went, at most every TREE_INTERVAL.
const TREE_INTERVAL: float = 2.0
const COLOR_TREE: Color = Color(0.15, 0.3, 0.12)
var _tree_tex: ImageTexture = null
var _tree_version: int = -1
var _tree_edge: int = 0
var _tree_age_ms: int = 0


func _refresh_trees(edge: int, world: float) -> void:
	var now: int = Time.get_ticks_msec()
	if edge <= 0 or (_tree_tex != null and edge == _tree_edge and (_tree_version == _tree_manager.version
			or now - _tree_age_ms < int(TREE_INTERVAL * 1000.0))):
		return
	_tree_version = _tree_manager.version
	_tree_age_ms = now
	var img: Image = tree_image(_tree_manager.trees, edge, world, round_mask)
	if _tree_tex != null and edge == _tree_edge:
		_tree_tex.update(img)
	else:
		_tree_tex = ImageTexture.create_from_image(img)
	_tree_edge = edge


## `edge` x `edge` pixels, transparent but for the trees (no undergrowth). Static, testable.
static func tree_image(trees: Array[TreeResource], edge: int, world: float,
		round_map: bool) -> Image:
	var img: Image = Image.create_empty(edge, edge, false, Image.FORMAT_RGBA8)
	img.fill(Color(COLOR_TREE, 0.0))
	var bytes: PackedByteArray = img.get_data()
	var k: float = float(edge) / world
	var mid: float = float(edge) * 0.5
	for tree in trees:
		if tree.is_undergrowth():
			continue
		var x: float = tree.position.x * k
		var z: float = tree.position.z * k
		if round_map and Vector2(x - mid, z - mid).length() > mid:
			continue
		bytes[(clampi(int(z), 0, edge - 1) * edge + clampi(int(x), 0, edge - 1)) * 4 + 3] = 255
	return Image.create_from_data(edge, edge, false, Image.FORMAT_RGBA8, bytes)


func _to_map(world_pos: Vector3, s: float, world: float) -> Vector2:
	return world_to_map(Vector2(world_pos.x, world_pos.z), s, world)


func _inside(p: Vector2, center: Vector2, radius: float) -> bool:
	if not round_mask:
		return true   # square map: the whole s×s frame is valid
	return p.distance_to(center) <= radius


func _draw_point(p: Vector2, center: Vector2, radius: float, col: Color, sz: float) -> void:
	if not _inside(p, center, radius):
		return
	draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col, true)


func _draw_square(p: Vector2, center: Vector2, radius: float, col: Color) -> void:
	if not _inside(p, center, radius):
		return
	draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), col, true)
	draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(0, 0, 0, 0.6), false, 1.0)


func _tribe_color(tribe_id: int) -> Color:
	if tribe_id >= 0 and tribe_id < Unit.TRIBE_COLORS.size():
		return Unit.TRIBE_COLORS[tribe_id]
	return Color.WHITE


# --- Input (click / drag to move the camera) --------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				_move_camera_to(mb.position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_move_camera_to((event as InputEventMouseMotion).position)
		accept_event()


func _move_camera_to(local_pos: Vector2) -> void:
	if _camera_rig == null:
		return
	var s: float = minf(size.x, size.y)
	# A click in the transparent corner of a round minimap used to send the camera
	# into the void (there was no guard at all here).
	if not _inside(local_pos, Vector2(s, s) * 0.5, s * 0.5):
		return
	var world: Vector2 = map_to_world(local_pos, s, float(_terrain_data.size))
	_camera_rig.global_position.x = world.x
	_camera_rig.global_position.z = world.y
	queue_redraw()
