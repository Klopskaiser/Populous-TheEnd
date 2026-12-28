class_name GameCursor extends Node

## Animated mouse cursor (user spec 2026-12-12): a lightning bolt with a bright tip
## instead of the system arrow, drawn here in code (no external assets).
##
## - In menus (main menu, and in the match while the tree is paused: pause menu,
##   handbook, end screen) the bolt has a pulsing light around it (`glow`).
## - In the match the same bolt without the light.
## - With UNITS selected (no buildings) a small badge beside the bolt shows what a
##   right-click there would order (SelectionManager.cursor_badge): walking over the
##   map, a sword over attackable enemies and, for braves, a hammer over a
##   construction site or a damaged building, an axe over a tree or a wood pile and
##   a shield over an intact training building or a workshop, hut or forester with
##   room left (building_badge mirrors SelectionManager._apply_building_command).
##
## It is the hardware cursor (Input.set_custom_mouse_cursor), so it never lags behind
## the mouse; every animation frame is one cached image, swapped FRAME_TIME apart and
## only when it changes. Nothing is drawn headless.

enum Badge { NONE, WALK, SWORD, HAMMER, AXE, SHIELD }

const SIZE: int = 48
## The bolt's tip: the click point.
const HOTSPOT: Vector2 = Vector2(7.0, 7.0)
## The light fades to nothing this far from the bolt (px). The images with light have
## GLOW_MARGIN more pixels on every side for it: the tip sits only 7 px from the edge
## of the plain image, which cut the light off as a rectangle (bug 2026-12-23).
const GLOW_REACH: float = 14.0
const GLOW_MARGIN: int = 8
const FRAMES: int = 8
const FRAME_TIME: float = 0.09
## How often the badge asks what a right-click would do (s): the pick walks every
## unit, so not every frame.
const BADGE_INTERVAL: float = 0.1
## Badge disc beside the bolt (image pixels).
const BADGE_CENTER: Vector2 = Vector2(37.5, 13.5)
const BADGE_RADIUS: float = 9.5

const C_OUTLINE: Color = Color(0.16, 0.09, 0.02, 1.0)
const C_BODY: Color = Color(1.0, 0.74, 0.16)
const C_BODY_DARK: Color = Color(0.93, 0.52, 0.08)
const C_TIP: Color = Color(1.0, 1.0, 0.94)
const C_GLOW: Color = Color(1.0, 0.80, 0.35)
const C_BADGE_BG: Color = Color(0.13, 0.09, 0.05, 0.92)
const C_BADGE_RIM: Color = Color(0.93, 0.76, 0.36)
const C_STEEL: Color = Color(0.86, 0.89, 0.93)
const C_WOOD: Color = Color(0.62, 0.40, 0.20)
const C_ICON: Color = Color(0.97, 0.94, 0.86)
const C_SHIELD: Color = Color(0.35, 0.55, 1.0)

## The main menu: the light is always on.
var menu_mode: bool = false
## Returns the badge (Badge) for the mouse position; empty = never a badge.
var badge_source: Callable = Callable()

var badge: int = Badge.NONE
var _time: float = 0.0
var _badge_timer: float = 0.0
var _shown_key: int = -1

static var _cache: Dictionary = {}   # key -> ImageTexture
static var _bolt_poly: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the pause menu glows too
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	# The plain frames of this scene right away (each image costs a few ms), the
	# badge variants when they are first needed.
	for f in range(FRAMES):
		texture_for(f, glow_on(), Badge.NONE)


func _process(delta: float) -> void:
	_time += delta
	_badge_timer -= delta
	if _badge_timer <= 0.0:
		_badge_timer = BADGE_INTERVAL
		badge = int(badge_source.call()) if badge_source.is_valid() and not glow_on() else Badge.NONE
	var frame: int = int(_time / FRAME_TIME) % FRAMES
	var key: int = cursor_key(frame, glow_on(), badge)
	if key == _shown_key:
		return
	_shown_key = key
	Input.set_custom_mouse_cursor(texture_for(frame, glow_on(), badge), Input.CURSOR_ARROW, hotspot_for(glow_on()))


## Light on: the main menu, or a menu over the match (the match is paused then).
func glow_on() -> bool:
	return menu_mode or (is_inside_tree() and get_tree().paused)


func _exit_tree() -> void:
	_shown_key = -1
	# The DisplayServer keeps a reference to the custom cursor texture and outlives the
	# RenderingServer at shutdown: without this the last frame's ImageTexture is freed
	# too late ("RID allocations ... leaked at exit", ~ImageTexture with no RenderingServer).
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


