extends TestBase

## Headless tests for the sidebar/minimap UI *logic* — only the pure static
## functions (no viewport, no texture contents, per the headless rule).

const WORLD: float = float(TerrainData.SIZE)   # 128 m
const MAP: float = 200.0


# --- Minimap coordinate mapping ---------------------------------------------

func test_world_to_map_centre_and_corners() -> void:
	var mid: Vector2 = Minimap.world_to_map(Vector2(WORLD * 0.5, WORLD * 0.5), MAP, WORLD)
	check_near(mid.x, MAP * 0.5, "world centre -> map centre x")
	check_near(mid.y, MAP * 0.5, "world centre -> map centre y")
	var origin: Vector2 = Minimap.world_to_map(Vector2.ZERO, MAP, WORLD)
	check_near(origin.x, 0.0, "world origin -> map 0 x")
	check_near(origin.y, 0.0, "world origin -> map 0 y")
	var far: Vector2 = Minimap.world_to_map(Vector2(WORLD, WORLD), MAP, WORLD)
	check_near(far.x, MAP, "world max -> map edge x")
	check_near(far.y, MAP, "world max -> map edge y")


func test_world_to_map_clamps_outside() -> void:
	var over: Vector2 = Minimap.world_to_map(Vector2(WORLD * 2.0, -50.0), MAP, WORLD)
	check_near(over.x, MAP, "beyond world clamps to map edge")
	check_near(over.y, 0.0, "negative world clamps to map 0")


func test_map_world_roundtrip() -> void:
	var world: Vector2 = Vector2(40.0, 90.0)
	var m: Vector2 = Minimap.world_to_map(world, MAP, WORLD)
	var back: Vector2 = Minimap.map_to_world(m, MAP, WORLD)
	check_near(back.x, world.x, "roundtrip world x")
	check_near(back.y, world.y, "roundtrip world z")


func test_mapping_zero_size_safe() -> void:
	check(Minimap.world_to_map(Vector2(10, 10), MAP, 0.0) == Vector2.ZERO,
		"world_size 0 -> zero (no div by zero)")
	check(Minimap.map_to_world(Vector2(10, 10), 0.0, WORLD) == Vector2.ZERO,
		"map_size 0 -> zero (no div by zero)")


# --- Minimap height colour ---------------------------------------------------

func test_height_color_water_is_dark() -> void:
	var water: Color = Minimap.height_to_color(TerrainData.SEA_LEVEL - 1.0)
	var sand: Color = Minimap.height_to_color(TerrainData.SEA_LEVEL + 0.5)
	check(water.v < sand.v, "water below sea level is darker than sand")
	check(water.b > water.r, "water is bluish")


func test_height_color_steps_match_terrain_thresholds() -> void:
	# Just above the sea line is sand; the grass/rock ramp climbs from there.
	var sand: Color = Minimap.height_to_color(TerrainData.SEA_LEVEL + 0.5)
	check(sand.is_equal_approx(Minimap.COLOR_SAND), "just above sea = sand colour")
	var high: Color = Minimap.height_to_color(Minimap.ROCK_BOTTOM + 6.0)
	check(high.is_equal_approx(Minimap.COLOR_ROCK), "very high = rock colour")
	var grass: Color = Minimap.height_to_color(Minimap.ROCK_BOTTOM - 0.01)
	check(grass.g > grass.r and grass.g > grass.b, "mid heights are greenish")


# --- Mana bar segmentation ---------------------------------------------------

func test_mana_segments_basic() -> void:
	check(Sidebar.mana_segments(0.0, 1000.0, 20) == 0, "0 mana -> 0 segments")
	check(Sidebar.mana_segments(500.0, 1000.0, 20) == 10, "half cap -> half segments")
	check(Sidebar.mana_segments(1000.0, 1000.0, 20) == 20, "full cap -> all segments")


func test_mana_segments_caps_and_guards() -> void:
	check(Sidebar.mana_segments(5000.0, 1000.0, 20) == 20, "over cap clamps to max")
	check(Sidebar.mana_segments(100.0, 0.0, 20) == 0, "cap 0 -> 0 (no div by zero)")
	check(Sidebar.mana_segments(100.0, 1000.0, 0) == 0, "segments 0 -> 0")


# --- Charge pips -------------------------------------------------------------

func test_pip_state_partial() -> void:
	var st: Dictionary = Sidebar.pip_state(2, 5, 0.5)
	check(st["filled"] == 2, "2 of 5 filled")
	check(st["empty"] == 3, "3 of 5 empty")
	check_near(st["progress"], 0.5, "partial progress passes through")


func test_pip_state_full_has_no_progress() -> void:
	var st: Dictionary = Sidebar.pip_state(5, 5, 0.7)
	check(st["filled"] == 5, "all filled")
	check(st["empty"] == 0, "none empty")
	check_near(st["progress"], 0.0, "full -> no charging progress")


