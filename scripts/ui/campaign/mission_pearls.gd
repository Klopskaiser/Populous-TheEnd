class_name MissionPearls extends Control

## The string of pearls on the board at the bottom of the campaign screen (user spec
## 2026-12-22): one pearl per mission in the colour of its world. A click selects the
## mission. Locked ones are dull and carry a lock, won ones a small tick.

signal picked(index: int)

enum State { LOCKED, OPEN, DONE }

const PEARL_RADIUS: float = 25.0
const CURRENT_RADIUS: float = 32.0
const HIT_RADIUS: float = 42.0
const BOARD_HEIGHT: float = 118.0
## How far the string hangs down in the middle.
const SAG: float = 14.0
const SPHERE_SIZE: int = 128

var current: int = 0
var _colors: Array[Color] = []
var _states: Array[int] = []
var _titles: PackedStringArray = PackedStringArray()
var _hover: int = -1
## Eased radius per pearl: the chosen one grows, the one before it shrinks.
var _radii: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0

static var _sphere: ImageTexture = null


func _init() -> void:
	custom_minimum_size = Vector2(900, BOARD_HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(colors: Array[Color], states: Array[int], titles: PackedStringArray, start: int) -> void:
	_colors = colors
	_states = states
	_titles = titles
	current = start
	_radii.resize(colors.size())
	for i in range(colors.size()):
		_radii[i] = CURRENT_RADIUS if i == start else PEARL_RADIUS
	queue_redraw()


func select(index: int) -> void:
	current = index
	queue_redraw()


## Middle of pearl `index` on the board.
func pearl_position(index: int) -> Vector2:
	var count: int = maxi(_colors.size(), 1)
	return _string_point((index + 0.5) / count)


## The string from one end of the board (0) to the other (1).
func _string_point(t: float) -> Vector2:
	var width: float = maxf(size.x, custom_minimum_size.x)
	return Vector2(lerpf(46.0, width - 46.0, t), BOARD_HEIGHT * 0.5 - 12.0 + SAG * (1.0 - pow(2.0 * t - 1.0, 2.0)) * 0.6)


## The pearl under `at`, -1 = none.
func pearl_at(at: Vector2) -> int:
	for i in range(_colors.size()):
		if at.distance_to(pearl_position(i)) <= HIT_RADIUS:
			return i
	return -1


func _get_tooltip(at_position: Vector2) -> String:
	var i: int = pearl_at(at_position)
	return _titles[i] if i >= 0 and i < _titles.size() else ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: int = pearl_at((event as InputEventMouseMotion).position)
		if over != _hover:
			_hover = over
			mouse_default_cursor_shape = CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			var i: int = pearl_at(click.position)
			if i >= 0:
				picked.emit(i)
				accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	for i in range(_radii.size()):
		var goal: float = CURRENT_RADIUS if i == current else (PEARL_RADIUS + 3.0 if i == _hover else PEARL_RADIUS)
		_radii[i] = lerpf(_radii[i], goal, 1.0 - exp(-9.0 * delta))
	queue_redraw()


# --- Drawing -------------------------------------------------------------------------------

func _draw() -> void:
	_draw_board()
	var count: int = _colors.size()
	if count == 0:
		return
	var line: PackedVector2Array = PackedVector2Array()
	for i in range(49):
		line.append(_string_point(i / 48.0))
	var shadow: PackedVector2Array = PackedVector2Array()
	for p in line:
		shadow.append(p + Vector2(2, 5))
	draw_polyline(shadow, Color(0, 0, 0, 0.35), 4.0, true)
	draw_polyline(line, UiTheme.GOLD_DARK.darkened(0.25), 4.0, true)
	draw_polyline(line, UiTheme.GOLD, 1.5, true)
	for i in range(count):
		_draw_pearl(i)


func _draw_board() -> void:
	var board: Rect2 = Rect2(Vector2.ZERO, Vector2(size.x, BOARD_HEIGHT))
	var wood: StyleBoxFlat = StyleBoxFlat.new()
	wood.bg_color = Color(0.215, 0.140, 0.080, 0.97)
	wood.border_color = UiTheme.GOLD_DARK
	wood.set_border_width_all(3)
	wood.set_corner_radius_all(16)
	wood.shadow_color = Color(0, 0, 0, 0.55)
	wood.shadow_size = 14
	wood.anti_aliasing = true
	draw_style_box(wood, board)
	# Grain: long, slightly wavy lines, the same ones every time.
	for row in range(13):
		var y: float = 11.0 + row * (BOARD_HEIGHT - 22.0) / 12.0
		var tone: float = 0.5 + 0.5 * sin(row * 2.399)
		var grain: PackedVector2Array = PackedVector2Array()
		for k in range(41):
			var x: float = lerpf(12.0, size.x - 12.0, k / 40.0)
			grain.append(Vector2(x, y + 1.8 * sin(x * 0.011 + row * 1.7) + 0.9 * sin(x * 0.037 + row * 4.1)))
		draw_polyline(grain, Color(0.09, 0.055, 0.03, 0.22 + 0.30 * tone), 1.0 + 1.3 * tone, true)
	draw_line(Vector2(18, 5), Vector2(size.x - 18, 5), Color(1.0, 0.85, 0.6, 0.13), 2.0, true)
	for x in [24.0, size.x - 24.0]:
		draw_circle(Vector2(x, _string_point(0.0).y + 1.5), 8.5, Color(0, 0, 0, 0.45), true, -1.0, true)
		draw_circle(Vector2(x, _string_point(0.0).y), 7.0, UiTheme.GOLD_DARK, true, -1.0, true)
		draw_circle(Vector2(x - 1.5, _string_point(0.0).y - 1.5), 4.0, UiTheme.GOLD_BRIGHT, true, -1.0, true)


func _draw_pearl(i: int) -> void:
	var at: Vector2 = pearl_position(i)
	var radius: float = _radii[i]
	var state: int = _states[i]
	var color: Color = _colors[i]
	if state == State.LOCKED:
		color = color.lerp(Color(0.24, 0.22, 0.22), 0.80)
	# The hollow the pearl lies in.
	draw_circle(at + Vector2(0, 3), radius + 6.0, Color(0, 0, 0, 0.38), true, -1.0, true)
	if i == current:
		var pulse: float = 0.5 + 0.5 * sin(_time * 2.6)
		for ring in range(5):
			draw_circle(at, radius + 5.0 + ring * 3.2, Color(1.0, 0.82, 0.42, 0.10 + 0.05 * pulse), true, -1.0, true)
		draw_arc(at, radius + 5.0, 0.0, TAU, 64, UiTheme.GOLD_BRIGHT, 2.5, true)
	elif i == _hover:
		draw_arc(at, radius + 4.0, 0.0, TAU, 64, UiTheme.GOLD, 2.0, true)
	draw_texture_rect(sphere_texture(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)
	if state == State.LOCKED:
		_draw_lock(at)
	elif state == State.DONE:
		_draw_tick(at + Vector2(radius, -radius) * 0.72)
	var number: String = str(i + 1)
	var font: Font = get_theme_default_font()
	var font_size: int = 18
	var width: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ink: Color = UiTheme.GOLD_BRIGHT if i == current else (UiTheme.TEXT_DIM if state == State.LOCKED else UiTheme.TEXT)
	draw_string(font, Vector2(at.x - width * 0.5, BOARD_HEIGHT - 11.0), number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _draw_lock(at: Vector2) -> void:
	var ink: Color = Color(0.93, 0.83, 0.58, 0.92)
	draw_arc(at + Vector2(0, -2.5), 5.5, PI, TAU, 20, ink, 2.6, true)
	draw_line(at + Vector2(-5.5, -2.5), at + Vector2(-5.5, 1.0), ink, 2.6, true)
	draw_line(at + Vector2(5.5, -2.5), at + Vector2(5.5, 1.0), ink, 2.6, true)
	draw_rect(Rect2(at + Vector2(-8.5, 0), Vector2(17, 12)), ink)
	draw_circle(at + Vector2(0, 5.5), 2.2, Color(0.15, 0.11, 0.08))


func _draw_tick(at: Vector2) -> void:
	draw_circle(at, 9.5, UiTheme.BROWN_DARK, true, -1.0, true)
	draw_circle(at, 8.0, UiTheme.GOLD, true, -1.0, true)
	draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 3.5), at + Vector2(4.5, -3.5)]),
		UiTheme.BROWN_DARK, 2.4, true)


