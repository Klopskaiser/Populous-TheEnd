class_name UiTheme

## Procedural gold/brown look for the Populous-style sidebar: StyleBoxFlat
## builders (panel, buttons normal/hover/pressed/disabled) and generated
## pixel-art icons (ImageTexture, cached per key). No external asset files —
## real art can later replace the same icon keys. Only call the icon builders
## from _ready() contexts (headless rule: Image/ImageTexture work with the
## dummy RenderingServer, but core-logic tests must not depend on pixels).

# --- Palette ----------------------------------------------------------------

const GOLD: Color = Color(0.85, 0.68, 0.30)
## Zauber-Ladebalken (Phase 10k): BLAU ist der echte Fortschritt, GOLD der
## Ratenbalken dahinter — wie im Original-Populous.
const CHARGE_BLUE: Color = Color(0.32, 0.52, 0.92)
const GOLD_BRIGHT: Color = Color(0.98, 0.85, 0.45)
const GOLD_DARK: Color = Color(0.52, 0.40, 0.16)
const BROWN_DARK: Color = Color(0.16, 0.11, 0.06)
const BROWN_MID: Color = Color(0.30, 0.21, 0.11)
const BROWN_LIGHT: Color = Color(0.44, 0.31, 0.16)
const TEXT: Color = Color(0.95, 0.88, 0.68)
const TEXT_DIM: Color = Color(0.55, 0.48, 0.34)

const ICON_SIZE: int = 24


# --- StyleBoxes -------------------------------------------------------------

static func panel_style() -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = BROWN_DARK
	s.set_border_width_all(3)
	s.border_color = GOLD_DARK
	s.set_corner_radius_all(4)
	s.content_margin_left = 6.0
	s.content_margin_right = 6.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


static func inset_style() -> StyleBoxFlat:
	## Recessed dark slot (mana bar background, pip background, counters).
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.06, 0.03)
	s.set_border_width_all(1)
	s.border_color = GOLD_DARK
	s.set_corner_radius_all(2)
	return s


static func _button_box(bg: Color, border: Color, width: int = 2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(width)
	s.border_color = border
	s.set_corner_radius_all(3)
	s.content_margin_left = 6.0
	s.content_margin_right = 6.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s


## Ein Lautstärkeregler mit Beschriftung (Hauptmenü UND Pausenmenü nutzen
## denselben Bau — vier Kanäle an zwei Stellen wären sonst achtmal derselbe
## Block). Liest und schreibt direkt AudioSettings, hält also keinen Zustand.
static func volume_row(key: StringName, width: int,
		centered: bool = false) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	var label: Label = Label.new()
	label.text = AudioSettings.label_of(key)
	label.add_theme_color_override("font_color", GOLD_BRIGHT)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(width, 20)
	slider.value = AudioSettings.volume_percent(key)
	slider.value_changed.connect(func(v: float) -> void:
		AudioSettings.set_volume_percent(key, v))
	box.add_child(slider)
	return box


## Applies the gold/brown button skin to any Button-derived control.
static func style_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _button_box(BROWN_MID, GOLD_DARK))
	btn.add_theme_stylebox_override("hover", _button_box(BROWN_LIGHT, GOLD))
	btn.add_theme_stylebox_override("pressed", _button_box(GOLD_DARK, GOLD_BRIGHT))
	btn.add_theme_stylebox_override("focus", _button_box(BROWN_MID, GOLD))
	btn.add_theme_stylebox_override("disabled", _button_box(Color(0.18, 0.14, 0.09), GOLD_DARK, 1))
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", BROWN_DARK)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)


# --- Icons ------------------------------------------------------------------

static var _icon_cache: Dictionary[StringName, ImageTexture] = {}


