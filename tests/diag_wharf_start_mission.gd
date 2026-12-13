extends SceneTree

## Diagnose (Nutzerbericht 2026-12-13): in der Startmission baut die besetzte
## Luftschiffwerft nichts. Startet die Startmission, besetzt die blaue Werft mit
## Technikern und protokolliert ihren Zustand.

const TECH_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")


func _initialize() -> void:
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.start_mission()
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 0.5:
		await process_frame
	Engine.time_scale = 8.0
	var main: Node = current_scene
	var bm: BuildingManager = main.get("_building_manager") as BuildingManager
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	var tc: TribeCommands = main.get("_tribe_commands") as TribeCommands
	var wharf: AirshipWharf = null
	for b in bm.buildings:
		if b is AirshipWharf and b.tribe_id == 0:
			wharf = b
	var tribe: Tribe = wharf.tribe
	print("Werft bei %s, Fahrzeuge: Luftschiff %d/%d (an %s), Bolzenwerfer %d/%d (an %s)" % [
		wharf.center_world(), tribe.owned_vehicle_count(&"airship"), tribe.vehicle_cap(&"airship"),
		tribe.produces(&"airship"), tribe.owned_vehicle_count(&"flak"), tribe.vehicle_cap(&"flak"),
		tribe.produces(&"flak")])
	var techs: Array[Unit] = []
	for k in range(4):
		techs.append(um.spawn_unit(TECH_SCENE, 0, wharf.edge_spawn_position() + Vector3(k, 0, 2)))
	tc.order_workshop(techs, wharf)
	var t_end: float = float(game_state.match_time) + 150.0
	var next_log: float = 0.0
	while float(game_state.match_time) < t_end:
		await process_frame
		if float(game_state.match_time) >= next_log:
			next_log = float(game_state.match_time) + 10.0
			var ts: String = ""
			for t in techs:
				if is_instance_valid(t):
					var foe: Unit = null
					var fd: float = INF
					for u in um.units:
						if is_instance_valid(u) and u.tribe_id == 1 and u.state != Unit.State.DEAD \
								and u.is_targetable():
							var d: float = u.position.distance_to(t.position)
							if d < fd:
								fd = d
								foe = u
					var tower_d: float = INF
					for b in bm.buildings:
						if b is Watchtower and b.tribe_id == 1:
							tower_d = minf(tower_d, b.center_world().distance_to(t.position))
					ts += " [st=%d job=%s in=%s hp=%d pos=(%.0f,%.0f) feind=%s %.0fm turm %.0fm]" % [t.state,
						t.job == wharf, t.workshop_inside, t.health, t.position.x, t.position.z,
						foe.unit_kind() if foe != null else "-", fd, tower_d]
			print("t=%.0f occ=%d inside=%d stock=%d/%d prod=%s active=%s work=%.0f/%.0f wants=%s stalled=%s paused=%s exit_blocked=%s cap=%s%s" % [
				float(game_state.match_time), wharf.occupants.size(), wharf.inside_count(),
				wharf.stock_wood(), wharf.stock_target(), wharf.current_product, wharf.production_active,
				wharf.work_done, wharf.work_per_product(), wharf.wants_more_stock_wood(),
				wharf.wood_stalled, wharf.paused, wharf.exit_blocked(), wharf.product_cap_reached(), ts])
	Engine.time_scale = 1.0
	quit()
