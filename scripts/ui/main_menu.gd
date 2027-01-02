class_name MainMenu extends Control

## Full-screen main menu (project main scene, phase 7). Pages built in code with
## the procedural UiTheme look: the root menu, the skirmish setup (AI count + map),
## the options, the sub-menus "Kampagne" and "Szenarios" (2026-12-12) and more. Starting a match stores a
## MatchConfig in GameState and switches to the game scene.
## Behind the pages runs a silent endless battle (user spec 2026-12-12): a Main
## of its own in MatchConfig.Mode.MENU_BATTLE (MenuBattle), freed with the menu.

const GAME_SCENE_PATH: String = "res://scenes/main.tscn"
## How dark the veil over the background battle ends up (alpha): the panels stay
## readable, the battle stays visible. It starts opaque and fades over BATTLE_FADE_IN.
const BATTLE_VEIL_ALPHA: float = 0.3
const BATTLE_FADE_IN: float = 1.5
## `-- nomenubattle`: the plain menu without the battle (diagnoses, slow machines).
const NO_BATTLE_ARG: String = "nomenubattle"

var _pages: Array[Control] = []
## Index of the survival scenario page in _pages.
const SURVIVAL_PAGE: int = 4
## Index of the save-game page in _pages (2026-11-23).
const LOAD_PAGE: int = 5
## Sub-menus of the root page: "Szenarios" (user spec 2026-12-12) holds the survival and
## vehicle scenarios and, since 2026-12-22, the start mission; "Kampagne" is the solar
## system with the six main campaigns (CampaignScreen, a full-screen page of its own).
const SCENARIOS_PAGE: int = 6
const CAMPAIGN_PAGE: int = 7
## "Fahrzeugszenarien" under "Szenarios" (user spec 2026-12-12).
const VEHICLES_PAGE: int = 8
var _load_list: VBoxContainer = null
var _load_status: Label = null
var _center: CenterContainer = null
var _campaign: CampaignScreen = null
## The veil over the background battle and the battle's Main (null until it runs).
var _background: ColorRect = null
var _battle: Node = null
var _ai_count_option: OptionButton = null
var _difficulty_option: OptionButton = null
## One personality choice per AI slot (2026-11-22); rows beyond the AI count hide.
var _personality_rows: Array[HBoxContainer] = []
var _personality_options: Array[OptionButton] = []
## Personality ids, index-aligned with the items of every personality option.
const PERSONALITY_CHOICES: Array[StringName] = [
	MatchConfig.PERSONALITY_RANDOM, &"aggressive", &"economic", &"defensive"]
const PERSONALITY_LABELS: Array[String] = ["Zufällig", "Aggressiv", "Ökonom", "Verteidiger"]
## Shaman choice per tribe (phase 10n): index 0 = the player, 1.. = the AI slots.
## The AI ones sit in the personality rows and hide with them.
var _shaman_options: Array[OptionButton] = []
## Same width for both columns of an AI row (Wesen | Schamanin), so they line up
## under their heads.
const MENU_COLUMN_WIDTH: float = 150.0
var _map_option: OptionButton = null
## "Wilde Tiere" (plans/10p stage 5, MatchConfig.animals).
var _animals_check: CheckButton = null
const ANIMALS_TOOLTIP: String = "Rehe und Affen leben auf der Karte. Braves jagen sie per " \
	+ "Rechtsklick und tragen das Fleisch zum Reinkarnationsplatz: Hütten vermehren sich " \
	+ "eine Zeit lang schneller."
## Weather (2026-12-23): the switch, and what it turns on.
var _weather_check: CheckButton = null
var _weather_option: OptionButton = null
const WEATHER_CHOICES: Array[StringName] = [Weather.CHANGEABLE, &"fog", &"rain", &"storm"]
var _map_desc: Label = null
## Selectable map ids, index-aligned with the OptionButton items.
var _map_ids: PackedStringArray = MapGenerator.map_ids()

## Controls page (rebinding): action currently waiting for a key press,
## &"" = no capture running.
var _rebind_action: StringName = &""
var _key_buttons: Dictionary = {}   # StringName action -> Button
var _rebind_hint: Label = null


