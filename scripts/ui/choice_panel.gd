class_name ChoicePanel extends Control

## The decision window of a campaign mission (user spec 2026-12-24): the question in the middle
## of the screen, two or three answers below it, also on the keys 1 to 3. No time limit and no
## way around it: escape, space and clicks beside it do nothing. MissionHud shows it while the
## MissionDirector waits for an answer; the world stands still meanwhile.

signal chosen(index: int)

const WIDTH: float = 620.0
const MAX_ANSWERS: int = 3
## An answer counts only this long after the window came up: the click or key that skipped the
## scene before it, or an order given in the last moment, must not decide anything.
const GRACE: float = 0.5

var _question: Label = null
var _answers: VBoxContainer = null
var _age: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the tree is paused while it is up
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim: ColorRect = ColorRect.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.panel_style())
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	var margin: MarginContainer = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	box.add_child(margin)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 20)
	margin.add_child(vb)
	_question = Label.new()
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question.custom_minimum_size = Vector2(WIDTH, 0.0)
	_question.add_theme_font_size_override("font_size", 26)
	_question.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(_question)
	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 10)
	vb.add_child(_answers)


func ask(question: String, answers: Array[String]) -> void:
	_question.text = question
	for old in _answers.get_children():
		_answers.remove_child(old)
		old.queue_free()
	for i in range(answers.size()):
		var button: Button = Button.new()
		button.text = "%d.  %s" % [i + 1, answers[i]]
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(WIDTH, 48.0)
		button.add_theme_font_size_override("font_size", 20)
		UiTheme.style_button(button)
		for state in ["normal", "hover", "pressed"]:
			var style: StyleBox = button.get_theme_stylebox(state)   # made for this button alone
			style.content_margin_left = 18.0
			style.content_margin_right = 18.0
		button.pressed.connect(choose.bind(i))
		_answers.add_child(button)
	_age = 0.0
	visible = true


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible:
		_age += delta


## Answer number `index` (from 0): ignored outside the list and within GRACE.
func choose(index: int) -> void:
	if not visible or _age < GRACE or index < 0 or index >= _answers.get_child_count():
		return
	chosen.emit(index)


## The answer a key stands for (top row or number pad), -1 for every other key.
static func index_of_key(keycode: Key) -> int:
	if keycode >= KEY_1 and keycode < KEY_1 + MAX_ANSWERS:
		return keycode - KEY_1
	if keycode >= KEY_KP_1 and keycode < KEY_KP_1 + MAX_ANSWERS:
		return keycode - KEY_KP_1
	return -1
