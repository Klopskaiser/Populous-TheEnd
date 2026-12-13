extends SceneTree

## Diagnose (Nutzerbericht 2026-12-13): das Katapult braucht fuer den ersten
## Schuss ewig, danach geht es schneller. Startmission: Katapult 24 m vor einem
## roten Gebaeude, 6 Braves besetzen es, Angriffsbefehl sofort; protokolliert
## Besatzung, Abstand, Nachladezeit, Ausrichtung und Schuesse.

const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _initialize() -> void:
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.start_mission()
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 0.5:
		await process_frame
	var main: Node = current_scene
	var bm: BuildingManager = main.get("_building_manager") as BuildingManager
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	var tc: TribeCommands = main.get("_tribe_commands") as TribeCommands
	var nav: NavGrid = main.get("_nav_grid") as NavGrid
	var blue_c: Vector3 = Vector3.ZERO
	var nb: int = 0
	for b in bm.buildings:
		if b.tribe_id == 0:
			blue_c += b.center_world()
			nb += 1
	blue_c /= maxf(nb, 1)
	var target: Building = null
	var td: float = INF
	for b in bm.buildings:
		if b.tribe_id == 1 and b is Hut:
			var d: float = b.center_world().distance_to(blue_c)
			if d < td:
				td = d
				target = b
	var dir: Vector3 = (blue_c - target.center_world())
	dir.y = 0.0
	dir = dir.normalized()
	var spot: Vector3 = target.center_world() + dir * 24.0
	if nav != null:
		spot = nav.cell_to_world(nav.nearest_walkable_cell(nav.world_to_cell(spot)))
	var cat: SiegeEngine = um.spawn_unit(SIEGE_SCENE, 0, spot) as SiegeEngine
	var crew: Array[Unit] = []
	for k in range(6):
		crew.append(um.spawn_unit(BRAVE_SCENE, 0, spot + Vector3(2 + k * 0.5, 0, 2)))
	tc.order_crew(crew, cat)
	Engine.time_scale = 4.0
	var t0: float = float(game_state.match_time)
	var ordered: bool = false
	var shots: Array = []
	var known: Dictionary = {}
	var next_log: float = 0.0
	while float(game_state.match_time) < t0 + 40.0 and shots.size() < 4:
		await process_frame
		var t: float = float(game_state.match_time) - t0
		if not ordered and cat.active_crew_count() >= 1:
			cat.order_attack_building(target)
			ordered = true
			print("Befehl bei t=%.2f (Besatzung %d)" % [t, cat.active_crew_count()])
		for p in um.projectiles:
			if p is SiegeShot and not known.has(p.get_instance_id()):
				known[p.get_instance_id()] = true
				shots.append(snappedf(t, 0.01))
				print("  SCHUSS bei t=%.2f" % t)
		if t >= next_log:
			next_log = t + 0.5
			var to: Vector3 = target.center_world() - cat.position
			var head: Vector3 = cat._model_heading()
			var ang: float = rad_to_deg(wrapf(atan2(to.x, to.z) - atan2(head.x, head.z), -PI, PI))
			print("t=%.1f crew=%d st=%d atk_b=%s dist=%.1f cd=%.2f winkel=%.0f pfad=%s fps=%d" % [t,
				cat.active_crew_count(), cat.state, cat.attack_building == target,
				Vector2(to.x, to.z).length(), cat._fire_cooldown, ang, cat._has_path(),
				Engine.get_frames_per_second()])
	print("Schuesse bei %s" % str(shots))
	Engine.time_scale = 1.0
	quit()