## Short German blurb per map, shown under the selector.
static func _map_description(map_id: String) -> String:
	match map_id:
		"island": return "Runde Insel, Wasser ringsum. Standardgröße."
		"seenland": return "Doppelt groß. See in der Mitte, Start in den Ecken, angehobene Ecken."
		"plateau": return "Standardgröße. Start auf erhöhtem Plateau mit harten Kanten und einer Rampe."
		MapGenerator.ISLAND_LARGE: return "Doppelt groß. Runde Insel, Wasser ringsum, viel Platz zwischen den Basen."
		"flusstal": return "Doppelt groß. Ein Fluss teilt die Karte, drei Furten. Die KIs starten gemeinsam am Nordufer."
		"kontinent": return "Dreifach groß. Hügelland mit See; zwei Gebirgszüge mit je zwei Pässen trennen deinen Süden vom Norden der KIs."
		"inselreich": return "Dreifach groß. Jeder Stamm auf eigener Insel, dazu eine kleine Insel in der Mitte. Hinüber nur per Landbrücke."
		"rampen": return "Dreifach groß. Jeder Stamm auf hohem Plateau; je eine lange, steile Rampe führt hinab zum ebenen Platz in der Mitte. Rundum Wasser."
		MapGenerator.VOLCANO_WORLD: return "Doppelt groß. Blutrotes Meer unter einem Sternennebel. Jeder Stamm hat am Rand der Mitte ein Totem, das alle vier Minuten ein Opfer verlangt, sonst brechen Vulkane um die Siedlung aus. In der Mitte brodelt es immer."
	return ""


func _ready() -> void:
	# Leaving a match with an active time-lapse (F10) must not speed up the menu.
	Engine.time_scale = 1.0
	# Apply the persisted window resolution once at startup (main_menu is the
	# main scene); afterwards only the options menu changes it.
	GameSettings.apply_resolution()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_background = ColorRect.new()
	_background.name = "BattleVeil"
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_background.color = Color(0.09, 0.06, 0.04)
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	# The pages live in a CenterContainer: panels stay centred at any window
	# size (an anchor preset alone lets the growing panel expand down-right).
	_center = CenterContainer.new()
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_center)

	_pages.append(_build_root_page())
	_pages.append(_build_skirmish_page())
	_pages.append(_build_options_page())
	_pages.append(_build_controls_page())
	_pages.append(_build_survival_page())   # index SURVIVAL_PAGE
	_pages.append(_build_load_page())       # index LOAD_PAGE
	_pages.append(_build_scenarios_page())  # index SCENARIOS_PAGE
	_pages.append(_build_campaign_page())   # index CAMPAIGN_PAGE
	_pages.append(_build_vehicles_page())   # index VEHICLES_PAGE
	_show_page(0)
	# The animated bolt cursor, here with its light (user spec 2026-12-12).
	var cursor: GameCursor = GameCursor.new()
	cursor.name = "GameCursor"
	cursor.menu_mode = true
	add_child(cursor)

	# Headless verification hook: `godot ... -- skirmish=N [map=<id>] [no_animals]` skips the
	# menu and starts a skirmish with N AIs right away (the menu needs mouse input).
	var args: PackedStringArray = OS.get_cmdline_user_args()
	# Profiling shortcut (phase 8): `godot ... -- lagtest` starts the
	# reproducible early-lag scenario (seenland, 3 AIs + player; bergpass until it was
	# removed 2026-12-07) directly —
	# quick re-entry for editor-profiler runs (F10 time-lapse speeds up the
	# build-up phase in-game).
	if args.has("lagtest"):
		_launch.call_deferred(MatchConfig.skirmish(3, "seenland"))
		return
	# `godot ... -- stresstest` starts the stress-test match directly (same
	# scenario as the menu button — headless verification + profiler re-entry).
	if args.has("stresstest"):
		_launch.call_deferred(MatchConfig.stress_test())
		return
	# `-- startmission` / `-- debugbattle`: the menu's start mission and debug
	# battle directly (2026-12-11, quick access to the crossbow flak test unit).
	if args.has("startmission"):
		_launch.call_deferred(MatchConfig.start_mission())
		return
	# `-- mission=wolf_1`: a campaign mission directly (2026-12-20, MissionCatalog id).
	for arg in args:
		if arg.begins_with("mission="):
			_launch.call_deferred(_apply_weather_arg(
				MatchConfig.mission(StringName(arg.get_slice("=", 1))), args))
			return
	if args.has("debugbattle"):
		_launch.call_deferred(MatchConfig.debug_battle())
		return
	# `godot ... -- survival` starts the survival mode directly (same match as
	# the menu button "Überleben").
	if args.has("survival"):
		_launch.call_deferred(MatchConfig.survival())
		return
	# `godot ... -- survival_endless` starts the endless survival directly.
	if args.has("survival_endless"):
		_launch.call_deferred(MatchConfig.survival_endless())
		return
	# `-- survival_large` / `-- survival_golems`: the scenarios of 2026-11-19 directly.
	if args.has("survival_large"):
		_launch.call_deferred(MatchConfig.survival_large())
		return
	if args.has("survival_golems"):
		_launch.call_deferred(MatchConfig.survival_golems())
		return
	# `-- vehicles=catapult|fire_ram|flak`: a vehicle scenario directly (2026-12-12).
	for arg in args:
		if arg.begins_with("vehicles="):
			_launch.call_deferred(MatchConfig.vehicle_battle(StringName(arg.get_slice("=", 1))))
			return
	var map_arg: String = MapGenerator.DEFAULT_MAP
	for arg in args:
		if arg.begins_with("map="):
			map_arg = arg.get_slice("=", 1)
	for arg in args:
		if arg.begins_with("skirmish="):
			var config: MatchConfig = MatchConfig.skirmish(int(arg.get_slice("=", 1)), map_arg)
			# Neutral animals are in every skirmish (plans/10p stage 5) unless turned off.
			config.animals = not args.has("no_animals")
			for level in MatchConfig.Difficulty:
				if args.has("difficulty=" + level.to_lower()):
					config.difficulty = MatchConfig.Difficulty[level]
			_launch.call_deferred(_apply_weather_arg(config, args))
			return
	# The battle behind the menu, one frame later so the menu shows first. Only in
	# the tree: the suite builds the menu outside of it.
	if is_inside_tree() and not args.has(NO_BATTLE_ARG):
		_start_background_battle.call_deferred()


