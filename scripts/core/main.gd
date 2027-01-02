extends Node3D

## Root of the main scene. Creates the TerrainData (fixed seed), builds the
## Terrain, creates the NavGrid, positions the camera over the island and
## spawns the starting units. Must be headless-robust: no viewport-texture
## access in _ready().

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const TOTEM_SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FIREWARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const REINFORCED_WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
## Armbrust-Flak (test unit 2026-12-11): not buildable yet, placed by the start
## mission and the debug battle only.
const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const STEAM_TANK_CANNON_SCENE: PackedScene = preload("res://scenes/units/steam_tank_cannon.tscn")
## The fire-ram workshop is retired (2026-12-11): the start mission places a
## training hall in its spot instead (technicians for the wharf).
const TRAINING_HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const AIRSHIP_WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const START_BRAVES: int = 20
const TREE_COUNT: int = 60

## Startmission = Debug-Testkammer (user request): blue on the west side with
## one building of each kind, one vehicle of each kind and this many braves;
## red on the east side with one building of each kind but THREE fully manned
## watchtowers (since 2026-12-28 two of them reinforced), two fully manned vehicles of
## each kind (firewarrior/preacher crews) and this many warriors/firewarriors/preachers — the red BUILDINGS
## face the player, everything else sits behind them. No AI: a static range.
const CHAMBER_BRAVES: int = 100
const CHAMBER_RED_ARMY: int = 100
## The golem survival starts with grown golems (_spawn_grown_golem). The start mission had two of
## its own (30 m south of the blue base since 2026-11-17, a full-grown one north-east since
## 2026-11-19); removed on user request 2026-12-10 ("entferne die beiden golems am start").
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
## Golem overdrive (user trial 2026-12-10): how far the camera may zoom out so a 1-km golem fits.
const OVERDRIVE_CAMERA_MAX_BOOM: float = 2500.0
## The extra zoom exists only while a golem in the overdrive is taller than 80 m (user spec
## 2026-12-15); checked this often (seconds).
const OVERDRIVE_ZOOM_CHECK_INTERVAL: float = 0.5

## Phase 8.1 (Stufe A): route unit path requests through the off-main-thread
## PathWorker. Set to false for an A/B comparison or as an emergency fallback to
## the fully synchronous (pre-8.1) behaviour. Disabled with a single core.
const USE_PATH_WORKER: bool = true

## Skirmish (phase 7): base anchors sit evenly spaced on this circle around
## the island centre (cells) — 2 players = opposite sides, 3 = triangle,
## 4 = quadrants.
const SKIRMISH_BASE_RADIUS: float = 26.0
## Every skirmish base is guaranteed this many trees within reach, so all
## start positions can build (wood is delivered physically). A full base
## needs ~65 wood (3 huts + 3 training camps); big trees now yield 4 each
## (phase 7d) and regrow, so 12 covers it with margin.
const SKIRMISH_BASE_TREES: int = 12
const SKIRMISH_TREE_RADIUS: float = 20.0

## Stress test (key F9): spawns this many braves TOTAL per press (split over
## the tribes), staggered over frames so the spawn itself does not hitch.
## Phase-8 targets: one press = 2000 units, three presses = 6000 (needs a
## 4-player skirmish — the 1500-per-tribe hard cap still applies).
const STRESS_BATCH_TOTAL: int = 2000
const STRESS_SPAWNS_PER_FRAME: int = 40

## Debug battle (pause-menu "Debugschlacht"): two armies of this size meet in
## the middle of the island. Blue (tribe 0) stays player-controllable.
const DEBUG_ARMY_SIZE: int = 800
## Share of warriors per army; the rest are firewarriors (spawned in the back
## rows, since the outer spawn rings fill last).
const DEBUG_WARRIOR_SHARE: float = 0.7
## Army anchor offset from the island centre (cells, along x).
const DEBUG_ARMY_OFFSET: int = 26
## Extra reinforcements per side: fully crewed vehicles + foot units, spawned
## in each army's rear so they march in behind the main line.
const DEBUG_EXTRA_ARMY: int = 100      # additional foot units per side
const DEBUG_ZEPPELINS: int = 3
const DEBUG_CATAPULTS: int = 2
const DEBUG_FIRERAMS: int = 4
const DEBUG_FLAKS: int = 2
## One steam tank (cannon) per side, crewed by its four technicians (user request 2026-12-21).
const DEBUG_STEAM_TANKS: int = 1
## Neutral animals in the debug battle (user request 2026-12-21): DEBUG_ANIMALS in herds
## between the two fronts, in the rectangle centre ± DEBUG_ANIMAL_AREA (x across, z along
## the front; the 800-strong armies reach to about 10 m from the centre).
const DEBUG_ANIMALS: int = 40
const DEBUG_ANIMAL_AREA: Vector2 = Vector2(9.0, 28.0)
const DEBUG_REAR_OFFSET: int = 14      # cells behind the army anchor (rear direction)
## Technicians in the debug battle (user request 2026-09-09): HALF the ground
## vehicles per side run on an all-technician crew, so a boosted catapult/ram
## stands right next to an identical plain one and the difference is visible in
## the same battle. Exactly ONE zeppelin per side carries 3 technicians and
## 3 firewarriors — two strength stacks for everyone aboard (1.5^2 = 2.25x
## fireball damage) plus hull repair.
const DEBUG_TECH_ZEPPELINS: int = 1
const DEBUG_ZEPPELIN_TECHS: int = 3

## Stress-test match (main-menu "Stresstest", phase 8.2 follow-up): four full
## armies (tribe 0 stays player-controllable, the other three are scripted —
## no AIController) idle briefly, then all attack-move at the island centre
## while their shamans keep casting. A sandbox like the debug battle: no
## bases, no win tracking.
const STRESS_MATCH_ARMY: int = 1000
const STRESS_MATCH_WARRIOR_SHARE: float = 0.6
const STRESS_MATCH_FW_SHARE: float = 0.3     # the rest are preachers
const STRESS_MATCH_SIEGE: int = 6            # crewed catapults per army
const STRESS_MATCH_SIEGE_CREW: int = 3
## Army anchor offset from the island centre (cells).
const STRESS_MATCH_OFFSET: int = 30
## Idle time before the armies march.
const STRESS_MATCH_IDLE_DELAY: float = 5.0
## One cast per tribe every this many seconds, cycling through the list; the
## charge is refilled before each cast — sustained spell load is the point.
const STRESS_MATCH_CAST_INTERVAL: float = 5.0
const STRESS_MATCH_SPELLS: Array[StringName] = [
	&"tornado", &"earthquake", &"swarm", &"firestorm"]

## Survival ("Überleben", wave logic in SurvivalMode): the player's small base
## sits on the map centre. Wish cells of its huts relative to the base anchor
## (the first Balance.SURVIVAL_START_HUTS are used; _find_plot searches rings
## around each) and of the free braves.
const SURVIVAL_HUT_OFFSETS: Array[Vector2i] = [
	Vector2i(-10, -5), Vector2i(7, -9), Vector2i(8, 5), Vector2i(-9, 7)]
const SURVIVAL_BRAVE_OFFSET: Vector2i = Vector2i(0, 6)

## Time-lapse steps for manual testing (key F10 cycles through them). The
## engine simulates as many physics steps per frame as the CPU allows — at
## 100x the game time effectively runs ~10-30x (CPU-capped, display gets
## choppy), which skips the AI build-up phase in seconds.
const TIME_SCALE_STEPS: Array[float] = [1.0, 10.0, 100.0]

## Debug: spawn a small marker at the terrain raycast hit on left-click, to
## verify the HeightMapShape3D offset (marker must sit exactly under the cursor).
@export var debug_click_marker: bool = false

@onready var _terrain: Terrain = $Terrain
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _unit_manager: UnitManager = $UnitManager
@onready var _unit_renderer: UnitRenderer = $UnitRenderer
@onready var _building_manager: BuildingManager = $BuildingManager
@onready var _tree_manager: TreeManager = $TreeManager
@onready var _wood_pile_manager: WoodPileManager = $WoodPileManager
@onready var _tribe_commands: TribeCommands = $TribeCommands
@onready var _selection: SelectionManager = $UI/SelectionManager
@onready var _sidebar: Sidebar = $UI/Sidebar
@onready var _build_menu: BuildMenu = $UI/BuildMenu
@onready var _spell_targeting: SpellTargeting = $UI/SpellTargeting
@onready var _route_visualizer: RouteVisualizer = $RouteVisualizer
@onready var _ring_renderer: SelectionRingRenderer = $SelectionRingRenderer
@onready var _end_screen: EndScreen = $UI/EndScreen

var _marker: MeshInstance3D = null
var _stress_pending: Array[int] = []   # tribe ids of queued stress spawns
var _stress_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time_scale_index: int = 0
# Stress-test match driver state (see STRESS_MATCH_* constants).
var _stress_match: bool = false
var _stress_match_marched: bool = false
var _stress_match_timer: float = 0.0
var _stress_cast_timer: float = 0.0
var _stress_spell_index: int = 0
## The main menu's background battle (MatchConfig.Mode.MENU_BATTLE, user spec
## 2026-12-12): no HUD, no input, orbiting camera, silent; MenuBattle drives it.
var _menu_mode: bool = false
## Fog of war of this match (always present; disabled outside skirmish).
var _fog: FogOfWar = null
## Weather of this match (always present, sunny without any; 2026-12-23).
var _weather: Weather = null
## Neutral animals of the world (2026-12-21); null on maps without (WorldLook.animal_density).
var _animals: AnimalManager = null
## Units of a save in its order, until the animals are there too (GameSnapshot.restore_hunts).
var _restored_units: Array = []
var _status_fx: StatusFxRenderer = null


