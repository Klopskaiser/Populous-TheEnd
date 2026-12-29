class_name Sidebar extends Control

## The complete, permanent UI shell in the style of Populous: The Beginning —
## a gold/brown panel down the left edge (fixed width, full height). Top to
## bottom: round minimap, shaman portrait, tab bar (buildings / spells /
## followers / crew), header (per-tribe population bars, population count,
## segmented mana bar, wood readout, growth slider), the active tab's content,
## and a menu panel with a pause button. All optics are procedural (see
## UiTheme); the layout is built in code in _ready() and wired via setup().
##
## The CREW tab shows the occupants of the single selected mannable object
## (hut / forester / workshop / watchtower / catapult) as icon buttons (click
## ejects) plus a production pause toggle; it auto-activates on selection and
## is greyed out otherwise. Displays are signal-driven (Events.*_changed); the
## follower counters and minimap overlay are throttled. SelectionManager and
## BuildMenu ignore mouse events over the panel via is_mouse_over_ui().

const PANEL_WIDTH: float = 260.0
const MINIMAP_SIZE: float = 236.0
## Min height of the tab content area. Kept low so the whole sidebar column fits
## into a 1080p (windowed) client area — with the tall fixed elements above
## (minimap, portrait, header) a large floor here pushes the lower rows and the
## menu button off-screen. Every tab is a ScrollContainer, so a small floor only
## means more scrolling on tiny windows; the area still expands (SIZE_EXPAND_FILL)
## to the full remaining height on taller windows.
const TAB_CONTENT_HEIGHT: float = 160.0
## Height of the shaman portrait stage, in the project's 1920x1080 layout units
## (canvas_items stretch scales them with the window: 72 units are 96 real pixels
## at 1440p). Equals the placeholder sprite at scale 3 (PlaceholderSprites.H * 3);
## bigger user sheets are scaled down INTO it so the sidebar column keeps its
## height — see TAB_CONTENT_HEIGHT on how tight the column is.
const PORTRAIT_HEIGHT: float = 72.0
## Tribe colour for the portrait, applied exactly as the world renderer applies
## it (UnitRenderer.SHADER): the L8 mask gates the multiply per pixel, so a sheet
## that ships an <anim>_mask.png keeps its unpainted parts, and a frame without a
## mask (every placeholder) gets the full multiply the portrait always had.
const PORTRAIT_TINT_SHADER: String = """
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D tint_mask : filter_nearest;
uniform vec4 veil : source_color = vec4(1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * mix(vec3(1.0), tint.rgb, texture(tint_mask, UV).r), tex.a) * veil;
}
"""
## Her picture while a mission keeps her off the map (shaman_away_note).
const PORTRAIT_AWAY_TINT: Color = Color(0.7, 0.75, 0.95, 0.7)
const TAB_SPELLS: int = 1
## Index of the auto-activating crew tab.
const TAB_CREW: int = 3
const MANA_SEGMENTS: int = 20
## Mana value that fills the whole segmented bar (display only).
## Full mana bar at this INCOME (mana/s) — with MANA_BASE_RATE 0.1 that is a
## population of 300. There is no stored mana to show any more (phase 10c).
const MANA_RATE_DISPLAY_CAP: float = 30.0
const FOLLOWER_INTERVAL: float = 0.3
## "Holz" counts wood in piles within this radius of any of the player's own
## buildings (delivered/stacked wood at the base), not the whole map.
const WOOD_NEAR_RADIUS: float = 12.0

## Follower rows: kind key -> German label.
const FOLLOWER_ROWS: Array[Dictionary] = [
	{"kind": &"brave", "name": "Gefolgsleute", "active": true},
	{"kind": &"technician", "name": "Techniker", "active": true},
	{"kind": &"warrior", "name": "Krieger", "active": true},
	{"kind": &"stag_warrior", "name": "Hirschkrieger", "active": true},
	{"kind": &"firewarrior", "name": "Feuerkrieger", "active": true},
	{"kind": &"preacher", "name": "Prediger", "active": true},
	{"kind": &"siege", "name": "Belagerungswaffe", "active": true},
	{"kind": &"fireram", "name": "Feuerrammen", "active": true},
	{"kind": &"flak", "name": "Bolzenwerfer Ausf. A", "active": true},
	{"kind": &"airship", "name": "Luftschiffe", "active": true},
	{"kind": &"golem", "name": "Goleminnen", "active": true},
	{"kind": &"shaman", "name": "Schamanin", "active": true},
]

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const TRAINING_HALL_SCENE: PackedScene = preload("res://scenes/buildings/training_hall.tscn")
const RITUAL_CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const FIREWARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/firewarrior_camp.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const AIRSHIP_WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const SAWMILL_SCENE: PackedScene = preload("res://scenes/buildings/sawmill.tscn")
const REINFORCED_WATCHTOWER_SCENE: PackedScene = preload(
	"res://scenes/buildings/reinforced_watchtower.tscn")
const WOOD_DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const STEAM_FACTORY_SCENE: PackedScene = preload("res://scenes/buildings/steam_factory.tscn")
const ANIMAL_FARM_SCENE: PackedScene = preload("res://scenes/buildings/animal_farm.tscn")
const NATURE_GROVE_SCENE: PackedScene = preload("res://scenes/buildings/nature_grove.tscn")

# --- Injected references (setup) --------------------------------------------
var _tribes: Array[Tribe] = []
var _player_id: int = 0
var _unit_manager: UnitManager = null
var _building_manager: BuildingManager = null
var _tree_manager: TreeManager = null
var _wood_pile_manager: WoodPileManager = null
var _tribe_commands: TribeCommands = null
var _build_menu: BuildMenu = null
var _selection: SelectionManager = null
var _spell_targeting: SpellTargeting = null
var _camera_rig: Node3D = null

# --- Widgets ----------------------------------------------------------------
var _panel: PanelContainer = null
var _minimap: Minimap = null
var _pop_label: Label = null
var _wood_label: Label = null
var _tribe_bars: Array[ProgressBar] = []
var _mana_segments: Array[ColorRect] = []
var _mana_label: Label = null   # numeric mana + income per second (phase 7i)
var _growth_slider: HSlider = null   # hut growth control (phase 7i)
var _growth_label: Label = null
## Tribe-wide hut-upgrade lock (phase 10f), header row under the growth control.
var _upgrades_check: CheckButton = null
var _tab_buttons: Array[Button] = []
var _tab_panels: Array[Control] = []
var _tab_content: Control = null
var _spell_ui: Dictionary = {}       # id -> {"button": Button, "pips": Array[ColorRect]}
var _follower_labels: Dictionary = {}  # kind -> Label
var _idle_button: Button = null
## Per-tribe vehicle-cap steppers (followers tab): one entry per vehicle type
## with {label, title, get_cap, set_cap, get_owned, limit}.
var _cap_steppers: Array[Dictionary] = []
## Build buttons with a prerequisite (entry "requires"): greyed out while the
## player's tribe has none of the required buildings standing.
var _gated_build_buttons: Array[Dictionary] = []
## Campaign missions (2026-12-20): build cell per building id, for apply_mission_limits().
var _build_cells: Dictionary = {}
## Per-tribe toggle (followers tab): military units auto-crew nearby ground vehicles.
var _auto_recrew_check: CheckButton = null
var _pause_menu: Control = null
## Crew tab widgets: occupants of the selected mannable object as icon buttons
## (click ejects) plus a production pause toggle.
var _crew_title: Label = null
var _crew_info: Label = null
var _crew_slot_buttons: Array[Button] = []
var _crew_pause_button: Button = null
## Workshop / wharf: one switch per product kind (2026-12-11 evening). Reached
## through the shop, but tribe-wide (Tribe.set_produces): every shop of the kind.
var _crew_produce_checks: Array[CheckButton] = []
var _crew_unload_button: Button = null   # airship "Absetzen an…" (unload arm)
var _crew_tech_button: Button = null   # vehicles: "Mit Technikern besetzen"
var _tank_dismount_button: Button = null   # steam tanks: "Techniker aussteigen"
var _flak_anchor_button: Button = null   # crossbow flak: "Verankern: an/aus"
var _golem_sit_button: Button = null   # golem "Hinsetzen" / "Aufstehen" (key V)
var _handbook: Handbook = null   # opened from the pause menu (2026-12-06)
var _ritual_mode_button: Button = null   # ritual chamber: golemin kills / mana (tribe-wide, 2026-12-06)
var _golem_stationary_button: Button = null   # golem "Stationär: an / aus" (crab walk, 2026-11-18)
## Edge detection for the crew tab's auto-switch: last polled target, the tab
## to return to on deselection, and the currently active tab index.
var _crew_target_obj: Object = null
const FLAK_ANCHOR_TIP: String = "An: er stellt sich ab und bleibt verankert, bis du es" \
	+ " wieder ausschaltest — fährt nicht (Fahrbefehle werden ignoriert) und schießt nur auf" \
	+ " Ziele im Schwenkbereich des Turms (±100°) und in Reichweite. Gilt nur, solange seine" \
	+ " eigene Besatzung ihn bedient."
var _crew_return_tab: int = 0
var _active_tab: int = 0
## Shaman portrait (below the minimap, Populous style): full live-animated
## figure + health bar; click centres the camera on her and selects ONLY her.
var _portrait_sprite: AnimatedSprite2D = null
## Mask frames parallel to _portrait_sprite.sprite_frames, feeding the portrait's
## tint shader (see _build_shaman_portrait).
var _portrait_masks: SpriteFrames = null
## Uniform frame size of the portrait art (placeholder or user sheet).
var _portrait_cell: Vector2i = Vector2i.ZERO
## Sprite kind the portrait currently shows (phase 10n, Shaman.look_for).
var _portrait_kind: StringName = &""
var _portrait_hp: ProgressBar = null
var _portrait_status: Label = null

var _follower_timer: float = 0.0

## Single instance for the static mouse guard.
static var _instance: Sidebar = null


# --- Static, headless-testable helpers ---------------------------------------

## Whether the pointer is currently over the sidebar panel (used by
## SelectionManager/BuildMenu to ignore clicks that start over the UI).
static func is_mouse_over_ui() -> bool:
	if _instance == null or not is_instance_valid(_instance) or not _instance.visible:
		return false
	var panel: PanelContainer = _instance._panel
	if panel == null:
		return false
	return panel.get_global_rect().has_point(panel.get_global_mouse_position())


## Filled segment count of the mana bar from a mana value, capped at `segments`.
static func mana_segments(mana: float, cap: float, segments: int) -> int:
	if cap <= 0.0 or segments <= 0:
		return 0
	return clampi(int(floor(mana / cap * float(segments))), 0, segments)


# --- Charge gauge: rate sweep + ETA (phase 10k) --------------------------------
## Sweep period bounds (seconds for one gold pass) and the log mapping constants.
const CHARGE_SWEEP_MIN: float = 0.3
const CHARGE_SWEEP_MAX: float = 2.5
const CHARGE_SWEEP_SLOPE: float = 0.35
const CHARGE_SWEEP_BASE: float = 0.3
## The remaining time is spelled out from here on — below that the bar says it.
const CHARGE_ETA_MIN_SECONDS: float = 30.0


## Period (seconds) of one gold sweep, derived from the seconds left until the
## next charge. LOGARITHMIC on purpose: with the 10k costs the remaining times
## span three orders of magnitude (~1 s for a lone fireball, ~900 s for a volcano
## on a full bar). A linear mapping would make every slow spell look identical,
## which is exactly the information the sweep is supposed to carry.
##
## Pure and static — exhaustively testable headless (pattern: pip_state).
static func sweep_period(remaining_s: float) -> float:
	if not is_finite(remaining_s):
		return CHARGE_SWEEP_MAX   # nothing charging — the bar is frozen anyway
	if remaining_s <= 0.0:
		return CHARGE_SWEEP_MIN   # about to pop: the fastest sweep, not the slowest
	var mapped: float = CHARGE_SWEEP_SLOPE * (log(remaining_s + 1.0) / log(10.0)) \
		+ CHARGE_SWEEP_BASE
	return clampf(mapped, CHARGE_SWEEP_MIN, CHARGE_SWEEP_MAX)


## Remaining time as shown in the cell: "" below the threshold (the bar speaks),
## seconds up to a minute, m:ss above. INF (nothing charging) also yields "".
static func charge_eta_text(remaining_s: float) -> String:
	if not is_finite(remaining_s) or remaining_s < CHARGE_ETA_MIN_SECONDS:
		return ""
	if remaining_s < 60.0:
		return "%ds" % int(round(remaining_s))
	var total: int = int(round(remaining_s))
	return "%d:%02d" % [total / 60, total % 60]


## Charge-pip display state: how many pips are full, how many empty, and the
## fill fraction of the next (partial) pip. When all charges are full the
## progress is 0 (nothing is charging).
static func pip_state(charges: int, max_charges: int, charge_progress: float) -> Dictionary:
	var full: int = clampi(charges, 0, max_charges)
	var empty: int = max_charges - full
	var progress: float = 0.0 if full >= max_charges else clampf(charge_progress, 0.0, 1.0)
	return {"filled": full, "empty": empty, "progress": progress}


## Bar length fractions (0..1) proportional to each tribe's population,
## normalised to the largest tribe. All-zero populations yield all zeros
## (no division by zero).
static func tribe_bar_fractions(populations: Array[int]) -> Array[float]:
	var result: Array[float] = []
	var top: int = 0
	for p in populations:
		top = maxi(top, p)
	for p in populations:
		result.append(0.0 if top <= 0 else float(p) / float(top))
	return result


