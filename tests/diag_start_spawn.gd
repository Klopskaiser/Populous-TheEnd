extends SceneTree

## START SPAWN — the start of a map (user spec 2026-12-12), NOT part of the suite.
## Starts scenes/main.tscn and checks: the shaman is NOT there in the first frame
## but comes out of her reincarnation circle after Balance.SHAMAN_START_SPAWN_DELAY,
## and every start building stands on a level foundation with a walkable door.
##
## Run WITHOUT --headless for the stills (a window opens and closes itself):
##   godot --path . -s res://tests/diag_start_spawn.gd -- <mode> <output dir>
## <mode>: skirmish (default), survival, chamber. Stills: start_1_leer (before she
## comes), start_2_ebnen (while the ground is levelled), start_3_da (she stands).

var _out_dir: String = "user://start_spawn"
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "skirmish"
	if args.size() > 1:
		_out_dir = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var game_state: Node = root.get_node_or_null("GameState")
	match mode:
		"survival":
			game_state.match_config = MatchConfig.survival()
		"chamber":
			game_state.match_config = MatchConfig.start_mission()
		_:
			game_state.match_config = MatchConfig.skirmish(3)
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state, mode)


func _run(game_state: Node, mode: String) -> void:
	await _wait_game(game_state, 0.2)
	var main: Node = current_scene
	var bm: BuildingManager = main.get("_building_manager") as BuildingManager
	var sites: Array[ReincarnationSite] = []
	for b in bm.buildings:
		if b is ReincarnationSite:
			sites.append(b as ReincarnationSite)
	_look_at_site(main, sites)
	_expect(sites.size() > 0, "%s: %d reincarnation circles" % [mode, sites.size()])
	for s in sites:
		_expect(not s.tribe.shaman_alive(), "tribe %d: no shaman in the first frame" % s.tribe_id)
		_expect(s.respawn_pending, "tribe %d: the circle counts down (%.2f s left)"
			% [s.tribe_id, s.respawn_remaining()])
	_check_buildings(bm, mode)
	await _shot("start_1_leer")
	await _wait_game(game_state, Balance.SHAMAN_START_SPAWN_DELAY - 0.4)
	await _shot("start_2_ebnen")
	await _wait_game(game_state, Balance.SHAMAN_START_SPAWN_DELAY + 1.5)
	for s in sites:
		var sh: Unit = s.tribe.shaman
		_expect(s.tribe.shaman_alive(), "tribe %d: the shaman stands" % s.tribe_id)
		if sh != null:
			var d: float = Vector2(sh.position.x - s.center_world().x,
				sh.position.z - s.center_world().z).length()
			_expect(d < 8.0, "tribe %d: at her circle (%.1f m)" % [s.tribe_id, d])
	var shamans: int = 0
	for u in main.get("_unit_manager").units:
		if is_instance_valid(u) and u.unit_kind() == &"shaman" and u.state != Unit.State.DEAD:
			shamans += 1
	_expect(shamans == sites.size(), "%d shamans for %d circles" % [shamans, sites.size()])
	await _shot("start_3_da")
	print("START SPAWN %s: %s (%d Fehler), Bilder in %s" % [mode,
		"OK" if _failures == 0 else "FEHLER", _failures, ProjectSettings.globalize_path(_out_dir)])
	quit(0 if _failures == 0 else 1)


## Every finished building: level footprint, walkable door reachable from its rally point.
func _check_buildings(bm: BuildingManager, mode: String) -> void:
	var td: TerrainData = bm.terrain_data
	var nav: NavGrid = bm.nav_grid
	var count: int = 0
	for b in bm.buildings:
		if not is_instance_valid(b) or b.under_construction:
			continue
		count += 1
		var lo: float = INF
		var hi: float = -INF
		for vz in range(b.cell.y, b.cell.y + b.footprint.y + 1):
			for vx in range(b.cell.x, b.cell.x + b.footprint.x + 1):
				lo = minf(lo, td.vertex_height(vx, vz))
				hi = maxf(hi, td.vertex_height(vx, vz))
		var e: Vector2i = b.entrance_cell()
		var app: Vector2i = Building.approach_cell_for(nav, b.cell, b.footprint, b.orientation)
		_expect(hi - lo < 0.01 and app == e,
			"%s %s (Stamm %d): Fundament %.2f m, Eingang %s, Zugang %s"
			% [mode, b.display_name(), b.tribe_id, hi - lo, e, app])
	print("%s: %d Startgebäude geprüft" % [mode, count])


func _look_at_site(main: Node, sites: Array[ReincarnationSite]) -> void:
	var rig: Node3D = main.get_node_or_null("CameraRig") as Node3D
	if rig == null or sites.is_empty():
		return
	var p: Vector3 = sites[0].center_world()
	rig.global_position = Vector3(p.x, rig.global_position.y, p.z)


func _expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		_failures += 1


func _wait_game(game_state: Node, game_seconds: float) -> void:
	while float(game_state.match_time) < game_seconds:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
