class_name TechTree extends HBoxContainer

## Technologiebaum im Handbuch (Nutzervorgabe 2026-12-21): Gebaeude, Einheiten und
## Fahrzeuge wie in einem Age-of-Empires-Baum, dazu die Zauber, die erst ein Gebaeude
## freischaltet (Tribe.SPELL_PREREQUISITES). Die Startzauber stehen nicht darin. Der Baum
## ist fuer alle Staemme gleich; an der Seite waehlt man die Schamanin und sieht ihre
## Gaben, die betroffenen Kaesten im Baum leuchten gruen.
##
## Die Lage der Kaesten ist von Hand (NODES), die Pfeile zwischen Gebaeuden kommen live
## aus Tribe.BUILDING_PREREQUISITES, Namen und Kosten aus Sidebar.default_build_entries,
## die Gaben aus Balance.SHAMAN_BUILDING_SPEED und Handbook.shaman_text.

enum Kind { BUILDING, UNIT, VEHICLE, SPELL }

## Column / row grid of the tree. Buildings get the bigger boxes; what a building makes
## hangs below it in a bracket.
const CELL_W: float = 112.0
const CELL_H: float = 80.0
const BOX_W: float = 92.0
const BOX_H: float = 70.0
const PROD_W: float = 80.0
const PROD_H: float = 64.0
const LEFT: float = 24.0
const TOP: float = 34.0
const COLUMNS: int = 7
const ROWS: int = 13
const SIDE_W: float = 214.0
## Share of the picture cut away on each side (the 256-px files have a wide margin).
const IMAGE_CROP: float = 0.14

## The bands like the ages of the original: what can be built at once, then after one,
## two and three other buildings. [title, first row, end row]
const BANDS: Array = [["Sofort baubar", 0, 3], ["Ausbau I", 3, 6], ["Ausbau II", 6, 11],
	["Ausbau III", 11, 13]]