## Registry for the building tab. Disabled entries have no scene (so they yield
## no start_placement target); the hut entry references the Hut scene and cost.
## The ritual chamber comes last — a regular building since 2026-11-22 (the
## experimental option in the main menu is gone, user spec).
static func default_build_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = _base_build_entries()
	entries.append({"id": &"ritual_chamber", "name": "Ritualkammer",
		"scene": RITUAL_CHAMBER_SCENE, "icon": &"ritual_chamber",
		"wood_cost": RitualChamber.WOOD_COST, "enabled": true,
		"requires": "Wachturm"})
	return entries


static func _base_build_entries() -> Array[Dictionary]:
	return [
		{"id": &"hut", "name": "Hütte", "scene": HUT_SCENE, "icon": &"hut",
			"wood_cost": Hut.WOOD_COST, "enabled": true, "hotkey": "H"},
		{"id": &"warrior_camp", "name": "Kaserne", "scene": WARRIOR_CAMP_SCENE,
			"icon": &"warrior_camp", "wood_cost": WarriorCamp.WOOD_COST, "enabled": true},
		{"id": &"firewarrior_camp", "name": "Feuertempel", "scene": FIREWARRIOR_CAMP_SCENE,
			"icon": &"firewarrior_camp", "wood_cost": FirewarriorCamp.WOOD_COST, "enabled": true},
		{"id": &"temple", "name": "Tempel", "scene": TEMPLE_SCENE,
			"icon": &"temple", "wood_cost": Temple.WOOD_COST, "enabled": true},
		{"id": &"training_hall", "name": "Ausbildungshalle", "scene": TRAINING_HALL_SCENE,
			"icon": &"training_hall", "wood_cost": TrainingHall.WOOD_COST, "enabled": true},
		{"id": &"forester", "name": "Försterei", "scene": FORESTER_SCENE,
			"icon": &"forester", "wood_cost": Forester.WOOD_COST, "enabled": true,
			"requires": "Kaserne"},
		# Natur path (2026-12-20 night): meat for the breeding buff.
		{"id": &"animal_farm", "name": "Tierzucht (Fleisch für mehr Nachwuchs)",
			"scene": ANIMAL_FARM_SCENE, "icon": &"animal_farm",
			"wood_cost": AnimalFarm.FARM_WOOD_COST, "enabled": true, "requires": "Försterei"},
		{"id": &"nature_grove", "name": "Naturhain (Hirschkrieger, je 2 Braves)",
			"scene": NATURE_GROVE_SCENE, "icon": &"nature_grove",
			"wood_cost": NatureGrove.WOOD_COST, "enabled": true, "requires": "Tierzucht"},
		# Combination shops (2026-12-11); the fire-ram workshop is retired.
		{"id": &"workshop", "name": "Werkstatt (Katapulte, Feuerrammen)",
			"scene": WORKSHOP_SCENE, "icon": &"workshop", "wood_cost": Workshop.WOOD_COST,
			"enabled": true},
		{"id": &"airship_wharf", "name": "Luftschiffwerft (Luftschiffe, Bolzenwerfer Ausf. A; nur Techniker)",
			"scene": AIRSHIP_WHARF_SCENE, "icon": &"airship_wharf",
			"wood_cost": AirshipWharf.WHARF_WOOD_COST, "enabled": true,
			"requires": "Ausbildungshalle"},
		{"id": &"watchtower", "name": "Wachturm", "scene": WATCHTOWER_SCENE,
			"icon": &"watchtower", "wood_cost": Watchtower.WOOD_COST, "enabled": true,
			"requires": "Tempel oder Feuertempel"},
		# Bretter (Paket 2, 2026-12-20): the sawmill and the board tower.
		{"id": &"sawmill", "name": "Sägewerk (sägt Bretter aus Holz)", "scene": SAWMILL_SCENE,
			"icon": &"sawmill", "wood_cost": Sawmill.SAWMILL_WOOD_COST, "enabled": true,
			"requires": "Ausbildungshalle"},
		{"id": &"reinforced_watchtower", "name": "Verstärkter Wachturm (aus Brettern)",
			"scene": REINFORCED_WATCHTOWER_SCENE, "icon": &"reinforced_watchtower",
			"wood_cost": ReinforcedWatchtower.BOARD_COST, "boards": true, "enabled": true,
			"requires": "Sägewerk"},
		# Paket 3 (2026-12-20 night): the steam tank factory, built from boards.
		{"id": &"steam_factory", "name": "Dampfmaschinenhalle (Dampfpanzer, Bolzenwerfer Ausf. B; nur Techniker)",
			"scene": STEAM_FACTORY_SCENE, "icon": &"steam_factory",
			"wood_cost": SteamFactory.FACTORY_BOARD_COST, "boards": true, "enabled": true,
			"requires": "Sägewerk"},
		{"id": &"wood_depot", "name": "Holzstation", "scene": WOOD_DEPOT_SCENE,
			"icon": &"wood_depot", "wood_cost": WoodDepot.WOOD_COST, "enabled": true},
	]


## Order matches SpellTargeting.HOTKEY_SPELLS (hotkeys 1-9 and 0 for slot 10).
static func default_spell_entries() -> Array[Dictionary]:
	return [
		{"id": &"fireball", "name": "Feuerball", "icon": &"fireball",
			"max_charges": 4, "hotkey": "1"},
		{"id": &"lightning", "name": "Blitz", "icon": &"lightning",
			"max_charges": 4, "hotkey": "2"},
		{"id": &"swarm", "name": "Insektenschwarm", "icon": &"swarm",
			"max_charges": 4, "hotkey": "3"},
		{"id": &"landbridge", "name": "Landbrücke", "icon": &"landbridge",
			"max_charges": 4, "hotkey": "4"},
		{"id": &"tornado", "name": "Tornado", "icon": &"tornado",
			"max_charges": 3, "hotkey": "5"},
		{"id": &"earthquake", "name": "Erdbeben", "icon": &"earthquake",
			"max_charges": 2, "hotkey": "6"},
		{"id": &"volcano", "name": "Vulkan", "icon": &"volcano",
			"max_charges": 1, "hotkey": "7"},
		{"id": &"firestorm", "name": "Feuerregen", "icon": &"firestorm",
			"max_charges": 2, "hotkey": "8"},
		{"id": &"flatten", "name": "Ebene", "icon": &"flatten",
			"max_charges": 3, "hotkey": "9"},
		{"id": &"sink", "name": "Absinken", "icon": &"sink",
			"max_charges": 3, "hotkey": "0"},
		{"id": &"supertornado", "name": "Supertornado", "icon": &"supertornado",
			"max_charges": 1, "hotkey": "ß"},
		{"id": &"hypnosis", "name": "Hypnose", "icon": &"hypnosis",
			"max_charges": Balance.SPELL_HYPNOSIS_MAX_CHARGES, "hotkey": "´"},
		{"id": &"golem", "name": "Golemin beschwören", "icon": &"golem",
			"max_charges": Balance.SPELL_GOLEM_MAX_CHARGES, "hotkey": "X",
			"requires": "Ritualkammer"},
		{"id": &"demon_golem", "name": "Dämonengolemin beschwören", "icon": &"demon_golem",
			"max_charges": Balance.SPELL_DEMON_GOLEM_MAX_CHARGES, "hotkey": "C",
			"requires": "Ritualkammer"},
		{"id": &"genesis_golem", "name": "Genesisgolemin beschwören", "icon": &"genesis_golem",
			"max_charges": Balance.SPELL_GENESIS_GOLEM_MAX_CHARGES, "hotkey": "Y",
			"requires": "Ritualkammer"},
		{"id": &"tree_growth", "name": "Baumwachstum", "icon": &"tree_growth",
			"max_charges": Balance.SPELL_TREE_GROWTH_MAX_CHARGES, "hotkey": "N",
			"requires": "Sägewerk"},
		{"id": &"angel_golem", "name": "Engelsgolemin beschwören", "icon": &"angel_golem",
			"max_charges": Balance.SPELL_ANGEL_GOLEM_MAX_CHARGES, "hotkey": "M",
			"requires": "Ritualkammer"},
		{"id": &"god_vision", "name": "Göttervision", "icon": &"god_vision",
			"max_charges": Balance.SPELL_GOD_VISION_MAX_CHARGES, "hotkey": "O",
			"requires": "Verstärkter Wachturm"},
		{"id": &"stampede", "name": "Stampede", "icon": &"stampede",
			"max_charges": Balance.SPELL_STAMPEDE_MAX_CHARGES, "hotkey": "U",
			"requires": "Försterei"},
	]


# --- Lifecycle --------------------------------------------------------------

func _ready() -> void:
	_instance = self
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Runs while the tree is paused so Esc/Fortsetzen can unpause the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_build_pause_menu()
	var events: Node = get_node_or_null("/root/Events")
	if events != null:
		events.population_changed.connect(_on_population_changed)
		events.mana_changed.connect(_on_mana_changed)
		events.stockpile_changed.connect(_on_stockpile_changed)
		events.spell_charges_changed.connect(_on_spell_charges_changed)


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


## Wires the sidebar to the game and does the initial refresh. Called by Main
## after all managers exist.
func setup(p_tribes: Array[Tribe], p_player_id: int, p_unit_manager: UnitManager,
		p_building_manager: BuildingManager, p_tree_manager: TreeManager,
		p_wood_pile_manager: WoodPileManager, p_tribe_commands: TribeCommands,
		p_build_menu: BuildMenu, p_selection: SelectionManager,
		p_camera_rig: Node3D, p_terrain_data: TerrainData,
		p_spell_targeting: SpellTargeting = null) -> void:
	_tribes = p_tribes
	_player_id = p_player_id
	_unit_manager = p_unit_manager
	_building_manager = p_building_manager
	_tree_manager = p_tree_manager
	_wood_pile_manager = p_wood_pile_manager
	_tribe_commands = p_tribe_commands
	_build_menu = p_build_menu
	_selection = p_selection
	_spell_targeting = p_spell_targeting
	_camera_rig = p_camera_rig

	var look: WorldLook = WorldLook.for_map(GameState.map_id)
	_minimap.water_color = look.minimap_water
	_minimap.water_deep_color = look.minimap_water_deep
	_minimap.ground_tint = look.ground_tint
	_minimap.ground_tint_strength = look.ground_tint_strength
	_minimap.setup(p_terrain_data, p_unit_manager, p_building_manager,
		p_tree_manager, p_camera_rig, MapGenerator.round_mask(GameState.map_id))
	_refresh_tribe_bars()
	var player: Tribe = _tribes[_player_id] if _player_id < _tribes.size() else null
	if player != null:
		_set_population(player.population(), player.housing_capacity())
		_set_mana(player.mana)
		if _growth_slider != null:
			_growth_slider.set_value_no_signal(float(int(player.growth_mode)))
		if _upgrades_check != null:
			_upgrades_check.set_pressed_no_signal(player.upgrades_allowed)
	_update_growth_label()
	_refresh_wood_near_base()
	_refresh_spells()
	_refresh_portrait()


func _process(delta: float) -> void:
	_refresh_crew_tab()   # responsive to selection changes (cheap: a few widgets)
	_advance_charge_sweeps(delta)   # every frame: the sweep must look continuous
	_pulse_spell_hint(delta)
	_sync_portrait_rest()   # every frame: it shows single frames of the idle run
	_follower_timer -= delta
	if _follower_timer <= 0.0:
		_follower_timer = FOLLOWER_INTERVAL
		_refresh_followers()
		_refresh_wood_near_base()
		_refresh_spells()
		_refresh_portrait()
		_update_growth_label()


## Advances the gold rate bars. Runs EVERY frame (not on the throttled refresh)
## so the sweep is smooth; a spell that is full or switched off keeps its phase,
## which reads as "paused" instead of "empty".
func _advance_charge_sweeps(delta: float) -> void:
	for id in _spell_ui:
		var ui: Dictionary = _spell_ui[id]
		var rate: ColorRect = ui.get("rate") as ColorRect
		if rate == null:
			continue
		if not bool(ui.get("sweeping", false)):
			continue
		var period: float = maxf(float(ui.get("period", CHARGE_SWEEP_MAX)), 0.01)
		var phase: float = fposmod(float(ui.get("phase", 0.0)) + delta / period, 1.0)
		ui["phase"] = phase
		rate.anchor_right = phase
		rate.offset_right = 0.0


## The spell a mission points the player to (campaign I.2, 2026-12-22): its button
## glows golden in a slow beat until the hint is taken back. &"" = none.
var _hinted_spell: StringName = &""
var _hint_time: float = 0.0


## Where the minimap shows the goal of a mission (Callable -> Vector3, INF = none).
func show_goal_marker(where: Callable) -> void:
	_minimap.goal_marker = where


func set_spell_hint(spell_id: StringName, on: bool) -> void:
	if not on and _hinted_spell != spell_id:
		return
	_set_hint_glow(0.0)
	_hinted_spell = spell_id if on else &""
	_hint_time = 0.0
	if on:
		_select_tab(TAB_SPELLS)   # the pulsing button has to be in sight


func _pulse_spell_hint(delta: float) -> void:
	if _hinted_spell == &"":
		return
	_hint_time += delta
	_set_hint_glow(0.5 - 0.5 * cos(_hint_time * TAU / 1.1))


