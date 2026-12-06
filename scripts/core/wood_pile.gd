class_name WoodPile extends Node3D

## Wood pile lying on the ground (there is no wood storage building): braves
## drop chopped wood here, construction sites absorb nearby piles. Holds up to
## MAX_AMOUNT wood; empty piles are removed by the WoodPileManager.
##
## Visual: a billboarded pixel-art sprite (like the units) showing one log per
## wood unit, generated procedurally (once per amount, cached) — no asset files.
##
## Size (user spec 2026-12-06): the full pile (5 logs) is just under 1 m long so it
## fits one tile; a single log keeps its old size (0.24 m) — the pile grows more
## slowly instead (SCALE_MIN..SCALE_MAX, was 0.8..1.45 = 1.3 m). The logs are drawn
## at 32 px (was 16) with bark, shading and a cut face, the old ones were too coarse.

const MAX_AMOUNT: int = 5

const SPRITE_W: int = 32
const SPRITE_H: int = 32
## Same world size as before (32 x 0.03 = 0.96 m), twice the pixels.
const SPRITE_PIXEL_SIZE: float = 0.03
## Pile scale for 1 and for MAX_AMOUNT wood; the 3 bottom logs span 30 px =
## 0.9 m, so the full pile is 0.9 x 1.05 = 0.95 m long.
const SCALE_MIN: float = 0.8
const SCALE_MAX: float = 1.05

## One log is LOG_LEN x LOG_THICK px, lying along x.
const LOG_LEN: int = 10
const LOG_THICK: int = 6
## Top-left pixel of each log, bottom row of 3 + top row of 2 (resting in the grooves).
const LOG_PIXELS: Array[Vector2i] = [
	Vector2i(1, 26), Vector2i(11, 26), Vector2i(21, 26),
	Vector2i(6, 21), Vector2i(16, 21),
]

## Bark: light on top, dark underneath; the cut face (left end) is pale with rings.
const C_BARK_LIGHT: Color = Color(0.60, 0.42, 0.25)
const C_BARK: Color = Color(0.47, 0.31, 0.18)
const C_BARK_DARK: Color = Color(0.29, 0.19, 0.11)
const C_CUT: Color = Color(0.82, 0.65, 0.42)
const C_CUT_RING: Color = Color(0.64, 0.47, 0.29)

static var _texture_cache: Dictionary = {}

## How long a pile burns before it is consumed (fire spells / lava).
const BURN_TIME: float = 1.5

var amount: int = 0
## Depot stock piles are not right-click targets (the depot's own click body
## must win); they become clickable again once the depot is destroyed.
var clickable: bool = true
## Burn countdown (> 0 while alight); the WoodPileManager removes it at the end.
var _burn_time: float = 0.0

var _sprite: Sprite3D = null
var _click_body: StaticBody3D = null


func space_left() -> int:
	return MAX_AMOUNT - amount


# --- Burning (fire spells / lava) ---------------------------------------------

func is_burning() -> bool:
	return _burn_time > 0.0


## Sets the pile alight; it burns down and is then removed by the manager
## (the wood is lost). Re-igniting refreshes nothing.
func ignite() -> void:
	if is_burning():
		return
	_burn_time = BURN_TIME


## Advances the burn; returns true once the pile is spent. Driven by the
## WoodPileManager tick.
func burn_tick(delta: float) -> bool:
	if _burn_time <= 0.0:
		return false
	_burn_time -= delta
	if _sprite != null:
		# Flicker fiery while burning down, shrinking away.
		var flick: float = 0.6 + randf() * 0.4
		_sprite.modulate = Color(1.0, 0.5 * flick, 0.1 * flick)
		var t: float = clampf(_burn_time / BURN_TIME, 0.05, 1.0)
		_sprite.scale = Vector3.ONE * t
	return _burn_time <= 0.0


func set_amount(value: int) -> void:
	amount = clampi(value, 0, MAX_AMOUNT)
	_update_visual()


func _ready() -> void:
	_update_visual()
	if clickable:
		_create_click_body()


