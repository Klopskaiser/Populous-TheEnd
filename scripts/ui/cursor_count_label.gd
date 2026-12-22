class_name CursorCountLabel extends Label

## Small counter following the mouse cursor with the number of currently
## selected units (hidden when nothing is selected). Polls the selection like
## the sidebar does — there is no selection-changed signal.

## Below the order badge of the bolt cursor (GameCursor, 2026-12-12; was 18, 14).
const OFFSET: Vector2 = Vector2(26.0, 24.0)

var _selection: SelectionManager = null


func setup(p_selection: SelectionManager) -> void:
	_selection = p_selection


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", Color(1.0, 0.95, 0.6))
	add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.02))
	add_theme_constant_override("outline_size", 4)
	visible = false


func _process(_delta: float) -> void:
	if _selection == null:
		visible = false
		return
	var count: int = 0
	var waiting: Tribe = null
	for u in _selection.selected:
		# The tribe filter is the cheap belt-and-braces for the conversion case:
		# the SelectionManager already drops converted units on the signal.
		if is_instance_valid(u) and u.state != Unit.State.DEAD \
				and u.tribe_id == _selection.player_tribe_id:
			count += 1
			if u is Brave and (u as Brave).hunt_waiting:
				waiting = u.tribe
	visible = count > 0
	if visible:
		text = str(count)
		if waiting != null:
			text += "  Jagd wartet: %s" % hunt_wait_reason(waiting)
		position = get_viewport().get_mouse_position() + OFFSET


## Why the braves of an area hunt stand still (Tribe.hunt_meat_wanted).
static func hunt_wait_reason(t: Tribe) -> String:
	if t.housed_breeders() <= 0:
		return "niemand wohnt in Hütten"
	if t.meat_paused():
		return "Bevölkerung voll"
	return "genug Fleisch"
