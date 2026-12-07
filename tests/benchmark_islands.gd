extends SceneTree

## In-game profile of the late-game lag on INSELREICH (user report 2026-12-07: three
## tribes left, two of them with ~1000 followers, the player with two golems — 1 FPS
## at ~1200 draw calls even on a fast machine).
##
## Runs the REAL main scene (rendering included — start it WITHOUT --headless for
## the full picture; headless measures the logic only), fills two AI tribes to about
## `pop` units each with huts, puts two grown golems of the player into the first AI
## base and then profiles `frames` frames. Every node callback (_process /
## _physics_process) is driven from here and billed to its script, UnitManager is
## split into its phases and its unit ticks by kind — so the printout names the
## system that eats the frame, plus the render share and draw calls.
##
## NOT part of the test suite. Run with:
##   godot --path . -s res://tests/benchmark_islands.gd
##   ... -- pop=1000 huts=60 frames=300 golems=1 lava=0 warmup=60
## `lava=1` casts a volcano into the second AI's army every 10 s (lava avoidance).
##
## SIEGE mode (`sim=600`, 2026-12-07): instead of the frame profile it fast-forwards
## `sim` seconds of game time (`ffwd` steps per rendered frame, default 8) and prints
## every `every` seconds (default 30) what the two AIs do — state, army per island,
## units by state, shaman and landbridge charges, path plans — and the costs of that
## window per game second. Add `ai-log` for the AIs' own prints (bridge casts).
##   godot --path . --headless -s res://tests/benchmark_islands.gd -- sim=600 golems=0 ai-log

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const CAMP_SCENES: Array[PackedScene] = [
	preload("res://scenes/buildings/warrior_camp.tscn"),
	preload("res://scenes/buildings/firewarrior_camp.tscn")]

var _pop: int = 1000
var _huts: int = 60
var _frames: int = 300
var _warmup: int = 60
var _golems: bool = true
var _lava: bool = false
var _sim: float = 0.0
var _ffwd: int = 8
var _every: float = 30.0
var _sim_t: float = 0.0
var _next_report: float = 0.0
var _window_t: float = 0.0

var _frame: int = 0
var _golem_list: Array = []
var _main: Node = null
var _phase: int = 0          # 0 loading, 1 warmup, 2 measuring, 3 done
var _measured: int = 0
var _proc_nodes: Array[Node] = []
var _phys_nodes: Array[Node] = []
var _cost: Dictionary = {}   # label -> usec in the measuring window
var _calls: Dictionary = {}
var _last_frame_us: int = 0
var _frame_us_sum: int = 0
var _frame_us_worst: int = 0
var _draw_sum: float = 0.0
var _obj_sum: float = 0.0
var _prim_sum: float = 0.0
var _render_cpu_sum: float = 0.0
var _render_gpu_sum: float = 0.0
var _phys_steps: int = 0
var _lava_timer: float = 0.0
var _wall_start: int = 0


func _gs() -> Node:
	return root.get_node("GameState")


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("pop="): _pop = int(a.trim_prefix("pop="))
		elif a.begins_with("huts="): _huts = int(a.trim_prefix("huts="))
		elif a.begins_with("frames="): _frames = int(a.trim_prefix("frames="))
		elif a.begins_with("warmup="): _warmup = int(a.trim_prefix("warmup="))
		elif a.begins_with("golems="): _golems = a.trim_prefix("golems=") != "0"
		elif a.begins_with("lava="): _lava = a.trim_prefix("lava=") != "0"
		elif a.begins_with("sim="): _sim = float(a.trim_prefix("sim="))
		elif a.begins_with("ffwd="): _ffwd = maxi(1, int(a.trim_prefix("ffwd=")))
		elif a.begins_with("every="): _every = float(a.trim_prefix("every="))
	seed(20261207)
	_gs().match_config = MatchConfig.skirmish(2, "inselreich",
		[&"aggressive", &"economic"] as Array[StringName])
	change_scene_to_file("res://scenes/main.tscn")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)


