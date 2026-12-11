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
##   partie_1_start      the base at the start: totem, clock "Opfer in 4:00"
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
	Engine.time_scale = TIME_LAPSE
	Engine.max_physics_steps_per_frame = 40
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