## Cached pixel-art icon (ICON_SIZE x ICON_SIZE) for the given key. Unknown
## keys get a neutral placeholder square so the UI never breaks.
static func icon(key: StringName) -> ImageTexture:
	if _icon_cache.has(key):
		return _icon_cache[key]
	var img: Image = Image.create_empty(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	match key:
		&"house", &"hut":
			_draw_house(img)
		&"star":
			_draw_star(img)
		&"people":
			_draw_people(img)
		&"brave":
			_draw_person(img)
		&"preacher":
			_draw_preacher(img)
		&"crew":
			_draw_crew(img)
		&"warrior_camp", &"warrior":
			_draw_sword(img)
		&"training_hall", &"technician":
			_draw_wrench(img)
		&"firewarrior_camp", &"fireball", &"firewarrior":
			_draw_flame(img)
		&"temple":
			_draw_temple(img)
		&"forester":
			_draw_seedling(img)
		&"workshop", &"siege", &"flak":
			_draw_catapult(img)
		&"fireram_workshop", &"fireram":
			_draw_fire_ram(img)
		&"airship_wharf", &"airship":
			_draw_airship(img)
		&"watchtower":
			_draw_watchtower(img)
		&"wood_depot":
			_draw_wood_depot(img)
		&"sawmill":
			_draw_sawmill(img)
		&"reinforced_watchtower":
			_draw_reinforced_watchtower(img)
		&"steam_factory":
			_draw_steam_factory(img)
		&"steam_tank_crossbow":
			_draw_steam_tank(img, false)
		&"steam_tank_cannon":
			_draw_steam_tank(img, true)
		&"animal_farm":
			_draw_animal_farm(img)
		&"nature_grove", &"stag_warrior":
			_draw_antlers(img)
		&"meat":
			_draw_meat(img)
		&"boards":
			_draw_boards(img)
		&"lightning":
			_draw_lightning(img)
		&"swarm":
			_draw_swarm(img)
		&"landbridge":
			_draw_landbridge(img)
		&"tornado", &"supertornado":
			_draw_tornado(img)
		&"earthquake":
			_draw_earthquake(img)
		&"volcano":
			_draw_volcano(img)
		&"firestorm":
			_draw_firestorm(img)
		&"flatten":
			_draw_flatten(img)
		&"sink":
			_draw_sink(img)
		&"hypnosis":
			_draw_hypnosis(img)
		&"golem", &"ritual_chamber":
			_draw_golem(img)
		&"demon_golem":
			_draw_demon_golem(img)
		&"genesis_golem":
			_draw_genesis_golem(img)
		&"angel_golem":
			_draw_angel_golem(img)
		&"tree_growth":
			_draw_tree_growth(img)
		&"god_vision":
			_draw_god_vision(img)
		&"stampede":
			_draw_stampede(img)
		&"shaman":
			_draw_shaman(img)
		&"pause":
			_draw_pause(img)
		&"menu":
			_draw_menu(img)
		_:
			img.fill_rect(Rect2i(4, 4, ICON_SIZE - 8, ICON_SIZE - 8), GOLD_DARK)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


# --- Icon painters ----------------------------------------------------------

const I_LIGHT: Color = Color(0.95, 0.88, 0.68)
const I_GOLD: Color = Color(0.90, 0.72, 0.30)
const I_DARK: Color = Color(0.30, 0.22, 0.12)


static func _disc(img: Image, cx: int, cy: int, r: int, col: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if x < 0 or y < 0 or x >= ICON_SIZE or y >= ICON_SIZE:
				continue
			var dx: int = x - cx
			var dy: int = y - cy
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(x, y, col)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), col)


static func _draw_house(img: Image) -> void:
	# Roof (triangle-ish) + body + door.
	for i in range(7):
		var w: int = 4 + i * 2
		_rect(img, 12 - w / 2, 4 + i, w, 1, I_GOLD)
	_rect(img, 5, 11, 14, 9, I_DARK)
	_rect(img, 6, 12, 12, 7, I_LIGHT)
	_rect(img, 10, 14, 4, 5, I_DARK)  # door


static func _draw_star(img: Image) -> void:
	_disc(img, 12, 12, 3, I_GOLD)
	# Four spokes.
	_rect(img, 11, 3, 2, 18, I_GOLD)
	_rect(img, 3, 11, 18, 2, I_GOLD)
	# Diagonal accents.
	for i in range(5):
		img.set_pixel(6 + i, 6 + i, I_LIGHT)
		img.set_pixel(18 - i, 6 + i, I_LIGHT)


static func _draw_people(img: Image) -> void:
	# Two little figures.
	_disc(img, 8, 8, 3, I_LIGHT)
	_rect(img, 5, 12, 6, 8, I_GOLD)
	_disc(img, 16, 9, 3, I_LIGHT)
	_rect(img, 13, 13, 6, 7, I_GOLD)


static func _draw_person(img: Image) -> void:
	# A single figure (brave): head + body.
	_disc(img, 12, 7, 4, I_LIGHT)
	_rect(img, 8, 12, 8, 9, I_GOLD)
	_rect(img, 10, 21, 1, 2, I_DARK)
	_rect(img, 13, 21, 1, 2, I_DARK)


static func _draw_preacher(img: Image) -> void:
	# Robed figure with a raised staff (converter).
	_disc(img, 10, 7, 3, I_LIGHT)
	for i in range(9):                        # widening robe
		_rect(img, 10 - i / 2, 11 + i, 4 + i, 1, I_GOLD)
	_rect(img, 17, 3, 2, 17, I_DARK)          # staff
	_disc(img, 18, 3, 2, I_LIGHT)             # staff head


static func _draw_crew(img: Image) -> void:
	# Figure in a doorway (crew/occupancy tab).
	_rect(img, 4, 3, 16, 18, I_DARK)          # door frame
	_rect(img, 6, 5, 12, 16, Color(0.09, 0.06, 0.03))   # opening
	_disc(img, 12, 10, 3, I_LIGHT)            # head
	_rect(img, 9, 14, 7, 7, I_GOLD)           # body


