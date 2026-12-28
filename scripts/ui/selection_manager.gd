class_name SelectionManager extends Control

## Screen-space unit selection and movement orders (full-rect Control on a
## CanvasLayer above the 3D view).
##
## - Left click: select the nearest own unit within a pixel radius
##   (camera.unproject_position); click on empty ground deselects.
## - Left drag: box select via rect.has_point(unproject) + is_position_behind
##   guard. The drag rect is drawn in _draw().
## - Right click: raycast -> context command via TribeCommands: tree = gather,
##   own construction site = build, otherwise
##   move (scattered formation offsets so units do not stack).
##   Shift+right-click appends a waypoint. Key P toggles patrol.
## - While the BuildMenu is in placement mode, all mouse input is ignored here.

const DRAG_THRESHOLD_PX: float = 6.0
const RAY_LENGTH: float = 1000.0

## Approximate world size of the unit sprites (UnitRenderer quad: 16x24 px at
## 0.06 m/px). Picking tests the sprite's projected SCREEN RECT, so it stays
## reliable at every zoom level (a fixed pixel radius around one anchor point
## missed clicks on the head/feet when zoomed in).
const SPRITE_HEIGHT_M: float = 1.44
const SPRITE_ASPECT: float = 16.0 / 24.0
## Extra pixels around the sprite rect that still count as a hit.
const PICK_MARGIN_PX: float = 4.0
## Minimum on-screen pick size (px) so tiny far-away sprites stay clickable.
const MIN_PICK_SIZE_PX: float = 14.0

const BUILDING_MASK: int = 2   # building click bodies
const TERRAIN_MASK: int = 1
## Animal click bodies (AnimalManager.COLLISION_LAYER; spelled out here because UI and unit
## scripts compile before the autoloads AnimalManager uses — tests/test_animals checks it).
const ANIMAL_MASK: int = 16

## True while the user is holding a (potential) box-select drag. The CameraRig
## suspends edge scrolling then: the camera panning mid-drag shifted the
## screen-space box off the units and produced empty/blinking selections.
static var drag_active: bool = false

## Empty-ground click deselects are suppressed this long after a box select:
## bounced/duplicated clicks right after a fast drag cleared fresh selections
## ("rings flash briefly, then everything is deselected").
const DESELECT_GRACE_S: float = 0.3

var player_tribe_id: int = 0
var selected: Array[Unit] = []
## Primary selected own building (mutually exclusive with unit selection) —
## the sidebar panels read this one. Right-click sets the rally point.
var selected_building: Building = null
## Full building selection ("multi-select light"): the type hotkeys (B/K/T/J)
## select every own building of a kind at once; a plain click keeps exactly one
## entry. selected_building is always selected_buildings[0] (or null/empty).
var selected_buildings: Array[Building] = []
## Building currently under the mouse (drives its production-bar visibility).
var _hovered_building: Building = null

## Attack-move armed (key F): the NEXT right-click issues an aggressive move
## (combatants engage enemies on the way). Esc or any right-click clears it.
## Static (like drag_active) so the sidebar's Esc guard can check it.
static var attack_arm_active: bool = false

## Airship-unload armed (crew tab "Absetzen an…"): the NEXT right-click on
## terrain sends the airship there and drops all passengers. Esc clears it.
static var unload_arm_active: bool = false
var _unload_airship: Airship = null

## Harvest rectangle armed (key B, phase 10e): the NEXT left drag becomes an
## area fell order for the selected braves instead of a box select. Unlike the
## other armed modes this one is DRAWN with the left button, so a left-click
## press must not disarm it — see the release branch in _unhandled_input.
static var harvest_arm_active: bool = false
## The same rectangle for "Tiere jagen" (key L, user request 2026-12-21).
static var hunt_arm_active: bool = false


## Is one of the two drawn area orders armed (fell / hunt)?
static func area_arm_active() -> bool:
	return harvest_arm_active or hunt_arm_active


const BOX_FILL: Color = Color(0.4, 0.8, 1.0, 0.15)
const BOX_LINE: Color = Color(0.4, 0.8, 1.0, 0.9)
const HARVEST_FILL: Color = Color(0.35, 0.9, 0.4, 0.15)
const HARVEST_LINE: Color = Color(0.35, 0.9, 0.4, 0.9)
const HUNT_FILL: Color = Color(1.0, 0.6, 0.25, 0.15)
const HUNT_LINE: Color = Color(1.0, 0.6, 0.25, 0.9)

## White confirmation rings for accepted fell orders (assigned by Main; stays
## null in headless tests, where every flash is a no-op).
var tree_mark: TreeMarkRenderer = null

var _unit_manager: UnitManager = null
var _tribe_commands: TribeCommands = null
var _build_menu: BuildMenu = null
var _spell_targeting: SpellTargeting = null
var _building_manager: BuildingManager = null
var _dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_current: Vector2 = Vector2.ZERO
## Farthest the cursor got from the press point during this drag. A fast
## out-and-back drag can RELEASE near the start again — without this it would
## degrade into a click on empty ground and wipe the selection.
var _drag_max_dist: float = 0.0
var _last_box_select_ms: int = -100000


func setup(p_unit_manager: UnitManager, p_tribe_commands: TribeCommands = null,
		p_build_menu: BuildMenu = null, p_spell_targeting: SpellTargeting = null,
		p_building_manager: BuildingManager = null) -> void:
	_unit_manager = p_unit_manager
	_tribe_commands = p_tribe_commands
	_build_menu = p_build_menu
	_spell_targeting = p_spell_targeting
	_building_manager = p_building_manager
	if _unit_manager != null \
			and not _unit_manager.unit_left_world.is_connected(_on_unit_left_world):
		_unit_manager.unit_left_world.connect(_on_unit_left_world)


## A selected unit vanished into a building (demolisher, trainee, hut reserve):
## drop it right away. Unit.enter_building_as_raider only cleared the unit's own
## flag, so the list here kept it — invisible (no ring, not in the world) yet
## still addressed by the next right-click. That was harmless while RAID units
## swallowed every order; since an order recalls a demolisher (2026-09-05) a
## stale entry would pull the whole storming party back out of the building.
func _on_unit_left_world(unit: Unit) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var idx: int = selected.find(unit)
	if idx >= 0:
		selected.remove_at(idx)
		unit.set_selected(false)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # only draws; input via _unhandled_input
	# A converted unit leaves the selection IMMEDIATELY (10d bugfix: the cursor
	# count kept counting it because _prune_selection only runs on command
	# paths). O(1) per conversion — no per-frame pruning.
	if is_inside_tree():
		var events: Node = get_node_or_null("/root/Events")
		if events != null:
			events.unit_converted.connect(_on_unit_converted)


## An enemy preacher took this unit: drop it from the selection right away.
func _on_unit_converted(unit: Node) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var u: Unit = unit as Unit
	if u == null or u.tribe_id == player_tribe_id:
		return
	var idx: int = selected.find(u)
	if idx >= 0:
		selected.remove_at(idx)
		queue_redraw()


func _process(_delta: float) -> void:
	# Safety net: if the release event was swallowed elsewhere (e.g. dropped
	# over the sidebar panel), FINALIZE the drag from the last known cursor
	# position instead of dropping it — a completed box must still select.
	if _dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dragging = false
		drag_active = false
		if area_arm_active():
			_fire_area(_drag_rect(_drag_current), _drag_max_dist,
				Input.is_key_pressed(KEY_SHIFT))
		elif _drag_max_dist >= DRAG_THRESHOLD_PX:
			_box_select(_drag_rect(_drag_current))
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Eliminated (10d): the player is out — no selection, no orders at all.
	var tribe: Tribe = GameState.get_tribe(player_tribe_id)
	if tribe != null and tribe.eliminated:
		if not selected.is_empty() or not selected_buildings.is_empty():
			_set_selection([] as Array[Unit])
			_clear_selected_building()
			queue_redraw()
		return
	if _build_menu != null and _build_menu.is_active():
		_dragging = false
		drag_active = false
		return
	if _spell_targeting != null and _spell_targeting.is_active():
		_dragging = false
		drag_active = false
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		# Clicks that START over the sidebar are ignored; a drag that started on
		# the map is still allowed to finish over the sidebar.
		if mb.pressed and Sidebar.is_mouse_over_ui():
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				# A left click always leaves every armed target mode (10d bugfix:
				# the red "Angriff" cursor used to stay up until the next
				# right-click or Esc). Placed before the double-click branch so
				# click-select, box-select and double-click are all covered.
				# EXCEPTION: the harvest rectangle is drawn WITH the left button
				# and stays armed until its own release (or Esc / right-click).
				if not area_arm_active():
					cancel_armed_modes()
				# Double click on an own unit / building: select every unit of
				# that kind / building of that type currently on screen.
				if mb.double_click and not area_arm_active():
					_dragging = false
					drag_active = false
					_double_click_select(mb.position)
					queue_redraw()
					return
				_dragging = true
				drag_active = true
				_drag_start = mb.position
				_drag_current = mb.position
				_drag_max_dist = 0.0
			elif _dragging:
				_dragging = false
				drag_active = false
				_drag_max_dist = maxf(_drag_max_dist, _drag_start.distance_to(mb.position))
				if area_arm_active():
					# The armed release NEVER selects: the braves that just got the
					# order must stay selected (a box select would replace them
					# with whatever happens to stand in the grove).
					_fire_area(_drag_rect(mb.position), _drag_max_dist, mb.shift_pressed)
				# Once a real box was drawn (max extent counts, not just the
				# release point), it stays a box — a fast out-and-back drag must
				# never degrade into a deselecting ground click.
				elif _drag_max_dist < DRAG_THRESHOLD_PX:
					_click_select(mb.position)
				else:
					_box_select(_drag_rect(mb.position))
			queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if unload_arm_active:
				_fire_unload(mb.position)
				return
			if area_arm_active():
				# Rectangle aborted — no order at all (unlike the attack-move arm,
				# where the right-click IS the trigger).
				cancel_armed_modes()
				return
			_prune_selected_buildings()
			if not selected_buildings.is_empty():
				# Right-click sets the rally/delivery point for ALL buildings
				# (incl. the watchtower) — it never ejects the crew; that is done
				# per slot in the sidebar panel.
				_set_rally(mb.position)
			else:
				var aggressive: bool = attack_arm_active
				cancel_armed_modes()
				_command_move(mb.position, mb.shift_pressed, aggressive)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		_update_hover(mm.position)
		if attack_arm_active or area_arm_active():
			queue_redraw()   # the armed cursor marker follows the mouse
		if _dragging:
			_drag_current = mm.position
			_drag_max_dist = maxf(_drag_max_dist, _drag_start.distance_to(mm.position))
			queue_redraw()
	elif event.is_action_pressed("toggle_patrol"):
		_prune_selection()
		for unit in selected:
			unit.patrol = not unit.patrol
	elif event.is_action_pressed("attack_move_arm"):
		# Key F arms the attack-move; the next right-click fires it.
		_prune_selection()
		if not selected.is_empty():
			cancel_armed_modes()   # armed modes are mutually exclusive
			attack_arm_active = true
			queue_redraw()
	elif event.is_action_pressed("demolish_building"):
		_demolish_selected_buildings()
	elif event.is_action_pressed("golem_sit_toggle"):
		toggle_golem_sit()
	# Shift+B / B: Godot compares modifiers ONLY with exact_match = true
	# (InputEventKey::action_match ignores them otherwise), so both branches must
	# ask exactly — the elif order alone cannot separate B from Shift+B.
	elif event.is_action_pressed("select_all_huts", false, true):
		_select_all_of_type(func(b: Building) -> bool: return b is Hut)
	elif event.is_action_pressed("harvest_area_arm", false, true):
		# Key B arms the harvest rectangle; the next left DRAG fires it.
		_prune_selection()
		if not selected_harvesters().is_empty():
			cancel_armed_modes()   # armed modes are mutually exclusive
			harvest_arm_active = true
			queue_redraw()
	elif event.is_action_pressed("hunt_area_arm"):
		# Key L arms the hunt rectangle the same way.
		_prune_selection()
		if not selected_wood_workers().is_empty():
			cancel_armed_modes()
			hunt_arm_active = true
			queue_redraw()
	elif event.is_action_pressed("select_all_warrior_camps"):
		_select_all_of_type(func(b: Building) -> bool: return b is WarriorCamp)
	elif event.is_action_pressed("select_all_temples"):
		_select_all_of_type(func(b: Building) -> bool: return b is Temple)
	elif event.is_action_pressed("select_all_firewarrior_camps"):
		_select_all_of_type(func(b: Building) -> bool: return b is FirewarriorCamp)
	elif event.is_action_pressed("ui_cancel") \
			and (attack_arm_active or unload_arm_active or area_arm_active()):
		cancel_armed_modes()
		get_viewport().set_input_as_handled()