func test_pip_state_zero_and_clamp() -> void:
	var zero: Dictionary = Sidebar.pip_state(0, 3, 0.0)
	check(zero["filled"] == 0 and zero["empty"] == 3, "0 charges -> all empty")
	var over: Dictionary = Sidebar.pip_state(9, 3, 0.9)
	check(over["filled"] == 3 and over["empty"] == 0, "charges above max clamp")
	check_near(over["progress"], 0.0, "clamped-full has no progress")


# --- Tribe bars --------------------------------------------------------------

func test_tribe_bar_fractions_proportional() -> void:
	var f: Array[float] = Sidebar.tribe_bar_fractions([50, 100, 25, 0])
	check_near(f[0], 0.5, "50/100 -> 0.5")
	check_near(f[1], 1.0, "top tribe -> full bar")
	check_near(f[2], 0.25, "25/100 -> 0.25")
	check_near(f[3], 0.0, "empty tribe -> 0")


func test_tribe_bar_fractions_all_zero_safe() -> void:
	var f: Array[float] = Sidebar.tribe_bar_fractions([0, 0, 0])
	check(f.size() == 3, "one fraction per tribe")
	for v in f:
		check_near(v, 0.0, "all-zero populations -> 0 (no div by zero)")


# --- Build registration ------------------------------------------------------

func test_build_entries_hut_active() -> void:
	var entries: Array[Dictionary] = Sidebar.default_build_entries()
	var hut: Dictionary = {}
	for e in entries:
		if e["id"] == &"hut":
			hut = e
	check(not hut.is_empty(), "hut entry exists")
	check(hut["enabled"], "hut is enabled")
	check(hut["scene"] == Sidebar.HUT_SCENE, "hut references the Hut scene")
	check(int(hut["wood_cost"]) == Hut.WOOD_COST, "hut cost matches Hut.WOOD_COST")


func test_build_entries_training_buildings_active() -> void:
	var entries: Array[Dictionary] = Sidebar.default_build_entries()
	var by_id: Dictionary = {}
	for e in entries:
		by_id[e["id"]] = e
	var expected: Dictionary = {
		&"warrior_camp": [Sidebar.WARRIOR_CAMP_SCENE, WarriorCamp.WOOD_COST],
		&"firewarrior_camp": [Sidebar.FIREWARRIOR_CAMP_SCENE, FirewarriorCamp.WOOD_COST],
		&"temple": [Sidebar.TEMPLE_SCENE, Temple.WOOD_COST],
	}
	for id: StringName in expected:
		var e: Dictionary = by_id.get(id, {})
		check(not e.is_empty(), "%s entry exists" % [id])
		check(e["enabled"], "%s is enabled" % [id])
		check(e["scene"] == expected[id][0], "%s references its scene" % [id])
		check(int(e["wood_cost"]) == int(expected[id][1]), "%s cost matches" % [id])


func test_spell_entries_count() -> void:
	var entries: Array[Dictionary] = Sidebar.default_spell_entries()
	check(entries.size() == 19,
		"nineteen spells registered (phase 6 + 7c + supertornado + hypnosis + three golems + tree growth + angel golem + Göttervision + Stampede)")
	# Entry order and max_charges must match the tribes' spell set — the UI
	# builds its pips from these values.
	var by_id: Dictionary = {}
	for e in entries:
		by_id[e["id"]] = e
	for spell in Spell.create_player_set():
		check(by_id.has(spell.id), "entry exists for %s" % spell.id)
		check(int(by_id[spell.id]["max_charges"]) == spell.max_charges,
			"%s entry pips match max_charges" % spell.id)
	# Hotkey order matches the targeting hotkey list (keys 1-9, 0).
	for i in range(entries.size()):
		check(SpellTargeting.HOTKEY_SPELLS[i] == entries[i]["id"],
			"hotkey slot %d wired to %s" % [i + 1, entries[i]["id"]])


## Regression: a selected unit may be freed while still referenced in the
## selection (e.g. a brave that graduated from a training building via
## queue_free). Selecting/pruning must not crash on the freed reference.
func test_selection_tolerates_freed_unit() -> void:
	var sm: SelectionManager = SelectionManager.new()
	var live: Unit = Unit.new()
	var gone: Unit = Unit.new()
	sm.selected = [live, gone] as Array[Unit]
	gone.free()
	sm._set_selection([] as Array[Unit])
	check(sm.selected.size() == 0, "_set_selection clears without crashing on a freed unit")

	var live2: Unit = Unit.new()
	var gone2: Unit = Unit.new()
	sm.selected = [live2, gone2] as Array[Unit]
	gone2.free()
	sm._prune_selection()
	check(sm.selected.size() == 1 and sm.selected[0] == live2, "_prune drops the freed unit")

	sm.free()
	live.free()
	live2.free()


