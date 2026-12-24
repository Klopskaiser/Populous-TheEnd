class_name CampaignScreen extends Control

## The campaign menu (user spec 2026-12-22): a map of the solar system with the mission's
## world in the middle (SolarSystemView), on the left the choice of the campaign and its
## shaman in 3D (ShamanStage), on the right the introduction with the start button, at the
## bottom the missions as a string of pearls (MissionPearls).
##
## Texts and order come from CampaignCatalog, what is open from CampaignProgress. Locked
## missions can be looked at but not started. Everything is built on the first open():
## the main menu creates the page without paying for it.

signal back_requested()
signal mission_requested(mission_id: StringName)

const EDGE: float = 36.0
const MEDALLION: float = 92.0
const STAGE_SIZE: Vector2 = Vector2(430, 760)
const PANEL_WIDTH: float = 430.0
const PORTRAIT_PATH: String = "ui/campaign/portrait_%s.png"
const FADE_TIME: float = 0.45
const TEXT_FADE: float = 0.22

var campaign: StringName = ShamanKind.WEREWOLF
var index: int = 0

var _built: bool = false
var _system: SolarSystemView = null
var _stage: ShamanStage = null
var _pearls: MissionPearls = null
var _medallions: Dictionary = {}   # campaign -> Button
var _campaign_title: Label = null
var _campaign_tagline: Label = null
var _world_label: Label = null
var _info: VBoxContainer = null
var _heading: Label = null
var _title: Label = null
var _kind: Label = null
var _intro: Label = null
var _unlocks: Label = null
var _status: Label = null
var _start: Button = null
var _text_tween: Tween = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func is_built() -> bool:
	return _built


## Shows the campaign at its next open mission.
func open(which: StringName = campaign) -> void:
	if not _built:
		_build()
	_show_campaign(which if CampaignCatalog.is_open(which) else ShamanKind.WEREWOLF)
	if is_inside_tree():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, FADE_TIME)


func select_mission(new_index: int) -> void:
	new_index = clampi(new_index, 0, CampaignCatalog.mission_count(campaign) - 1)
	if new_index == index:
		return
	index = new_index
	_pearls.select(index)
	_system.fly_to(index)
	_change_texts()


## Can the shown mission be started right now?
func can_start() -> bool:
	return CampaignProgress.is_unlocked(campaign, index) and CampaignCatalog.is_built(campaign, index)


func start_mission() -> void:
	if can_start():
		mission_requested.emit(CampaignCatalog.mission_id(campaign, index))


func _show_campaign(which: StringName) -> void:
	campaign = which
	index = CampaignProgress.current_index(campaign)
	var looks: Array[StringName] = []
	var orbits: Array[int] = []
	var locked: Array[bool] = []
	var colors: Array[Color] = []
	var states: Array[int] = []
	var titles: PackedStringArray = PackedStringArray()
	for i in range(CampaignCatalog.mission_count(campaign)):
		var look: StringName = CampaignCatalog.look(campaign, i)
		var is_open: bool = CampaignProgress.is_unlocked(campaign, i)
		looks.append(look)
		orbits.append(CampaignCatalog.orbit(campaign, i))
		locked.append(not is_open)
		colors.append(DiscPlanet.pearl_color(look))
		var state: int = MissionPearls.State.OPEN if is_open else MissionPearls.State.LOCKED
		if CampaignProgress.is_completed(CampaignCatalog.key(campaign, i)):
			state = MissionPearls.State.DONE
		states.append(state)
		titles.append("%d. %s (%s)" % [i + 1, CampaignCatalog.title(campaign, i), CampaignCatalog.world_name(campaign, i)])
	_system.setup(looks, orbits, locked, index)
	_pearls.setup(colors, states, titles, index)
	_stage.show_shaman(campaign)
	_campaign_title.text = CampaignCatalog.campaign_title(campaign)
	_campaign_tagline.text = CampaignCatalog.tagline(campaign)
	for id in _medallions:
		(_medallions[id] as Button).button_pressed = id == campaign
	_fill_texts()


func _change_texts() -> void:
	if not is_inside_tree():
		_fill_texts()
		return
	if _text_tween != null:
		_text_tween.kill()
	_text_tween = create_tween()
	_text_tween.tween_property(_info, "modulate:a", 0.0, TEXT_FADE)
	_text_tween.parallel().tween_property(_world_label, "modulate:a", 0.0, TEXT_FADE)
	_text_tween.tween_callback(_fill_texts)
	_text_tween.tween_property(_info, "modulate:a", 1.0, TEXT_FADE * 2.0)
	_text_tween.parallel().tween_property(_world_label, "modulate:a", 1.0, _system.fly_time() * 0.6)