func _ready() -> void:
	# Every match starts in real time (the time-lapse is per-session global);
	# the catch-up cap returns to the project default (see _cycle_time_scale).
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 2

	# A save game to restore (2026-11-23): its match configuration replaces the
	# menu's, its world replaces the generated setup below.
	var pending: Dictionary = GameState.take_pending_load()
	var loading: bool = not pending.is_empty()
	if loading:
		GameState.match_config = MatchConfig.from_dict(pending.get("match_config", {}))

	# Match configuration (set by the main menu); direct scene starts (tests,
	# headless checks) fall back to the start mission — today's behaviour.
	var config: MatchConfig = GameState.match_config
	if config == null:
		config = MatchConfig.start_mission()
		GameState.match_config = config
	GameState.stop_win_tracking()
	_menu_mode = config.mode == MatchConfig.Mode.MENU_BATTLE
	# Silent behind the menu, and every real match switches the world sound back on.
	AudioManager.world_muted = _menu_mode
	GameState.match_time = 0.0

	# Map (phase 7i): skirmish uses the chosen map; other modes use the default
	# island. The map decides the grid size (128 or 256) and its heightmap.
	var map_id: String = config.map_id if config.mode == MatchConfig.Mode.SKIRMISH \
		or config.mode == MatchConfig.Mode.SURVIVAL \
		or config.mode == MatchConfig.Mode.MISSION else MapGenerator.DEFAULT_MAP
	GameState.map_id = map_id
	var td: TerrainData = MapGenerator.create_terrain(map_id, GameState.ISLAND_SEED)
	if loading:
		GameSnapshot.apply_terrain(td, pending)   # every deformation of the saved match
	GameState.terrain_data = td
	GameState.terrain = _terrain

	# The map's own look (2026-12-10): sea colours before the terrain is built, the
	# sky on every start (its material is shared by all matches of the session).
	var look: WorldLook = WorldLook.for_map(map_id)
	_terrain.look = look
	_terrain.build(td)
	var world_env: WorldEnvironment = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		look.apply_sky(world_env.environment.sky.sky_material as ShaderMaterial)

	var nav: NavGrid = NavGrid.new(td)
	GameState.nav_grid = nav

	# Phase 8.1: spin up the off-thread path worker seeded from the freshly built
	# grid, then wire it into NavGrid (delta mirror) and UnitManager (async
	# solve). Needs >1 core; UnitManager._exit_tree joins the thread on teardown.
	if USE_PATH_WORKER and OS.get_processor_count() > 1:
		var worker: PathWorker = PathWorker.new(
			Rect2i(0, 0, td.size, td.size),
			Vector2(TerrainData.CELL_SIZE, TerrainData.CELL_SIZE),
			AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES,
			nav.solid_snapshot(), td.size)
		nav.path_worker = worker
		_unit_manager.path_worker = worker

	# Tribes: 0 = player (blue), rest = AI — identical instances.
	var tribes: Array[Tribe] = []
	for i in range(config.tribe_count()):
		tribes.append(Tribe.new(i, Unit.TRIBE_COLORS[i]))
	GameState.tribes = tribes
	_stress_rng.seed = GameState.ISLAND_SEED

	_unit_manager.setup(td, nav, tribes, _tree_manager, _wood_pile_manager)
	_unit_manager.unit_renderer = _unit_renderer
	_unit_manager.building_manager = _building_manager   # siege building scan (7f)
	_building_manager.setup(td, nav, _unit_manager, _wood_pile_manager)
	_tree_manager.setup(td, nav)
	if map_id in MapGenerator.map_ids():
		_tree_manager.set_max_trees(MapGenerator.max_trees(map_id))
		# Ferns without a parent, new match or loaded one (2026-12-28).
		if config.mode == MatchConfig.Mode.SKIRMISH or config.mode == MatchConfig.Mode.SURVIVAL:
			_tree_manager.fern_ground = MapFlora.fern_ground(map_id, td, GameState.ISLAND_SEED)
	_wood_pile_manager.setup(td)
	_tribe_commands.setup(nav, _building_manager, _unit_manager, _tree_manager)
	# Phase 6: spell world access + one spell set (own charges) per tribe.
	var spell_ctx: SpellContext = SpellContext.new()
	spell_ctx.terrain_data = td
	spell_ctx.nav_grid = nav
	spell_ctx.unit_manager = _unit_manager
	spell_ctx.building_manager = _building_manager
	spell_ctx.tree_manager = _tree_manager
	spell_ctx.wood_pile_manager = _wood_pile_manager
	_tribe_commands.spell_context = spell_ctx
	_building_manager.spell_context = spell_ctx   # the reincarnation circle levels its surroundings (2026-12-06)
	# Göttervision (2026-12-22) only works in the fog of war: without it no tribe gets it.
	var fog_on: bool = config.fog_of_war and not _menu_mode
	for tribe in tribes:
		# Every tribe gets the full set — since 2026-11-21 the AI too (user spec: it summons
		# all three golems itself, AIGolems); before, the demon and Genesis golems were the
		# human player's alone.
		var spell_set: Array[Spell] = Spell.create_player_set()
		if not fog_on:
			spell_set.assign(spell_set.filter(func(s: Spell) -> bool: return s.id != &"god_vision"))
		tribe.set_spells(spell_set)
		# Every spell begins with one stored charge — EXCEPT in skirmish, where
		# both sides start with empty charges and must build mana up first.
		if config.mode != MatchConfig.Mode.SKIRMISH:
			for spell in tribe.spells:
				spell.charges = 1
	# Fog of war (user spec 2026-12-20): per-tribe sight, on in skirmish only.
	_fog = FogOfWar.new()
	_fog.name = "FogOfWar"
	add_child(_fog)
	_fog.player_tribe = GameState.PLAYER_TRIBE
	_fog.setup(td.size, tribes, _unit_manager, _building_manager,
		config.fog_of_war and not _menu_mode)
	FogOfWar.active = _fog
	spell_ctx.fog = _fog   # Göttervision (2026-12-22)
	_setup_weather(config, pending, spell_ctx, look)
	_selection.setup(_unit_manager, _tribe_commands, _build_menu, _spell_targeting,
		_building_manager)
	_ring_renderer.setup(_selection)
	_build_menu.setup(_tribe_commands, nav, self, tribes[GameState.PLAYER_TRIBE],
		_selection)
	_spell_targeting.setup(_tribe_commands, tribes[GameState.PLAYER_TRIBE], self,
		_build_menu, _selection)
	_sidebar.setup(tribes, GameState.PLAYER_TRIBE, _unit_manager, _building_manager,
		_tree_manager, _wood_pile_manager, _tribe_commands, _build_menu, _selection,
		_camera_rig, td, _spell_targeting)
	_route_visualizer.setup(_selection, td)

	# Phase 5d overlays/audio (created in code — no scene entries needed).
	var stars: StarsRenderer = StarsRenderer.new()
	stars.name = "StarsRenderer"
	add_child(stars)
	stars.setup(_unit_manager)
	# Persistent status overlays (panic/burning/injured) + their loop sounds.
	var status_fx: StatusFxRenderer = StatusFxRenderer.new()
	status_fx.name = "StatusFxRenderer"
	add_child(status_fx)
	status_fx.setup(_unit_manager, _tree_manager)
	_status_fx = status_fx
	# Splash rings over everything sinking in the sea (phase 10a).
	var water_fx: WaterFxRenderer = WaterFxRenderer.new()
	water_fx.name = "WaterFxRenderer"
	add_child(water_fx)
	water_fx.setup(_unit_manager, _building_manager)
	# Ground decoration (2026-12-11): grass tufts and stones, look only. Headless
	# runs (tests, benchmarks) have nothing to look at and skip it.
	if DisplayServer.get_name() != "headless":
		var decor: GroundDecor = GroundDecor.new()
		decor.name = "GroundDecor"
		decor.fern_density = look.fern_density
		decor.mushroom_density = look.mushroom_density
		decor.mushroom_zones = look.mushroom_zones
		decor.ground_tint = look.ground_tint
		decor.ground_tint_strength = look.ground_tint_strength
		add_child(decor)
		decor.setup(td, _terrain, _building_manager, GameState.ISLAND_SEED)
	# Fog of war on screen (2026-12-20): darkening, hiding enemies and effects, ghosts.
	if DisplayServer.get_name() != "headless" and _fog.enabled:
		var fog_view: FogView = FogView.new()
		fog_view.name = "FogView"
		add_child(fog_view)
		fog_view.setup(_fog, _unit_manager, _building_manager)
	# Range rings for ranged units, toggled with G (phase 7f).
	var ranges: RangeRenderer = RangeRenderer.new()
	ranges.name = "RangeRenderer"
	add_child(ranges)
	ranges.setup(_unit_manager, GameState.PLAYER_TRIBE, td)
	# White confirmation rings around trees a fell order just accepted (10e).
	var tree_marks: TreeMarkRenderer = TreeMarkRenderer.new()
	tree_marks.name = "TreeMarkRenderer"
	add_child(tree_marks)
	_selection.tree_mark = tree_marks
	if _menu_mode:
		# Behind the menu: no HUD, no cursor of its own (the menu has one), no
		# combat sounds. The UI nodes are set up (Main relies on them) but neither
		# drawn, processed nor fed with input.
		$UI.visible = false
		$UI.process_mode = Node.PROCESS_MODE_DISABLED
		# Sidebar normally runs even during pause. Inherit the disabled UI here
		# so its Esc handler cannot pause the whole menu.
		_sidebar.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		var combat_audio: CombatAudio = CombatAudio.new()
		combat_audio.name = "CombatAudio"
		add_child(combat_audio)
		# FPS counter (phase 8), toggled via the main-menu options (persisted).
		var fps_overlay: FpsOverlay = FpsOverlay.new()
		fps_overlay.name = "FpsOverlay"
		$UI.add_child(fps_overlay)
		# Selected-unit counter following the mouse cursor.
		var cursor_count: CursorCountLabel = CursorCountLabel.new()
		cursor_count.name = "CursorCountLabel"
		$UI.add_child(cursor_count)
		cursor_count.setup(_selection)
		# The animated bolt cursor with the order badge (user spec 2026-12-12).
		var cursor: GameCursor = GameCursor.new()
		cursor.name = "GameCursor"
		cursor.badge_source = func() -> int:
			return _selection.cursor_badge(_selection.get_viewport().get_mouse_position()) \
				if is_instance_valid(_selection) else GameCursor.Badge.NONE
		add_child(cursor)

	# Terrain deformations (foundation flattening, later Landbridge) rebuild
	# the affected mesh chunks + collision here.
	Events.terrain_deformed.connect(_terrain.apply_deformation)
	# Golem overdrive (2026-12-10): at 1 km the world breaks apart and the match ends in a draw.
	Events.golem_overdrive_complete.connect(_on_golem_overdrive_complete)

	# End screen (phase 7): shows Sieg/Niederlage once the match is decided.
	GameState.match_ended.connect(_end_screen.show_result)
	GameState.tribe_defeated.connect(func(id: int) -> void:
		print("Stamm %d ist besiegt" % id))
	GameState.match_ended.connect(func(id: int) -> void:
		print("Match beendet — Sieger: Stamm %d" % id))

	var map_center: Vector2i = TerrainData.center_cell(td)
	var camera_anchor: Vector2i = map_center
	# Scale the wild-tree count with the map area (144 -> TREE_COUNT, 288 -> 4x),
	# plus the small-map wood bonus (10h): on the small maps the bases sit close
	# together, so each tribe has far less forest to itself.
	# FLOAT division against the STANDARD MAP (phase 10j), not integer division
	# against TerrainData.SIZE: the disc areas of 144/288 match the old 128/256
	# squares, so this reproduces exactly the previous counts (72/4 and 240/12).
	# Integer division against 128 would have handed the large maps 5x.
	var wood_bonus: float = 1.0
	if td.size <= Balance.SMALL_MAP_MAX_SIZE:
		wood_bonus = Balance.SMALL_MAP_WOOD_BONUS
	var area_factor: float = float(td.size * td.size) \
		/ float(MapGenerator.STANDARD_SIZE * MapGenerator.STANDARD_SIZE)
	var tree_count: int = int(round(float(TREE_COUNT) * area_factor * wood_bonus))
	if loading:
		# The saved match brings its own trees, bases, units and scenario.
		camera_anchor = _setup_from_save(pending, tribes, nav)
		_camera_rig.global_position = nav.cell_to_world(camera_anchor)
		if pending.has("camera"):
			_camera_rig.load_view(pending["camera"])
		_setup_animals(look, td, nav, pending)
		_check_roundtrip_after_load()
		_setup_endscreen_shot()
		return
	if not _menu_mode:
		_setup_roundtrip_hook()
		_setup_endscreen_shot()
	_tree_manager.spawn_trees(tree_count, GameState.ISLAND_SEED)
	# Pure leaf/bamboo groves on grass — same area scaling AND the same bonus, so the
	# tree-type ratio does not shift; deterministic because spawn_groves reuses the
	# _rng seeded by spawn_trees.
	_tree_manager.spawn_groves(int(round(
		float(Balance.TREE_GROVES_PER_STANDARD_MAP) * area_factor * wood_bonus)))
	# Palm groups on the beach (2026-12-11), scaled the same way.
	_tree_manager.spawn_palm_groves(int(round(
		float(Balance.TREE_PALM_GROVES_PER_STANDARD_MAP) * area_factor * wood_bonus)))
	# Every shaman is one of the four (user spec 2026-12-12), in every mode: set
	# BEFORE the setup, so she appears as what she is.
	_assign_shamans(config, tribes)
	match config.mode:
		MatchConfig.Mode.DEBUG_BATTLE:
			# Sandbox: two armies clashing, no bases and no win tracking.
			_setup_debug_battle(nav)
		MatchConfig.Mode.STRESS_TEST:
			# Sandbox: four full armies + catapults + spell barrage.
			camera_anchor = _setup_stress_match(nav)
		MatchConfig.Mode.VEHICLE_BATTLE:
			# Sandbox: five technician-crewed vehicles of one kind against an army.
			camera_anchor = _setup_vehicle_battle(config.vehicle_kind, nav)
		MatchConfig.Mode.MENU_BATTLE:
			# The main menu's background: an endless battle under an orbiting camera.
			camera_anchor = _setup_menu_battle(nav, spell_ctx)
		MatchConfig.Mode.START_MISSION:
			camera_anchor = _setup_test_chamber(tribes, nav)
			GameState.start_win_tracking()
		MatchConfig.Mode.SKIRMISH:
			camera_anchor = _setup_skirmish(tribes, nav)
			GameState.start_win_tracking()
			# Start knowledge (2026-12-20): the enemy reincarnation sites are known.
			_fog.reveal_start_sites()
		MatchConfig.Mode.SURVIVAL:
			# Tracking first: _setup_survival shields the wave tribe from it.
			GameState.start_win_tracking()
			if config.variant == MatchConfig.VARIANT_GOLEMS:
				camera_anchor = _setup_golem_survival(tribes, nav)
			else:
				camera_anchor = _setup_survival(tribes, nav)
		MatchConfig.Mode.MISSION:
			# Campaign mission (2026-12-20): tracking first, the director shields
			# the scripted tribes from it.
			GameState.start_win_tracking()
			camera_anchor = _setup_mission(config, tribes, nav)

	# Ferns and thorn thickets of the skirmish maps (2026-12-22): after the bases, so they
	# keep clear of them, and before the animals, which settle around what stands.
	if config.mode == MatchConfig.Mode.SKIRMISH or config.mode == MatchConfig.Mode.SURVIVAL:
		var bases: Array[Vector2i] = [map_center]   # survival: the village in the middle
		if config.mode == MatchConfig.Mode.SKIRMISH:
			bases = MapGenerator.spawn_anchors(td, map_id, config.tribe_count())
		var flora: Vector2i = MapFlora.plant(map_id, _tree_manager, bases, GameState.ISLAND_SEED)
		print("Unterwuchs: %d Farne, %d Dornbüsche" % [flora.x, flora.y])
	_fog.refresh_all()
	_setup_animals(look, td, nav)
	# Start the camera over the player's base (skirmish) or the island centre.
	_camera_rig.global_position = nav.cell_to_world(camera_anchor)