## Builds the background battle (user spec 2026-12-12) behind the pages and lets
## the veil fade from opaque to BATTLE_VEIL_ALPHA. The battle is a child of the
## menu: changing the scene frees it with everything it runs.
func _start_background_battle() -> void:
	if not is_inside_tree() or _battle != null:
		return
	var previous: MatchConfig = GameState.match_config
	GameState.match_config = MatchConfig.menu_battle()
	_battle = (load(GAME_SCENE_PATH) as PackedScene).instantiate()
	_battle.name = "MenuBattleWorld"
	add_child(_battle)
	move_child(_battle, 0)   # behind the veil and the pages
	# Main read the configuration in _ready; the menu's own stays as it was.
	GameState.match_config = previous
	var fade: Tween = create_tween()
	fade.tween_property(_background, "color:a", BATTLE_VEIL_ALPHA, BATTLE_FADE_IN)


# --- Page framework -----------------------------------------------------------

## Centered gold/brown panel with a title; returns the VBox for the content.
func _make_page(title_text: String) -> VBoxContainer:
	var page: PanelContainer = PanelContainer.new()
	page.add_theme_stylebox_override("panel", UiTheme.panel_style())
	page.custom_minimum_size = Vector2(340, 0)
	_center.add_child(page)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	page.add_child(vb)

	var game_title: Label = Label.new()
	game_title.text = "Populous — The End"
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.add_theme_font_size_override("font_size", 28)
	game_title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(game_title)

	var subtitle: Label = Label.new()
	subtitle.text = title_text
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(subtitle)

	vb.add_child(HSeparator.new())
	# _pages indexes the PanelContainer; content goes into the VBox.
	return vb


func _show_page(index: int) -> void:
	for i in range(_pages.size()):
		_pages[i].visible = i == index
	if _battle != null:
		_rest_battle(index == CAMPAIGN_PAGE)


## The campaign screen covers the background battle completely: it rests meanwhile and its
## world is not drawn.
func _rest_battle(rest: bool) -> void:
	_battle.process_mode = Node.PROCESS_MODE_DISABLED if rest else Node.PROCESS_MODE_INHERIT
	if is_inside_tree():
		get_viewport().disable_3d = rest


func _exit_tree() -> void:
	# The match that follows draws into the same viewport.
	get_viewport().disable_3d = false