func _process(delta: float) -> bool:
	_frame += 1
	var now: int = Time.get_ticks_usec()
	var frame_us: int = now - _last_frame_us if _last_frame_us > 0 else 0
	_last_frame_us = now
	if _phase == 0:
		if _frame == 3:
			_main = current_scene
			_populate()
			_phase = 1
			_frame = 0
		return false
	if _phase == 1 and _sim > 0.0:
		_siege_frame()
		return false
	if _phase == 1:
		_drive_process(delta, false)
		if _frame % 10 == 0:
			print("Aufwärmen %d/%d (%.0f ms/Frame)" % [_frame, _warmup, float(frame_us) / 1000.0])
		if _frame >= _warmup:
			_phase = 2
			_cost.clear()
			_calls.clear()
			Unit.dbg_plan_calls = 0
			Unit.dbg_plan_fails = 0
			Unit.dbg_plan_us = 0
			NavGrid.dbg_island_fills = 0
			NavGrid.dbg_island_us = 0
			_phys_steps = 0
			_wall_start = Time.get_ticks_usec()
		return false
	if _phase == 2:
		_measured += 1
		_frame_us_sum += frame_us
		_frame_us_worst = maxi(_frame_us_worst, frame_us)
		_draw_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_obj_sum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		_prim_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var vp: RID = root.get_viewport_rid()
		_render_cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp) \
			+ RenderingServer.get_frame_setup_time_cpu()
		_render_gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_drive_process(delta, true)
		if _measured % 30 == 0:
			print("Messung %d/%d (Ø %.0f ms/Frame)" % [_measured, _frames,
				float(_frame_us_sum) / float(_measured) / 1000.0])
		if _measured >= _frames:
			_report()
			_profile_huts()
			_profile_units()
			_phase = 3
			quit(0)
	return false


func _physics_process(delta: float) -> bool:
	if _sim > 0.0:
		return false   # siege mode drives its own fixed steps (_siege_frame)
	if _phase == 1 or _phase == 2:
		if _phase == 2:
			_phys_steps += 1
		_drive_physics(delta, _phase == 2)
		if _lava:
			_lava_timer -= delta
			if _lava_timer <= 0.0:
				_lava_timer = 10.0
				_cast_lava()
	return false


# --- Setup ------------------------------------------------------------------------

func _populate() -> void:
	var um: UnitManager = _main._unit_manager
	var bm: BuildingManager = _main._building_manager
	var tc: TribeCommands = _main._tribe_commands
	var nav: NavGrid = _gs().nav_grid
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(
		_gs().terrain_data, _gs().map_id, _gs().tribes.size())
	for tid in [1, 2]:
		var tribe: Tribe = _gs().tribes[tid]
		var anchor: Vector2i = anchors[tid]
		var placed: int = 0
		var radius: int = 6
		while placed < _huts and radius < 60:
			for cell in AIController.ring_cells(anchor, radius):
				if placed >= _huts:
					break
				if (cell.x + cell.y) % 3 != 0:
					continue
				if tc.can_place_at(cell, Hut.FOOTPRINT):
					if bm.place(HUT_SCENE, tribe, cell, 0, true) != null:
						placed += 1
			radius += 1
		# One camp of each kind, so the AI can go BUILD -> TRAIN -> ATTACK (siege mode).
		for camp in CAMP_SCENES:
			var done: bool = false
			radius = 8
			while not done and radius < 70:
				for cell in AIController.ring_cells(anchor, radius):
					if tc.can_place_at(cell, Vector2i(8, 8)) and bm.place(camp, tribe, cell, 0, true) != null:
						done = true
						break
				radius += 3
		var scenes: Array[PackedScene] = []
		var want: int = _pop - tribe.units.size()
		for i in range(want):
			var r: float = float(i) / float(maxi(want, 1))
			if r < 0.55: scenes.append(BRAVE_SCENE)
			elif r < 0.80: scenes.append(WARRIOR_SCENE)
			elif r < 0.92: scenes.append(FIREWARRIOR_SCENE)
			else: scenes.append(PREACHER_SCENE)
		var spawned: int = 0
		radius = 2
		while spawned < want and radius < 70:
			for cell in AIController.ring_cells(anchor, radius):
				if spawned >= want:
					break
				if not nav.is_cell_walkable(cell) or nav.is_cell_blocked_by_building(cell):
					continue
				um.spawn_unit(scenes[spawned], tid, nav.cell_to_world(cell))
				spawned += 1
			radius += 1
		print("Stamm %d: %d Hütten, %d Einheiten" % [tid, placed, tribe.units.size()])
	if _golems:
		var player: Tribe = _gs().tribes[_gs().PLAYER_TRIBE]
		for i in range(2):
			var at: Vector2i = anchors[1] + Vector2i(-12 + 24 * i, 18)
			var g: Golem = _main._spawn_grown_golem(player, at, nav, Balance.GOLEM_SURVIVAL_HEIGHT)
			if g != null:
				_golem_list.append(g)
			print("Golem %d: %s" % [i, "ok" if g != null else "FEHLT"])
	# Camera over the first AI base like a player watching the golems.
	_main._camera_rig.global_position = nav.cell_to_world(anchors[1])
	print("Einheiten gesamt: %d, Gebäude: %d" % [um.units.size(), bm.buildings.size()])