## Every box: id (build-menu id, unit kind or Spell.id), kind, grid cell, the label in the
## box ("\n" breaks it), the picture in Handbook.IMAGE_DIR and for the products the
## building that makes them ("from"; for spells it must match SPELL_PREREQUISITES).
const NODES: Array = [
	{"id": &"hut", "kind": Kind.BUILDING, "col": 0, "row": 0, "label": "Hütte"},
	{"id": &"brave", "kind": Kind.UNIT, "col": 0, "row": 1, "label": "Brave", "from": &"hut"},
	{"id": &"warrior_camp", "kind": Kind.BUILDING, "col": 1, "row": 0, "label": "Kaserne"},
	{"id": &"warrior", "kind": Kind.UNIT, "col": 1, "row": 1, "label": "Krieger", "from": &"warrior_camp"},
	{"id": &"temple", "kind": Kind.BUILDING, "col": 2, "row": 0, "label": "Tempel"},
	{"id": &"preacher", "kind": Kind.UNIT, "col": 2, "row": 1, "label": "Prediger", "from": &"temple"},
	{"id": &"firewarrior_camp", "kind": Kind.BUILDING, "col": 3, "row": 0, "label": "Feuertempel"},
	{"id": &"firewarrior", "kind": Kind.UNIT, "col": 3, "row": 1, "label": "Feuer-\nkrieger",
		"from": &"firewarrior_camp"},
	{"id": &"training_hall", "kind": Kind.BUILDING, "col": 4, "row": 0, "label": "Ausbildungs-\nhalle"},
	{"id": &"technician", "kind": Kind.UNIT, "col": 4, "row": 1, "label": "Techniker", "from": &"training_hall"},
	{"id": &"workshop", "kind": Kind.BUILDING, "col": 5, "row": 0, "label": "Werkstatt"},
	{"id": &"siege", "kind": Kind.VEHICLE, "col": 5, "row": 1, "label": "Katapult", "from": &"workshop"},
	{"id": &"fireram", "kind": Kind.VEHICLE, "col": 5, "row": 2, "label": "Feuerramme", "from": &"workshop"},
	{"id": &"wood_depot", "kind": Kind.BUILDING, "col": 6, "row": 0, "label": "Holzstation"},
	# Ausbau I
	{"id": &"forester", "kind": Kind.BUILDING, "col": 1, "row": 3, "label": "Försterei"},
	{"id": &"stampede", "kind": Kind.SPELL, "col": 1, "row": 4, "label": "Stampede", "from": &"forester"},
	{"id": &"watchtower", "kind": Kind.BUILDING, "col": 2, "row": 3, "label": "Wachturm"},
	{"id": &"airship_wharf", "kind": Kind.BUILDING, "col": 4, "row": 3, "label": "Luftschiff-\nwerft"},
	{"id": &"airship", "kind": Kind.VEHICLE, "col": 4, "row": 4, "label": "Luftschiff", "from": &"airship_wharf"},
	{"id": &"flak", "kind": Kind.VEHICLE, "col": 4, "row": 5, "label": "Bolzenwerfer\nAusf. A",
		"from": &"airship_wharf"},
	{"id": &"sawmill", "kind": Kind.BUILDING, "col": 5, "row": 3, "label": "Sägewerk"},
	{"id": &"tree_growth", "kind": Kind.SPELL, "col": 5, "row": 4, "label": "Baum-\nwachstum",
		"from": &"sawmill"},
	# Ausbau II
	{"id": &"animal_farm", "kind": Kind.BUILDING, "col": 1, "row": 6, "label": "Tierzucht"},
	{"id": &"ritual_chamber", "kind": Kind.BUILDING, "col": 2, "row": 6, "label": "Ritualkammer"},
	{"id": &"golem", "kind": Kind.SPELL, "col": 2, "row": 7, "label": "Golemin", "from": &"ritual_chamber"},
	{"id": &"demon_golem", "kind": Kind.SPELL, "col": 2, "row": 8, "label": "Dämonen-\ngolemin",
		"from": &"ritual_chamber"},
	{"id": &"genesis_golem", "kind": Kind.SPELL, "col": 2, "row": 9, "label": "Genesis-\ngolemin",
		"from": &"ritual_chamber"},
	{"id": &"angel_golem", "kind": Kind.SPELL, "col": 2, "row": 10, "label": "Engels-\ngolemin",
		"from": &"ritual_chamber"},
	{"id": &"steam_factory", "kind": Kind.BUILDING, "col": 5, "row": 6, "label": "Dampfmaschinen-\nhalle"},
	{"id": &"steam_tank_crossbow", "kind": Kind.VEHICLE, "col": 5, "row": 7, "label": "Bolzenwerfer\nAusf. B",
		"from": &"steam_factory"},
	{"id": &"steam_tank_cannon", "kind": Kind.VEHICLE, "col": 5, "row": 8, "label": "Dampfpanzer",
		"from": &"steam_factory"},
	{"id": &"reinforced_watchtower", "kind": Kind.BUILDING, "col": 6, "row": 6, "label": "Verstärkter\nWachturm"},
	{"id": &"god_vision", "kind": Kind.SPELL, "col": 6, "row": 7, "label": "Götter-\nvision",
		"from": &"reinforced_watchtower"},
	# Ausbau III
	{"id": &"nature_grove", "kind": Kind.BUILDING, "col": 1, "row": 11, "label": "Naturhain"},
	{"id": &"stag_warrior", "kind": Kind.UNIT, "col": 1, "row": 12, "label": "Hirsch-\nkrieger",
		"from": &"nature_grove"},
]

const KIND_NAMES: Array[String] = ["Gebäude", "Einheit", "Fahrzeug", "Zauber"]
const KIND_COLORS: Array[Color] = [
	Color(0.85, 0.68, 0.30),   # building: gold
	Color(0.86, 0.80, 0.64),   # unit: parchment
	Color(0.55, 0.72, 0.88),   # vehicle: steel blue
	Color(0.74, 0.56, 0.96),   # spell: violet
]
const EDGE_COLOR: Color = Color(0.98, 0.85, 0.45)
const BRACKET_COLOR: Color = Color(0.55, 0.48, 0.34)
const MARK_COLOR: Color = Color(0.62, 0.86, 0.52)