## Makes a (depot stock) pile right-click targetable again — used when the
## owning depot is destroyed and the wood keeps lying around as normal piles.
func make_clickable() -> void:
	clickable = true
	if _click_body == null and is_inside_tree():
		_create_click_body()


## StaticBody3D on layer 3 (value 4, like trees) so right-clicks can target
## the pile (order_pickup); no physics interaction (mask 0).
func _create_click_body() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ClickBody"
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_meta("wood_pile", self)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	shape.shape = box
	shape.position.y = 0.5
	body.add_child(shape)
	add_child(body)
	_click_body = body


func _update_visual() -> void:
	# The whole pile grows with its wood count. The sprite's feet sit at the
	# pile origin (offset == half height), so uniform scaling keeps the base on
	# the ground while the pile gets visibly bigger.
	var t: float = clampf(float(amount - 1) / float(MAX_AMOUNT - 1), 0.0, 1.0)
	scale = Vector3.ONE * lerpf(SCALE_MIN, SCALE_MAX, t)
	if not is_inside_tree():
		return
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.name = "Sprite"
		_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sprite.shaded = false
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.pixel_size = SPRITE_PIXEL_SIZE
		_sprite.position.y = float(SPRITE_H) * SPRITE_PIXEL_SIZE * 0.5
		add_child(_sprite)
	_sprite.texture = _make_texture(amount)


## Pixel-art stack: one log per wood unit (cached per amount, shared by all piles
## and the tornado debris; tinting happens on the sprite, never on the texture).
static func _make_texture(p_amount: int) -> ImageTexture:
	var n: int = clampi(p_amount, 0, LOG_PIXELS.size())
	if _texture_cache.has(n):
		return _texture_cache[n]
	var img: Image = Image.create(SPRITE_W, SPRITE_H, false, Image.FORMAT_RGBA8)
	var shift: Vector2i = Vector2i(_centre_shift(n), 0)
	for i in range(n):
		_draw_log(img, LOG_PIXELS[i] + shift, i)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_texture_cache[n] = tex
	return tex


## Horizontal shift that centres the drawn logs in the sprite (user spec
## 2026-12-06: small piles sat at the left edge of their tile). From 3 logs on
## the bottom row spans the sprite and the shift is 0.
static func _centre_shift(n: int) -> int:
	if n <= 0:
		return 0
	var lo: int = SPRITE_W
	var hi: int = 0
	for i in range(n):
		lo = mini(lo, LOG_PIXELS[i].x)
		hi = maxi(hi, LOG_PIXELS[i].x + LOG_LEN)
	return (SPRITE_W - (hi - lo)) / 2 - lo


## One log seen from the side: rounded ends, bark shaded from top to bottom with
## a few hashed grain streaks, the left end shows the pale cut face with a ring.
## Deterministic (no randf, see CLAUDE.md: optics must not touch the RNG stream).
static func _draw_log(img: Image, at: Vector2i, index: int) -> void:
	for y in range(LOG_THICK):
		# rounded silhouette: the corner pixels stay transparent
		var inset: int = 1 if y == 0 or y == LOG_THICK - 1 else 0
		for x in range(inset, LOG_LEN - inset):
			var c: Color
			if x <= 1 + inset and y > 0 and y < LOG_THICK - 1:
				# cut face: pale wood, ring around a darker heart
				var heart: bool = x == 1 and (y == 2 or y == 3)
				c = C_CUT_RING if heart or x == 0 else C_CUT
			else:
				var f: float = float(y) / float(LOG_THICK - 1)
				c = C_BARK_LIGHT.lerp(C_BARK, clampf(f * 2.0, 0.0, 1.0)) if f < 0.5 					else C_BARK.lerp(C_BARK_DARK, (f - 0.5) * 2.0)
				var h: int = _hash(x + at.x, y + at.y, index)
				if h % 7 == 0:
					c = c.darkened(0.22)     # bark furrow
				elif h % 11 == 0:
					c = c.lightened(0.10)
			img.set_pixel(at.x + x, at.y + y, c)


static func _hash(x: int, y: int, z: int) -> int:
	var h: int = x * 374761393 + y * 668265263 + z * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))