var _march_flip: bool = false


## Lava stress (lava=1): a volcano 30 cells outward of the second AI's base, and
## every 10 s 400 of its units marched across it, back and forth — the walkers
## meet fresh lava and re-plan around it (Unit._avoid_hazard_ahead).
func _cast_lava() -> void:
	var tribe: Tribe = _gs().tribes[1]
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(
		_gs().terrain_data, _gs().map_id, _gs().tribes.size())
	var nav: NavGrid = _gs().nav_grid
	var a2: Vector2 = Vector2(anchors[2])
	var centre: Vector2 = Vector2(float(nav.terrain.size), float(nav.terrain.size)) * 0.5
	var out: Vector2 = (a2 - centre).normalized()
	var p: Vector3 = nav.cell_to_world(Vector2i(a2 + out * 30.0))
	var ctx: SpellContext = _main._tribe_commands.spell_context
	for s in tribe.spells:
		if s.id == &"volcano":
			s.charges = maxi(s.charges, 1)
			s.cast(tribe, p, ctx)
	_march_flip = not _march_flip
	var dest: Vector3 = nav.cell_to_world(Vector2i(a2 + out * (55.0 if _march_flip else 0.0)))
	var marchers: Array[Unit] = []
	for u in _main._unit_manager.get_units_of_tribe(2):
		if u.state != Unit.State.DEAD and u.unit_kind() != &"shaman" and marchers.size() < 400:
			marchers.append(u)
	_main._tribe_commands.order_move(marchers, dest, false, true)
	print("Lava bei %s, %d Einheiten marschieren nach %s" % [p, marchers.size(), dest])


# --- Driving and billing the node callbacks ------------------------------------------

func _collect() -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var manual: bool = n == _main.get_node_or_null("UnitManager") 			or n == _main.get_node_or_null("BuildingManager")
		if n.get_script() != null and not manual:
			if n.is_processing() and n.has_method("_process"):
				n.set_process(false)
				_proc_nodes.append(n)
			if n.is_physics_processing() and n.has_method("_physics_process"):
				n.set_physics_process(false)
				_phys_nodes.append(n)
		elif manual:
			n.set_physics_process(false)
		for c in n.get_children():
			stack.append(c)


func _label(n: Node) -> String:
	var s: Script = n.get_script()
	return s.resource_path.get_file().get_basename() if s != null else n.get_class()


func _bill(label: String, us: int) -> void:
	_cost[label] = int(_cost.get(label, 0)) + us
	_calls[label] = int(_calls.get(label, 0)) + 1


func _drive_process(delta: float, measure: bool) -> void:
	if _frame % 10 == 1:
		_collect()
	var i: int = 0
	while i < _proc_nodes.size():
		var n: Node = _proc_nodes[i]
		if not is_instance_valid(n) or not n.is_inside_tree():
			_proc_nodes.remove_at(i)
			continue
		var t0: int = Time.get_ticks_usec()
		n._process(delta)
		if measure:
			_bill("P " + _label(n), Time.get_ticks_usec() - t0)
		i += 1