## self_modulate, so the dimming of a paused cell (modulate) stays as it is.
func _set_hint_glow(share: float) -> void:
	if not _spell_ui.has(_hinted_spell):
		return
	((_spell_ui[_hinted_spell] as Dictionary)["button"] as Button).self_modulate = \
		Color.WHITE.lerp(Color(2.2, 1.6, 0.6), share)


# --- UI construction --------------------------------------------------------

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.offset_right = PANEL_WIDTH
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	add_child(_panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	_panel.add_child(root)

	_build_minimap(root)
	_build_shaman_portrait(root)
	_build_tab_bar(root)
	_build_header(root)
	_build_tab_content(root)
	_build_menu_panel(root)
	_select_tab(0)


func _build_minimap(root: Control) -> void:
	_minimap = Minimap.new()
	_minimap.name = "Minimap"
	_minimap.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	var wrap: CenterContainer = CenterContainer.new()
	wrap.add_child(_minimap)
	root.add_child(wrap)


## Populous-style shaman portrait below the minimap: the whole figure with her
## CURRENT animation (front view, tribe-coloured) over a health bar. While she
## is dead it shows the corpse pose and the respawn countdown. Clicking it
## centres the camera on her and selects ONLY her.
func _build_shaman_portrait(root: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ShamanPortrait"
	panel.add_theme_stylebox_override("panel", UiTheme.inset_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.tooltip_text = "Schamanin: Klick zentriert die Kamera und wählt nur sie aus"
	panel.gui_input.connect(_on_portrait_gui_input)
	root.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks land on the panel
	panel.add_child(vb)

	# Stage for the animated figure (AnimatedSprite2D is a Node2D, so it lives
	# inside a plain Control and is re-centred whenever the stage resizes).
	# 72 px = exactly the sprite height (24 px x scale 3): no dead space below.
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(0, 72)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stage)
	_portrait_sprite = AnimatedSprite2D.new()
	# Same sheet-or-placeholder decision as the game world: whatever the player
	# put into assets/units/shaman/ shows up in here too. Going straight to
	# PlaceholderSprites (as this did until 2026-09-04) made the portrait the one
	# code path that never looked at assets/ — delivered art stayed invisible.
	_apply_portrait_look(&"shaman")
	_portrait_sprite.material = _make_portrait_material()
	_portrait_sprite.animation = &"idle_front"
	_portrait_sprite.play()
	_portrait_sprite.frame_changed.connect(_update_portrait_mask)
	_portrait_sprite.animation_changed.connect(_update_portrait_mask)
	_update_portrait_mask()
	stage.add_child(_portrait_sprite)
	# Scale and filter belong here, not above: at build time the stage is still
	# (0, 0), and both depend on how the art fits into it.
	stage.resized.connect(func() -> void:
		_portrait_sprite.position = stage.size * 0.5
		var s: float = portrait_scale(_portrait_cell, stage.size)
		_portrait_sprite.scale = Vector2(s, s)
		_portrait_sprite.texture_filter = portrait_filter(s))

	_portrait_hp = ProgressBar.new()
	_portrait_hp.show_percentage = false
	_portrait_hp.custom_minimum_size = Vector2(0, 8)
	_portrait_hp.max_value = 1.0
	_portrait_hp.value = 1.0
	_portrait_hp.add_theme_stylebox_override("background", UiTheme.inset_style())
	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.35, 0.8, 0.3)
	hp_fill.set_corner_radius_all(2)
	_portrait_hp.add_theme_stylebox_override("fill", hp_fill)
	vb.add_child(_portrait_hp)

	# Hidden while empty (alive shaman) so it does not reserve a blank row
	# below the health bar; _refresh_portrait toggles it.
	_portrait_status = Label.new()
	_portrait_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_status.add_theme_color_override("font_color", UiTheme.TEXT)
	_portrait_status.text = ""
	_portrait_status.visible = false
	vb.add_child(_portrait_status)


## Material carrying the tribe tint; the mask texture is swapped per frame by
## _update_portrait_mask.
func _make_portrait_material() -> ShaderMaterial:
	var shader: Shader = Shader.new()
	shader.code = PORTRAIT_TINT_SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", Color.WHITE)
	mat.set_shader_parameter("tint_mask", UnitSpriteLibrary.white_mask_texture())
	return mat


## Points the shader at the mask of the frame currently on screen. The mask
## SpriteFrames is frame-for-frame parallel to the colour one, so the current
## animation + frame index address it directly.
func _update_portrait_mask() -> void:
	if _portrait_sprite == null or _portrait_masks == null:
		return
	var mat: ShaderMaterial = _portrait_sprite.material as ShaderMaterial
	if mat == null:
		return
	var anim: StringName = _portrait_sprite.animation
	var tex: Texture2D = UnitSpriteLibrary.white_mask_texture()
	if _portrait_masks.has_animation(anim) \
			and _portrait_sprite.frame < _portrait_masks.get_frame_count(anim):
		tex = _portrait_masks.get_frame_texture(anim, _portrait_sprite.frame)
	mat.set_shader_parameter("tint_mask", tex)


## Uniform scale that fits one frame of the portrait art into its stage: the
## stage HEIGHT decides (the sidebar column may not grow), the width can only
## lower the result. Pure and static so the sizing rule is assertable headless.
## The placeholder cell (16x24) in the 72-unit stage lands on exactly 3.0.
static func portrait_scale(cell: Vector2i, stage: Vector2) -> float:
	if cell.x <= 0 or cell.y <= 0 or stage.y <= 0.0:
		return 1.0
	var s: float = stage.y / float(cell.y)
	if stage.x > 0.0:
		s = minf(s, stage.x / float(cell.x))
	return s


## Pixel art only keeps hard edges when it is magnified; art taller than the
## stage (a 96 px sheet in 72 units) is SHRUNK, and nearest-neighbour would drop
## pixel rows unevenly and make the walk cycle crawl. Filter those, keep the
## placeholder's exact 3.0 magnification crisp.
static func portrait_filter(scale: float) -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_NEAREST if scale >= 1.0 \
		else CanvasItem.TEXTURE_FILTER_LINEAR


func _build_tab_bar(root: Control) -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	root.add_child(bar)
	var defs: Array = [
		{"icon": &"house", "tip": "Gebäude"},
		{"icon": &"star", "tip": "Zauber"},
		{"icon": &"people", "tip": "Gefolgsleute"},
		{"icon": &"crew", "tip": "Besatzung"},
	]
	for i in range(defs.size()):
		var b: Button = Button.new()
		b.toggle_mode = true
		b.icon = UiTheme.icon(defs[i]["icon"])
		b.tooltip_text = defs[i]["tip"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(b)
		var idx: int = i
		b.pressed.connect(func() -> void: _select_tab(idx))
		bar.add_child(b)
		_tab_buttons.append(b)


func _build_header(root: Control) -> void:
	var header: PanelContainer = PanelContainer.new()
	header.add_theme_stylebox_override("panel", UiTheme.inset_style())
	root.add_child(header)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	header.add_child(vb)

	# Per-tribe population bars.
	var bars: VBoxContainer = VBoxContainer.new()
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_theme_constant_override("separation", 2)
	vb.add_child(bars)
	for i in range(Unit.TRIBE_COLORS.size()):
		var pb: ProgressBar = _make_tribe_bar(Unit.TRIBE_COLORS[i])
		bars.add_child(pb)
		_tribe_bars.append(pb)

	_pop_label = Label.new()
	_pop_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_pop_label.text = "Bevölkerung: 0/0"
	vb.add_child(_pop_label)

	_wood_label = Label.new()
	_wood_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_wood_label.text = "Holz: 0"
	vb.add_child(_wood_label)

	# Segmented mana bar.
	var mana_row: HBoxContainer = HBoxContainer.new()
	mana_row.add_theme_constant_override("separation", 2)
	vb.add_child(mana_row)
	for i in range(MANA_SEGMENTS):
		var seg: ColorRect = ColorRect.new()
		seg.custom_minimum_size = Vector2(0, 10)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.color = _mana_empty_color()
		mana_row.add_child(seg)
		_mana_segments.append(seg)

	# Numeric mana readout + income per second (phase 7i).
	_mana_label = Label.new()
	_mana_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_mana_label.text = "Mana: 0  (+0.0/s)"
	vb.add_child(_mana_label)

	# Growth control (phase 7i): 0 = Kein, 1 = Minimal, 2 = Maximum hut manning.
	var growth_row: HBoxContainer = HBoxContainer.new()
	growth_row.add_theme_constant_override("separation", 6)
	vb.add_child(growth_row)
	var gl: Label = Label.new()
	gl.text = "Wachstum"
	gl.add_theme_color_override("font_color", UiTheme.TEXT)
	growth_row.add_child(gl)
	_growth_slider = HSlider.new()
	_growth_slider.min_value = 0.0
	_growth_slider.max_value = 2.0
	_growth_slider.step = 1.0
	_growth_slider.custom_minimum_size = Vector2(90, 16)
	_growth_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_growth_slider.value_changed.connect(_on_growth_changed)
	growth_row.add_child(_growth_slider)
	_growth_label = Label.new()
	_growth_label.add_theme_color_override("font_color", UiTheme.GOLD)
	_growth_label.text = "Maximum  (+0/min)"
	vb.add_child(_growth_label)

	# Tribe-wide hut-upgrade lock (phase 10f), right below the growth control it
	# belongs with. The long label must NOT dictate the panel width — wrap and clip
	# it, or its minimum width pushes the whole header past the panel edge (same
	# lesson as the auto-recrew toggle in the followers tab).
	_upgrades_check = CheckButton.new()
	_upgrades_check.text = "Ausbau erlauben"
	_upgrades_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrades_check.clip_text = true
	_upgrades_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_upgrades_check.tooltip_text = "Hütten bauen sich selbst in vier Stufen zum" \
		+ " Wohnpalast aus (je 5 Holz). Aus: fällige Ausbauten warten, die" \
		+ " Besatzung bleibt in der Hütte und produziert weiter. Gilt für den" \
		+ " ganzen Stamm; eine einzelne Hütte lässt sich über ihren Pause-Knopf" \
		+ " sperren."
	UiTheme.style_button(_upgrades_check)
	_upgrades_check.set_pressed_no_signal(true)
	_upgrades_check.toggled.connect(_on_upgrades_toggled)
	vb.add_child(_upgrades_check)


func _make_tribe_bar(color: Color) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 8)
	pb.max_value = 1.0
	pb.value = 0.0
	pb.add_theme_stylebox_override("background", UiTheme.inset_style())
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("fill", fill)
	return pb


func _build_tab_content(root: Control) -> void:
	var content: Control = Control.new()
	# Takes all remaining panel height (min height for short windows); every tab
	# also scrolls as a safety net.
	content.custom_minimum_size = Vector2(0, TAB_CONTENT_HEIGHT)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.clip_contents = true
	root.add_child(content)
	_tab_content = content
	_tab_panels.append(_build_building_tab())
	_tab_panels.append(_build_spell_tab())
	_tab_panels.append(_build_followers_tab())
	_tab_panels.append(_build_crew_tab())
	for p in _tab_panels:
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		content.add_child(p)


func _build_building_tab() -> Control:
	# Icon grid like the spell tab: two cells per row, wood cost below the icon,
	# name/hotkey in the tooltip.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	for entry in default_build_entries():
		grid.add_child(_make_build_cell(entry))
	scroll.add_child(grid)
	return scroll


func _make_build_cell(entry: Dictionary) -> Control:
	var cell: VBoxContainer = VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var b: Button = Button.new()
	b.icon = UiTheme.icon(entry["icon"])
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tip: String = entry["name"]
	if entry.has("hotkey"):
		tip += "  [%s]" % entry["hotkey"]
	b.tooltip_text = tip if entry["enabled"] else "%s — ab Phase 5" % entry["name"]
	b.disabled = not entry["enabled"]
	UiTheme.style_button(b)
	if entry["enabled"]:
		var scene: PackedScene = entry["scene"]
		b.pressed.connect(func() -> void: _on_build_pressed(scene))
		if entry.has("requires"):
			b.tooltip_text = "%s\nBenötigt: %s" % [tip, entry["requires"]]
			_gated_build_buttons.append({"button": b, "id": entry["id"], "tip": tip,
				"requires": entry["requires"]})
	cell.add_child(b)

	var cost: Label = Label.new()
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_color_override("font_color",
		UiTheme.TEXT if entry["enabled"] else UiTheme.TEXT_DIM)
	cost.text = "%d %s" % [int(entry["wood_cost"]),
		"Bretter" if bool(entry.get("boards", false)) else "Holz"]
	cell.add_child(cost)
	_build_cells[entry["id"]] = cell
	return cell


## Campaign missions (user spec 2026-12-20): the tech tree opens over the journey, so
## the tabs show only what the mission allows. Buildings and spells outside the two
## lists lose their cell; the rule itself sits in Tribe (mission_limits, set_spells).
func apply_mission_limits(buildings: Array[StringName], spells: Array[StringName]) -> void:
	for id in _build_cells:
		(_build_cells[id] as Control).visible = id in buildings
	for id in _spell_ui:
		var cell: Control = (_spell_ui[id] as Dictionary).get("cell") as Control
		if cell != null:
			cell.visible = id in spells


func _build_spell_tab() -> Control:
	# Scrolls like the building tab so all rows stay reachable when the tab
	# content area is compact (short windows / 1080p).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	for entry in default_spell_entries():
		grid.add_child(_make_spell_cell(entry))
	scroll.add_child(grid)
	return scroll


func _make_spell_cell(entry: Dictionary) -> Control:
	var cell: VBoxContainer = VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var pip_row: HBoxContainer = HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 2)
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	# Decoration only: the pips must not swallow the cell's right-click
	# (MOUSE_FILTER_STOP is the default and blocks the bubbling, see below).
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pips: Array[ColorRect] = []
	for i in range(int(entry["max_charges"])):
		var pip: ColorRect = ColorRect.new()
		pip.custom_minimum_size = Vector2(6, 5)
		pip.color = _pip_empty_color()
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_row.add_child(pip)
		pips.append(pip)
	cell.add_child(pip_row)

	var b: Button = Button.new()
	b.icon = UiTheme.icon(entry["icon"])
	var tip: String = "%s  [%s]\nRechtsklick: Aufladen an/aus" \
		% [entry["name"], entry.get("hotkey", "")]
	b.tooltip_text = tip
	b.disabled = true   # enabled by set_spell_state once a charge is stored
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# PASS, not the default STOP: a Control with STOP ends the gui_input
	# bubbling even for events it does not handle at all. The button ignores
	# right-clicks (and a disabled one ignores everything), so with STOP the
	# cell below never saw the toggle click — the first version of this simply
	# did nothing (user report). PASS keeps the left-click working and lets the
	# right-click travel on to the cell.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	UiTheme.style_button(b)
	var spell_id: StringName = entry["id"]
	b.pressed.connect(func() -> void: _on_spell_pressed(spell_id))
	cell.add_child(b)

	# Charge bar (phase 10c): the fill toward the NEXT charge. Every active
	# spell charges at once now, so each one needs its own progress — a single
	# shared pip could no longer show it.
	var bar_bg: ColorRect = ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0, 3)
	bar_bg.color = _pip_empty_color()
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE   # decoration only
	# Two bars like the original game (phase 10k): a GOLD rate bar that sweeps
	# 0->1 over and over, and the BLUE real progress on top of it. Since later
	# children draw over earlier ones, the blue fill covers the gold on its own
	# length — so the sweep is only visible in the still-open part of the gauge,
	# exactly the original's look, with no arithmetic. The sweep SPEED carries the
	# charging rate: with 10k costs a single bar can sit still for minutes.
	var bar_rate: ColorRect = _make_bar_layer(UiTheme.GOLD)
	bar_bg.add_child(bar_rate)
	var bar_fill: ColorRect = _make_bar_layer(UiTheme.CHARGE_BLUE)
	bar_bg.add_child(bar_fill)
	cell.add_child(bar_bg)

	# Remaining time for the next charge, shown only when waiting is a decision
	# (see CHARGE_ETA_MIN_SECONDS). Overlays the cell's bottom-right corner.
	var eta: Label = Label.new()
	eta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eta.add_theme_font_size_override("font_size", 9)
	eta.add_theme_color_override("font_color", UiTheme.TEXT)
	eta.add_theme_color_override("font_outline_color", UiTheme.BROWN_DARK)
	eta.add_theme_constant_override("outline_size", 3)
	eta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	eta.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	eta.offset_top = -13.0
	eta.offset_bottom = -3.0
	eta.offset_right = -3.0
	eta.visible = false
	b.add_child(eta)

	# Right-click anywhere on the cell toggles the spell's charging. The handler
	# sits on the CELL (the button and the decorations pass their events on, see
	# their mouse_filter above), so the whole tile is a valid target.
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.gui_input.connect(func(event: InputEvent) -> void:
		_on_spell_cell_input(event, spell_id))

	_spell_ui[entry["id"]] = {"button": b, "pips": pips, "bar": bar_fill,
		"cell": cell, "rate": bar_rate, "eta": eta, "tip": tip,
		"requires": String(entry.get("requires", "")),
		"phase": 0.0, "period": CHARGE_SWEEP_MAX, "sweeping": false}
	return cell