## Boons that hit one box but are not a building speed (SHAMAN_BUILDING_SPEED covers
## those): shaman -> {node id: badge}. The tooltip line comes from mark_note().
const SHAMAN_EXTRA_MARKS: Dictionary = {
	&"fox_mage": {&"golem": "Overdrive"},
	&"dragon_maid": {&"steam_tank_crossbow": "Reparatur", &"steam_tank_cannon": "Reparatur"},
	&"fairy_queen": {&"hut": "Ausbau"},
}

var _canvas: Canvas = null
var _scroll: ScrollContainer = null
var _boons: RichTextLabel = null
var _buttons: Array[Button] = []
var _shaman: StringName = &""


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(_scroll)
	_canvas = Canvas.new()
	_canvas.tree = self
	_scroll.add_child(_canvas)

	var side: VBoxContainer = VBoxContainer.new()
	side.custom_minimum_size = Vector2(SIDE_W, 0)
	side.add_theme_constant_override("separation", 4)
	add_child(side)
	var head: Label = Label.new()
	head.text = "Schamanin"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	head.add_theme_font_size_override("font_size", 17)
	side.add_child(head)
	for kind in ShamanKind.SELECTABLE:
		var b: Button = Button.new()
		b.text = ShamanKind.display_name(kind)
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 32)
		var path: String = Handbook.image_path(StringName("shaman_" + String(kind)))
		if path != "":
			b.icon = load(path)
		UiTheme.style_button(b)
		var k: StringName = kind
		b.pressed.connect(func() -> void: select_shaman(k))
		side.add_child(b)
		_buttons.append(b)
	_boons = RichTextLabel.new()
	_boons.bbcode_enabled = true
	_boons.scroll_active = true
	_boons.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_boons.add_theme_color_override("default_color", UiTheme.TEXT)
	_boons.add_theme_font_size_override("normal_font_size", 13)
	_boons.add_theme_font_size_override("bold_font_size", 13)
	side.add_child(_boons)
	select_shaman(ShamanKind.SELECTABLE[0])


## Shows `kind`'s boons at the side and marks her boxes in the tree.
func select_shaman(kind: StringName) -> void:
	_shaman = kind
	for i in range(_buttons.size()):
		_buttons[i].button_pressed = ShamanKind.SELECTABLE[i] == kind
	if _boons != null:
		_boons.text = boons_text(kind)
		_boons.scroll_to_line(0)
	if _canvas != null:
		_canvas.queue_redraw()


func selected_shaman() -> StringName:
	return _shaman


# --- Data (static, headless-testable) ---------------------------------------------

static func node_by_id(id: StringName) -> Dictionary:
	for n in NODES:
		if n["id"] == id:
			return n
	return {}


## The buildings whose arrows lead to `id` (live from Tribe.BUILDING_PREREQUISITES).
static func parents_of(id: StringName) -> Array:
	return Tribe.BUILDING_PREREQUISITES.get(id, [])


## How many buildings deep `id` sits: 0 = buildable at once. With several possible
## prerequisites ("Tempel oder Feuertempel") the shortest way counts.
static func depth_of(id: StringName) -> int:
	var parents: Array = parents_of(id)
	if parents.is_empty():
		return 0
	var best: int = 1 << 20
	for p in parents:
		best = mini(best, depth_of(p) + 1)
	return best


## The band (BANDS index) a row lies in.
static func band_of_row(row: int) -> int:
	for i in range(BANDS.size()):
		if row >= int(BANDS[i][1]) and row < int(BANDS[i][2]):
			return i
	return -1


## The build-menu entry by id ({} when it is none).
static func build_entry(id: StringName) -> Dictionary:
	for e in Sidebar.default_build_entries():
		if e["id"] == id:
			return e
	return {}


## The spell-bar entry by id ({} when it is none).
static func spell_entry(id: StringName) -> Dictionary:
	for e in Sidebar.default_spell_entries():
		if e["id"] == id:
			return e
	return {}


## Display name of a building without the build menu's explanation in brackets.
static func building_name(id: StringName) -> String:
	var e: Dictionary = build_entry(id)
	if e.is_empty():
		return String(id)
	var name: String = String(e["name"])
	var cut: int = name.find(" (")
	return name.substr(0, cut) if cut > 0 else name