## Leaves every armed target mode at once (attack-move, airship unload, harvest
## rectangle, spell targeting). Called on a left click, on Esc and when a
## right-click consumes the armed mode — a single place so no path can leave a
## stale cursor behind.
func cancel_armed_modes() -> void:
	attack_arm_active = false
	unload_arm_active = false
	harvest_arm_active = false
	hunt_arm_active = false
	_unload_airship = null
	if _spell_targeting != null and _spell_targeting.is_active():
		_spell_targeting.cancel()
	queue_redraw()


## Arms the airship unload mode (crew tab "Absetzen an…" button): the next
## right-click on terrain sends the ship there and drops all passengers.
func arm_unload(ship: Airship) -> void:
	if ship == null or not is_instance_valid(ship):
		return
	_unload_airship = ship
	unload_arm_active = true
	queue_redraw()


## Executes the armed unload: terrain point under the cursor -> order_unload.
func _fire_unload(screen_pos: Vector2) -> void:
	unload_arm_active = false
	queue_redraw()
	var ship: Airship = _unload_airship
	_unload_airship = null
	if ship == null or not is_instance_valid(ship) or ship.state == Unit.State.DEAD:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + dir * RAY_LENGTH)
	query.collision_mask = TERRAIN_MASK
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty() or _is_void(hit.position):
		return
	ship.order_unload(hit.position)
	ship.flash_ring()


## Executes the armed rectangle (fell or hunt): the four screen corners are put on the
## ground, and the resulting world quad plus its hull become the standing area
## order. Below the drag threshold it was a click, not a rectangle — then this
## only DISARMS, so a stray click can never turn into a giant standing order.
## `queue_up` (Shift held on release, 2026-11-26): the area order waits behind what
## each brave is doing (Unit.queue_order) instead of replacing it.
func _fire_area(screen_rect: Rect2, drag_dist: float, queue_up: bool = false) -> void:
	var hunt: bool = hunt_arm_active
	harvest_arm_active = false
	hunt_arm_active = false
	queue_redraw()
	if drag_dist < DRAG_THRESHOLD_PX or _tribe_commands == null:
		return
	_prune_selection()
	var braves: Array[Unit] = selected_wood_workers() if hunt else selected_harvesters()
	if braves.is_empty():
		return
	var drawn: Array = _drawn_area(screen_rect)
	if drawn.is_empty():
		return
	if hunt:
		_order_hunt_area(braves, drawn[0], drawn[1], queue_up)
	else:
		_order_fell_area(braves, drawn[0], drawn[1], queue_up)


## The ground under a screen rectangle as [hull: Rect2, corners: PackedVector2Array], or []
## when there is none (a near corner at the horizon, drawn over the void only).
func _drawn_area(screen_rect: Rect2) -> Array:
	# TL, TR, BR, BL — screen-to-ground is a projective map, so this cyclic order
	# survives any camera rotation; only uneven terrain can break convexity, and
	# TribeCommands.harvest_job_shape drops the quad in that case.
	var screen: Array[Vector2] = [
		screen_rect.position,
		Vector2(screen_rect.end.x, screen_rect.position.y),
		screen_rect.end,
		Vector2(screen_rect.position.x, screen_rect.end.y)]
	var corners: PackedVector2Array = PackedVector2Array()
	var hull: Rect2 = Rect2()
	# The two near (bottom) corners as hit; the far (top) ones end where the ground
	# seen from the camera ends (bugfix 2026-12-10, see _visible_far_corner).
	var camera: Camera3D = get_viewport().get_camera_3d()
	var near_l: Vector3 = _screen_to_ground(screen[3])
	var near_r: Vector3 = _screen_to_ground(screen[2])
	if near_l == Vector3.INF or near_r == Vector3.INF or camera == null:
		return []   # a near corner ray points at/above the horizon: no order at all
	var eye: Vector3 = camera.global_position
	var ground_pts: Array[Vector3] = [
		_visible_far_corner(screen[3], screen[0], near_l, eye),
		_visible_far_corner(screen[2], screen[1], near_r, eye),
		near_r, near_l]
	for i in range(4):
		var ground: Vector3 = ground_pts[i]
		var p: Vector2 = Vector2(ground.x, ground.z)
		corners.append(p)
		hull = Rect2(p, Vector2.ZERO) if i == 0 else hull.expand(p)
	# Corners out over the void stay where the player drew them (_screen_to_ground);
	# only the HULL is cut down to the part over the disc, so the size clamp and the
	# job see the ground actually covered, while the quad keeps the drawn edges.
	var area: Rect2 = hull
	var td: TerrainData = GameState.terrain_data
	if td != null:
		area = TribeCommands.crop_to_disc(hull,
			Vector2(td.disc_center(), td.disc_center()), td.disc_radius() + 1.0)
		if area.size.x <= 0.0 and area.size.y <= 0.0:
			return []   # drawn entirely over the void
	return [area, corners]


## "Tiere jagen": the braves hunt the area out (TribeCommands.order_hunt_area); a white ring
## blinks around every animal the player sees in it.
func _order_hunt_area(braves: Array[Unit], area: Rect2, corners: PackedVector2Array,
		queue_up: bool) -> void:
	var shape: Array = TribeCommands.harvest_job_shape(area, corners)
	if (shape[0] as Rect2).size.x <= 0.0:
		return
	if queue_up:
		var hunt_area: Callable = func(target: Unit) -> void:
			_tribe_commands.order_hunt_area([target] as Array[Unit], area, corners)
		for u in braves:
			var unit: Unit = u
			unit.queue_order(hunt_area.bind(unit))
	elif _tribe_commands.order_hunt_area(braves, area, corners) <= 0:
		return
	_flash_animals(AnimalHarm.in_area(shape[0], shape[1], player_tribe_id))


func _order_fell_area(braves: Array[Unit], area: Rect2, corners: PackedVector2Array,
		queue_up: bool) -> void:
	if queue_up:
		var shape_q: Array = TribeCommands.harvest_job_shape(area, corners)
		if (shape_q[0] as Rect2).size.x <= 0.0:
			return
		var chop_area: Callable = func(target: Unit) -> void:
			_tribe_commands.order_chop_area([target] as Array[Unit], area, corners)
		for u in braves:
			var unit: Unit = u
			unit.queue_order(chop_area.bind(unit))
	elif _tribe_commands.order_chop_area(braves, area, corners) <= 0:
		return
	# Confirmation blink on the SAME shape the braves were given (one truth) —
	# for trees AND for lying wood, which the order also collects now (10g). A tree
	# or pile counts when its RING reaches into the area (ring_touch, 2026-11-26).
	var tm: TreeManager = _tribe_commands.tree_manager
	if tree_mark != null:
		var shape: Array = TribeCommands.harvest_job_shape(area, corners)
		if tm != null:
			tree_mark.flash(tm.area_trees(shape[0], shape[1], true))
		var wpm: WoodPileManager = _pile_manager()
		if wpm != null:
			tree_mark.flash_piles(wpm.area_piles(shape[0], shape[1], true))


## Screen samples per rectangle side for the occlusion cut (_visible_far_corner).
const HARVEST_EDGE_SAMPLES: int = 24


## Far corner of the fell rectangle along one screen side, `near_px` (bottom) to
## `far_px` (top): walks up the side and stops at the last ground point before the
## first stretch of ground that lies hidden behind terrain, seen from `eye`.
##
## Bugfix 2026-12-10 (user report, Vier Rampen): a rectangle drawn on a plateau
## that reached past its edge put the top corners far down the ramp — the corner
## rays pass over the edge and only meet the ground down there. The quad then also
## covered the slope right below the edge, which nobody could see, and grew past
## HARVEST_AREA_MAX_SIDE, so the size clamp re-centred it onto that slope and
## dropped the drawn quad: the braves felled unseen slope trees and skipped the
## plateau trees inside the rectangle. A ray that points at/above the horizon also
## ends the side there instead of cancelling the whole order.
func _visible_far_corner(near_px: Vector2, far_px: Vector2, near_ground: Vector3,
		eye: Vector3) -> Vector3:
	var td: TerrainData = GameState.terrain_data
	var prev: Vector3 = near_ground
	for i in range(1, HARVEST_EDGE_SAMPLES + 1):
		var cur: Vector3 = _screen_to_ground(
			near_px.lerp(far_px, float(i) / float(HARVEST_EDGE_SAMPLES)))
		if cur == Vector3.INF:
			return prev
		# Over the void (plane fallback) nothing can hide anything: keep going.
		if td != null and td.has_ground(cur.x, cur.z) and td.has_ground(prev.x, prev.z) \
				and TribeCommands.ground_hidden_between(td, eye, prev, cur):
			return prev
		prev = cur
	return prev