# --- Which badge (pure, tested) -----------------------------------------------------------

## The badge for a right-click on an OWN building with these units selected, following
## SelectionManager._apply_building_command. `braves`: the selected braves; `garrison`:
## whether anybody selected may garrison a watchtower. WALK where no work order follows.
static func building_badge(building: Building, braves: Array[Unit], garrison: bool) -> int:
	if building == null or not is_instance_valid(building) or building.health <= 0:
		return Badge.WALK
	var has_braves: bool = not braves.is_empty()
	if building.demolishing or building.upgrading or building.under_construction:
		return Badge.HAMMER if has_braves else Badge.WALK
	if building.is_usable():
		if building is Watchtower:
			if garrison and (building as Watchtower).has_crew_room():
				return Badge.SHIELD
			# The verstärkter Wachturm stays manned in stages 1 and 2: braves repair it.
			return Badge.HAMMER if has_braves and building.destruction_stage() > 0 else Badge.WALK
		if not has_braves:
			return Badge.WALK
		if building is Hut:
			return Badge.SHIELD if (building as Hut).has_crew_room() else Badge.WALK
		if building is Forester:
			return Badge.SHIELD if (building as Forester).has_free_slot() else Badge.WALK
		if building is Workshop:
			for b in braves:
				if (building as Workshop).has_free_slot_for(b as Brave):
					return Badge.SHIELD
			return Badge.WALK
		if building is TrainingBuilding:
			return Badge.SHIELD
		return Badge.WALK
	if building.health < building.max_health:
		return Badge.HAMMER if has_braves else Badge.WALK   # repair
	return Badge.WALK


# --- Images --------------------------------------------------------------------------------

static func cursor_key(frame: int, glow: bool, p_badge: int) -> int:
	return (frame % FRAMES) | (int(glow) << 4) | (p_badge << 5)


## Extra pixels on every side of the image (room for the light).
static func margin_for(glow: bool) -> int:
	return GLOW_MARGIN if glow else 0


## The click point (the bolt's tip) in the image.
static func hotspot_for(glow: bool) -> Vector2:
	return HOTSPOT + Vector2.ONE * float(margin_for(glow))


static func texture_for(frame: int, glow: bool, p_badge: int) -> ImageTexture:
	var key: int = cursor_key(frame, glow, p_badge)
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(cursor_image(frame, glow, p_badge))
	return _cache[key]


## One animation frame: the bolt (light around it when `glow`), the badge beside it.
## SIZE pixels square, plus margin_for(glow) on every side.
static func cursor_image(frame: int, glow: bool, p_badge: int) -> Image:
	var margin: int = margin_for(glow)
	var size: int = SIZE + 2 * margin
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var poly: PackedVector2Array = bolt_polygon()
	var phase: float = float(frame % FRAMES) / float(FRAMES)
	var length: float = _bolt_length(poly)
	# The flicker of the tip and the bright pulse running down the bolt to the tip.
	var tip_gain: float = 0.82 + 0.18 * (0.5 + 0.5 * cos(phase * TAU * 2.0))
	var pulse_at: float = (1.0 - phase) * (length + 8.0) - 4.0
	var glow_gain: float = 0.70 + 0.30 * (0.5 + 0.5 * sin(phase * TAU))
	# Nothing is drawn further out than this: skip those pixels.
	var bounds: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for v in poly:
		bounds = bounds.expand(v)
	bounds = bounds.grow(GLOW_REACH if glow else 2.0)
	for y in range(size):
		for x in range(size):
			var p: Vector2 = Vector2(float(x - margin) + 0.5, float(y - margin) + 0.5)
			if not bounds.has_point(p):
				continue
			var sd: float = _polygon_sd(p, poly)
			var out: Color = Color(0, 0, 0, 0)
			if glow:
				var halo: float = exp(-maxf(sd, 0.0) / 3.2) * 0.75 * glow_gain
				var tip_d: float = p.distance_to(HOTSPOT)
				var star: float = exp(-tip_d / 4.0) * 0.9 * glow_gain
				var light: Color = C_GLOW.lerp(C_TIP, clampf(star, 0.0, 1.0))
				var fade: float = 1.0 - smoothstep(GLOW_REACH * 0.4, GLOW_REACH, sd)
				out = _over(out, Color(light, clampf(halo + star, 0.0, 0.95) * fade))
			# Dark rim, then the body.
			out = _over(out, Color(C_OUTLINE, _cover(sd - 1.3)))
			var body: float = _cover(sd)
			if body > 0.0:
				var d_tip: float = p.distance_to(HOTSPOT)
				var shade: Color = C_BODY.lerp(C_BODY_DARK, clampf(_side(p, poly) * 0.5 + 0.5, 0.0, 1.0) * 0.6)
				var tip_t: float = clampf(1.0 - d_tip / 11.0, 0.0, 1.0) * tip_gain
				var col: Color = shade.lerp(C_TIP, tip_t)
				var band: float = exp(-pow(d_tip - pulse_at, 2.0) / 18.0) * 0.55
				col = col.lerp(C_TIP, band)
				out = _over(out, Color(col, body))
			img.set_pixel(x, y, out)
	if p_badge != Badge.NONE:
		_draw_badge(img, p_badge, margin)
	return img