## "Tempel oder Feuertempel" for a node's prerequisites, "" when it has none.
static func requirement_text(id: StringName) -> String:
	var names: Array[String] = []
	for p in parents_of(id):
		names.append(building_name(p))
	return " oder ".join(names)


## Picture of a box (Handbook.IMAGE_DIR), "" when there is none.
static func image_path_of(n: Dictionary) -> String:
	var image: StringName = n["id"]
	if int(n["kind"]) == Kind.SPELL:
		image = Handbook.SPELL_IMAGES.get(n["id"], &"")
	return Handbook.image_path(image)


## The boxes `kind` changes: node id -> badge ("×2", "Reparatur" …).
static func shaman_marks(kind: StringName) -> Dictionary:
	var marks: Dictionary = {}
	var speeds: Dictionary = Balance.SHAMAN_BUILDING_SPEED.get(kind, {})
	for id in speeds.keys():
		if not node_by_id(id).is_empty():
			marks[id] = "×%s" % Handbook._num(float(speeds[id]))
	var extra: Dictionary = SHAMAN_EXTRA_MARKS.get(kind, {})
	for id in extra.keys():
		marks[id] = String(extra[id])
	return marks


## One tooltip line for a marked box.
static func mark_note(kind: StringName, id: StringName) -> String:
	var who: String = ShamanKind.display_name(kind)
	var speeds: Dictionary = Balance.SHAMAN_BUILDING_SPEED.get(kind, {})
	if speeds.has(id):
		return "Mit der %s %s." % [who, Handbook._times(float(speeds[id]))]
	match id:
		&"golem":
			return "Mit der %s wächst die Golemin im Overdrive weiter bis %d m." % [who,
				int(Balance.GOLEM_OVERDRIVE_MAX_HEIGHT)]
		&"steam_tank_crossbow", &"steam_tank_cannon":
			return "Mit der %s repariert er sich mit %s statt %s Leben/s." % [who,
				Handbook._num(Balance.STEAM_TANK_REGEN_RATE * Balance.DRAGON_TANK_REPAIR_MULT),
				Handbook._num(Balance.STEAM_TANK_REGEN_RATE)]
		&"hut":
			return "Mit der %s kostet der Ausbau %d statt %d Holz." % [who,
				maxi(Balance.HUT_UPGRADE_WOOD_COST - Balance.FAIRY_HUT_UPGRADE_DISCOUNT, 0),
				Balance.HUT_UPGRADE_WOOD_COST]
	return ""


## Name, cost and where it comes from — the tooltip of a box (plain text).
static func node_tooltip(n: Dictionary, shaman: StringName = &"") -> String:
	var id: StringName = n["id"]
	var lines: Array[String] = []
	match int(n["kind"]):
		Kind.BUILDING:
			var e: Dictionary = build_entry(id)
			lines.append(String(e.get("name", id)))
			lines.append("%d %s" % [int(e.get("wood_cost", 0)), "Bretter" if bool(e.get("boards", false)) else "Holz"])
			var req: String = requirement_text(id)
			lines.append("Braucht: " + req if req != "" else "Sofort baubar")
			if id == &"animal_farm":
				lines.append(hunt_note())
		Kind.UNIT:
			lines.append(String(n["label"]).replace("-\n", "").replace("\n", " "))
			var from: StringName = n["from"]
			var t: float = Handbook._base_training_time(from)
			if id == &"brave":
				lines.append("Entsteht in Hütten, in denen Braves wohnen")
			else:
				lines.append("Ausbildung: %s (%s s)" % [building_name(from), Handbook._num(t)])
			if id == &"stag_warrior":
				lines.append("Aus %d Braves wird einer" % Balance.NATURE_GROVE_BRAVES_PER_UNIT)
		Kind.VEHICLE:
			lines.append(String(n["label"]).replace("-\n", "").replace("\n", " "))
			lines.append("Gebaut in: %s" % building_name(n["from"]))
		Kind.SPELL:
			var se: Dictionary = spell_entry(id)
			lines.append("Zauber: %s" % String(se.get("name", id)))
			var cost: float = _spell_cost(id)
			if cost > 0.0:
				lines.append("%s Mana je Ladung" % Handbook._num(cost))
			lines.append("Lädt nur mit fertigem Gebäude: %s" % building_name(n["from"]))
	if shaman != &"" and shaman_marks(shaman).has(id):
		var note: String = mark_note(shaman, id)
		if note != "":
			lines.append(note)
	return "\n".join(lines)