func _drive_physics(delta: float, measure: bool) -> void:
	var um: UnitManager = _main._unit_manager
	# The golems stay alive for the whole run (the user's match had two all along).
	for g in _golem_list:
		if is_instance_valid(g) and g.state != Unit.State.DEAD:
			g.health = g.max_health
	# UnitManager, split up (mirrors UnitManager._physics_process / tick).
	var t0: int = Time.get_ticks_usec()
	um._scan_cache_ready = true
	um._run_combat_kernels(delta)
	var t1: int = Time.get_ticks_usec()
	if measure:
		_bill("UM kernels", t1 - t0)
	for unit in um._obj_tick:
		if is_instance_valid(unit):
			var u0: int = Time.get_ticks_usec()
			unit.tick(delta)
			if measure:
				var key: String = "unit %s/s%d" % [unit.unit_kind(), unit.state]
				if unit is Brave:
					key += "/t%d" % unit.task
				_bill(key, Time.get_ticks_usec() - u0)
	var steps: Array = [
		["UM rebuild_grid", func() -> void:
			um._max_target_radius = -1.0
			um._rebuild_grid()],
		["UM path_queue", func() -> void: um._drain_path_queue()],
		["UM separation", func() -> void: um._apply_separation(delta)],
		["UM combat_groups", func() -> void: um._apply_combat_groups(delta)],
		["UM idle_regroup", func() -> void: um._apply_idle_regroup(delta)],
		["UM projectiles", func() -> void: um._tick_projectiles(delta)],
		["UM orphans", func() -> void: um._sweep_orphans(delta)],
	]
	for s in steps:
		var s0: int = Time.get_ticks_usec()
		(s[1] as Callable).call()
		if measure:
			_bill(s[0], Time.get_ticks_usec() - s0)
	var bm: BuildingManager = _main._building_manager
	for t in um.tribes:
		if t.has_method("begin_housing_cache"): t.begin_housing_cache()
	for b in bm.buildings.duplicate():
		if is_instance_valid(b):
			var b0: int = Time.get_ticks_usec()
			b.tick(delta)
			if measure:
				_bill("bldg " + _label(b), Time.get_ticks_usec() - b0)
	for t in um.tribes:
		if t.has_method("end_housing_cache"): t.end_housing_cache()
	var r0: int = Time.get_ticks_usec()
	bm._recruit_timer -= delta
	if bm._recruit_timer <= 0.0:
		bm._recruit_timer += BuildingManager.RECRUIT_INTERVAL
		bm._recruit_workers()
		bm._recruit_golem_haulers()
	if measure:
		_bill("BM recruit", Time.get_ticks_usec() - r0)
	var i: int = 0
	while i < _phys_nodes.size():
		var n: Node = _phys_nodes[i]
		if not is_instance_valid(n) or not n.is_inside_tree():
			_phys_nodes.remove_at(i)
			continue
		var p0: int = Time.get_ticks_usec()
		n._physics_process(delta)
		if measure:
			_bill("F " + _label(n), Time.get_ticks_usec() - p0)
		i += 1


func _report() -> void:
	var n: float = float(_measured)
	var wall: float = float(Time.get_ticks_usec() - _wall_start) / 1e6
	print("")
	print("== Inselreich-Profil: %d Frames, %d Physikschritte in %.1f s Wand ==" % [
		_measured, _phys_steps, wall])
	var um: UnitManager = _main._unit_manager
	var counts: Array[String] = []
	for t in _gs().tribes:
		counts.append("S%d %d/%d Geb" % [t.id, t.units.size(), t.buildings.size()])
	print("Einheiten: %d (%s)" % [um.units.size(), ", ".join(counts)])
	print("Frame Ø %.1f ms, schlimmster %.1f ms -> %.1f FPS" % [
		float(_frame_us_sum) / n / 1000.0, float(_frame_us_worst) / 1000.0,
		n / maxf(wall, 0.001)])
	print("Render: Draw Calls Ø %.0f, Objekte Ø %.0f, Primitive Ø %.0f, CPU Ø %.2f ms, GPU Ø %.2f ms" % [
		_draw_sum / n, _obj_sum / n, _prim_sum / n, _render_cpu_sum / n, _render_gpu_sum / n])
	var total: int = 0
	for k in _cost:
		total += int(_cost[k])
	print("Skript gesamt Ø %.1f ms/Frame" % [float(total) / n / 1000.0])
	var keys: Array = _cost.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(_cost[a]) > int(_cost[b]))
	for k in keys.slice(0, 40):
		print("  %-34s %8.2f ms/Frame  (%d Aufrufe)" % [k, float(_cost[k]) / n / 1000.0, _calls[k]])
	print("Pfade: %d Planungen (%d gescheitert), %.1f ms/Frame synchron | Inseln: %d Füllungen, %.1f ms" % [
		Unit.dbg_plan_calls, Unit.dbg_plan_fails, float(Unit.dbg_plan_us) / n / 1000.0,
		NavGrid.dbg_island_fills, float(NavGrid.dbg_island_us) / 1000.0])