## Ground point under a screen position. Terrain raycast first; a ray that leaves
## the terrain BODY (drag corner past the coast or over the map edge) falls back
## to the analytic sea-level plane hit, so a corner over the void still yields a
## usable rectangle edge. Vector3.INF only when the ray points at or above the
## horizon and cannot be resolved at all.
##
## Phase 10j: a hit in the void counts as a MISS so it takes the plane path.
## Deliberately NOT Vector3.INF — this feeds the CORNERS of the harvest rectangle,
## and one corner over space would cancel the whole chop order.
## The plane point is NOT pulled onto the rim any more (bug 2026-11-26): the radial
## clamp turned the drawn edge into a chord through the disc, and the trees between
## that chord and the rim — inside the rectangle on screen — neither blinked nor
## got felled. _drawn_area crops the hull to the disc instead.
func _screen_to_ground(screen_pos: Vector2) -> Vector3:
	var hit: Dictionary = _raycast(screen_pos, TERRAIN_MASK)
	if not hit.is_empty() and not _is_void(hit.position):
		return hit.position
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	if dir.y > -0.05:
		return Vector3.INF
	var p: Vector3 = from + dir * ((TerrainData.SEA_LEVEL - from.y) / dir.y)
	return Vector3(p.x, TerrainData.SEA_LEVEL, p.z)


## True when a world point lies over the VOID (phase 10j). `HeightMapShape3D` is
## unavoidably rectangular, so the terrain raycast still HITS out there — every
## click path has to reject it explicitly, otherwise the player can order and cast
## into nothing. TribeCommands guards the same thing server-side; this layer exists
## so no sound, ring or ghost pretends the click was valid.
func _is_void(point: Vector3) -> bool:
	var td: TerrainData = GameState.terrain_data
	return td != null and not td.has_ground(point.x, point.z)


## White confirmation ring around ordered trees (no-op without the renderer).
func _flash_trees(trees: Array) -> void:
	if tree_mark != null:
		tree_mark.flash(trees)


## Same receipt for ordered wood piles (10g).
func _flash_piles(piles: Array) -> void:
	if tree_mark != null:
		tree_mark.flash_piles(piles)


## ... and for animals an order was accepted on (user request 2026-12-21).
func _flash_animals(animals: Array[Animal]) -> void:
	if tree_mark != null:
		tree_mark.flash_animals(animals)


## The pile registry lives on the UnitManager (the SelectionManager is only
## handed the managers it owns).
func _pile_manager() -> WoodPileManager:
	return _unit_manager.wood_pile_manager if _unit_manager != null else null


func _draw() -> void:
	# Armed airship unload: gold drop marker + label at the cursor.
	if unload_arm_active:
		var mouse: Vector2 = get_global_mouse_position()
		var gold: Color = Color(1.0, 0.85, 0.3, 0.9)
		draw_arc(mouse + Vector2(14, -14), 8.0, 0.0, TAU, 20, gold, 2.0)
		draw_line(mouse + Vector2(14, -22), mouse + Vector2(14, -10), gold, 2.0)
		draw_string(get_theme_default_font(), mouse + Vector2(26, -10),
			"Absetzen", HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_default_font_size(), gold)
	# Armed attack-move: red crosshair marker + label at the cursor.
	if attack_arm_active:
		var mouse: Vector2 = get_global_mouse_position()
		var red: Color = Color(0.95, 0.25, 0.15, 0.9)
		draw_arc(mouse + Vector2(14, -14), 8.0, 0.0, TAU, 20, red, 2.0)
		draw_line(mouse + Vector2(14, -22), mouse + Vector2(14, -6), red, 2.0)
		draw_line(mouse + Vector2(6, -14), mouse + Vector2(22, -14), red, 2.0)
		draw_string(get_theme_default_font(), mouse + Vector2(26, -10),
			"Angriff", HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_default_font_size(), red)
	# Armed harvest rectangle: green crosshair marker + label at the cursor.
	if harvest_arm_active:
		var mouse: Vector2 = get_global_mouse_position()
		var green: Color = Color(0.35, 0.9, 0.4, 0.9)
		draw_arc(mouse + Vector2(14, -14), 8.0, 0.0, TAU, 20, green, 2.0)
		draw_line(mouse + Vector2(14, -22), mouse + Vector2(14, -6), green, 2.0)
		draw_line(mouse + Vector2(6, -14), mouse + Vector2(22, -14), green, 2.0)
		draw_string(get_theme_default_font(), mouse + Vector2(26, -10),
			"Holz fällen", HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_default_font_size(), green)
	# Armed hunt rectangle: the same in orange.
	if hunt_arm_active:
		var mouse: Vector2 = get_global_mouse_position()
		draw_arc(mouse + Vector2(14, -14), 8.0, 0.0, TAU, 20, HUNT_LINE, 2.0)
		draw_line(mouse + Vector2(14, -22), mouse + Vector2(14, -6), HUNT_LINE, 2.0)
		draw_line(mouse + Vector2(6, -14), mouse + Vector2(22, -14), HUNT_LINE, 2.0)
		draw_string(get_theme_default_font(), mouse + Vector2(26, -10),
			"Tiere jagen", HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_default_font_size(), HUNT_LINE)
	if not _dragging:
		return
	if _drag_start.distance_to(_drag_current) < DRAG_THRESHOLD_PX:
		return
	var rect: Rect2 = _drag_rect(_drag_current)
	draw_rect(rect, HARVEST_FILL if harvest_arm_active else HUNT_FILL if hunt_arm_active
		else BOX_FILL, true)
	draw_rect(rect, HARVEST_LINE if harvest_arm_active else HUNT_LINE if hunt_arm_active
		else BOX_LINE, false, 1.5)


func _drag_rect(end_pos: Vector2) -> Rect2:
	return Rect2(_drag_start, end_pos - _drag_start).abs()


# --- Selection --------------------------------------------------------------------

