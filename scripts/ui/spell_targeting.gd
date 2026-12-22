class_name SpellTargeting extends Control

## Spell target-mode controller (no buttons of its own — the sidebar's spell
## tab and the 1-5 hotkeys drive it via toggle_targeting()). A gold ring
## indicator follows the mouse over the terrain; left click casts the armed
## spell via TribeCommands.cast_spell (the shaman walks into cast range
## first), Esc or right click cancels. While active the SelectionManager
## ignores mouse input (it checks is_active()); clicks over the sidebar are
## ignored (Sidebar.is_mouse_over_ui()).

const RAY_LENGTH: float = 1000.0
const TERRAIN_MASK: int = 1   # the indicator snaps to terrain only

## Hotkey order of the spells (input actions cast_spell_1..19: keys 1-9, 0, ß,
## ´, X, C, Y, N, M, O and U); matches Sidebar.default_spell_entries().
const HOTKEY_SPELLS: Array[StringName] = [
	&"fireball", &"lightning", &"swarm", &"landbridge", &"tornado",
	&"earthquake", &"volcano", &"firestorm", &"flatten", &"sink",
	&"supertornado", &"hypnosis", &"golem", &"demon_golem", &"genesis_golem",
	&"tree_growth", &"angel_golem", &"god_vision", &"stampede"]

## Damaging spells that may lock onto an enemy DEVICE (catapult, fire ram,
## airship) under the cursor: the cast then tracks that unit's live position.
const DEVICE_SPELLS: Array[StringName] = [&"fireball", &"lightning", &"tornado", &"supertornado"]
## Spells that lock onto an enemy GOLEM under the cursor the same way, with the same red blink of its
## ring (user spec 2026-11-23: lightning on a golem shows its target ring like on an airship).
## The fireball too since 2026-12-22: it flies at her body, from its range measured to her hit circle.
const GOLEM_SPELLS: Array[StringName] = [&"fireball", &"lightning"]

var _tribe_commands: TribeCommands = null
var _tribe: Tribe = null
var _world_root: Node3D = null   # parent for the cursor indicator
var _build_menu: BuildMenu = null
var _selection: SelectionManager = null   # for picking enemy devices

var _armed_spell: StringName = &""
var _cursor: Node3D = null
## Cursor variants: gold ring (default) vs. square outline (flatten spell —
## its effect area is a hard-edged square).
var _cursor_ring: Node3D = null
var _cursor_square: Node3D = null
## Terrain-conforming ring around the shaman showing the armed spell's cast
## range, rebuilt every frame at her (moving) position — it hugs slopes
## instead of a flat disc sinking into hills (targets beyond it are allowed:
## she walks closer first). World-origin ImmediateMesh.
var _range_mesh: MeshInstance3D = null
var _range_radius: float = 0.0
## Terrain-conforming aim-cursor ring, rebuilt at the mouse hit point each
## frame. The tip sphere / flatten square still ride the moving _cursor node.
var _cursor_ring_mesh: MeshInstance3D = null
const CURSOR_RING_RADIUS: float = 1.2
const C_RANGE_RING: Color = Color(0.55, 0.8, 1.0, 0.8)
const C_CURSOR_RING: Color = Color(0.98, 0.85, 0.45, 0.9)
## Effect area at the aim point (user spec 2026-12-06): the real radius of the armed
## spell, terrain-conforming; a faint second ring for the wider secondary zone.
const C_AREA_RING: Color = Color(1.0, 0.55, 0.25, 0.85)
const C_AREA_FAINT: Color = Color(1.0, 0.55, 0.25, 0.4)
const C_AREA_GROWTH: Color = Color(0.35, 0.9, 0.35, 0.85)
## Square cursor of the hypnosis area (the flatten square is _cursor_square).
var _cursor_hypnosis: Node3D = null