## The bolt: a classic zigzag (a 24-px icon with its point at the bottom), turned so
## the point is the hotspot at the top left and the body runs down to the right.
static func bolt_polygon() -> PackedVector2Array:
	if not _bolt_poly.is_empty():
		return _bolt_poly
	var src: PackedVector2Array = PackedVector2Array([Vector2(7, 2), Vector2(7, 13),
		Vector2(10, 13), Vector2(10, 22), Vector2(17, 10), Vector2(13, 10), Vector2(17, 2)])
	var tip: Vector2 = Vector2(10, 22)
	var centroid: Vector2 = Vector2.ZERO
	for v in src:
		centroid += v
	centroid /= float(src.size())
	var want: float = Vector2(0.62, 1.0).angle()
	var turn: float = want - (centroid - tip).angle()
	var scale: float = 1.30
	var out: PackedVector2Array = PackedVector2Array()
	for v in src:
		out.append(HOTSPOT + (v - tip).rotated(turn) * scale)
	_bolt_poly = out
	return out


static func _bolt_length(poly: PackedVector2Array) -> float:
	var far: float = 0.0
	for v in poly:
		far = maxf(far, v.distance_to(HOTSPOT))
	return far


## -1..1 across the bolt (for a little shading: the lit side and the shadow side).
static func _side(p: Vector2, poly: PackedVector2Array) -> float:
	var axis: Vector2 = (poly[2] + poly[5]) * 0.5 - HOTSPOT
	var n: Vector2 = axis.normalized().orthogonal()
	return clampf((p - HOTSPOT).dot(n) / 6.0, -1.0, 1.0)


# --- Badge icons ------------------------------------------------------------------------

static func _draw_badge(img: Image, p_badge: int, margin: int) -> void:
	var c: Vector2 = BADGE_CENTER + Vector2.ONE * float(margin)
	var lo: Vector2i = Vector2i(int(c.x - BADGE_RADIUS - 2.0), int(c.y - BADGE_RADIUS - 2.0))
	var hi: Vector2i = Vector2i(int(c.x + BADGE_RADIUS + 2.0), int(c.y + BADGE_RADIUS + 2.0))
	for y in range(maxi(lo.y, 0), mini(hi.y + 1, img.get_height())):
		for x in range(maxi(lo.x, 0), mini(hi.x + 1, img.get_width())):
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var disc: float = p.distance_to(c) - BADGE_RADIUS
			var col: Color = img.get_pixel(x, y)
			col = _over(col, Color(C_BADGE_RIM, _cover(disc)))
			col = _over(col, Color(C_BADGE_BG, _cover(disc + 1.4)))
			var q: Vector2 = p - c   # icon space: centre 0, about -7..7
			for layer in _icon_layers(p_badge, q):
				col = _over(col, layer)
			img.set_pixel(x, y, col)


