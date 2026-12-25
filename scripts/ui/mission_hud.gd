class_name MissionHud extends Control

## Screen side of a campaign mission (user spec 2026-12-20): the goal list (top right),
## the text box of the spoken lines (bottom centre), and for cutscenes the two black
## bars, the title card, a white flash and the skip hint. Listens to MissionDirector.
##
## While a cutscene runs it takes keys and mouse buttons away from the game: space,
## enter or escape skip the cutscene, everything else is swallowed. The goal list and
## `side_panel` (the side bar) fade out with the bars coming in (user request 2026-12-22).
## A decision (MissionDirector.ask) opens the ChoicePanel: then only its buttons and the keys
## 1 to 3 do anything.

const GOALS_WIDTH: float = 300.0
const GOALS_TOP: float = 64.0
const GOALS_RIGHT: float = 10.0
const LINE_WIDTH: float = 760.0
const LINE_BOTTOM: float = 96.0
const BAR_HEIGHT: float = 72.0
const BAR_TIME: float = 0.35
const TITLE_FADE: float = 0.6
const C_DONE: Color = Color(0.55, 0.85, 0.45)
const C_FAILED: Color = Color(0.85, 0.3, 0.25)

## Fades out for the length of a cutscene, set by Main (the side bar).
var side_panel: Control = null

var _director: MissionDirector = null
var _goal_box: VBoxContainer = null
var _goal_title: Label = null
var _bar_box: VBoxContainer = null
var _bar_label: Label = null
var _bar: ProgressBar = null
var _line_panel: PanelContainer = null
var _speaker: Label = null
var _text: Label = null
var _bar_top: ColorRect = null
var _bar_bottom: ColorRect = null
var _skip_hint: Label = null
var _title_box: VBoxContainer = null
var _title_heading: Label = null
var _title_main: Label = null
var _title_sub: Label = null
var _flash: ColorRect = null
var _choice: ChoicePanel = null
var _bars_shown: float = 0.0
var _bars_target: float = 0.0
var _title_left: float = 0.0
var _title_length: float = 0.0
var _flash_left: float = 0.0
var _flash_length: float = 0.0


# --- Texts (pure) ------------------------------------------------------------------------

## One line of the goal list: mark, text, progress; side goals are named as such.
static func goal_text(o: MissionObjective) -> String:
	var out: String = "%s %s" % [o.mark(), o.label()]
	if o.optional:
		out += "  (Nebenziel)"
	return out


static func goal_color(o: MissionObjective) -> Color:
	match o.state:
		MissionObjective.State.DONE:
			return C_DONE
		MissionObjective.State.FAILED:
			return C_FAILED
	return UiTheme.TEXT_DIM if o.optional else UiTheme.TEXT


# --- Node -------------------------------------------------------------------------------

func setup(director: MissionDirector) -> void:
	_director = director
	director.objectives_changed.connect(_refresh_goals)
	director.line_shown.connect(_on_line_shown)
	director.line_cleared.connect(_on_line_cleared)
	director.cutscene_started.connect(_on_cutscene_started)
	director.cutscene_ended.connect(_on_cutscene_ended)
	director.title_card.connect(_on_title_card)
	director.flash.connect(_on_flash)
	director.spell_hint.connect(_on_spell_hint)
	director.bar_changed.connect(_on_bar_changed)
	director.choice_asked.connect(_on_choice_asked)
	director.choice_made.connect(_on_choice_made)
	if _goal_title != null:
		_goal_title.text = MissionCatalog.title(director.mission.mission_id())
	_refresh_goals()