## Sub-step costs of the hut tick (each call repeated over all huts, 10 rounds).
func _profile_huts() -> void:
	var huts: Array[Hut] = []
	for b in _main._building_manager.buildings:
		if b is Hut:
			huts.append(b)
	if huts.is_empty():
		return
	var parts: Dictionary = {
		"housing_capacity": func(h: Hut) -> void: h.tribe.housing_capacity(),
		"prune_crew": func(h: Hut) -> void: h._prune_crew(),
		"admit_arrived": func(h: Hut) -> void: h._admit_arrived_crew(),
		"can_begin_upgrade": func(h: Hut) -> void: h.can_begin_upgrade(),
		"incoming_crew": func(h: Hut) -> void: h._incoming_crew_count(),
		"find_idle_brave": func(h: Hut) -> void: h._find_idle_brave_near(),
		"update_overlay": func(h: Hut) -> void: h._update_overlay(),
		"tick_raid": func(h: Hut) -> void: h._tick_raid(0.0),
	}
	print("Hütten-Teilschritte (%d Hütten, je Aufruf):" % huts.size())
	for k in parts:
		var c: Callable = parts[k]
		var t0: int = Time.get_ticks_usec()
		for r in range(10):
			for h in huts:
				c.call(h)
		print("  %-20s %7.2f us" % [k, float(Time.get_ticks_usec() - t0) / float(10 * huts.size())])


## Sub-step costs of idle unit ticks, per kind (state is restored as far as it matters:
## the timers advance like in a real tick).
func _profile_units() -> void:
	var groups: Dictionary = {}
	for u in _main._unit_manager.units:
		if u.state != Unit.State.IDLE or u.soa_hold_active() if u.has_method("soa_hold_active") else false:
			continue
		if u.state != Unit.State.IDLE:
			continue
		var k: String = String(u.unit_kind())
		if not groups.has(k):
			groups[k] = []
		if groups[k].size() < 200:
			groups[k].append(u)
	var d: float = 1.0 / 30.0
	var parts: Dictionary = {
		"knockback": func(u: Unit) -> void: u._tick_knockback(d),
		"buffs": func(u: Unit) -> void: u._tick_buffs(d),
		"regen": func(u: Unit) -> void: u._tick_regen(d),
		"burning": func(u: Unit) -> void: u._tick_burning(d),
		"hypnosis": func(u: Unit) -> void: u._tick_hypnosis(d),
		"tick_state": func(u: Unit) -> void: u._tick_state(d),
		"animation": func(u: Unit) -> void: u._apply_animation(false),
		"scan_enemy": func(u: Unit) -> void: u._scan_for_enemy(u.aggro_radius()),
		"scan_building": func(u: Unit) -> void: u._scan_for_enemy_building(maxf(u.aggro_radius(), Unit.BUILDING_ENGAGE_RADIUS)),
	}
	for k in groups:
		var list: Array = groups[k]
		print("Leerlauf-Teilschritte %s (%d Einheiten, je Aufruf):" % [k, list.size()])
		for pk in parts:
			var c: Callable = parts[pk]
			var t0: int = Time.get_ticks_usec()
			for r in range(5):
				for u in list:
					if is_instance_valid(u) and u.state == Unit.State.IDLE:
						c.call(u)
			print("  %-14s %7.2f us" % [pk, float(Time.get_ticks_usec() - t0) / float(5 * list.size())])


# --- Siege mode (sim=...) ----------------------------------------------------------

const SIM_STEP: float = 1.0 / 30.0


func _siege_frame() -> void:
	for k in range(_ffwd):
		_drive_physics(SIM_STEP, true)
		_drive_process(SIM_STEP, true)
		_sim_t += SIM_STEP
		_window_t += SIM_STEP
		if _sim_t >= _next_report:
			_next_report += _every
			_siege_report()
		if _sim_t >= _sim:
			_phase = 3
			quit(0)
			return