## Spell ward (phase 10m, user spec 2026-12-07): while a spell is armed every
## manned enemy watchtower shows its ward as a red terrain ring with a faint inner
## hem; over a warded point the aim rings turn red and a label says why. A refused
## click or a cast called off on the way blinks that tower's ring.
const C_WARD_RING: Color = Color(0.95, 0.18, 0.12, 0.9)
const C_WARD_HEM: Color = Color(0.95, 0.18, 0.12, 0.22)
const C_WARD_FLASH: Color = Color(1.0, 0.45, 0.35, 1.0)
const C_CURSOR_WARDED: Color = Color(1.0, 0.25, 0.2, 0.95)
const WARD_HEM_WIDTH: float = 1.4
const WARD_FLASH_TIME: float = 1.2
const WARD_LABEL_TEXT: String = "Wachturm bannt Zauber"
const WARD_LABEL_OFFSET: Vector2 = Vector2(18.0, 14.0)
var _ward_mesh: MeshInstance3D = null
var _ward_label: Label = null
## Blinking ward rings: tower -> seconds left (entries may be freed).
var _ward_flash: Dictionary = {}


func setup(p_tribe_commands: TribeCommands, p_tribe: Tribe,
		p_world_root: Node3D, p_build_menu: BuildMenu = null,
		p_selection: SelectionManager = null) -> void:
	_tribe_commands = p_tribe_commands
	_tribe = p_tribe
	_world_root = p_world_root
	_build_menu = p_build_menu
	_selection = p_selection


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ward_label = Label.new()
	_ward_label.name = "WardLabel"
	_ward_label.text = WARD_LABEL_TEXT
	_ward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ward_label.z_index = 100
	_ward_label.add_theme_font_size_override("font_size", 15)
	_ward_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	_ward_label.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.01))
	_ward_label.add_theme_constant_override("outline_size", 4)
	_ward_label.visible = false
	add_child(_ward_label)
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.spell_warded.connect(_on_spell_warded)


## The player's cast was called off by a ward on the way: blink that tower.
func _on_spell_warded(tribe_id: int, _spell_id: StringName, tower: Node) -> void:
	if _tribe != null and tribe_id == _tribe.id and tower is Watchtower:
		flash_ward(tower as Watchtower)


## Blinks the ward ring of `tower` for WARD_FLASH_TIME seconds.
func flash_ward(tower: Watchtower) -> void:
	if tower != null and is_instance_valid(tower):
		_ward_flash[tower] = WARD_FLASH_TIME


## The manned enemy watchtower that bans casting at `point`, or null.
func ward_at(point: Vector3) -> Watchtower:
	if _tribe_commands == null or _tribe == null:
		return null
	return _tribe_commands.spell_ward_at(_tribe, point)


func is_active() -> bool:
	return _armed_spell != &""


func armed_spell() -> StringName:
	return _armed_spell


## Arms the spell for targeting (called by the sidebar / hotkeys). Ignored
## when the spell has no stored charge or the shaman is dead. Cancels a
## running building placement — only one target mode at a time.
func start_targeting(spell_id: StringName) -> void:
	if _tribe == null:
		return
	var spell: Spell = _tribe.get_spell(spell_id)
	if spell == null or spell.charges <= 0:
		return
	var shaman: Unit = _tribe.shaman
	if shaman == null or not is_instance_valid(shaman) \
			or shaman.state == Unit.State.DEAD:
		return
	if _build_menu != null and _build_menu.is_active():
		_build_menu.cancel()
	_armed_spell = spell_id
	_ensure_cursor()
	var square: bool = spell_id == &"flatten" or spell_id == &"hypnosis"
	if _cursor_ring != null:
		_cursor_ring.visible = not square
	if _cursor_ring_mesh != null:
		_cursor_ring_mesh.visible = not square
	if _cursor_square != null:
		_cursor_square.visible = spell_id == &"flatten"
	if _cursor_hypnosis != null:
		_cursor_hypnosis.visible = spell_id == &"hypnosis"
	_show_range_ring(spell.cast_range)


## Same hotkey/button again disarms; a different spell switches over.
func toggle_targeting(spell_id: StringName) -> void:
	if _armed_spell == spell_id:
		cancel()
	else:
		start_targeting(spell_id)


func cancel() -> void:
	_armed_spell = &""
	if _cursor != null:
		_cursor.visible = false
	if _cursor_ring_mesh != null:
		_cursor_ring_mesh.visible = false
		(_cursor_ring_mesh.mesh as ImmediateMesh).clear_surfaces()
	if _range_mesh != null:
		_range_mesh.visible = false
		(_range_mesh.mesh as ImmediateMesh).clear_surfaces()
	if _ward_label != null:
		_ward_label.visible = false
	# The ward rings vanish with the next frame (_update_wards) unless one blinks.