## Technician / training hall: an open-ended wrench, standing upright. Reads as
## "tool" next to the sword, the flame and the catapult.
static func _draw_wrench(img: Image) -> void:
	_rect(img, 11, 8, 2, 13, I_LIGHT)   # shaft
	_rect(img, 9, 3, 2, 5, I_LIGHT)     # jaw, left
	_rect(img, 13, 3, 2, 5, I_LIGHT)    # jaw, right
	_rect(img, 9, 7, 6, 2, I_LIGHT)     # jaw bridge
	_rect(img, 10, 20, 4, 2, I_DARK)    # grip end


static func _draw_sword(img: Image) -> void:
	_rect(img, 11, 3, 2, 14, I_LIGHT)   # blade
	_rect(img, 8, 16, 8, 2, I_GOLD)     # guard
	_rect(img, 11, 18, 2, 4, I_DARK)    # grip
	img.set_pixel(11, 3, I_LIGHT)
	img.set_pixel(12, 3, I_LIGHT)


static func _draw_flame(img: Image) -> void:
	_disc(img, 12, 15, 5, Color(0.9, 0.35, 0.1))
	_disc(img, 12, 13, 4, I_GOLD)
	_disc(img, 12, 12, 2, I_LIGHT)
	# Tip.
	_rect(img, 11, 5, 2, 6, Color(0.9, 0.35, 0.1))


static func _draw_temple(img: Image) -> void:
	# Pediment + columns + base.
	for i in range(5):
		var w: int = 6 + i * 3
		_rect(img, 12 - w / 2, 4 + i, w, 1, I_GOLD)
	_rect(img, 5, 9, 14, 2, I_LIGHT)
	_rect(img, 6, 11, 2, 8, I_LIGHT)
	_rect(img, 11, 11, 2, 8, I_LIGHT)
	_rect(img, 16, 11, 2, 8, I_LIGHT)
	_rect(img, 4, 19, 16, 2, I_GOLD)


static func _draw_watchtower(img: Image) -> void:
	# Tall slim shaft, a wider crenellated top and a dark doorway at the base.
	_rect(img, 9, 6, 6, 14, I_LIGHT)      # shaft
	_rect(img, 7, 4, 10, 3, I_GOLD)       # platform
	_rect(img, 7, 3, 2, 2, I_GOLD)        # merlons
	_rect(img, 11, 3, 2, 2, I_GOLD)
	_rect(img, 15, 3, 2, 2, I_GOLD)
	_rect(img, 10, 14, 4, 6, I_DARK)      # doorway


static func _draw_wood_depot(img: Image) -> void:
	# Log rack: a flat base with two corner posts and stacked logs on top
	# (log colours match the wood-pile sprite).
	const C_LOG: Color = Color(0.55, 0.36, 0.2)
	const C_LOG_END: Color = Color(0.35, 0.22, 0.1)
	_rect(img, 3, 18, 18, 3, I_DARK)          # base
	_rect(img, 4, 8, 2, 10, I_GOLD)           # left post
	_rect(img, 18, 8, 2, 10, I_GOLD)          # right post
	for row in range(3):                      # 3 stacked log rows
		var y: int = 15 - row * 3
		_rect(img, 6, y, 12, 3, C_LOG)
		_rect(img, 6, y, 1, 3, C_LOG_END)
		_rect(img, 17, y, 1, 3, C_LOG_END)


## Paket 2: the Sägewerk — a chimney with steam, a boiler and a vertical saw frame
## with its straight blade over a log.
static func _draw_sawmill(img: Image) -> void:
	const C_SAW: Color = Color(0.78, 0.8, 0.84)
	const C_LOG: Color = Color(0.55, 0.36, 0.2)
	_rect(img, 3, 6, 3, 9, I_DARK)            # chimney
	_disc(img, 5, 4, 2, I_LIGHT)              # steam
	_rect(img, 2, 14, 8, 5, I_DARK)           # boiler
	_rect(img, 12, 5, 2, 15, I_GOLD)          # saw frame posts
	_rect(img, 19, 5, 2, 15, I_GOLD)
	_rect(img, 12, 5, 9, 2, I_GOLD)           # frame top
	_rect(img, 16, 7, 1, 9, C_SAW)            # straight blade
	_rect(img, 10, 16, 13, 3, C_LOG)          # log under the blade
	_rect(img, 9, 20, 15, 1, I_DARK)          # bed


