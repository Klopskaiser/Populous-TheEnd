class_name TotemHud extends PanelContainer

## The totem's clock on the volcano world, top centre (like SurvivalHud): how long
## the player's totem stays quiet, and during the unrest how long it has lasted and
## how near the next volcano will be. Reads TotemWorld a few times per second; the
## texts are pure static functions so they are testable without a scene.

const UPDATE_INTERVAL: float = 0.25
const TOP_MARGIN: float = 8.0
const MIN_WIDTH: float = 300.0
const TITLE_FONT_SIZE: int = 20
const COLOR_WARNING: Color = Color(1.0, 0.62, 0.25)
const COLOR_UNREST: Color = Color(1.0, 0.30, 0.22)

var _world: TotemWorld = null
var _tribe_id: int = 0
var _title: Label = null
var _status: Label = null
var _timer: float = 0.0


# --- Texts (pure) ----------------------------------------------------------------

static func title_text(calm_left: float, unrest: bool) -> String:
	if unrest:
		return "Das Totem zürnt"
	return "Totem: Opfer in %s" % SurvivalHud.format_time(calm_left)


static func status_text(calm_left: float, unrest: bool, unrest_time: float) -> String:
	if unrest:
		return "Opfere einen Gefolgsmann! Vulkane seit %s, nächster in etwa %d m" % [
			SurvivalHud.format_time(unrest_time),
			int(round(TotemWorld.eruption_distance(unrest_time)))]
	if calm_left <= Balance.TOTEM_WARNING_TIME:
		return "Schicke einen Gefolgsmann ins Totem, sonst brechen Vulkane aus"
	return "Die Welt ist ruhig"


# --- Node --------------------------------------------------------------------------

func setup(world: TotemWorld, tribe_id: int) -> void:
	_world = world
	_tribe_id = tribe_id
	_refresh()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiTheme.panel_style())
	custom_minimum_size = Vector2(MIN_WIDTH, 0)
	# See SurvivalHud._ready: all four offsets are set after the preset.
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = 0.0
	offset_right = 0.0
	offset_top = TOP_MARGIN
	offset_bottom = TOP_MARGIN
	grow_horizontal = Control.GROW_DIRECTION_BOTH

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	vb.add_child(_title)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", UiTheme.TEXT)
	vb.add_child(_status)
	_refresh()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = UPDATE_INTERVAL
	_refresh()


func _refresh() -> void:
	if _world == null or _title == null:
		return
	var left: float = _world.calm_left(_tribe_id)
	var unrest: bool = _world.is_unrest(_tribe_id)
	_title.text = title_text(left, unrest)
	_status.text = status_text(left, unrest, _world.unrest_time(_tribe_id))
	var color: Color = UiTheme.GOLD_BRIGHT
	if unrest:
		color = COLOR_UNREST
	elif left <= Balance.TOTEM_WARNING_TIME:
		color = COLOR_WARNING
	_title.add_theme_color_override("font_color", color)