func _ensure_cursor() -> void:
	if _cursor != null or _world_root == null:
		return
	_cursor = Node3D.new()
	_cursor.name = "SpellCursor"
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.85, 0.45)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_ring = Node3D.new()
	_cursor_ring.name = "RingCursor"
	_cursor.add_child(_cursor_ring)
	var tip: MeshInstance3D = MeshInstance3D.new()
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	tip.mesh = sphere
	tip.material_override = mat
	tip.position.y = 0.3
	_cursor_ring.add_child(tip)
	_cursor_square = _make_square_cursor(mat)
	_cursor.add_child(_cursor_square)
	_cursor_hypnosis = _make_square_cursor(mat, Balance.HYPNOSIS_AREA_SIZE * 0.5)
	_cursor.add_child(_cursor_hypnosis)
	_cursor.visible = false
	_world_root.add_child(_cursor)
	# Terrain-conforming aim ring (world-origin, rebuilt each frame in _process).
	_cursor_ring_mesh = MeshInstance3D.new()
	_cursor_ring_mesh.name = "CursorRingMesh"
	_cursor_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor_ring_mesh.mesh = ImmediateMesh.new()
	_cursor_ring_mesh.material_override = TerrainRing.make_material()
	_cursor_ring_mesh.visible = false
	_world_root.add_child(_cursor_ring_mesh)


## Square outline (four thin bars) matching a square spell area — the flatten
## spell's by default, the hypnosis square with its own half extent.
func _make_square_cursor(mat: StandardMaterial3D,
		half: float = FlattenSpell.HALF_EXTENT) -> Node3D:
	var square: Node3D = Node3D.new()
	square.name = "SquareCursor"
	var side: float = half * 2.0
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.15, -half),
		Vector3(0.0, 0.15, half),
		Vector3(-half, 0.15, 0.0),
		Vector3(half, 0.15, 0.0)]
	for i in range(4):
		var bar: MeshInstance3D = MeshInstance3D.new()
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(side, 0.12, 0.18) if i < 2 else Vector3(0.18, 0.12, side)
		bar.mesh = box
		bar.material_override = mat
		bar.position = offsets[i]
		square.add_child(bar)
	square.visible = false
	return square


## Ensures the (world-origin) range-ring mesh exists and stores the radius;
## the ring itself is rebuilt terrain-conforming each frame in _process.
func _show_range_ring(radius: float) -> void:
	if _world_root == null:
		return
	if is_inf(radius):
		# Göttervision (2026-12-22) reaches everywhere: no range ring at all.
		if _range_mesh != null:
			_range_mesh.visible = false
			(_range_mesh.mesh as ImmediateMesh).clear_surfaces()
		return
	if _range_mesh == null:
		_range_mesh = MeshInstance3D.new()
		_range_mesh.name = "SpellRangeMesh"
		_range_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_range_mesh.mesh = ImmediateMesh.new()
		_range_mesh.material_override = TerrainRing.make_material()
		_world_root.add_child(_range_mesh)
	_range_radius = radius
	_range_mesh.visible = true