## Paket 2: the verstärkter Wachturm — a broad shaft with board bands, a wide
## platform under a pointed roof.
static func _draw_reinforced_watchtower(img: Image) -> void:
	const C_BOARD: Color = Color(0.9, 0.76, 0.5)
	_rect(img, 7, 9, 10, 12, I_LIGHT)         # shaft
	_rect(img, 7, 12, 10, 1, C_BOARD)         # board bands
	_rect(img, 7, 16, 10, 1, C_BOARD)
	_rect(img, 5, 7, 14, 2, I_GOLD)           # platform
	_rect(img, 5, 5, 2, 2, I_GOLD)            # posts
	_rect(img, 17, 5, 2, 2, I_GOLD)
	for i in range(5):                        # pointed roof
		_rect(img, 6 + i, 4 - i, 12 - 2 * i, 1, I_DARK)
	_rect(img, 10, 17, 4, 4, I_DARK)          # doorway


## Paket 3: the Dampfmaschinenhalle — a long hall with a gate and two tall chimneys.
static func _draw_steam_factory(img: Image) -> void:
	const C_BOARD: Color = Color(0.9, 0.76, 0.5)
	_rect(img, 5, 3, 3, 9, I_DARK)            # chimneys
	_rect(img, 15, 2, 3, 10, I_DARK)
	_disc(img, 7, 2, 2, I_LIGHT)              # steam
	_rect(img, 2, 11, 20, 10, I_LIGHT)        # hall
	for i in range(4):                        # roof
		_rect(img, 2 + i, 11 - i, 20 - 2 * i, 1, C_BOARD)
	_rect(img, 8, 14, 8, 7, I_DARK)           # gate
	_rect(img, 8, 14, 8, 1, I_GOLD)


## Paket 3: a steam tank — hull, boiler with a spiked chimney, wheels and either the
## crossbow (big front wheel) or the cannon barrel (two equal wheels).
static func _draw_steam_tank(img: Image, cannon: bool) -> void:
	const C_BOARD: Color = Color(0.72, 0.52, 0.3)
	_rect(img, 4, 11, 15, 5, C_BOARD)         # hull
	_rect(img, 5, 5, 2, 6, I_DARK)            # chimney
	img.set_pixel(5, 4, I_DARK)
	img.set_pixel(6, 4, I_DARK)
	_rect(img, 4, 8, 5, 3, I_GOLD)            # boiler
	if cannon:
		_rect(img, 11, 8, 11, 2, I_DARK)      # barrel
		_disc(img, 7, 18, 3, I_DARK)
		_disc(img, 16, 18, 3, I_DARK)
	else:
		_rect(img, 12, 8, 2, 3, I_GOLD)       # crossbow stock and bow
		_rect(img, 12, 7, 10, 1, I_LIGHT)
		_rect(img, 20, 4, 1, 7, I_GOLD)
		_disc(img, 16, 17, 4, I_DARK)         # big front wheel
		_disc(img, 6, 19, 2, I_DARK)


## Paket 3: the Tierzucht — a fenced paddock with a shed and a little deer.
static func _draw_animal_farm(img: Image) -> void:
	const C_DEER: Color = Color(0.62, 0.4, 0.22)
	_rect(img, 2, 6, 8, 8, I_LIGHT)           # shed
	for i in range(4):
		_rect(img, 2 + i, 6 - i, 8 - 2 * i, 1, I_DARK)
	_rect(img, 2, 18, 20, 1, I_GOLD)          # fence rails
	_rect(img, 2, 15, 20, 1, I_GOLD)
	for x in [2, 8, 14, 20]:
		_rect(img, x, 14, 1, 6, I_GOLD)
	_rect(img, 13, 9, 6, 3, C_DEER)           # deer body
	_rect(img, 13, 12, 1, 3, C_DEER)
	_rect(img, 18, 12, 1, 3, C_DEER)
	_rect(img, 18, 6, 2, 3, C_DEER)           # head
	img.set_pixel(19, 5, I_DARK)              # antler
	img.set_pixel(20, 4, I_DARK)


## Naturhain / Hirschkrieger (2026-12-29): a stag's head with a wide antler, from the front.
static func _draw_antlers(img: Image) -> void:
	const C_FUR: Color = Color(0.62, 0.4, 0.22)
	for side in [-1, 1]:
		var x: int = 11 if side < 0 else 12
		_rect(img, x + side * 2, 8, 1, 4, I_LIGHT)     # beam, curving outwards
		_rect(img, mini(x + side * 3, x + side * 6), 8, 4, 1, I_LIGHT)
		_rect(img, x + side * 7, 3, 1, 6, I_LIGHT)
		_rect(img, x + side * 5, 4, 1, 4, I_LIGHT)     # tines
		_rect(img, x + side * 3, 5, 1, 3, I_LIGHT)
		_rect(img, x + side * 7, 6, 1, 2, I_GOLD)      # painted bands
		_rect(img, mini(x + side * 4, x + side * 6), 13, 3, 1, C_FUR)   # ears
	_rect(img, 8, 12, 8, 5, C_FUR)                     # head
	_rect(img, 9, 17, 6, 3, C_FUR)
	_rect(img, 10, 20, 4, 2, I_DARK)                   # muzzle
	_rect(img, 9, 14, 1, 2, I_DARK)                    # eyes
	_rect(img, 14, 14, 1, 2, I_DARK)