## One full-height bar layer inside the charge gauge, left-anchored and driven
## through anchor_right.
func _make_bar_layer(color: Color) -> ColorRect:
	var bar: ColorRect = ColorRect.new()
	bar.color = color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_top = 0.0
	bar.anchor_right = 0.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 0.0
	bar.offset_top = 0.0
	bar.offset_right = 0.0
	bar.offset_bottom = 0.0
	return bar


## Right-click on a spell cell: stop/resume paying mana into it. Stored charges
## stay castable and the partial fill is kept (Tribe.set_spell_active).
func _on_spell_cell_input(event: InputEvent, spell_id: StringName) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if mb.button_index != MOUSE_BUTTON_RIGHT or not mb.pressed:
		return
	var player: Tribe = _player_tribe()
	if player == null or _tribe_commands == null:
		return
	var spell: Spell = player.get_spell(spell_id)
	if spell == null:
		return
	_tribe_commands.set_spell_active(player, spell_id, not spell.active)
	_refresh_spells()
	# Consume it, or the same right-click would also reach the world below and
	# be read as a move order.
	accept_event()


func _build_followers_tab() -> Control:
	# Scrolls for the same reason as the spell tab (compact tab content height on
	# short windows / 1080p).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	for row in FOLLOWER_ROWS:
		var lbl: Label = Label.new()
		var active: bool = row["active"]
		lbl.add_theme_color_override("font_color",
			UiTheme.TEXT if active else UiTheme.TEXT_DIM)
		lbl.text = "%s: 0" % row["name"]
		vb.add_child(lbl)
		_follower_labels[row["kind"]] = lbl

	_idle_button = Button.new()
	_idle_button.text = "Untätige Braves wählen"
	_idle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_idle_button)
	_idle_button.pressed.connect(_on_select_idle)
	vb.add_child(_idle_button)

	# Per-tribe vehicle caps (independent of any selected building): every
	# production shop of the tribe reads its Tribe.max_* value. Label shows
	# "<Typ>: owned/cap" in one line. The tribe-wide production switches moved to
	# the workshop's own tab (2026-12-11 evening, _crew_produce_checks).
	_add_cap_stepper(vb, "Katapulte",
		"Katapult-Limit des Stammes: die Werkstätten bauen keine Katapulte mehr,"
		+ " sobald so viele eigene mit Besatzung existieren (leere zählen nicht)",
		Tribe.MAX_CATAPULTS_LIMIT,
		func(t: Tribe) -> int: return t.max_catapults,
		func(t: Tribe, v: int) -> void: t.max_catapults = v,
		func(t: Tribe) -> int: return t.owned_catapult_count())
	_add_cap_stepper(vb, "Feuerrammen",
		"Feuerrammen-Limit des Stammes: die Werkstätten bauen keine Feuerrammen"
		+ " mehr, sobald so viele eigene mit Besatzung existieren (leere zählen nicht)",
		Tribe.MAX_FIRE_RAMS_LIMIT,
		func(t: Tribe) -> int: return t.max_fire_rams,
		func(t: Tribe, v: int) -> void: t.max_fire_rams = v,
		func(t: Tribe) -> int: return t.owned_fire_ram_count())
	_add_cap_stepper(vb, "Luftschiffe",
		"Luftschiff-Limit des Stammes: die Werften bauen keine Luftschiffe mehr,"
		+ " sobald so viele eigene mit Besatzung existieren (leere zählen nicht)",
		Tribe.MAX_AIRSHIPS_LIMIT,
		func(t: Tribe) -> int: return t.max_airships,
		func(t: Tribe, v: int) -> void: t.max_airships = v,
		func(t: Tribe) -> int: return t.owned_airship_count())
	_add_cap_stepper(vb, "Bolzenwerfer Ausf. A",
		"Limit des Stammes für den Bolzenwerfer Ausf. A: die Werften bauen keine mehr,"
		+ " sobald so viele eigene mit Besatzung existieren (leere zählen nicht)",
		Tribe.MAX_FLAKS_LIMIT,
		func(t: Tribe) -> int: return t.max_flaks,
		func(t: Tribe, v: int) -> void: t.max_flaks = v,
		func(t: Tribe) -> int: return t.owned_flak_count())

	# Per-tribe toggle: military units auto-crew nearby ground vehicles (default on).
	# Its long label must NOT dictate the width — wrap it (and let it shrink), or
	# its minimum width forces the whole followers column past the panel edge.
	_auto_recrew_check = CheckButton.new()
	_auto_recrew_check.text = "Fahrzeuge automatisch bemannen"
	_auto_recrew_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_recrew_check.clip_text = true
	_auto_recrew_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_auto_recrew_check.tooltip_text = "Eigene Militäreinheiten (Krieger, Feuerkrieger," \
		+ " Prediger) besetzen nahe Bodenfahrzeuge (max. 3 m) automatisch nach oder" \
		+ " übernehmen fremde: verlassene sofort, neutrale (Besatzung außer Gefecht)" \
		+ " nach 10 s — auch im Kampf, außer im Nahkampf. Schamanin und" \
		+ " Braves sind ausgenommen; Luftschiffe ebenfalls."
	UiTheme.style_button(_auto_recrew_check)
	_auto_recrew_check.toggled.connect(_on_auto_recrew_toggled)
	vb.add_child(_auto_recrew_check)

	scroll.add_child(vb)
	return scroll


func _on_auto_recrew_toggled(pressed: bool) -> void:
	var player: Tribe = _player_tribe()
	if player != null:
		player.auto_recrew_vehicles = pressed


## Builds one vehicle-cap stepper row [Titel  −  Zahl  +] and registers it for
## the periodic refresh. The title label absorbs the free width and ellipsizes,
## so the −/Zahl/+ group stays inside the panel; the number label has a fixed
## width for two digits, so the "+" button stays visible up to a cap of 99.
func _add_cap_stepper(vb: VBoxContainer, title: String, tooltip: String,
		limit: int, get_cap: Callable, set_cap: Callable, get_owned: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	vb.add_child(row)
	var entry: Dictionary = {"title": title, "limit": limit, "get_cap": get_cap,
		"set_cap": set_cap, "get_owned": get_owned}
	var title_label: Label = Label.new()
	title_label.add_theme_color_override("font_color", UiTheme.TEXT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.clip_text = true   # may shrink below its text width -> ellipsis
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.tooltip_text = tooltip
	row.add_child(title_label)
	var minus: Button = Button.new()
	minus.text = "−"
	UiTheme.style_button(minus)
	minus.pressed.connect(func() -> void: _on_cap_delta(entry, -1))
	row.add_child(minus)
	var count_label: Label = Label.new()
	count_label.add_theme_color_override("font_color", UiTheme.TEXT)
	count_label.custom_minimum_size = Vector2(26, 0)   # room for two digits
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.tooltip_text = tooltip
	row.add_child(count_label)
	var plus: Button = Button.new()
	plus.text = "+"
	UiTheme.style_button(plus)
	plus.pressed.connect(func() -> void: _on_cap_delta(entry, 1))
	row.add_child(plus)
	entry["title_label"] = title_label
	entry["count_label"] = count_label
	_cap_steppers.append(entry)


## Prerequisite gate of the build buttons (Tribe.building_unlocked).
func _refresh_gated_build_buttons() -> void:
	var player: Tribe = _player_tribe()
	if player == null:
		return
	for g in _gated_build_buttons:
		var b: Button = g["button"]
		if b == null or not is_instance_valid(b):
			continue
		var open: bool = player.building_unlocked(g["id"])
		b.disabled = not open
		b.tooltip_text = "%s\n%s: %s" % [g["tip"],
			"Benötigt" if open else "Gesperrt — benötigt", g["requires"]]


func _on_cap_delta(entry: Dictionary, delta: int) -> void:
	var player: Tribe = _player_tribe()
	if player == null:
		return
	var cap: int = int((entry["get_cap"] as Callable).call(player))
	(entry["set_cap"] as Callable).call(player,
		clampi(cap + delta, 0, int(entry["limit"])))
	_refresh_cap_steppers()


func _refresh_cap_steppers() -> void:
	var player: Tribe = _player_tribe()
	if player == null:
		return
	for entry in _cap_steppers:
		var title_label: Label = entry["title_label"]
		var count_label: Label = entry["count_label"]
		if title_label == null or not is_instance_valid(title_label):
			continue
		var owned: int = int((entry["get_owned"] as Callable).call(player))
		var cap: int = int((entry["get_cap"] as Callable).call(player))
		# "Name: Besitz/Limit"; the editable limit also shows between the buttons.
		title_label.text = "%s: %d/%d" % [entry["title"], owned, cap]
		count_label.text = "%d" % cap


# --- Crew tab (occupancy of the selected mannable object) ---------------------

## German label for a crew unit kind (shown in the slot tooltips).
static func _crew_kind_label(kind: StringName) -> String:
	match kind:
		&"brave":
			return "Gefolgsmann"
		&"technician":
			return "Techniker"
		&"warrior":
			return "Krieger"
		&"stag_warrior":
			return "Hirschkrieger"
		&"firewarrior":
			return "Feuerkrieger"
		&"preacher":
			return "Prediger"
		&"shaman":
			return "Schamanin"
	return "Einheit"


## Crew tab: title + info line, one icon button per occupant (click ejects)
## and a production pause toggle for producers.
func _build_crew_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)

	_crew_title = Label.new()
	_crew_title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(_crew_title)

	_crew_info = Label.new()
	_crew_info.add_theme_color_override("font_color", UiTheme.TEXT)
	_crew_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_crew_info)

	# Slot buttons for the largest crew (the catapult); surplus slots hide.
	var slot_row: HBoxContainer = HBoxContainer.new()
	slot_row.add_theme_constant_override("separation", 4)
	vb.add_child(slot_row)
	for i in range(SiegeEngine.MAX_CREW):
		var b: Button = Button.new()
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.style_button(b)
		var idx: int = i
		b.pressed.connect(func() -> void: _on_crew_eject(idx))
		slot_row.add_child(b)
		_crew_slot_buttons.append(b)

	_crew_pause_button = Button.new()
	_crew_pause_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_crew_pause_button)
	_crew_pause_button.pressed.connect(_on_crew_pause)
	vb.add_child(_crew_pause_button)

	# Production switches of the selected shop (one per product kind; two at most).
	for i in range(2):
		var produce: CheckButton = CheckButton.new()
		produce.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(produce)
		var idx: int = i
		produce.toggled.connect(func(on: bool) -> void: _on_crew_produce(idx, on))
		vb.add_child(produce)
		_crew_produce_checks.append(produce)

	# Airship only: arms the unload mode — the next right-click on terrain
	# sends the ship there and drops ALL passengers (SelectionManager).
	_crew_unload_button = Button.new()
	_crew_unload_button.text = "Absetzen an…"
	_crew_unload_button.tooltip_text = "Rechtsklick auf einen Zielpunkt:" \
		+ " das Luftschiff fliegt hin und setzt die gesamte Besatzung ab"
	_crew_unload_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_crew_unload_button)
	_crew_unload_button.pressed.connect(_on_crew_unload)
	vb.add_child(_crew_unload_button)

	# Own vehicles (user spec 2026-12-07): nearby free technicians swap places with
	# the non-technician crew and fill free slots — not while the vehicle fights.
	_crew_tech_button = Button.new()
	_crew_tech_button.text = "Mit Technikern besetzen"
	_crew_tech_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_crew_tech_button)
	_crew_tech_button.pressed.connect(_on_crew_technicians)
	vb.add_child(_crew_tech_button)
	# Steam tanks (user spec 2026-12-20 night): the whole crew steps out.
	_tank_dismount_button = Button.new()
	_tank_dismount_button.text = "Techniker aussteigen"
	_tank_dismount_button.tooltip_text = "Die ganze Besatzung steigt aus. Ohne %d Techniker" \
		% Balance.STEAM_TANK_CREW + " fährt und schießt der Panzer nicht."
	_tank_dismount_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_tank_dismount_button)
	_tank_dismount_button.pressed.connect(_on_tank_dismount)
	vb.add_child(_tank_dismount_button)

	# Crossbow flak only (user spec 2026-12-12): stays set down until switched off,
	# like the golem's "stationary".
	_flak_anchor_button = Button.new()
	_flak_anchor_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_flak_anchor_button)
	_flak_anchor_button.pressed.connect(_on_flak_anchor)
	vb.add_child(_flak_anchor_button)

	# Golem only (user spec 2026-11-17): sit down / get up — the same as key V.
	_golem_sit_button = Button.new()
	_golem_sit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_golem_sit_button)
	_golem_sit_button.pressed.connect(_on_golem_sit)
	vb.add_child(_golem_sit_button)
	# Switch "stationary" (user spec 2026-11-18): off = seated she crab-walks.
	_golem_stationary_button = Button.new()
	_golem_stationary_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_golem_stationary_button)
	_golem_stationary_button.pressed.connect(_on_golem_stationary)
	vb.add_child(_golem_stationary_button)
	# Ritual chamber only (user spec 2026-12-06): one switch for all chambers of the tribe.
	_ritual_mode_button = Button.new()
	_ritual_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ritual_mode_button.tooltip_text = "Gilt für alle Ritualkammern.\n" \
		+ "Golemin-Opfer: je %d Opfer bekommt eine Golemin oder Dämonengolemin einen Kill —" \
		% Balance.RITUAL_CHAMBER_BRAVES_PER_REWARD \
		+ " ohne lebende Golemin automatisch Mana, bis wieder eine beschworen ist.\n" \
		+ "Mana: je %d Opfer %d Mana in einen Zauber mit höchstens %d Ladungen." \
		% [Balance.RITUAL_CHAMBER_BRAVES_PER_REWARD, int(Balance.RITUAL_CHAMBER_MANA_REWARD),
			Balance.RITUAL_CHAMBER_MANA_MAX_CHARGES]
	UiTheme.style_button(_ritual_mode_button)
	_ritual_mode_button.pressed.connect(_on_ritual_mode)
	vb.add_child(_ritual_mode_button)

	scroll.add_child(vb)
	return scroll