func _process(delta: float) -> void:
	_update_wards(delta)
	if not is_active():
		return
	# The shaman died mid-targeting: drop the mode entirely.
	var shaman: Unit = _tribe.shaman if _tribe != null else null
	if shaman == null or not is_instance_valid(shaman) \
			or shaman.state == Unit.State.DEAD:
		cancel()
		return
	var td: TerrainData = GameState.terrain_data
	# Range ring: rebuilt terrain-conforming each frame. A garrisoned shaman
	# (7h) casts from the tower with +3 m reach — show the real ring there.
	if _range_mesh != null and _range_mesh.visible:
		var origin: Vector3 = shaman.position
		var radius: float = _range_radius
		if shaman.garrison_housed and shaman.garrison_target != null \
				and is_instance_valid(shaman.garrison_target):
			origin = shaman.garrison_target.center_world()
			radius += Watchtower.TOWER_RANGE_BONUS
		elif shaman.rides_airborne() and shaman.siege_engine != null \
				and is_instance_valid(shaman.siege_engine):
			# Casting from an airship deck adds +3 m, centred on the hull — mirror
			# the reach that Shaman.order_cast actually allows from the deck.
			origin = shaman.siege_engine.position
			radius += Balance.AIRSHIP_RANGE_BONUS
		var rim: ImmediateMesh = _range_mesh.mesh as ImmediateMesh
		rim.clear_surfaces()
		TerrainRing.add_band(rim, origin, radius, td, C_RANGE_RING)
	if _cursor == null:
		return
	var hit: Dictionary = {} if Sidebar.is_mouse_over_ui() \
		else _terrain_hit(get_viewport().get_mouse_position())
	if hit.is_empty():
		_cursor.visible = false
		if _cursor_ring_mesh != null:
			(_cursor_ring_mesh.mesh as ImmediateMesh).clear_surfaces()
		if _ward_label != null:
			_ward_label.visible = false
		return
	_cursor.position = hit.position
	_cursor.visible = true
	# Spell ward (phase 10m): over a warded point the aim rings turn red — for the
	# square spells too, which otherwise show no ring — and the label names the cause.
	var warded: bool = ward_at(hit.position) != null
	if _ward_label != null:
		_ward_label.visible = warded
		if warded:
			_ward_label.position = get_local_mouse_position() + WARD_LABEL_OFFSET
	if _cursor_ring_mesh != null:
		_cursor_ring_mesh.visible = warded or not _is_square_spell(_armed_spell)
	# Aim ring: rebuilt terrain-conforming at the cursor point.
	if _cursor_ring_mesh != null and _cursor_ring_mesh.visible:
		var cim: ImmediateMesh = _cursor_ring_mesh.mesh as ImmediateMesh
		cim.clear_surfaces()
		TerrainRing.add_band(cim, hit.position, CURSOR_RING_RADIUS, td,
			C_CURSOR_WARDED if warded else C_CURSOR_RING)
		for ring in area_rings(_armed_spell):
			TerrainRing.add_band(cim, hit.position, float(ring[0]), td,
				C_CURSOR_WARDED if warded else ring[1] as Color)


static func _is_square_spell(spell_id: StringName) -> bool:
	return spell_id == &"flatten" or spell_id == &"hypnosis"


## Ward rings (phase 10m): every manned enemy watchtower while a spell is armed,
## otherwise only the blinking ones (a cast called off on the way). Rebuilt each
## frame like the range ring — towers get manned and emptied at any time.
func _update_wards(delta: float) -> void:
	for key in _ward_flash.keys():
		var left: float = float(_ward_flash[key]) - delta
		if left <= 0.0 or not is_instance_valid(key):
			_ward_flash.erase(key)
		else:
			_ward_flash[key] = left
	var towers: Array = []
	if is_active() and _tribe_commands != null:
		towers.append_array(_tribe_commands.spell_wards_against(_tribe))
	for key in _ward_flash.keys():
		if not towers.has(key):
			towers.append(key)
	if towers.is_empty():
		if _ward_mesh != null and _ward_mesh.visible:
			(_ward_mesh.mesh as ImmediateMesh).clear_surfaces()
			_ward_mesh.visible = false
		return
	if _ward_mesh == null:
		if _world_root == null:
			return
		_ward_mesh = MeshInstance3D.new()
		_ward_mesh.name = "SpellWardMesh"
		_ward_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ward_mesh.mesh = ImmediateMesh.new()
		_ward_mesh.material_override = TerrainRing.make_material()
		_world_root.add_child(_ward_mesh)
	_ward_mesh.visible = true
	var td: TerrainData = GameState.terrain_data
	var im: ImmediateMesh = _ward_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)   # one surface for all towers
	for t in towers:
		if not is_instance_valid(t):
			continue
		var r: float = (t as Watchtower).spell_ward_radius()
		var c: Vector3 = t.center_world()
		var ring_color: Color = C_WARD_RING
		if _ward_flash.has(t):
			# Two blinks per second, bright on, the plain ring off.
			var left: float = float(_ward_flash[t])
			if int(left * 4.0) % 2 == 0:
				ring_color = C_WARD_FLASH
		TerrainRing.add_band_triangles(im, c, r - TerrainRing.THICKNESS, td, C_WARD_HEM,
			WARD_HEM_WIDTH)
		TerrainRing.add_band_triangles(im, c, r, td, ring_color, 0.3)
	im.surface_end()