func _add_button(vb: VBoxContainer, text: String, handler: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(button)
	button.pressed.connect(handler)
	vb.add_child(button)
	return button


# --- Pages ---------------------------------------------------------------------

func _build_root_page() -> Control:
	var vb: VBoxContainer = _make_page("Hauptmenü")
	_add_button(vb, "Neues Skirmish", func() -> void: _show_page(1))
	_add_button(vb, "Kampagne", _open_campaign)
	_add_button(vb, "Szenarios", func() -> void: _show_page(SCENARIOS_PAGE))
	_add_button(vb, "Debugschlacht", _start_debug_battle)
	_add_button(vb, "Spielstand laden", _open_load_page)
	_add_button(vb, "Stresstest", _start_stress_test)
	_add_button(vb, "Handbuch", _open_handbook)
	_add_button(vb, "Optionen", func() -> void: _show_page(2))
	_add_button(vb, "Beenden", func() -> void: get_tree().quit())
	return vb.get_parent() as Control


## Handbook overlay (user spec 2026-12-06), created on first use above the pages.
var _handbook: Handbook = null


func _open_handbook() -> void:
	if _handbook == null:
		_handbook = Handbook.new()
		add_child(_handbook)
	_handbook.open()


## "Szenarios" (user spec 2026-12-12): the way to the survival and vehicle scenarios; the
## start mission moved here from "Kampagne" (user spec 2026-12-22).
func _build_scenarios_page() -> Control:
	var vb: VBoxContainer = _make_page("Szenarios")
	_add_button(vb, "Survivalszenarien", func() -> void: _show_page(SURVIVAL_PAGE))
	_add_button(vb, "Fahrzeugszenarien", func() -> void: _show_page(VEHICLES_PAGE))
	_add_button(vb, "Startmission", _start_mission)
	vb.add_child(HSeparator.new())
	_add_button(vb, "Zurück", func() -> void: _show_page(0))
	return vb.get_parent() as Control


## Vehicle scenarios (user spec 2026-12-12): one per ground vehicle kind, to watch
## the vehicles at work (MatchConfig.vehicle_battle).
func _build_vehicles_page() -> Control:
	var vb: VBoxContainer = _make_page("Fahrzeugszenarien")
	for kind in MatchConfig.VEHICLE_KINDS:
		_add_button(vb, MatchConfig.vehicle_label(kind),
			func() -> void: _launch(MatchConfig.vehicle_battle(kind)))
	var note: Label = Label.new()
	note.text = ("Deine Armee aus %d Kriegern, Feuerkriegern und Predigern mit %d voll mit Technikern "
		+ "besetzten Fahrzeugen der gewählten Art. Nach %.0f s greifen %d Gegner aus demselben Mix an.") % [
		Balance.VEHICLE_SCENARIO_ARMY, Balance.VEHICLE_SCENARIO_VEHICLES,
		Balance.VEHICLE_SCENARIO_ENEMY_DELAY, Balance.VEHICLE_SCENARIO_ENEMIES]
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	note.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(note)
	vb.add_child(HSeparator.new())
	_add_button(vb, "Zurück", func() -> void: _show_page(SCENARIOS_PAGE))
	return vb.get_parent() as Control


## "Kampagne" (user spec 2026-12-22): the solar system of the six main campaigns. The page
## builds itself when it is opened first (_open_campaign).
func _build_campaign_page() -> Control:
	_campaign = CampaignScreen.new()
	_campaign.back_requested.connect(func() -> void: _show_page(0))
	_campaign.mission_requested.connect(func(id: StringName) -> void:
		_launch(MatchConfig.start_mission() if id == CampaignCatalog.PLACEHOLDER else MatchConfig.mission(id)))
	add_child(_campaign)
	return _campaign


func _open_campaign() -> void:
	_show_page(CAMPAIGN_PAGE)
	_campaign.open()


## Survival scenarios (user spec 2026-11-16): the 20-wave survival and the
## endless one, where the waves never stop and keep growing. Reached through
## "Szenarios" since 2026-12-12, so "Zurück" leads there.
func _build_survival_page() -> Control:
	var vb: VBoxContainer = _make_page("Survivalszenarien")
	_add_button(vb, "Überleben (%d Wellen)" % Balance.SURVIVAL_WAVE_COUNT, _start_survival)
	_add_button(vb, "Endlos-Überleben", _start_survival_endless)
	_add_button(vb, "Überleben auf großer Karte (%d Wellen)" % Balance.SURVIVAL_WAVE_COUNT,
		func() -> void: _launch(MatchConfig.survival_large()))
	_add_button(vb, "Golemin-Überleben", func() -> void: _launch(MatchConfig.survival_golems()))
	var note: Label = Label.new()
	note.text = ("Endlos: nach Welle %d geht es weiter, jede Welle größer als die davor — bis die Basis fällt.\n"
		+ "Große Karte: doppelte Kantenlänge, doppelter Zuwachs je Welle, doppelte Pause.\n"
		+ "Golemin-Überleben: zwei Goleminnen mit %.1f m, Gegner von allen Seiten, %d mehr je Welle alle %.0f s — "
		+ "verloren, wenn beide tot sind.") % [Balance.SURVIVAL_WAVE_COUNT, Balance.GOLEM_SURVIVAL_HEIGHT,
		Balance.GOLEM_SURVIVAL_WAVE_STEP, Balance.GOLEM_SURVIVAL_INTERVAL]
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	note.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(note)
	vb.add_child(HSeparator.new())
	_add_button(vb, "Zurück", func() -> void: _show_page(SCENARIOS_PAGE))
	return vb.get_parent() as Control


## Save games (2026-11-23): one button per slot, newest first. Today the match
## writes only the quick slot, but the list already shows every slot on disk.
func _build_load_page() -> Control:
	var vb: VBoxContainer = _make_page("Spielstand laden")
	_load_list = VBoxContainer.new()
	_load_list.add_theme_constant_override("separation", 6)
	vb.add_child(_load_list)
	_load_status = Label.new()
	_load_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_status.custom_minimum_size = Vector2(300, 0)
	_load_status.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(_load_status)
	vb.add_child(HSeparator.new())
	_add_button(vb, "Zurück", func() -> void: _show_page(0))
	return vb.get_parent() as Control


func _open_load_page() -> void:
	for child in _load_list.get_children():
		child.queue_free()
	var slots: Array[Dictionary] = SaveGame.list_slots()
	_load_status.text = ("" if not slots.is_empty()
		else "Noch kein Spielstand vorhanden. Im Spiel speichert F5 (oder das Pausemenü).")
	for header in slots:
		var slot: String = String(header.get("slot", ""))
		_add_button(_load_list, SaveGame.describe(header), func() -> void:
			var error: String = SaveGame.load_into_game(get_tree(), slot)
			if error != "":
				_load_status.text = error)
	_show_page(LOAD_PAGE)


func _build_skirmish_page() -> Control:
	var vb: VBoxContainer = _make_page("Neues Skirmish")

	var headings := HBoxContainer.new()
	var options := HBoxContainer.new()
	vb.add_child(headings)
	vb.add_child(options)
	for text in ["Gegner (KIs)", "Schwierigkeit"]:
		var label := Label.new()
		label.text = text
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
		headings.add_child(label)
	_ai_count_option = OptionButton.new()
	UiTheme.style_button(_ai_count_option)
	for n in range(MatchConfig.MIN_AI, MatchConfig.MAX_AI + 1):
		_ai_count_option.add_item("%d KI%s" % [n, "" if n == 1 else "s"], n)
	_ai_count_option.select(0)
	_ai_count_option.item_selected.connect(func(_i: int) -> void: _update_personality_rows())
	_ai_count_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(_ai_count_option)
	_difficulty_option = OptionButton.new()
	UiTheme.style_button(_difficulty_option)
	_difficulty_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for label in MatchConfig.DIFFICULTY_LABELS:
		_difficulty_option.add_item(label)
	_difficulty_option.select(MatchConfig.Difficulty.HARD)
	_difficulty_option.tooltip_text = "Gilt für alle KIs. Auf Leicht und Mittel hast du mehr Zeit " \
		+ "zum Aufbauen. Die KI greift seltener an und bildet weniger Kämpfer aus."
	options.add_child(_difficulty_option)

	# The player's shaman (phase 10n).
	var own_label: Label = Label.new()
	own_label.text = "Deine Schamanin"
	own_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(own_label)
	var own_shaman: OptionButton = _make_shaman_option()
	vb.add_child(own_shaman)
	_shaman_options.append(own_shaman)

	# Wesen (personality, 2026-11-22) and shaman (10n) per AI: aggressive attacks
	# early, the economist builds many huts first, the defender towers and vehicles.
	var pers_label: Label = Label.new()
	pers_label.text = "KIs"
	pers_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	pers_label.tooltip_text = "Wesen:\n" \
		+ "Aggressiv: greift früh mit kleinen Wellen an.\n" \
		+ "Ökonom: baut früh viele Hütten, greift später und stärker an.\n" \
		+ "Verteidiger: mehr Türme, früh Fahrzeuge, breitet sich langsamer aus.\n\n" \
		+ "Die KI plant nach ihrer Schamanin um."
	pers_label.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(pers_label)
	# Column heads over the two selectors of every AI row.
	var head: HBoxContainer = HBoxContainer.new()
	var head_gap: Control = Control.new()
	head_gap.custom_minimum_size = Vector2(48, 0)
	head.add_child(head_gap)
	for text in ["Wesen", "Schamanin"]:
		var col: Label = Label.new()
		col.text = text
		col.custom_minimum_size = Vector2(MENU_COLUMN_WIDTH, 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_color_override("font_color", UiTheme.GOLD)
		head.add_child(col)
	vb.add_child(head)
	for slot in range(MatchConfig.MAX_AI):
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = Label.new()
		name_label.text = "KI %d" % (slot + 1)
		name_label.custom_minimum_size = Vector2(48, 0)
		name_label.add_theme_color_override("font_color", UiTheme.GOLD)
		row.add_child(name_label)
		var option: OptionButton = OptionButton.new()
		UiTheme.style_button(option)
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size = Vector2(MENU_COLUMN_WIDTH, 0)
		option.tooltip_text = "Wesen"
		for label in PERSONALITY_LABELS:
			option.add_item(label)
		option.select(0)
		row.add_child(option)
		var shaman_option: OptionButton = _make_shaman_option()
		shaman_option.custom_minimum_size = Vector2(MENU_COLUMN_WIDTH, 0)
		row.add_child(shaman_option)
		vb.add_child(row)
		_personality_rows.append(row)
		_personality_options.append(option)
		_shaman_options.append(shaman_option)
	_update_personality_rows()

	var map_label: Label = Label.new()
	map_label.text = "Karte"
	map_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(map_label)
	_map_option = OptionButton.new()
	UiTheme.style_button(_map_option)
	for map_id in _map_ids:
		_map_option.add_item(MapGenerator.display_name(map_id))
	_map_option.select(0)
	_map_option.item_selected.connect(_on_map_selected)
	vb.add_child(_map_option)

	_map_desc = Label.new()
	_map_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_desc.custom_minimum_size = Vector2(300, 0)
	_map_desc.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(_map_desc)

	# Neutral animals (plans/10p stage 5): on by default, greyed out on a world without any.
	_animals_check = CheckButton.new()
	_animals_check.text = "Wilde Tiere"
	_animals_check.button_pressed = true
	_animals_check.tooltip_text = ANIMALS_TOOLTIP
	vb.add_child(_animals_check)

	# Weather (user spec 2026-12-22): off by default; on, the kind next to it counts.
	var weather_row: HBoxContainer = HBoxContainer.new()
	_weather_check = CheckButton.new()
	_weather_check.text = "Wetter"
	_weather_check.tooltip_text = "Aus: immer sonnig, ohne Wirkung. An: Nebel, Regen oder Sturm " \
		+ "verändern Sicht, Fernschaden, Brände und Baumwuchs, für alle Stämme gleich."
	_weather_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_row.add_child(_weather_check)
	_weather_option = OptionButton.new()
	UiTheme.style_button(_weather_option)
	_weather_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(WEATHER_CHOICES.size()):
		_weather_option.add_item(Weather.choice_name(WEATHER_CHOICES[i]))
		_weather_option.set_item_tooltip(i, _weather_tooltip(WEATHER_CHOICES[i]))
	_weather_option.select(0)
	_weather_option.disabled = true
	_weather_check.toggled.connect(func(on: bool) -> void: _weather_option.disabled = not on)
	weather_row.add_child(_weather_option)
	vb.add_child(weather_row)
	_on_map_selected(0)

	vb.add_child(HSeparator.new())
	_add_button(vb, "Starten", _start_skirmish)
	_add_button(vb, "Zurück", func() -> void: _show_page(0))
	return vb.get_parent() as Control


func _build_options_page() -> Control:
	var vb: VBoxContainer = _make_page("Optionen")

	# Ein Regler je Kanal (Gesamt, Effekte, Bedienung, Musik & Umgebung); die
	# Liste steht in AudioSettings.CHANNELS, der Bau in UiTheme.volume_row.
	var sound_label: Label = Label.new()
	sound_label.text = "Lautstärke"
	sound_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(sound_label)
	for channel in AudioSettings.CHANNELS:
		vb.add_child(UiTheme.volume_row(channel["key"] as StringName, 220))

	# FPS overlay toggle (phase 8), persisted via GameSettings.
	var fps_check: CheckButton = CheckButton.new()
	fps_check.text = "FPS-Anzeige"
	UiTheme.style_button(fps_check)
	fps_check.button_pressed = GameSettings.show_fps()
	fps_check.toggled.connect(GameSettings.set_show_fps)
	vb.add_child(fps_check)

	# Weather effects (2026-12-23), persisted via GameSettings.
	var weather_label: Label = Label.new()
	weather_label.text = "Wettereffekte"
	weather_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(weather_label)
	var weather_quality: OptionButton = OptionButton.new()
	UiTheme.style_button(weather_quality)
	weather_quality.add_item("Voll")
	weather_quality.add_item("Reduziert")
	weather_quality.tooltip_text = "Reduziert: halb so viel Regen, keine Pfützen, kein Wetterleuchten."
	weather_quality.select(1 if GameSettings.weather_reduced() else 0)
	weather_quality.item_selected.connect(func(index: int) -> void:
		GameSettings.set_weather_reduced(index == 1))
	vb.add_child(weather_quality)

	# The demon golem's other model (2026-12-25), persisted via GameSettings.
	var ballerina_check: CheckButton = CheckButton.new()
	ballerina_check.text = "Dämonengolemin mit Ballerinas"
	UiTheme.style_button(ballerina_check)
	ballerina_check.tooltip_text = "An: neues Modell mit Sneaker-Ballerinas. Aus: bisheriges Modell mit " \
		+ "Jeansschuhen. Nur das Aussehen, gilt für neu erscheinende Dämonengoleminnen."
	ballerina_check.button_pressed = GameSettings.demon_ballerina()
	ballerina_check.toggled.connect(GameSettings.set_demon_ballerina)
	vb.add_child(ballerina_check)

	# Window resolution (bug backlog #1), persisted via GameSettings.
	var resolution_label: Label = Label.new()
	resolution_label.text = "Auflösung"
	resolution_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(resolution_label)

	var resolution_option: OptionButton = OptionButton.new()
	UiTheme.style_button(resolution_option)
	for res in GameSettings.RESOLUTIONS:
		resolution_option.add_item("%d × %d" % [res.x, res.y])
	var current_index: int = GameSettings.RESOLUTIONS.find(GameSettings.resolution())
	resolution_option.select(maxi(current_index, 0))
	resolution_option.item_selected.connect(func(index: int) -> void:
		GameSettings.set_resolution(GameSettings.RESOLUTIONS[index])
		GameSettings.apply_resolution())
	vb.add_child(resolution_option)

	vb.add_child(HSeparator.new())
	_add_button(vb, "Steuerung", func() -> void: _show_page(3))
	_add_button(vb, "Zurück", func() -> void: _show_page(0))
	return vb.get_parent() as Control


## Controls page (index 3): every rebindable action as a label + key button.
## Clicking a key button starts the capture mode (_input); the next key press
## rebinds via InputSettings, Esc cancels, conflicts are rejected with a hint.
func _build_controls_page() -> Control:
	var vb: VBoxContainer = _make_page("Steuerung")

	var scroll: ScrollContainer = ScrollContainer.new()
	# ~25 rows would blow past the window height — scroll inside the panel.
	scroll.custom_minimum_size = Vector2(460, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var last_category: String = ""
	for entry in InputSettings.ACTIONS:
		var action: StringName = entry[0]
		var category: String = entry[2]
		if category != last_category:
			last_category = category
			var header: Label = Label.new()
			header.text = category
			header.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
			list.add_child(header)

		var row: HBoxContainer = HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(row)

		var name_label: Label = Label.new()
		name_label.text = entry[1]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)

		var key_button: Button = Button.new()
		key_button.text = InputSettings.key_display_name(action)
		key_button.custom_minimum_size = Vector2(90, 0)
		UiTheme.style_button(key_button)
		key_button.pressed.connect(_start_rebind.bind(action))
		row.add_child(key_button)
		_key_buttons[action] = key_button

	vb.add_child(HSeparator.new())
	_rebind_hint = Label.new()
	_rebind_hint.text = " "
	_rebind_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rebind_hint.custom_minimum_size = Vector2(300, 0)
	_rebind_hint.add_theme_color_override("font_color", UiTheme.GOLD)
	vb.add_child(_rebind_hint)

	_add_button(vb, "Auf Standard zurücksetzen", _on_reset_bindings)
	_add_button(vb, "Zurück", func() -> void:
		_end_rebind()
		_show_page(2))
	return vb.get_parent() as Control


func _start_rebind(action: StringName) -> void:
	# Refresh a possibly still-capturing previous button first.
	_end_rebind()
	_rebind_action = action
	var button: Button = _key_buttons[action]
	button.text = "Taste drücken…"
	# Without this, Space/Enter would activate the focused button again
	# instead of being captured as the new binding.
	button.release_focus()
	_rebind_hint.text = "Neue Taste für »%s« drücken — Esc bricht ab." \
		% InputSettings.action_label(action)


func _end_rebind() -> void:
	_rebind_action = &""
	for action in _key_buttons:
		(_key_buttons[action] as Button).text = InputSettings.key_display_name(action)


func _on_reset_bindings() -> void:
	_end_rebind()
	InputSettings.reset_all()
	for action in _key_buttons:
		(_key_buttons[action] as Button).text = InputSettings.key_display_name(action)
	_rebind_hint.text = "Alle Tasten auf Standard zurückgesetzt."


## Key capture for the controls page. _input (not _unhandled_input) so the
## pressed key cannot be swallowed by a focused control first.
func _input(event: InputEvent) -> void:
	if _rebind_action == &"" or not (event is InputEventKey):
		return
	var key: InputEventKey = event
	if not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if key.physical_keycode == KEY_ESCAPE:
		_end_rebind()
		_rebind_hint.text = "Abgebrochen."
		return
	var other: StringName = InputSettings.action_using_keycode(
		int(key.physical_keycode), _rebind_action)
	if other == _rebind_action:
		# Same key again: nothing to change, just leave the capture mode.
		_end_rebind()
		_rebind_hint.text = " "
		return
	if other != &"":
		var owner_label: String = InputSettings.action_label(other)
		if other == &"ui_cancel":
			owner_label = "Abbrechen/Pause (Esc)"
		elif other in InputSettings._BLOCKED_ACTIONS:
			owner_label = "Debug (%s)" % OS.get_keycode_string(key.physical_keycode)
		_rebind_hint.text = "Taste bereits belegt: %s — andere Taste drücken." % owner_label
		return
	var rebound: StringName = _rebind_action
	InputSettings.rebind(rebound, int(key.physical_keycode))
	_end_rebind()
	_rebind_hint.text = "»%s« liegt jetzt auf %s." % [
		InputSettings.action_label(rebound),
		InputSettings.key_display_name(rebound)]


# --- Match start -----------------------------------------------------------------

func _on_map_selected(index: int) -> void:
	if _map_desc != null and index >= 0 and index < _map_ids.size():
		_map_desc.text = _map_description(_map_ids[index])
		if _animals_check != null:
			var none: bool = WorldLook.for_map(_map_ids[index]).animal_density <= 0.0
			_animals_check.disabled = none
			_animals_check.tooltip_text = "Auf dieser Karte leben keine Tiere." if none \
				else ANIMALS_TOOLTIP


## One shaman selector (phase 10n): "Zufällig" first, then ShamanKind.SELECTABLE;
## every entry explains her boons on hover.
func _make_shaman_option() -> OptionButton:
	var option: OptionButton = OptionButton.new()
	UiTheme.style_button(option)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.tooltip_text = "Schamanin"
	var ids: Array[StringName] = [ShamanKind.RANDOM]
	ids.append_array(ShamanKind.SELECTABLE)
	for i in range(ids.size()):
		option.add_item(ShamanKind.display_name(ids[i]))
		option.set_item_tooltip(i, ShamanKind.description(ids[i]))
	option.select(0)
	return option


## The shaman id behind entry `index` of a _make_shaman_option selector.
static func shaman_choice_for_index(index: int) -> StringName:
	if index <= 0 or index > ShamanKind.SELECTABLE.size():
		return ShamanKind.RANDOM
	return ShamanKind.SELECTABLE[index - 1]


## Shows one personality row per selected AI.
func _update_personality_rows() -> void:
	var count: int = _ai_count_option.get_selected_id() if _ai_count_option != null else 1
	for slot in range(_personality_rows.size()):
		_personality_rows[slot].visible = slot < count


func _skirmish_config() -> MatchConfig:
	var ai_count: int = _ai_count_option.get_selected_id()
	var map_id: String = _map_ids[_map_option.selected]
	var personalities: Array[StringName] = []
	for slot in range(ai_count):
		var index: int = _personality_options[slot].selected if slot < _personality_options.size() else 0
		personalities.append(PERSONALITY_CHOICES[clampi(index, 0, PERSONALITY_CHOICES.size() - 1)])
	# Shamans in tribe order: the player, then the AIs that take part.
	var shamans: Array[StringName] = []
	for id in range(1 + ai_count):
		shamans.append(shaman_choice_for_index(_shaman_options[id].selected)
			if id < _shaman_options.size() else ShamanKind.RANDOM)
	var config: MatchConfig = MatchConfig.skirmish(ai_count, map_id, personalities, shamans)
	config.animals = _animals_check == null or _animals_check.button_pressed
	config.weather = _chosen_weather()
	config.difficulty = _difficulty_option.selected as MatchConfig.Difficulty
	return config


func _start_skirmish() -> void:
	_launch(_skirmish_config())


## What the weather switch and its selector ask for (Weather.OFF while it is off).
func _chosen_weather() -> StringName:
	if _weather_check == null or not _weather_check.button_pressed:
		return Weather.OFF
	return WEATHER_CHOICES[clampi(_weather_option.selected, 0, WEATHER_CHOICES.size() - 1)]


static func _weather_tooltip(id: StringName) -> String:
	if id == Weather.CHANGEABLE:
		return Weather.skirmish_forecast()
	return Weather.effect_text(Weather.IDS.find(id) as Weather.Kind)


## `-- weather=fog|rain|storm|changeable` for the direct starts (skirmish and missions).
static func _apply_weather_arg(config: MatchConfig, args: PackedStringArray) -> MatchConfig:
	for arg in args:
		if arg.begins_with("weather="):
			var id: StringName = StringName(arg.get_slice("=", 1))
			if Weather.is_choice(id):
				config.weather = id
			else:
				push_warning("Unbekanntes Wetter: %s" % id)
	return config


func _start_mission() -> void:
	_launch(MatchConfig.start_mission())


func _start_debug_battle() -> void:
	_launch(MatchConfig.debug_battle())


func _start_stress_test() -> void:
	_launch(MatchConfig.stress_test())


func _start_survival() -> void:
	_launch(MatchConfig.survival())


func _start_survival_endless() -> void:
	_launch(MatchConfig.survival_endless())


func _launch(config: MatchConfig) -> void:
	GameState.match_config = config
	get_tree().change_scene_to_file(GAME_SCENE_PATH)