## A unit that lies flat (only THROWN is selectable — corpses are not) gets a
## SIDEWAYS pick rectangle: the 1.44 m axis runs horizontally.
func test_pick_size_swaps_for_the_lying_poses() -> void:
	var upright: Vector2 = SelectionManager.sprite_pick_size(&"idle")
	check(upright.y > upright.x, "upright poses are taller than wide")
	for anim: StringName in PlaceholderSprites.FLAT_ANIMS:
		var flat: Vector2 = SelectionManager.sprite_pick_size(anim)
		check(flat.x > flat.y, "%s is wider than tall" % anim)
		check_near(flat.x, upright.y, "%s takes the full body length" % anim, 0.001)
		check_near(flat.y, upright.x, "%s is only as tall as the body is wide" % anim, 0.001)
	check_near(SelectionManager.sprite_pick_size(&"drown").y, upright.y,
		"drown keeps the upright rectangle", 0.001)


# --- Selection ring basis (oval must rotate with the platform) ----------------

## The airship's oval selection ring must keep its LONG axis along `facing` at
## any heading. Basis.scaled() (world-axis scaling) pinned the ellipse to the
## world axes so it never turned with the deck; ring_basis uses scaled_local.
func test_selection_ring_oval_follows_facing() -> void:
	var ext: Vector2 = Vector2(3.3, 6.0)
	# Diagonal facing: a world-axis-scaled ellipse (the bug) would misalign here.
	var facing: Vector3 = Vector3(1, 0, 1).normalized()
	var b: Basis = SelectionRingRenderer.ring_basis(facing, true, ext)
	var long_axis: Vector3 = b * Vector3(0, 0, 1)   # local +Z = oval long axis
	check(absf(long_axis.length() - 6.0) < 0.01, "long axis carries the long extent (~6 m)")
	check(long_axis.normalized().dot(facing) > 0.999, "the oval long axis follows facing")
	var short_axis: Vector3 = b * Vector3(1, 0, 0)  # local +X = oval short axis
	check(absf(short_axis.length() - 3.3) < 0.01, "short axis carries the short extent (~3.3 m)")
	check(absf(short_axis.normalized().dot(facing)) < 0.001, "short axis is perpendicular to facing")


## A circle (equal extents, not oriented) is unaffected by facing.
func test_selection_ring_circle_is_uniform() -> void:
	var b: Basis = SelectionRingRenderer.ring_basis(
		Vector3(1, 0, 1).normalized(), false, Vector2(4.5, 4.5))
	check(absf((b * Vector3(0, 0, 1)).length() - 4.5) < 0.01, "circle keeps its radius on Z")
	check(absf((b * Vector3(1, 0, 0)).length() - 4.5) < 0.01, "circle keeps its radius on X")


# --- Phase 10c: spell cell wiring (right-click toggle) ------------------------

## Regression guard for a bug the user hit: the toggle handler sits on the CELL,
## but a child Control with MOUSE_FILTER_STOP ends Godot's gui_input bubbling
## even for events it does not handle. Button and decorations therefore MUST NOT
## be STOP, or the right-click never reaches the handler and nothing happens.
## Widget construction only — no viewport, no texture contents.
func test_spell_cell_lets_the_right_click_through_to_the_cell() -> void:
	var sidebar: Sidebar = Sidebar.new()
	var entries: Array = Sidebar.default_spell_entries()
	check(not entries.is_empty(), "there are spell entries to build from")
	var cell: Control = sidebar._make_spell_cell(entries[0])
	check(cell != null, "the cell was built")
	check(cell.mouse_filter == Control.MOUSE_FILTER_STOP,
		"the cell itself receives gui_input")
	check(cell.gui_input.get_connections().size() == 1,
		"exactly one toggle handler on the cell")
	var blockers: Array[String] = []
	_collect_input_blockers(cell, cell, blockers)
	check(blockers.is_empty(),
		"no child swallows the right-click: %s" % ", ".join(blockers))
	cell.free()   # built detached, so the sidebar does not own it
	sidebar.free()


## Every Control BELOW the cell must be PASS or IGNORE — STOP would end the
## bubbling before the cell's handler runs.
func _collect_input_blockers(node: Node, cell: Control,
		out: Array[String]) -> void:
	for child in node.get_children():
		if child is Control and child != cell \
				and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			out.append(child.get_class())
		_collect_input_blockers(child, cell, out)


# --- Status overlays never cast shadows ---------------------------------------

