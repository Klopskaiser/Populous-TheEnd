class_name Handbook extends Control

## Ingame-Handbuch (Nutzervorgabe 2026-12-06): erklaert das Spiel allgemein, die
## Gebaeude, die Einheiten und die Zauber. Erreichbar aus dem Hauptmenue und aus dem
## Pausenmenue; ein Overlay ueber allem, das auch bei pausiertem Spiel laeuft.
##
## Alle Zahlen (Holz, Mana, Ladungen, Reichweiten, Leben, Ausbildungszeiten) kommen
## live aus Balance bzw. den Registern der Seitenleiste (Sidebar.default_build_entries,
## default_spell_entries, Spell.create_player_set) — das Handbuch veraltet also nicht,
## wenn sich Werte aendern. Nur die Beschreibungstexte sind von Hand geschrieben.
##
## Bilder (2026-12-12, Nutzervorgabe): Gebaeude, Einheiten und einige Zauber zeigen
## links neben dem Text ein Bild in 3/4-Ansicht — 3D-Modelle bzw. das Sprite in
## Stammesfarbe. Die PNGs liegen in IMAGE_DIR und werden mit
## tests/render_handbook_images.gd erzeugt (nach Modell- oder Sprite-Aenderungen neu).
## Fehlt ein Bild, steht der Eintrag wie frueher ohne.
##
## Nutzervorgabe 2026-12-12: Bilder der Effekte von Vulkan, Blitz, Feuerregen und dem
## gruenen Kreis des Baumwachstums (auf einer echten Karte gerendert), und ein eigener
## Reiter "Gelaende" mit den Bodenarten, den vier Baumarten und der Bodendeko (Inhalt
## nach docs/game_spec.md §3 "Bodendeko" und §5 "Palme und groessere Baeume").
##
## Nutzervorgabe 2026-12-25: jeder Zauber hat ein Bild, die Schamanin ein Fragezeichen (sie ist
## immer eine der sechs darunter), und ein eigener Reiter "Tiere" beschreibt Rehe, Affen,
## Plagetiere und die Jagd (docs/game_spec.md §4 "Tiere").

signal closed

## "Technologiebaum" (Nutzervorgabe 2026-12-21) shows the drawn TechTree instead of the text.
const TAB_TITLES: Array[String] = ["Spiel", "Gelände", "Gebäude", "Einheiten", "Tiere", "Zauber",
	"Technologiebaum", "Steuerung"]
const TECH_TREE_TAB: int = 6
const IMAGE_DIR: String = "res://assets/handbook/"
## Shown size of an entry's picture (the files are 256 px).
const IMAGE_SIZE: int = 140
## Picture per spell id (the golem spells show their golemin).
const SPELL_IMAGES: Dictionary = {
	&"fireball": &"spell_fireball", &"swarm": &"spell_swarm", &"tornado": &"spell_tornado",
	&"supertornado": &"spell_supertornado", &"volcano": &"spell_volcano",
	&"lightning": &"spell_lightning", &"firestorm": &"spell_firestorm",
	&"tree_growth": &"spell_tree_growth", &"golem": &"golem",
	&"demon_golem": &"demon_golem", &"genesis_golem": &"genesis_golem", &"angel_golem": &"angel_golem",
	&"god_vision": &"spell_god_vision", &"landbridge": &"spell_landbridge",
	&"earthquake": &"spell_earthquake", &"flatten": &"spell_flatten", &"sink": &"spell_sink",
	&"hypnosis": &"spell_hypnosis", &"stampede": &"spell_stampede",
}

var _text: RichTextLabel = null
var _tree: TechTree = null
var _tab_buttons: Array[Button] = []
var _active: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box: PanelContainer = PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiTheme.panel_style())
	box.custom_minimum_size = Vector2(1080, 780)
	center.add_child(box)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)

	var title: Label = Label.new()
	title.text = "Handbuch"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	for i in range(TAB_TITLES.size()):
		var b: Button = Button.new()
		b.text = TAB_TITLES[i]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(b)
		var idx: int = i
		b.pressed.connect(func() -> void: show_tab(idx))
		tabs.add_child(b)
		_tab_buttons.append(b)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = true
	_text.selection_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("default_color", UiTheme.TEXT)
	vb.add_child(_text)

	_tree = TechTree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.visible = false
	vb.add_child(_tree)

	var close: Button = Button.new()
	close.text = "Schließen"
	UiTheme.style_button(close)
	close.pressed.connect(close_handbook)
	vb.add_child(close)


func open(tab: int = -1) -> void:
	visible = true
	show_tab(_active if tab < 0 else tab)


func close_handbook() -> void:
	visible = false
	closed.emit()


func show_tab(index: int) -> void:
	_active = clampi(index, 0, TAB_TITLES.size() - 1)
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].button_pressed = i == _active
	if _tree != null:
		_tree.visible = _active == TECH_TREE_TAB
	if _text != null:
		_text.visible = _active != TECH_TREE_TAB
		_text.text = page_text(_active)
		_text.scroll_to_line(0)


## Esc closes the handbook first (before the pause menu sees it).
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_handbook()
		get_viewport().set_input_as_handled()


# --- Pages (static, headless-testable) -------------------------------------------

static func page_text(index: int) -> String:
	match index:
		0:
			return game_page()
		1:
			return terrain_page()
		2:
			return buildings_page()
		3:
			return units_page()
		4:
			return animals_page()
		5:
			return spells_page()
		6:
			return TechTree.page_text()
		7:
			return controls_page()
	return ""


static func _h(title: String) -> String:
	return "[font_size=18][color=#f2d27a][b]%s[/b][/color][/font_size]\n" % title


## One entry: name, grey facts, text; with `image` (a file name in IMAGE_DIR without
## .png) the picture stands left of it in a two-column table.
static func _entry(name: String, facts: String, text: String, image: StringName = &"") -> String:
	var out: String = "[color=#f2d27a][b]%s[/b][/color]" % name
	if facts != "":
		out += "   [color=#a8a39a]%s[/color]" % facts
	out += "\n" + text
	var tag: String = image_tag(image)
	if tag == "":
		return out + "\n\n"
	return "[table=2][cell padding=0,2,16,10]%s[/cell][cell expand=1 padding=0,2,0,10]%s[/cell][/table]\n" \
		% [tag, out]


## Path of an entry picture, or "" when there is none.
static func image_path(image: StringName) -> String:
	if image == &"":
		return ""
	var path: String = IMAGE_DIR + String(image) + ".png"
	return path if ResourceLoader.exists(path) else ""


## BBCode of an entry picture, or "".
static func image_tag(image: StringName) -> String:
	var path: String = image_path(image)
	if path == "":
		return ""
	return "[img=%dx%d]%s[/img]" % [IMAGE_SIZE, IMAGE_SIZE, path]


## The rules both steam tanks share (handbook entry). Shortened 2026-12-21 (user spec):
## no attack-order details, no regen numbers, nothing it cannot do.
static func tank_text(weapon: String) -> String:
	return weapon + (" Fährt und schießt zugleich; die %d Techniker sitzen geschützt im Inneren. " \
		+ "Feuerkrieger machen halben Schaden, Bolzen verursachen %d Schaden. Katapultsteine, Kanonenkugeln und Feuerrammen " \
		+ "kosten je eine von drei Schadensstufen; bei 0 Leben explodiert er mit der Besatzung. " \
		+ "Repariert sich außerhalb des Kampfes selbst. Überfährt Fußvolk, macht doppelten Schaden an " \
		+ "Goleminnen und fährt durch Bäume und über flache Hänge. Gebaut in der " \
		+ "Dampfmaschinenhalle.") % [Balance.STEAM_TANK_CREW, Balance.FLAK_BOLT_VEHICLE_DAMAGE]


## "doppelt so schnell" / "3-mal so schnell".
static func _times(factor: float) -> String:
	return "doppelt so schnell" if is_equal_approx(factor, 2.0) else "%s-mal so schnell" % _num(factor)


static func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return String.num(v, 1).replace(".", ",")