func _on_ritual_mode() -> void:
	var player: Tribe = _player_tribe()
	if player != null and _tribe_commands != null:
		_tribe_commands.set_ritual_feeds_golems(player, not player.ritual_feeds_golems)
		_refresh_crew_tab()


func _on_golem_sit() -> void:
	if _selection != null:
		_selection.toggle_golem_sit()


func _on_flak_anchor() -> void:
	if _selection != null:
		_selection.toggle_flak_anchor()
		_refresh_crew_tab()


func _on_golem_stationary() -> void:
	if _selection != null:
		_selection.toggle_golem_stationary()


func _on_crew_technicians() -> void:
	var target: Object = _selected_crew_target()
	if target is CrewedVehicle and _tribe_commands != null:
		_tribe_commands.order_crew_technicians(_player_tribe(), target as CrewedVehicle)
		_refresh_crew_tab()


func _on_tank_dismount() -> void:
	var target: Object = _selected_crew_target()
	if target is SteamTank and _tribe_commands != null:
		_tribe_commands.order_tank_dismount(_player_tribe(), target as SteamTank)
		_refresh_crew_tab()


func _on_crew_unload() -> void:
	var target: Object = _selected_crew_target()
	if target is Airship and _selection != null:
		_selection.arm_unload(target as Airship)


## The single selected mannable object (own building or own catapult), or null.
func _selected_crew_target() -> Object:
	if _selection == null:
		return null
	var b: Building = _selection.selected_building
	if is_instance_valid(b) and not b.under_construction and b.health > 0 \
			and not b.demolishing and b.tribe_id == _player_id:
		return b
	# Several own crossbow flaks (and nothing else) share the panel for their
	# anchor switch (user request 2026-12-12); the first stands for the group.
	var flaks: Array[CrossbowFlak] = flak_group(_selection.selected, _player_id)
	if flaks.size() > 1:
		return flaks[0]
	if _selection.selected.size() == 1:
		var u: Unit = _selection.selected[0]
		if is_instance_valid(u) and u is CrewedVehicle and u.state != Unit.State.DEAD \
				and u.tribe_id == _player_id:
			return u
		# A selected golem shows its level, size, health and lifetime in this panel
		# (user request 2026-11-15) — it has no crew, the slots stay empty.
		if is_instance_valid(u) and u is Golem and u.state != Unit.State.DEAD \
				and u.tribe_id == _player_id:
			return u
	return null


## The selection as a group of live own crossbow flaks — empty as soon as
## anything else is in it (a mixed selection keeps its own panels).
## The Bolzenwerfer on the verstärkter Wachturm: magazine and pace, or that nobody mans it.
static func _ballista_info(t: ReinforcedWatchtower) -> String:
	if not t.ballista_manned():
		return "   Bolzenwerfer: unbesetzt"
	return "   Bolzen: %d/%d%s%s" % [t.ballista.ammo, TowerBallista.MAGAZINE,
		", lädt nach" if t.ballista.is_reloading() else "",
		", halbe Rate" if t.gunner_count() < Balance.TOWER_BALLISTA_CREW else ""]


static func flak_group(selected: Array, player_id: int) -> Array[CrossbowFlak]:
	var out: Array[CrossbowFlak] = []
	for u in selected:
		if not is_instance_valid(u) or not (u is CrossbowFlak) or u.state == Unit.State.DEAD \
				or u.tribe_id != player_id:
			return [] as Array[CrossbowFlak]
		out.append(u as CrossbowFlak)
	return out


## Anchor switch of a flak group: "an" when every one is anchored (a click lets
## them all go), else "aus" or "teils" (a click anchors all that may hold it).
static func flak_anchor_label(flaks: Array[CrossbowFlak]) -> String:
	var held: int = 0
	for f in flaks:
		if f.anchor_held:
			held += 1
	if held > 0 and held == flaks.size():
		return "Verankern: an"
	if held > 0:
		return "Verankern: teils (%d/%d)" % [held, flaks.size()]
	return "Verankern: aus"


## Normalised occupancy view of a crew target: occupants list, slot capacity
## and info line (bridges the crew/occupants field split across the classes).
func _crew_view(target: Object) -> Dictionary:
	if target is Golem:
		return {"info": (target as Golem).status_text(), "members": [], "cap": 0}
	if target is Hut:
		var hut: Hut = target as Hut
		# 10f: capacity is per upgrade stage, so `cap` (which drives how many slot
		# buttons show) has to come from the instance, not a class constant.
		var stage: String = "Stufe %d/%d" % [hut.upgrade_stage,
			Balance.HUT_MAX_UPGRADE_STAGE]
		var info: String = ""
		if hut.upgrading:
			info = "%s   Ausbau: %.0f %%   Holz: %d/%d" % [stage,
				hut.upgrade_progress() * 100.0, hut.upgrade_wood,
				hut.upgrade_wood_cost()]
		else:
			info = "%s   Besatzung: %d/%d   Wachstum: +%.1f/min" % [stage,
				hut.crew_count(), hut.crew_capacity(), hut.growth_per_minute()]
		if hut.tribe != null and not hut.tribe.hunt_buffs.is_empty():
			info += "\n" + hunt_buff_text(hut.tribe)
		return {"members": hut.crew, "cap": hut.crew_capacity(), "info": info}
	if target is Forester:
		var f: Forester = target as Forester
		return {"members": f.occupants, "cap": Forester.WORKER_SLOTS,
			"info": ("Arbeiter: %d/%d   %s" % [f.occupants.size(), Forester.WORKER_SLOTS,
				f.work_text()]).strip_edges()}
	# Sägewerk (Paket 2): wood stock at the entrance, the board store and the saw.
	if target is Sawmill:
		var sm: Sawmill = target as Sawmill
		var saw: String = "Sägen aus" if sm.paused \
			else ("Lager wird geleert" if sm.emptying else ("Lager voll" if sm.store_full() else (
				"sägt %.0f %%" % (sm.production_progress() * 100.0) if sm.production_active
				else "wartet auf Holz")))
		return {"members": sm.occupants, "cap": sm.worker_slots(),
			"info": "Arbeiter: %d/%d   Holz: %d/%d   Bretter: %d/%d   %s" % [
				sm.occupants.size(), sm.worker_slots(), sm.stock_wood(), sm.stock_target(),
				sm.stored_boards(), Sawmill.BOARD_STORAGE, saw]}
	# Tierzucht (2026-12-20 night): wood store, meat rack, the buff of the tribe.
	if target is AnimalFarm:
		var farm: AnimalFarm = target as AnimalFarm
		var work: String = "pausiert" if farm.paused \
			else ("Fleischlager voll" if farm.rack_full() else (
				"züchtet %.0f %%" % (farm.production_progress() * 100.0) if farm.production_active
				else "wartet auf Holz"))
		return {"members": farm.occupants, "cap": farm.worker_slots(),
			"info": "Arbeiter: %d/%d   Holz: %d/%d   Fleisch: %d/%d   %s   %s\n%s" % [
				farm.occupants.size(), farm.worker_slots(), farm.stock_wood(), farm.stock_target(),
				farm.meat, AnimalFarm.MEAT_STORAGE, work, meat_buff_text(farm.tribe),
				hunt_buff_text(farm.tribe)]}
	# Reincarnation site: braves bring their prey here (plans/10p stage 4).
	if target is ReincarnationSite:
		return {"members": [], "cap": 0, "info": hunt_buff_text((target as ReincarnationSite).tribe)}
	# Every production shop (fire-ram workshop and wharf are Workshops): the
	# product being stocked for / built and its tribe count.
	if target is Workshop:
		var ws: Workshop = target as Workshop
		var kind: StringName = ws.product_kind()
		var kinds: Array[String] = []
		for k in ws.product_kinds():
			if ws.tribe != null:
				var cap: int = ws.tribe.vehicle_cap(k)
				kinds.append("%s %s%s" % [Workshop.kind_label(k),
					str(ws.tribe.owned_vehicle_count(k)) if cap >= Balance.TRIBE_MAX_UNITS
						else "%d/%d" % [ws.tribe.owned_vehicle_count(k), cap],
					"" if ws.tribe.produces(k) else " (aus)"])
		return {"members": ws.occupants, "cap": ws.worker_slots(),
			"info": "Arbeiter: %d/%d   %s: %d/%d   Als Nächstes: %s   %s" % [
				ws.occupants.size(), ws.worker_slots(),
				"Bretter" if ws.stock_uses_boards() else "Vorrat",
				ws.stock_wood(), ws.stock_target(), Workshop.kind_label(kind),
				"   ".join(kinds)]}
	if target is Watchtower:
		var t: Watchtower = target as Watchtower
		return {"members": t.crew, "cap": t.crew_capacity(),
			"info": "Besatzung: %d/%d%s" % [t.crew.size(), t.crew_capacity(),
				_ballista_info(t as ReinforcedWatchtower) if t is ReinforcedWatchtower else ""]}
	if target is WoodDepot:
		var d: WoodDepot = target as WoodDepot
		return {"members": [], "cap": 0,
			"info": ("Lager: %d/%d Holz" % [d.stored_wood(), WoodDepot.CAPACITY]) \
				if d.stored_boards() <= 0 else "Lager: %d/%d (Holz %d, Bretter %d)" % [
					d.stored_total(), WoodDepot.CAPACITY, d.stored_wood(), d.stored_boards()]}
	if target is Airship:
		var a: Airship = target as Airship
		return {"members": a.crew, "cap": a.max_crew,
			"info": "Passagiere: %d/%d  (Kampf nur im Stand, +3 Reichweite)%s%s" % [
				a.boarded_count(), a.max_crew, _technician_hint(a),
				"  — neutral" if a.is_neutral() else ""]}
	if target is CrewedVehicle:
		var e: CrewedVehicle = target as CrewedVehicle
		return {"members": e.crew, "cap": e.max_crew,
			"info": "Besatzung: %d/%d  %s%s%s" % [
				e.boarded_count(), e.max_crew, _vehicle_crew_hint(e),
				_technician_hint(e),
				"  — neutral" if e.is_neutral() else ""]}
	if target is RitualChamber:
		var rc: RitualChamber = target as RitualChamber
		var waiting: int = rc.incoming.size() + (1 if is_instance_valid(rc.trainee) else 0)
		var effect: String = "Golemin-Kills"
		if not RitualChamber.feeds_golems_now(rc.tribe):
			effect = "Mana (automatisch, keine Golemin aktiv)" \
				if rc.tribe != null and rc.tribe.ritual_feeds_golems else "Mana"
		return {"members": [], "cap": 0, "info": "Wartend: %d   Opfer: %d   Wirkung: %s" % [
			waiting, rc.tribe.ritual_sacrifices if rc.tribe != null else 0, effect]}
	if target is Totem:
		var totem: Totem = target as Totem
		var inside: String = ("   Im Totem noch %s" % SurvivalHud.format_time(totem.sacrifice_time_left())) \
			if is_instance_valid(totem.trainee) else ""
		return {"members": [], "cap": 0, "info": "Wartend: %d   Opfer: %d%s   Unzerstörbar. Ein Opfer beruhigt die Welt für %s, sobald es hineingeht." % [
			totem.incoming.size(), totem.tribe.totem_sacrifices if totem.tribe != null else 0, inside,
			SurvivalHud.format_time(Balance.TOTEM_CALM_TIME)]}
	if target is NatureGrove:
		var grove: NatureGrove = target as NatureGrove
		return {"members": [], "cap": 0, "info": "Drinnen: %d/%d   Wartend: %d   Je %d Braves werden zusammen ein Hirschkrieger." % [
			grove.inside().size(), Balance.NATURE_GROVE_BRAVES_PER_UNIT, grove.incoming.size(),
			Balance.NATURE_GROVE_BRAVES_PER_UNIT]}
	if target is TrainingBuilding:
		var tb: TrainingBuilding = target as TrainingBuilding
		var queue: int = tb.incoming.size() + (1 if is_instance_valid(tb.trainee) else 0)
		return {"members": [], "cap": 0, "info": "In Ausbildung: %d" % queue}
	return {"members": [], "cap": 0, "info": ""}