## Hunted meat needs no building; one sentence at the farm, whose meat is the stronger one.
static func hunt_note() -> String:
	return "Schwächer, aber ohne Tierzucht: von Braves gejagte Tiere geben +%d %% Nachwuchs." \
		% int(round(Balance.HUNT_MEAT_BONUS * 100.0))


static var _spell_costs: Dictionary = {}


static func _spell_cost(id: StringName) -> float:
	if _spell_costs.is_empty():
		for s in Spell.create_player_set():
			_spell_costs[s.id] = s.charge_cost
	return float(_spell_costs.get(id, 0.0))


## The side text for `kind`: her boons (Handbook.shaman_text) and what lights up.
static func boons_text(kind: StringName) -> String:
	var t: String = "[font_size=16][color=#f2d27a][b]%s[/b][/color][/font_size]\n" % ShamanKind.display_name(kind)
	t += Handbook.shaman_text(kind) + "\n\n"
	var marks: Dictionary = shaman_marks(kind)
	if marks.is_empty():
		t += "[color=#a8a39a]Ihre Gaben gelten dem ganzen Stamm; im Baum ändert sich nichts.[/color]"
	else:
		var names: Array[String] = []
		for n in NODES:
			if marks.has(n["id"]):
				names.append(String(n["label"]).replace("-\n", "").replace("\n", " "))
		t += "[color=#9fd18b]Im Baum hervorgehoben: %s.[/color]" % ", ".join(names)
	return t


## The tree as text: the handbook's page text for this tab (search, tests).
static func page_text() -> String:
	var t: String = Handbook._h("Technologiebaum")
	t += "Der Baum ist für alle Stämme gleich. Ein goldener Pfeil heißt: dieses Gebäude muss fertig stehen. " \
		+ "Darunter hängt, was ein Gebäude ausbildet, baut oder als Zauber freischaltet. Die übrigen " \
		+ "Zauber hat jeder Stamm von Beginn an; sie stehen nicht im Baum. Rechts wählst du die Schamanin " \
		+ "und siehst ihre Gaben.\n\n"
	for band in range(BANDS.size()):
		t += "[b]%s[/b]\n" % String(BANDS[band][0])
		for n in NODES:
			if int(n["kind"]) != Kind.BUILDING or band_of_row(int(n["row"])) != band:
				continue
			var line: String = building_name(n["id"])
			var req: String = requirement_text(n["id"])
			if req != "":
				line += " (braucht %s)" % req
			var made: Array[String] = []
			for p in NODES:
				if p.get("from", &"") == n["id"]:
					made.append(String(p["label"]).replace("-\n", "").replace("\n", " "))
			if not made.is_empty():
				line += ": " + ", ".join(made)
			if n["id"] == &"animal_farm":
				line += ". " + hunt_note()
			t += "   " + line + "\n"
		t += "\n"
	return t


# --- Drawing -------------------------------------------------------------------------

