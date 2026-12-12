extends SceneTree

## Probe (NOT part of the suite): braves walking to man a hut in a skirmish —
## state, distance to the door and the hut's room. Headless:
##   godot --headless -s res://tests/diag_hut_walkers.gd -- 240

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var until: float = float(args[0]) if args.size() > 0 else 240.0
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.skirmish(3)
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state, until)


func _run(game_state: Node, until: float) -> void:
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 40
	var next: float = 30.0
	while float(game_state.match_time) < until:
		await process_frame
		if float(game_state.match_time) >= next:
			next += 30.0
			_report(float(game_state.match_time))
	_report(float(game_state.match_time))
	quit()


func _report(t: float) -> void:
	var um = current_scene.get("_unit_manager")
	var nav: NavGrid = current_scene.get("_building_manager").nav_grid
	for u in um.units:
		if not is_instance_valid(u) or u.tribe_id != 0 or u.unit_kind() != &"brave":
			continue
		var g = u.garrison_target
		if g == null or not is_instance_valid(g) or u.garrison_housed:
			continue
		var hut: Building = g as Building
		var e: Vector3 = hut.entrance_world()
		print("t=%.0f brave %s state=%s reached=%s pos=%s door=%s d=%.2f crew=%d room=%s usable=%s cell_walk=%s door_walk=%s" % [
			t, u.get_instance_id(), Unit.State.keys()[u.state], u.garrison_reached,
			Vector2(u.position.x, u.position.z), Vector2(e.x, e.z),
			Vector2(u.position.x - e.x, u.position.z - e.z).length(),
			hut.crew.size() if "crew" in hut else -1, hut.has_crew_room(), hut.is_usable(),
			nav.is_cell_walkable(nav.world_to_cell(u.position)),
			nav.is_cell_walkable(hut.entrance_cell())])
		print("   hut cell=%s fp=%s orient=%d has_path=%s fail_until=%d now=%d" % [hut.cell, hut.footprint,
			hut.orientation, u._has_path(), u._combat_path_fail_until_ms, UnitManager.game_ms])
		print("   path idx=%d %s goal=%s ir=%.2f dc=%.2f" % [u._path_index, u._path, u._combat_goal, hut.interact_range(),
			Vector2(u.position.x - hut.center_world().x, u.position.z - hut.center_world().z).length()])
		var e2: Vector2i = hut.entrance_cell()
		var td: TerrainData = nav.terrain
		for dz in range(-2, 4):
			var row: String = "   z=%d " % (e2.y + dz)
			for dx in range(-3, 4):
				var c: Vector2i = e2 + Vector2i(dx, dz)
				row += "%s%5.2f " % ["W" if nav.is_cell_walkable(c) else ("B" if nav.is_cell_blocked_by_building(c) else "x"), td.cell_height(c)]
			print(row)