## Project rule (user spec): a unit's STATE display is a UI glyph floating over
## its head — it must never reach the Sun's shadow map. The circling crit-damage
## stars were still on Godot's default SHADOW_CASTING_ON and did cast shadows in
## a mass battle (user report); every status renderer is checked here so the next
## one cannot slip through the same way.
func test_status_overlays_never_cast_shadows() -> void:
	var stars: StarsRenderer = StarsRenderer.new()
	stars._ready()
	check(stars.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the crit-damage stars cast no shadow")
	stars.free()

	var fx: StatusFxRenderer = StatusFxRenderer.new()
	fx._ready()
	var checked: int = 0
	for child in fx.get_children():
		if child is GeometryInstance3D:
			checked += 1
			check((child as GeometryInstance3D).cast_shadow
				== GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"%s casts no shadow" % child.name)
	check(checked >= 3, "panic, burning and injured overlays were all checked")
	fx.free()


# --- Selection state (phase 10d) ---------------------------------------------
# Pure state, no viewport: the SelectionManager is built outside the tree and
# only its state functions are exercised.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")


func _make_selection() -> SelectionManager:
	var sel: SelectionManager = SelectionManager.new()
	sel.player_tribe_id = 0
	sel._ready()
	return sel


## Bug (user report): arming the attack-move with F and then LEFT-clicking left
## the red "Angriff" cursor on screen until the next right-click or Esc.
func test_cancel_armed_modes_clears_attack() -> void:
	var sel: SelectionManager = _make_selection()
	SelectionManager.attack_arm_active = true
	SelectionManager.unload_arm_active = true
	sel.cancel_armed_modes()
	check(not SelectionManager.attack_arm_active, "the armed attack-move is cleared")
	check(not SelectionManager.unload_arm_active, "the armed airship unload is cleared")
	sel.free()


func test_left_click_cancels_armed_attack() -> void:
	var sel: SelectionManager = _make_selection()
	SelectionManager.attack_arm_active = true
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(400.0, 300.0)
	sel._unhandled_input(press)
	check(not SelectionManager.attack_arm_active,
		"a left-click press drops the armed attack-move right away")
	SelectionManager.drag_active = false   # do not leak the drag flag
	sel.free()


## Bug (user report): a unit converted away by an enemy preacher kept counting
## in the cursor's selection number. The bus signal drops it immediately.
func test_converted_unit_leaves_selection() -> void:
	var sel: SelectionManager = _make_selection()
	var mine: Unit = BRAVE_SCENE.instantiate() as Unit
	mine.tribe_id = 0
	var lost: Unit = BRAVE_SCENE.instantiate() as Unit
	lost.tribe_id = 0
	sel.selected = [mine, lost] as Array[Unit]

	lost.tribe_id = 1                 # the conversion switched its tribe
	sel._on_unit_converted(lost)
	check(sel.selected.size() == 1, "the converted unit left the selection")
	check(sel.selected[0] == mine, "the own unit stayed selected")
	# An own unit reported by mistake must not be dropped.
	sel._on_unit_converted(mine)
	check(sel.selected.size() == 1, "an own unit is never dropped")
	mine.free()
	lost.free()
	sel.free()


## User request 2026-09-07: an UNMANNED (neutral) vehicle must not answer the
## selection call — nobody aboard can serve it. The gate is the same predicate
## the grey flag and the attack ban use, CrewedVehicle.is_neutral().
func test_neutral_vehicle_stays_silent_on_selection() -> void:
	var sel: SelectionManager = _make_selection()
	var engine: SiegeEngine = SIEGE_SCENE.instantiate() as SiegeEngine
	engine.tribe_id = 0
	check(engine.is_neutral(), "a freshly built engine has no crew aboard")

	sel.selected = [engine] as Array[Unit]
	check(not sel._selection_has_audible_unit(),
		"a lone neutral vehicle gives no selection cry")

	var brave: Unit = BRAVE_SCENE.instantiate() as Unit
	brave.tribe_id = 0
	sel.selected = [engine, brave] as Array[Unit]
	check(sel._selection_has_audible_unit(),
		"a unit selected alongside it brings the cry back")

	sel.selected = [] as Array[Unit]
	check(not sel._selection_has_audible_unit(), "an empty selection is silent")
	brave.free()
	engine.free()
	sel.free()


func test_selected_braves_filters_dead_and_foreign() -> void:
	var sel: SelectionManager = _make_selection()
	var good: Unit = BRAVE_SCENE.instantiate() as Unit
	good.tribe_id = 0
	var dead: Unit = BRAVE_SCENE.instantiate() as Unit
	dead.tribe_id = 0
	dead.state = Unit.State.DEAD
	var foreign: Unit = BRAVE_SCENE.instantiate() as Unit
	foreign.tribe_id = 1
	var warrior: Unit = WARRIOR_SCENE.instantiate() as Unit
	warrior.tribe_id = 0
	sel.selected = [good, dead, foreign, warrior] as Array[Unit]

	var braves: Array[Unit] = sel.selected_braves()
	check(braves.size() == 1, "only the living own brave is returned")
	check(braves[0] == good, "and it is the right one")
	good.free()
	dead.free()
	foreign.free()
	warrior.free()
	sel.free()


# --- Controls menu completeness -----------------------------------------------

## Guard (10d follow-up): the "Steuerung" page is generated from
## InputSettings.ACTIONS, so a new key action that nobody adds there is invisible
## AND unrebindable — that is exactly how `demolish_building` slipped through.
## Rule: every KEY action in the InputMap must be listed, except Godot's own
## ui_* actions and the debug tools. Mouse-only actions have no key event and are
## skipped automatically (they are deliberately not rebindable).
func test_every_key_action_is_in_the_controls_menu() -> void:
	var listed: Dictionary = {}
	for entry in InputSettings.ACTIONS:
		listed[entry[0]] = true

	var missing: Array[String] = []
	for action in InputMap.get_actions():
		var name: String = String(action)
		if name.begins_with("ui_"):
			continue                      # Godot built-ins (Esc & co.)
		if action in InputSettings._BLOCKED_ACTIONS:
			continue                      # debug tools, on purpose
		var has_key: bool = false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				has_key = true
				break
		if not has_key:
			continue                      # mouse-only action, not rebindable
		if not listed.has(action):
			missing.append(name)
	check(missing.is_empty(),
		"every key action appears in the controls menu (fehlen: %s)" % str(missing))


## Every listed action must actually exist and carry a label + category, so the
## menu can never render an empty row or rebind into the void.
func test_controls_menu_has_no_dead_entries() -> void:
	var dead: Array[String] = []
	var unlabelled: Array[String] = []
	for entry in InputSettings.ACTIONS:
		var action: StringName = entry[0]
		if not InputMap.has_action(action):
			dead.append(String(action))
		if String(entry[1]).is_empty() or String(entry[2]).is_empty():
			unlabelled.append(String(action))
	check(dead.is_empty(), "no listed action is missing from the InputMap (%s)" % str(dead))
	check(unlabelled.is_empty(), "every listed action has label + category (%s)" % str(unlabelled))


# --- Harvest rectangle (key B, phase 10e) ---------------------------------------

func _key_event(physical: int, shift: bool = false) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = physical as Key
	ev.shift_pressed = shift
	ev.pressed = true
	return ev


## Arming needs BRAVES — a pure warrior selection cannot fell trees, so the key
## must do nothing rather than leave a green cursor that fires an empty order.
func test_harvest_arm_requires_selected_braves() -> void:
	var sel: SelectionManager = _make_selection()
	SelectionManager.harvest_arm_active = false
	sel._unhandled_input(_key_event(KEY_B))
	check(not SelectionManager.harvest_arm_active,
		"with an empty selection B does not arm the rectangle")

	var warrior: Unit = WARRIOR_SCENE.instantiate() as Unit
	warrior.tribe_id = 0
	sel.selected = [warrior] as Array[Unit]
	sel._unhandled_input(_key_event(KEY_B))
	check(not SelectionManager.harvest_arm_active,
		"a warrior-only selection does not arm the rectangle either")

	var brave: Unit = BRAVE_SCENE.instantiate() as Unit
	brave.tribe_id = 0
	sel.selected = [brave] as Array[Unit]
	sel._unhandled_input(_key_event(KEY_B))
	check(SelectionManager.harvest_arm_active, "with a brave selected B arms it")

	SelectionManager.harvest_arm_active = false   # do not leak the static flag
	warrior.free()
	brave.free()
	sel.free()


## The armed modes are mutually exclusive: two cursor markers at once (and two
## meanings for the next click) would be ambiguous.
func test_harvest_arm_and_attack_arm_are_exclusive() -> void:
	var sel: SelectionManager = _make_selection()
	var brave: Unit = BRAVE_SCENE.instantiate() as Unit
	brave.tribe_id = 0
	sel.selected = [brave] as Array[Unit]

	SelectionManager.attack_arm_active = true
	sel._unhandled_input(_key_event(KEY_B))
	check(SelectionManager.harvest_arm_active, "B arms the rectangle")
	check(not SelectionManager.attack_arm_active, "and drops the armed attack-move")

	sel._unhandled_input(_key_event(KEY_F))
	check(SelectionManager.attack_arm_active, "F arms the attack-move")
	check(not SelectionManager.harvest_arm_active, "and drops the harvest rectangle")

	SelectionManager.attack_arm_active = false
	SelectionManager.harvest_arm_active = false
	brave.free()
	sel.free()


## Godot compares key modifiers ONLY with exact_match = true, so plain B and
## Shift+B would otherwise both trigger both actions and the elif order would
## silently decide. Pins the project.godot bindings as well.
func test_shift_b_and_b_are_distinct_actions() -> void:
	var plain: InputEventKey = _key_event(KEY_B)
	check(plain.is_action_pressed(&"harvest_area_arm", false, true),
		"plain B is the harvest rectangle")
	check(not plain.is_action_pressed(&"select_all_huts", false, true),
		"plain B is NOT 'select all huts'")
	var shifted: InputEventKey = _key_event(KEY_B, true)
	check(shifted.is_action_pressed(&"select_all_huts", false, true),
		"Shift+B selects all huts")
	check(not shifted.is_action_pressed(&"harvest_area_arm", false, true),
		"Shift+B is NOT the harvest rectangle")


## The rebind path must keep the Shift modifier: without it "Zurücksetzen" turned
## Shift+B into a plain B and collided with harvest_area_arm for good.
func test_reset_keeps_the_shift_modifier_on_select_all_huts() -> void:
	InputSettings.reset_all()
	var shift_kept: bool = false
	for event in InputMap.action_get_events(&"select_all_huts"):
		if event is InputEventKey and (event as InputEventKey).shift_pressed:
			shift_kept = true
	check(shift_kept, "after a reset select_all_huts still carries Shift")
	var plain: InputEventKey = _key_event(KEY_B)
	check(not plain.is_action_pressed(&"select_all_huts", false, true),
		"so plain B still does not select all huts")


## Shift+X and plain X live in separate binding spaces — the controls menu must
## not report a phantom conflict between them.
func test_shift_binding_is_no_conflict_with_the_plain_key() -> void:
	var conflict: StringName = InputSettings.action_using_keycode(
		KEY_B, &"harvest_area_arm")
	check(conflict != &"select_all_huts",
		"Shift+B does not count as a conflict for the plain-B action")


# --- Zauber-Ladeanzeige (Phase 10k, Teil 7) -----------------------------------

## Zwei Balken wie im Original: BLAU der echte Fortschritt, GOLD ein Ratenbalken
## dahinter, der immer wieder durchläuft. Seine Umlaufzeit trägt die Rate — und
## weil die Restzeiten mit den 10k-Kosten drei Größenordnungen überspannen
## (~1 s bis ~900 s), ist die Abbildung logarithmisch.
func test_sweep_period_is_monotonic_and_clamped() -> void:
	var prev: float = -1.0
	var monotone: bool = true
	for i in range(0, 200):
		var r: float = float(i) * 5.0
		var p: float = Sidebar.sweep_period(r)
		if p < prev - 0.000001:
			monotone = false
		prev = p
		check(p >= Sidebar.CHARGE_SWEEP_MIN and p <= Sidebar.CHARGE_SWEEP_MAX,
			"period stays inside the bounds" if i == 0 else "")
	check(monotone, "a longer remaining time never sweeps FASTER")
	# Degenerate inputs must not produce a division by zero downstream.
	check(Sidebar.sweep_period(0.0) > 0.0, "zero remaining still gives a period")
	check(Sidebar.sweep_period(-5.0) > 0.0, "negative remaining is handled")
	check(Sidebar.sweep_period(INF) > 0.0, "INF (nothing charging) is handled")


## The whole point of the log mapping: the real span must stay distinguishable.
func test_sweep_period_spans_the_real_range() -> void:
	var fast: float = Sidebar.sweep_period(1.0)      # lone fireball
	var mid: float = Sidebar.sweep_period(100.0)
	var slow: float = Sidebar.sweep_period(900.0)    # volcano on a full bar
	check(fast < mid and mid < slow, "1 s / 100 s / 900 s are three distinct speeds")
	check(slow - fast > 0.5,
		"and they are far enough apart to read (%.2f vs %.2f)" % [fast, slow])
	check(mid > fast * 1.5, "the middle is clearly slower than the fast end")


func test_charge_eta_text_only_appears_when_waiting_is_a_decision() -> void:
	check(Sidebar.charge_eta_text(5.0) == "", "a few seconds need no number")
	check(Sidebar.charge_eta_text(Sidebar.CHARGE_ETA_MIN_SECONDS - 0.1) == "",
		"just below the threshold: still nothing")
	check(Sidebar.charge_eta_text(45.0) == "45s", "seconds up to a minute")
	check(Sidebar.charge_eta_text(90.0) == "1:30", "m:ss above a minute")
	check(Sidebar.charge_eta_text(873.0) == "14:33", "a volcano on a full bar")
	check(Sidebar.charge_eta_text(INF) == "",
		"nothing charging shows nothing (INF must not print)")


# --- Shaman portrait sizing ---------------------------------------------------

## The placeholder must land on exactly the scale the portrait had before the
## asset pipeline reached it: 16x24 in the 72-unit stage is 3.0, crisp.
func test_portrait_scale_keeps_the_placeholder_at_three() -> void:
	var cell: Vector2i = Vector2i(PlaceholderSprites.W, PlaceholderSprites.H)
	var stage: Vector2 = Vector2(248.0, Sidebar.PORTRAIT_HEIGHT)
	check_near(Sidebar.portrait_scale(cell, stage), 3.0, "the placeholder stays at scale 3")
	check(Sidebar.portrait_filter(3.0) == CanvasItem.TEXTURE_FILTER_NEAREST,
		"a whole magnification stays nearest-neighbour")


## Bigger user art is fitted INTO the fixed height — the sidebar column may not
## grow (see TAB_CONTENT_HEIGHT).
func test_portrait_scale_fits_bigger_art_into_the_fixed_height() -> void:
	var stage: Vector2 = Vector2(248.0, Sidebar.PORTRAIT_HEIGHT)
	check_near(Sidebar.portrait_scale(Vector2i(64, 96), stage), 0.75,
		"96 px art shrinks into the 72-unit stage")
	check(Sidebar.portrait_filter(0.75) == CanvasItem.TEXTURE_FILTER_LINEAR,
		"a shrunken sheet is filtered, or the walk cycle crawls")
	check_near(Sidebar.portrait_scale(Vector2i(496, 24), stage), 0.5,
		"an extremely wide frame is limited by the stage WIDTH instead")


func test_portrait_scale_degenerate_inputs_are_safe() -> void:
	var stage: Vector2 = Vector2(248.0, Sidebar.PORTRAIT_HEIGHT)
	check(Sidebar.portrait_scale(Vector2i.ZERO, stage) > 0.0,
		"a zero cell still yields a usable scale")
	check(Sidebar.portrait_scale(Vector2i(16, 24), Vector2.ZERO) > 0.0,
		"an unsized stage (before the first resize) yields a usable scale")


## Nutzerreport 2026-11-15: Rot besiegt, aber Kreis und Bauruine standen noch.
## Tribe.eliminate reisst die Gebaeude im selben Tick ab, in dem das Match
## entschieden ist — die sofortige Pause fror sie aufrecht ein. Der Endbildschirm
## wartet deshalb laenger, als ein Wrack zum Versinken braucht.
func test_end_screen_waits_for_the_wrecks_to_sink() -> void:
	check(EndScreen.RESULT_DELAY > Building.SINK_DURATION,
		"the overlay comes later than a wreck needs to sink")
	var screen: EndScreen = EndScreen.new()
	screen.visible = false   # what _ready does (no tree here)
	screen.show_result(0)
	check(not screen.visible and screen._result_pending,
		"the decided match does not show (and pause) at once")
	screen._process(Building.SINK_DURATION)
	check(not screen.visible and screen._result_pending and screen._delay_left > 0.0,
		"still running while the wrecks sink")
	screen.show_result(1)
	check(screen._pending_winner == 0, "a second result does not replace the pending one")
	screen.free()


## Nutzerwunsch 2026-11-16: eine weitere Zoomstufe, 30 % weiter draussen. Bis 90 m
## bleibt es bei den 4-m-Schritten; von dort springt ein Raddreh auf 117 m und der
## naechste nach innen wieder auf 90.
func test_camera_has_one_far_zoom_stage() -> void:
	check_near(CameraRig.next_boom(45.0, 1, 4.0, 8.0, 90.0, 1.3), 49.0, "a normal step out")
	check_near(CameraRig.next_boom(45.0, -1, 4.0, 8.0, 90.0, 1.3), 41.0, "a normal step in")
	check_near(CameraRig.next_boom(89.0, 1, 4.0, 8.0, 90.0, 1.3), 90.0, "the last normal step stops at the old limit")
	check_near(CameraRig.next_boom(90.0, 1, 4.0, 8.0, 90.0, 1.3), 117.0, "one more tick reaches the far stage (30 % more)")
	check_near(CameraRig.next_boom(117.0, 1, 4.0, 8.0, 90.0, 1.3), 117.0, "and there it ends")
	check_near(CameraRig.next_boom(117.0, -1, 4.0, 8.0, 90.0, 1.3), 90.0, "one tick in returns to the old limit")
	check_near(CameraRig.next_boom(9.0, -1, 4.0, 8.0, 90.0, 1.3), 8.0, "the near limit is unchanged")
	check_near(CameraRig.next_boom(90.0, 1, 4.0, 8.0, 90.0, 1.0), 90.0, "factor 1 switches the stage off")


## User request 2026-12-22: closer than the old limit of 8 m, with a tilted camera; the
## view from 8 m outwards stays as it was.
func test_camera_near_range_tilts() -> void:
	check_near(CameraRig.next_boom(12.0, -1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 8.0, "the old limit stays a stop")
	check_near(CameraRig.next_boom(9.0, -1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 8.0, "also from an odd distance")
	check_near(CameraRig.next_boom(8.0, -1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 7.5, "one more tick goes nearer in small steps")
	check_near(CameraRig.next_boom(4.2, -1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 4.0, "down to the near limit")
	check_near(CameraRig.next_boom(4.0, -1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 4.0, "and there it ends")
	check_near(CameraRig.next_boom(7.8, 1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 8.0, "out again it stops at the old limit")
	check_near(CameraRig.next_boom(8.0, 1, 4.0, 8.0, 90.0, 1.3, 4.0, 0.5), 12.0, "and goes on in the old steps")
	for boom: float in [8.0, 12.0, 45.0, 90.0, 117.0, 2000.0]:
		check(CameraRig.near_share(boom, 4.0, 8.0) == 0.0, "no tilt at %.0f m" % boom)
	check_near(CameraRig.near_share(4.0, 4.0, 8.0), 1.0, "full tilt at the near limit")
	var last: float = 0.0
	for boom: float in [7.5, 7.0, 6.0, 5.0, 4.5]:
		var share: float = CameraRig.near_share(boom, 4.0, 8.0)
		check(share > last and share < 1.0, "the tilt grows on the way in (%.1f m)" % boom)
		last = share
	check(CameraRig.near_share(5.0, 0.0, 8.0) == 0.0, "near_boom 0 switches the range off")


## Nutzervorgabe 2026-12-06: Zauber mit Wirkbereich zeigen ihn bei der Zielwahl in echter Groesse.
func test_spell_area_rings_match_the_effect_radius() -> void:
	check_near(float(SpellTargeting.area_rings(&"volcano")[0][0]), Balance.VOLCANO_RADIUS, "volcano")
	check_near(float(SpellTargeting.area_rings(&"earthquake")[0][0]), Balance.EARTHQUAKE_RADIUS, "earthquake")
	check_near(float(SpellTargeting.area_rings(&"firestorm")[0][0]), Balance.FIRESTORM_SPREAD_RADIUS, "firestorm")
	check_near(float(SpellTargeting.area_rings(&"supertornado")[0][0]), Balance.SUPERTORNADO_RADIUS, "supertornado")
	check_near(float(SpellTargeting.area_rings(&"sink")[0][0]), Balance.SINK_RADIUS, "sink")
	check_near(float(SpellTargeting.area_rings(&"tree_growth")[0][0]), 6.0, "tree growth: 12 m across (2026-12-29)")
	check(SpellTargeting.area_rings(&"fireball").is_empty(), "no ring for the fireball")


# --- Shaman drawn larger (user spec 2026-12-11 evening) -------------------------

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")


## All foot units share one size factor (body height Balance.UNIT_HEIGHT), the
## shaman is drawn larger (SHAMAN_HEIGHT); the renderer reads the factor once on
## registration (Unit._render_scale -> instance custom data w). The custom data
## itself is not readable headless (the dummy RenderingServer keeps none) — the
## drawing is checked by tests/diag_shaman_scale_look.gd.
func test_shaman_sprite_scale() -> void:
	var shaman: Unit = SHAMAN_SCENE.instantiate() as Unit
	var brave: Unit = BRAVE_SCENE.instantiate() as Unit
	check(shaman.sprite_scale() > 1.0 and is_equal_approx(shaman.sprite_scale(),
		Balance.SHAMAN_SPRITE_SCALE), "the shaman is drawn larger")
	check(is_equal_approx(brave.sprite_scale(), Balance.UNIT_SPRITE_SCALE),
		"a brave has the common unit size")
	check(is_equal_approx(brave.figure_height(), Balance.UNIT_HEIGHT)
		and is_equal_approx(shaman.figure_height(), Balance.SHAMAN_HEIGHT),
		"drawn heights: unit 1.65 m, shaman 2 m")
	var r: UnitRenderer = UnitRenderer.new()
	r._ready()   # builds the atlas and the MultiMesh (no tree needed)
	r.register_unit(shaman)
	r.register_unit(brave)
	check(is_equal_approx(shaman._render_scale, Balance.SHAMAN_SPRITE_SCALE)
		and is_equal_approx(brave._render_scale, Balance.UNIT_SPRITE_SCALE),
		"the renderer takes the factor over")
	r.unregister_unit(shaman)
	r.unregister_unit(brave)
	r.free()
	shaman.free()
	brave.free()


## User spec 2026-12-12: launch heights grow with the drawn body — the
## firewarrior's fireball leaves the hand at the same share of the body as
## before (1.1 m of 1.23 m), the shaman's fireball spell likewise (1.2 m of ~1.85 m).
func test_launch_heights_follow_the_unit_size() -> void:
	var fw: Firewarrior = (load("res://scenes/units/firewarrior.tscn") as PackedScene).instantiate() as Firewarrior
	fw.position = Vector3(3, 2, 4)
	var hand: Vector3 = fw.throw_point()
	check_near(hand.y - fw.position.y, Balance.UNIT_HEIGHT * 1.1 / 1.23,
		"the fireball leaves the hand at 1.1 m scaled to the body", 0.001)
	check(hand.y - fw.position.y > 1.4, "higher than the old 1.1 m")
	fw.free()
	check_near(Balance.SHAMAN_HEIGHT * Balance.SHAMAN_CAST_HEIGHT_FRAC, 1.3,
		"the shaman casts from ~1.3 m of her 2 m", 0.01)
