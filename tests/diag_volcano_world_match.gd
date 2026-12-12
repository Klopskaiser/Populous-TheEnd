extends SceneTree

## VOLCANO WORLD MATCH — the real game on the map "Vulkanwelt" as PNG stills (NOT
## part of the suite). Starts scenes/main.tscn as a skirmish against three AIs and
## lets the player's clock run out, so the totem's display, the unrest and a volcano
## near the base are on screen.
##
## Needs a real renderer, so run it WITHOUT --headless (takes about half a minute):
##   godot --path . -s res://tests/diag_volcano_world_match.gd -- <output dir>
## Without an output dir the stills land in user://volcano_world_match/.
##
## Stills:
##   partie_1_start      the base at the start, clock "Opfer in 4:00"
##   partie_1b_totem     the player's totem at the edge of the ash plain (2026-12-12)
##   partie_1c_mitte     the same spot shortly after the middle's first eruption
##   partie_2_warnung    the last minute before the time is up
##   partie_3_unruhe     the unrest: the display, and a volcano near the base

const TIME_LAPSE: float = 10.0

var _out_dir: String = "user://volcano_world_match"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var game_state: Node = root.get_node_or_null("GameState")
	if game_state == null:
		push_error("GameState autoload missing")
		quit(1)
		return
	game_state.match_config = MatchConfig.skirmish(3, MapGenerator.VOLCANO_WORLD)
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	await _wait_game(game_state, 2.0)
	await _shot("partie_1_start")
	# Since 2026-12-12 the totem stands at the edge of the restless middle: look at it,
	# at the start and when the middle breaks out for the first time.
	var rig0: Node3D = current_scene.get_node_or_null("CameraRig") as Node3D
	var home: Vector3 = rig0.global_position if rig0 != null else Vector3.ZERO
	var totem = null
	for b in current_scene.get("_building_manager").buildings:
		if b is Totem and b.tribe_id == 0:
			totem = b
	if totem != null and rig0 != null:
		var at: Vector3 = totem.center_world()
		rig0.global_position = Vector3(at.x, rig0.global_position.y, at.z)
		await process_frame
		await _shot("partie_1b_totem")
	Engine.time_scale = TIME_LAPSE
	Engine.max_physics_steps_per_frame = 40
	if totem != null and rig0 != null:
		await _wait_game(game_state, Balance.TOTEM_CENTER_FIRST_DELAY + 5.0)
		Engine.time_scale = 1.0
		await _shot("partie_1c_mitte")
		rig0.global_position = home
		Engine.time_scale = TIME_LAPSE
	await _wait_game(game_state, Balance.TOTEM_CALM_TIME - 20.0)
	Engine.time_scale = 1.0
	await _shot("partie_2_warnung")
	Engine.time_scale = TIME_LAPSE
	# Two volcanoes into the unrest; the second is still growing or flowing.
	await _wait_game(game_state, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_FIRST_DELAY
		+ Balance.TOTEM_UNREST_INTERVAL + 8.0)
	Engine.time_scale = 1.0
	# Look at the newest mountain: the last VolcanoZone on the projectile list.
	var zone: Node3D = null
	for node in current_scene.find_children("*", "Node3D", true, false):
		if node is VolcanoZone:
			zone = node
	var rig: Node3D = current_scene.get_node_or_null("CameraRig") as Node3D
	if zone != null and rig != null:
		rig.global_position = Vector3(zone.global_position.x, rig.global_position.y,
			zone.global_position.z)
	await process_frame
	await process_frame
	await _shot("partie_3_unruhe")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Waits until the match clock shows `game_seconds`.
func _wait_game(game_state: Node, game_seconds: float) -> void:
	while float(game_state.match_time) < game_seconds:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