## Paket 3: a joint of meat (Tierzucht store, breeding buff).
static func _draw_meat(img: Image) -> void:
	const C_MEAT: Color = Color(0.72, 0.22, 0.2)
	const C_FAT: Color = Color(0.95, 0.85, 0.75)
	_disc(img, 10, 13, 6, C_MEAT)
	_disc(img, 10, 13, 3, Color(0.85, 0.35, 0.3))
	_rect(img, 15, 7, 6, 2, C_FAT)            # bone
	_disc(img, 20, 6, 1, C_FAT)
	_disc(img, 20, 9, 1, C_FAT)


## Paket 2: a small stack of sawn boards (HUD readout, costs).
static func _draw_boards(img: Image) -> void:
	const C_BOARD: Color = Color(0.93, 0.8, 0.55)
	const C_BOARD_DARK: Color = Color(0.62, 0.48, 0.28)
	for row in range(4):
		var y: int = 17 - row * 4
		_rect(img, 3 + row, y, 18, 3, C_BOARD)
		_rect(img, 3 + row, y + 2, 18, 1, C_BOARD_DARK)
		_rect(img, 3 + row, y, 1, 3, C_BOARD_DARK)


static func _draw_seedling(img: Image) -> void:
	# A little sapling: mound of earth, a stem and two leaves (forester).
	const C_LEAF: Color = Color(0.3, 0.65, 0.28)
	const C_STEM: Color = Color(0.5, 0.36, 0.2)
	_rect(img, 4, 18, 16, 3, I_DARK)          # earth
	_rect(img, 11, 8, 2, 10, C_STEM)          # stem
	_disc(img, 8, 10, 3, C_LEAF)              # left leaf
	_disc(img, 16, 9, 3, C_LEAF)              # right leaf
	_disc(img, 12, 6, 2, C_LEAF)              # tip


static func _draw_catapult(img: Image) -> void:
	# Siege workshop: a little catapult — base, two wheels, slanted throwing
	# arm with a basket and a stone leaving it.
	_rect(img, 5, 15, 14, 3, I_DARK)          # base frame
	_disc(img, 7, 19, 2, I_GOLD)              # wheels
	_disc(img, 17, 19, 2, I_GOLD)
	for i in range(9):                        # slanted arm
		img.set_pixel(8 + i, 14 - i, I_LIGHT)
		img.set_pixel(9 + i, 14 - i, I_LIGHT)
	_disc(img, 17, 5, 2, I_GOLD)              # basket
	_disc(img, 20, 3, 1, Color(0.9, 0.35, 0.1))   # stone flying off


static func _draw_fire_ram(img: Image) -> void:
	# Fire ram: base frame with wheels like the catapult, but a straight ram
	# beam ending in a glowing brazier that spits a flame tongue forward.
	const C_FIRE: Color = Color(0.95, 0.45, 0.1)
	const C_FIRE_HOT: Color = Color(1.0, 0.8, 0.25)
	_rect(img, 3, 15, 12, 3, I_DARK)          # base frame
	_disc(img, 5, 19, 2, I_GOLD)              # wheels
	_disc(img, 13, 19, 2, I_GOLD)
	_rect(img, 6, 11, 10, 2, I_LIGHT)         # ram beam pointing right
	_disc(img, 17, 12, 2, C_FIRE)             # brazier
	_disc(img, 20, 12, 1, C_FIRE_HOT)         # flame tongue
	_disc(img, 22, 11, 1, C_FIRE)


static func _draw_airship(img: Image) -> void:
	# Airship: a wide balloon with a small gondola hanging beneath it.
	_disc(img, 12, 8, 6, I_LIGHT)             # balloon
	_rect(img, 5, 7, 15, 3, I_LIGHT)          # stretched middle
	_rect(img, 9, 15, 7, 3, I_DARK)           # gondola
	img.set_pixel(9, 13, I_GOLD)              # rigging
	img.set_pixel(9, 14, I_GOLD)
	img.set_pixel(15, 13, I_GOLD)
	img.set_pixel(15, 14, I_GOLD)


static func _draw_lightning(img: Image) -> void:
	var pts: Array[Vector2i] = [
		Vector2i(14, 3), Vector2i(13, 6), Vector2i(12, 9), Vector2i(11, 11),
		Vector2i(14, 11), Vector2i(11, 15), Vector2i(9, 18), Vector2i(10, 14),
		Vector2i(7, 14), Vector2i(11, 8), Vector2i(12, 6)]
	for p in pts:
		_disc(img, p.x, p.y, 1, I_GOLD)
	img.set_pixel(13, 4, I_LIGHT)
	img.set_pixel(9, 17, I_LIGHT)