## A white, softly lit ball; draw_texture_rect tints it.
static func sphere_texture() -> ImageTexture:
	if _sphere != null:
		return _sphere
	var img: Image = Image.create(SPHERE_SIZE, SPHERE_SIZE, true, Image.FORMAT_RGBA8)
	var light: Vector3 = Vector3(-0.45, -0.62, 0.64).normalized()
	for y in range(SPHERE_SIZE):
		for x in range(SPHERE_SIZE):
			var p: Vector2 = Vector2(x + 0.5, y + 0.5) / SPHERE_SIZE * 2.0 - Vector2.ONE
			var r: float = p.length()
			if r >= 1.0:
				continue
			var n: Vector3 = Vector3(p.x, p.y, sqrt(1.0 - r * r))
			var lit: float = 0.30 + 0.72 * maxf(n.dot(light), 0.0)
			# Light that falls through the pearl brightens the side away from the lamp.
			lit += 0.22 * pow(maxf(n.dot(Vector3(0.55, 0.70, 0.30).normalized()), 0.0), 2.5)
			var shine: float = pow(maxf(n.dot((light + Vector3(0, 0, 1)).normalized()), 0.0), 42.0)
			var v: float = clampf(lit + shine * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, clampf((1.0 - r) * SPHERE_SIZE * 0.5, 0.0, 1.0)))
	img.generate_mipmaps()
	_sphere = ImageTexture.create_from_image(img)
	return _sphere