func _fill_texts() -> void:
	var entry: Dictionary = CampaignCatalog.entry(campaign, index)
	_world_label.text = CampaignCatalog.world_name(campaign, index)
	_heading.text = "Mission %d von %d" % [index + 1, CampaignCatalog.mission_count(campaign)]
	_title.text = CampaignCatalog.title(campaign, index)
	_kind.text = String(entry["kind"])
	_intro.text = String(entry["intro"])
	_unlocks.text = "Neu: %s" % entry["unlocks"]
	_start.disabled = not can_start()
	if not CampaignProgress.is_unlocked(campaign, index):
		_start.text = "Gesperrt"
		_status.text = "Gewinne zuerst Mission %d, „%s“." % [index, CampaignCatalog.title(campaign, index - 1)]
	elif not CampaignCatalog.is_built(campaign, index):
		_start.text = "In Vorbereitung"
		_status.text = "Diese Mission gibt es noch nicht."
	elif CampaignCatalog.is_placeholder(campaign, index):
		_start.text = "Startmission starten"
		_status.text = "Platzhalter für diese Kampagne."
	else:
		_start.text = "Mission starten"
		_status.text = "Schon gewonnen." if CampaignProgress.is_completed(CampaignCatalog.key(campaign, index)) else ""


## Arrow keys switch the mission, Enter starts it, Esc leads back.
func _unhandled_key_input(event: InputEvent) -> void:
	if not _built or not is_visible_in_tree() or not event.is_pressed():
		return
	if event.is_action_pressed(&"ui_left"):
		select_mission(index - 1)
	elif event.is_action_pressed(&"ui_right"):
		select_mission(index + 1)
	elif event.is_action_pressed(&"ui_accept"):
		start_mission()
	elif (event as InputEventKey).keycode == KEY_ESCAPE:
		back_requested.emit()
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()


# --- Building the page -----------------------------------------------------------------------

func _build() -> void:
	_built = true
	_system = SolarSystemView.new()
	_system.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_system)
	_build_shades()
	_build_left()
	_build_right()
	_build_bottom()


## Darkens the picture towards the sides so that text and figure stand out.
func _build_shades() -> void:
	for side in [0.0, 1.0]:
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, Color(0.01, 0.01, 0.03, 0.78))
		gradient.set_color(1, Color(0.01, 0.01, 0.03, 0.0))
		var tex: GradientTexture2D = GradientTexture2D.new()
		tex.gradient = gradient
		tex.width = 128
		tex.height = 4
		tex.fill_from = Vector2(side, 0)
		tex.fill_to = Vector2(1.0 - side, 0)
		var shade: TextureRect = TextureRect.new()
		shade.texture = tex
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchor(shade, Vector2(side, 0), Vector2(side, 1), Vector2(-620.0 * side, 0), Vector2(620.0 * (1.0 - side), 0))
		add_child(shade)