static func _draw_swarm(img: Image) -> void:
	var pts: Array[Vector2i] = [
		Vector2i(6, 6), Vector2i(11, 5), Vector2i(16, 8), Vector2i(8, 11),
		Vector2i(13, 12), Vector2i(18, 13), Vector2i(6, 16), Vector2i(11, 17),
		Vector2i(16, 18)]
	for p in pts:
		_disc(img, p.x, p.y, 1, I_GOLD)


static func _draw_landbridge(img: Image) -> void:
	# Water below, an arch of land rising across it.
	_rect(img, 2, 16, 20, 5, Color(0.15, 0.35, 0.6))
	for x in range(4, 20):
		var t: float = float(x - 12) / 8.0
		var h: int = 16 - int(round(6.0 * (1.0 - t * t)))
		_rect(img, x, h, 1, 17 - h, Color(0.35, 0.55, 0.24))
		img.set_pixel(x, h, I_GOLD)


static func _draw_tornado(img: Image) -> void:
	for i in range(9):
		var y: int = 4 + i * 2
		var w: int = maxi(2, 12 - i)
		_rect(img, 12 - w / 2, y, w, 1, I_LIGHT if i % 2 == 0 else I_GOLD)


static func _draw_earthquake(img: Image) -> void:
	# Ground slab split by a jagged crack.
	_rect(img, 3, 12, 18, 8, I_DARK)
	_rect(img, 3, 12, 18, 2, I_GOLD)
	var crack: Array[Vector2i] = [
		Vector2i(12, 12), Vector2i(11, 14), Vector2i(13, 15), Vector2i(11, 17),
		Vector2i(12, 19)]
	for p in crack:
		_rect(img, p.x - 1, p.y, 3, 2, I_LIGHT)
	# Debris flying above.
	_disc(img, 7, 8, 1, I_GOLD)
	_disc(img, 12, 6, 1, I_GOLD)
	_disc(img, 17, 8, 1, I_GOLD)


static func _draw_volcano(img: Image) -> void:
	# Mountain triangle with a glowing crater.
	for i in range(12):
		var w: int = 2 + i * 2
		_rect(img, 12 - w / 2, 8 + i, w, 1, I_DARK)
	_rect(img, 10, 7, 4, 2, Color(0.9, 0.35, 0.1))
	_rect(img, 11, 3, 2, 4, Color(0.9, 0.35, 0.1))
	img.set_pixel(9, 4, I_GOLD)
	img.set_pixel(14, 5, I_GOLD)


static func _draw_firestorm(img: Image) -> void:
	# Three small falling flames.
	for base in [Vector2i(6, 9), Vector2i(13, 5), Vector2i(17, 12)]:
		_disc(img, base.x, base.y + 4, 2, Color(0.9, 0.35, 0.1))
		_disc(img, base.x, base.y + 3, 1, I_GOLD)
		_rect(img, base.x, base.y - 1, 1, 3, I_LIGHT)   # falling trail
	_rect(img, 4, 19, 16, 2, I_DARK)


static func _draw_flatten(img: Image) -> void:
	# A level plateau with hard cliff edges over rough ground.
	_rect(img, 3, 16, 18, 4, I_DARK)
	_rect(img, 6, 10, 12, 6, I_GOLD)      # raised flat slab
	_rect(img, 6, 10, 12, 2, I_LIGHT)     # flat top highlight
	_rect(img, 6, 10, 1, 6, I_LIGHT)      # hard left edge
	_rect(img, 17, 10, 1, 6, I_LIGHT)     # hard right edge


static func _draw_sink(img: Image) -> void:
	# Land dipping into water with a down arrow.
	_rect(img, 3, 15, 18, 5, Color(0.15, 0.35, 0.6))
	_rect(img, 3, 12, 5, 3, Color(0.35, 0.55, 0.24))
	_rect(img, 16, 12, 5, 3, Color(0.35, 0.55, 0.24))
	_rect(img, 11, 4, 2, 8, I_GOLD)
	for i in range(4):
		_rect(img, 8 + i, 11 + i, 8 - i * 2, 1, I_GOLD)


static func _draw_hypnosis(img: Image) -> void:
	# Kreisende Spirale — dasselbe Motiv wie das Zeichen ueber hypnotisierten
	# Einheiten (StatusFxRenderer._hypnotized_frame), damit Zauber und Wirkung
	# zusammengehoeren.
	var mid: float = float(ICON_SIZE) * 0.5 - 0.5
	for arm in range(2):
		var base: float = float(arm) * PI
		for i in range(16):
			var t: float = float(i) / 15.0
			var ang: float = base + t * PI * 1.3
			var r: float = 1.5 + t * 8.5
			var x: int = int(round(mid + cos(ang) * r))
			var y: int = int(round(mid + sin(ang) * r))
			_rect(img, x, y, 2, 2, I_GOLD if i % 3 != 2 else I_LIGHT)