## The tribe's meat buff for the info line: "Fleisch-Bonus +50 % für 20/34 Leute".
static func meat_buff_text(t: Tribe) -> String:
	if t == null or t.meat_buffs.is_empty():
		return "Kein Fleisch-Bonus"
	var housed: int = t.housed_breeders()
	return "Fleisch-Bonus +%d %% für %d/%d Leute%s" % [
		int(round(t.farm_meat_bonus(housed) * 100.0)), t.farm_meat_people(housed),
		housed, " (ruht, Bevölkerung voll)" if t.meat_paused() else ""]


## The same for hunted meat, its own line; the people are those without farm meat.
static func hunt_buff_text(t: Tribe) -> String:
	if t == null or t.hunt_buffs.is_empty():
		return "Kein Jagdfleisch-Bonus"
	var housed: int = t.housed_breeders()
	return "Jagdfleisch-Bonus +%d %% für %d/%d Leute%s" % [
		int(round(t.hunt_meat_bonus(housed) * 100.0)), t.hunt_meat_people(housed),
		housed, " (ruht, Bevölkerung voll)" if t.meat_paused() else ""]


## Short crew-rule hint per vehicle type for the crew tab's info line.
func _vehicle_crew_hint(e: CrewedVehicle) -> String:
	match e.unit_kind():
		&"siege":
			return "(min. 1 fahren, 2 feuern)"
		&"fireram":
			return "(min. 1 fahren & feuern)"
		&"flak":
			var flak: CrossbowFlak = e as CrossbowFlak
			return "(min. 1 fahren, 2 feuern) — Magazin %d/%d%s" % [
				flak.ammo, CrossbowFlak.MAGAZINE, ", lädt nach" if flak.is_reloading() else ""]
		&"steam_tank_crossbow", &"steam_tank_cannon":
			return tank_hint(e as SteamTank)
	return ""


## Steam tank info: crew rule, hull, destruction stage, magazine.
static func tank_hint(t: SteamTank) -> String:
	var stage: String = ""
	if t.destruction_stage() > 0:
		stage = ", Schadensstufe %d/%d" % [t.destruction_stage(), SteamTank.STAGES]
	return "(nur Techniker, %d zum Fahren und Schießen) — Leben %d/%d%s — Magazin %d/%d%s" % [
		t.max_crew, t.health, t.max_health, stage, t.ammo, t.magazine,
		", lädt nach" if t.is_reloading() else ""]


## What the technicians aboard are currently worth — empty without one. The
## bonuses are invisible otherwise: the player would see a faster catapult and
## not know why (and would not know it drops again when the technician is
## converted away).
func _technician_hint(e: CrewedVehicle) -> String:
	var n: int = e.technician_crew_count()
	if n <= 0 or e is SteamTank:   # the tanks' technicians are just their crew (2026-12-21)
		return ""
	var speed_pct: int = int(round(e.technician_speed_bonus() * 100.0))
	match e.unit_kind():
		&"siege":
			var s_rate: float = Balance.TECHNICIAN_SIEGE_FIRERATE_BASE 				+ Balance.TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA * float(n - 1)
			return "  — %d Techniker: +%d %% Tempo, +%d %% Feuerrate, +%d m Reichweite, resistent" % [
				n, speed_pct, int(round(s_rate * 100.0)), int(round(Balance.TECHNICIAN_SIEGE_RANGE_BONUS))]
		&"fireram":
			var r_rate: float = Balance.TECHNICIAN_FIRERAM_FIRERATE_BASE 				+ Balance.TECHNICIAN_FIRERAM_FIRERATE_PER_EXTRA * float(n - 1)
			return "  — %d Techniker: +%d %% Tempo, +%d %% Feuerrate, resistent" % [
				n, speed_pct, int(round(r_rate * 100.0))]
		&"flak":
			var flak_t: CrossbowFlak = e as CrossbowFlak
			var f_rate: float = Balance.FLAK_TECH_FIRERATE_PER_EXTRA * float(n - 1)
			return "  — %d Techniker: +%d %% Tempo, +%d %% Feuerrate, Nachladen %s s, +%d m Reichweite, resistent" % [
				n, speed_pct, int(round(f_rate * 100.0)),
				String.num(flak_t.reload_time(), 1), int(round(Balance.FLAK_TECH_RANGE_BONUS))]
		&"airship":
			if n < 2:
				return "  — 1 Techniker: +%d %% Tempo, Hüllenreparatur" % [speed_pct]
			return "  — %d Techniker: +%d %% Tempo, Hüllenreparatur, Stärke x%s" % [
				n, speed_pct, String.num(pow(Balance.BUFF_STRENGTH_MULT, float(n - 1)), 2)]
	return "  — %d Techniker: +%d %% Tempo" % [n, speed_pct]


## Whether the target has a production the player can pause (crew tab toggle).
func _crew_target_pausable(target: Object) -> bool:
	return target is Hut or target is TrainingBuilding \
		or target is Forester or target is Workshop


## Polled every frame: auto-activates the crew tab when a mannable object
## becomes the single selection (edge, not level — manual tab clicks while the
## selection persists are respected), returns to the previous tab when the
## selection drops, and greys the tab button out while there is no target.
func _refresh_crew_tab() -> void:
	if _crew_title == null or _tab_buttons.size() <= TAB_CREW:
		return
	var target: Object = _selected_crew_target()
	_tab_buttons[TAB_CREW].disabled = target == null
	if target != null and _crew_target_obj == null:
		_crew_return_tab = _active_tab if _active_tab != TAB_CREW else 0
		_select_tab(TAB_CREW)
	elif target == null and _crew_target_obj != null and _active_tab == TAB_CREW:
		_select_tab(_crew_return_tab)
	_crew_target_obj = target
	if target == null:
		return
	var group: Array[CrossbowFlak] = flak_group(_selection.selected, _player_id)
	if group.size() > 1:
		_refresh_flak_group(group)
		return
	var view: Dictionary = _crew_view(target)
	_crew_title.text = target.display_name() if target.has_method("display_name") \
		else "Belagerungswaffe"
	_crew_info.text = view["info"]
	_crew_info.visible = view["info"] != ""
	var members: Array = view["members"]
	var cap: int = view["cap"]
	for i in range(_crew_slot_buttons.size()):
		var btn: Button = _crew_slot_buttons[i]
		if i >= cap:
			btn.visible = false
			continue
		btn.visible = true
		var member = members[i] if i < members.size() else null
		if member != null and is_instance_valid(member):
			btn.icon = UiTheme.icon(member.unit_kind())
			btn.disabled = false
			var label: String = _crew_kind_label(member.unit_kind())
			if target is CrewedVehicle and not member.siege_boarded:
				label += " (unterwegs)"
			btn.tooltip_text = "%s — Klick: rauswerfen" % label
		else:
			btn.icon = null
			btn.disabled = true
			btn.tooltip_text = "frei"
	_crew_pause_button.visible = _crew_target_pausable(target)
	if _crew_pause_button.visible:
		if target is Sawmill:
			_crew_pause_button.text = "Sägen an" if target.paused else "Sägen aus"
		else:
			_crew_pause_button.text = "Produktion fortsetzen" if target.paused \
				else "Produktion pausieren"
	_refresh_crew_produce(target)
	if _crew_unload_button != null:
		_crew_unload_button.visible = target is Airship \
			and (target as Airship).boarded_count() > 0
	if _tank_dismount_button != null:
		_tank_dismount_button.visible = target is SteamTank
		if target is SteamTank:
			_tank_dismount_button.disabled = (target as SteamTank).crew.is_empty()
	if _crew_tech_button != null:
		_crew_tech_button.visible = target is CrewedVehicle
		_crew_tech_button.text = "Techniker auffüllen" if target is SteamTank \
			else "Mit Technikern besetzen"
		if target is CrewedVehicle:
			var v: CrewedVehicle = target as CrewedVehicle
			var n: int = v.technician_swap_count()
			var fighting: bool = v.is_in_combat()
			_crew_tech_button.disabled = fighting or n <= 0
			if fighting:
				_crew_tech_button.tooltip_text = "Nicht während eines Kampfes"
			elif n <= 0:
				_crew_tech_button.tooltip_text = ("Keine freien Techniker im Umkreis von %d m" 					+ " — oder die Besatzung besteht schon ganz aus Technikern") 					% int(Balance.VEHICLE_TECH_SWAP_RADIUS)
			else:
				_crew_tech_button.tooltip_text = ("%d Techniker aus %d m Umkreis tauschen mit" 					+ " der übrigen Besatzung den Platz und füllen freie Plätze auf") 					% [n, int(Balance.VEHICLE_TECH_SWAP_RADIUS)]
	if _flak_anchor_button != null:
		_flak_anchor_button.visible = target is CrossbowFlak
		if target is CrossbowFlak:
			var fl: CrossbowFlak = target as CrossbowFlak
			_flak_anchor_button.text = "Verankern: an" if fl.anchor_held else "Verankern: aus"
			_flak_anchor_button.disabled = not fl.anchor_held and not fl._may_hold_anchor()
			_flak_anchor_button.tooltip_text = FLAK_ANCHOR_TIP
	if _golem_sit_button != null:
		_golem_sit_button.visible = target is Golem
		if target is Golem:
			var g: Golem = target as Golem
			if g._wants_sit:
				_golem_sit_button.text = "Aufstehen (V)"
				_golem_sit_button.disabled = false
				_golem_sit_button.tooltip_text = "Sie steht auf: erst in die gebückte Haltung, dann in den Stand"
			else:
				_golem_sit_button.text = "Hinsetzen (V)"
				_golem_sit_button.disabled = not g.can_sit() or g.is_sit_locked()
				_golem_sit_button.tooltip_text = ("Ab %d m Körperhöhe. Sitzend nimmt sie keine Befehle an;" \
					+ " wer beim Hinsetzen unter ihr steht, nimmt Schaden") % int(Balance.GOLEM_SIT_MIN_HEIGHT)
	if _ritual_mode_button != null:
		_ritual_mode_button.visible = target is RitualChamber
		if target is RitualChamber:
			var rt: Tribe = (target as RitualChamber).tribe
			var feeds: bool = rt != null and rt.ritual_feeds_golems
			_ritual_mode_button.text = "Opfer für: Golemin" if feeds else "Opfer für: Mana"
	if _golem_stationary_button != null:
		_golem_stationary_button.visible = target is Golem
		if target is Golem:
			var gs: Golem = target as Golem
			_golem_stationary_button.text = "Stationär: an" if gs.sit_stationary else "Stationär: aus"
			_golem_stationary_button.disabled = not gs.can_sit() and not gs._wants_sit
			_golem_stationary_button.tooltip_text = "An: sitzend bleibt sie am Platz. Aus: sitzend krabbelt sie im" \
				+ " Krebsgang zu Bewegungs- und Angriffszielen und zu Feinden in Aggro-Reichweite," \
				+ " trampelt dabei mit allen vieren und schlägt Luftschiffe hinter ihrem Kopf"