## The drawn tree inside the scroll container; asks its TechTree for the marks.
class Canvas extends Control:
	var tree: TechTree = null
	var _textures: Dictionary = {}

	func _ready() -> void:
		custom_minimum_size = Vector2(TechTree.LEFT + TechTree.CELL_W * TechTree.COLUMNS,
			TechTree.TOP + TechTree.CELL_H * TechTree.ROWS + 6.0)
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = " "   # turns tooltips on; the text comes from _get_tooltip
		for n in TechTree.NODES:
			var path: String = TechTree.image_path_of(n)
			if path != "":
				_textures[n["id"]] = load(path)

	## Box of a node in canvas coordinates.
	static func node_rect(n: Dictionary) -> Rect2:
		var building: bool = int(n["kind"]) == TechTree.Kind.BUILDING
		var w: float = TechTree.BOX_W if building else TechTree.PROD_W
		var h: float = TechTree.BOX_H if building else TechTree.PROD_H
		var cx: float = TechTree.LEFT + (float(n["col"]) + 0.5) * TechTree.CELL_W
		if not building:
			cx += 5.0   # room for the bracket on the left
		var y: float = TechTree.TOP + float(n["row"]) * TechTree.CELL_H + (TechTree.CELL_H - 10.0 - h) * 0.5
		return Rect2(cx - w * 0.5, y, w, h)

	func _get_tooltip(at_position: Vector2) -> String:
		for n in TechTree.NODES:
			if node_rect(n).has_point(at_position):
				return TechTree.node_tooltip(n, tree.selected_shaman() if tree != null else &"")
		return ""

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		_draw_bands(font)
		_draw_legend(font)
		var marks: Dictionary = {}
		if tree != null and tree.selected_shaman() != &"":
			marks = TechTree.shaman_marks(tree.selected_shaman())
		_draw_brackets()
		_draw_edges(font)
		for n in TechTree.NODES:
			_draw_node(n, font, marks.get(n["id"], null))

	func _draw_bands(font: Font) -> void:
		for i in range(TechTree.BANDS.size()):
			var band: Array = TechTree.BANDS[i]
			var y0: float = TechTree.TOP + float(band[1]) * TechTree.CELL_H - 4.0
			var y1: float = TechTree.TOP + float(band[2]) * TechTree.CELL_H - 6.0
			var shade: Color = Color(1, 1, 1, 0.035) if i % 2 == 0 else Color(1, 1, 1, 0.0)
			draw_rect(Rect2(0, y0, size.x, y1 - y0), shade)
			draw_line(Vector2(0, y0), Vector2(size.x, y0), Color(UiTheme.GOLD_DARK, 0.6), 1.0)
			var title: String = String(band[0])
			var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			# Rotated, reading upwards along the left margin, centred in the band.
			draw_set_transform(Vector2(16, (y0 + y1) * 0.5 + tw * 0.5), -PI * 0.5, Vector2.ONE)
			draw_string(font, Vector2.ZERO, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.TEXT_DIM)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_legend(font: Font) -> void:
		var x: float = TechTree.LEFT + 4.0
		var y: float = 18.0
		for k in range(TechTree.KIND_NAMES.size()):
			var label: String = TechTree.KIND_NAMES[k]
			if k == TechTree.Kind.SPELL:
				label = "Zauber (wird freigeschaltet)"
			draw_rect(Rect2(x, y - 10.0, 12, 12), Color(0.12, 0.08, 0.04))
			draw_rect(Rect2(x, y - 10.0, 12, 12), TechTree.KIND_COLORS[k], false, 2.0)
			draw_string(font, Vector2(x + 17.0, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.TEXT)
			x += 17.0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
		draw_line(Vector2(x, y - 4.0), Vector2(x + 22.0, y - 4.0), TechTree.EDGE_COLOR, 2.0)
		_arrow_right(Vector2(x + 26.0, y - 4.0))
		draw_string(font, Vector2(x + 32.0, y), "braucht fertiges Gebäude", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			UiTheme.TEXT)

	## Products hang below their building: a line down the left side with a tick into each.
	func _draw_brackets() -> void:
		for b in TechTree.NODES:
			if int(b["kind"]) != TechTree.Kind.BUILDING:
				continue
			var br: Rect2 = node_rect(b)
			var x: float = TechTree.LEFT + float(b["col"]) * TechTree.CELL_W + 13.0
			var last_y: float = -1.0
			for p in TechTree.NODES:
				if p.get("from", &"") != b["id"]:
					continue
				var pr: Rect2 = node_rect(p)
				var py: float = pr.position.y + pr.size.y * 0.5
				draw_line(Vector2(x, py), Vector2(pr.position.x, py), TechTree.BRACKET_COLOR, 2.0)
				last_y = maxf(last_y, py)
			if last_y > 0.0:
				draw_line(Vector2(x, br.end.y), Vector2(x, last_y), TechTree.BRACKET_COLOR, 2.0)

	## Prerequisite arrows: out of the parent's right side into the gutter, down to the
	## gap above the child, across and down into it.
	func _draw_edges(font: Font) -> void:
		for c in TechTree.NODES:
			if int(c["kind"]) != TechTree.Kind.BUILDING:
				continue
			var parents: Array = TechTree.parents_of(c["id"])
			if parents.is_empty():
				continue
			var cr: Rect2 = node_rect(c)
			var cx: float = cr.position.x + cr.size.x * 0.5
			var gap_y: float = cr.position.y - 5.0
			for pid in parents:
				var p: Dictionary = TechTree.node_by_id(pid)
				if p.is_empty():
					continue
				var pr: Rect2 = node_rect(p)
				var py: float = pr.position.y + pr.size.y * 0.5
				var gx: float = TechTree.LEFT + (float(p["col"]) + 1.0) * TechTree.CELL_W
				draw_polyline(PackedVector2Array([Vector2(pr.end.x, py), Vector2(gx, py), Vector2(gx, gap_y),
					Vector2(cx, gap_y), Vector2(cx, cr.position.y - 4.0)]), TechTree.EDGE_COLOR, 2.0)
			_arrow_down(Vector2(cx, cr.position.y))
			if parents.size() > 1:
				var tw: float = font.get_string_size("oder", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				var at: Vector2 = Vector2(cx + 6.0, gap_y - 3.0)
				draw_rect(Rect2(at.x - 2.0, at.y - 10.0, tw + 4.0, 12.0), Color(0.12, 0.08, 0.04, 0.9))
				draw_string(font, at, "oder", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, TechTree.EDGE_COLOR)

	func _arrow_down(tip: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -7), tip + Vector2(5, -7)]),
			TechTree.EDGE_COLOR)

	func _arrow_right(tip: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -5), tip + Vector2(-7, 5)]),
			TechTree.EDGE_COLOR)

	func _draw_node(n: Dictionary, font: Font, mark: Variant) -> void:
		var r: Rect2 = node_rect(n)
		var kind: int = int(n["kind"])
		var building: bool = kind == TechTree.Kind.BUILDING
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = UiTheme.BROWN_MID if building else Color(0.20, 0.14, 0.08)
		box.border_color = TechTree.KIND_COLORS[kind]
		box.set_border_width_all(2)
		box.set_corner_radius_all(4)
		if mark != null:
			box.border_color = TechTree.MARK_COLOR
			box.set_border_width_all(3)
			box.shadow_color = Color(TechTree.MARK_COLOR, 0.55)
			box.shadow_size = 6
		draw_style_box(box, r)
		# The label sits at the bottom; the picture takes what is left above it.
		var lines: PackedStringArray = String(n["label"]).split("\n")
		var fs: int = 12 if building else 11
		var text_h: float = float(lines.size()) * float(fs + 1)
		var icon: float = minf(44.0 if building else 38.0, r.size.y - text_h - 8.0)
		var tex: Texture2D = _textures.get(n["id"], null)
		if tex != null:
			# The handbook pictures have a wide transparent margin: show the middle.
			var ts: Vector2 = tex.get_size()
			var src: Rect2 = Rect2(ts * TechTree.IMAGE_CROP, ts * (1.0 - 2.0 * TechTree.IMAGE_CROP))
			draw_texture_rect_region(tex, Rect2(r.position.x + (r.size.x - icon) * 0.5, r.position.y + 3.0,
				icon, icon), src)
		var y: float = r.end.y - text_h + float(fs) - 3.0
		for line in lines:
			var size_now: int = fs
			while size_now > 8 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_now).x > r.size.x - 4.0:
				size_now -= 1
			draw_string(font, Vector2(r.position.x, y), line, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size_now,
				UiTheme.GOLD_BRIGHT if building else UiTheme.TEXT)
			y += float(fs) + 1.0
		if mark != null:
			var badge: String = String(mark)
			var bw: float = font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
			var at: Rect2 = Rect2(r.end.x - bw + 4.0, r.position.y - 7.0, bw, 15.0)
			var bb: StyleBoxFlat = StyleBoxFlat.new()
			bb.bg_color = Color(0.20, 0.36, 0.14)
			bb.border_color = TechTree.MARK_COLOR
			bb.set_border_width_all(1)
			bb.set_corner_radius_all(6)
			draw_style_box(bb, at)
			draw_string(font, Vector2(at.position.x, at.position.y + 12.0), badge, HORIZONTAL_ALIGNMENT_CENTER,
				at.size.x, 11, Color(0.92, 1.0, 0.86))