static func _draw_golem(img: Image) -> void:
	# Klobige Steinfigur: breite Schultern, kleiner Kopf, haengende Arme, kurze
	# Beine — dasselbe Motiv wie das prozedurale 3D-Modell (Golem._create_model).
	var stone: Color = Color(0.62, 0.61, 0.58)
	var dark: Color = Color(0.40, 0.39, 0.37)
	_rect(img, 9, 2, 6, 5, stone)          # Kopf
	_rect(img, 10, 4, 1, 1, I_GOLD)        # Augen (Stammes-"Rune")
	_rect(img, 13, 4, 1, 1, I_GOLD)
	_rect(img, 4, 7, 16, 3, dark)          # Schultern
	_rect(img, 6, 10, 12, 8, stone)        # Rumpf
	_rect(img, 10, 12, 4, 4, I_GOLD)       # Brust-Rune
	_rect(img, 2, 9, 4, 10, dark)          # Arme
	_rect(img, 18, 9, 4, 10, dark)
	_rect(img, 6, 18, 5, 5, dark)          # Beine
	_rect(img, 13, 18, 5, 5, dark)


static func _draw_demon_golem(img: Image) -> void:
	# Der Daemonengolem: dieselbe Figur wie der Golem, gedrungener und dunkelrot,
	# mit zwei Hoernern — auf einen Blick vom Golem daneben zu unterscheiden.
	var body: Color = Color(0.62, 0.20, 0.18)
	var dark: Color = Color(0.38, 0.10, 0.10)
	_rect(img, 8, 2, 2, 3, I_LIGHT)         # Hoerner
	_rect(img, 14, 2, 2, 3, I_LIGHT)
	_rect(img, 9, 4, 6, 5, body)           # Kopf
	_rect(img, 10, 6, 1, 1, I_GOLD)        # Augen
	_rect(img, 13, 6, 1, 1, I_GOLD)
	_rect(img, 3, 9, 18, 3, dark)          # Schultern
	_rect(img, 5, 12, 14, 7, body)         # Rumpf
	_rect(img, 10, 13, 4, 4, I_GOLD)       # Brust-Rune
	_rect(img, 1, 10, 4, 9, dark)          # Arme
	_rect(img, 19, 10, 4, 9, dark)
	_rect(img, 5, 19, 6, 4, dark)          # Beine
	_rect(img, 13, 19, 6, 4, dark)


static func _draw_genesis_golem(img: Image) -> void:
	# Der Genesisgolem: die Figur des Golems in Rindenbraun, mit gruener Krone auf
	# dem Kopf und einem Blatt als Brust-Rune - er waechst aus Braves und Holz.
	var bark: Color = Color(0.48, 0.34, 0.20)
	var dark: Color = Color(0.30, 0.21, 0.12)
	var leaf: Color = Color(0.30, 0.66, 0.26)
	_rect(img, 7, 1, 10, 2, leaf)          # Krone
	_rect(img, 9, 3, 6, 5, bark)           # Kopf
	_rect(img, 10, 5, 1, 1, I_GOLD)        # Augen
	_rect(img, 13, 5, 1, 1, I_GOLD)
	_rect(img, 4, 8, 16, 3, dark)          # Schultern
	_rect(img, 6, 11, 12, 7, bark)         # Rumpf
	_rect(img, 10, 12, 4, 4, leaf)         # Blatt-Rune
	_rect(img, 2, 9, 4, 10, dark)          # Arme
	_rect(img, 18, 9, 4, 10, dark)
	_rect(img, 6, 18, 5, 5, dark)          # Beine
	_rect(img, 13, 18, 5, 5, dark)


static func _draw_angel_golem(img: Image) -> void:
	# Die Engelsgolemin (2026-12-19): die Figur der Golemin hell wie Elfenbein im rosa Anzug, mit
	# goldenem Heiligenschein und zwei weissen Fluegeln hinter den Schultern.
	var skin: Color = Color(0.96, 0.92, 0.86)
	var suit: Color = Color(0.93, 0.55, 0.68)
	var wing: Color = Color(1.0, 1.0, 1.0)
	_rect(img, 8, 0, 8, 1, I_GOLD)         # Heiligenschein
	_rect(img, 1, 6, 4, 9, wing)           # Fluegel
	_rect(img, 19, 6, 4, 9, wing)
	_rect(img, 0, 8, 1, 5, wing)
	_rect(img, 23, 8, 1, 5, wing)
	_rect(img, 9, 2, 6, 5, skin)           # Kopf
	_rect(img, 10, 4, 1, 1, I_DARK)        # Augen
	_rect(img, 13, 4, 1, 1, I_DARK)
	_rect(img, 5, 7, 14, 3, suit)          # Schultern
	_rect(img, 7, 10, 10, 8, suit)         # Rumpf
	_rect(img, 11, 11, 2, 3, I_GOLD)       # Brust-Raute
	_rect(img, 4, 8, 2, 9, skin)           # Arme
	_rect(img, 18, 8, 2, 9, skin)
	_rect(img, 7, 18, 4, 5, skin)          # Beine
	_rect(img, 13, 18, 4, 5, skin)
	_rect(img, 6, 22, 5, 2, suit)          # Ballettschuhe
	_rect(img, 13, 22, 5, 2, suit)