## Weather (user spec 2026-12-22, plans/10q_weather.md): the state always (rules, tests), its
## look only with a screen. A save brings the running weather along. Before the fog of war is
## first computed, whose sight depends on it.
func _setup_weather(config: MatchConfig, saved: Dictionary, spell_ctx: SpellContext,
		look: WorldLook) -> void:
	_weather = Weather.new()
	_weather.name = "Weather"
	add_child(_weather)
	Weather.active = _weather
	_weather.strike_ctx = spell_ctx
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	_weather.setup(config.effective_weather(), rng.randi(), config.mode == MatchConfig.Mode.SKIRMISH)
	if saved.has("weather"):
		_weather.load_state(saved["weather"])
	if config.effective_weather() != Weather.OFF or config.mode == MatchConfig.Mode.MISSION:
		_weather.effect_changed.connect(_on_weather_changed)
		if _weather.effect_kind != Weather.Kind.SUNNY and config.mode == MatchConfig.Mode.SKIRMISH:
			_on_weather_changed.call_deferred(_weather.effect_kind)
	if DisplayServer.get_name() != "headless":
		var view: WeatherView = WeatherView.new()
		view.name = "WeatherView"
		add_child(view)
		var td: TerrainData = GameState.terrain_data
		view.setup(_weather, $WorldEnvironment, $Sun,
			Vector2.ONE * float(td.size) * 0.5 * TerrainData.CELL_SIZE, td.rim_radius(), look)


## Tells the player what the new weather does, the moment its rules apply.
func _on_weather_changed(kind: Weather.Kind) -> void:
	print("Wetter: %s" % Weather.NAMES[kind])
	if kind == Weather.Kind.SUNNY:
		_notify("Es klart auf.")
	else:
		_notify("%s: %s." % [Weather.NAMES[kind], Weather.effect_text(kind)])


## Neutral animals (user spec 2026-12-21): as many herds as the world's look asks for,
## settled after the bases, so they keep clear of the buildings and units already there.
## Missions always (their world decides), skirmish with MatchConfig.animals (on by
## default, menu switch). Immigration only where the match asks for it
## (AnimalManager.immigration_wanted). A save brings its animals along (`saved`, GameSnapshot
## "animals"); one without settles them anew from the seed. Drawn only with a screen. The
## manager is there in every match, empty where no herds are wanted (animals_wanted): the
## spell Stampede brings its own animals (2026-12-22).
func _setup_animals(look: WorldLook, td: TerrainData, nav: NavGrid, saved: Dictionary = {}) -> void:
	if _menu_mode:
		return
	_animals = AnimalManager.new()
	_animals.name = "AnimalManager"
	add_child(_animals)
	_animals.setup(td, nav, _unit_manager, _building_manager, _tree_manager, GameState.ISLAND_SEED,
		_wood_pile_manager)
	_animals.immigration = AnimalManager.immigration_wanted(GameState.match_config)
	if _status_fx != null:
		_status_fx.animal_manager = _animals   # burning animals get flames
	if saved.has("animals"):
		_animals.load_state(saved["animals"])
		GameSnapshot.restore_hunts(saved, _restored_units)
		_restored_units = []
	elif GameState.match_config.mode == MatchConfig.Mode.DEBUG_BATTLE:
		_animals.spawn_herds_in_area(nav.cell_to_world(TerrainData.center_cell(td)),
			DEBUG_ANIMAL_AREA, DEBUG_ANIMALS)
	elif AnimalManager.animals_wanted(GameState.match_config, look, _menu_mode):
		_animals.spawn_herds(AnimalManager.herd_count(td, look.animal_density))
	print("Tiere: %d in %d Rudeln (Platz für %d)" % [_animals.animals.size(), _animals.herds.size(),
		_animals.animal_cap()])
	if DisplayServer.get_name() != "headless":
		var renderer: AnimalRenderer = AnimalRenderer.new()
		renderer.name = "AnimalRenderer"
		add_child(renderer)
		renderer.setup(_animals)


## First valid footprint near `anchor` gets the tribe's reincarnation site.
func _place_site_near(tribe: Tribe, anchor: Vector2i) -> Building:
	var fp: Vector2i = ReincarnationSite.FOOTPRINT
	for radius in range(0, GameState.terrain_data.size / 2):
		for cell in _ring_cells(anchor, radius):
			if _tribe_commands.can_place_at(cell, fp):
				return _building_manager.place_start(SITE_SCENE, tribe, cell)
	push_warning("No valid spot for a reincarnation site near %s found" % anchor)
	return null


## The tribe's shaman comes out of her reincarnation circle shortly after the
## start (user spec 2026-12-12: levelling included, like every respawn); without
## a circle she stands on a walkable cell near the anchor at once.
func _spawn_shaman_near(tribe: Tribe, site: Building, anchor: Vector2i, nav: NavGrid) -> void:
	var pos: Vector3
	if site is ReincarnationSite:
		(site as ReincarnationSite).summon_shaman()
		return
	elif site != null:
		pos = site.edge_spawn_position()
	else:
		var cell: Vector2i = _find_walkable_near(anchor, nav, 0)
		if cell.x < 0:
			push_warning("No spawn spot for the shaman of tribe %d" % tribe.id)
			return
		pos = nav.cell_to_world(cell)
	_unit_manager.spawn_unit(SHAMAN_SCENE, tribe.id, pos)


## Spawns `count` braves for a tribe on walkable cells around `center`,
## spread out via a spiral ring search.
func _spawn_braves_near(tribe_id: int, center: Vector2i, count: int, nav: NavGrid) -> void:
	var spawned: int = 0
	for radius in range(0, GameState.terrain_data.size / 2):
		for cell in _ring_cells(center, radius):
			if spawned >= count:
				return
			if not nav.is_cell_walkable(cell):
				continue
			if (cell.x + cell.y) % 2 != 0:
				continue  # every other cell, for spacing
			_unit_manager.spawn_unit(BRAVE_SCENE, tribe_id, nav.cell_to_world(cell))
			spawned += 1
	if spawned < count:
		push_warning("Only %d of %d start braves spawned (tribe %d)"
			% [spawned, count, tribe_id])


# --- Skirmish setup (phase 7) ---------------------------------------------------