## Slot click: eject that occupant. The hut eject is MANUAL (pins the crew
## size so the growth mode does not refill it, see Hut.manual_crew_override).
func _on_crew_eject(index: int) -> void:
	var target: Object = _selected_crew_target()
	if target == null:
		return
	if target is Hut:
		(target as Hut).eject_crew(index, true)
	elif target is Forester:
		(target as Forester).eject_worker(index)
	elif target is Workshop:
		(target as Workshop).eject_worker(index)
	elif target is Watchtower:
		(target as Watchtower).eject_crew(index)
	elif target is Airship:
		# Airship eject: the passenger is DROPPED to the ground below (a plain
		# leave_crew would strand it standing mid-air).
		var ship: Airship = target as Airship
		if index >= 0 and index < ship.crew.size():
			var passenger = ship.crew[index]
			if passenger != null and is_instance_valid(passenger):
				ship.drop_member(passenger)
	elif target is CrewedVehicle:
		var engine: CrewedVehicle = target as CrewedVehicle
		if index >= 0 and index < engine.crew.size():
			var member = engine.crew[index]
			if member != null and is_instance_valid(member):
				member.leave_crew()
	_refresh_crew_tab()


## The selected shop's product kinds as switches (own shops only); the state is
## the tribe's, so every shop shows the same.
## Crew panel for several selected own crossbow flaks: only the shared anchor
## switch — slots, eject and technician swap belong to one vehicle each.
func _refresh_flak_group(group: Array[CrossbowFlak]) -> void:
	var held: int = 0
	var crewed: int = 0
	for f in group:
		if f.anchor_held:
			held += 1
		if f._may_hold_anchor():
			crewed += 1
	_crew_title.text = "%d × Bolzenwerfer Ausf. A" % group.size()
	_crew_info.text = "%d verankert, %d mit Besatzung" % [held, crewed]
	_crew_info.visible = true
	for btn in _crew_slot_buttons:
		btn.visible = false
	_crew_pause_button.visible = false
	_refresh_crew_produce(null)
	if _crew_unload_button != null:
		_crew_unload_button.visible = false
	if _crew_tech_button != null:
		_crew_tech_button.visible = false
	if _tank_dismount_button != null:
		_tank_dismount_button.visible = false
	if _golem_sit_button != null:
		_golem_sit_button.visible = false
	if _ritual_mode_button != null:
		_ritual_mode_button.visible = false
	if _golem_stationary_button != null:
		_golem_stationary_button.visible = false
	if _flak_anchor_button != null:
		_flak_anchor_button.visible = true
		_flak_anchor_button.text = flak_anchor_label(group)
		_flak_anchor_button.disabled = held < group.size() and crewed == 0
		_flak_anchor_button.tooltip_text = FLAK_ANCHOR_TIP + " Bei mehreren: ein Klick verankert" \
			+ " alle mit eigener Besatzung; sind schon alle verankert, löst er alle."


func _refresh_crew_produce(target: Object) -> void:
	var player: Tribe = _player_tribe()
	var kinds: Array[StringName] = []
	var shop_word: String = "Werkstätten"
	if target is Workshop and player != null and (target as Workshop).tribe == player:
		kinds = (target as Workshop).product_kinds()
		if target is AirshipWharf:
			shop_word = "Luftschiffwerften"
		elif target is SteamFactory:
			shop_word = "Dampfmaschinenhallen"
	for i in range(_crew_produce_checks.size()):
		var c: CheckButton = _crew_produce_checks[i]
		c.visible = i < kinds.size()
		if not c.visible:
			continue
		var label: String = Workshop.kind_label(kinds[i])
		c.text = "%s fertigen" % label
		c.set_pressed_no_signal(player.produces(kinds[i]))
		c.tooltip_text = "Gilt für alle %s des Stammes. Sind beide an, wird im Wechsel gefertigt." \
			% shop_word if kinds.size() > 1 else "Gilt für alle %s des Stammes." % shop_word


func _on_crew_produce(idx: int, on: bool) -> void:
	var player: Tribe = _player_tribe()
	var target: Object = _selected_crew_target()
	if player == null or not (target is Workshop) or (target as Workshop).tribe != player:
		return
	var kinds: Array[StringName] = (target as Workshop).product_kinds()
	if idx < kinds.size():
		player.set_produces(kinds[idx], on)
	_refresh_crew_tab()


func _on_crew_pause() -> void:
	var target: Object = _selected_crew_target()
	if target != null and _crew_target_pausable(target):
		target.paused = not target.paused
		_refresh_crew_tab()


func _build_menu_panel(root: Control) -> void:
	var pause: Button = Button.new()
	pause.icon = UiTheme.icon(&"pause")
	pause.text = "Menü"
	pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(pause)
	pause.pressed.connect(_toggle_pause)
	root.add_child(pause)


func _build_pause_menu() -> void:
	_pause_menu = Control.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_menu.visible = false
	add_child(_pause_menu)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	_pause_menu.add_child(dim)

	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.panel_style())
	box.set_anchors_preset(Control.PRESET_CENTER)
	_pause_menu.add_child(box)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)

	var title: Label = Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(title)

	var resume: Button = Button.new()
	resume.text = "Fortsetzen"
	UiTheme.style_button(resume)
	resume.pressed.connect(_toggle_pause)
	vb.add_child(resume)

	# Handbook (user spec 2026-12-06): an overlay above the pause menu.
	var handbook_button: Button = Button.new()
	handbook_button.text = "Handbuch"
	UiTheme.style_button(handbook_button)
	handbook_button.pressed.connect(func() -> void:
		if _handbook == null:
			_handbook = Handbook.new()
			add_child(_handbook)
		_handbook.open())
	vb.add_child(handbook_button)

	# Save game (2026-11-23): one quick slot for now, also on F5 / F8 in the match.
	var save_button: Button = Button.new()
	save_button.text = "Schnellspeichern (F5)"
	UiTheme.style_button(save_button)
	save_button.pressed.connect(func() -> void: _call_main(&"save_game"))
	vb.add_child(save_button)
	var load_button: Button = Button.new()
	load_button.text = "Schnellladen (F8)"
	UiTheme.style_button(load_button)
	load_button.pressed.connect(func() -> void: _call_main(&"load_game"))
	vb.add_child(load_button)

	# Lautstärke je Kanal (Gesamt, Effekte, Bedienung, Musik & Umgebung) —
	# dieselben Regler wie im Hauptmenü, nur schmaler. Persistiert.
	for channel in AudioSettings.CHANNELS:
		vb.add_child(UiTheme.volume_row(channel["key"] as StringName, 180, true))

	var battle: Button = Button.new()
	battle.text = "Debugschlacht"
	UiTheme.style_button(battle)
	battle.pressed.connect(_start_debug_battle)
	vb.add_child(battle)

	var menu: Button = Button.new()
	menu.text = "Hauptmenü"
	UiTheme.style_button(menu)
	menu.pressed.connect(_back_to_main_menu)
	vb.add_child(menu)

	var quit: Button = Button.new()
	quit.text = "Beenden"
	UiTheme.style_button(quit)
	quit.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(quit)


## Save / load from the pause menu: Main owns the world, so the call goes there.
func _call_main(method: StringName) -> void:
	var main: Node = get_tree().current_scene
	if main != null and main.has_method(method):
		main.call(method)


## Reloads the map as the debug battle scenario (two 800-unit armies meeting
## in the middle; Main._ready consumes GameState.match_config).
func _start_debug_battle() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.match_config = MatchConfig.debug_battle()
	# No GameState.reset() here: the old scene still runs until the deferred
	# reload, and Main._ready re-populates everything anyway.
	get_tree().paused = false
	get_tree().reload_current_scene()


## Leaves the running match and returns to the full-screen main menu.
func _back_to_main_menu() -> void:
	get_tree().paused = false
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		gs.reset()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


# --- Tab switching ----------------------------------------------------------

func _select_tab(index: int) -> void:
	_active_tab = index
	for i in range(_tab_panels.size()):
		_tab_panels[i].visible = i == index
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].button_pressed = i == index


# --- Signal handlers --------------------------------------------------------

func _on_population_changed(tribe_id: int, population: int, capacity: int) -> void:
	if tribe_id == _player_id:
		_set_population(population, capacity)
	_refresh_tribe_bars()


func _on_mana_changed(tribe_id: int, amount: float) -> void:
	if tribe_id == _player_id:
		_set_mana(amount)


func _on_stockpile_changed(_total: int) -> void:
	# The readout is "wood near own buildings", not the global total, so
	# recompute from the piles rather than using the emitted total.
	_refresh_wood_near_base()


## Sums wood in piles near the player's own buildings (delivered/base wood).
func _refresh_wood_near_base() -> void:
	if _wood_pile_manager == null or _building_manager == null:
		return
	var positions: Array[Vector3] = []
	for b: Building in _building_manager.get_buildings_of_tribe(_player_id):
		positions.append(b.center_world())
	_set_wood(_wood_pile_manager.wood_near_positions(positions, WOOD_NEAR_RADIUS),
		_wood_pile_manager.wood_near_positions(positions, WOOD_NEAR_RADIUS, true))


func _set_population(population: int, capacity: int) -> void:
	if _pop_label != null:
		_pop_label.text = "Bevölkerung: %d/%d" % [population, capacity]


## Growth slider moved: apply the mode to the player's tribe (clears all manual
## hut-crew overrides — the slider is the master switch) and refresh the label.
func _on_growth_changed(value: float) -> void:
	if _player_id < _tribes.size():
		_tribes[_player_id].set_growth_mode(int(value) as Tribe.GrowthMode)
	_update_growth_label()


## Hut-upgrade lock toggled (phase 10f): tribe-wide, routed through TribeCommands
## like every other tribe mutation (see 00_overview.md §4).
func _on_upgrades_toggled(pressed: bool) -> void:
	var player: Tribe = _player_tribe()
	if player != null and _tribe_commands != null:
		_tribe_commands.set_upgrades_allowed(player, pressed)


func _update_growth_label() -> void:
	# The upgrade lock rides along on the same refresh: it can also be changed
	# from outside the sidebar (elimination resets, tests), so mirror the tribe.
	var player: Tribe = _player_tribe()
	if _upgrades_check != null and player != null:
		_upgrades_check.set_pressed_no_signal(player.upgrades_allowed)
	if _growth_label == null:
		return
	var names: Array[String] = ["Kein", "Minimal", "Maximum"]
	var mode: int = 0
	if _player_id < _tribes.size():
		mode = int(_tribes[_player_id].growth_mode)
	_growth_label.text = "%s  (+%.0f/min)" % [names[clampi(mode, 0, 2)], _player_growth_per_min()]


## Total brave growth per minute across the player's manned huts (readout).
func _player_growth_per_min() -> float:
	if _building_manager == null:
		return 0.0
	var total: float = 0.0
	for b: Building in _building_manager.get_buildings_of_tribe(_player_id):
		if is_instance_valid(b) and b is Hut:
			total += (b as Hut).growth_per_minute()
	return total


## Boards (Paket 2) join the readout once the tribe has any lying at its base.
func _set_wood(amount: int, boards: int = 0) -> void:
	if _wood_label != null:
		_wood_label.text = "Holz: %d" % amount if boards <= 0 \
			else "Holz: %d   Bretter: %d" % [amount, boards]


## Mana is no longer banked (phase 10c) — a stored amount would always read 0.
## The bar and the label therefore show the INCOME and where it goes: the rate
## per second and how many spells are currently sharing it.
func _set_mana(_amount: float) -> void:
	var player: Tribe = _player_tribe()
	# NET income (bugfix): the label used to show the gross mana_rate(), so
	# staffing a forester or starting a training changed nothing on screen even
	# though both really cost mana. The upkeep is named separately, otherwise a
	# shrinking number would look like the population had dropped.
	var upkeep: float = player.upkeep_rate() if player != null else 0.0
	var rate: float = player.charging_income() if player != null else 0.0
	var takers: int = player.active_spell_count() if player != null else 0
	var filled: int = mana_segments(rate, MANA_RATE_DISPLAY_CAP, MANA_SEGMENTS)
	for i in range(_mana_segments.size()):
		_mana_segments[i].color = _mana_fill_color() if i < filled else _mana_empty_color()
	if _mana_label != null:
		var cost: String = "  (−%.1f Unterhalt)" % upkeep if upkeep > 0.05 else ""
		if takers > 0:
			_mana_label.text = "Mana: +%.1f/s%s  auf %d Zauber" % [rate, cost, takers]
		else:
			_mana_label.text = "Mana: +%.1f/s%s  (verfällt)" % [rate, cost]


func _refresh_tribe_bars() -> void:
	var pops: Array[int] = []
	for i in range(_tribe_bars.size()):
		pops.append(_tribes[i].population() if i < _tribes.size() else 0)
	var fracs: Array[float] = tribe_bar_fractions(pops)
	for i in range(_tribe_bars.size()):
		_tribe_bars[i].value = fracs[i]
		# Who is who (2026-11-22): an AI tribe names its personality on hover.
		if i < _tribes.size():
			var who: String = "Du" if i == _player_id else (
				"KI – %s" % _tribes[i].ai_personality_name
				if _tribes[i].ai_personality_name != "" else "KI")
			# Her shaman (phase 10n), not for the boonless classic one.
			if _tribes[i].shaman_kind != ShamanKind.CLASSIC:
				who += ", %s" % ShamanKind.display_name(_tribes[i].shaman_kind)
			_tribe_bars[i].tooltip_text = "%s: %d Anhänger" % [who, pops[i]]


