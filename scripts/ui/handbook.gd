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

signal closed

const TAB_TITLES: Array[String] = ["Spiel", "Gebäude", "Einheiten", "Zauber", "Steuerung"]
const IMAGE_DIR: String = "res://assets/handbook/"
## Shown size of an entry's picture (the files are 256 px).
const IMAGE_SIZE: int = 140
## Picture per spell id where one exists (the golem spells show their golemin).
const SPELL_IMAGES: Dictionary = {
	&"fireball": &"spell_fireball", &"swarm": &"spell_swarm", &"tornado": &"spell_tornado",
	&"supertornado": &"spell_supertornado", &"golem": &"golem",
	&"demon_golem": &"demon_golem", &"genesis_golem": &"genesis_golem",
}

var _text: RichTextLabel = null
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
	if _text != null:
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
			return buildings_page()
		2:
			return units_page()
		3:
			return spells_page()
		4:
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


static func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return String.num(v, 1).replace(".", ",")


static func game_page() -> String:
	var t: String = _h("Ziel")
	t += "Du führst einen Stamm mit seiner Schamanin. Im Skirmish kämpfst du gegen KI-Stämme: " \
		+ "besiegt ist ein Stamm, der keine Anhänger mehr hat (Fahrzeuge und Goleminnen zählen dabei nicht). " \
		+ "In den Überleben-Szenarien hältst du eine kleine Basis gegen Wellen von Gegnern.\n\n"
	t += _h("Bevölkerung")
	t += "Braves entstehen in Hütten — aber nur, wenn Braves in der Hütte wohnen (Besatzung). " \
		+ "Je mehr Besatzung, desto schneller. Hütten bauen sich mit der Zeit von selbst in %d Stufen aus " \
		% Balance.HUT_MAX_UPGRADE_STAGE \
		+ "(Plätze %s; die Besatzung holt das Holz dafür). Der Wachstumsregler bestimmt, ob Hütten leer, minimal oder voll besetzt werden. " \
		% ", ".join(Balance.HUT_CAPACITY_PER_STAGE.map(func(v: int) -> String: return str(v))) \
		+ "Ein Stamm hat höchstens %d Einheiten.\n\n" % Balance.TRIBE_MAX_UNITS
	t += _h("Holz")
	t += "Holz ist die einzige Ressource zum Anfassen. Braves fällen Bäume und tragen das Holz " \
		+ "zur Baustelle, zur Werkstatt oder in eine Holzstation. Ein Baum wächst in %d Stufen " \
		% Balance.TREE_YIELDS.size() \
		+ "(etwa %s s je Stufe): der Setzling bringt nichts, jede weitere Stufe ein Holz mehr " \
		% _num(Balance.TREE_GROWTH_TIME) \
		+ "(Bambus wächst nur bis zwei Holz, die Palme bis drei). Wälder vermehren sich von selbst: " \
		+ "je dichter (aber nicht zu dicht), desto schneller. Laubbäume wachsen auf Gras schneller, " \
		+ "Bambus nur auf Gras. Palmen wachsen nur auf Sand, dort aber um die Hälfte schneller " \
		+ "als die Tanne. Die Försterei pflanzt neue Bäume.\n\n"
	t += _h("Mana und Zauber")
	t += "Mana entsteht aus deiner Bevölkerung (bis 100 Anhänger zählt jeder voll, darüber weniger). " \
		+ "Vom Einkommen gehen zuerst Unterhaltskosten ab (Försterei, Ausbildung, Ritualkammer, lebende " \
		+ "Goleminnen), der Rest lädt " \
		+ "gleichzeitig alle eingeschalteten Zauber, die noch nicht voll sind. Ein Rechtsklick auf " \
		+ "einen Zauber schaltet sein Aufladen ein oder aus. Mana, das niemand aufnimmt, verfällt.\n" \
		+ "Nur die Schamanin zaubert. Liegt das Ziel außerhalb ihrer Reichweite, läuft sie erst hin. " \
		+ "Stirbt sie, kehrt sie nach kurzer Zeit am Reinkarnationsplatz zurück — solange der Stamm noch " \
		+ "Anhänger hat. Wer eine gegnerische Schamanin tötet, bekommt %d %% der Mana, die ihr Stamm in " \
		% roundi(Balance.SHAMAN_KILL_MANA_MINUTE_SHARE * 100.0) + "einer Minute erzeugt.\n" \
		+ "Im Skirmish wählt jeder Stamm eine von vier Schamaninnen — Werwölfin, Harpie, Fuchsmagierin " \
		+ "oder Lamia. Jede hat eigene Gaben für sich und ihren Stamm (Reiter „Einheiten“).\n\n"
	t += _h("Kampf")
	t += "Nahkämpfer schlagen, treten und schubsen; Feuerkrieger und Katapulte schießen. " \
		+ "Verletzte Einheiten heilen sich nach einer Weile ohne Kampf selbst. " \
		+ "Panik (Insektenschwarm, Brand), Rollen und Schleudern machen eine Einheit kurz unsteuerbar. " \
		+ "Wasser ist tödlich: wer hineinfällt oder hineinrollt, ertrinkt (nur Goleminnen ab %s m waten hindurch).\n" \
		% _num(Balance.GOLEM_WATER_WALK_HEIGHT) \
		+ "Prediger bekehren Gegner zum eigenen Stamm; eine kämpfende gegnerische Schamanin in der Nähe " \
		+ "unterbricht ihre Predigt.\n\n"
	t += _h("Gebäude, Schaden und Reparatur")
	t += "Gebaut wird mit Holz, das Braves anliefern. Beschädigte Gebäude haben Zerstörungsstufen: " \
		+ "ab der ersten Stufe produzieren sie nichts mehr, bis Arbeiter sie reparieren (Rechtsklick). " \
		+ "Nahkämpfer können in feindliche Gebäude eindringen und sie von innen abreißen.\n\n"
	t += _h("Spielstand")
	t += "F5 speichert schnell, F8 lädt den Schnellspielstand. Gespeicherte Partien lassen sich " \
		+ "im Hauptmenü unter „Spielstand laden“ fortsetzen."
	return t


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
			return "Bis zu %d Arbeiter pflanzen Setzlinge in der Umgebung. Kostet Mana-Unterhalt je Arbeiter." \
				% Forester.WORKER_SLOTS
		&"workshop":
			return "Arbeiter bauen hier Katapulte und Feuerrammen aus angeliefertem Holz — " \
				+ "welche, legen die Fertigungsschalter in der Werkstatt fest (gelten für alle Werkstätten; beide an: im Wechsel)."
		&"fireram_workshop":
			return "Ausgemustert: wird nicht mehr gebaut. Bestehende Werkstätten bauen weiter Feuerrammen."
		&"airship_wharf":
			return "Nur Techniker arbeiten hier; sie fällen auch selbst Holz dafür. Sie bauen " \
				+ "Luftschiffe und Bolzenwerfer (Fertigungsschalter wie bei der Werkstatt). " \
				+ "Baubar, solange eine fertige Ausbildungshalle steht."
		&"watchtower":
			return "%d Plätze für Kampfeinheiten oder die Schamanin (keine Braves). Wer darin steht, " \
				% Watchtower.CREW_CAPACITY \
				+ "schießt, predigt oder zaubert mit +%s m Reichweite und ist geschützt." \
				% _num(Watchtower.TOWER_RANGE_BONUS) \
				+ " Krieger darin sind geschützte Reserve. Solange er besetzt ist, kann keine gegnerische " \
				+ "Schamanin auf ein Ziel in %s m Umkreis zaubern " % _num(Watchtower.SPELL_WARD_RADIUS) \
				+ "(bei Flächenzaubern zählt der Mittelpunkt; wo sie selbst steht, ist egal)."
		&"wood_depot":
			return "Kleines Holzlager für %d Holz — kurze Wege beim Bauen." % WoodDepot.CAPACITY
		&"ritual_chamber":
			return ("Braves gehen hinein und kommen nicht wieder heraus. Je %d Opfer gibt es eine Belohnung. " \
				+ "Ein Schalter (gilt für alle Kammern) wählt: [b]Golemin[/b] — eine lebende Golemin oder " \
				+ "Dämonengolemin bekommt einen Kill (sie wächst und heilt davon); ohne lebende Golemin gibt es " \
				+ "automatisch Mana, bis wieder eine beschworen ist. [b]Mana[/b] — %d Mana gehen in einen zufälligen " \
				+ "eingeschalteten Zauber mit höchstens %d Ladungen, der noch nicht voll ist (ist keiner " \
				+ "eingeschaltet, in irgendeinen solchen). Baubar, solange ein fertiger Tempel oder " \
				+ "Feuertempel steht.") % [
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
	var detail: String = " (%s s)" % _num(time / factor) if time > 0.0 else ""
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
		&"ritual_chamber":
			return Balance.RITUAL_CHAMBER_TRAINING_TIME
	return 0.0


## The totem of the volcano world: not in the build menu, so it has its own text.
static func totem_text() -> String:
	return ("Jeder Stamm hat von Beginn an eines; es ist unzerstörbar. Braves gehen hinein und kommen nicht " \
		+ "wieder heraus. Ein Opfer hält die Welt %s lang ruhig. Läuft die Zeit ohne Opfer ab, brechen " \
		+ "alle %d s Vulkane um die eigene Siedlung aus, jeder näher als der vorige, bis wieder geopfert wird. " \
		+ "Das gilt für jeden Stamm. In der Mitte der Karte brechen immer wieder Vulkane aus.") % [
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
		t += _entry(String(e["name"]), "%d Holz" % int(e["wood_cost"]), text, e["id"])
	t += _entry("Totem", "nur Karte Vulkanwelt", totem_text(), &"totem")
	t += _entry("Reinkarnationsplatz", "nicht baubar",
		("Hier kehrt die Schamanin nach ihrem Tod zurück. Er ist unverwundbar und kein Ziel; hat der Stamm " \
		+ "keine Anhänger mehr, versinkt er. Bei der Harpie liegt hier ab Minute %d alle %s s neues Holz.") \
		% [int(Balance.HARPY_WOOD_START / 60.0), _num(Balance.HARPY_WOOD_INTERVAL)],
		&"reincarnation_site")
	return t


static func units_page() -> String:
	var t: String = _h("Anhänger")
	t += _entry("Brave", "%d Leben" % Balance.BRAVE_HP,
		"Der Arbeiter: fällt Bäume, trägt Holz, baut und repariert, bewohnt Hütten. " \
		+ "Kämpft, wenn er angegriffen wird; untätig greift er auch Gegner an, die ihm auf %s m nahe kommen. " \
		% _num(Balance.BRAVE_IDLE_AGGRO_RADIUS) \
		+ "Wird in Gebäuden zu den anderen Anhängern ausgebildet (nicht zur Schamanin).", &"brave")
	t += _entry("Krieger", "%d Leben" % Balance.WARRIOR_HP,
		"Der stärkste Nahkämpfer. Ausbildung in der Kaserne.", &"warrior")
	t += _entry("Feuerkrieger", "%d Leben, %s m Reichweite" % [Balance.FIREWARRIOR_HP,
			_num(Balance.FIREWARRIOR_FIRE_RANGE)],
		"Wirft Feuerbälle mit kleinem Flächenschaden — stark gegen dichte Gruppen. Ausbildung im Feuertempel.",
		&"firewarrior")
	t += _entry("Prediger", "%d Leben, %s m Reichweite" % [Balance.PREACHER_HP,
			_num(Balance.PREACHER_CONVERT_RANGE)],
		"Bekehrt Gegner zum eigenen Stamm, statt zu kämpfen. Ausbildung im Tempel.", &"preacher")
	t += _entry("Techniker", "%d Leben" % Balance.TECHNICIAN_HP,
		"Baut und repariert wie ein Brave, fällt aber keine Bäume, trägt kein Holz und bemannt keine Hütte, " \
		+ "Försterei oder Werkstatt. An Bord eines Fahrzeugs macht er es " \
		+ "schneller und stärker. Ausbildung in der Ausbildungshalle.", &"technician")
	t += _entry("Schamanin", "%d Leben" % Balance.SHAMAN_HP,
		"Die einzige Zauberin des Stammes, auch im Nahkampf kräftig. Immun gegen Panik und Hypnose. " \
		+ "So spielt sie in den Überleben-Szenarien, ohne besondere Gaben.", &"shaman")
	t += shamans_section()
	t += _h("Fahrzeuge")
	t += "Fahrzeuge brauchen Besatzung (Rechtsklick mit Einheiten darauf). Ein leeres Fahrzeug kann " \
		+ "jeder Stamm übernehmen; bleibt es %s s ohne Besatzung, zerfällt es. " % _num(CrewedVehicle.UNCREWED_LIFETIME) \
		+ "Fahrzeuge zählen nicht zur Bevölkerung. Der Knopf „Mit Technikern " \
		+ "besetzen“ im Besatzungsreiter holt freie Techniker aus %s m Umkreis an Bord: sie tauschen mit " \
		% _num(Balance.VEHICLE_TECH_SWAP_RADIUS) \
		+ "der übrigen Besatzung den Platz und füllen freie Plätze auf — nicht während eines Kampfes.\n\n"
	t += _entry("Katapult", "Reichweite %s–%s m" % [_num(Balance.SIEGE_MIN_RANGE), _num(Balance.SIEGE_FIRE_RANGE)],
		"Schießt Steine mit Flächenschaden (auch auf eigene Leute!) und beschädigt Gebäude. " \
		+ "Mehr Besatzung schießt schneller. Gebaut in der Werkstatt.", &"siege")
	t += _entry("Feuerramme", "Reichweite %s m" % _num(Balance.FIRERAM_FIRE_RANGE),
		"Langsamer Flammenwerfer: setzt alles vor sich in Brand — Einheiten, Gebäude, Bäume. " \
		+ "Gebaut in der Werkstatt.", &"fireram")
	t += _entry("Luftschiff", "",
		"Fliegt geradeaus über Wasser und Berge und trägt bis zu sechs Passagiere, auch die Schamanin. " \
		+ "Im Stand kämpfen Feuerkrieger und Prediger vom Deck mit Reichweitenbonus. Treffer können es abstürzen lassen. " \
		+ "Gebaut in der Luftschiffwerft.", &"airship")
	t += _entry("Bolzenwerfer", "Reichweite %s–%s m, %d Besatzung" % [_num(Balance.FLAK_MIN_RANGE),
			_num(Balance.FLAK_FIRE_RANGE), Balance.FLAK_MAX_CREW],
		("Schnellfeuer-Armbrust auf Rädern. Zum Schießen wird sie abgestellt, zum Fahren wieder " \
		+ "aufgenommen. Ein Bolzen macht %d Schaden und durchschlägt bis zu %d Einheiten; Gelände und " \
		+ "Gebäude halten ihn auf, auch eigene Leute werden getroffen. Nach %d Schuss lädt sie nach. " \
		+ "Gebaut in der Luftschiffwerft.") % [Balance.FLAK_BOLT_DAMAGE, Balance.FLAK_BOLT_MAX_HITS,
			Balance.FLAK_MAGAZINE], &"flak")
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
	return t


## The four skirmish shamans (phase 10n): what each brings herself and her tribe.
static func shamans_section() -> String:
	var t: String = _h("Schamaninnen im Skirmish")
	t += "Im Skirmish wählt jeder Stamm seine Schamanin (auch zufällig). Sie zaubert wie jede " \
		+ "Schamanin; dazu hat sie Gaben. Die Gaben für den Stamm gelten immer, auch während sie " \
		+ "tot ist — nur Holz und Mana bringt sie bloß, solange sie lebt. Die KI baut ihr Dorf " \
		+ "nach ihrer Schamanin.\n\n"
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
			return ("[b]Selbst:[/b] %d Leben mehr, %d %% schneller, doppelte Nahkampfstärke; sie heilt " \
				+ "immer %s Leben/s, auch mitten im Kampf. [b]Stamm:[/b] Die Kaserne bildet doppelt so " \
				+ "schnell aus (%s s je Krieger, also auch das halbe Mana), die Försterei pflanzt doppelt " \
				+ "so schnell.") % [Balance.WEREWOLF_EXTRA_HP,
					roundi((Balance.WEREWOLF_SPEED_MULT - 1.0) * 100.0), _num(Balance.WEREWOLF_REGEN),
					_num(Balance.WARRIOR_CAMP_TRAINING_TIME / 2.0)]
		ShamanKind.HARPY:
			return ("[b]Stamm:[/b] Werkstatt und Luftschiffwerft bauen doppelt so schnell, die " \
				+ "Ausbildungshalle bildet Techniker in %s s aus. Ab Minute %d legt sie alle %s s %d Holz " \
				+ "an den Reinkarnationsplatz, solange sie lebt.") % [
					_num(Balance.TRAINING_HALL_TRAINING_TIME / 2.0), int(Balance.HARPY_WOOD_START / 60.0),
					_num(Balance.HARPY_WOOD_INTERVAL), Balance.HARPY_WOOD_AMOUNT]
		ShamanKind.FOX_MAGE:
			return ("[b]Selbst:[/b] Sie kehrt nach %s s statt %s s zurück, und wer sie tötet, bekommt " \
				+ "kein Mana. [b]Stamm:[/b] +%s Mana/s, solange sie lebt; die Ritualkammer braucht " \
				+ "%s s je Opfer und kostet damit nur halb so viel Mana.") % [
					_num(Balance.FOX_MAGE_RESPAWN_TIME), _num(Balance.SHAMAN_RESPAWN_TIME),
					_num(Balance.FOX_MAGE_MANA_RATE), _num(Balance.RITUAL_CHAMBER_TRAINING_TIME / 2.0)]
		ShamanKind.LAMIA:
			return ("[b]Stamm:[/b] Tempel und Feuertempel bilden doppelt so schnell aus (Prediger %s s, " \
				+ "Feuerkrieger %s s). Ihre Leute heilen außerhalb des Kampfes %s statt %s Leben/s " \
				+ "(Goleminnen und Fahrzeuge nicht). Feindliche Prediger brauchen an ihnen %s-mal so lang.") % [
					_num(Balance.TEMPLE_TRAINING_TIME / 2.0),
					_num(Balance.FIREWARRIOR_CAMP_TRAINING_TIME / 2.0),
					_num(Balance.REGEN_RATE + Balance.LAMIA_REGEN_BONUS), _num(Balance.REGEN_RATE),
					_num(Balance.LAMIA_CONVERT_TIME_MULT)]
	return ShamanKind.description(kind)


## The demon golem is summoned with DEMON_GOLEM_START_STEPS growth steps (5 m), not at DEMON_GOLEM_START_HEIGHT.
static func demon_start_height() -> float:
	return DemonGolem.height_for_steps(Balance.DEMON_GOLEM_START_STEPS)


static func demon_start_hp() -> int:
	return Balance.DEMON_GOLEM_HP + Balance.DEMON_GOLEM_GROWTH_MAX_HP * Balance.DEMON_GOLEM_START_STEPS


## What all three golems share (values from Balance).
static func golems_intro() -> String:
	return ("Beschworene Riesinnen (Zauber). Sie zählen nicht zur Bevölkerung, lassen sich weder bekehren " \
		+ "noch hypnotisieren, geraten nicht in Panik und trampeln (ab ihrer ersten Stufe) Gegner nieder, " \
		+ "über die sie laufen. " \
		+ "Je größer sie werden, desto mehr Leben, Schaden, Reichweite und Ziele je Schlag haben sie. " \
		+ "[b]Unterhalt:[/b] Solange eine lebt, kostet sie %d %% des Mana-Einkommens deines Stammes plus " \
		+ "%s Mana je Sekunde (die Genesisgolemin %d %%); das geht vom Einkommen ab, bevor die Zauber laden.\n" \
		+ "[b]Ab %s m[/b] lässt sie sich mit %s hinsetzen und wieder aufrichten (im Sitzen kämpft sie mit " \
		+ "eigenen Angriffen), " \
		+ "sie ebnet den Boden unter sich ein, ertrinkt nicht mehr und watet durchs Wasser. " \
		+ "[b]Gerade Wege:[/b] Wer so läuft, den halten Gebäude, Bäume und steile Hänge nicht auf — nur " \
		+ "Meer, Kartenrand und Stufen von mehr als %d %% ihrer Körpergröße auf einem Meter Weg. " \
		+ "Blitze treffen Goleminnen doppelt und Feuer brennt voll, bis sie ausgewachsen und damit " \
		+ "gehärtet sind.\n\n") % [
			roundi(Balance.GOLEM_MANA_UPKEEP_SHARE * 100.0), _num(Balance.GOLEM_MANA_UPKEEP_FLAT),
			roundi(Balance.GENESIS_GOLEM_MANA_UPKEEP_SHARE * 100.0), _num(Balance.GOLEM_SIT_MIN_HEIGHT),
			InputSettings.key_display_name(&"golem_sit_toggle"),
			roundi(Balance.GOLEM_GIANT_STEP_SHARE * 100.0)]


static func golem_text() -> String:
	var giant_kills: int = Golem.kills_for_level(Balance.GOLEM_MAX_LEVEL)
	return ("Steigt durch Kills in %d Stufen auf (Stufe 1 nach %d, Stufe %d nach %d Kills; auch ein zerstörtes " \
		+ "Gebäude zählt); ab Stufe 1 läuft sie durch Einheiten hindurch. Jeder Kill heilt %d Leben und verlängert ihre Lebenszeit um %s s, jede Stufe um " \
		+ "%s s. Ab Stufe %d lebt sie unbegrenzt und schlägt nach Luftschiffen. Auf Stufe %d (%s m) ist sie " \
		+ "die Gigantin: sie trampelt auch Gebäude nieder, trifft Fahrzeuge und läuft gerade Wege. Danach wächst " \
		+ "sie mit weiteren Kills bis %s m (nach %d Kills) und ist dann gehärtet.") % [
			Balance.GOLEM_MAX_LEVEL, Golem.kills_for_level(1), Balance.GOLEM_MAX_LEVEL, giant_kills,
			Balance.GOLEM_HP_PER_KILL, _num(Balance.GOLEM_LIFE_PER_KILL), _num(Balance.GOLEM_LEVEL_LIFETIME),
			Balance.GOLEM_FINAL_BONUS_LEVEL, Balance.GOLEM_MAX_LEVEL,
			_num(Balance.GOLEM_HEIGHT * Golem.size_factor_for(Balance.GOLEM_MAX_LEVEL)),
			_num(Balance.GOLEM_MAX_HEIGHT),
			giant_kills + Golem.kills_for_growth_steps(Golem.max_growth_steps())]


static func demon_golem_text() -> String:
	var last_alive: float = DemonGolem.height_for_steps(DemonGolem.max_steps() - 1)
	return ("Hat keine Stufen: sie wächst mit Kills um je %s m — anfangs alle %d Kills, bis %s m braucht " \
		+ "jeder Schritt mehr, danach wieder weniger. Jeder Kill heilt sie um so viel, wie das Opfer Leben " \
		+ "hatte (die Hälfte sofort, den Rest über %s s). Sie ist %d %% schneller als eine Golemin gleicher " \
		+ "Größe. Ab %s m schlägt sie nach Luftschiffen, ab %s m läuft sie durch Einheiten, trampelt Gebäude " \
		+ "nieder, trifft Fahrzeuge und läuft gerade Wege. Sie wird nie gehärtet. [b]Bei %s m zerfällt sie[/b] " \
		+ "(nach %d Kills) — lebend wird sie höchstens %s m groß.") % [
			_num(Balance.DEMON_GOLEM_GROWTH_HEIGHT), DemonGolem.kills_for_step(Balance.DEMON_GOLEM_START_STEPS + 1),
			_num(Balance.DEMON_GOLEM_SLOW_HEIGHT), _num(Balance.DEMON_GOLEM_KILL_HEAL_DURATION),
			roundi(Balance.DEMON_GOLEM_ATTACK_SPEEDUP * 100.0), _num(Balance.DEMON_GOLEM_AIR_HEIGHT),
			_num(Balance.DEMON_GOLEM_GIANT_HEIGHT), _num(Balance.DEMON_GOLEM_MAX_HEIGHT),
			DemonGolem.kills_for_steps(DemonGolem.max_steps()), _num(last_alive)]


static func genesis_golem_text() -> String:
	var top: int = GenesisGolem.max_stage()
	return ("Wächst nicht durch Kills. Jeder Brave, den deine Hütten erzeugen, geht an sie und heilt sie; " \
		+ "nach %d Braves hat sie Stufe %d erreicht (%s m). Ab Stufe %d läuft sie durch Einheiten und schlägt " \
		+ "nach Luftschiffen, ab %s m trampelt sie Gebäude nieder und läuft gerade Wege. Sie fällt Bäume mit " \
		+ "einem Schlag (%d %% mehr Holz) und trägt das Holz bei sich; Braves holen es ab und bringen es in " \
		+ "Holzstationen. Bleibt es %s s liegen, isst sie es und wächst weiter bis %s m — dort ist sie " \
		+ "gehärtet. Sie bemerkt Gegner erst auf halbe Entfernung; ein zerstörtes Gebäude oder Fahrzeug bringt " \
		+ "ihr die Hälfte seines Holzes (abgerundet).") % [
			GenesisGolem.braves_for_stage(top), top, _num(GenesisGolem.stage_height(top)),
			Balance.GENESIS_GOLEM_GIANT_STAGE, _num(Balance.GENESIS_GOLEM_STRUCTURE_TRAMPLE_HEIGHT),
			roundi(Balance.GENESIS_GOLEM_HARVEST_BONUS * 100.0), _num(Balance.GENESIS_GOLEM_WOOD_IDLE_TIME),
			_num(Balance.GENESIS_GOLEM_MAX_HEIGHT)]


## Hand-written effect descriptions per spell id.
static func _spell_text(id: StringName) -> String:
	match id:
		&"fireball":
			return "Ein Feuerball, der das Ziel verfolgt: wenig Schaden, aber er wirbelt eine ganze Gruppe " \
				+ "durch die Luft und unterbricht Kämpfe und Arbeit. Bäume fangen Feuer."
		&"lightning":
			return "Schlägt ein: ein Gebäude verliert zwei Zerstörungsstufen, sonst trifft er die nächste " \
				+ "feindliche Einheit schwer und schleudert die Nachbarn weg. Luftschiffe stürzen ab, Katapulte " \
				+ "und Feuerrammen fangen Feuer, ebenso Bäume."
		&"swarm":
			return "Ein Insektenschwarm zieht umher, versetzt gegnerische Einheiten in Panik und macht leichten " \
				+ "Schaden. Schamaninnen geraten nicht in Panik."
		&"landbridge":
			return "Hebt einen breiten Landstreifen von der Schamanin zum Ziel an — eine Brücke über Wasser " \
				+ "oder eine gerade Rampe an Land."
		&"tornado":
			return "Ein wandernder Wirbel, der Einheiten hochreißt und Gebäude Stufe um Stufe zerlegt."
		&"earthquake":
			return "Der Boden bricht entlang einer Linie auf (%s m Radius): Gebäude verlieren zwei Stufen, " \
				% _num(Balance.EARTHQUAKE_RADIUS) + "Einheiten nehmen Schaden, kurz fließt Lava."
		&"volcano":
			return "Hebt einen bleibenden Berg mit Krater (%s m Radius), um den eine Weile Lava brennt — " \
				% _num(Balance.VOLCANO_RADIUS) + "auch eigene Einheiten."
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
			return "Ein riesiger Wirbel (%s m Radius) mit %d kleinen Tornados um sich herum." \
				% [_num(Balance.SUPERTORNADO_RADIUS), Balance.SUPERTORNADO_SATELLITE_COUNT]
		&"hypnosis":
			return "Gegner in einem Quadrat von %s m gehören %s s lang dir und lassen sich steuern." \
				% [_num(Balance.HYPNOSIS_AREA_SIZE), _num(Balance.HYPNOSIS_DURATION)]
		&"golem":
			return "Beschwört eine Golemin (%s m) mit begrenzter Lebenszeit, die durch Kills aufsteigt und bis " \
				% _num(Balance.GOLEM_HEIGHT) + "%s m wächst. Kostet Unterhalt, solange sie lebt." \
				% _num(Balance.GOLEM_MAX_HEIGHT)
		&"demon_golem":
			return "Beschwört eine Dämonengolemin (%s m), die mit jedem Kill wächst und bei %s m zerfällt. " \
				% [_num(demon_start_height()), _num(Balance.DEMON_GOLEM_MAX_HEIGHT)] \
				+ "Kostet Unterhalt, solange sie lebt."
		&"genesis_golem":
			return "Beschwört eine Genesisgolemin (%s m), die durch Braves und Holz bis %s m wächst. " \
				% [_num(Balance.GENESIS_GOLEM_START_HEIGHT), _num(Balance.GENESIS_GOLEM_MAX_HEIGHT)] \
				+ "Kostet Unterhalt, solange sie lebt."
		&"tree_growth":
			return ("Für %s s wachsen Bäume in einem Kreis von %s m Durchmesser doppelt so schnell, und " \
				+ "neue Bäume entstehen dort doppelt so oft. Mehrere Zauber am selben Ort verdoppeln weiter " \
				+ "(×2, ×4, ×8); jeder läuft für sich ab.") % [
					_num(Balance.TREE_GROWTH_SPELL_DURATION), _num(Balance.TREE_GROWTH_SPELL_RADIUS * 2.0)]
	return ""


static func spells_page() -> String:
	var t: String = _h("Zauber")
	t += "Zauber im Reiter „Zauber“ (Stern-Symbol) oder per Taste wählen und mit Linksklick zielen; Rechtsklick oder Esc " \
		+ "bricht ab. Zauber mit Wirkbereich zeigen ihn am Mauszeiger. Kein Zauber hat eine Abklingzeit: " \
		+ "jede gespeicherte Ladung ist sofort einsetzbar.\n\n"
	var by_id: Dictionary = {}
	for s in Spell.create_player_set():
		by_id[s.id] = s
	for e in Sidebar.default_spell_entries():
		var s: Spell = by_id.get(e["id"], null)
		var facts: String = "Taste %s" % String(e.get("hotkey", ""))
		if s != null:
			facts = "%s Mana je Ladung, %d Ladungen, %s m Reichweite · %s" % [
				_num(s.charge_cost), s.max_charges, _num(s.cast_range), facts]
		t += _entry(String(e["name"]), facts, _spell_text(e["id"]),
			SPELL_IMAGES.get(e["id"], &""))
	return t


static func controls_page() -> String:
	var t: String = _h("Maus")
	t += "Linksklick wählt aus, Ziehen wählt mehrere. Rechtsklick gibt den Befehl: laufen, angreifen, " \
		+ "Baum fällen, Gebäude betreten oder bemannen. Mit Umschalt reihen sich Befehle ein. " \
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