static func _draw_tree_growth(img: Image) -> void:
	# Spell "Baumwachstum" (2026-12-06): a round tree with a golden up arrow beside it.
	const C_LEAF: Color = Color(0.30, 0.66, 0.26)
	const C_LEAF_LIGHT: Color = Color(0.48, 0.82, 0.40)
	const C_TRUNK: Color = Color(0.50, 0.36, 0.20)
	_rect(img, 2, 20, 15, 2, I_DARK)        # Boden
	_rect(img, 8, 13, 3, 7, C_TRUNK)        # Stamm
	_disc(img, 9, 9, 6, C_LEAF)             # Krone
	_disc(img, 8, 7, 2, C_LEAF_LIGHT)
	_rect(img, 19, 6, 2, 13, I_GOLD)        # Pfeil nach oben
	_rect(img, 17, 8, 6, 1, I_GOLD)
	_rect(img, 18, 7, 4, 1, I_GOLD)
	_rect(img, 19, 5, 2, 1, I_GOLD)


static func _draw_god_vision(img: Image) -> void:
	# Spell "Göttervision" (2026-12-22): an open eye with a golden iris and rays above it.
	const C_WHITE: Color = Color(0.96, 0.94, 0.86)
	const C_IRIS: Color = Color(0.36, 0.62, 0.92)
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			# Almond: two circle arcs meeting at the corners (x 2 and 21, y 14).
			var dx: float = float(x) - 11.5
			var dy: float = float(y) - 14.0
			var half: float = 6.0 * (1.0 - (dx * dx) / (10.0 * 10.0))
			if absf(dy) <= half + 0.8 and absf(dx) <= 10.0:
				img.set_pixel(x, y, I_DARK if absf(dy) > half - 0.6 else C_WHITE)
	_disc(img, 12, 14, 4, C_IRIS)
	_disc(img, 12, 14, 2, I_DARK)
	img.set_pixel(11, 13, C_WHITE)
	_rect(img, 11, 2, 2, 3, I_GOLD)          # Strahlen
	_rect(img, 5, 4, 2, 2, I_GOLD)
	_rect(img, 17, 4, 2, 2, I_GOLD)
	_rect(img, 2, 7, 2, 1, I_GOLD)
	_rect(img, 20, 7, 2, 1, I_GOLD)


static func _draw_stampede(img: Image) -> void:
	# Spell "Stampede" (2026-12-22): a running deer with antlers and the dust behind it.
	const C_FUR: Color = Color(0.66, 0.42, 0.22)
	const C_DUST: Color = Color(0.80, 0.70, 0.50)
	_rect(img, 7, 10, 10, 5, C_FUR)          # Rumpf
	_rect(img, 15, 7, 3, 5, C_FUR)           # Hals
	_rect(img, 17, 6, 4, 3, C_FUR)           # Kopf
	_rect(img, 16, 2, 1, 4, I_GOLD)          # Geweih
	_rect(img, 19, 2, 1, 4, I_GOLD)
	_rect(img, 14, 3, 2, 1, I_GOLD)
	_rect(img, 20, 3, 2, 1, I_GOLD)
	for i in range(5):                       # Laeufe im Sprung
		img.set_pixel(16 + i / 2, 15 + i, C_FUR)
		img.set_pixel(14 + i / 2, 15 + i, C_FUR)
		img.set_pixel(9 - i / 2, 15 + i, C_FUR)
		img.set_pixel(7 - i / 2, 15 + i, C_FUR)
	img.set_pixel(19, 7, I_DARK)             # Auge
	_disc(img, 3, 18, 2, C_DUST)             # Staub
	_disc(img, 3, 12, 1, C_DUST)
	_rect(img, 2, 21, 20, 1, I_DARK)         # Boden


static func _draw_shaman(img: Image) -> void:
	# Hooded portrait.
	_disc(img, 12, 13, 7, I_DARK)
	_disc(img, 12, 13, 5, I_LIGHT)
	# Hood peak.
	for i in range(5):
		_rect(img, 12 - i, 3 + i, 1 + i * 2, 1, I_GOLD)
	img.set_pixel(10, 13, I_DARK)
	img.set_pixel(14, 13, I_DARK)


static func _draw_pause(img: Image) -> void:
	_rect(img, 7, 5, 4, 14, I_LIGHT)
	_rect(img, 13, 5, 4, 14, I_LIGHT)


static func _draw_menu(img: Image) -> void:
	_rect(img, 5, 6, 14, 2, I_LIGHT)
	_rect(img, 5, 11, 14, 2, I_LIGHT)
	_rect(img, 5, 16, 14, 2, I_LIGHT)