func _siege_report() -> void:
	var nav: NavGrid = _gs().nav_grid
	var um: UnitManager = _main._unit_manager
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(
		_gs().terrain_data, _gs().map_id, _gs().tribes.size())
	print("== t=%.0f s ==" % _sim_t)
	for ai in _main.get_children():
		if not (ai is AIController):
			continue
		var tribe: Tribe = ai.tribe
		var home: int = nav.island_at(nav.nearest_walkable_cell(anchors[tribe.id]))
		var on_home: int = 0
		var abroad: int = 0
		var wet: int = 0
		var by_state: Dictionary = {}
		var shore: int = 0
		for u in um.get_units_of_tribe(tribe.id):
			if u.state == Unit.State.DEAD:
				continue
			var cell: Vector2i = nav.world_to_cell(u.position)
			var isl: int = nav.island_at(cell)
			if isl < 0: wet += 1
			elif isl == home: on_home += 1
			else: abroad += 1
			if u is Brave or u is Shaman:
				continue
			var key: String = Unit.State.keys()[u.state]
			by_state[key] = int(by_state.get(key, 0)) + 1
			# Army standing within 4 cells of open water on the home island.
			if isl == home:
				for d in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)]:
					if nav.cell_to_world(cell + d).y <= TerrainData.SEA_LEVEL:
						shore += 1
						break
		var sh: Unit = tribe.shaman
		var sh_txt: String = "tot"
		if sh != null and is_instance_valid(sh) and sh.state != Unit.State.DEAD:
			sh_txt = "%s Insel %d" % [Unit.State.keys()[sh.state],
				nav.island_at(nav.world_to_cell(sh.position))]
		var lb: Spell = tribe.get_spell(&"landbridge")
		print("  KI %d (%s): Zustand %s, Heimatinsel %d: %d, fremd %d, ohne Insel %d | Armee %s, am Ufer %d | Schamanin %s, Landbrücken %d (gewirkt %d)" % [
			tribe.id, ai.personality.display_name(), AIState.State.keys()[ai.state], home, on_home,
			abroad, wet, by_state, shore, sh_txt, lb.charges if lb != null else -1,
			int(ai.casts.get(&"landbridge", 0))])
		print("    Zauber gewirkt: %s, ausgelassen (Schamanin kommt nicht hin): %s" % [ai.casts, ai.dbg_reach_skips])
	print("  Inseln: %d Füllungen | Pfade: %d Planungen, %d gescheitert (%d per Insel ohne A*), %.1f ms je Spielsekunde" % [
		NavGrid.dbg_island_fills, Unit.dbg_plan_calls, Unit.dbg_plan_fails, Unit.dbg_island_skips,
		float(Unit.dbg_plan_us) / 1000.0 / maxf(_window_t, 0.001)])
	var pw: PathWorker = um.path_worker
	print("  Wegthread: %d gelöst (%d Teilwege ohne Ziel), %.0f ms Thread je Spielsekunde, Rückstau %d" % [
		PathWorker.dbg_solved, PathWorker.dbg_partial_misses,
		float(PathWorker.dbg_solve_us) / 1000.0 / maxf(_window_t, 0.001),
		pw.pending() if pw != null else -1])
	print("  Baumsuche: %d Aufrufe, %d Wegprüfungen, %.1f ms je Spielsekunde" % [
		TreeManager.dbg_best_tree_calls, TreeManager.dbg_best_tree_paths,
		float(TreeManager.dbg_best_tree_us) / 1000.0 / maxf(_window_t, 0.001)])
	TreeManager.dbg_best_tree_calls = 0
	TreeManager.dbg_best_tree_paths = 0
	TreeManager.dbg_best_tree_us = 0
	PathWorker.dbg_solved = 0
	PathWorker.dbg_solve_us = 0
	PathWorker.dbg_partial_misses = 0
	var keys: Array = _cost.keys()
	keys.sort_custom(func(a, b) -> bool: return int(_cost[a]) > int(_cost[b]))
	var total: int = 0
	for k in keys:
		total += int(_cost[k])
	print("  Kosten Ø %.1f ms je Physikschritt:" % [float(total) / 1000.0 / maxf(_window_t * 30.0, 1.0)])
	for i in range(mini(12, keys.size())):
		print("    %-34s %6.2f ms/Schritt" % [keys[i], float(_cost[keys[i]]) / 1000.0 / maxf(_window_t * 30.0, 1.0)])
	_cost.clear()
	_calls.clear()
	Unit.dbg_plan_calls = 0
	Unit.dbg_plan_fails = 0
	Unit.dbg_plan_us = 0
	Unit.dbg_island_skips = 0
	NavGrid.dbg_island_fills = 0
	_window_t = 0.0