func _build_left() -> void:
	_stage = ShamanStage.new()
	_anchor(_stage, Vector2(0, 0.5), Vector2(0, 0.5), Vector2(EDGE + MEDALLION + 8.0, -STAGE_SIZE.y * 0.5 + 60.0) - ShamanStage.MARGIN,
		Vector2(EDGE + MEDALLION + 8.0 + STAGE_SIZE.x + ShamanStage.MARGIN.x, STAGE_SIZE.y * 0.5 + 60.0))
	add_child(_stage)

	var head: VBoxContainer = VBoxContainer.new()
	head.add_theme_constant_override("separation", 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(head, Vector2.ZERO, Vector2.ZERO, Vector2(EDGE, 28), Vector2(620, 150))
	add_child(head)
	_add_label(head, "Kampagne", 20, UiTheme.GOLD)
	_campaign_title = _add_label(head, "", 44, UiTheme.GOLD_BRIGHT)
	_campaign_tagline = _add_label(head, "", 20, UiTheme.TEXT)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	var height: float = CampaignCatalog.ORDER.size() * (MEDALLION + 12.0) - 12.0
	_anchor(column, Vector2(0, 0.5), Vector2(0, 0.5), Vector2(EDGE, -height * 0.5 + 40.0),
		Vector2(EDGE + MEDALLION, height * 0.5 + 40.0))
	add_child(column)
	var group: ButtonGroup = ButtonGroup.new()
	for id in CampaignCatalog.ORDER:
		column.add_child(_make_medallion(id, group))


## Round portrait button of one campaign; a campaign without missions is dark and closed.
func _make_medallion(id: StringName, group: ButtonGroup) -> Button:
	var is_open: bool = CampaignCatalog.is_open(id)
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.disabled = not is_open
	button.custom_minimum_size = Vector2.ONE * MEDALLION
	button.tooltip_text = CampaignCatalog.campaign_title(id) + ("" if is_open else "\nDiese Kampagne folgt noch.")
	button.add_theme_stylebox_override("normal", _medallion_box(UiTheme.BROWN_MID, UiTheme.GOLD_DARK, 3))
	button.add_theme_stylebox_override("hover", _medallion_box(UiTheme.BROWN_LIGHT, UiTheme.GOLD, 3))
	button.add_theme_stylebox_override("pressed", _medallion_box(Color(0.42, 0.33, 0.20), UiTheme.GOLD_BRIGHT, 4))
	button.add_theme_stylebox_override("hover_pressed", _medallion_box(Color(0.42, 0.33, 0.20), UiTheme.GOLD_BRIGHT, 4))
	button.add_theme_stylebox_override("disabled", _medallion_box(Color(0.10, 0.08, 0.08), Color(0.30, 0.25, 0.17), 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var portrait: TextureRect = TextureRect.new()
	portrait.texture = AssetLibrary.texture(PORTRAIT_PATH % id)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(portrait, Vector2.ZERO, Vector2.ONE, Vector2.ONE * 13.0, Vector2.ONE * -13.0)
	portrait.modulate = Color.WHITE if is_open else Color(0.30, 0.30, 0.38, 0.9)
	button.add_child(portrait)
	button.pressed.connect(func() -> void:
		if id != campaign:
			_show_campaign(id))
	_medallions[id] = button
	return button


static func _medallion_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(int(MEDALLION * 0.5))
	box.corner_detail = 20
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 6
	return box


func _build_right() -> void:
	var panel: PanelContainer = PanelContainer.new()
	var skin: StyleBoxFlat = UiTheme.panel_style()
	skin.bg_color = Color(UiTheme.BROWN_DARK, 0.86)
	skin.set_corner_radius_all(10)
	skin.set_content_margin_all(26.0)
	skin.shadow_color = Color(0, 0, 0, 0.5)
	skin.shadow_size = 12
	panel.add_theme_stylebox_override("panel", skin)
	_anchor(panel, Vector2(1, 0.5), Vector2(1, 0.5), Vector2(-EDGE - PANEL_WIDTH, -40.0), Vector2(-EDGE, -40.0))
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 8)
	column.add_child(_info)
	_heading = _add_label(_info, "", 18, UiTheme.GOLD)
	_title = _add_label(_info, "", 34, UiTheme.GOLD_BRIGHT, true)
	_kind = _add_label(_info, "", 18, UiTheme.TEXT_DIM.lightened(0.25), true)
	_info.add_child(HSeparator.new())
	_intro = _add_label(_info, "", 20, UiTheme.TEXT, true)
	_intro.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 330)
	_intro.add_theme_constant_override("line_spacing", 5)
	_unlocks = _add_label(_info, "", 18, UiTheme.GOLD, true)
	_info.add_child(HSeparator.new())
	_status = _add_label(_info, "", 18, UiTheme.TEXT, true)
	# Two lines always: the panel keeps its size from mission to mission.
	_status.custom_minimum_size.y = 52.0

	_start = Button.new()
	UiTheme.style_button(_start)
	_start.add_theme_font_size_override("font_size", 26)
	_start.custom_minimum_size = Vector2(0, 64)
	_start.focus_mode = Control.FOCUS_NONE
	_start.pressed.connect(start_mission)
	column.add_child(_start)


func _build_bottom() -> void:
	_pearls = MissionPearls.new()
	_anchor(_pearls, Vector2(0.5, 1), Vector2(0.5, 1), Vector2(-450, -MissionPearls.BOARD_HEIGHT - 26.0), Vector2(450, -26))
	_pearls.picked.connect(select_mission)
	add_child(_pearls)

	_world_label = Label.new()
	_world_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_world_label.add_theme_font_size_override("font_size", 30)
	_world_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_world_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_world_label.add_theme_constant_override("shadow_outline_size", 8)
	_world_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(_world_label, Vector2(0.5, 1), Vector2(0.5, 1), Vector2(-300, -206), Vector2(300, -160))
	add_child(_world_label)

	var back: Button = Button.new()
	back.text = "Zurück"
	UiTheme.style_button(back)
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_size_override("font_size", 20)
	_anchor(back, Vector2(0, 1), Vector2(0, 1), Vector2(EDGE, -74), Vector2(EDGE + 150, -30))
	back.pressed.connect(func() -> void: back_requested.emit())
	add_child(back)


static func _anchor(node: Control, from: Vector2, to: Vector2, offset_from: Vector2, offset_to: Vector2) -> void:
	node.anchor_left = from.x
	node.anchor_top = from.y
	node.anchor_right = to.x
	node.anchor_bottom = to.y
	node.offset_left = offset_from.x
	node.offset_top = offset_from.y
	node.offset_right = offset_to.x
	node.offset_bottom = offset_to.y


static func _add_label(parent: Control, text: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 0)
	parent.add_child(label)
	return label