## Like _num, with two decimals (0,75 s).
static func _num2(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return _num(v)
	return String.num(v, 2).replace(".", ",")


static func game_page() -> String:
	var t: String = _h("Ziel")
	t += "Du führst einen Stamm mit seiner Schamanin. Im Skirmish kämpfst du gegen KI-Stämme: " \
		+ "besiegt ist ein Stamm, der keine Anhänger mehr hat (Fahrzeuge und Goleminnen zählen dabei nicht). " \
		+ "In der Kampagne hat jede Mission ihre eigenen Ziele. " \
		+ "In den Überleben-Szenarien hältst du eine kleine Basis gegen Wellen von Gegnern.\n\n"
	t += _h("Bevölkerung")
	t += "Braves entstehen in Hütten — aber nur, wenn Braves in der Hütte wohnen (Besatzung). " \
		+ "Je mehr Besatzung, desto schneller. Hütten bauen sich mit der Zeit von selbst in %d Stufen aus " \
		% Balance.HUT_MAX_UPGRADE_STAGE \
		+ "(die Besatzung holt das Holz dafür). Der Wachstumsregler bestimmt, ob Hütten leer, minimal oder voll besetzt werden. " \
		+ "Ein Stamm hat höchstens %d Einheiten.\n\n" % Balance.TRIBE_MAX_UNITS
	t += _h("Holz")
	t += "Holz ist der wichtigste Rohstoff: das Sägewerk macht daraus Bretter, die Tierzucht Fleisch. Braves fällen Bäume und tragen das Holz " \
		+ "zur Baustelle, zur Werkstatt oder in eine Holzstation, höchstens %d Holz je Gang; " \
		% Brave.CARRY_CAPACITY \
		+ "sie gehen erst los, wenn die Ladung voll ist oder nicht mehr gebraucht wird. " \
		+ "Ein Baum wächst in %d Stufen " \
		% Balance.TREE_YIELDS.size() \
		+ "(etwa %s s je Stufe): der Setzling bringt nichts, jede weitere Stufe ein Holz mehr. " \
		% _num(Balance.TREE_GROWTH_TIME) \
		+ "Wälder vermehren sich von selbst: je dichter (aber nicht zu dicht), desto schneller. " \
		+ "Die Försterei pflanzt neue Bäume. Welche Baumart wo wächst, steht im Reiter „Gelände“.\n\n"
	t += _h("Mana und Zauber")
	t += "Mana entsteht aus deiner Bevölkerung (bis 100 Anhänger zählt jeder voll, darüber etwa ein Viertel, ab 500 noch weniger). " \
		+ "Abzüglich Unterhalt (Försterei, Ausbildung, Ritualkammer, Goleminnen) lädt es gleichzeitig " \
		+ "alle eingeschalteten Zauber, die noch nicht voll sind. Ein Rechtsklick auf " \
		+ "einen Zauber schaltet sein Aufladen ein oder aus. Mana, das niemand aufnimmt, verfällt.\n" \
		+ "Nur die Schamanin zaubert. Liegt das Ziel außerhalb ihrer Reichweite, läuft sie erst hin. " \
		+ "Stirbt sie, kehrt sie nach kurzer Zeit am Reinkarnationsplatz zurück — solange der Stamm noch " \
		+ "Anhänger hat. Wer eine gegnerische Schamanin tötet, bekommt %d %% der Mana, die ihr Stamm in " \
		% roundi(Balance.SHAMAN_KILL_MANA_MINUTE_SHARE * 100.0) + "einer Minute erzeugt.\n" \
		+ "Jede Schamanin ist eine von sechs mit eigenen Gaben (Reiter „Einheiten“): im Skirmish gewählt " \
		+ "oder bei „Zufällig“ ausgelost, in der Kampagne von der Mission bestimmt.\n\n"
	t += _h("Kampf")
	t += "Nahkämpfer schlagen, treten und schubsen; Feuerkrieger und Katapulte schießen. " \
		+ "Verletzte Einheiten heilen sich nach einer Weile ohne Kampf selbst. " \
		+ "Panik (Insektenschwarm, Brand), Rollen und Schleudern machen eine Einheit kurz unsteuerbar. " \
		+ "Wasser ist tödlich: wer hineinfällt oder hineinrollt, ertrinkt.\n" \
		+ "Prediger bekehren Gegner zum eigenen Stamm; eine kämpfende gegnerische Schamanin in der Nähe " \
		+ "unterbricht ihre Predigt.\n\n"
	t += _h("Nebel des Krieges")
	t += ("Im Skirmish und in der Kampagne siehst du nur, was deine Einheiten und Gebäude sehen: Fußeinheiten " \
		+ "%s m weit, die Schamanin und ein Wachturm %s m, Gebäude %s m um sich herum. Was du einmal gesehen hast, " \
		+ "bleibt abgedunkelt bekannt, auch feindliche Gebäude; feindliche Einheiten siehst du nur, solange " \
		+ "jemand hinsieht.\n\n") % [_num(Balance.FOG_SIGHT_UNIT), _num(Balance.FOG_SIGHT_SHAMAN),
			_num(Balance.FOG_SIGHT_BUILDING_MARGIN)]
	t += _h("Gebäude, Schaden und Reparatur")
	t += "Gebaut wird mit Holz, das Braves anliefern. Beschädigte Gebäude haben Zerstörungsstufen: " \
		+ "ab der ersten Stufe produzieren sie nichts mehr, bis Arbeiter sie reparieren (Rechtsklick). " \
		+ "Nahkämpfer können in feindliche Gebäude eindringen und sie von innen abreißen.\n\n"
	t += _h("Spielstand")
	t += "F5 speichert schnell, F8 lädt den Schnellspielstand. Gespeicherte Partien lassen sich " \
		+ "im Hauptmenü unter „Spielstand laden“ fortsetzen."
	return t


## Ground types, tree types and decoration (user spec 2026-12-12). Facts from
## docs/game_spec.md §3 "Bodendeko" / §5 "Palme und groessere Baeume", values live from
## TerrainData and Balance.
static func terrain_page() -> String:
	var sand_top: float = TerrainData.GRASS_MIN - TerrainData.SEA_LEVEL
	var grass_top: float = TerrainData.GRASS_MAX - TerrainData.SEA_LEVEL
	var t: String = _h("Die Welt")
	t += "Die Welt ist eine runde Scheibe im All; dahinter ist Leere. Zauber heben und senken das Gelände " \
		+ "(Landbrücke, Erdbeben, Vulkan, Einebnen, Absenken), machen die Scheibe aber nicht größer. " \
		+ "Ob Sand, Gras oder Fels, ergibt sich aus der Höhe über dem Wasser.\n\n"
	t += _h("Geländearten")
	t += _entry("Wasser", "unter der Wasserlinie",
		"Einheiten kommen nicht hinein: wer hineinfällt oder hineinrollt, ertrinkt. Luftschiffe fliegen " \
		+ "darüber, Goleminnen waten ab %s m Größe hindurch." % _num(Balance.GOLEM_WATER_WALK_HEIGHT),
		&"terrain_water")
	t += _entry("Sand", "bis %s m über dem Wasser" % _num(sand_top),
		"Der Strand. Hier wachsen die Palmen: beim Kartenstart ist ein wilder Baum auf Sand zu %d %% eine " \
		% roundi(Balance.TREE_PALM_SHARE * 100.0) \
		+ "Palme, sonst ein Nadelbaum, dazu stehen kleine Palmengruppen am Strand. Die Dünen sind nur Schattierung.",
		&"terrain_sand")
	t += _entry("Gras", "%s bis %s m über dem Wasser" % [_num(sand_top), _num(grass_top)],
		"Die Wiese, der Heimatboden von Laubbaum und Bambus. Grasbüschel stehen in Flecken darauf.",
		&"terrain_grass")
	t += _entry("Fels", "ab %s m über dem Wasser" % _num(grass_top),
		"Das Hochland über dem Grasband. Wilde Bäume sind hier beim Kartenstart immer Nadelbäume; " \
		+ "Feldsteine liegen hier und an Hängen besonders dicht.", &"terrain_rock")
	t += _entry("Verbrannter Boden", "nach Lava",
		("Wo Lava läuft — vom Vulkan, vom Erdbeben, aus den Lavapfützen des Katapults —, verbrennt der Boden. " \
		+ "Etwa %d s lang wird dort nichts gebaut und nichts wächst, auch stehende Bäume nicht; nach %d s ist " \
		+ "der Boden ganz erholt. Gebäude, die schon stehen, bleiben stehen.") % [
			roundi(Balance.SCORCH_RECOVER_TIME * (1.0 - Balance.SCORCH_BLOCK_LEVEL)),
			roundi(Balance.SCORCH_RECOVER_TIME)], &"terrain_scorched")
	t += _entry("Hänge", "",
		"Steigt der Boden auf einem Meter um mehr als %s m, ist er zu steil zum Gehen; die Wege führen " \
		% _num(TerrainData.MAX_SLOPE) + "dann außen herum.", &"terrain_slope")
	t += _entry("Bodendeko", "nur zum Ansehen",
		"Grasbüschel, Pilze, Feldsteine und Dünen sind Schmuck: sie halten niemanden auf und verändern " \
		+ "das Gelände nicht. Auf verbranntem Boden zieht sich das Gras zurück und " \
		+ "wächst mit dem Boden wieder nach.", &"terrain_decor")
	t += _h("Wetter")
	t += "In manchen Missionen und, wenn im Menü eingeschaltet, im Skirmish. Es wirkt auf alle Stämme gleich " \
		+ "und kündigt sich mit einer Meldung an. Bei „Wechselhaft“ kann es im Skirmish länger sonnig bleiben. " \
		+ Weather.skirmish_forecast() + "\n\n"
	t += _entry("Neblig", "", Weather.effect_text(Weather.Kind.FOG) + " für Einheiten, Türme und Gebäude. " \
		+ "Einheiten greifen von sich aus nur an, was dein Stamm sieht.", &"weather_fog")
	t += _entry("Regen", "", Weather.effect_text(Weather.Kind.RAIN) + ". Schaden in ganzen " \
		+ "Zerstörungsstufen bleibt gleich.", &"weather_rain")
	t += _entry("Sturm", "", ("Nebel und Regen zugleich, nur ohne den Vorteil für die Bäume. " \
		+ "Alle %d bis %d s schlägt an zufälliger Stelle ein Blitz ein. Er wirkt wie der Zauber Blitz, " \
		+ "trifft aber jeden Stamm, auch deinen.") % [
			int(Balance.WEATHER_STRIKE_MIN), int(Balance.WEATHER_STRIKE_MAX)], &"weather_storm")
	t += _h("Bäume")
	t += "Bäume liefern das Holz. Sie wachsen in Stufen (etwa %s s je Stufe): der Setzling bringt nichts, " \
		% _num(Balance.TREE_GROWTH_TIME) \
		+ "jede weitere Stufe ein Holz mehr. Jede Art hat einen Heimatboden; dort wächst und vermehrt sie " \
		+ "sich am besten. Die Försterei pflanzt nur Nadelbäume.\n\n"
	t += _entry("Nadelbaum", _tree_facts(TreeResource.TreeType.STANDARD),
		"Fichte oder Kiefer, der Unterschied ist nur das Aussehen. Der gewöhnliche Baum, wächst auf " \
		+ "jedem Boden gleich schnell.", &"tree_standard")
	var leaf: Dictionary = Balance.TREE_TYPE_PARAMS[TreeResource.TreeType.LEAF]
	t += _entry("Laubbaum", _tree_facts(TreeResource.TreeType.LEAF),
		"Linde oder Birke, auch hier nur ein anderes Aussehen. Auf Gras wächst er %s-mal so schnell wie der Nadelbaum und vermehrt sich schneller, abseits davon " \
		% _factor(float(leaf.growth_home)) + "nur %s-mal so schnell." % _factor(float(leaf.growth_off)),
		&"tree_leaf")
	var bamboo: Dictionary = Balance.TREE_TYPE_PARAMS[TreeResource.TreeType.BAMBOO]
	t += _entry("Bambus", _tree_facts(TreeResource.TreeType.BAMBOO),
		"Grün oder als Goldrohrbambus, das ist nur ein anderes Aussehen. Wächst nur auf Gras. Er steht dichter als die anderen Bäume und vermehrt sich %s-mal so schnell; " \
		% _factor(float(bamboo.repro_home)) + "ein dichter Bambushain verdrängt andere Bäume.",
		&"tree_bamboo")
	var palm: Dictionary = Balance.TREE_TYPE_PARAMS[TreeResource.TreeType.PALM]
	t += _entry("Palme", _tree_facts(TreeResource.TreeType.PALM),
		"Kokospalme oder Fächerpalme, das ist nur ein anderes Aussehen. Wächst nur auf Sand, dort %s-mal so schnell wie der Nadelbaum. Abseits vom Sand wächst sie nicht " \
		% _factor(float(palm.growth_home)) + "weiter und sprosst nicht.", &"tree_palm")
	t += _entry("Dornbusch", _tree_facts(TreeResource.TreeType.THORN),
		"In der Kampagne und auf manchen Karten. Ein Dickicht, durch das niemand kommt und auf dem " \
		+ "nichts gebaut werden kann. Er wächst nicht und sprosst nicht. Braves roden ihn wie " \
		+ "einen Baum, Feuer brennt ihn nieder; danach ist der Weg frei. Eine Feuerramme brennt mit " \
		+ "Rechtsklick auf einen Busch eine Bresche hinein.", &"tree_thorn")
	t += _entry("Magische Dornen", "kein Holz",
		("Nur in der Kampagne: dunkler und höher als der Dornbusch, mit violett leuchtenden Ranken. " \
		+ "Niemand kann sie roden, und Feuerball, Blitz, Lava, Wirbelsturm und Bolzen schaden ihnen nicht. Nur " \
		+ "die Flamme einer Feuerramme brennt sie nieder, %d Flammenstöße je Busch: Ramme auswählen, " \
		+ "Rechtsklick auf einen Busch. Sie brennt danach alle Büsche im Umkreis von %s m weg.") % [
			int(Balance.TREE_TYPE_PARAMS[TreeResource.TreeType.MAGIC_THORN].max_stage) + 1,
			_num(Balance.FIRERAM_THORN_CLEAR_RADIUS)], &"tree_magic_thorn")
	t += _entry("Farn", "%s, nur ausgewachsen" % _tree_facts(TreeResource.TreeType.FERN),
		("Unterwuchs, wächst auf Gras und Fels, nur nicht auf Sand, und doppelt so schnell wie der Nadelbaum. Auf freien " \
		+ "Flächen breitet er sich auch doppelt so schnell aus, neben anderen Bäumen nur halb so gut. " \
		+ "In den Farngebieten einer Karte keimt er ab und zu auch von selbst, ohne einen Farn in der Nähe. " \
		+ "Es gibt zwei Arten, die sich nur im Aussehen unterscheiden. " \
		+ "Junger Farn gibt kein Holz und wird bei Fällaufträgen stehen gelassen; wer dort baut, räumt " \
		+ "ihn weg. Er hält niemanden auf. Feuer, Stürme und Bolzen vernichten ihn."), &"tree_fern")
	return t


## A growth factor with up to two decimals (0,75), German comma.
static func _factor(v: float) -> String:
	return _num(v) if is_equal_approx(v, roundf(v)) else String.num(v, 2).replace(".", ",")


## "bis 4 Holz" from the type's highest stage.
static func _tree_facts(type: int) -> String:
	var top: int = int(Balance.TREE_TYPE_PARAMS[type].max_stage)
	return "bis %d Holz" % int(Balance.TREE_TYPE_PARAMS[type].get("yields", Balance.TREE_YIELDS)[top])


## Hunted meat in one sentence (user spec 2026-12-21, plans/10p stage 4).
static func hunt_meat_text(where: String = "hierher") -> String:
	return "Braves bringen erlegte Tiere %s " % where + ("(ohne Platz zur nächsten Hütte): jedes Tier gibt " \
		+ "sofort %d Leuten in den Hütten, die kein Zuchtfleisch haben, %s s lang +%d %% Nachwuchs. " \
		+ "Sind schon alle versorgt, setzt es den ältesten Jagdbonus wieder auf %s s; es verfällt nur, wenn " \
		+ "Zuchtfleisch alle versorgt.") % [
			Balance.MEAT_BUFF_PEOPLE, _num(Balance.MEAT_BUFF_TIME),
			int(round(Balance.HUNT_MEAT_BONUS * 100.0)), _num(Balance.MEAT_BUFF_TIME)]


## Hand-written descriptions per build-menu id (values come from Balance).
static func _building_text(id: StringName) -> String:
	match id:
		&"hut":
			return "Wohnraum und Quelle neuer Braves. Produziert nur mit Besatzung. " \
				+ "Ausbaustufen bringen mehr Plätze (%s) und mehr Besatzung (%s)." % [
					"/".join(Balance.HUT_CAPACITY_PER_STAGE.map(func(v: int) -> String: return str(v))),
					"/".join(Balance.HUT_CREW_PER_STAGE.map(func(v: int) -> String: return str(v)))]
		&"warrior_camp":
			return "Bildet Braves in %s s zu Kriegern aus." % _num(Balance.WARRIOR_CAMP_TRAINING_TIME)
		&"firewarrior_camp":
			return "Bildet Braves in %s s zu Feuerkriegern aus." % _num(Balance.FIREWARRIOR_CAMP_TRAINING_TIME)
		&"temple":
			return "Bildet Braves in %s s zu Predigern aus." % _num(Balance.TEMPLE_TRAINING_TIME)
		&"training_hall":
			return "Bildet Braves in %s s zu Technikern aus." % _num(Balance.TRAINING_HALL_TRAINING_TIME)
		&"forester":
			return ("Bis zu %d Arbeiter pflanzen Setzlinge in der Umgebung. Kostet Mana-Unterhalt je Arbeiter; " \
				+ "reicht das Mana nicht für alle, teilen es sich die Förstereien gleichmäßig. " \
				+ "Baubar, solange eine fertige Kaserne steht. Ohne fertige Försterei lädt der Zauber " \
				+ "Stampede nicht.") % Forester.WORKER_SLOTS
		&"workshop":
			return "Arbeiter bauen hier Katapulte und Feuerrammen aus angeliefertem Holz — " \
				+ "welche, legen die Fertigungsschalter in der Werkstatt fest (gelten für alle Werkstätten; beide an: im Wechsel)."
		&"fireram_workshop":
			return "Ausgemustert: wird nicht mehr gebaut. Bestehende Werkstätten bauen weiter Feuerrammen."
		&"airship_wharf":
			return "Nur Techniker arbeiten hier; sie fällen auch selbst Holz dafür. Sie bauen " \
				+ "Luftschiffe und den Bolzenwerfer Ausf. A (Fertigungsschalter wie bei der Werkstatt). " \
				+ "Baubar, solange eine fertige Ausbildungshalle steht."
		&"watchtower":
			return "%d Plätze für Kampfeinheiten oder die Schamanin (keine Braves). Wer darin steht, " \
				% Watchtower.CREW_CAPACITY \
				+ "schießt, predigt oder zaubert mit +%s m Reichweite und ist vor jedem Schaden geschützt." \
				% _num(Watchtower.TOWER_RANGE_BONUS) \
				+ " Solange er besetzt ist, kann keine gegnerische " \
				+ "Schamanin auf ein Ziel in %s m Umkreis zaubern." % _num(Watchtower.SPELL_WARD_RADIUS) \
				+ " Die Besatzung bleibt in der ersten Zerstörungsstufe im Turm, in der zweiten fliegt " \
				+ "sie hinaus; dringen Feinde im Nahkampf ein, sofort." \
				+ " Baubar, solange ein fertiger Tempel oder Feuertempel steht."
		&"wood_depot":
			return "Kleines Lager für %d Holz oder Bretter (gemischt) — kurze Wege beim Bauen." \
				% WoodDepot.CAPACITY
		&"sawmill":
			return ("Eine Dampfmaschine treibt eine Gattersäge: bis zu %d Braves sägen aus je %d Holz " \
				+ "ein Brett (%s Arbeitersekunden; mit %d Arbeitern %s s). Die Arbeiter holen das Holz " \
				+ "selbst an den Eingang. Fertige Bretter kommen ins Lager (höchstens %d); ist es voll, " \
				+ "trägt ein Arbeiter es ganz leer: zum Sammelpunkt, sonst zum nächsten Holzstapel oder " \
				+ "zur Holzstation in der Nähe, sonst vor den Eingang. Braves, die per Rechtsklick auf " \
				+ "ein Sägewerk mit Brettern geschickt werden und keinen freien Arbeitsplatz bekommen, " \
				+ "tragen ebenso. Der Schalter „Sägen an/aus“ hält " \
				+ "die Säge an. Baubar, solange eine fertige Ausbildungshalle steht. Ohne fertiges Sägewerk " \
				+ "lädt der Zauber Baumwachstum nicht.") % [Balance.SAWMILL_WORKER_SLOTS,
					Balance.SAWMILL_WOOD_PER_BOARD, _num(Balance.SAWMILL_WORK_PER_BOARD),
					Balance.SAWMILL_WORKER_SLOTS,
					_num(Balance.SAWMILL_WORK_PER_BOARD / float(Balance.SAWMILL_WORKER_SLOTS)),
					Balance.SAWMILL_BOARD_STORAGE]
		&"reinforced_watchtower":
			return ("Wird aus Brettern gebaut und repariert. %d Lebenspunkte (der Wachturm " \
				+ "%d), %d Plätze, %s m Sicht und ein Zauberbann von %s m. Auf der drehbaren " \
				+ "Plattform steht ein Bolzenwerfer: Die ersten beiden der Besatzung bedienen ihn und " \
				+ "tun sonst nichts; einer allein schießt und lädt halb so schnell. Er schießt so schnell wie der Bolzenwerfer Ausf. B, %s m weit nach " \
				+ "allen Seiten und steil nach unten bis an den Turmfuß. Schlägt ein Bolzen steil auf, " \
				+ "gleitet er nicht weiter, sondern macht im Umkreis von %s m %d Schaden und stößt oder " \
				+ "wirft um. Im Turm nimmt die Besatzung keinen Schaden. Sie fliegt bei " \
				+ "Zerstörungsstufe drei oder beim Eindringen von Nahkämpfern hinaus. Sonst wie der " \
				+ "Wachturm. Baubar, solange ein fertiges Sägewerk steht. Ohne fertigen verstärkten " \
				+ "Wachturm lädt der Zauber Göttervision nicht.") % [
					Balance.REINFORCED_WATCHTOWER_HP, Balance.WATCHTOWER_HP,
					Balance.REINFORCED_WATCHTOWER_CREW,
					_num(Balance.FOG_SIGHT_REINFORCED_WATCHTOWER),
					_num(Balance.REINFORCED_WATCHTOWER_SPELL_WARD_RADIUS),
					_num(Balance.TOWER_BALLISTA_RANGE), _num(Balance.TOWER_BOLT_BURST_RADIUS),
					Balance.TOWER_BOLT_BURST_DAMAGE]
		&"steam_factory":
			return ("Wird aus %d Brettern gebaut. Bis zu %d Techniker bauen hier Panzer aus " \
				+ "Brettern: den Bolzenwerfer Ausf. B (%d Bretter) und den Dampfpanzer (%d Bretter); welche, " \
				+ "legen die Fertigungsschalter fest. Ein Brett braucht %s Arbeitersekunden, halb so " \
				+ "viel wie ein Holz in der Luftschiffwerft. Die Arbeiter holen die Bretter selbst, " \
				+ "etwa aus dem Lager des Sägewerks. Kein Panzerlimit. Baubar, solange ein fertiges " \
				+ "Sägewerk steht.") % [Balance.STEAM_FACTORY_BOARD_COST,
					Balance.STEAM_FACTORY_WORKER_SLOTS, Balance.STEAM_TANK_CROSSBOW_BOARDS,
					Balance.STEAM_TANK_CANNON_BOARDS, _num(Balance.STEAM_WORK_PER_BOARD)]
		&"animal_farm":
			return ("Bis zu %d Braves züchten Hirsche, Rehe und Affen: aus je %d Holz wird ein " \
				+ "Fleisch (%s Arbeitersekunden). Vor dem Stall lagern bis zu %d Holz, auf dem " \
				+ "Fleischgestell bis zu %d Fleisch. Ein Fleisch gibt %d Leuten in den Hütten %s s " \
				+ "lang mehr Nachwuchs: +%d %% unter %d Anhängern, sonst +%d %%. Der Bonus stapelt " \
				+ "sich nicht; läuft er aus, wird neues Fleisch vom Gestell genommen, solange " \
				+ "Hüttenbewohner ohne Bonus sind. Ist die Bevölkerung voll, ruht das Fleisch: der " \
				+ "Bonus läuft nicht ab und es wird nichts verbraucht. Zuchtfleisch zählt vor Jagdfleisch. " \
				+ "Baubar, solange eine fertige " \
				+ "Försterei steht. Solange eine fertige Tierzucht steht, ist der Naturhain baubar.") % [
					Balance.ANIMAL_FARM_WORKER_SLOTS, Balance.ANIMAL_FARM_WOOD_PER_MEAT,
					_num(Balance.ANIMAL_FARM_WORK_PER_MEAT), Balance.ANIMAL_FARM_STOCK_WOOD,
					Balance.ANIMAL_FARM_MEAT_STORAGE, Balance.MEAT_BUFF_PEOPLE,
					_num(Balance.MEAT_BUFF_TIME), int(round(Balance.MEAT_BONUS_SMALL_TRIBE * 100.0)),
					Balance.MEAT_BONUS_POPULATION, int(round(Balance.MEAT_BONUS_LARGE_TRIBE * 100.0))]
		&"nature_grove":
			return ("Immer %d Braves gehen zusammen hinein und kommen nach %s s als ein Hirschkrieger heraus. " \
				+ "Ein einzelner Brave wartet am Eingang, bis ein zweiter neben ihm steht. Baubar, solange eine " \
				+ "fertige Tierzucht steht.") % [
					Balance.NATURE_GROVE_BRAVES_PER_UNIT, _num(Balance.NATURE_GROVE_TRAINING_TIME)]
		&"ritual_chamber":
			return ("Braves gehen hinein und kommen nicht wieder heraus. Je %d Opfer gibt es eine Belohnung. " \
				+ "Ein Schalter (gilt für alle Kammern) wählt: [b]Golemin[/b] — eine lebende Golemin oder " \
				+ "Dämonengolemin bekommt einen Kill (sie wächst und heilt davon); ohne lebende Golemin gibt es " \
				+ "automatisch Mana, bis wieder eine beschworen ist. [b]Mana[/b] — %d Mana gehen in einen zufälligen " \
				+ "eingeschalteten Zauber mit höchstens %d Ladungen, der noch nicht voll ist. Dazu zählt jedes " \
				+ "Opfer für eine Engelsgolemin (reihum, gleich wie der Schalter steht). " \
				+ "Baubar, solange ein fertiger Wachturm steht. Ohne fertige Ritualkammer laden Golemin, Dämonen-, " \
				+ "Genesis- und Engelsgolemin nicht.") % [
					Balance.RITUAL_CHAMBER_BRAVES_PER_REWARD, int(Balance.RITUAL_CHAMBER_MANA_REWARD),
					Balance.RITUAL_CHAMBER_MANA_MAX_CHARGES]
	return ""


## Which shamans make this building faster (Balance.SHAMAN_BUILDING_SPEED), e.g.
## "Mit der Werwölfin doppelt so schnell (1 s)." — "" when none does.
static func shaman_speed_note(id: StringName) -> String:
	var who: Array[String] = []
	var factor: float = 1.0
	for kind in ShamanKind.SELECTABLE:
		var speeds: Dictionary = Balance.SHAMAN_BUILDING_SPEED.get(kind, {})
		if speeds.has(id):
			who.append(ShamanKind.display_name(kind))
			factor = float(speeds[id])
	if who.is_empty():
		return ""
	var how: String = "doppelt so schnell" if is_equal_approx(factor, 2.0) \
		else "%s-mal so schnell" % _num(factor)
	var time: float = _base_training_time(id)
	var detail: String = " (%s s)" % _num2(time / factor) if time > 0.0 else ""
	return "Mit der %s %s%s." % [" oder der ".join(who), how, detail]


## Training time of a training building by its id (0 for the other buildings).
static func _base_training_time(id: StringName) -> float:
	match id:
		&"warrior_camp":
			return Balance.WARRIOR_CAMP_TRAINING_TIME
		&"firewarrior_camp":
			return Balance.FIREWARRIOR_CAMP_TRAINING_TIME
		&"temple":
			return Balance.TEMPLE_TRAINING_TIME
		&"training_hall":
			return Balance.TRAINING_HALL_TRAINING_TIME
		&"nature_grove":
			return Balance.NATURE_GROVE_TRAINING_TIME
		&"ritual_chamber":
			return Balance.RITUAL_CHAMBER_TRAINING_TIME
	return 0.0


## The totem of the volcano world: not in the build menu, so it has its own text.
static func totem_text() -> String:
	return ("Jeder Stamm hat von Beginn an eines; es ist unzerstörbar und steht am Rand der unruhigen " \
		+ "Mitte, wo Lavabomben auch die Wartenden treffen können. Braves gehen hinein, bleiben %s darin " \
		+ "und kommen nicht wieder heraus; dahinter stellen sich die nächsten an. Das Opfer zählt, sobald " \
		+ "einer hineingeht, und hält die Welt %s lang ruhig. Läuft die Zeit ohne Opfer ab, brechen " \
		+ "alle %d s Vulkane um die eigene Siedlung aus, jeder näher als der vorige, bis wieder geopfert wird. " \
		+ "In der Mitte der Karte brechen immer wieder Vulkane aus.") % [
			SurvivalHud.format_time(Balance.TOTEM_SACRIFICE_TIME),
			SurvivalHud.format_time(Balance.TOTEM_CALM_TIME), int(Balance.TOTEM_UNREST_INTERVAL)]


static func buildings_page() -> String:
	var t: String = _h("Gebäude")
	t += "Bauen: Gebäude im Reiter „Gebäude“ (Haus-Symbol) wählen, platzieren (R dreht, der Eingang zeigt nach Süden) " \
		+ "— Braves liefern das Holz und bauen. Rechtsklick mit einem Gebäude setzt seinen Sammelpunkt.\n\n"
	for e in Sidebar.default_build_entries():
		var text: String = _building_text(e["id"])
		var note: String = shaman_speed_note(e["id"])
		if note != "":
			text += " [color=#9fd18b]%s[/color]" % note
		t += _entry(String(e["name"]), "%d %s" % [int(e["wood_cost"]),
			"Bretter" if bool(e.get("boards", false)) else "Holz"], text, e["id"])
	t += _entry("Totem", "nur Karte Vulkanwelt", totem_text(), &"totem")
	t += _entry("Reinkarnationsplatz", "nicht baubar",
		"Hier kehrt die Schamanin nach ihrem Tod zurück. Er ist unverwundbar und kein Ziel; hat der Stamm " \
		+ "keine Anhänger mehr, versinkt er. " + hunt_meat_text(),
		&"reincarnation_site")
	return t


static func units_page() -> String:
	var t: String = _h("Anhänger")
	t += _entry("Brave", "%d Leben" % Balance.BRAVE_HP,
		"Der Arbeiter: fällt Bäume, trägt Holz, baut und repariert, bewohnt Hütten. " \
		+ "Kämpft, wenn er angegriffen wird; untätig greift er auch Gegner an, die ihm auf %s m nahe kommen. " \
		% _num(Balance.BRAVE_IDLE_AGGRO_RADIUS) \
		+ "Wird in Gebäuden zu den anderen Anhängern ausgebildet.", &"brave")
	t += _entry("Krieger", "%d Leben" % Balance.WARRIOR_HP,
		"Der Nahkämpfer: schlägt und tritt %s-mal so hart wie ein Brave. Ausbildung in der Kaserne." \
		% _num(Balance.WARRIOR_MELEE_STRENGTH), &"warrior")
	t += _entry("Hirschkrieger", "%d Leben" % Balance.STAG_WARRIOR_HP,
		("Halb Hirsch, halb Affe, und der stärkste Nahkämpfer: er schlägt und tritt %s-mal so hart wie ein " \
		+ "Brave und läuft mit %s m/s schneller als die anderen (Krieger %s m/s). Dafür ist er ein großes Ziel, " \
		+ "das Angreifer und Geschosse eher erreichen. Ein Prediger muss erst %s s auf ihn " \
		+ "einreden, bevor die Bekehrung beginnt. Er entsteht aus %d Braves im Naturhain und zählt " \
		+ "danach als ein Anhänger.") % [_num(Balance.STAG_WARRIOR_MELEE_STRENGTH),
			_num(Balance.STAG_WARRIOR_SPEED), _num(Balance.WARRIOR_SPEED),
			_num(Balance.BUFF_CONVERT_RESIST_DELAY), Balance.NATURE_GROVE_BRAVES_PER_UNIT], &"stag_warrior")
	t += _entry("Feuerkrieger", "%d Leben, %s m Reichweite" % [Balance.FIREWARRIOR_HP,
			_num(Balance.FIREWARRIOR_FIRE_RANGE)],
		"Wirft alle %s s einen Feuerball mit kleinem Flächenschaden. Ausbildung im Feuertempel."
			% _num(Balance.FIREWARRIOR_FIRE_COOLDOWN),
		&"firewarrior")
	t += _entry("Prediger", "%d Leben, %s m Reichweite" % [Balance.PREACHER_HP,
			_num(Balance.PREACHER_CONVERT_RANGE)],
		"Bekehrt bis zu %d Gegner gleichzeitig. Prediger teilen sich freie Ziele auf. " % Balance.PREACHER_MAX_TARGETS \
		+ "Bei einem resistenten Gegner bleiben höchstens %d Prediger, bis er sitzt. " % Balance.PREACHER_MAX_AT_RESISTANT_TARGET \
		+ "Gibt es kein bekehrbares Ziel, greift er an. " \
		+ "Der erste Nahkampftreffer unterbricht seine Predigt am Boden und zwingt ihn zur Gegenwehr. " \
		+ "Unter Beschuss kann er weiterpredigen. Ausbildung im Tempel.", &"preacher")
	t += _entry("Techniker", "%d Leben" % Balance.TECHNICIAN_HP,
		"Baut und repariert wie ein Brave, fällt aber keine Bäume, trägt kein Holz und bemannt keine Hütte, " \
		+ "Försterei oder Werkstatt. An Bord eines Fahrzeugs macht er es " \
		+ "schneller und stärker. Ausbildung in der Ausbildungshalle.", &"technician")
	t += _entry("Schamanin", "%d Leben" % Balance.SHAMAN_HP,
		"Die Zauberin des Stammes, auch im Nahkampf kräftig. Immun gegen Panik und Hypnose. " \
		+ "Sie ist immer eine der Schamaninnen unten.", &"shaman")
	t += shamans_section()
	t += _h("Fahrzeuge")
	t += "Fahrzeuge brauchen Besatzung (Rechtsklick mit Einheiten darauf). Ein leeres Fahrzeug kann " \
		+ "jeder Stamm übernehmen; bleibt es %s s ohne Besatzung, zerfällt es. " % _num(CrewedVehicle.UNCREWED_LIFETIME) \
		+ "Der Knopf „Mit Technikern " \
		+ "besetzen“ im Besatzungsreiter holt freie Techniker aus %s m Umkreis an Bord: sie tauschen mit " \
		% _num(Balance.VEHICLE_TECH_SWAP_RADIUS) \
		+ "der übrigen Besatzung den Platz und füllen freie Plätze auf — nicht während eines Kampfes.\n" \
		+ vehicle_lives_intro() + "\n\n"
	t += _entry("Katapult", "%s, Reichweite %s–%s m" % [lives_text(1), _num(Balance.SIEGE_MIN_RANGE),
			_num(Balance.SIEGE_FIRE_RANGE)],
		"Schießt Steine mit Flächenschaden (auch auf eigene Leute!) und beschädigt Gebäude. " \
		+ "Mehr Besatzung schießt schneller. Ein Feuertreffer setzt es in Brand, nach %s s zerfällt es. " \
		% _num(Balance.SIEGE_VEHICLE_BURN_TIME) + "Gebaut in der Werkstatt.", &"siege")
	t += _entry("Feuerramme", "%s, Reichweite %s m" % [lives_text(Balance.FIRERAM_FIRE_LIVES),
			_num(Balance.FIRERAM_FIRE_RANGE)],
		("Langsamer Flammenwerfer: setzt alles vor sich in Brand — Einheiten, Gebäude, Bäume. " \
		+ "Feuerfest: jeder Feuertreffer kostet nur ein Leben (je Quelle und Angriff höchstens eins), " \
		+ "mit Besatzung kommt alle %s s eins zurück; beim letzten explodiert sie. Gebaut in der Werkstatt.") \
		% _num(Balance.FIRERAM_LIFE_REGEN_TIME), &"fireram")
	t += _entry("Luftschiff", lives_text(Balance.AIRSHIP_HULL_HITS),
		("Fliegt geradeaus über Wasser und Berge und trägt bis zu sechs Passagiere, auch die Schamanin. " \
		+ "Im Stand kämpfen Feuerkrieger und Prediger vom Deck mit Reichweitenbonus. Feuerball-Zauber, " \
		+ "Katapultsteine und Schläge großer Goleminnen kosten je ein Leben; mit einem Techniker an Bord " \
		+ "kommt alle %s s eins zurück. [b]Ein Blitz zerstört es sofort.[/b] Stürzt es ab, nehmen die " \
		+ "Passagiere Schaden. Gebaut in der Luftschiffwerft.") % _num(Balance.AIRSHIP_HULL_REGEN_TIME),
		&"airship")
	t += _entry("Bolzenwerfer Ausf. A", "%s, Reichweite %s–%s m, %d Besatzung" % [lives_text(1),
			_num(Balance.FLAK_MIN_RANGE), _num(Balance.FLAK_FIRE_RANGE), Balance.FLAK_MAX_CREW],
		("Schnellfeuer-Armbrust auf Rädern. Zum Schießen wird sie abgestellt, zum Fahren wieder " \
		+ "aufgenommen. Bolzen aller Bauarten verursachen %d Schaden an Gebäuden und %d an Panzern. " \
		+ "Ein Volltreffer macht %d Schaden an Fußtruppen und durchschlägt bis zu %d Einheiten oder Bäume " \
		+ "(ein getroffener Baum verliert eine Stufe, gibt aber kein Holz); Gelände und Gebäude halten ihn auf, auch eigene Leute werden getroffen. Nach %d Schuss lädt sie nach. " \
		+ "Ein Feuertreffer lässt sie sofort explodieren. " \
		+ "Gebaut in der Luftschiffwerft.") % [Balance.FLAK_BOLT_BUILDING_DAMAGE,
			Balance.FLAK_BOLT_VEHICLE_DAMAGE, Balance.FLAK_BOLT_DAMAGE, Balance.FLAK_BOLT_MAX_HITS,
			Balance.FLAK_MAGAZINE], &"flak")
	t += _entry("Bolzenwerfer Ausf. B", "%d Leben, Reichweite %s m, %d Techniker" % [
			Balance.STEAM_TANK_CROSSBOW_HP, _num(Balance.STEAM_TANK_CROSSBOW_RANGE),
			Balance.STEAM_TANK_CREW], tank_text("Ein Panzer mit Schnellfeuer-Armbrust im Drehturm."),
		&"steam_tank_crossbow")
	t += _entry("Dampfpanzer", "%d Leben, Reichweite %s m, %d Techniker" % [
			Balance.STEAM_TANK_CANNON_HP, _num(Balance.STEAM_TANK_CANNON_RANGE),
			Balance.STEAM_TANK_CREW], tank_text("Ein Panzer mit Kanone: eine Kugel wirkt wie ein Katapultstein, " \
			+ "trifft auch Fahrzeuge und holt Luftschiffe herunter."), &"steam_tank_cannon")
	t += _h("Goleminnen")
	t += golems_intro()
	t += _entry("Golemin", "%d Leben, %s m groß (bis %s m), %s s Lebenszeit" % [Balance.GOLEM_HP,
			_num(Balance.GOLEM_HEIGHT), _num(Balance.GOLEM_MAX_HEIGHT), _num(Balance.GOLEM_LIFETIME)],
		golem_text(), &"golem")
	t += _entry("Dämonengolemin", "%d Leben, %s m groß (bis %s m), keine Lebenszeit" % [demon_start_hp(),
			_num(demon_start_height()), _num(Balance.DEMON_GOLEM_MAX_HEIGHT)],
		demon_golem_text(), &"demon_golem")
	t += _entry("Genesisgolemin", "%d Leben, %s m groß (bis %s m), keine Lebenszeit" % [Balance.GENESIS_GOLEM_HP,
			_num(Balance.GENESIS_GOLEM_START_HEIGHT), _num(Balance.GENESIS_GOLEM_MAX_HEIGHT)],
		genesis_golem_text(), &"genesis_golem")
	t += _entry("Engelsgolemin", "%d Leben, %s m groß (bis %s m), %s s Lebenszeit" % [angel_start_hp(),
			_num(Balance.ANGEL_GOLEM_START_HEIGHT), _num(Balance.ANGEL_GOLEM_MAX_HEIGHT), _num(Balance.GOLEM_LIFETIME)],
		angel_golem_text(), &"angel_golem")
	return t


## The skirmish shamans (phase 10n): what each brings herself and her tribe. Dragon maid
## and fairy queen are offered since 2026-12-19 and have their boons since 2026-12-21.
static func shamans_section() -> String:
	var t: String = _h("Die Schamaninnen")
	t += "Im Skirmish wählt jeder Stamm seine Schamanin; was nicht gewählt ist, entscheidet der Zufall. " \
		+ "In der Kampagne bestimmt sie die Mission. Ihre Gaben für den Stamm gelten " \
		+ "auch, während sie tot ist — nur Holz und Mana bringt sie bloß, solange sie lebt.\n\n"
	for kind in ShamanKind.SELECTABLE:
		t += _entry(ShamanKind.display_name(kind), shaman_facts(kind), shaman_text(kind),
			StringName("shaman_" + String(kind)))
	return t


static func shaman_facts(kind: StringName) -> String:
	if kind == ShamanKind.WEREWOLF:
		return "%d Leben, %s m/s" % [Balance.SHAMAN_HP + Balance.WEREWOLF_EXTRA_HP,
			_num(Balance.SHAMAN_SPEED * Balance.WEREWOLF_SPEED_MULT)]
	return "%d Leben, %s m/s" % [Balance.SHAMAN_HP, _num(Balance.SHAMAN_SPEED)]


## Her boons with the live values.
static func shaman_text(kind: StringName) -> String:
	match kind:
		ShamanKind.WEREWOLF:
			return ("[b]Selbst:[/b] %d Leben mehr, %d %% schneller, doppelte Nahkampfstärke; jeder Kill " \
				+ "heilt sie um %d Leben sofort und %d weitere über %s s. [b]Stamm:[/b] Die Kaserne bildet doppelt so " \
				+ "schnell aus (%s s je Krieger), die Försterei pflanzt doppelt " \
				+ "so schnell.") % [Balance.WEREWOLF_EXTRA_HP,
					roundi((Balance.WEREWOLF_SPEED_MULT - 1.0) * 100.0), Balance.WEREWOLF_KILL_HEAL,
					Balance.WEREWOLF_KILL_HEAL_OVER_TIME, _num(Balance.WEREWOLF_KILL_HEAL_DURATION),
					_num(Balance.WARRIOR_CAMP_TRAINING_TIME / 2.0)]
		ShamanKind.HARPY:
			return ("[b]Stamm:[/b] Werkstatt, Luftschiffwerft und Dampfmaschinenhalle bauen doppelt so schnell, die " \
				+ "Ausbildungshalle bildet Techniker in %s s aus. Von Beginn an legt sie alle %s s %d Holz " \
				+ "an den Reinkarnationsplatz, solange sie lebt.") % [
					_num(Balance.TRAINING_HALL_TRAINING_TIME / 2.0),
					_num(Balance.HARPY_WOOD_INTERVAL), Balance.HARPY_WOOD_AMOUNT]
		ShamanKind.FOX_MAGE:
			return ("[b]Selbst:[/b] Sie kehrt nach %s s statt %s s zurück. " \
				+ "[b]Stamm:[/b] +%s Mana/s, solange sie lebt; die Ritualkammer braucht " \
				+ "%s s je Opfer. [b]Golem-Overdrive:[/b] Ihre Golemin wächst ab %d Kills alle %d Kills " \
				+ "um %d %% weiter, bis %d m; dort explodiert sie, die Welt zerbricht und die Partie endet " \
				+ "unentschieden.") % [
					_num(Balance.FOX_MAGE_RESPAWN_TIME), _num(Balance.SHAMAN_RESPAWN_TIME),
					_num(Balance.FOX_MAGE_MANA_RATE),
					_num2(Balance.RITUAL_CHAMBER_TRAINING_TIME / 2.0),
					Balance.GOLEM_OVERDRIVE_START_KILLS, Balance.GOLEM_OVERDRIVE_KILLS,
					roundi(Balance.GOLEM_OVERDRIVE_GROWTH * 100.0), int(Balance.GOLEM_OVERDRIVE_MAX_HEIGHT)]
		ShamanKind.LAMIA:
			return ("[b]Stamm:[/b] Tempel und Feuertempel bilden doppelt so schnell aus (Prediger %s s, " \
				+ "Feuerkrieger %s s). Alle ihre Leute und sie selbst heilen immer %s Leben/s, auch mitten im " \
				+ "Kampf; außerhalb des Kampfes sind es %s statt %s Leben/s.") % [
					_num(Balance.TEMPLE_TRAINING_TIME / 2.0),
					_num(Balance.FIREWARRIOR_CAMP_TRAINING_TIME / 2.0),
					_num(Balance.LAMIA_REGEN), _num(Balance.REGEN_RATE + Balance.LAMIA_REGEN),
					_num(Balance.REGEN_RATE)]
		ShamanKind.DRAGON_MAID:
			return ("[b]Selbst:[/b] %d %% größer. Statt zu schlagen speit sie Feuer wie eine Feuerramme " \
				+ "und setzt Einheiten, Gebäude und Bäume in Brand; Feuer schadet ihr wenig. [b]Stamm:[/b] Das " \
				+ "Sägewerk arbeitet doppelt so schnell; Dampfpanzer und Bolzenwerfer Ausf. B reparieren sich " \
				+ "%s.") % [_size_percent(kind), _times(Balance.DRAGON_TANK_REPAIR_MULT)]
		ShamanKind.FAIRY_QUEEN:
			return ("[b]Selbst:[/b] %d %% größer. Sie fliegt über Klippen ohne Fallschaden und schwebt " \
				+ "über das Wasser, ohne zu ertrinken. [b]Stamm:[/b] Die Tierzucht arbeitet doppelt so schnell; " \
				+ "der Hüttenausbau kostet %d statt %d Holz; Neubauten sind mit dem letzten Holz fertig, " \
				+ "ohne die %s s Abschluss.") % [
					_size_percent(kind),
					maxi(Balance.HUT_UPGRADE_WOOD_COST - Balance.FAIRY_HUT_UPGRADE_DISCOUNT, 0),
					Balance.HUT_UPGRADE_WOOD_COST, _num(Balance.BUILD_FINISH_TIME)]
	return ShamanKind.description(kind)


## How much bigger than the other shamans `kind` is drawn, in percent (SHAMAN_KIND_SIZE_MULT).
static func _size_percent(kind: StringName) -> int:
	return roundi((float(Balance.SHAMAN_KIND_SIZE_MULT.get(kind, 1.0)) - 1.0) * 100.0)


## The demon golem is summoned with DEMON_GOLEM_START_STEPS growth steps (5 m), not at DEMON_GOLEM_START_HEIGHT.
static func demon_start_height() -> float:
	return DemonGolem.height_for_steps(Balance.DEMON_GOLEM_START_STEPS)


static func angel_start_hp() -> int:
	return Balance.ANGEL_GOLEM_HP


static func demon_start_hp() -> int:
	return Balance.DEMON_GOLEM_HP + Balance.DEMON_GOLEM_GROWTH_MAX_HP * Balance.DEMON_GOLEM_START_STEPS


## What all three golems share (values from Balance). Two effects are named once here and then
## only by name in the golem texts (user spec 2026-12-12): [b]Gigantin[/b] and [b]gehärtet[/b].
## How vehicles lose lives (user request 2026-12-12: the handbook shows the
## vehicles' lives too). Vehicles have no hit points like units.
static func vehicle_lives_intro() -> String:
	return "[b]Leben:[/b] Fahrzeuge haben keine Lebenspunkte wie Einheiten — Nahkampf und Geschosse " \
		+ "der Fußtruppen treffen nur die Besatzung. Ein Leben kostet Feuer: Feuerzauber, Lava, Vulkan, " \
		+ "Blitz und der Flammenstoß einer Feuerramme. Wasser, Erdspalten, Tornados und eine Gigantin " \
		+ "zerstören ein Bodenfahrzeug sofort."


## "1 Leben" / "3 Leben" for the vehicle facts line.
static func lives_text(n: int) -> String:
	return "%d Leben" % n


static func golems_intro() -> String:
	return ("Beschworene Riesinnen (Zauber). Sie zählen nicht zur Bevölkerung, lassen sich weder bekehren " \
		+ "noch hypnotisieren und geraten nicht in Panik. Blitze treffen sie doppelt, bis sie gehärtet sind.\n" \
		+ "[b]Durchmarschieren:[/b] Ab ihrer ersten Stufe (Dämonen- und Engelsgolemin schon beim Beschwören) " \
		+ "laufen alle Goleminnen durch Einheiten hindurch und trampeln Gegner nieder, über die sie laufen.\n" \
		+ "[b]Ab %s m[/b] waten sie durchs Wasser, ebnen den Boden unter sich ein und lassen sich mit %s " \
		+ "hinsetzen und wieder aufrichten (im Sitzen kämpfen sie mit eigenen Angriffen).\n" \
		+ "[b]Gigantin:[/b] Sie trampelt auch Gebäude und Fahrzeuge nieder und läuft gerade Wege — " \
		+ "Gebäude, Bäume und die meisten Hänge halten sie nicht auf.\n" \
		+ "[b]Gehärtet:[/b] Blitze treffen sie nur noch einfach, Feuer macht ihr nur %s Leben/s, und ein " \
		+ "Katapult-Volltreffer höchstens %d Schaden (sonst mehr, je größer sie ist).\n" \
		+ "[b]Unterhalt:[/b] Solange eine lebt, kostet sie %d %% des Mana-Einkommens deines Stammes plus " \
		+ "%s Mana je Sekunde (die Genesisgolemin %d %%).\n\n") % [
			_num(Balance.GOLEM_WATER_WALK_HEIGHT), InputSettings.key_display_name(&"golem_sit_toggle"),
			_num(Balance.GOLEM_BURN_DPS), Balance.GOLEM_SIEGE_DAMAGE_FULL_SIZE,
			roundi(Balance.GOLEM_MANA_UPKEEP_SHARE * 100.0), _num(Balance.GOLEM_MANA_UPKEEP_FLAT),
			roundi(Balance.GENESIS_GOLEM_MANA_UPKEEP_SHARE * 100.0)]


static func golem_text() -> String:
	var giant_kills: int = Golem.kills_for_level(Balance.GOLEM_MAX_LEVEL)
	return ("Steigt durch Kills in %d Stufen auf (Stufe 1 nach %d, Stufe %d nach %d Kills; auch ein zerstörtes " \
		+ "Gebäude zählt). Jeder Kill heilt %d Leben und " \
		+ "verlängert ihre Lebenszeit um %s s, jede Stufe um %s s. Ab Stufe %d lebt sie unbegrenzt und schlägt " \
		+ "nach Luftschiffen. Auf Stufe %d (%s m) ist sie [b]Gigantin[/b] und wächst mit weiteren Kills " \
		+ "Stufe um Stufe bis %s m (Stufe %d, nach %d Kills). Ausgewachsen ist sie [b]gehärtet[/b] und hat dazu %d Leben und %s Leben/s " \
		+ "Heilung mehr und schlägt härter zu.") % [
			Balance.GOLEM_MAX_LEVEL, Golem.kills_for_level(1), Balance.GOLEM_MAX_LEVEL, giant_kills,
			Balance.GOLEM_HP_PER_KILL, _num(Balance.GOLEM_LIFE_PER_KILL), _num(Balance.GOLEM_LEVEL_LIFETIME),
			Balance.GOLEM_FINAL_BONUS_LEVEL, Balance.GOLEM_MAX_LEVEL,
			_num(Balance.GOLEM_HEIGHT * Golem.size_factor_for(Balance.GOLEM_MAX_LEVEL)),
			_num(Balance.GOLEM_MAX_HEIGHT), Balance.GOLEM_MAX_LEVEL + Golem.max_growth_steps(),
			giant_kills + Golem.kills_for_growth_steps(Golem.max_growth_steps()),
			Balance.GOLEM_FULL_SIZE_MAX_HP, _num(Balance.GOLEM_FULL_SIZE_REGEN)]


static func demon_golem_text() -> String:
	var last_alive: float = DemonGolem.height_for_steps(DemonGolem.max_steps() - 1)
	return ("Hat keine Stufen: sie wächst mit Kills um je %s m — anfangs alle %d Kills, bis %s m braucht " \
		+ "jeder Schritt mehr, danach wieder weniger. Jeder Kill heilt sie um so viel, wie das Opfer Leben " \
		+ "hatte (die Hälfte sofort, den Rest über %s s). Sie ist %d %% schneller als eine Golemin gleicher " \
		+ "Größe. Ab %s m schlägt sie nach Luftschiffen, ab %s m ist sie [b]Gigantin[/b]. " \
		+ "Sie wird nie gehärtet. [b]Bei %s m zerfällt sie[/b] (nach %d Kills) — lebend wird sie " \
		+ "höchstens %s m groß.") % [
			_num(Balance.DEMON_GOLEM_GROWTH_HEIGHT), DemonGolem.kills_for_step(Balance.DEMON_GOLEM_START_STEPS + 1),
			_num(Balance.DEMON_GOLEM_SLOW_HEIGHT), _num(Balance.DEMON_GOLEM_KILL_HEAL_DURATION),
			roundi(Balance.DEMON_GOLEM_ATTACK_SPEEDUP * 100.0), _num(Balance.DEMON_GOLEM_AIR_HEIGHT),
			_num(Balance.DEMON_GOLEM_GIANT_HEIGHT), _num(Balance.DEMON_GOLEM_MAX_HEIGHT),
			DemonGolem.kills_for_steps(DemonGolem.max_steps()), _num(last_alive)]


static func angel_golem_text() -> String:
	var top: int = AngelGolem.max_stages()
	var giant: int = 0
	while AngelGolem.height_for_stage(giant) < Balance.ANGEL_GOLEM_GIANT_HEIGHT - 0.0001:
		giant += 1
	return ("Die Golemin im Ballett wächst nicht durch Kills, sondern durch [b]Opfer[/b]: jeder Brave, der in " \
		+ "einer Ritualkammer deines Stammes verschwindet, zählt für sie — immer, gleich wie der Schalter der " \
		+ "Kammer steht, und zusätzlich zu dessen Belohnung. Mehrere Engelsgoleminnen teilen sich die Opfer " \
		+ "reihum. Jedes Opfer heilt sie um %d Leben und verlängert ihre Lebenszeit um %s s; Kills " \
		+ "bringen ihr nichts. Stufe 1 kostet %d Opfer, jede weitere " \
		+ "%d mehr. Je Stufe wird sie %d %% größer bis %s m, danach %s m je Stufe bis %s m und %s m je Stufe bis %s m (Stufe %d, nach %d " \
		+ "Opfern); jede Stufe bringt %d Leben, %s Leben/s Heilung und heilt sie um %d. Sie schlägt so hart " \
		+ "wie eine frische Golemin und trampelt von Anfang an. Ab Stufe %d (%s m) ist sie [b]Gigantin[/b], " \
		+ "ab %s m [b]gehärtet[/b]; ihre Lebenszeit läuft immer ab. Sie läuft und dreht sich %d %% schneller " \
		+ "und wechselt ihre Haltung (bücken, Krebsgang, hinsetzen) %d %% schneller als eine Golemin gleicher " \
		+ "Größe. Auch ihr Sprung kommt %d %% schneller, und sie richtet sich mitten im Kampf auf, um wieder zu " \
		+ "springen. Unterhalt: %d %% des Mana-Einkommens plus %s Mana je Sekunde.") % [
			Balance.ANGEL_GOLEM_SACRIFICE_HEAL, _num(Balance.ANGEL_GOLEM_SACRIFICE_LIFE),
			Balance.ANGEL_GOLEM_SACRIFICES_FIRST, Balance.ANGEL_GOLEM_SACRIFICES_RISE,
			roundi(Balance.ANGEL_GOLEM_STAGE_GROWTH * 100.0), _num(Balance.ANGEL_GOLEM_FAST_GROWTH_HEIGHT),
			_num(Balance.ANGEL_GOLEM_LATE_GROWTH_M), _num(Balance.ANGEL_GOLEM_SLOW_GROWTH_HEIGHT),
			_num(Balance.ANGEL_GOLEM_SLOW_GROWTH_M), _num(Balance.ANGEL_GOLEM_MAX_HEIGHT), top,
			AngelGolem.sacrifices_for_stages(top), Balance.ANGEL_GOLEM_STAGE_HP, _num(Balance.ANGEL_GOLEM_STAGE_REGEN),
			Balance.ANGEL_GOLEM_STAGE_HEAL, giant, _num(AngelGolem.height_for_stage(giant)),
			_num(Balance.ANGEL_GOLEM_HARDENED_HEIGHT), roundi(Balance.ANGEL_GOLEM_MOVE_SPEEDUP * 100.0),
			roundi(Balance.ANGEL_GOLEM_MOVE_SPEEDUP * 100.0),
			roundi((1.0 - Balance.ANGEL_GOLEM_STOMP_COOLDOWN_FACTOR) * 100.0),
			roundi(Balance.ANGEL_GOLEM_MANA_UPKEEP_SHARE * 100.0),
			_num(Balance.ANGEL_GOLEM_MANA_UPKEEP_FLAT)]


static func genesis_golem_text() -> String:
	var top: int = GenesisGolem.max_stage()
	return ("Wächst nicht durch Kills. Jeder Brave, den deine Hütten erzeugen, geht an sie und heilt sie; " \
		+ "nach %d Braves hat sie Stufe %d erreicht (%s m). Ab Stufe %d schlägt sie " \
		+ "nach Luftschiffen, ab %s m ist sie [b]Gigantin[/b]. Sie fällt Bäume mit einem Schlag (%d %% mehr " \
		+ "Holz) und trägt das Holz bei sich; Braves holen es ab und bringen es in Holzstationen. Bleibt es " \
		+ "%s s liegen, isst sie es und wächst weiter bis %s m — dort ist sie [b]gehärtet[/b]. Ein zerstörtes " \
		+ "Gebäude oder Fahrzeug bringt ihr die Hälfte seines Holzes. Sie bemerkt Gegner erst auf halbe " \
		+ "Entfernung und lässt sich beim Fällen nicht von ihnen ablenken.") % [
			GenesisGolem.braves_for_stage(top), top, _num(GenesisGolem.stage_height(top)),
			Balance.GENESIS_GOLEM_GIANT_STAGE, _num(Balance.GENESIS_GOLEM_STRUCTURE_TRAMPLE_HEIGHT),
			roundi(Balance.GENESIS_GOLEM_HARVEST_BONUS * 100.0), _num(Balance.GENESIS_GOLEM_WOOD_IDLE_TIME),
			_num(Balance.GENESIS_GOLEM_MAX_HEIGHT)]


## The neutral animals (user spec 2026-12-25; facts from docs/game_spec.md §4 "Tiere"), values
## live from Balance.
static func animals_page() -> String:
	var t: String = _h("Wilde Tiere")
	t += "Rehe und Affen gehören keinem Stamm. Es gibt sie in der Kampagne und im Skirmish (dort im Menü " \
		+ "abschaltbar, auf der Vulkanwelt gar nicht). Sie leben in Rudeln bei Bäumen, meiden Gebäude und fliehen vor " \
		+ "jeder Einheit; niemand greift sie von sich aus an, aber Flächenschaden trifft auch sie. " \
		+ ("Auf der Flucht sprinten sie höchstens %s s, danach sind sie %s s lang erschöpft und leicht " \
		+ "einzuholen.\n\n") % [_num(Balance.ANIMAL_SPRINT_TIME), _num(Balance.ANIMAL_EXHAUST_TIME)]
	t += _entry("Hirschkuh", "%d Leben" % Balance.ANIMAL_HP_DEER,
		("Rehe ziehen zu %d bis %d umher und fliehen schon auf %s m, mit %s m/s schneller als jeder Brave.") % [
			Balance.ANIMAL_DEER_HERD_MIN, Balance.ANIMAL_DEER_HERD_MAX, _num(Balance.ANIMAL_FLEE_RADIUS_DEER),
			_num(Balance.ANIMAL_FLEE_SPEED_DEER)], &"animal_deer")
	t += _entry("Hirsch", "%d Leben" % Balance.ANIMAL_HP_STAG,
		"Trägt ein Geweih und zieht mit den Hirschkühen. Junge Hirsche bekommen es erst, wenn sie " \
		+ "ausgewachsen sind.", &"animal_stag")
	t += _entry("Affe", "%d Leben" % Balance.ANIMAL_HP_MONKEY,
		("Affen leben zu %d bis %d dort, wo mehrere Bäume beieinander stehen. Sie lassen dich auf %s m heran und " \
		+ "sind mit %s m/s langsamer als Rehe.") % [Balance.ANIMAL_MONKEY_HERD_MIN, Balance.ANIMAL_MONKEY_HERD_MAX,
			_num(Balance.ANIMAL_FLEE_RADIUS_MONKEY), _num(Balance.ANIMAL_FLEE_SPEED_MONKEY)], &"animal_monkey")
	t += _entry("Plagetiere", "%d Leben, Affen %d" % [Balance.ANIMAL_HP_DEER * Balance.PLAGUE_HEALTH_FACTOR,
			Balance.ANIMAL_HP_MONKEY * Balance.PLAGUE_HEALTH_FACTOR],
		("Rötliche Rehe und Affen aus dem Zauber Stampede. Sie fressen den Wald und deine Holzstapel (keine Bretter), vermehren sich %s-mal so " \
		+ "schnell, fliehen nicht und beißen zurück (%d Schaden, Affen %d), bei Fahrzeugen die Mannschaft, beim " \
		+ "Dampfpanzer den Rumpf. Ihr Nachwuchs ist auch dann eine Plage, " \
		+ "wenn das andere Elternteil wild ist.") % [_num(Balance.PLAGUE_BIRTH_FACTOR), Balance.PLAGUE_DAMAGE,
			Balance.PLAGUE_DAMAGE_MONKEY], &"animal_plague")
	t += _h("Jagd")
	t += "Rechtsklick auf ein Tier schickt die gewählten Einheiten hinterher, %s und ein gezogenes Rechteck schicken " \
		% InputSettings.key_display_name(&"hunt_area_arm") \
		+ "Braves auf alle Tiere eines Gebiets. Nur Braves machen Beute, alle anderen Einheiten töten nur. " \
		+ "Luftschiffe jagen nicht. Plagetiere geben nur in %d %% der Fälle Fleisch.\n\n" \
		% roundi(Balance.PLAGUE_MEAT_CHANCE * 100.0)
	t += _entry("Jagdfleisch", "+%d %% Nachwuchs" % roundi(Balance.HUNT_MEAT_BONUS * 100.0),
		hunt_meat_text("zum Reinkarnationsplatz") + " Mehr bringt das Fleisch der Tierzucht.")
	t += _h("Vermehrung")
	t += ("Ein ruhiges Rudel mit zwei erwachsenen Tieren bekommt alle %d bis %d s ein Junges. Die Mutter frisst " \
		+ "dafür erst ein Holz von einem Baum in der Nähe. Junge sind nach %d s erwachsen. Die Welt trägt höchstens ein " \
		+ "Tier je %s Bäume: wer den Wald rodet, hat bald weniger Tiere. Sind alle erlegt, kommen im Skirmish keine nach.") % [
			int(Balance.ANIMAL_BIRTH_TIME_MIN), int(Balance.ANIMAL_BIRTH_TIME_MAX), int(Balance.ANIMAL_GROW_TIME),
			_num(Balance.ANIMAL_TREES_PER_ANIMAL)]
	return t


## Hand-written effect descriptions per spell id.
static func _spell_text(id: StringName) -> String:
	match id:
		&"fireball":
			return "Ein Feuerball, der das Ziel verfolgt: wenig Schaden, aber er wirbelt eine ganze Gruppe " \
				+ "durch die Luft und unterbricht Kämpfe und Arbeit. Bäume fangen Feuer."
		&"lightning":
			return "Schlägt ein: ein Gebäude verliert zwei Zerstörungsstufen, sonst trifft er die nächste " \
				+ "feindliche Einheit schwer und schleudert die Nachbarn weg. Ungehärtete Goleminnen trifft er " \
				+ "doppelt. Luftschiffe stürzen ab, Katapulte und Feuerrammen fangen Feuer, ebenso Bäume."
		&"swarm":
			return "Ein Insektenschwarm zieht zur größten Menge aus Menschen und Tieren, versetzt gegnerische " \
				+ "Einheiten in Panik und kostet sie %d Lebenspunkte je Sekunde. Tiere fliehen vor ihm. " % Balance.SWARM_DPS \
				+ "Fahrzeugen schadet er nicht."
		&"landbridge":
			return "Hebt einen breiten Landstreifen von der Schamanin zum Ziel an — eine Brücke über Wasser " \
				+ "oder eine gerade Rampe an Land."
		&"tornado":
			return "Ein wandernder Wirbel, der Einheiten hochreißt und Gebäude Stufe um Stufe zerlegt. Ungehärtete " \
				+ "Goleminnen verlieren %d Lebenspunkte je Sekunde, solange er sie berührt." % int(Balance.TORNADO_GOLEM_DPS)
		&"earthquake":
			return "Der Boden bricht entlang einer Linie auf (%s m Radius): Gebäude verlieren zwei Stufen, " \
				% _num(Balance.EARTHQUAKE_RADIUS) + "Einheiten nehmen Schaden, kurz fließt Lava."
		&"volcano":
			return "Hebt einen bleibenden Berg mit Krater (%s m Radius), um den eine Weile Lava brennt — " \
				% _num(Balance.VOLCANO_RADIUS) + "auch eigene Einheiten. Lava kostet " \
				+ "jede Sekunde %d Lebenspunkte, Goleminnen %d." % [Balance.LAVA_CONTACT_DAMAGE, Balance.LAVA_GOLEM_CONTACT_DAMAGE]
		&"firestorm":
			return "%s s lang regnen Feuerbälle auf %s m Umkreis und setzen Einheiten in Brand; " \
				% [_num(Balance.FIRESTORM_DURATION), _num(Balance.FIRESTORM_SPREAD_RADIUS)] \
				+ "jeder Ball beschädigt auch Gebäude — eigene wie fremde. Bis %s m geraten Gegner in Panik." \
				% _num(Balance.FIRESTORM_PANIC_RADIUS)
		&"flatten":
			return "Ebnet ein Quadrat von %s m Kantenlänge auf die Höhe des Zielpunkts ein." \
				% _num(Balance.FLATTEN_HALF_EXTENT * 2.0)
		&"sink":
			return "Senkt das Land im Umkreis von %s m um bis zu %s m ab; an der Küste läuft es voll Wasser." \
				% [_num(Balance.SINK_RADIUS), _num(Balance.SINK_DEPTH)]
		&"supertornado":
			return "Ein riesiger Wirbel (%s m Radius) mit %d kleinen Tornados um sich herum. Ungehärtete " \
				% [_num(Balance.SUPERTORNADO_RADIUS), Balance.SUPERTORNADO_SATELLITE_COUNT] \
				+ "Goleminnen kostet er %d Lebenspunkte je Sekunde." % int(Balance.SUPERTORNADO_GOLEM_DPS)
		&"hypnosis":
			return "Gegner in einem Quadrat von %s m gehören %s s lang dir und lassen sich steuern." \
				% [_num(Balance.HYPNOSIS_AREA_SIZE), _num(Balance.HYPNOSIS_DURATION)]
		&"golem":
			return "Beschwört eine Golemin (%s m) mit begrenzter Lebenszeit, die durch Kills aufsteigt und bis " \
				% _num(Balance.GOLEM_HEIGHT) + "%s m wächst." \
				% _num(Balance.GOLEM_MAX_HEIGHT)
		&"demon_golem":
			return "Beschwört eine Dämonengolemin (%s m), die mit jedem Kill wächst und bei %s m zerfällt." \
				% [_num(demon_start_height()), _num(Balance.DEMON_GOLEM_MAX_HEIGHT)]
		&"genesis_golem":
			return "Beschwört eine Genesisgolemin (%s m), die durch Braves und Holz bis %s m wächst." \
				% [_num(Balance.GENESIS_GOLEM_START_HEIGHT), _num(Balance.GENESIS_GOLEM_MAX_HEIGHT)]
		&"angel_golem":
			return "Beschwört eine Engelsgolemin (%s m), die durch Opfer in der Ritualkammer bis %s m wächst." \
				% [_num(Balance.ANGEL_GOLEM_START_HEIGHT), _num(Balance.ANGEL_GOLEM_MAX_HEIGHT)]
		&"stampede":
			return ("%d Plagetiere, halb Affen, halb Rehe, fallen über die Bäume am Ziel her: vor jedem Jungen " \
				+ "fressen sie zwei Holz vom nächsten Baum oder Holzstapel — auch von deinen, nur keine Bretter. Sie vermehren sich %s-mal und " \
				+ "wachsen %s-mal so schnell wie wilde Tiere, haben doppelte Lebenspunkte, fliehen nicht und beißen " \
				+ "zurück. Jedes Junge eines Plagetiers ist wieder eine Plage. Erlegt geben sie nur " \
				+ "in einem von zehn Fällen Fleisch.") % [Balance.STAMPEDE_ANIMALS, _num(Balance.PLAGUE_BIRTH_FACTOR),
					_num(Balance.PLAGUE_GROWTH_FACTOR)]
		&"god_vision":
			return ("Deckt am Zielpunkt %s s lang einen Kreis von %s m Radius auf, als stünde dort eine " \
				+ "deiner Einheiten: Gegner darin sind sichtbar und angreifbar, Gebäude bleiben bekannt. Reicht " \
				+ "über die ganze Karte, die Schamanin zaubert, wo sie steht. Nur im Nebel des Krieges.") % [
					_num(Balance.GOD_VISION_SECONDS), _num(Balance.GOD_VISION_RADIUS)]
		&"tree_growth":
			return ("Für %s s wachsen Bäume in einem Kreis von %s m Durchmesser %s-mal so schnell, und " \
				+ "neue Bäume entstehen dort %s-mal so oft. Mehrere Zauber am selben Ort multiplizieren sich " \
				+ "(×%s, ×%s, ×%s); jeder läuft für sich ab.") % [
					_num(Balance.TREE_GROWTH_SPELL_DURATION), _num(Balance.TREE_GROWTH_SPELL_RADIUS * 2.0),
					_num(Balance.TREE_GROWTH_SPELL_FACTOR), _num(Balance.TREE_GROWTH_SPELL_FACTOR),
					_num(Balance.TREE_GROWTH_SPELL_FACTOR), _num(pow(Balance.TREE_GROWTH_SPELL_FACTOR, 2.0)),
					_num(pow(Balance.TREE_GROWTH_SPELL_FACTOR, 3.0))]
	return ""


static func spells_page() -> String:
	var t: String = _h("Zauber")
	t += "Zauber im Reiter „Zauber“ (Stern-Symbol) oder per Taste wählen und mit Linksklick zielen; Rechtsklick oder Esc " \
		+ "bricht ab. Zauber mit Wirkbereich zeigen ihn am Mauszeiger. Kein Zauber hat eine Abklingzeit: " \
		+ "jede gespeicherte Ladung ist sofort einsetzbar. Golemin, Dämonen-, Genesis- und Engelsgolemin laden nur, " \
		+ "solange eine fertige Ritualkammer steht, Baumwachstum nur mit einem fertigen Sägewerk, " \
		+ "Stampede nur mit einer fertigen Försterei, die Göttervision nur mit einem fertigen verstärkten Wachturm; " \
		+ "schon gespeicherte Ladungen " \
		+ "bleiben einsetzbar.\n\n"
	var by_id: Dictionary = {}
	for s in Spell.create_player_set():
		by_id[s.id] = s
	for e in Sidebar.default_spell_entries():
		var s: Spell = by_id.get(e["id"], null)
		var facts: String = "Taste %s" % String(e.get("hotkey", ""))
		if s != null:
			facts = "%s Mana je Ladung, %d %s, %s Reichweite · %s" % [
				_num(s.charge_cost), s.max_charges,
				"Ladung" if s.max_charges == 1 else "Ladungen",
				"unbegrenzte" if s.unlimited_range() else "%s m" % _num(s.cast_range), facts]
		if e.has("requires"):
			facts += " · lädt nur mit %s" % String(e["requires"])
		t += _entry(String(e["name"]), facts, _spell_text(e["id"]),
			SPELL_IMAGES.get(e["id"], &""))
	return t


static func controls_page() -> String:
	var t: String = _h("Maus")
	t += "Linksklick wählt aus, Ziehen wählt mehrere. Rechtsklick gibt den Befehl: laufen, angreifen, " \
		+ "Baum fällen, Tier jagen, Gebäude betreten oder bemannen. Mit Umschalt reihen sich Befehle ein. " \
		+ "Holz fällen und Tiere jagen gehen auch für ein ganzes Gebiet: Taste drücken, dann mit links " \
		+ "ein Rechteck ziehen. " \
		+ "Esc öffnet das Pausenmenü.\n\n"
	t += _h("Tasten")
	var category: String = ""
	for row in InputSettings.ACTIONS:
		if String(row[2]) != category:
			category = String(row[2])
			t += "[color=#f2d27a]%s[/color]\n" % category
		t += "   %s — %s\n" % [InputSettings.key_display_name(row[0]), String(row[1])]
	t += "\nDie Tasten lassen sich unter Optionen › Steuerung ändern."
	return t