## Coloured coverage layers of the icon at `q` (icon space), bottom to top.
static func _icon_layers(p_badge: int, q: Vector2) -> Array[Color]:
	var out: Array[Color] = []
	match p_badge:
		Badge.WALK:
			# A little figure in mid-stride: head, body, arms, legs.
			var sd: float = q.distance_to(Vector2(0.8, -5.2)) - 1.7
			sd = minf(sd, _seg_sd(q, Vector2(0.4, -3.0), Vector2(-0.6, 1.6), 1.15))
			sd = minf(sd, _seg_sd(q, Vector2(0.2, -2.2), Vector2(3.2, 0.2), 0.8))
			sd = minf(sd, _seg_sd(q, Vector2(0.0, -2.0), Vector2(-3.0, -0.4), 0.8))
			sd = minf(sd, _seg_sd(q, Vector2(-0.6, 1.4), Vector2(2.6, 6.4), 0.95))
			sd = minf(sd, _seg_sd(q, Vector2(-0.6, 1.4), Vector2(-3.4, 4.0), 0.95))
			sd = minf(sd, _seg_sd(q, Vector2(-3.4, 4.0), Vector2(-4.6, 6.6), 0.95))
			out.append(Color(C_ICON, _cover(sd)))
		Badge.SWORD:
			# Blade up to the top right, guard, grip, pommel.
			out.append(Color(C_STEEL, _cover(_seg_sd(q, Vector2(-1.6, 1.6), Vector2(5.4, -5.4), 1.2))))
			out.append(Color(C_BADGE_RIM, _cover(_seg_sd(q, Vector2(-4.2, -0.6), Vector2(0.6, 4.2), 0.95))))
			out.append(Color(C_WOOD, _cover(_seg_sd(q, Vector2(-1.8, 1.8), Vector2(-4.6, 4.6), 0.95))))
			out.append(Color(C_BADGE_RIM, _cover(q.distance_to(Vector2(-5.4, 5.4)) - 1.3)))
		Badge.HAMMER:
			# Handle down to the bottom left, the head across its top end.
			out.append(Color(C_WOOD, _cover(_seg_sd(q, Vector2(-5.2, 5.2), Vector2(2.2, -2.2), 1.05))))
			var head: PackedVector2Array = _rect_poly(Vector2(2.4, -2.4), Vector2(1, 1).normalized(), 4.6, 3.6)
			out.append(Color(C_STEEL, _cover(_polygon_sd(q, head))))
		Badge.AXE:
			# Drawn upright (handle down the middle, a broad blade to the left at the
			# top), then tilted.
			var r: Vector2 = q.rotated(-0.55)
			out.append(Color(C_WOOD, _cover(_seg_sd(r, Vector2(1.2, 6.8), Vector2(1.2, -6.2), 1.0))))
			var blade: PackedVector2Array = PackedVector2Array([Vector2(1.6, -5.4), Vector2(-2.0, -5.0),
				Vector2(-5.4, -7.0), Vector2(-6.4, -2.6), Vector2(-5.6, 1.6), Vector2(-2.0, -0.4),
				Vector2(1.6, -0.2)])
			out.append(Color(C_STEEL, _cover(_polygon_sd(r, blade))))
		Badge.SHIELD:
			var shield: PackedVector2Array = PackedVector2Array([Vector2(-5.6, -5.6), Vector2(5.6, -5.6),
				Vector2(5.4, 0.0), Vector2(3.2, 4.2), Vector2(0.0, 6.6), Vector2(-3.2, 4.2), Vector2(-5.4, 0.0)])
			var sd: float = _polygon_sd(q, shield)
			out.append(Color(C_ICON, _cover(sd)))
			out.append(Color(C_SHIELD, _cover(sd + 1.2)))
			out.append(Color(C_ICON, _cover(minf(_seg_sd(q, Vector2(0.0, -4.0), Vector2(0.0, 4.4), 0.7),
				_seg_sd(q, Vector2(-3.8, -1.4), Vector2(3.8, -1.4), 0.7)))))
	return out


static func _rect_poly(centre: Vector2, along: Vector2, half_len: float, width: float) -> PackedVector2Array:
	var n: Vector2 = along.orthogonal() * (width * 0.5)
	var a: Vector2 = along * half_len
	return PackedVector2Array([centre - a - n, centre + a - n, centre + a + n, centre - a + n])


# --- Raster helpers -----------------------------------------------------------------------

## Coverage of a pixel by a shape with signed distance `sd` (inside < 0): one pixel of
## smooth edge.
static func _cover(sd: float) -> float:
	return clampf(0.5 - sd, 0.0, 1.0)


static func _seg_sd(p: Vector2, a: Vector2, b: Vector2, radius: float) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) - radius


static func _polygon_sd(p: Vector2, poly: PackedVector2Array) -> float:
	var d: float = INF
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return -d if Geometry2D.is_point_in_polygon(p, poly) else d


## `top` over `base` (straight alpha).
static func _over(base: Color, top: Color) -> Color:
	var a: float = top.a + base.a * (1.0 - top.a)
	if a <= 0.0001:
		return Color(0, 0, 0, 0)
	var rgb: Color = (top * top.a + base * base.a * (1.0 - top.a)) / a
	return Color(rgb.r, rgb.g, rgb.b, a)