func _ready() -> void:
	# Cutscenes may freeze the world (tree paused); the display goes on.
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Anchors AND offsets: inside the tree set_anchors_preset() alone keeps the old
	# rect (0 x 0 at the top left), and everything in here hangs on this rect.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bar_top = _make_bar(Control.PRESET_TOP_WIDE)
	_bar_bottom = _make_bar(Control.PRESET_BOTTOM_WIDE)
	_skip_hint = Label.new()
	_skip_hint.text = "Leertaste: überspringen"
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_hint.add_theme_font_size_override("font_size", 14)
	_skip_hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip_hint.offset_right = -16.0
	_skip_hint.offset_bottom = -12.0
	_skip_hint.visible = false
	add_child(_skip_hint)

	# Goal list, top right.
	var goals: PanelContainer = PanelContainer.new()
	goals.name = "Goals"
	goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goals.add_theme_stylebox_override("panel", UiTheme.panel_style())
	goals.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goals.offset_left = -GOALS_WIDTH - GOALS_RIGHT
	goals.offset_right = -GOALS_RIGHT
	goals.offset_top = GOALS_TOP
	goals.offset_bottom = GOALS_TOP
	goals.grow_vertical = Control.GROW_DIRECTION_END
	add_child(goals)
	_goal_box = VBoxContainer.new()
	_goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_box.add_theme_constant_override("separation", 4)
	goals.add_child(_goal_box)
	_goal_title = Label.new()
	_goal_title.add_theme_font_size_override("font_size", 18)
	_goal_title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_goal_box.add_child(_goal_title)
	_build_bar()

	# Text box of the spoken lines, bottom centre.
	_line_panel = PanelContainer.new()
	_line_panel.name = "Line"
	_line_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	_line_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_line_panel.offset_left = -LINE_WIDTH * 0.5
	_line_panel.offset_right = LINE_WIDTH * 0.5
	_line_panel.offset_bottom = -LINE_BOTTOM
	_line_panel.offset_top = -LINE_BOTTOM
	_line_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_line_panel.visible = false
	add_child(_line_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_panel.add_child(vb)
	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 16)
	_speaker.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(_speaker)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(LINE_WIDTH - 32.0, 0.0)
	_text.add_theme_font_size_override("font_size", 20)
	_text.add_theme_color_override("font_color", UiTheme.TEXT)
	vb.add_child(_text)

	# Title card, centre.
	_title_box = VBoxContainer.new()
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.set_anchors_preset(Control.PRESET_CENTER)
	_title_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_title_box.visible = false
	add_child(_title_box)
	_title_heading = _make_title_label(22, UiTheme.GOLD)
	_title_main = _make_title_label(56, UiTheme.GOLD_BRIGHT)
	_title_sub = _make_title_label(22, UiTheme.TEXT)

	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.visible = false
	add_child(_flash)

	_choice = ChoicePanel.new()
	_choice.name = "Choice"
	add_child(_choice)
	_choice.chosen.connect(func(index: int) -> void: _director.choose(index))

	if _director != null:
		_goal_title.text = MissionCatalog.title(_director.mission.mission_id())
	_refresh_goals()


## The bar under the goals; hidden until the mission sets it.
func _build_bar() -> void:
	_bar_box = VBoxContainer.new()
	_bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_box.add_theme_constant_override("separation", 2)
	_bar_label = Label.new()
	_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bar_label.custom_minimum_size = Vector2(GOALS_WIDTH - 24.0, 0.0)
	_bar_label.add_theme_font_size_override("font_size", 14)
	_bar_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_bar_box.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0.0, 12.0)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = C_FAILED
	_bar.add_theme_stylebox_override("fill", fill)
	_bar_box.add_child(_bar)
	_bar_box.visible = false
	_goal_box.add_child(_bar_box)


func _on_bar_changed(text: String, share: float) -> void:
	_bar_box.visible = share >= 0.0
	_bar_label.text = text
	_bar.value = maxf(share, 0.0)


func _make_bar(preset: Control.LayoutPreset) -> ColorRect:
	var bar: ColorRect = ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.color = Color.BLACK
	bar.set_anchors_preset(preset)
	bar.offset_top = 0.0
	bar.offset_bottom = 0.0
	bar.visible = false
	add_child(bar)
	return bar