func _refresh_followers() -> void:
	if _unit_manager == null:
		return
	var counts: Dictionary = {}
	for row in FOLLOWER_ROWS:
		counts[row["kind"]] = 0
	for u: Unit in _unit_manager.get_units_of_tribe(_player_id):
		if u.state == Unit.State.DEAD:
			continue
		var kind: StringName = u.unit_kind()
		if counts.has(kind):
			counts[kind] += 1
	for row in FOLLOWER_ROWS:
		var kind: StringName = row["kind"]
		var lbl: Label = _follower_labels.get(kind)
		if lbl != null:
			lbl.text = "%s: %d" % [row["name"], counts[kind]]
	_refresh_cap_steppers()
	_refresh_gated_build_buttons()
	var player: Tribe = _player_tribe()
	if _auto_recrew_check != null and player != null:
		_auto_recrew_check.set_pressed_no_signal(player.auto_recrew_vehicles)


# --- Spells & shaman portrait (phase 6) ----------------------------------------

func _player_tribe() -> Tribe:
	if _player_id >= 0 and _player_id < _tribes.size():
		return _tribes[_player_id]
	return null


func _player_shaman_alive() -> bool:
	var player: Tribe = _player_tribe()
	if player == null:
		return false
	var shaman: Unit = player.shaman
	return shaman != null and is_instance_valid(shaman) \
		and shaman.state != Unit.State.DEAD


## Alive and not kept off the map by a mission (campaign I.6): she can be picked and casts.
func _player_shaman_at_hand() -> bool:
	var player: Tribe = _player_tribe()
	return player != null and player.shaman_at_hand()


func _on_spell_charges_changed(tribe_id: int) -> void:
	if tribe_id == _player_id:
		_refresh_spells()


## Feeds the charge system into the pip display: castable = stored charge +
## shaman at hand.
func _refresh_spells() -> void:
	var player: Tribe = _player_tribe()
	if player == null:
		return
	if player.spells.is_empty():
		if player.mission_limits:
			return   # a mission without spells: the cells are hidden
		for entry in default_spell_entries():
			set_spell_state(entry["id"], 0, entry["max_charges"], 0.0, false)
		return
	var at_hand: bool = _player_shaman_at_hand()
	for spell in player.spells:
		set_spell_state(spell.id, spell.charges, spell.max_charges,
			spell.charge_progress, at_hand and spell.charges > 0, spell.active,
			player.seconds_to_next_charge(spell), spell.locked)


func _on_spell_pressed(spell_id: StringName) -> void:
	if _spell_targeting != null:
		_spell_targeting.toggle_targeting(spell_id)


func _on_portrait_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_on_portrait_pressed()


## Portrait click: centre the camera on the shaman and select ONLY her
## (select_units replaces the whole selection and clears any building).
func _on_portrait_pressed() -> void:
	var player: Tribe = _player_tribe()
	if player == null or not _player_shaman_at_hand():
		return
	var shaman: Unit = player.shaman
	if _selection != null:
		_selection.select_units([shaman] as Array[Unit])
	if _camera_rig != null:
		_camera_rig.global_position = shaman.position


## Mirrors the shaman into the portrait: her current animation (front view),
## tribe colour, health bar; corpse pose + respawn countdown while dead.
## Loads the portrait frames of one sprite kind (phase 10n: the player's shaman
## has her own look; the classic one until the match has chosen).
func _apply_portrait_look(kind: StringName) -> void:
	var portrait: Dictionary = UnitSpriteLibrary.make_portrait_frames(kind)
	_portrait_sprite.sprite_frames = portrait.frames
	_portrait_masks = portrait.masks
	_portrait_cell = portrait.cell
	_portrait_kind = kind


## What the shaman does while a mission keeps her off the map, with the time left ("3:20").
static func shaman_away_note(tribe: Tribe) -> String:
	if tribe.shaman_away_left < 0.0:
		return tribe.shaman_away_text
	var left: int = ceili(tribe.shaman_away_left)
	@warning_ignore("integer_division")
	return "%s\n%d:%02d" % [tribe.shaman_away_text, left / 60, left % 60]


func _refresh_portrait() -> void:
	if _portrait_sprite == null:
		return
	var player: Tribe = _player_tribe()
	# The shaman is chosen after the sidebar is built: switch the look once known.
	if player != null and Shaman.look_for(player.shaman_kind) != _portrait_kind:
		var anim: StringName = _portrait_sprite.animation
		_apply_portrait_look(Shaman.look_for(player.shaman_kind))
		if _portrait_sprite.sprite_frames.has_animation(anim):
			_portrait_sprite.animation = anim
		else:
			_portrait_sprite.animation = &"idle_front"
		_portrait_sprite.play()
		_update_portrait_mask()
	if player != null:
		# Goes through the shader, not modulate: a user sheet may carry a mask
		# that decides WHICH pixels take the tribe colour (as in the game world).
		var mat: ShaderMaterial = _portrait_sprite.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("tint", player.color)
			mat.set_shader_parameter("veil", PORTRAIT_AWAY_TINT
				if _player_shaman_alive() and not player.shaman_at_hand() else Color.WHITE)
	if _player_shaman_alive():
		var shaman: Unit = player.shaman
		# A standing shaman is frame-driven from _sync_portrait_rest (rest pose,
		# idle only once in a while) — everything else plays as an animation.
		if not (shaman.anim_base_name in UnitRenderer.RESTING_ANIMS):
			_set_portrait_anim(StringName("%s_front" % shaman.anim_base_name),
				shaman.anim_base_name)
		else:
			_sync_portrait_rest()
		_portrait_hp.value = float(shaman.health) / float(maxi(shaman.max_health, 1))
		var away: bool = not _player_shaman_at_hand()
		_portrait_status.text = shaman_away_note(player) if away else ""
		_portrait_status.visible = _portrait_status.text != ""
		return
	_set_portrait_anim(&"dead_front", &"dead")
	_portrait_hp.value = 0.0
	var remaining: float = -1.0
	if player != null:
		for b in player.buildings:
			if is_instance_valid(b) and b is ReincarnationSite:
				remaining = (b as ReincarnationSite).respawn_remaining()
				break
	if remaining >= 0.0:
		_portrait_status.text = "Wiederkehr in %d s" % int(ceil(remaining))
	else:
		_portrait_status.text = "Keine Wiederkehr"
	_portrait_status.visible = true


## The portrait used to LOOP the idle animation while the shaman stood around —
## but the world does not (user report 2026-11-15): a standing unit holds its
## rest pose and the idle animation runs only once every few seconds
## (UnitRenderer.idle_frame, hashed per unit). The portrait now asks the same
## function with the same inputs and shows exactly the frame the world shows:
## the rest pose (stand, or frame 1 of idle without a stand sheet) or the
## current frame of the idle run. Frame-driven, hence called every frame.
func _sync_portrait_rest() -> void:
	if _portrait_sprite == null or not _player_shaman_alive():
		return
	var shaman: Unit = _player_tribe().shaman
	if not (shaman.anim_base_name in UnitRenderer.RESTING_ANIMS):
		return
	var frames: SpriteFrames = _portrait_sprite.sprite_frames
	var idle: StringName = &"idle_front"
	if frames == null or not frames.has_animation(idle):
		return
	var run: int = UnitRenderer.idle_frame(Time.get_ticks_msec() - shaman.anim_start_ms,
		shaman._idle_seed, shaman._idle_interval_ms, frames.get_frame_count(idle),
		frames.get_animation_speed(idle))
	var anim: StringName = idle
	var frame: int = maxi(run, 0)
	if run < 0 and frames.has_animation(&"stand_front"):
		anim = &"stand_front"
		frame = 0
	_portrait_sprite.rotation = 0.0
	if _portrait_sprite.animation != anim:
		_portrait_sprite.animation = anim
	_portrait_sprite.pause()
	if _portrait_sprite.frame != frame:
		_portrait_sprite.frame = frame


func _set_portrait_anim(anim: StringName, base: StringName = &"idle") -> void:
	var frames: SpriteFrames = _portrait_sprite.sprite_frames
	if frames == null:
		return
	if not frames.has_animation(anim):
		anim = &"idle_front"
		base = &"idle"
	# The lying poses are painted UPRIGHT in the cell and rolled 90 degrees by
	# the UnitRenderer's shader. The portrait has no such shader, so it rotates
	# the node instead — otherwise the dead shaman stands to attention in here.
	# Same single direction as the renderer (UnitRenderer.LIE_ROLL = clockwise,
	# head to the right); in 2D a positive angle turns clockwise on screen.
	_portrait_sprite.rotation = PI * 0.5 \
		if PlaceholderSprites.anim_lies_flat(base) else 0.0
	if _portrait_sprite.animation != anim or not _portrait_sprite.is_playing():
		_portrait_sprite.play(anim)


# --- Spell display API ---------------------------------------------------------

func set_spell_state(id: StringName, charges: int, max_charges: int,
		charge_progress: float, castable: bool, active: bool = true,
		remaining_s: float = INF, locked: bool = false) -> void:
	if not _spell_ui.has(id):
		return
	var ui: Dictionary = _spell_ui[id]
	# Zaubersperre (2026-12-20): a locked spell reads like a paused one (dimmed, no
	# sweep) and its tooltip names the missing building, like a gated build button.
	var requires: String = String(ui.get("requires", ""))
	var button: Button = ui["button"]
	if requires != "":
		button.tooltip_text = "%s\n%s: %s" % [ui["tip"],
			"Gesperrt — lädt erst mit" if locked else "Benötigt", requires]
	active = active and not locked
	var pips: Array = ui["pips"]
	var st: Dictionary = pip_state(charges, max_charges, charge_progress)
	var filled: int = st["filled"]
	var progress: float = st["progress"]
	for i in range(pips.size()):
		var pip: ColorRect = pips[i]
		if i < filled:
			pip.color = _pip_full_color()
		elif i == filled and progress > 0.0:
			pip.color = _pip_empty_color().lerp(_pip_full_color(), progress)
		else:
			pip.color = _pip_empty_color()
	(ui["button"] as Button).disabled = not castable
	# Charge bar: how far the NEXT charge has filled. A switched-off spell
	# keeps its bar (the progress is preserved) but the cell is dimmed, so it
	# reads as "paused", not as "empty".
	var bar: ColorRect = ui["bar"]
	bar.anchor_right = progress
	bar.offset_right = 0.0
	bar.color = UiTheme.CHARGE_BLUE if active \
		else _pip_empty_color().lerp(UiTheme.CHARGE_BLUE, 0.4)
	(ui["cell"] as Control).modulate = Color.WHITE if active else Color(0.55, 0.55, 0.55)

	# Rate bar + ETA (phase 10k). The sweep only runs while the spell really
	# takes mana; a full or switched-off spell freezes it, which is the visual
	# difference between "paused" and "charging slowly".
	var sweeping: bool = active and progress > 0.0 or (active and charges < max_charges)
	ui["sweeping"] = sweeping and is_finite(remaining_s)
	ui["period"] = sweep_period(remaining_s)
	var rate: ColorRect = ui.get("rate") as ColorRect
	if rate != null:
		rate.color = UiTheme.GOLD if active else _pip_empty_color()
		if not bool(ui["sweeping"]):
			rate.anchor_right = 0.0
			rate.offset_right = 0.0
	var eta: Label = ui.get("eta") as Label
	if eta != null:
		var text: String = charge_eta_text(remaining_s) if active else ""
		eta.text = text
		eta.visible = text != ""


# --- Button actions ---------------------------------------------------------

func _on_build_pressed(scene: PackedScene) -> void:
	if _spell_targeting != null and _spell_targeting.is_active():
		_spell_targeting.cancel()   # only one target mode at a time
	if _build_menu != null and scene != null:
		_build_menu.start_placement(scene)


func _on_select_idle() -> void:
	if _unit_manager == null or _selection == null:
		return
	var idle: Array[Unit] = []
	for u: Unit in _unit_manager.get_units_of_tribe(_player_id):
		if is_instance_valid(u) and u is Brave and u.state == Unit.State.IDLE:
			idle.append(u)
	_selection.select_units(idle)


# --- Pause menu -------------------------------------------------------------

func _toggle_pause() -> void:
	var paused: bool = not get_tree().paused
	get_tree().paused = paused
	if _pause_menu != null:
		_pause_menu.visible = paused


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	# While placing a building, targeting a spell or with an armed attack-move,
	# Esc cancels that mode (handled there) instead of pausing.
	if _build_menu != null and _build_menu.is_active():
		return
	if _spell_targeting != null and _spell_targeting.is_active():
		return
	if SelectionManager.attack_arm_active:
		return
	_toggle_pause()
	get_viewport().set_input_as_handled()


# --- Colours ----------------------------------------------------------------

func _mana_fill_color() -> Color:
	return Color(0.35, 0.6, 1.0)


func _mana_empty_color() -> Color:
	return Color(0.1, 0.12, 0.18)


func _pip_full_color() -> Color:
	return UiTheme.GOLD_BRIGHT


func _pip_empty_color() -> Color:
	return Color(0.15, 0.11, 0.06)
