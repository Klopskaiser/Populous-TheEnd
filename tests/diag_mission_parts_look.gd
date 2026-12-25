extends SceneTree

## DIE BAUSTEINE VON I.6 IM SPIEL (2026-12-24), NICHT Teil der Suite. Ohne --headless:
##
##   godot --path . -s res://tests/diag_mission_parts_look.gd -- <Ordner> woelfin|harpie|reh
##
##   woelfin  sie ist weg: Bild und Zauberknopf in der Leiste, die Uhr laeuft
##   harpie   Gefecht in der Mulde nach ihrem Zaubertakt, dann Niederlage und Flug nach Hause
##   reh      die Woelfin folgt dem Reh aus der Mulde zum Totem

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")

var _out: String = "user://bausteine"
var _what: String = "reh"
var _part: RefCounted = null
var _seconds: float = 0.0
var _d: MissionDirector = null
var _rig = null
var _cost: PackedInt32Array = PackedInt32Array()   # tick() des Bausteins, Mikrosekunden


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_what = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	root.get_node("GameState").match_config = MatchConfig.mission(MissionCatalog.WOLF_6)
	CampaignProgress.path = "user://campaign_diag.cfg"
	CampaignProgress.reset_cache()
	change_scene_to_file("res://scenes/main.tscn")
	physics_frame.connect(_tick)
	_run()


func _tick() -> void:
	var delta: float = Engine.time_scale / Engine.physics_ticks_per_second
	_seconds += delta
	if _part != null:
		var from: int = Time.get_ticks_usec()
		_part.tick(delta)
		_cost.append(Time.get_ticks_usec() - from)


func _run() -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	_d = current_scene.get_node("MissionDirector")
	_rig = current_scene.get("_camera_rig")
	_rig.edge_scroll_enabled = false
	await _wait(1.0)
	match _what:
		"woelfin":
			await _wolf()
		"harpie":
			await _harpy()
		_:
			await _deer()
	if not _cost.is_empty():
		_cost.sort()
		print("  tick(): Mitte %d us, 99 %% %d us, laengster %d us" % [_cost[_cost.size() / 2], _cost[_cost.size() * 99 / 100], _cost[-1]])
	quit()


func _wolf() -> void:
	await _shot("woelfin_da")
	_d.send_shaman_away("Studiert die Steine", 200.0)
	await _wait(1.0)
	await _shot("woelfin_weg")
	_d.call_shaman_back(_d.cell_pos(_d.mission.sites["landing"]))
	await _wait(1.0)
	await _shot("woelfin_zurueck")


func _harpy() -> void:
	var sites: Dictionary = _d.mission.sites
	var hollow: Vector2i = sites["hollow"]
	for u: Unit in _d.player.units.duplicate():
		if u.in_world:
			_d.bring_back(u, _d.cell_pos(hollow + Vector2i(_d.player.units.find(u) % 6, _d.player.units.find(u) / 6)))
	var from: Vector2i = hollow + Vector2i(((Vector2(sites["line"] - hollow)).normalized() * 34.0).round())
	var army: Array[Unit] = _d.spawn_group(WARRIOR_SCENE, 1, from, 14) + _d.spawn_group(FIREWARRIOR_SCENE, 1, from, 8)
	var s: Shaman = _d.spawn(SHAMAN_SCENE, 1, from + Vector2i(((Vector2(from - hollow)).normalized() * 10.0).round())) as Shaman
	var harpy: MissionShaman = MissionShaman.new(_d, s, _d.cell_pos(sites["gate"]))
	harpy.beaten.connect(func() -> void: print("  %.1f s: geschlagen" % _seconds))
	harpy.got_home.connect(func() -> void: print("  %.1f s: zu Hause" % _seconds))
	harpy.post = _d.cell_pos(hollow + Vector2i((Vector2(from - hollow).normalized() * 16.0).round()))
	harpy.fight()
	_part = harpy
	_d.commands.order_move(army, _d.cell_pos(hollow), false, true)
	var start: float = _seconds
	var told: Dictionary = {}
	for i in range(24):
		await _wait(1.0)
		_rig.set_view(s.position.lerp(_d.cell_pos(hollow), 0.4), 34.0)
		if harpy.casts != told:
			told = harpy.casts.duplicate()
			print("  %.1f s: %s, Leben %d" % [_seconds - start, told, s.health])
		if i == 22:
			print("  Bilder/s im Gefecht %d" % Engine.get_frames_per_second())
		if i % 8 == 3:
			await _shot("harpie_kampf_%02d" % (i + 1))
	if not s.at_mercy:
		s.take_damage(999999)
	_rig.set_view(s.position, 26.0)
	await _wait(0.8)
	await _shot("harpie_kniet")
	for i in range(3):
		await _wait(1.6)
		_rig.set_view(s.position, 34.0)
		await _shot("harpie_flug_%d" % i)
	var begin: float = _seconds
	Engine.time_scale = 4.0
	while harpy.mode != MissionShaman.Mode.HOME and _seconds - begin < 150.0:
		await process_frame
	Engine.time_scale = 1.0
	print("  Flug %.0f s, Modus %d" % [_seconds - begin, harpy.mode])


func _deer() -> void:
	var sites: Dictionary = _d.mission.sites
	var s: Unit = _d.shaman()
	_d.bring_back(s, _d.cell_pos(sites["hollow"]))
	_rig.set_view(s.position, 40.0)
	await _wait(1.0)
	var before: int = Time.get_ticks_usec()
	var guide: MissionGuide = MissionGuide.create(_d, Animal.Kind.DEER, _d.cell_pos(sites["totem"]), 14.0)
	print("  Weg %.0f m, angelegt in %.1f ms" % [guide.length, (Time.get_ticks_usec() - before) / 1000.0])
	_part = guide
	var there: Array[float] = []
	var start: float = _seconds
	guide.arrived.connect(func() -> void: there.append(_seconds - start))
	_rig.set_view(guide.animal.position.lerp(s.position, 0.5), 22.0)
	await _wait(1.2)
	await _shot("reh_wartet")
	_d.commands.order_move([s] as Array[Unit], _d.cell_pos(sites["totem"]))
	for i in range(60):
		await _wait(1.0)
		_rig.set_view(guide.animal.position.lerp(s.position, 0.5), 26.0)
		if i in [1, 3, 6, 10, 16, 24, 32]:
			await _shot("reh_lauf_%02d" % i)
			print("  %d s: Reh %.0f m, Woelfin %.0f m, Bilder/s %d" % [i, guide.ahead, guide.behind, Engine.get_frames_per_second()])
		if not there.is_empty():
			break
	await _wait(0.6)
	await _shot("reh_da")
	print("  angekommen: %s" % [there])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