func _click_select(screen_pos: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _unit_manager == null:
		return
	# A building under the cursor takes priority: select it (own only).
	var hit: Dictionary = _raycast(screen_pos, BUILDING_MASK)
	if not hit.is_empty():
		var node: Node = hit.get("collider") as Node
		if node != null and node.has_meta("building"):
			var b: Building = node.get_meta("building") as Building
			if b != null and b.tribe_id == player_tribe_id:
				_select_building(b)
				return
	var best: Unit = _pick_unit_at(screen_pos, camera, player_tribe_id)
	if best != null:
		_set_selection([best])
		return
	# Ground click deselects — but not right after a box select: bounced or
	# duplicated clicks in that window wiped fresh selections.
	if Time.get_ticks_msec() - _last_box_select_ms > int(DESELECT_GRACE_S * 1000.0):
		_set_selection([])


func _box_select(rect: Rect2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _unit_manager == null:
		return
	var picked: Array[Unit] = []
	for unit in _unit_manager.get_units_of_tribe(player_tribe_id):
		if unit.state == Unit.State.DEAD or unit.garrison_housed:
			continue   # tower crew belong to the tower, not the box-select
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y > 0.0 and rect.intersects(sprite):
			# Crew in the box selects its catapult (deduplicated below).
			var target: Unit = _crew_to_engine(unit)
			if not (target in picked):
				picked.append(target)
	# An empty box is almost always a slipped drag (or the camera moved) —
	# keep the current selection; deselecting stays on click-on-ground.
	if picked.is_empty():
		return
	_set_selection(picked)
	_last_box_select_ms = Time.get_ticks_msec()


## On-screen pick size (width x height, metres) of the sprite body. The lying
## poses are rolled 90 degrees by the UnitRenderer, so their LONG axis runs
## horizontally and length and width swap. Static and camera-free so it can be
## asserted headless.
static func sprite_pick_size(anim: StringName) -> Vector2:
	if PlaceholderSprites.anim_lies_flat(anim):
		return Vector2(SPRITE_HEIGHT_M, SPRITE_HEIGHT_M * SPRITE_ASPECT)
	return Vector2(SPRITE_HEIGHT_M * SPRITE_ASPECT, SPRITE_HEIGHT_M)


## Screen rect the unit's clickable body covers (feet->head projected,
## width from the unit's pick size, clamped to a minimum clickable size).
## Zero-height rect when the unit is behind the camera.
## The head offset runs along the CAMERA up axis, not world up: the sprite is a
## camera-facing billboard drawn screen-aligned at full height (UnitRenderer),
## so a world-vertical offset would foreshorten under the tilted camera and
## shrink the pick rect down to the feet — the whole body must be clickable.
## Vehicles override Unit.pick_size_m() with their hull dimensions so the
## whole 3D model is clickable (user feedback: the high-hovering airship was
## fiddly to hit with the sprite-sized rect).
func _unit_screen_rect(unit: Unit, camera: Camera3D) -> Rect2:
	# Hulls that rotate (airship deck) supply world points so the rect frames
	# the actual oriented platform — clicks on the deck corners register.
	var points: PackedVector3Array = unit.pick_world_points()
	if not points.is_empty():
		return _screen_rect_from_points(points, camera)
	var size_m: Vector2 = unit.pick_size_m()
	var drop: float = 0.0
	if size_m.y <= 0.0:
		# Only the sprite fallback knows about the roll — vehicles supply their
		# hull dimensions above and never reach this branch.
		# Drawn larger (shaman, Unit.sprite_scale): the whole body stays clickable.
		var scale: float = unit.sprite_scale()
		size_m = sprite_pick_size(unit.anim_base_name) * scale
		if PlaceholderSprites.anim_lies_flat(unit.anim_base_name):
			drop = UnitRenderer.LIE_DROP_M * scale
	# A rolled sprite hangs LIE_DROP_M below the ground point (UnitRenderer), so
	# anchoring at the feet would leave the rect exactly that far too high.
	var feet: Vector3 = unit.global_position - camera.global_transform.basis.y * drop
	var head: Vector3 = feet + camera.global_transform.basis.y * size_m.y
	if camera.is_position_behind(feet) or camera.is_position_behind(head):
		return Rect2()
	var p_feet: Vector2 = camera.unproject_position(feet)
	var p_head: Vector2 = camera.unproject_position(head)
	var height_px: float = absf(p_feet.y - p_head.y)
	var px_per_m: float = height_px / size_m.y
	var height: float = maxf(height_px, MIN_PICK_SIZE_PX)
	var half_w: float = maxf(px_per_m * size_m.x, MIN_PICK_SIZE_PX) * 0.5
	var cx: float = (p_feet.x + p_head.x) * 0.5
	var top: float = minf(p_feet.y, p_head.y)
	return Rect2(cx - half_w, top, half_w * 2.0, height)


## Screen-space bounding rect of a set of world points (the corners of a hull).
## Clamped to a minimum size so a tiny on-screen footprint stays clickable.
## Points behind the camera are CLIPPED, not fatal: the hull is cut at a plane just
## in front of the camera (every front/behind pair contributes its crossing point,
## which covers every hull edge through the plane), so a giant golem whose head is
## behind the camera stays pickable by the part of her that is on screen. Empty
## rect only when the whole hull is behind.
func _screen_rect_from_points(points: PackedVector3Array, camera: Camera3D) -> Rect2:
	var visible: PackedVector3Array = clip_hull_to_front(points,
		camera.global_transform.origin, -camera.global_transform.basis.z,
		camera.near * 1.5 + 0.01)
	if visible.is_empty():
		return Rect2()
	var projected: PackedVector2Array = PackedVector2Array()
	for p in visible:
		projected.append(camera.unproject_position(p))
	var on_screen: Rect2 = screen_part_of_hull(projected,
		Rect2(Vector2.ZERO, camera.get_viewport().get_visible_rect().size))
	if on_screen.size == Vector2.ZERO and on_screen.position == Vector2.ZERO:
		return Rect2()
	var min_p: Vector2 = on_screen.position
	var max_p: Vector2 = on_screen.end
	var size: Vector2 = max_p - min_p
	var center: Vector2 = (min_p + max_p) * 0.5
	size.x = maxf(size.x, MIN_PICK_SIZE_PX)
	size.y = maxf(size.y, MIN_PICK_SIZE_PX)
	return Rect2(center - size * 0.5, size)


## Bounding rect of the part of a projected convex hull that lies on screen
## (`view`, grown by a small margin so a body at the very edge stays pickable).
## The BOUNDING BOX of the whole projection is not good enough: a hull cut close to
## the camera projects to points far out on every side, and its box covered the
## whole screen while nothing of the body was visible. Empty Rect2() when the hull
## misses the screen. Static and camera-free (tests).
static func screen_part_of_hull(projected: PackedVector2Array, view: Rect2) -> Rect2:
	var v: Rect2 = view.grow(PICK_MARGIN_PX * 2.0)
	var hull: PackedVector2Array = Geometry2D.convex_hull(projected)
	if hull.size() < 4:   # convex_hull repeats the first point: < 3 corners
		var box: Rect2 = Rect2(projected[0], Vector2.ZERO)
		for p in projected:
			box = box.expand(p)
		return box.intersection(v) if box.grow(0.5).intersects(v) else Rect2()
	var view_poly: PackedVector2Array = PackedVector2Array([v.position,
		Vector2(v.end.x, v.position.y), v.end, Vector2(v.position.x, v.end.y)])
	var out: Rect2 = Rect2()
	var first: bool = true
	for poly in Geometry2D.intersect_polygons(hull, view_poly):
		for p in poly:
			if first:
				out = Rect2(p, Vector2.ZERO)
				first = false
			else:
				out = out.expand(p)
	return out


## The hull points at least `clip` metres in front of the camera (depth along
## `forward` from `origin`), plus, for every front/behind pair, the point where the
## segment between them crosses that plane. Empty when the whole hull is behind.
## Static and camera-free so it can be asserted headless.
static func clip_hull_to_front(points: PackedVector3Array, origin: Vector3,
		forward: Vector3, clip: float) -> PackedVector3Array:
	var front: PackedVector3Array = PackedVector3Array()
	var behind: PackedVector3Array = PackedVector3Array()
	var behind_depth: PackedFloat32Array = PackedFloat32Array()
	var front_depth: PackedFloat32Array = PackedFloat32Array()
	for p in points:
		var depth: float = (p - origin).dot(forward)
		if depth >= clip:
			front.append(p)
			front_depth.append(depth)
		else:
			behind.append(p)
			behind_depth.append(depth)
	if front.is_empty():
		return front
	var visible: PackedVector3Array = front.duplicate()
	for i in range(front.size()):
		for j in range(behind.size()):
			var t: float = (front_depth[i] - clip) / (front_depth[i] - behind_depth[j])
			visible.append(front[i].lerp(behind[j], t))
	return visible


## Nearest unit of `tribe_id` (or any ENEMY when negative) whose sprite rect
## contains the point; ties resolved by distance to the rect centre.
## Siege crew is not individually selectable (7f): picking an OWN crew member
## yields its CATAPULT instead (enemy picks keep the crew — attacking it is
## the only way to fight the vehicle).
func _pick_unit_at(screen_pos: Vector2, camera: Camera3D, tribe_id: int) -> Unit:
	if _unit_manager == null:
		return null
	var best: Unit = null
	var best_dist: float = INF
	var focal: float = _pick_focal_px(camera)
	var t: Transform3D = camera.global_transform
	# The cursor as a view direction: x/y offset per metre of depth (pinhole camera).
	var axis: Vector2 = Vector2.ZERO
	if focal > 0.0:
		axis = (screen_pos - camera.unproject_position(t.origin - t.basis.z * 10.0)) / focal
	for unit in _unit_manager.units:
		if unit.state == Unit.State.DEAD or unit.garrison_housed:
			continue   # garrisoned tower crew are not individually pickable
		if tribe_id >= 0:
			if unit.tribe_id != tribe_id:
				continue
		elif unit.tribe_id == player_tribe_id:
			continue
		if _sprite_surely_missed(unit, t, axis, camera.near, focal):
			continue
		if tribe_id < 0 and not unit.is_targetable():
			continue   # enemy pick: siege engines cannot be attacked directly
		if tribe_id < 0 and _fog_hides(unit):
			continue   # fog of war: an enemy out of sight cannot be picked
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y <= 0.0:
			continue
		if not sprite.grow(PICK_MARGIN_PX).has_point(screen_pos):
			continue
		var dist: float = sprite.get_center().distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			best = unit
	if best != null and tribe_id >= 0:
		best = _crew_to_engine(best)
	return best


## Off switch for the pick prefilter below (benchmark_cursor_badge compares both ways).
var pick_prefilter: bool = true


## Focal length of `camera` in pixels (screen offset of a point 1 m off the view axis
## at 1 m depth), measured through unproject_position so the viewport's aspect mode is
## whatever the camera uses. 0.0 disables the prefilter: orthographic camera or switch off.
func _pick_focal_px(camera: Camera3D) -> float:
	if not pick_prefilter or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		return 0.0
	var t: Transform3D = camera.global_transform
	var at: Vector3 = t.origin - t.basis.z * 10.0
	return absf(camera.unproject_position(at + t.basis.y).y
		- camera.unproject_position(at).y) * 10.0


## Cheap EXACT reject before the full sprite rect (_unit_screen_rect): true when the
## sprite unit cannot be under `screen_pos`. The cursor badge asks this for every enemy
## ten times a second (2026-12-12: 2.7 ms per call with 3000 enemies before,
## tests/benchmark_cursor_badge.gd). A sprite is a camera-facing billboard: its pick rect
## lies in the plane through its ground point perpendicular to the view axis, so every
## rect point is at most (1.2 x body height + lie drop) x focal / depth pixels from the
## projected ground point, plus the minimum rect size and the margin. Units with a hull
## (vehicles, golems: pick_size_m / pick_world_points) always take the full path.
## The projection is done by hand (pinhole: screen offset = focal x lateral / depth):
## `cam` is the camera transform, `axis` the cursor's lateral offset per metre of depth
## (screen x right, y down), so no engine call per unit.
func _sprite_surely_missed(unit: Unit, cam: Transform3D, axis: Vector2, near: float,
		focal: float) -> bool:
	if focal <= 0.0 or unit is CrewedVehicle or unit is Golem:
		return false
	# position, not global_position: units hang under the UnitManager, a plain Node, so
	# both are the same and position skips the transform lookup.
	var v: Vector3 = unit.position - cam.origin
	var depth: float = -v.dot(cam.basis.z)
	if depth <= near:
		return false   # behind or at the camera: the full path decides
	var dx: float = v.dot(cam.basis.x) - axis.x * depth
	var dy: float = -v.dot(cam.basis.y) - axis.y * depth
	# Compare in metres at the unit's depth (the pixel bound divided by focal / depth).
	var reach: float = (1.2 * SPRITE_HEIGHT_M + UnitRenderer.LIE_DROP_M) * unit.sprite_scale() \
		+ (MIN_PICK_SIZE_PX + PICK_MARGIN_PX) * depth / focal
	return dx * dx + dy * dy > reach * reach


## Own crew members map to their catapult (selection-wise the crew IS the
## vehicle); everything else passes through.
static func _crew_to_engine(unit: Unit) -> Unit:
	if unit.siege_engine != null and is_instance_valid(unit.siege_engine) \
			and unit.siege_engine.state != Unit.State.DEAD:
		return unit.siege_engine
	return unit


## Double click on an own unit: select all own units of the same kind whose
## sprite is currently on screen (phase 7b). On an own building: all buildings
## of that type on screen (_double_click_select_buildings).
func _double_click_select(screen_pos: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _unit_manager == null:
		return
	# A building under the cursor takes priority, exactly as in _click_select.
	var hit: Dictionary = _raycast(screen_pos, BUILDING_MASK)
	if not hit.is_empty():
		var node: Node = hit.get("collider") as Node
		if node != null and node.has_meta("building"):
			var b: Building = node.get_meta("building") as Building
			if b != null and b.tribe_id == player_tribe_id:
				_double_click_select_buildings(b, camera)
				return
	var clicked: Unit = _pick_unit_at(screen_pos, camera, player_tribe_id)
	if clicked == null:
		return
	var candidates: Array[Unit] = filter_units_of_kind(
		_unit_manager.get_units_of_tribe(player_tribe_id), clicked.unit_kind())
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var picked: Array[Unit] = []
	for unit in candidates:
		if unit.siege_engine != null or unit.garrison_housed:
			continue   # crew belongs to its catapult / tower, not the kind selection
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y > 0.0 and viewport_rect.intersects(sprite):
			picked.append(unit)
	if not picked.is_empty():
		_set_selection(picked)
		_last_box_select_ms = Time.get_ticks_msec()


## Pure kind filter for the double-click selection (headless-testable; the
## on-screen check happens in _double_click_select).
static func filter_units_of_kind(units: Array[Unit], kind: StringName) -> Array[Unit]:
	var result: Array[Unit] = []
	for unit in units:
		if is_instance_valid(unit) and unit.state != Unit.State.DEAD \
				and unit.unit_kind() == kind:
			result.append(unit)
	return result


## Double click on an own building (user spec 2026-12-11): select every own
## building of the same type whose click box is in the camera's view. The
## clicked one stays the primary building (sidebar panel); a right-click then
## sets the rally point of all of them at once (_set_rally).
func _double_click_select_buildings(clicked: Building, camera: Camera3D) -> void:
	if _building_manager == null:
		_select_building(clicked)
		return
	var picked: Array[Building] = [clicked]
	for b in filter_buildings_of_type(
			_building_manager.get_buildings_of_tribe(player_tribe_id), clicked):
		if b != clicked and _screen_rect_from_points(
				b.pick_world_points(), camera).size.y > 0.0:
			picked.append(b)
	_select_buildings(picked)
	_last_box_select_ms = Time.get_ticks_msec()


## Pure type filter for the building double click (headless-testable; the
## on-screen check happens in _double_click_select_buildings). Same type = same
## script, so a hut matches huts of EVERY upgrade stage, while workshop, fire-ram
## workshop and wharf stay apart. Construction sites and finished buildings are
## kept apart as well: a double click on a finished hut leaves the sites alone
## (like the type hotkeys), one on a site picks the sites of that type.
static func filter_buildings_of_type(buildings: Array[Building],
		clicked: Building) -> Array[Building]:
	var result: Array[Building] = []
	if not is_instance_valid(clicked):
		return result
	for b in buildings:
		if is_instance_valid(b) and b.health > 0 and b.tribe_id == clicked.tribe_id \
				and b.get_script() == clicked.get_script() \
				and b.under_construction == clicked.under_construction:
			result.append(b)
	return result


## Public selection setter (used by the sidebar's "select idle braves" button).
func select_units(units: Array[Unit]) -> void:
	_set_selection(units)


func _set_selection(units: Array[Unit]) -> void:
	_clear_selected_building()
	# Guard every method call with is_instance_valid: a selected unit may have
	# been freed meanwhile (e.g. a brave that graduated from a training building
	# via queue_free), and calling a method on a freed instance crashes.
	for unit in selected:
		if is_instance_valid(unit):
			unit.set_selected(false)
	var kept: Array[Unit] = []
	for unit in units:
		if is_instance_valid(unit) and unit.state != Unit.State.DEAD and not unit.held_by_mission:
			kept.append(unit)
			unit.set_selected(true)
	selected = kept
	if _selection_has_audible_unit() and is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			# One sound per selection action; the shaman in the group overrides,
			# then the golem (its own voice, user request 2026-11-16).
			audio.play_ui(voice_key("select", _selection_has_shaman(),
				_selection_has_golem() and audio.has_ui(&"select_golem")))


## Selects an own building (clears any unit/building selection first).
func _select_building(building: Building) -> void:
	_select_buildings([building])


## Selects several own buildings at once (type hotkeys). The first entry
## becomes the primary building the sidebar panels show; every building gets
## its selection ring, the select sound plays once.
func _select_buildings(list: Array[Building]) -> void:
	_set_selection([])
	selected_buildings = list
	selected_building = list[0] if not list.is_empty() else null
	for b in selected_buildings:
		if is_instance_valid(b):
			b.set_selected(true)
	if not list.is_empty() and is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_ui(&"select_building")


## Selects every own, finished building that `matches` accepts (map-wide type
## hotkey). No hit -> the current selection stays untouched (a fumbled hotkey
## must not deselect).
func _select_all_of_type(matches: Callable) -> void:
	if _building_manager == null:
		return
	var picked: Array[Building] = []
	for b in _building_manager.get_buildings_of_tribe(player_tribe_id):
		if is_instance_valid(b) and b.health > 0 and not b.under_construction \
				and matches.call(b):
			picked.append(b)
	if picked.is_empty():
		return
	_select_buildings(picked)


func _clear_selected_building() -> void:
	for b in selected_buildings:
		if is_instance_valid(b):
			b.set_selected(false)
	selected_buildings = []
	selected_building = null


## Drops freed, destroyed or no-longer-own buildings from the selection; the
## primary building moves up (the sidebar polls selected_building every frame).
func _prune_selected_buildings() -> void:
	var kept: Array[Building] = []
	for b in selected_buildings:
		if is_instance_valid(b) and b.health > 0 and b.tribe_id == player_tribe_id:
			kept.append(b)
	selected_buildings = kept
	selected_building = kept[0] if not kept.is_empty() else null


## Key Entf: scraps every selected own building (phase 10d). A site without a
## build stage is gone instantly and drops its full wood; anything else becomes a
## worker job at 75 % refund. The order is final — there is no undo.
func _demolish_selected_buildings() -> void:
	if _tribe_commands == null:
		return
	var tribe: Tribe = GameState.get_tribe(player_tribe_id)
	if tribe == null:
		return
	_prune_selected_buildings()
	for b in selected_buildings.duplicate():
		if is_instance_valid(b):
			_tribe_commands.demolish_building(tribe, b)
	_prune_selected_buildings()


## Sets the rally point of ALL selected buildings to the clicked spot. A building
## under the cursor blinks as feedback (e.g. a training camp's rally dropped onto
## a hut/tower so graduates walk in) — and then the rally point is that building's
## CENTRE (user spec 2026-12-06), see rally_point_for().
##
## Why not the terrain hit: the terrain ray passes straight through the 2.5 m
## click box, so a click on the top or far half of a building lands on the ground
## BEHIND it, outside its footprint. The building blinked, but
## rally_training_building() found no camp there and the hut's braves stopped in
## front of the barracks / ritual chamber instead of queueing for it.
func _set_rally(screen_pos: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin: Vector3 = camera.project_ray_origin(screen_pos)
	var hit: Dictionary = _raycast(screen_pos, TERRAIN_MASK)
	var terrain_point: Vector3 = Vector3.INF
	if not hit.is_empty() and not _is_void(hit.position):
		terrain_point = hit.position
	var target: Building = null
	var bhit: Dictionary = _raycast(screen_pos, BUILDING_MASK)
	if not bhit.is_empty():
		var node: Node = bhit.get("collider") as Node
		if node != null and node.has_meta("building"):
			var b_hit: Building = node.get_meta("building") as Building
			# A hill in front of the building takes the click: the ground was hit first.
			if b_hit != null and is_instance_valid(b_hit) and (terrain_point == Vector3.INF \
					or origin.distance_to(bhit.position) \
						<= origin.distance_to(terrain_point) + RALLY_OCCLUSION_EPS):
				target = b_hit
	for b in selected_buildings:
		if is_instance_valid(b):
			var p: Vector3 = rally_point_for(b, terrain_point, target)
			if p != Vector3.INF:
				b.rally_point = p
	if target != null and not (target in selected_buildings):
		target.flash_ring()


## Slack (metres) when comparing the building and terrain ray hits: the click box
## stands on flattened ground, so a low hit on its front face may tie the terrain.
const RALLY_OCCLUSION_EPS: float = 0.05


## Rally point a right-click gives `building`: the centre of the clicked building
## `target` — its cell lies inside the footprint, so rally_training_building()
## resolves a barracks / temple / training hall / fire temple / ritual chamber
## exactly (user spec 2026-12-06) — else the terrain hit. A building never rallies
## onto itself (its own footprint is solid; the terrain hit stays). Vector3.INF =
## nothing usable was clicked (void, sky).
static func rally_point_for(building: Building, terrain_point: Vector3,
		target: Building) -> Vector3:
	if target != null and is_instance_valid(target) and target != building:
		return target.center_world()
	return terrain_point


## True while at least one selected unit can man a watchtower (combat / shaman).
func _selection_has_garrison_capable() -> bool:
	for u in selected:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u.can_garrison():
			return true
	return false


func _selection_has_brave() -> bool:
	for u in selected:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u is Brave:
			return true
	return false


## Every living own Brave in the current selection. Used by the build menu so a
## freshly placed building immediately gets the selected workers (phase 10d).
func selected_braves() -> Array[Unit]:
	var braves: Array[Unit] = []
	for u in selected:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u is Brave \
				and u.tribe_id == player_tribe_id:
			braves.append(u)
	return braves


## Those of them who may actually do wood work — the harvest rectangle (key B)
## asks THIS one. A technician builds but never chops, so a pure technician
## selection must not arm a harvest cursor whose every order would be refused.
func selected_wood_workers() -> Array[Unit]:
	var workers: Array[Unit] = []
	for u in selected_braves():
		if u.can_gather_wood():
			workers.append(u)
	return workers


## Who takes the B-area order: the wood workers, and the Genesis golems, which fell
## trees to grow (2026-11-17).
func selected_harvesters() -> Array[Unit]:
	var out: Array[Unit] = selected_wood_workers()
	for u in selected:
		if is_instance_valid(u) and u is GenesisGolem and u.state != Unit.State.DEAD:
			out.append(u)
	return out


## Tracks the building under the cursor so it can show its production bar on
## hover (in addition to when selected).
func _update_hover(screen_pos: Vector2) -> void:
	var building: Building = null
	if not Sidebar.is_mouse_over_ui():
		var hit: Dictionary = _raycast(screen_pos, BUILDING_MASK)
		if not hit.is_empty():
			var node: Node = hit.get("collider") as Node
			if node != null and node.has_meta("building"):
				building = node.get_meta("building") as Building
				if building != null and not _fog_shows(building):
					building = null   # fog of war: never seen, nothing to hover
	if building == _hovered_building:
		return
	if _hovered_building != null and is_instance_valid(_hovered_building):
		_hovered_building.set_hovered(false)
	_hovered_building = building
	if building != null:
		building.set_hovered(true)


func _raycast(screen_pos: Vector2, mask: int) -> Dictionary:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + dir * RAY_LENGTH)
	query.collision_mask = mask
	return space.intersect_ray(query)


## Drops freed, dead or no-longer-own units (e.g. converted away by an enemy
## preacher) from the selection. Uses an explicit loop with an is_instance_valid
## guard before any typed use — passing a freed instance to a typed lambda
## parameter would itself raise a script error.
func _prune_selection() -> void:
	var kept: Array[Unit] = []
	for u in selected:
		if is_instance_valid(u) and u.state != Unit.State.DEAD \
				and u.tribe_id == player_tribe_id:
			kept.append(u)
	selected = kept


# --- Context commands (right-click) ---------------------------------------------------

func _command_move(screen_pos: Vector2, queue_up: bool, aggressive: bool = false) -> void:
	_prune_selection()
	if selected.is_empty():
		return
	# Only sitting golems selected: they take no orders but "stand up" (key V).
	if _selection_all_sit_locked():
		_play_blocked_sound()
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	# Right-click on a crewable siege engine (own, or unmanned of any tribe):
	# assign the selected units as its crew (7f). Shift queues it after the route.
	if _tribe_commands != null and _try_crew_assignment(screen_pos, camera, queue_up):
		return
	# Right-click on an enemy unit = attack order (units have no physics body, so
	# this is a screen-space pick like _click_select, not a raycast).
	var enemy: Unit = _enemy_under_cursor(screen_pos, camera)
	# A crew member pick on its own vehicle means the vehicle to those who may shoot
	# at it (user report 2026-12-21: right-click on a catapult, the Dampfpanzer shot
	# the crew next to it); TribeCommands still sends everyone else at the crew.
	var crew_hull: Unit = _crew_hull_for_selection(enemy)
	if crew_hull != null:
		enemy = crew_hull
	if enemy != null and _tribe_commands != null:
		_tribe_commands.order_attack(selected, enemy)
		enemy.flash_target_ring()   # red blink marks the attack target
		_play_golem_attack_sound()
		return
	# Enemy VEHICLE under the cursor: the generic enemy pick skips
	# non-targetable vehicles, so run a dedicated pass — catapults aim at the
	# hull (airships too), fire rams at ground vehicles, the flak and ranged units
	# take the crew (TribeCommands; ground vehicles since 2026-12-11).
	var ship: Unit = _enemy_vehicle_under_cursor(screen_pos, camera)
	if ship != null and _tribe_commands != null:
		_tribe_commands.order_attack(selected, ship)
		_play_golem_attack_sound()
		# RED target ring, like any other attack target. This used to call
		# flash_ring(), which is the GOLD crew-order feedback — an attack on an
		# enemy zeppelin looked exactly like "I am manning a neutral vehicle"
		# (user report).
		ship.flash_target_ring()
		return
	# An animal under the cursor (plans/10p stage 3): braves hunt it, the other fighters
	# kill it; whoever cannot take that order (golems, vehicles) walks to it. A plain
	# armed attack-move stays a march order.
	if not aggressive and _tribe_commands != null and _command_animal(screen_pos, queue_up):
		return
	var from: Vector3 = camera.project_ray_origin(screen_pos)
	var dir: Vector3 = camera.project_ray_normal(screen_pos)
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + dir * RAY_LENGTH)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return
	# Void: no order, and deliberately no move/blocked cue either — clicking into
	# space must feel like clicking nothing, not like a refused order.
	if _is_void(hit.position):
		return

	# 10h: a brave that HOLDS wood (right-clicked a pile) waits for a destination —
	# this click is the drop order. MUST come before the pile/tree/building branches:
	# further back, a click on a pile would only pick up MORE wood and the drop
	# command would be practically unreachable. An armed attack-move is exempt.
	if not aggressive and _tribe_commands != null 			and _tribe_commands.any_holds_wood_for_drop(selected):
		var drop: Vector3 = hit.position
		var into: Building = null
		var node_hit: Node = hit.get("collider") as Node
		if node_hit != null and node_hit.has_meta("building"):
			var b: Building = node_hit.get_meta("building") as Building
			if b != null and b.tribe_id == player_tribe_id and b.health > 0:
				into = b
				drop = b.delivery_point()   # the building absorbs it like a delivery
		if _tribe_commands.order_drop_wood(selected, drop, into) > 0:
			return

	# Right-click on an ENEMY building with siege engines selected: bombard it
	# (7f); everyone else escorts with an attack-move onto the plot.
	if _tribe_commands != null and _dispatch_enemy_building(hit):
		return

	# An armed attack-move is always a march order — context commands
	# (chop/build/train) would be surprising with the attack cursor up.
	# Shift+right-click QUEUES the context command after the waypoint route.
	if not aggressive and _tribe_commands != null and _dispatch_context_command(hit, queue_up):
		return

	var target: Vector3 = hit.position
	if _tribe_commands != null:
		var sent: int = _tribe_commands.order_move(selected, target, queue_up, aggressive)
		# Blocked feedback: nobody could be sent (a click on open water with only
		# foot units selected), or the target is unreachable for at least one
		# unit (own island vs. target island) — the negative cue instead of the
		# normal move-ack.
		if sent == 0 or _tribe_commands.any_unreachable(selected, target):
			_play_blocked_sound()
		else:
			_play_move_sound()
		return
	for i in range(selected.size()):
		selected[i].order_move(target + TribeCommands.formation_offset(i), queue_up, aggressive)
	_play_move_sound()


## The badge beside the mouse cursor (GameCursor.Badge, user spec 2026-12-12): what a
## right-click at `screen_pos` would order the selected UNITS to do, in the same order
## of checks as _command_move. NONE without a selected unit, over the sidebar, while
## dragging, placing a building, targeting a spell or with an armed mode (those
## draw their own marker); WALK where the click is a plain move.
func cursor_badge(screen_pos: Vector2) -> int:
	_prune_selection()
	if selected.is_empty() or _dragging or attack_arm_active or area_arm_active() \
			or unload_arm_active:
		return GameCursor.Badge.NONE
	if (_build_menu != null and _build_menu.is_active()) \
			or (_spell_targeting != null and _spell_targeting.is_active()):
		return GameCursor.Badge.NONE
	if Sidebar.is_mouse_over_ui() or _selection_all_sit_locked():
		return GameCursor.Badge.NONE
	var tribe: Tribe = GameState.get_tribe(player_tribe_id)
	if tribe != null and tribe.eliminated:
		return GameCursor.Badge.NONE
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _unit_manager == null:
		return GameCursor.Badge.NONE
	# (A vehicle to man is no special case: boarding is a walk there.)
	if _enemy_under_cursor(screen_pos, camera) != null:
		return GameCursor.Badge.SWORD
	if _enemy_vehicle_under_cursor(screen_pos, camera) != null:
		return GameCursor.Badge.SWORD
	if _animal_under_cursor(screen_pos) != null:
		for u in selected:
			if u.can_hunt_animals():
				return GameCursor.Badge.SWORD
	var hit: Dictionary = _raycast(screen_pos, 0xFFFFFFFF)
	if hit.is_empty() or _is_void(hit.position):
		return GameCursor.Badge.NONE
	if _tribe_commands != null and _tribe_commands.any_holds_wood_for_drop(selected):
		return GameCursor.Badge.WALK   # the click drops the wood there
	var braves: Array[Unit] = selected_braves()
	var node: Node = hit.get("collider") as Node
	if node == null:
		return GameCursor.Badge.WALK
	if node.has_meta("wood_pile"):
		var pile: WoodPile = node.get_meta("wood_pile") as WoodPile
		return GameCursor.Badge.AXE if pile != null and not pile.is_empty() and not braves.is_empty() \
			else GameCursor.Badge.WALK
	if node.has_meta("tree_resource"):
		var tree: TreeResource = node.get_meta("tree_resource") as TreeResource
		if tree == null or tree.felled_flag:
			return GameCursor.Badge.WALK
		if _burns_thorns(tree):
			return GameCursor.Badge.SWORD
		for u in selected:
			if _works_tree(u, tree):
				return GameCursor.Badge.AXE
		return GameCursor.Badge.WALK
	if node.has_meta("building"):
		var building: Building = node.get_meta("building") as Building
		if building == null or building.health <= 0:
			return GameCursor.Badge.WALK
		if building.tribe_id != player_tribe_id:
			if not _fog_shows(building):
				return GameCursor.Badge.WALK   # fog of war: unseen
			return GameCursor.Badge.SWORD if building.is_attackable() else GameCursor.Badge.WALK
		if building.has_raiders():
			for u in selected:
				if u is CrewedVehicle:
					return GameCursor.Badge.SWORD   # the engines bombard the raiders out
		return GameCursor.building_badge(building, braves, _selection_has_garrison_capable())
	return GameCursor.Badge.WALK


## An airship with the shaman ABOARD counts too (user spec 2026-11-26): selecting
## the ship and ordering it about answers in her voice, whoever else rides along.
## Only who is on deck (siege_boarded) — not a shaman still walking up to board.
func _selection_has_shaman() -> bool:
	for unit in selected:
		if not is_instance_valid(unit):
			continue
		if unit.unit_kind() == &"shaman" or airship_carries_shaman(unit):
			return true
	return false


static func airship_carries_shaman(unit: Unit) -> bool:
	if not (unit is Airship):
		return false
	for member in (unit as Airship).crew:
		if is_instance_valid(member) and member.unit_kind() == &"shaman" \
				and member.siege_boarded and member.siege_engine == unit:
			return true
	return false


## Every selected unit is a golem that sits (or is sitting down / getting up).
func _selection_all_sit_locked() -> bool:
	for unit in selected:
		if not (is_instance_valid(unit) and unit is Golem and (unit as Golem).sit_refuses_orders()):
			return false
	return not selected.is_empty()


## Key V and the sidebar button (user spec 2026-11-17): sits the selected golems
## down, or calls them up when one of them sits. Nobody answering = blocked cue.
func toggle_golem_sit() -> void:
	_prune_selection()
	var golems: Array[Unit] = []
	for unit in selected:
		if is_instance_valid(unit) and unit is Golem and unit.tribe_id == player_tribe_id:
			golems.append(unit)
	if golems.is_empty():
		return
	var answered: int = 0
	if _tribe_commands != null:
		answered = _tribe_commands.toggle_golem_sit(golems)
	if answered == 0:
		_play_blocked_sound()
	else:
		_play_move_sound()


## Sidebar switch "stationary" (user spec 2026-11-18): flips it for the selected own golems — all
## take the opposite of the first one's setting.
func toggle_golem_stationary() -> void:
	_prune_selection()
	var golems: Array[Unit] = []
	for unit in selected:
		if is_instance_valid(unit) and unit is Golem and unit.tribe_id == player_tribe_id:
			golems.append(unit)
	if golems.is_empty() or _tribe_commands == null:
		return
	_tribe_commands.set_golem_stationary(golems, not (golems[0] as Golem).sit_stationary)


## Sidebar switch "Verankern" (user spec 2026-12-12): flips it for the selected own crossbow
## flaks — all take the opposite of the first one's setting.
func toggle_flak_anchor() -> void:
	_prune_selection()
	var flaks: Array[Unit] = []
	for unit in selected:
		if is_instance_valid(unit) and unit is CrossbowFlak and unit.tribe_id == player_tribe_id:
			flaks.append(unit)
	if flaks.is_empty() or _tribe_commands == null:
		return
	# All anchored → let them all go; otherwise (none or some) anchor them all.
	var on: bool = false
	for f in flaks:
		if not (f as CrossbowFlak).anchor_held:
			on = true
			break
	if _tribe_commands.set_flak_anchored(flaks, on) == 0 and on:
		_play_blocked_sound()


func _selection_has_golem() -> bool:
	for unit in selected:
		if is_instance_valid(unit) and unit is Golem:
			return true
	return false


## Which UI sound answers a selection or an order: "<action>_shaman" when the
## shaman is in the group, "<action>_golem" when a golem is (and that sound
## exists — `golem` is passed in already checked), else "<action>_unit".
static func voice_key(action: String, shaman: bool, golem: bool) -> StringName:
	if shaman:
		return StringName(action + "_shaman")
	return StringName(action + ("_golem" if golem else "_unit"))


## Attack-order acknowledgement of the golem (target chosen: enemy unit, airship
## or building). Other units have no attack sound; without a golem in the
## selection, and as long as the file is missing, nothing plays — except that a
## missing attack_golem falls back on the golem's move sound.
func _play_golem_attack_sound() -> void:
	if not is_inside_tree() or not _selection_has_golem():
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio == null:
		return
	if audio.has_ui(&"attack_golem"):
		audio.play_ui(&"attack_golem")
	elif audio.has_ui(&"move_golem"):
		audio.play_ui(&"move_golem")


## Whether anything in the selection can answer the call (user request
## 2026-09-07). A NEUTRAL vehicle stays silent: nobody aboard is able to serve
## it, it flies the grey flag and takes no orders — a machine, not a voice. One
## living crew member (or any unit selected alongside it) brings the cry back.
func _selection_has_audible_unit() -> bool:
	for unit in selected:
		if not is_instance_valid(unit):
			continue
		if unit is CrewedVehicle and (unit as CrewedVehicle).is_neutral():
			continue
		return true
	return false


## Move-order acknowledgement: one sound per issued command; a shaman in the
## group gets her own voice.
func _play_move_sound() -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_ui(voice_key("move", _selection_has_shaman(),
			_selection_has_golem() and audio.has_ui(&"move_golem")))


## Negative move-ack: at least one selected unit cannot reach the ordered
## target (blocked / different island). Uses the same UI-sound channel as the
## normal move ack; the asset can be added later (silent until then).
func _play_blocked_sound() -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_ui(&"move_blocked")


## Enemy (non-player) unit under the cursor, or null. Same sprite-rect pick as
## the selection (units have no collision bodies).
## Fog of war (2026-12-20): is the enemy `unit` out of the player's sight?
static func _fog_hides(unit: Unit) -> bool:
	var fog: FogOfWar = FogOfWar.active
	return fog != null and fog.hides_unit(unit)


## Fog of war: may the player see (and order against) `building`?
static func _fog_shows(building: Building) -> bool:
	var fog: FogOfWar = FogOfWar.active
	return fog == null or fog.player_shows_building(building)


func _enemy_under_cursor(screen_pos: Vector2, camera: Camera3D) -> Unit:
	return _pick_unit_at(screen_pos, camera, -1)


## Nearest enemy DEVICE (crewed vehicle: catapult, fire ram, airship) whose
## hull rect is under the cursor, or null. Spell targeting reuses this — the
## generic enemy pick skips vehicles (is_targetable()==false). Airship extends
## CrewedVehicle, so it is covered too.
func enemy_device_at(screen_pos: Vector2, camera: Camera3D = null) -> Unit:
	if _unit_manager == null:
		return null
	if camera == null:
		camera = get_viewport().get_camera_3d()
	if camera == null:
		return null
	var best: Unit = null
	var best_dist: float = INF
	for unit in _unit_manager.vehicles:   # every CrewedVehicle is in this short list
		if not (unit is CrewedVehicle) or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or unit.tribe_id == player_tribe_id \
				or _fog_hides(unit):
			continue
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y <= 0.0 or not sprite.grow(PICK_MARGIN_PX).has_point(screen_pos):
			continue
		var dist: float = sprite.get_center().distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			best = unit
	return best


## Enemy golem under the cursor (its whole body counts, as for selecting it), or null — lightning
## locks onto it and blinks its ring (SpellTargeting.GOLEM_SPELLS, 2026-11-23).
func enemy_golem_at(screen_pos: Vector2, camera: Camera3D = null) -> Unit:
	if _unit_manager == null:
		return null
	if camera == null:
		camera = get_viewport().get_camera_3d()
	if camera == null:
		return null
	var best: Unit = null
	var best_dist: float = INF
	for unit in _unit_manager.vehicles:
		if not (unit is Golem) or not is_instance_valid(unit) or unit.state == Unit.State.DEAD \
				or unit.tribe_id == player_tribe_id or _fog_hides(unit):
			continue
		var rect: Rect2 = _unit_screen_rect(unit, camera)
		if rect.size.y <= 0.0 or not rect.grow(PICK_MARGIN_PX).has_point(screen_pos):
			continue
		var dist: float = rect.get_center().distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			best = unit
	return best


## The ground vehicle `picked` serves on (boarded crew), when a selected unit may target
## that vehicle itself (Unit._may_target_vehicle: catapult, fire ram, Dampfpanzer) — else
## null and the crew member stays the target. Airships keep their own rules (golems,
## catapults: TribeCommands.order_attack).
func _crew_hull_for_selection(picked: Unit) -> Unit:
	if picked == null or not picked.siege_boarded:
		return null
	var v = picked.siege_engine
	if not (v is CrewedVehicle) or v is Airship or not is_instance_valid(v) \
			or v.state == Unit.State.DEAD or not (v as CrewedVehicle).auto_attackable():
		return null
	for u in selected:
		if u != null and is_instance_valid(u) and u.tribe_id != v.tribe_id \
				and u._may_target_vehicle(v):
			return v
	return null


## Enemy airship under the cursor (dedicated pass — the generic enemy pick
## skips non-targetable vehicles), or null. A NEUTRAL ship (nobody serving
## aboard) is no attack target: it is skipped here so the click falls through to
## the plain move (or, before this, to the crew/takeover order).
## The living animal the player sees under the cursor (its click body on
## ANIMAL_MASK), or null.
func _animal_under_cursor(screen_pos: Vector2) -> Animal:
	var hit: Dictionary = _raycast(screen_pos, ANIMAL_MASK)
	var node: Node = hit.get("collider") as Node
	if node == null or not node.has_meta("animal"):
		return null
	var a: Animal = node.get_meta("animal") as Animal
	if a == null or not a.is_alive() or a.is_corpse() \
			or not AnimalHarm.visible_to(player_tribe_id, a.position):
		return null
	return a


## Right-click on an animal: true when at least one selected unit took the order.
func _command_animal(screen_pos: Vector2, queue_up: bool) -> bool:
	var a: Animal = _animal_under_cursor(screen_pos)
	if a == null:
		return false
	var hunters: Array[Unit] = []
	var rest: Array[Unit] = []
	for u in selected:
		if u.can_hunt_animals():
			hunters.append(u)
		else:
			rest.append(u)
	if queue_up:
		if hunters.is_empty():
			return false
		var hunt: Callable = func(target: Unit) -> void:
			_tribe_commands.order_attack_animal([target] as Array[Unit], a)
		for u in hunters:
			var unit: Unit = u
			unit.queue_order(hunt.bind(unit))
	elif _tribe_commands.order_attack_animal(hunters, a) == 0:
		return false   # nobody could: a plain move onto the spot
	_flash_animals([a] as Array[Animal])   # white ring: the order was accepted
	if not rest.is_empty():
		_tribe_commands.order_move(rest, a.position, queue_up)
	_play_golem_attack_sound()
	return true


func _enemy_vehicle_under_cursor(screen_pos: Vector2, camera: Camera3D) -> Unit:
	var best: Unit = null
	var best_dist: float = INF
	for unit in _unit_manager.vehicles:   # every CrewedVehicle is in this short list
		if not (unit is CrewedVehicle) or not is_instance_valid(unit) \
				or unit.state == Unit.State.DEAD or unit.tribe_id == player_tribe_id \
				or not (unit as CrewedVehicle).auto_attackable() or _fog_hides(unit):
			continue
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y <= 0.0 or not sprite.grow(PICK_MARGIN_PX).has_point(screen_pos):
			continue
		var dist: float = sprite.get_center().distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			best = unit
	return best


## Crew assignment (7f): a crewable vehicle under the cursor that the player
## may man — his own, or an UNMANNED one of any tribe (battlefield takeover).
## Returns true when the order was issued. WHO may crew is the VEHICLE's call
## (accepts_crew_unit): ground vehicles refuse the shaman, the airship takes
## everyone — so the vehicle is picked first, then the selection is filtered.
func _try_crew_assignment(screen_pos: Vector2, camera: Camera3D, queue_up: bool = false) -> bool:
	var engine: Unit = null
	var best_dist: float = INF
	for unit in _unit_manager.units:
		if unit.state == Unit.State.DEAD or not (unit is CrewedVehicle):
			continue
		# A foreign vehicle may only be taken when the vehicle says so
		# (CrewedVehicle.capturable_by — the same truth add_crew, free_slots_for and
		# the auto-recrew use): a ground vehicle genuinely abandoned or neutral for
		# VEHICLE_NEUTRAL_TAKEOVER_TIME, an airship with nobody aboard. Anything
		# else is not a crew order, so the click falls through to the attack pick.
		if not (unit as CrewedVehicle).capturable_by(player_tribe_id):
			continue   # a manned or claimed enemy vehicle cannot be taken
		var sprite: Rect2 = _unit_screen_rect(unit, camera)
		if sprite.size.y <= 0.0 or not sprite.grow(PICK_MARGIN_PX).has_point(screen_pos):
			continue
		var dist: float = sprite.get_center().distance_to(screen_pos)
		if dist < best_dist:
			best_dist = dist
			engine = unit
	if engine == null:
		return false
	var crewable: Array[Unit] = []
	for u in selected:
		if (engine as CrewedVehicle).accepts_crew_unit(u):
			crewable.append(u)
	if crewable.is_empty():
		return false
	if queue_up:
		# Shift+right-click: board once the orders before it are done (route,
		# wood work, other queued orders). Weak: the engine may be gone by then.
		var eng_ref: WeakRef = weakref(engine)
		var board: Callable = func(target: Unit) -> void:
			var eng = eng_ref.get_ref()
			if eng != null:
				target.order_crew(eng)
		for u in crewable:
			var unit: Unit = u
			unit.queue_order(board.bind(unit))
	else:
		_tribe_commands.order_crew(crewable, engine)
	if engine is CrewedVehicle:
		(engine as CrewedVehicle).flash_ring()
	return true


## Enemy building under the cursor: the whole selection assaults it (phase 7g)
## — melee units storm the entrance, firewarriors bombard, siege engines lob
## shots, braves storm on this explicit order. Returns false when it is not an
## enemy building (the click stays a plain move / attack-move).
func _dispatch_enemy_building(hit: Dictionary) -> bool:
	var node: Node = hit.get("collider") as Node
	if node == null or not node.has_meta("building"):
		return false
	var building: Building = node.get_meta("building") as Building
	if building == null or building.health <= 0:
		return false
	if not _fog_shows(building):
		return false   # fog of war: an unseen enemy building is just ground — move there
	if building.tribe_id == player_tribe_id:
		return _dispatch_own_raided_building(building)
	if not building.is_attackable():
		# The reincarnation circle: nothing may target it (10g). Falls through to a
		# plain move order. Until 10g a selected CATAPULT still auto-bombarded it
		# from here — the vehicle paths ignored this flag — which pinned engines on
		# an invulnerable target; they honour it now.
		return false
	_tribe_commands.order_attack_building(selected, building)
	building.flash_ring(Building.ATTACK_FLASH_COLOR)
	_play_golem_attack_sound()
	return true


## Right-click on an OWN building that enemy raiders are demolishing, with at
## least one siege engine selected: the engines bombard the raiders out of it
## (anti-raider shot, phase 7f — the own building pays a stage per hit), every
## other selected unit lines up at the perimeter to meet the ejected raiders.
## Returns false otherwise so the click falls through to the usual own-building
## context commands (staff/garrison/repair).
func _dispatch_own_raided_building(building: Building) -> bool:
	if not building.has_raiders():
		return false
	var engines: Array[Unit] = []
	var rest: Array[Unit] = []
	for u in selected:
		if u is CrewedVehicle and not u is CrossbowFlak and not u is SteamTankCrossbow:
			engines.append(u)   # (the flak's bolts stop at own walls: it lines up instead)
		else:
			rest.append(u)
	if engines.is_empty():
		return false
	_tribe_commands.order_attack_building(engines, building)
	building.flash_ring(Building.ATTACK_FLASH_COLOR)
	if not rest.is_empty():
		_tribe_commands.order_move(rest, building.edge_spawn_position())
	return true


## Tree -> gather, own construction site -> build, own reincarnation site ->
## forester/workshop/watchtower -> staff/garrison. `queue_up` (Shift)
## QUEUES the command after the current waypoint route instead of running it now
## (the unit walks its waypoints, then enters). Returns false when the click
## should be a plain move order.
func _dispatch_context_command(hit: Dictionary, queue_up: bool = false) -> bool:
	var collider: Object = hit.get("collider")
	var node: Node = collider as Node
	if node == null:
		return false
	if node.has_meta("wood_pile"):
		var pile: WoodPile = node.get_meta("wood_pile") as WoodPile
		if pile == null or pile.is_empty():
			return false
		if queue_up:
			# Weak: the pile may be gone before its turn comes (a freed lambda
			# capture logs an engine error).
			var pile_ref: WeakRef = weakref(pile)
			var pickup: Callable = func(u: Unit) -> void:
				var p = pile_ref.get_ref()
				if p != null and not p.is_empty():
					_tribe_commands.order_pickup([u] as Array[Unit], p)
			if not _queue_route_action(pickup, _is_brave, hit.position):
				return false   # nobody can pick it up: a plain Shift waypoint
			if _selection_has_brave():
				_flash_piles([pile])   # queued: acknowledge the target right away
		elif _tribe_commands.order_pickup(selected, pile) > 0:
			_flash_piles([pile])
		return true
	if node.has_meta("tree_resource"):
		var tree: TreeResource = node.get_meta("tree_resource") as TreeResource
		if tree == null or tree.felled_flag:
			return false
		if queue_up:
			var tree_ref: WeakRef = weakref(tree)   # may be felled and freed before its turn
			var chop: Callable = func(u: Unit) -> void:
				var t = tree_ref.get_ref()
				if t != null and not t.felled_flag:
					_tribe_commands.order_chop([u] as Array[Unit], t)
			if _burns_thorns(tree):
				for u in selected:   # the rams alone: nobody else walks into the flames
					if is_instance_valid(u) and u is FireRam and u.state != Unit.State.DEAD:
						u.queue_order(chop.bind(u))
				_flash_trees([tree])
				return true
			if not _queue_route_action(chop, _works_tree.bind(tree), hit.position):
				return false   # nobody can fell it: a plain Shift waypoint
			if _selection_has_brave():
				_flash_trees([tree])   # queued: acknowledge the target right away
		elif _tribe_commands.order_chop(selected, tree) > 0:
			_flash_trees([tree])
		return true
	if node.has_meta("building"):
		var building: Building = node.get_meta("building") as Building
		if building == null or building.tribe_id != player_tribe_id:
			return false
		# A watchtower with no crew-capable unit selected falls through to a plain
		# move onto the plot (an all-brave selection cannot garrison).
		if building is Watchtower and building.is_usable() and not building.under_construction \
				and not _selection_has_garrison_capable() \
				and not (_wants_repair_while_usable(building) and _selection_has_brave()):
			return false
		# A usable hut with no brave selected falls through to a plain move
		# (only braves can man it).
		if building is Hut and building.is_usable() and not building.under_construction \
				and not _selection_has_brave():
			return false
		# A wood depot only takes the haul command from braves and only with
		# stock to move; otherwise plain move onto the plot.
		if building is WoodDepot and building.is_usable() and not building.under_construction \
				and (not _selection_has_brave() or (building as WoodDepot).stored_wood() <= 0):
			return false
		if not _building_is_actionable(building):
			return false
		if queue_up:
			var building_ref: WeakRef = weakref(building)   # may be gone before its turn
			var act: Callable = func(u: Unit) -> void:
				var b = building_ref.get_ref()
				if b != null and b.health > 0 and _building_is_actionable(b):
					_apply_building_command([u] as Array[Unit], b)
			var doer: Callable = _can_garrison if building is Watchtower \
				and building.is_usable() and not building.under_construction else _is_brave
			if _wants_repair_while_usable(building):
				doer = func(u: Unit) -> bool: return _can_garrison(u) or _is_brave(u)
			if not _queue_route_action(act, doer, hit.position):
				return false   # nobody can work it: a plain Shift waypoint
		else:
			_apply_building_command(selected, building)
		return true
	return false


## Whether _apply_building_command would issue an order for this own building.
func _building_is_actionable(building: Building) -> bool:
	if building.demolishing:
		return true   # right-click puts more hands on the teardown (10d)
	if building.upgrading:
		return true   # ... or on the upgrade (10f)
	if building.under_construction:
		return true
	if building.is_usable():
		return building is ReincarnationSite or building is Forester \
			or building is Workshop or building is Watchtower \
			or building is TrainingBuilding or building is Hut \
			or building is WoodDepot
	return building.health < building.max_health and building.health > 0


## A tower that stays manned although it is damaged (below Watchtower.eject_stage):
## braves repair it, the others may still move in.
func _wants_repair_while_usable(building: Building) -> bool:
	return building is Watchtower and building.is_usable() and building.destruction_stage() > 0


## Issues the context command for `units` on an own building (construction site
## -> build, forester/workshop -> staff, watchtower -> garrison, training
## building -> train, otherwise damaged -> repair).
func _apply_building_command(units: Array[Unit], building: Building) -> void:
	# The demolition branch must come FIRST: a site being torn down is still
	# under_construction and would otherwise be sent back to work (10d).
	if building.demolishing:
		_tribe_commands.order_demolish(units, building)
		return
	# The upgrade branch must come before the is_usable() block below: an upgrading
	# hut deliberately STAYS usable (10f), so the manning branch would grab it and
	# the player could never send extra hands to the upgrade.
	if building.upgrading:
		_tribe_commands.order_upgrade(units, building)
		building.flash_ring()
		return
	if building.under_construction:
		_tribe_commands.order_build(units, building)
		return
	if building.is_usable():
		if building is Forester:
			_tribe_commands.order_forester(units, building)
			building.flash_ring()
		elif building is Workshop:
			_tribe_commands.order_workshop(units, building)
			building.flash_ring()
		elif building is Watchtower:
			_tribe_commands.order_garrison(units, building as Watchtower)
			if _wants_repair_while_usable(building):
				_tribe_commands.order_repair(units.filter(_is_brave), building)
			building.flash_ring()
		elif building is Hut:
			_tribe_commands.order_man_hut(units, building as Hut)
			building.flash_ring()
		elif building is WoodDepot:
			_tribe_commands.order_depot_haul(units, building as WoodDepot)
			building.flash_ring()
		elif building is TrainingBuilding:
			_tribe_commands.order_train(building, units)
			building.flash_ring()
		return
	if building.health < building.max_health and building.health > 0:
		_tribe_commands.order_repair(units, building)


## Shift+right-click on a building/tree/pile: QUEUES `per_unit` for every selected
## unit (Unit.queue_order) — it runs once the unit has finished what it is doing
## (waypoint route, wood work, the orders queued before it), or at once when the
## unit is free. Until 2026-11-26 this was a single route-end follow-up per unit:
## a second Shift-click overwrote the first (only the LAST tree got felled), and
## a chopping brave dropped its work for the queued order.
##
## Bugfix 2026-12-10 (user report: a golem took 8 Shift waypoints, then no further
## one was shown — she still walked them): only units that can DO the job (`doer`)
## get it queued. Everyone else gets a plain Shift waypoint at `waypoint` instead.
## Before, a Shift-click that happened to hit a tree queued "fell this tree" for the
## golem too; from then on her order queue was non-empty, so every later Shift move
## also went into the (invisible) queue instead of onto the drawn waypoint route.
## Returns false when nobody in the selection can do it — the caller then treats
## the click as a plain move.
func _queue_route_action(per_unit: Callable, doer: Callable,
		waypoint: Vector3) -> bool:
	var doers: Array[Unit] = []
	var movers: Array[Unit] = []
	for u in selected.duplicate():
		var unit: Unit = u
		if not is_instance_valid(unit) or unit.state == Unit.State.DEAD:
			continue
		if doer.call(unit):
			doers.append(unit)
		else:
			movers.append(unit)
	if doers.is_empty():
		return false
	for unit in doers:
		unit.queue_order(per_unit.bind(unit))
	if not movers.is_empty() and _tribe_commands != null:
		_tribe_commands.order_move(movers, waypoint, true)
	return true


func _is_brave(u: Unit) -> bool:
	return u is Brave


## Who works a tree: braves chop it, the Genesis golem fells it (TribeCommands.order_chop).
func _can_fell(u: Unit) -> bool:
	return u is Brave or u is GenesisGolem


## A thorn bush with a fire ram selected: the rams burn it, nobody else gets the order.
func _burns_thorns(tree: TreeResource) -> bool:
	if not tree.is_thorn():
		return false
	for u in selected:
		if u is FireRam:
			return true
	return false


## Can `u` fell `tree`? Nobody fells magic thorns.
func _works_tree(u: Unit, tree: TreeResource) -> bool:
	return tree.is_fellable() and _can_fell(u)


func _can_garrison(u: Unit) -> bool:
	return u.can_garrison()