## Effect-area rings for the aim cursor (user spec 2026-12-06): [radius, colour] per
## ring, empty for spells without a round area (flatten and hypnosis show a square).
static func area_rings(spell_id: StringName) -> Array:
	match spell_id:
		&"volcano":
			return [[Balance.VOLCANO_RADIUS, C_AREA_RING]]
		&"earthquake":
			return [[Balance.EARTHQUAKE_RADIUS, C_AREA_RING]]
		&"firestorm":
			# Impacts inside the spread; panic out to the wider ring.
			return [[Balance.FIRESTORM_SPREAD_RADIUS, C_AREA_RING],
				[Balance.FIRESTORM_PANIC_RADIUS, C_AREA_FAINT]]
		&"supertornado":
			# The big funnel; its two small satellites start on the faint ring.
			return [[Balance.SUPERTORNADO_RADIUS, C_AREA_RING],
				[Balance.SUPERTORNADO_SATELLITE_DIST, C_AREA_FAINT]]
		&"sink":
			return [[Balance.SINK_RADIUS, C_AREA_RING]]
		&"tree_growth":
			return [[Balance.TREE_GROWTH_SPELL_RADIUS, C_AREA_GROWTH]]
		&"god_vision":
			return [[Balance.GOD_VISION_RADIUS, C_AREA_RING]]
		&"stampede":
			return [[Balance.STAMPEDE_RADIUS, C_AREA_RING]]
	return []


## A refused cast click: the mode stays armed. Into a ward (phase 10m) the tower's
## ring blinks so the cause is plain; any other refusal (from an airship deck: out
## of reach or the ship is moving; from a tower: out of reach) plays the blocked
## cue — before 2026-12-10 those failed without any sign (user report).
func _refused(point: Vector3) -> void:
	var tower: Watchtower = ward_at(point)
	if tower != null:
		flash_ward(tower)
	elif _selection != null:
		_selection._play_blocked_sound()


func _terrain_hit(screen_pos: Vector2) -> Dictionary:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + dir * RAY_LENGTH)
	query.collision_mask = TERRAIN_MASK
	var hit: Dictionary = space.intersect_ray(query)
	# Void (phase 10j): HeightMapShape3D stays rectangular, so the ray hits out
	# there — but there is no ground. Reported as a MISS, so the cursor and the aim
	# ring hide and the void visibly offers no target.
	if not hit.is_empty():
		var td: TerrainData = GameState.terrain_data
		if td != null and not td.has_ground(hit.position.x, hit.position.z):
			return {}
	return hit


func _unhandled_input(event: InputEvent) -> void:
	# Hotkeys 1-5 toggle the matching spell's target mode.
	for i in range(HOTKEY_SPELLS.size()):
		if event.is_action_pressed("cast_spell_%d" % (i + 1)):
			toggle_targeting(HOTKEY_SPELLS[i])
			get_viewport().set_input_as_handled()
			return
	if not is_active():
		return
	if event.is_action_pressed("ui_cancel"):
		cancel()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb: InputEventMouseButton = event
		if Sidebar.is_mouse_over_ui():
			return   # clicks over the sidebar never cast/cancel
		if mb.button_index == MOUSE_BUTTON_LEFT:
			# Damaging spells may lock onto an enemy device (catapult/ram/airship)
			# under the cursor: cast at its LIVE position with a red confirm ring,
			# so the moving device is reliably hit (the shaman walks into range
			# first). A ground click falls through to the normal terrain cast.
			if _armed_spell in DEVICE_SPELLS and _selection != null:
				var dev: Unit = _selection.enemy_device_at(mb.position)
				if dev == null and _armed_spell in GOLEM_SPELLS:
					dev = _selection.enemy_golem_at(mb.position)
				if dev != null:
					if _tribe_commands != null and _tribe_commands.cast_spell(
							_tribe, _armed_spell, dev.position, dev):
						dev.flash_target_ring()   # red blink marks the spell target
						cancel()
					else:
						_refused(dev.position)
					get_viewport().set_input_as_handled()
					return
			var hit: Dictionary = _terrain_hit(mb.position)
			if not hit.is_empty() and _tribe_commands != null:
				if _tribe_commands.cast_spell(_tribe, _armed_spell, hit.position):
					cancel()
				else:
					_refused(hit.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			get_viewport().set_input_as_handled()