## Places one identical starter base per tribe (reincarnation site + shaman +
## hut + start braves + trees in reach) evenly spread on a circle around the
## island centre, and attaches one AIController per AI tribe. Returns the
## player's base anchor (camera start).
func _setup_skirmish(tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	# Headless sim hook: `-- ai-player` lets an AI drive the player tribe too
	# (full AI-vs-AI integration run, see the phase 7 plan).
	var ai_player: bool = OS.get_cmdline_user_args().has("ai-player")
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(
		GameState.terrain_data, GameState.map_id, tribes.size())
	# Personalities (2026-11-22): the menu choice per AI slot (tribe 1 = slot 0), random
	# slots resolved here — different ones while any are left. `-- personalities=a,b,c`
	# overrides it for headless runs (tribe order, the player tribe included with ai-player).
	var personalities: Array[StringName] = _skirmish_personalities(tribes.size())
	# The shamans were drawn before the setup (_assign_shamans).
	var ai_ids: Array[int] = []
	for tribe in tribes:
		var anchor: Vector2i = anchors[tribe.id]
		_setup_skirmish_base(tribe, anchor, nav)
		if tribe.id != GameState.PLAYER_TRIBE or ai_player:
			ai_ids.append(tribe.id)
			var ai: AIController = AIController.new()
			ai.name = "AIController%d" % tribe.id
			ai.debug_log = OS.get_cmdline_user_args().has("ai-log")
			# Stagger the 1-Hz AI ticks across the second — without an offset
			# all AIs tick in the SAME frame and their (potentially expensive)
			# build/plot scans stack into one hitch per second.
			ai.stagger_offset(float(tribe.id) / float(tribes.size()))
			add_child(ai)
			ai.setup(tribe, _tribe_commands, _unit_manager, _building_manager,
				_tree_manager, nav, anchor)
			ai.fog = _fog
			if GameState.match_config != null:
				ai.difficulty = GameState.match_config.difficulty
			ai.apply_personality(AIPersonality.from_id(personalities[tribe.id]))
			print("KI %d: Persönlichkeit %s (%s)" % [tribe.id, ai.personality.display_name(),
				MatchConfig.DIFFICULTY_LABELS[ai.difficulty]])
	if MapGenerator.has_totems(GameState.map_id):
		_add_totem_world(tribes, anchors, ai_ids)
	return anchors[GameState.PLAYER_TRIBE]


## One resolved personality id per tribe (index = tribe id; the player's entry is
## only used with `-- ai-player`).
func _skirmish_personalities(count: int) -> Array[StringName]:
	var choices: Array[StringName] = []
	var config: MatchConfig = GameState.match_config
	for id in range(count):
		# Tribe 0 is the player; AI slot = tribe id - 1.
		choices.append(config.personality_choice(id - 1) if config != null and id > 0
			else MatchConfig.PERSONALITY_RANDOM)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("personalities="):
			var parts: PackedStringArray = arg.get_slice("=", 1).split(",")
			for i in range(mini(parts.size(), count)):
				choices[i] = StringName(parts[i])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	# The AI slots are resolved together (different personalities while any are
	# left); the player's entry on its own, so it never takes one away from them.
	var out: Array[StringName] = AIPersonality.resolve_ids([choices[0]] as Array[StringName], rng)
	out.append_array(AIPersonality.resolve_ids(choices.slice(1), rng))
	return out


## Gives every tribe that has a shaman in this mode one of the four (user spec
## 2026-12-12: there is no plain shaman any more; nothing chosen = random). Tribes
## without a shaman keep ShamanKind.CLASSIC, i.e. no boons: the survival waves (their
## tribe would otherwise heal like a lamia's) and the golem survival.
func _assign_shamans(config: MatchConfig, tribes: Array[Tribe]) -> void:
	var shamans: Array[StringName] = _match_shamans(tribes.size())
	for tribe in tribes:
		if config != null and not config.has_shaman(tribe.id):
			continue
		tribe.shaman_kind = shamans[tribe.id]
		print("Stamm %d: Schamanin %s" % [tribe.id, ShamanKind.display_name(tribe.shaman_kind)])


## One resolved shaman id per tribe (index = tribe id, 0 = the player; phase 10n):
## the menu choice (skirmish; the other modes choose nothing, so random),
## `-- shamans=werewolf,harpy,fox_mage,random` overrides it in tribe order for
## headless runs. Like the personalities, the player's entry is resolved on its own
## and the AI entries together (different shamans while any are left).
func _match_shamans(count: int) -> Array[StringName]:
	var choices: Array[StringName] = []
	var config: MatchConfig = GameState.match_config
	for id in range(count):
		choices.append(config.shaman_choice(id) if config != null else ShamanKind.RANDOM)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shamans="):
			var parts: PackedStringArray = arg.get_slice("=", 1).split(",")
			for i in range(mini(parts.size(), count)):
				choices[i] = StringName(parts[i])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var out: Array[StringName] = ShamanKind.resolve_ids([choices[0]] as Array[StringName], rng)
	out.append_array(ShamanKind.resolve_ids(choices.slice(1), rng))
	return out


## One symmetric starter kit — the SAME for player and AI (no cheats).
func _setup_skirmish_base(tribe: Tribe, anchor: Vector2i, nav: NavGrid) -> void:
	var site: Building = _place_site_near(tribe, anchor)
	_spawn_shaman_near(tribe, site, anchor, nav)
	var hut_cell: Vector2i = _find_plot(anchor + Vector2i(-8, -3), Hut.FOOTPRINT, nav)
	if hut_cell.x >= 0:
		_building_manager.place_start(HUT_SCENE, tribe, hut_cell)
	# Volcano world (2026-12-10): every tribe starts with its totem, since 2026-12-12
	# out at the edge of the restless middle (MapGenerator.volcano_totem_site).
	if MapGenerator.has_totems(GameState.map_id):
		var totem_cell: Vector2i = _find_plot(MapGenerator.volcano_totem_cell(
			GameState.terrain_data, anchor, Totem.FOOTPRINT), Totem.FOOTPRINT, nav)
		if totem_cell.x >= 0:
			_building_manager.place_start(TOTEM_SCENE, tribe, totem_cell)
		else:
			push_warning("No plot for the totem of tribe %d" % tribe.id)
	_spawn_braves_near(tribe.id, anchor + Vector2i(0, 6), START_BRAVES, nav)
	_ensure_trees_near(anchor, nav)


## Tops up the woods around a base anchor to SKIRMISH_BASE_TREES (big trees),
## respecting the tree manager's minimum spacing.
func _ensure_trees_near(anchor: Vector2i, nav: NavGrid) -> void:
	var anchor_world: Vector3 = nav.cell_to_world(anchor)
	var have: int = 0
	for tree in _tree_manager.trees:
		if tree.position.distance_to(anchor_world) <= SKIRMISH_TREE_RADIUS:
			have += 1
	var missing: int = SKIRMISH_BASE_TREES - have
	if missing <= 0:
		return
	var step: int = 0
	for radius in range(10, int(SKIRMISH_TREE_RADIUS)):
		for cell in _ring_cells(anchor, radius):
			if missing <= 0:
				return
			step += 1
			if step % 3 != 0:
				continue  # every third candidate, so the wood is loose
			if not nav.is_cell_walkable(cell):
				continue
			if _tree_too_close(cell):
				continue
			_tree_manager.spawn_tree(cell, TreeResource.MAX_STAGE)
			missing -= 1


func _tree_too_close(cell: Vector2i) -> bool:
	for dz in range(-TreeManager.MIN_SPACING, TreeManager.MIN_SPACING + 1):
		for dx in range(-TreeManager.MIN_SPACING, TreeManager.MIN_SPACING + 1):
			if _tree_manager.has_tree_at(cell + Vector2i(dx, dz)):
				return true
	return false


# --- Volcano world ("Vulkanwelt") ------------------------------------------------------

## The rules of the volcano world (TotemWorld) with the clock over the play area and
## the notices for the player. `ai_ids`: the tribes whose sacrifice the world sends
## itself. The totems stand already (start base or save game).
func _add_totem_world(tribes: Array[Tribe], anchors: Array[Vector2i],
		ai_ids: Array[int]) -> TotemWorld:
	var world: TotemWorld = TotemWorld.new()
	world.name = "TotemWorld"
	world.ai_tribes = ai_ids
	add_child(world)
	world.setup(tribes, _unit_manager, _building_manager, _tribe_commands,
		_tribe_commands.spell_context, anchors, GameState.ISLAND_SEED + 4711)
	var player: int = GameState.PLAYER_TRIBE
	world.sacrificed.connect(func(id: int) -> void:
		if id == player:
			_notify("Das Totem ist besänftigt."))
	world.unrest_started.connect(func(id: int) -> void:
		if id == player:
			_notify("Das Totem zürnt! Vulkane brechen aus."))
	world.erupted.connect(func(id: int, at: Vector3) -> void:
		print("Vulkanwelt: Ausbruch %s bei (%d, %d)" % [
			"in der Mitte" if id == TotemWorld.NEUTRAL_TRIBE else "bei Stamm %d" % id,
			int(at.x), int(at.z)]))
	var hud: TotemHud = TotemHud.new()
	hud.name = "TotemHud"
	$UI.add_child(hud)
	# Below the end screen, which has to cover everything once the match is decided.
	$UI.move_child(hud, _end_screen.get_index())
	hud.setup(world, player)
	return world


# --- Survival ("Überleben") ---------------------------------------------------------

## Survival mode on the default island: a small player base on the map centre
## (reincarnation site + shaman, fully manned huts, free braves, trees in
## reach) with EVERY spell fully charged — it is a proving ground for spells and
## the golem; after that the ordinary mana income applies. Tribe 1 gets nothing
## at all: SurvivalMode spawns its waves at the shore. Returns the base anchor.
func _setup_survival(tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	var anchor: Vector2i = TerrainData.center_cell(nav.terrain)
	var player: Tribe = tribes[GameState.PLAYER_TRIBE]
	var site: Building = _place_site_near(player, anchor)
	_spawn_shaman_near(player, site, anchor, nav)
	var huts: Array = []
	for i in range(mini(Balance.SURVIVAL_START_HUTS, SURVIVAL_HUT_OFFSETS.size())):
		huts.append([HUT_SCENE, anchor + SURVIVAL_HUT_OFFSETS[i]])
	_place_chamber_buildings(player, huts, nav)
	_fill_huts(player)
	_spawn_braves_near(player.id, anchor + SURVIVAL_BRAVE_OFFSET,
		Balance.SURVIVAL_START_BRAVES, nav)
	_ensure_trees_near(anchor, nav)
	for spell in player.spells:
		spell.charges = spell.max_charges

	var survival: SurvivalMode = SurvivalMode.new()
	survival.name = "SurvivalMode"
	var config: MatchConfig = GameState.match_config
	survival.endless = config != null and config.endless
	if config != null and config.variant == MatchConfig.VARIANT_LARGE:
		# The large island (user spec 2026-11-19): twice the growth, twice the pause.
		survival.growth_mult = Balance.SURVIVAL_LARGE_GROWTH_MULT
		survival.wave_interval = SurvivalMode.WAVE_INTERVAL * Balance.SURVIVAL_LARGE_INTERVAL_MULT
	add_child(survival)
	survival.setup(tribes[1], player, _unit_manager, _tribe_commands, nav, anchor,
		GameState)
	_add_survival_hud(survival)
	_end_screen.victory_subtitle = "Du hast alle %d Wellen überstanden." \
		% SurvivalMode.WAVE_COUNT
	print("Überleben: %d Spawnpunkte, erste Welle in %.0f s" % [
		survival.spawn_cells.size(), survival.first_wave_delay])
	return anchor


## Campaign mission (user spec 2026-12-20): the MissionDirector builds the mission's
## world from its script and runs goals, lines and cutscenes; MissionVoice speaks,
## MissionHud shows. The side bar offers only what the mission allows.
func _setup_mission(config: MatchConfig, tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	var director: MissionDirector = MissionDirector.new()
	director.name = "MissionDirector"
	add_child(director)
	director.setup(MissionCatalog.create(config.mission_id), GameState.terrain_data, nav,
		tribes, _unit_manager, _building_manager, _tribe_commands, GameState, _tree_manager)
	director.camera = _camera_rig
	director.fog = _fog
	director.weather = _weather
	director.end_screen = _end_screen
	var voice: MissionVoice = MissionVoice.new()
	voice.name = "MissionVoice"
	director.add_child(voice)
	director.voice = voice
	var hud: MissionHud = MissionHud.new()
	hud.name = "MissionHud"
	hud.side_panel = _sidebar
	$UI.add_child(hud)
	# Below the end screen, which has to cover everything once the mission is decided.
	$UI.move_child(hud, _end_screen.get_index())
	hud.setup(director)
	var anchor: Vector2i = director.build()
	var player: Tribe = tribes[GameState.PLAYER_TRIBE]
	var spell_ids: Array[StringName] = []
	for spell in player.spells:
		spell_ids.append(spell.id)
	_sidebar.apply_mission_limits(player.mission_buildings, spell_ids)
	director.building_unlocked.connect(func(_kind: StringName) -> void:
		_sidebar.apply_mission_limits(player.mission_buildings, spell_ids))
	_sidebar.show_goal_marker(func() -> Vector3:
		return director.marker_pos if director.marker_shown() else Vector3.INF)
	# Picture check of the mission's screen (`-- mission-shots=<folder>`, MissionShots).
	if MissionShots.requested_folder() != "" and DisplayServer.get_name() != "headless":
		var shots: MissionShots = MissionShots.new()
		shots.name = "MissionShots"
		shots.folder = MissionShots.requested_folder()
		add_child(shots)
	# A won campaign mission opens the next one (CampaignProgress, 2026-12-22). Headless
	# runs (tests, bots) leave the player's progress alone.
	if DisplayServer.get_name() != "headless":
		GameState.match_ended.connect(func(id: int) -> void:
			if id == GameState.PLAYER_TRIBE:
				var key: StringName = CampaignCatalog.key_for_mission(config.mission_id)
				if key == &"":
					return   # a draft that is not in the campaign menu yet
				CampaignProgress.mark_completed(key)
				CampaignProgress.set_carry(key, director.mission.carry_over())
				CampaignProgress.set_choices(key, director.choices))
	# The opening cutscene starts once the camera stands over the start (end of _ready).
	director.start.call_deferred()
	print("Mission %s: %s (%s)" % [config.mission_id, MissionCatalog.title(config.mission_id),
		MissionCatalog.world_name(config.mission_id)])
	return anchor


## Golem survival (user spec 2026-11-19): the player has nothing but Balance.GOLEM_SURVIVAL_GOLEMS
## normal golems on the map centre, already grown to GOLEM_SURVIVAL_HEIGHT (and shown at that size at
## once). Endless waves in small groups from every spawn point, GOLEM_SURVIVAL_FIRST_WAVE units and
## GOLEM_SURVIVAL_WAVE_STEP more each wave, every GOLEM_SURVIVAL_INTERVAL seconds. The golems are the
## guardians: the match is lost only when all of them are dead.
func _setup_golem_survival(tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	var anchor: Vector2i = TerrainData.center_cell(nav.terrain)
	var player: Tribe = tribes[GameState.PLAYER_TRIBE]
	var golems: Array[Unit] = []
	for i in range(Balance.GOLEM_SURVIVAL_GOLEMS):
		var side: int = -1 if i % 2 == 0 else 1
		@warning_ignore("integer_division")
		var at: Vector2i = anchor + Vector2i(side * Balance.GOLEM_SURVIVAL_SPREAD * (1 + i / 2), 0)
		var golem: Golem = _spawn_grown_golem(player, at, nav, Balance.GOLEM_SURVIVAL_HEIGHT)
		if golem != null:
			golems.append(golem)
	var survival: SurvivalMode = SurvivalMode.new()
	survival.name = "SurvivalMode"
	survival.endless = true
	survival.all_fronts = true
	survival.linear_first = Balance.GOLEM_SURVIVAL_FIRST_WAVE
	survival.linear_step = Balance.GOLEM_SURVIVAL_WAVE_STEP
	survival.wave_interval = Balance.GOLEM_SURVIVAL_INTERVAL
	survival.first_wave_delay = Balance.GOLEM_SURVIVAL_FIRST_DELAY
	survival.guardians = golems
	add_child(survival)
	survival.setup(tribes[1], player, _unit_manager, _tribe_commands, nav, anchor, GameState)
	_add_survival_hud(survival)
	print("Golemin-Überleben: %d Goleminnen, %d Spawnpunkte, erste Welle in %.0f s" % [
		golems.size(), survival.spawn_cells.size(), survival.first_wave_delay])
	return anchor


## The world break of the golem overdrive (2026-12-10), once per match.
var _world_break: WorldBreak = null
var _overdrive_zoom_check: float = 0.0


## Golem overdrive (user spec 2026-12-15): the camera may zoom beyond the far stage only while
## a golem in the overdrive (a fox mage's) is taller than 80 m. The world break leads the
## camera itself (CameraRig.glide_to), so it is left alone then.
func _tick_overdrive_zoom(delta: float) -> void:
	if _menu_mode or _world_break != null or _unit_manager == null:
		return
	_overdrive_zoom_check -= delta
	if _overdrive_zoom_check > 0.0:
		return
	_overdrive_zoom_check = OVERDRIVE_ZOOM_CHECK_INTERVAL
	if Golem.overdrive_giant_in(_unit_manager.units):
		_camera_rig.enable_overdrive_zoom(OVERDRIVE_CAMERA_MAX_BOOM)
	else:
		_camera_rig.disable_overdrive_zoom()


func _on_golem_overdrive_complete(golem: Node) -> void:
	if _world_break != null or not (golem is Golem):
		return
	_world_break = WorldBreak.new()
	_world_break.name = "WorldBreak"
	add_child(_world_break)
	_world_break.camera = _camera_rig
	_world_break.start(golem as Golem, _tribe_commands.spell_context)


## A normal golem of `tribe` near `at`, grown by kills to at least `height` metres (golem sizes come
## in steps) — level, size and values those of a real golem with that many kills; no stretching for the
## skipped steps, full health, and the figure at its size at once.
func _spawn_grown_golem(tribe: Tribe, at: Vector2i, nav: NavGrid, height: float) -> Golem:
	var cell: Vector2i = _find_walkable_near(at, nav, 0)
	if cell.x < 0:
		return null
	var golem: Golem = _unit_manager.spawn_unit(GOLEM_SCENE, tribe.id, nav.cell_to_world(cell)) as Golem
	if golem == null:
		return null
	golem.terrain_ctx = _tribe_commands.spell_context
	while golem.height_m() < height - 0.05 and golem.growth_steps < Golem.max_growth_steps():
		golem._credit_kill()
	golem._stretch_queued = false
	golem.health = golem.max_health
	golem.snap_shown_size()
	return golem


## The wave HUD over the play area (survival scenarios).
func _add_survival_hud(survival: SurvivalMode) -> void:
	survival.wave_spawned.connect(func(wave: int, count: int) -> void:
		print("Überleben: %s — %d Einheiten" % [
			SurvivalHud.wave_text(wave, 0 if survival.endless else SurvivalMode.WAVE_COUNT),
			count]))
	var hud: SurvivalHud = SurvivalHud.new()
	hud.name = "SurvivalHud"
	$UI.add_child(hud)
	# Below the end screen, which has to cover everything once the match is decided.
	$UI.move_child(hud, _end_screen.get_index())
	hud.setup(survival)


## Debug-Testkammer (Startmission, user request): blue base on the WEST side
## — one building of each kind, one unmanned vehicle of each kind and
## CHAMBER_BRAVES braves. Red on the EAST side: one building of each kind (and
## FOUR huts instead of one) but
## THREE fully manned watchtowers (the outer two reinforced, with their Bolzenwerfer:
## user request 2026-12-28), two fully manned vehicles of each kind
## (firewarrior/preacher crews) and CHAMBER_RED_ARMY warriors/firewarriors/
## preachers. The red BUILDINGS face the player base; site, vehicles and army
## sit behind them. No AIController — a static firing range.
func _setup_test_chamber(tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	var center: Vector2i = TerrainData.center_cell(nav.terrain if nav != null else null)
	var blue_anchor: Vector2i = center + Vector2i(-22, 0)
	_setup_chamber_blue(tribes[GameState.PLAYER_TRIBE], blue_anchor, nav)
	if tribes.size() > 1:
		_setup_chamber_red(tribes[1], center, nav)
	return blue_anchor


func _setup_chamber_blue(tribe: Tribe, anchor: Vector2i, nav: NavGrid) -> void:
	var site: Building = _place_site_near(tribe, anchor + Vector2i(0, -12))
	_spawn_shaman_near(tribe, site, anchor + Vector2i(0, -12), nav)
	_place_chamber_buildings(tribe, [
		[HUT_SCENE, anchor + Vector2i(-12, -8)],
		[WARRIOR_CAMP_SCENE, anchor + Vector2i(-13, 3)],
		[FIREWARRIOR_CAMP_SCENE, anchor + Vector2i(-5, 12)],
		[TEMPLE_SCENE, anchor + Vector2i(7, 11)],
		[FORESTER_SCENE, anchor + Vector2i(-17, -3)],
		[WORKSHOP_SCENE, anchor + Vector2i(5, -12)],
		[TRAINING_HALL_SCENE, anchor + Vector2i(13, -4)],
		[AIRSHIP_WHARF_SCENE, anchor + Vector2i(-14, 14)],
		[WATCHTOWER_SCENE, anchor + Vector2i(0, -7)],
	], nav)
	# One unmanned vehicle of each kind next to the base (crew via right-click).
	for entry in [[SIEGE_SCENE, Vector2i(2, 2)], [FIRE_RAM_SCENE, Vector2i(5, 4)],
			[AIRSHIP_SCENE, Vector2i(0, 7)]]:
		var cell: Vector2i = _find_walkable_near(anchor + entry[1], nav, 0)
		if cell.x >= 0:
			_unit_manager.spawn_unit(entry[0], tribe.id, nav.cell_to_world(cell))
	# The crossbow flak (test unit 2026-12-11) comes fully manned, ready to try.
	var flak_cell: Vector2i = _find_walkable_near(anchor + Vector2i(-4, 5), nav, 0)
	if flak_cell.x >= 0:
		_crew_vehicle_full(_unit_manager.spawn_unit(
			FLAK_SCENE, tribe.id, nav.cell_to_world(flak_cell)) as CrewedVehicle, tribe.id)
	_spawn_braves_near(tribe.id, anchor + Vector2i(0, 2), CHAMBER_BRAVES, nav)
	# The hut as a full palace, fully manned, and the production chain set up
	# (user request 2026-11-16): the hut sends its braves into the fire temple, the
	# fire temple sends its firewarriors to the shaman's spot.
	_max_out_huts(tribe)
	_fill_huts(tribe)
	_chain_rally_points(tribe)


## Every hut of `tribe` jumps to the highest upgrade stage (start mission).
func _max_out_huts(tribe: Tribe) -> void:
	for b in tribe.buildings:
		if is_instance_valid(b) and b is Hut:
			(b as Hut).upgrade_instantly(Balance.HUT_MAX_UPGRADE_STAGE)


## Rally chain of the start mission: every hut rallies onto the tribe's fire
## temple (fresh braves queue up for training there — Building.
## rally_training_building), and the fire temple rallies onto the spot where the
## shaman stands. Without a fire temple or a shaman the respective link is left out.
func _chain_rally_points(tribe: Tribe) -> void:
	var camp: Building = null
	for b in tribe.buildings:
		if is_instance_valid(b) and b is FirewarriorCamp:
			camp = b
			break
	if camp == null:
		return
	for b in tribe.buildings:
		if is_instance_valid(b) and b is Hut:
			_tribe_commands.set_rally_point(tribe, b, camp.center_world())
	if tribe.shaman != null and is_instance_valid(tribe.shaman):
		_tribe_commands.set_rally_point(tribe, camp, tribe.shaman.position)
	else:
		# At the start she is still on her way out of the circle (2026-12-12):
		# her spot is the circle's edge, where she will appear.
		for b in tribe.buildings:
			if is_instance_valid(b) and b is ReincarnationSite:
				_tribe_commands.set_rally_point(tribe, camp, b.edge_spawn_position())
				break


func _setup_chamber_red(red: Tribe, center: Vector2i, nav: NavGrid) -> void:
	# Buildings CLOSE to the player base (west edge of the red zone)...
	var banchor: Vector2i = center + Vector2i(12, 0)
	_place_chamber_buildings(red, [
		[HUT_SCENE, banchor + Vector2i(2, -12)],
		[WARRIOR_CAMP_SCENE, banchor + Vector2i(2, 11)],
		[FIREWARRIOR_CAMP_SCENE, banchor + Vector2i(9, -7)],
		[TEMPLE_SCENE, banchor + Vector2i(9, 6)],
		[FORESTER_SCENE, banchor + Vector2i(1, 0)],
		[WORKSHOP_SCENE, banchor + Vector2i(16, -12)],
		[TRAINING_HALL_SCENE, banchor + Vector2i(16, 0)],
		[AIRSHIP_WHARF_SCENE, banchor + Vector2i(17, 10)],
		# Three more huts for the enemy (user request 2026-11-15): more buildings to
		# bring down — and a red tribe that keeps growing new followers.
		[HUT_SCENE, banchor + Vector2i(9, -15)],
		[HUT_SCENE, banchor + Vector2i(2, 5)],
		[HUT_SCENE, banchor + Vector2i(8, 16)],
	], nav)
	# ...their huts as full palaces (user request 2026-11-16: ALL huts of the start
	# mission) and fully manned, so the red tribe grows from the first second
	# (user request 2026-11-15).
	_max_out_huts(red)
	_fill_huts(red)
	# ...three fully manned watchtowers as the front line, the outer two reinforced: the
	# first two of their crew man the Bolzenwerfer, the third fights on his own...
	var towers: Array = [
		[Vector2i(-5, -9), REINFORCED_WATCHTOWER_SCENE, ReinforcedWatchtower.R_FOOTPRINT,
			[FIREWARRIOR_SCENE, FIREWARRIOR_SCENE, PREACHER_SCENE]],
		[Vector2i(-7, 0), WATCHTOWER_SCENE, Watchtower.FOOTPRINT,
			[FIREWARRIOR_SCENE, FIREWARRIOR_SCENE]],
		[Vector2i(-5, 9), REINFORCED_WATCHTOWER_SCENE, ReinforcedWatchtower.R_FOOTPRINT,
			[FIREWARRIOR_SCENE, FIREWARRIOR_SCENE, FIREWARRIOR_SCENE]],
	]
	for entry in towers:
		var cell: Vector2i = _find_plot(banchor + entry[0], entry[2], nav)
		if cell.x < 0:
			continue
		var tower: Watchtower = _building_manager.place_start(
			entry[1], red, cell) as Watchtower
		if tower == null:
			continue
		for crew_scene in entry[3]:
			var u: Unit = _unit_manager.spawn_unit(
				crew_scene, red.id, tower.edge_spawn_position())
			if u != null:
				tower.admit_crew(u)
	# ...and everything else BEHIND them (east): site + shaman, two fully
	# manned vehicles of each kind, then the army.
	var rear: Vector2i = center + Vector2i(30, 0)
	var red_site: Building = _place_site_near(red, rear + Vector2i(6, 0))
	_spawn_shaman_near(red, red_site, rear + Vector2i(6, 0), nav)
	# The same production chain as the player's (user request 2026-11-16: the red
	# braves stood around in front of their huts): huts -> red fire temple -> the
	# red shaman's spot.
	_chain_rally_points(red)
	var vehicles: Array = [
		[SIEGE_SCENE, Vector2i(0, -8)], [SIEGE_SCENE, Vector2i(0, -4)],
		[FIRE_RAM_SCENE, Vector2i(0, 4)], [FIRE_RAM_SCENE, Vector2i(0, 8)],
		[AIRSHIP_SCENE, Vector2i(3, -11)], [AIRSHIP_SCENE, Vector2i(3, 11)],
		[FLAK_SCENE, Vector2i(-3, 0)],
	]
	for entry in vehicles:
		var cell: Vector2i = _find_walkable_near(rear + entry[1], nav, 0)
		if cell.x < 0:
			continue
		var vehicle: CrewedVehicle = _unit_manager.spawn_unit(
			entry[0], red.id, nav.cell_to_world(cell)) as CrewedVehicle
		_crew_vehicle_full(vehicle, red.id)
	_spawn_chamber_army(red.id, rear + Vector2i(8, 0), CHAMBER_RED_ARMY, nav)


## Mans every hut of `tribe` up to its crew capacity with fresh braves (test
## chamber; skips the walk-in, like the manned watchtowers).
func _fill_huts(tribe: Tribe) -> void:
	for b in tribe.buildings:
		if not is_instance_valid(b) or not (b is Hut):
			continue
		var hut: Hut = b as Hut
		while hut.has_crew_room():
			var brave: Unit = _unit_manager.spawn_unit(
				BRAVE_SCENE, tribe.id, hut.edge_spawn_position())
			if brave == null or not hut.admit_crew(brave):
				break


## Places pre-built buildings from a [scene, anchor] plan; _find_plot searches
## rings around each anchor, so sequential placements avoid overlaps.
func _place_chamber_buildings(tribe: Tribe, plan: Array, nav: NavGrid) -> void:
	for entry in plan:
		var scene: PackedScene = entry[0]
		var probe: Building = scene.instantiate() as Building
		var fp: Vector2i = probe.footprint
		probe.free()
		var c: Vector2i = _find_plot(entry[1], fp, nav)
		if c.x >= 0:
			_building_manager.place_start(scene, tribe, c)


## Spawns and INSTANTLY boards a full firewarrior/preacher crew onto a
## vehicle (test chamber; skips the walk-in).
func _crew_vehicle_full(vehicle: CrewedVehicle, tribe_id: int) -> void:
	if vehicle == null:
		return
	var scenes: Array[PackedScene] = []
	for i in range(vehicle.max_crew):
		scenes.append(FIREWARRIOR_SCENE if i % 2 == 0 else PREACHER_SCENE)
	_crew_vehicle_with(vehicle, tribe_id, scenes)


## Boards one unit per entry in `scenes` onto the vehicle, instantly (no
## walk-in). The caller decides the exact composition — the debug battle uses it
## to put a plain crew and an all-technician crew side by side.
func _crew_vehicle_with(vehicle: CrewedVehicle, tribe_id: int,
		scenes: Array[PackedScene]) -> void:
	if vehicle == null:
		return
	for i in range(mini(scenes.size(), vehicle.max_crew)):
		var u: Unit = _unit_manager.spawn_unit(scenes[i], tribe_id, vehicle.position)
		if u == null:
			continue
		u.order_crew(vehicle)
		vehicle.on_crew_boarded(u)


## Spawns `count` warriors/firewarriors/preachers (round robin) on walkable
## cells around `center` — the red test-chamber army.
func _spawn_chamber_army(tribe_id: int, center: Vector2i, count: int, nav: NavGrid) -> void:
	var kinds: Array = [WARRIOR_SCENE, FIREWARRIOR_SCENE, PREACHER_SCENE]
	var spawned: int = 0
	for radius in range(0, GameState.terrain_data.size / 2):
		for cell in _ring_cells(center, radius):
			if spawned >= count:
				return
			if not nav.is_cell_walkable(cell):
				continue
			if (cell.x + cell.y) % 2 != 0:
				continue  # every other cell, for spacing
			_unit_manager.spawn_unit(kinds[spawned % kinds.size()], tribe_id,
				nav.cell_to_world(cell))
			spawned += 1
	if spawned < count:
		push_warning("Testkammer: nur %d von %d Armee-Einheiten gespawnt (Stamm %d)"
			% [spawned, count, tribe_id])


# --- Debug battle (pause menu) ---------------------------------------------------

## Two armies of DEBUG_ARMY_SIZE units each (blue = tribe 0, player-controlled;
## red = tribe 1) spawn left/right of the island centre and march at each
## other's anchor — the aggro system takes over on contact.
func _setup_debug_battle(nav: NavGrid) -> void:
	var center: Vector2i = TerrainData.center_cell(nav.terrain if nav != null else null)
	var blue_anchor: Vector2i = center + Vector2i(-DEBUG_ARMY_OFFSET, 0)
	var red_anchor: Vector2i = center + Vector2i(DEBUG_ARMY_OFFSET, 0)
	_spawn_debug_army(0, blue_anchor, nav)
	_spawn_debug_army(1, red_anchor, nav)
	# Each army brings its shaman (behind the lines) with FULL spell charges.
	_spawn_debug_shaman(0, blue_anchor + Vector2i(-6, 0), nav)
	_spawn_debug_shaman(1, red_anchor + Vector2i(6, 0), nav)
	# Reinforcements per side: 3 zeppelins, 2 catapults, 4 fire rams (all fully
	# crewed — half the ground vehicles by technicians, and one zeppelin with a
	# 3 technicians + 3 firewarriors deck) plus 100 extra foot units, spawned in
	# each army's rear.
	_spawn_debug_reinforcements(0, blue_anchor, Vector2i(-1, 0), nav)
	_spawn_debug_reinforcements(1, red_anchor, Vector2i(1, 0), nav)
	# March each army at the enemy anchor (attack-move: combatants engage on
	# contact); the path queue spreads the A* load. Boarded crew (State.CREW) is
	# excluded — order_move() would call leave_crew() and disembark them; the
	# vehicles themselves march (fully crewed) and carry their crew along.
	_tribe_commands.order_move(
		_orderable_units(0), nav.cell_to_world(red_anchor), false, true)
	_tribe_commands.order_move(
		_orderable_units(1), nav.cell_to_world(blue_anchor), false, true)
	print("Debugschlacht: %d Einheiten gesamt" % _unit_manager.units.size())


## All units of a tribe that may receive a march order — excludes boarded crew
## (State.CREW), which would otherwise be pulled off their vehicles by order_move.
func _orderable_units(tribe_id: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in _unit_manager.get_units_of_tribe(tribe_id):
		if u.state != Unit.State.CREW:
			out.append(u)
	return out


## Spawns a side's reinforcements in the army's rear (dir points away from the
## island centre): fully crewed zeppelins/catapults/fire rams plus a mixed foot
## army. Vehicles get well-spread offsets so their boards don't overlap.
func _spawn_debug_reinforcements(tribe_id: int, anchor: Vector2i, dir: Vector2i,
		nav: NavGrid) -> void:
	var rear: Vector2i = anchor + dir * DEBUG_REAR_OFFSET
	# Third element of an entry: true = all-technician crew (ground vehicles),
	# or the zeppelin's mixed technician deck. The first DEBUG_TECH_ZEPPELINS
	# zeppelins and the first half of each ground vehicle type get technicians.
	var plan: Array = []
	for i in range(DEBUG_ZEPPELINS):
		plan.append([AIRSHIP_SCENE, Vector2i(0, -18 + i * 6),
			i < DEBUG_TECH_ZEPPELINS])
	for i in range(DEBUG_CATAPULTS):
		plan.append([SIEGE_SCENE, Vector2i(dir.x * 6, -4 + i * 8),
			i < DEBUG_CATAPULTS / 2])
	for i in range(DEBUG_FIRERAMS):
		plan.append([FIRE_RAM_SCENE, Vector2i(dir.x * 6, 8 + i * 5),
			i < DEBUG_FIRERAMS / 2])
	for i in range(DEBUG_FLAKS):
		plan.append([FLAK_SCENE, Vector2i(dir.x * 2, -10 + i * 20),
			i < DEBUG_FLAKS / 2])
	# Steam tanks: only technicians board, so always the technician crew.
	for i in range(DEBUG_STEAM_TANKS):
		plan.append([STEAM_TANK_CANNON_SCENE, Vector2i(dir.x * 2, -26 - i * 8), true])
	for entry in plan:
		var cell: Vector2i = _find_walkable_near(rear + entry[1], nav, 0)
		if cell.x < 0:
			continue
		var vehicle: CrewedVehicle = _unit_manager.spawn_unit(
			entry[0], tribe_id, nav.cell_to_world(cell)) as CrewedVehicle
		if not bool(entry[2]):
			_crew_vehicle_full(vehicle, tribe_id)
		elif entry[0] == AIRSHIP_SCENE:
			_crew_vehicle_with(vehicle, tribe_id,
				_debug_deck_crew(vehicle.max_crew))
		else:
			_crew_vehicle_with(vehicle, tribe_id,
				_debug_technician_crew(vehicle.max_crew))
	# 100 extra foot units (brave/warrior/firewarrior/preacher mix).
	_spawn_debug_extra_army(tribe_id, rear + dir * 4, DEBUG_EXTRA_ARMY, nav)


## An all-technician crew list: every bonus at once (+33 % speed and the full
## additive fire-rate stack; on the ram also the three resistances).
func _debug_technician_crew(size: int) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for i in range(size):
		out.append(TECHNICIAN_SCENE)
	return out


## The technician zeppelin's deck: DEBUG_ZEPPELIN_TECHS technicians, the rest
## firewarriors. The technicians never shoot from the deck — they are there for
## the strength stacks the firewarriors beside them fire with.
func _debug_deck_crew(size: int) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	for i in range(size):
		out.append(TECHNICIAN_SCENE if i < DEBUG_ZEPPELIN_TECHS else FIREWARRIOR_SCENE)
	return out


## Fills walkable cells ring by ring around the anchor with a brave/warrior/
## firewarrior/preacher round robin — the debug-battle reinforcement army.
func _spawn_debug_extra_army(tribe_id: int, center: Vector2i, count: int,
		nav: NavGrid) -> void:
	var kinds: Array = [BRAVE_SCENE, WARRIOR_SCENE, FIREWARRIOR_SCENE, PREACHER_SCENE]
	var spawned: int = 0
	for radius in range(0, 40):
		for cell in _ring_cells(center, radius):
			if spawned >= count:
				return
			if not nav.is_cell_walkable(cell):
				continue
			_unit_manager.spawn_unit(kinds[spawned % kinds.size()], tribe_id,
				nav.cell_to_world(cell))
			spawned += 1
	if spawned < count:
		push_warning("Debugschlacht: nur %d von %d Verstärkungen (Stamm %d)"
			% [spawned, count, tribe_id])


## Spawns the tribe's shaman for the debug battle and fills every spell to
## its maximum charges (spell testing in the brawl).
func _spawn_debug_shaman(tribe_id: int, anchor: Vector2i, nav: NavGrid) -> void:
	var cell: Vector2i = _find_walkable_near(anchor, nav, 0)
	if cell.x < 0:
		return
	_unit_manager.spawn_unit(SHAMAN_SCENE, tribe_id, nav.cell_to_world(cell))
	var tribe: Tribe = GameState.get_tribe(tribe_id)
	if tribe != null:
		for spell in tribe.spells:
			spell.charges = spell.max_charges


## Fills walkable cells ring by ring around the anchor: warriors first (inner
## rows), firewarriors behind them (outer rows).
func _spawn_debug_army(tribe_id: int, anchor: Vector2i, nav: NavGrid) -> void:
	var warriors: int = int(float(DEBUG_ARMY_SIZE) * DEBUG_WARRIOR_SHARE)
	var spawned: int = 0
	for radius in range(0, 40):
		for cell in _ring_cells(anchor, radius):
			if spawned >= DEBUG_ARMY_SIZE:
				return
			if not nav.is_cell_walkable(cell):
				continue
			var scene: PackedScene = WARRIOR_SCENE if spawned < warriors \
				else FIREWARRIOR_SCENE
			_unit_manager.spawn_unit(scene, tribe_id, nav.cell_to_world(cell))
			spawned += 1
	if spawned < DEBUG_ARMY_SIZE:
		push_warning("Debugschlacht: nur %d von %d Einheiten für Stamm %d gespawnt"
			% [spawned, DEBUG_ARMY_SIZE, tribe_id])


# --- Vehicle scenarios (main menu "Szenarios", user spec 2026-12-12) ---------------

## Player anchor offset from the island centre (cells, along -x) and the enemy's
## (along +x): ~44 cells apart, so the vehicles get to fire before contact.
const VEHICLE_SCENARIO_PLAYER_OFFSET: int = 16
const VEHICLE_SCENARIO_ENEMY_OFFSET: int = 28
## Vehicles stand in one row across the front (fire ram, bolt thrower) or behind
## the army (catapult, long range), this many cells apart; the army (~8 cells
## radius around the anchor) stays clear of the row.
const VEHICLE_SCENARIO_ROW_SPACING: int = 6
const VEHICLE_SCENARIO_FRONT: int = 12
const VEHICLE_SCENARIO_REAR: int = 12


## The player's army (tribe 0) with Balance.VEHICLE_SCENARIO_VEHICLES vehicles of
## `kind`, every one fully crewed by technicians, west of the centre; the enemy
## army (tribe 1) east of it attack-moves at the player after
## Balance.VEHICLE_SCENARIO_ENEMY_DELAY seconds. Both armies are the warrior/
## firewarrior/preacher mix. Returns the player anchor (camera start).
func _setup_vehicle_battle(kind: StringName, nav: NavGrid) -> Vector2i:
	var center: Vector2i = TerrainData.center_cell(nav.terrain if nav != null else null)
	var player_anchor: Vector2i = center + Vector2i(-VEHICLE_SCENARIO_PLAYER_OFFSET, 0)
	var enemy_anchor: Vector2i = center + Vector2i(VEHICLE_SCENARIO_ENEMY_OFFSET, 0)
	var scene: PackedScene = SIEGE_SCENE
	var row_x: int = -VEHICLE_SCENARIO_REAR
	match kind:
		MatchConfig.VEHICLE_FIRE_RAM:
			scene = FIRE_RAM_SCENE
			row_x = VEHICLE_SCENARIO_FRONT
		MatchConfig.VEHICLE_FLAK:
			scene = FLAK_SCENE
			row_x = VEHICLE_SCENARIO_FRONT
	var count: int = Balance.VEHICLE_SCENARIO_VEHICLES
	for i in range(count):
		var offset: Vector2i = Vector2i(row_x,
			(i - (count - 1) / 2) * VEHICLE_SCENARIO_ROW_SPACING)
		var cell: Vector2i = _find_walkable_near(player_anchor + offset, nav, 0)
		if cell.x < 0:
			continue
		var vehicle: CrewedVehicle = _unit_manager.spawn_unit(
			scene, 0, nav.cell_to_world(cell)) as CrewedVehicle
		_crew_vehicle_with(vehicle, 0, _debug_technician_crew(vehicle.max_crew))
	_spawn_chamber_army(0, player_anchor, Balance.VEHICLE_SCENARIO_ARMY, nav)
	_spawn_chamber_army(1, enemy_anchor, Balance.VEHICLE_SCENARIO_ENEMIES, nav)
	var target: Vector3 = nav.cell_to_world(player_anchor)
	get_tree().create_timer(Balance.VEHICLE_SCENARIO_ENEMY_DELAY).timeout.connect(
		func() -> void:
			_tribe_commands.order_move(_orderable_units(1), target, false, true))
	print("Fahrzeugszenario %s: %d Einheiten gesamt" % [
		MatchConfig.vehicle_label(kind), _unit_manager.units.size()])
	return player_anchor


# --- Menu background (user spec 2026-12-12) -----------------------------------------

## Camera of the menu background: distance, pitch, turn rate (one lap in about
## three minutes) and the sideways shift that puts the fight right of the
## centred menu panel instead of behind it.
const MENU_CAMERA_BOOM: float = 32.0
const MENU_CAMERA_PITCH: float = -30.0
const MENU_CAMERA_ORBIT: float = TAU / 180.0
const MENU_CAMERA_SHIFT: float = -16.0


## The endless battle behind the main menu (MenuBattle) around the island centre,
## with the camera circling it. Returns the centre.
func _setup_menu_battle(nav: NavGrid, ctx: SpellContext) -> Vector2i:
	var battle: MenuBattle = MenuBattle.new()
	battle.name = "MenuBattle"
	add_child(battle)
	# Camera in place first: reinforcements come in where it does not look.
	_camera_rig.global_position = nav.cell_to_world(TerrainData.center_cell(nav.terrain))
	_camera_rig.start_orbit(MENU_CAMERA_ORBIT, MENU_CAMERA_BOOM, MENU_CAMERA_PITCH,
		MENU_CAMERA_SHIFT)
	battle.setup(_unit_manager, _tribe_commands, nav, ctx,
		_camera_rig.get_node("Pitch/Camera3D") as Camera3D)
	print("Menühintergrund: %d Einheiten zum Start" % _unit_manager.units.size())
	return TerrainData.center_cell(nav.terrain)


# --- Stress-test match (main menu, phase 8.2 follow-up) ---------------------------

## Four armies on the compass points around the island centre: 1000 foot units
## each (warriors/firewarriors/preachers), six crewed catapults behind the
## lines and a shaman with FULL spell charges. Tribe 0 (south, camera start)
## stays player-controllable; the march + spell barrage is driven by
## _tick_stress_match. Returns the player anchor.
func _setup_stress_match(nav: NavGrid) -> Vector2i:
	var td: TerrainData = GameState.terrain_data
	var center: Vector2i = Vector2i(td.size / 2, td.size / 2)
	var offsets: Array[Vector2i] = [
		Vector2i(0, STRESS_MATCH_OFFSET), Vector2i(0, -STRESS_MATCH_OFFSET),
		Vector2i(-STRESS_MATCH_OFFSET, 0), Vector2i(STRESS_MATCH_OFFSET, 0)]
	for i in range(mini(offsets.size(), GameState.tribes.size())):
		var anchor: Vector2i = center + offsets[i]
		var back: Vector2i = Vector2i(signi(offsets[i].x), signi(offsets[i].y))
		_spawn_stress_match_army(i, anchor, nav)
		_spawn_stress_match_sieges(i, anchor, back, nav)
		_spawn_debug_shaman(i, anchor + back * 8, nav)   # rear, full charges
	_stress_match = true
	_stress_match_timer = STRESS_MATCH_IDLE_DELAY
	_stress_cast_timer = STRESS_MATCH_IDLE_DELAY
	print("Stresstest: %d Einheiten gesamt — Abmarsch in %.0f s" % [
		_unit_manager.units.size(), STRESS_MATCH_IDLE_DELAY])
	return center + offsets[0]


## Ring-fills one army around its anchor: warriors first (front rings), then
## firewarriors, preachers last (rear rings).
func _spawn_stress_match_army(tribe_id: int, anchor: Vector2i, nav: NavGrid) -> void:
	var warriors: int = int(float(STRESS_MATCH_ARMY) * STRESS_MATCH_WARRIOR_SHARE)
	var firewarriors: int = int(float(STRESS_MATCH_ARMY) * STRESS_MATCH_FW_SHARE)
	var spawned: int = 0
	for radius in range(0, 40):
		for cell in _ring_cells(anchor, radius):
			if spawned >= STRESS_MATCH_ARMY:
				return
			if not nav.is_cell_walkable(cell):
				continue
			var scene: PackedScene = WARRIOR_SCENE
			if spawned >= warriors + firewarriors:
				scene = PREACHER_SCENE
			elif spawned >= warriors:
				scene = FIREWARRIOR_SCENE
			if _unit_manager.spawn_unit(scene, tribe_id, nav.cell_to_world(cell)) == null:
				return   # 1500-per-tribe hard cap
			spawned += 1
	if spawned < STRESS_MATCH_ARMY:
		push_warning("Stresstest: nur %d von %d Einheiten für Stamm %d gespawnt"
			% [spawned, STRESS_MATCH_ARMY, tribe_id])


## Six catapults per army in a line behind the anchor (outward side), each
## crewed by three braves spawned right next to it (they board immediately).
func _spawn_stress_match_sieges(tribe_id: int, anchor: Vector2i, back: Vector2i,
		nav: NavGrid) -> void:
	var side: Vector2i = Vector2i(-back.y, back.x)
	for k in range(STRESS_MATCH_SIEGE):
		@warning_ignore("integer_division")
		var wish: Vector2i = anchor + back * 12 + side * ((k - STRESS_MATCH_SIEGE / 2) * 4)
		var cell: Vector2i = _find_walkable_near(wish, nav, 0)
		if cell.x < 0:
			continue
		var engine: Unit = _unit_manager.spawn_unit(
			SIEGE_SCENE, tribe_id, nav.cell_to_world(cell))
		if engine == null:
			return
		for c in range(STRESS_MATCH_SIEGE_CREW):
			var crew_cell: Vector2i = _find_walkable_near(cell, nav, c + 1)
			if crew_cell.x < 0:
				continue
			var brave: Unit = _unit_manager.spawn_unit(
				BRAVE_SCENE, tribe_id, nav.cell_to_world(crew_cell))
			if brave != null:
				brave.order_crew(engine)


## Stress-match driver (called from _physics_process): after the idle delay
## every army attack-moves at the island centre ONCE (combat takes over on
## contact), then the shamans cast on a rolling timer — one spell per tribe
## per interval, cycling STRESS_MATCH_SPELLS, charges refilled (sandbox).
func _tick_stress_match(delta: float) -> void:
	var nav: NavGrid = GameState.nav_grid
	var td: TerrainData = GameState.terrain_data
	if nav == null or td == null:
		return
	var center: Vector3 = nav.cell_to_world(Vector2i(td.size / 2, td.size / 2))
	if not _stress_match_marched:
		_stress_match_timer -= delta
		if _stress_match_timer > 0.0:
			return
		_stress_match_marched = true
		for tribe in GameState.tribes:
			var squad: Array[Unit] = []
			for u in tribe.units:
				if not is_instance_valid(u) or u.state == Unit.State.DEAD:
					continue
				if u.unit_kind() == &"brave":
					continue   # the catapult crews stay on their engines
				squad.append(u)
			if not squad.is_empty():
				_tribe_commands.order_move(squad, center, false, true)   # attack-move
		print("Stresstest: Angriffsbefehl — alle Armeen marschieren zur Mitte")
		return
	_stress_cast_timer -= delta
	if _stress_cast_timer > 0.0:
		return
	_stress_cast_timer = STRESS_MATCH_CAST_INTERVAL
	for tribe in GameState.tribes:
		var shaman: Unit = tribe.shaman
		if shaman == null or not is_instance_valid(shaman) \
				or shaman.state == Unit.State.DEAD or shaman.state == Unit.State.CAST:
			continue
		var spell_id: StringName = STRESS_MATCH_SPELLS[
			_stress_spell_index % STRESS_MATCH_SPELLS.size()]
		_stress_spell_index += 1
		var spell: Spell = tribe.get_spell(spell_id)
		if spell == null:
			continue
		spell.charges = maxi(spell.charges, 1)   # sandbox: the barrage never dries up
		_tribe_commands.cast_spell(tribe, spell_id,
			_stress_spell_target(tribe, shaman, center))


## Cast point: the nearest enemy around the shaman (the barrage lands where
## the fighting is); before contact the island centre is the fallback.
func _stress_spell_target(tribe: Tribe, shaman: Unit, fallback: Vector3) -> Vector3:
	var best: Unit = null
	var best_d: float = INF
	for u in _unit_manager.get_enemy_candidates(shaman.position, 30.0, tribe.id, 8):
		var d: float = shaman.position.distance_squared_to(u.position)
		if d < best_d:
			best_d = d
			best = u
	if best != null:
		return best.position
	return fallback


## Ring-searches outward from `center` for the first buildable footprint.
func _find_plot(center: Vector2i, footprint: Vector2i, _nav: NavGrid) -> Vector2i:
	for radius in range(0, GameState.terrain_data.size / 2):
		for cell in _ring_cells(center, radius):
			if _tribe_commands.can_place_at(cell, footprint):
				return cell
	return Vector2i(-1, -1)


## Ring-searches for a walkable cell near `center`; `skip` staggers picks so
## repeated calls do not stack units on the same spot.
func _find_walkable_near(center: Vector2i, nav: NavGrid, skip: int) -> Vector2i:
	var seen: int = 0
	for radius in range(0, 24):
		for cell in _ring_cells(center, radius):
			if not nav.is_cell_walkable(cell):
				continue
			if not _tribe_commands.can_place_at(cell, Vector2i(1, 1)):
				continue
			if seen >= skip:
				return cell
			seen += 1
	return Vector2i(-1, -1)


func _ring_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if radius == 0:
		cells.append(center)
		return cells
	for dx in range(-radius, radius + 1):
		cells.append(center + Vector2i(dx, -radius))
		cells.append(center + Vector2i(dx, radius))
	for dz in range(-radius + 1, radius):
		cells.append(center + Vector2i(-radius, dz))
		cells.append(center + Vector2i(radius, dz))
	return cells


# --- Save game (2026-11-23) ------------------------------------------------------------

## Seconds a save/load notice stays on screen.
const NOTICE_DURATION: float = 2.5

var _notice: Label = null
var _notice_tween: Tween = null


## The world as GameSnapshot sees it. `with_scenario` adds what only capture
## reads (AIs, survival, win tracking, camera).
func _snapshot_context(with_scenario: bool = false) -> SnapshotContext:
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = GameState.terrain_data
	ctx.nav_grid = GameState.nav_grid
	ctx.unit_manager = _unit_manager
	ctx.building_manager = _building_manager
	ctx.tree_manager = _tree_manager
	ctx.wood_pile_manager = _wood_pile_manager
	ctx.tribe_commands = _tribe_commands
	ctx.spell_context = _tribe_commands.spell_context
	ctx.tribes = GameState.tribes
	ctx.match_config = GameState.match_config
	ctx.map_id = GameState.map_id
	if with_scenario:
		ctx.game_state = GameState
		ctx.camera = _camera_rig
		ctx.survival = get_node_or_null("SurvivalMode") as SurvivalMode
		ctx.totem_world = get_node_or_null("TotemWorld") as TotemWorld
		ctx.fog = _fog
		ctx.animals = _animals
		ctx.weather = _weather
		for child in get_children():
			if child is AIController:
				ctx.ai_controllers.append(child)
	return ctx


## Can the running match be saved right now? (Not the sandboxes, not once decided.)
func can_save_game() -> bool:
	var config: MatchConfig = GameState.match_config
	return config != null and config.can_save() and not GameState.match_over


## Writes the running match into `slot`. Returns a German message for the notice.
func save_game(slot: String = SaveGame.QUICKSAVE_SLOT,
		title: String = SaveGame.QUICKSAVE_TITLE) -> String:
	if not can_save_game():
		return _notify("Die Partie ist entschieden." if GameState.match_over
			else "In diesem Modus kann nicht gespeichert werden.")
	var data: Dictionary = GameSnapshot.capture(_snapshot_context(true))
	var err: Error = SaveGame.write(slot, data, title)
	if err != OK:
		return _notify("Speichern fehlgeschlagen (%s)." % error_string(err))
	return _notify("Spiel gespeichert.")


## Loads `slot`: the scene is rebuilt from the save (Main._ready). Returns the
## notice text (an error stays in the running match).
func load_game(slot: String = SaveGame.QUICKSAVE_SLOT) -> String:
	var error: String = SaveGame.load_into_game(get_tree(), slot)
	if error != "":
		return _notify(error)
	return ""


## Rebuilds the saved match (instead of the mode's own setup): world, AIs,
## survival driver, win tracking. Returns the camera anchor (a player unit).
func _setup_from_save(data: Dictionary, tribes: Array[Tribe], nav: NavGrid) -> Vector2i:
	var restored: Dictionary = GameSnapshot.apply(data, _snapshot_context())
	var units: Array = restored["units"]
	_restored_units = units
	var config: MatchConfig = GameState.match_config
	if config.mode != MatchConfig.Mode.DEBUG_BATTLE and config.mode != MatchConfig.Mode.STRESS_TEST:
		GameState.start_win_tracking()
	var ai_list: Array = data.get("ai", [])
	var ai_ids: Array[int] = []
	for i in range(ai_list.size()):
		var ai_data: Dictionary = ai_list[i]
		var id: int = int(ai_data.get("tribe", -1))
		if id < 0 or id >= tribes.size():
			continue
		ai_ids.append(id)
		var ai: AIController = AIController.new()
		ai.name = "AIController%d" % id
		ai.debug_log = OS.get_cmdline_user_args().has("ai-log")
		ai.stagger_offset(float(id) / float(tribes.size()))
		add_child(ai)
		ai.setup(tribes[id], _tribe_commands, _unit_manager, _building_manager,
			_tree_manager, nav, ai_data.get("anchor", Vector2i.ZERO))
		ai.fog = _fog
		ai.difficulty = config.difficulty
		ai.load_state(ai_data)
		print("KI %d: Persönlichkeit %s (%s, geladen)" % [id, ai.personality.display_name(),
			MatchConfig.DIFFICULTY_LABELS[ai.difficulty]])
	if data.has("survival"):
		var sd: Dictionary = data["survival"]
		var survival: SurvivalMode = SurvivalMode.new()
		survival.name = "SurvivalMode"
		survival.configure_from_save(sd, units)
		add_child(survival)
		var wave_tribe: int = clampi(int(sd.get("wave_tribe", 1)), 0, tribes.size() - 1)
		survival.setup(tribes[wave_tribe], tribes[GameState.PLAYER_TRIBE], _unit_manager,
			_tribe_commands, nav, sd.get("base_cell", TerrainData.center_cell(nav.terrain)),
			GameState)
		survival.load_state(sd)
		_add_survival_hud(survival)
		if config.variant != MatchConfig.VARIANT_GOLEMS:
			_end_screen.victory_subtitle = "Du hast alle %d Wellen überstanden." % [
				SurvivalMode.WAVE_COUNT]
	if data.has("totem_world"):
		var td_state: Dictionary = data["totem_world"]
		var anchors: Array[Vector2i] = []
		for a in td_state.get("anchors", []):
			anchors.append(a as Vector2i)
		_add_totem_world(tribes, anchors, ai_ids).load_state(td_state)
	if data.has("tracking"):
		GameState.load_tracking(data["tracking"])
	# Fog of war (2026-12-20): explored land and memories as saved, sight recomputed.
	if data.has("fog"):
		_fog.load_state(data["fog"], restored["buildings"])
	else:
		_fog.refresh_all()
	print("Spielstand geladen: %d Einheiten, %d Gebäude, Spielzeit %s" % [
		units.size(), (restored["buildings"] as Array).size(),
		TribeStats.format_time(GameState.match_time)])
	var player: Tribe = tribes[GameState.PLAYER_TRIBE]
	for unit in player.units:
		if is_instance_valid(unit) and unit.in_world:
			return nav.world_to_cell(unit.position)
	return TerrainData.center_cell(nav.terrain)


## Headless check of the real save/load flow (2026-11-23):
## `godot --headless --path . -- skirmish=2 save-roundtrip=120` plays 120 s of game
## time (in 10x time-lapse), saves into ROUNDTRIP_SLOT, loads it through the real
## scene reload and compares the fingerprints of the match before and after
## (GameSnapshot.fingerprint). Exit code 0 = identical, 1 = differences (printed).
const ROUNDTRIP_SLOT: String = "roundtrip_check"
var _roundtrip_at: float = -1.0


func _setup_roundtrip_hook() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("save-roundtrip="):
			_roundtrip_at = float(arg.get_slice("=", 1))
			Engine.time_scale = 10.0
			Engine.max_physics_steps_per_frame = 40
			print("Spielstand-Rundlauf: speichert bei %.0f s Spielzeit" % _roundtrip_at)


func _run_roundtrip_save() -> void:
	_roundtrip_at = -1.0
	Engine.time_scale = 1.0
	var data: Dictionary = GameSnapshot.capture(_snapshot_context(true))
	GameState.set_meta(&"roundtrip_fingerprint", GameSnapshot.fingerprint(data))
	print("Spielstand-Rundlauf: %d Einheiten, %d Gebäude, %d Bäume gespeichert" % [
		(data["units"] as Array).size(), (data["buildings"] as Array).size(),
		(data["trees"] as Array).size()])
	save_game(ROUNDTRIP_SLOT, "Rundlauf")
	load_game(ROUNDTRIP_SLOT)


func _check_roundtrip_after_load() -> void:
	if not GameState.has_meta(&"roundtrip_fingerprint"):
		return
	var before: PackedStringArray = GameState.get_meta(&"roundtrip_fingerprint")
	GameState.remove_meta(&"roundtrip_fingerprint")
	var after: PackedStringArray = GameSnapshot.fingerprint(
		GameSnapshot.capture(_snapshot_context(true)))
	var diffs: int = 0
	for line in before:
		if not after.has(line):
			diffs += 1
			if diffs <= 20:
				print("  nur vorher:  ", line.left(400))
	for line in after:
		if not before.has(line):
			diffs += 1
			if diffs <= 40:
				print("  nur nachher: ", line.left(400))
	SaveGame.delete_slot(ROUNDTRIP_SLOT)
	print("Spielstand-Rundlauf: %s (%d Zeilen, %d Abweichungen)" % [
		"IDENTISCH" if diffs == 0 else "ABWEICHUNG", before.size(), diffs])
	_roundtrip_exit = 0 if diffs == 0 else 1
	# `roundtrip-run=<s>`: play on for that long after the load (does the restored
	# match keep running?), then quit.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("roundtrip-run="):
			_roundtrip_quit_at = GameState.match_time + float(arg.get_slice("=", 1))
			Engine.time_scale = 10.0
			Engine.max_physics_steps_per_frame = 40
			return
	get_tree().quit.call_deferred(_roundtrip_exit)


var _roundtrip_exit: int = 0
var _roundtrip_quit_at: float = -1.0


func _tick_roundtrip_run() -> void:
	if _roundtrip_quit_at < 0.0:
		return
	if GameState.match_time < _roundtrip_quit_at and not GameState.match_over:
		return
	_roundtrip_quit_at = -1.0
	var parts: PackedStringArray = PackedStringArray()
	for tribe in GameState.tribes:
		parts.append("Stamm %d: %d Anhänger, %d Gebäude, Kills %d/%d, gefallen %d" % [
			tribe.id, tribe.population(), tribe.buildings.size(), tribe.kills_by_golems,
			tribe.kills_other, tribe.units_lost])
	print("Spielstand-Rundlauf: weitergespielt bis %s — %s" % [
		TribeStats.format_time(GameState.match_time), "; ".join(parts)])
	get_tree().quit.call_deferred(_roundtrip_exit)


## Still of the end screen (2026-11-23, needs a real renderer — run WITHOUT
## --headless): `godot --path . res://scenes/main.tscn -- endscreen-shot=<png>`
## plays the match in 10x time-lapse until it is decided, waits for the overlay
## and saves the window as PNG, then quits. The start mission decides itself
## within ~1:30 game time (the blue golems clear the red range).
var _endscreen_shot_path: String = ""
var _endscreen_frames: int = 0


func _setup_endscreen_shot() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("endscreen-shot="):
			_endscreen_shot_path = arg.get_slice("=", 1)
			Engine.time_scale = 10.0
			Engine.max_physics_steps_per_frame = 40
			# A SceneTree signal: it fires while the end screen pauses the tree.
			get_tree().process_frame.connect(_poll_endscreen_shot)


func _poll_endscreen_shot() -> void:
	if not _end_screen.visible:
		return
	_endscreen_frames += 1
	if _endscreen_frames < 10:
		return
	get_tree().process_frame.disconnect(_poll_endscreen_shot)
	var err: Error = get_viewport().get_texture().get_image().save_png(_endscreen_shot_path)
	print("Endbildschirm-Standbild: %s (%s)" % [_endscreen_shot_path, error_string(err)])
	get_tree().quit()


## Short message in the middle of the play area (save/load feedback). Returns it.
func _notify(text: String) -> String:
	print(text)
	if _notice == null:
		_notice = Label.new()
		_notice.name = "SaveNotice"
		_notice.process_mode = Node.PROCESS_MODE_ALWAYS
		_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_notice.position.y = 80.0
		_notice.add_theme_font_size_override("font_size", 22)
		_notice.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		_notice.add_theme_color_override("font_outline_color", Color.BLACK)
		_notice.add_theme_constant_override("outline_size", 6)
		$UI.add_child(_notice)
	_notice.text = text
	_notice.modulate.a = 1.0
	_notice.visible = true
	if _notice_tween != null:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_notice_tween.tween_interval(NOTICE_DURATION)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)
	return text


func _unhandled_input(event: InputEvent) -> void:
	if _menu_mode:
		return   # the menu in front takes the input
	if event.is_action_pressed("quicksave"):
		save_game()
		return
	if event.is_action_pressed("quickload"):
		load_game()
		return
	if event.is_action_pressed("stress_test"):
		_queue_stress_batch()
		return
	if event.is_action_pressed("time_scale_toggle"):
		_cycle_time_scale()
		return
	if not debug_click_marker:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_place_debug_marker(event.position)


# --- Time-lapse (F10) -----------------------------------------------------------

## Cycles 1x -> 10x -> 100x game speed. max_physics_steps_per_frame is raised
## along with it so the physics (and with it the whole simulation, which runs
## in _physics_process ticks) actually keeps up with the scaled clock; the
## cap keeps single frames short enough that input (F10 again!) stays usable.
## At 1x the cap returns to the project default of 2 (phase 8: no catch-up
## death spiral in mass battles — overload degrades into slight slow motion).
func _cycle_time_scale() -> void:
	_time_scale_index = (_time_scale_index + 1) % TIME_SCALE_STEPS.size()
	var factor: float = TIME_SCALE_STEPS[_time_scale_index]
	Engine.time_scale = factor
	Engine.max_physics_steps_per_frame = 2 if factor <= 1.0 \
		else clampi(int(factor) * 4, 8, 120)
	print("Zeitraffer: %dx" % int(factor))


# --- Stress test (F9) ----------------------------------------------------------

## Queues STRESS_BATCH_TOTAL braves split over the tribes; _physics_process
## spawns them staggered over frames (tribes at their 1500 hard cap simply
## stop accepting spawns).
func _queue_stress_batch() -> void:
	var tribe_count: int = maxi(1, GameState.tribes.size())
	var per_tribe: int = int(ceil(float(STRESS_BATCH_TOTAL) / float(tribe_count)))
	for tribe_id in range(tribe_count):
		for i in range(per_tribe):
			_stress_pending.append(tribe_id)
	print("Stresstest: %d Einheiten in Warteschlange (gesamt danach: %d)" % [
		_stress_pending.size(), _unit_manager.units.size() + _stress_pending.size()])


func _physics_process(delta: float) -> void:
	_tick_overdrive_zoom(delta)
	_tick_roundtrip_run()
	if _roundtrip_at >= 0.0 and GameState.match_over:
		_roundtrip_at = -1.0
		print("Spielstand-Rundlauf: Partie schon entschieden (%s) — kein Rundlauf" % [
			TribeStats.format_time(GameState.match_time)])
		get_tree().quit.call_deferred(2)
	if _roundtrip_at >= 0.0 and GameState.match_time >= _roundtrip_at:
		_run_roundtrip_save()
	if _stress_match:
		_tick_stress_match(delta)
	if _stress_pending.is_empty():
		return
	var spawned: int = 0
	while spawned < STRESS_SPAWNS_PER_FRAME and not _stress_pending.is_empty():
		_spawn_stress_brave(_stress_pending.pop_back())
		spawned += 1
	if _stress_pending.is_empty():
		print("Stresstest: Spawnen fertig — %d Einheiten gesamt" % _unit_manager.units.size())


func _spawn_stress_brave(tribe_id: int) -> void:
	var nav: NavGrid = GameState.nav_grid
	var anchor: Vector2i = _stress_anchor(tribe_id)
	for attempt in range(24):
		var cell: Vector2i = anchor + Vector2i(
			_stress_rng.randi_range(-18, 18), _stress_rng.randi_range(-18, 18))
		if nav.is_cell_walkable(cell):
			_unit_manager.spawn_unit(BRAVE_SCENE, tribe_id, nav.cell_to_world(cell))
			return


## Stress-spawn quadrant anchor per tribe, scaled to the map size (the old
## fixed island coordinates missed the 256 maps).
func _stress_anchor(tribe_id: int) -> Vector2i:
	var s: int = GameState.terrain_data.size
	var lo: int = int(float(s) * 0.34)
	var hi: int = int(float(s) * 0.66)
	match tribe_id % 4:
		0: return Vector2i(lo, lo)
		1: return Vector2i(hi, lo)
		2: return Vector2i(lo, hi)
		_: return Vector2i(hi, hi)


func _place_debug_marker(screen_pos: Vector2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * 1000.0)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return
	if _marker == null:
		_marker = MeshInstance3D.new()
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.6
		sphere.height = 1.2
		_marker.mesh = sphere
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.1, 0.1)
		_marker.material_override = mat
		add_child(_marker)
	_marker.global_position = hit.position