func _make_title_label(font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	_title_box.add_child(label)
	return label


func _process(delta: float) -> void:
	# Black bars slide in and out.
	if not is_equal_approx(_bars_shown, _bars_target):
		_bars_shown = move_toward(_bars_shown, _bars_target, delta / BAR_TIME)
		var h: float = BAR_HEIGHT * _bars_shown
		_bar_top.offset_bottom = h
		_bar_bottom.offset_top = -h
		_bar_top.visible = _bars_shown > 0.0
		_bar_bottom.visible = _bars_shown > 0.0
		_fade_panels()
	if _title_left > 0.0:
		_title_left -= delta
		var since: float = _title_length - _title_left
		_title_box.modulate.a = clampf(minf(since, _title_left) / TITLE_FADE, 0.0, 1.0)
		if _title_left <= 0.0:
			_title_box.visible = false
	if _flash_left > 0.0:
		_flash_left -= delta
		_flash.color.a = clampf(_flash_left / maxf(_flash_length, 0.01), 0.0, 1.0)
		if _flash_left <= 0.0:
			_flash.visible = false


## Goal list and side bar give way to the bars and come back with them.
func _fade_panels() -> void:
	var goals: Control = _goal_box.get_parent() as Control
	goals.modulate.a = 1.0 - _bars_shown
	goals.visible = _bars_shown < 1.0 and _director != null and not _director.objectives.is_empty()
	if side_panel != null:
		side_panel.modulate.a = 1.0 - _bars_shown
		side_panel.visible = _bars_shown < 1.0


func _input(event: InputEvent) -> void:
	if _director == null or not _director.in_cutscene():
		return
	if _director.in_choice():
		if event is InputEventKey:   # clicks go on to the buttons
			get_viewport().set_input_as_handled()
			if event.is_pressed() and not event.is_echo():
				_choice.choose(ChoicePanel.index_of_key((event as InputEventKey).keycode))
		return
	if event is InputEventKey or event is InputEventMouseButton:
		var skip: bool = event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event.is_action("ui_accept") or event.is_action("ui_cancel")
				or (event as InputEventKey).keycode == KEY_SPACE)
		get_viewport().set_input_as_handled()
		if skip:
			_director.skip_cutscene()


func _refresh_goals() -> void:
	if _goal_box == null or _director == null:
		return
	for i in range(_goal_box.get_child_count() - 1, 0, -1):
		var old: Node = _goal_box.get_child(i)
		if old == _bar_box:
			continue
		_goal_box.remove_child(old)
		old.queue_free()
	# Main goals first, side goals below.
	for optional in [false, true]:
		for o in _director.objectives:
			if o.optional != optional:
				continue
			var label: Label = Label.new()
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size = Vector2(GOALS_WIDTH - 24.0, 0.0)
			label.text = goal_text(o)
			label.add_theme_color_override("font_color", goal_color(o))
			_goal_box.add_child(label)
	_goal_box.move_child(_bar_box, -1)
	_fade_panels()


func _on_line_shown(speaker: String, text: String, _seconds: float) -> void:
	_speaker.text = speaker
	_speaker.visible = speaker != ""
	_text.text = text
	_line_panel.visible = true


func _on_line_cleared() -> void:
	_line_panel.visible = false


func _on_cutscene_started() -> void:
	_bars_target = 1.0
	_skip_hint.visible = true


func _on_cutscene_ended() -> void:
	_bars_target = 0.0
	_skip_hint.visible = false


func _on_choice_asked(question: String, answers: Array[String]) -> void:
	_skip_hint.visible = false
	_choice.ask(question, answers)


func _on_choice_made(_id: StringName, _answer: StringName) -> void:
	_choice.close()
	_skip_hint.visible = true


func _on_title_card(heading: String, title: String, sub: String, seconds: float) -> void:
	_title_heading.text = heading
	_title_main.text = title
	_title_sub.text = sub
	_title_length = seconds
	_title_left = seconds
	_title_box.modulate.a = 0.0
	_title_box.visible = true


func _on_flash(seconds: float) -> void:
	_flash_length = seconds
	_flash_left = seconds
	_flash.color.a = 1.0
	_flash.visible = true


## A spell the mission points to pulses in the side bar.
func _on_spell_hint(spell_id: StringName, on: bool) -> void:
	if side_panel != null and side_panel.has_method("set_spell_hint"):
		side_panel.call("set_spell_hint", spell_id, on)
