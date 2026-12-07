class_name Handbook extends Control

## Ingame-Handbuch (Nutzervorgabe 2026-12-06): erklaert das Spiel allgemein, die
## Gebaeude, die Einheiten und die Zauber. Erreichbar aus dem Hauptmenue und aus dem
## Pausenmenue; ein Overlay ueber allem, das auch bei pausiertem Spiel laeuft.
##
## Alle Zahlen (Holz, Mana, Ladungen, Reichweiten, Leben, Ausbildungszeiten) kommen
## live aus Balance bzw. den Registern der Seitenleiste (Sidebar.default_build_entries,
## default_spell_entries, Spell.create_player_set) — das Handbuch veraltet also nicht,
## wenn sich Werte aendern. Nur die Beschreibungstexte sind von Hand geschrieben.

signal closed

const TAB_TITLES: Array[String] = ["Spiel", "Gebäude", "Einheiten", "Zauber", "Steuerung"]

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
	box.custom_minimum_size = Vector2(860, 620)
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


static func _entry(name: String, facts: String, text: String) -> String:
	var out: String = "[color=#f2d27a][b]%s[/b][/color]" % name
	if facts != "":
		out += "   [color=#a8a39a]%s[/color]" % facts
	return out + "\n" + text + "\n\n"


static func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return String.num(v, 1).replace(".", ",")


static func game_page() -> String:
	var t: String = _h("Ziel")
	t += "Du führst einen Stamm mit seiner Schamanin. Im Skirmish kämpfst du gegen KI-Stämme: " \
		+ "besiegt ist ein Stamm, der keine Einheit mehr hat (Fahrzeuge zählen dabei nicht). " \
		+ "In den Überleben-Szenarien hältst du eine kleine Basis gegen Wellen von Gegnern.\n\n"
	t += _h("Bevölkerung")
	t += "Braves entstehen in Hütten — aber nur, wenn Braves in der Hütte wohnen (Besatzung). " \
		+ "Je mehr Besatzung, desto schneller. Hütten lassen sich in %d Stufen ausbauen " \
		% Balance.HUT_MAX_UPGRADE_STAGE \
		+ "(Plätze %s). Der Wachstumsregler bestimmt, ob Hütten leer, minimal oder voll besetzt werden. " \
		% ", ".join(Balance.HUT_CAPACITY_PER_STAGE.map(func(v: int) -> String: return str(v))) \
		+ "Ein Stamm hat höchstens %d Einheiten.\n\n" % Balance.TRIBE_MAX_UNITS
	t += _h("Holz")
	t += "Holz ist die einzige Ressource zum Anfassen. Braves fällen Bäume und tragen das Holz " \
		+ "zur Baustelle, zur Werkstatt oder in eine Holzstation. Ein Baum wächst in %d Stufen " \
		% Balance.TREE_YIELDS.size() \
		+ "(etwa %s s je Stufe) und bringt je Stufe ein Holz mehr. Wälder vermehren sich von selbst: " \
		% _num(Balance.TREE_GROWTH_TIME) \
		+ "je dichter (aber nicht zu dicht), desto schneller. Laubbäume wachsen auf Gras schneller, " \
		+ "Bambus nur auf Gras. Die Försterei pflanzt neue Bäume.\n\n"
	t += _h("Mana und Zauber")
	t += "Mana entsteht aus deiner Bevölkerung (bis 100 Anhänger zählt jeder voll, darüber weniger). " \
		+ "Vom Einkommen gehen zuerst Unterhaltskosten ab (Försterei, Ausbildung), der Rest lädt " \
		+ "gleichzeitig alle eingeschalteten Zauber, die noch nicht voll sind. Ein Rechtsklick auf " \
		+ "einen Zauber schaltet sein Aufladen ein oder aus. Mana, das niemand aufnimmt, verfällt.\n" \
		+ "Nur die Schamanin zaubert. Liegt das Ziel außerhalb ihrer Reichweite, läuft sie erst hin. " \
		+ "Stirbt sie, kehrt sie nach kurzer Zeit am Reinkarnationsplatz zurück.\n\n"
	t += _h("Kampf")
	t += "Nahkämpfer schlagen, treten und schubsen; Feuerkrieger und Katapulte schießen. " \
		+ "Verletzte Einheiten heilen sich nach einer Weile ohne Kampf selbst. " \
		+ "Panik (Insektenschwarm, Brand), Rollen und Schleudern machen eine Einheit kurz unsteuerbar. " \
		+ "Wasser ist tödlich: wer hineinfällt oder hineinrollt, ertrinkt.\n" \
		+ "Prediger bekehren Gegner zum eigenen Stamm; eine kämpfende Schamanin in der Nähe " \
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
			return "Arbeiter bauen hier Katapulte aus angeliefertem Holz."
		&"fireram_workshop":
			return "Arbeiter bauen hier Feuerrammen aus angeliefertem Holz."
		&"airship_wharf":
			return "Arbeiter bauen hier Luftschiffe aus angeliefertem Holz."
		&"watchtower":
			return "%d Plätze für Kampfeinheiten oder die Schamanin (keine Braves). Wer darin steht, " \
				% Watchtower.CREW_CAPACITY \
				+ "schießt, predigt oder zaubert mit +%s m Reichweite und ist geschützt." \
				% _num(Watchtower.TOWER_RANGE_BONUS) \
				+ " Solange er besetzt ist, kann keine gegnerische Schamanin in %s m Umkreis zaubern " \
				% _num(Watchtower.SPELL_WARD_RADIUS) \
				+ "(bei Flächenzaubern zählt der Mittelpunkt)."
		&"wood_depot":
			return "Kleines Holzlager für %d Holz — kurze Wege beim Bauen." % WoodDepot.CAPACITY
		&"ritual_chamber":
			return ("Braves gehen hinein und kommen nicht wieder heraus. Je %d Opfer gibt es eine Belohnung. " \
				+ "Ein Schalter (gilt für alle Kammern) wählt: [b]Golemin[/b] — eine lebende Golemin oder " \
				+ "Dämonengolemin bekommt einen Kill (sie wächst und heilt davon); ohne lebende Golemin gibt es " \
				+ "automatisch Mana, bis wieder eine beschworen ist. [b]Mana[/b] — %d Mana gehen in einen zufälligen " \
				+ "eingeschalteten Zauber mit höchstens %d Ladungen.") % [
					Balance.RITUAL_CHAMBER_BRAVES_PER_REWARD, int(Balance.RITUAL_CHAMBER_MANA_REWARD),
					Balance.RITUAL_CHAMBER_MANA_MAX_CHARGES]
	return ""


static func buildings_page() -> String:
	var t: String = _h("Gebäude")
	t += "Bauen: Gebäude im Reiter „Gebäude“ (Haus-Symbol) wählen, platzieren (R dreht, der Eingang zeigt nach Süden) " \
		+ "— Braves liefern das Holz und bauen. Rechtsklick mit einem Gebäude setzt seinen Sammelpunkt.\n\n"
	for e in Sidebar.default_build_entries():
		t += _entry(String(e["name"]), "%d Holz" % int(e["wood_cost"]), _building_text(e["id"]))
	t += _entry("Reinkarnationsplatz", "nicht baubar",
		"Hier kehrt die Schamanin nach ihrem Tod zurück. Einheiten können ihn nicht stürmen.")
	return t


static func units_page() -> String:
	var t: String = _h("Anhänger")
	t += _entry("Brave", "%d Leben" % Balance.BRAVE_HP,
		"Der Arbeiter: fällt Bäume, trägt Holz, baut und repariert, bewohnt Hütten. " \
		+ "Kämpft nur, wenn er angegriffen wird. Wird in Gebäuden zu allen anderen Anhängern ausgebildet.")
	t += _entry("Krieger", "%d Leben" % Balance.WARRIOR_HP,
		"Der stärkste Nahkämpfer. Ausbildung in der Kaserne.")
	t += _entry("Feuerkrieger", "%d Leben, %s m Reichweite" % [Balance.FIREWARRIOR_HP,
			_num(Balance.FIREWARRIOR_FIRE_RANGE)],
		"Wirft Feuerbälle mit kleinem Flächenschaden — stark gegen dichte Gruppen. Ausbildung im Feuertempel.")
	t += _entry("Prediger", "%d Leben, %s m Reichweite" % [Balance.PREACHER_HP,
			_num(Balance.PREACHER_CONVERT_RANGE)],
		"Bekehrt Gegner zum eigenen Stamm, statt zu kämpfen. Ausbildung im Tempel.")
	t += _entry("Techniker", "%d Leben" % Balance.TECHNICIAN_HP,
		"Baut und repariert wie ein Brave, fällt aber keine Bäume. An Bord eines Fahrzeugs macht er es " \
		+ "schneller und stärker. Ausbildung in der Ausbildungshalle.")
	t += _entry("Schamanin", "%d Leben" % Balance.SHAMAN_HP,
		"Die einzige Zauberin des Stammes, auch im Nahkampf kräftig. Immun gegen Panik und Hypnose.")
	t += _h("Fahrzeuge")
	t += "Fahrzeuge brauchen Besatzung (Rechtsklick mit Einheiten darauf). Ein leeres Fahrzeug kann " \
		+ "jeder Stamm übernehmen. Fahrzeuge zählen nicht zur Bevölkerung.\n\n"
	t += _entry("Katapult", "Reichweite %s–%s m" % [_num(Balance.SIEGE_MIN_RANGE), _num(Balance.SIEGE_FIRE_RANGE)],
		"Schießt Steine mit Flächenschaden (auch auf eigene Leute!) und beschädigt Gebäude. " \
		+ "Mehr Besatzung schießt schneller.")
	t += _entry("Feuerramme", "Reichweite %s m" % _num(Balance.FIRERAM_FIRE_RANGE),
		"Langsamer Flammenwerfer: setzt alles vor sich in Brand — Einheiten, Gebäude, Bäume.")
	t += _entry("Luftschiff", "",
		"Fliegt geradeaus über Wasser und Berge und trägt bis zu sechs Passagiere, auch die Schamanin. " \
		+ "Im Stand kämpfen Feuerkrieger und Prediger vom Deck mit Reichweitenbonus. Treffer können es abstürzen lassen.")
	t += _h("Goleminnen")
	t += "Beschworene Riesinnen (Zauber). Sie trampeln Gegner nieder und lassen sich mit V hinsetzen, " \
		+ "sobald sie groß genug sind. Blitze treffen sie doppelt.\n\n"
	t += _entry("Golemin", "%d Leben, %s s Lebenszeit" % [Balance.GOLEM_HP, _num(Balance.GOLEM_LIFETIME)],
		"Lebt nur begrenzt. Kills verlängern ihre Zeit und heben ihre Stufe (bis %d)." % Balance.GOLEM_MAX_LEVEL)
	t += _entry("Dämonengolemin", "%d Leben, keine Lebenszeit" % Balance.DEMON_GOLEM_HP,
		"Startet klein (%s m) und wächst mit jedem Kill weiter — mit der Größe steigen Schaden und Leben." \
		% _num(Balance.DEMON_GOLEM_START_HEIGHT))
	t += _entry("Genesisgolemin", "%d Leben, keine Lebenszeit" % Balance.GENESIS_GOLEM_HP,
		"Wächst nicht durch Kills, sondern durch die Braves, die deine Hütten erzeugen, und durch Holz: " \
		+ "sie fällt Bäume mit einem Schlag. Braves holen ihr Holz ab und bringen es in Holzstationen.")
	return t


## Hand-written effect descriptions per spell id.
static func _spell_text(id: StringName) -> String:
	match id:
		&"fireball":
			return "Ein Feuerball, der das Ziel verfolgt: wenig Schaden, aber er wirbelt eine ganze Gruppe " \
				+ "durch die Luft und unterbricht Kämpfe und Arbeit. Bäume fangen Feuer."
		&"lightning":
			return "Schlägt ein: ein Gebäude verliert zwei Zerstörungsstufen, sonst trifft er die nächste " \
				+ "feindliche Einheit schwer und schleudert die Nachbarn weg. Luftschiffe stürzen ab."
		&"swarm":
			return "Ein Insektenschwarm zieht umher und versetzt Einheiten in Panik."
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
				+ "bis %s m geraten Gegner in Panik." % _num(Balance.FIRESTORM_PANIC_RADIUS)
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
			return "Beschwört eine Golemin mit begrenzter Lebenszeit."
		&"demon_golem":
			return "Beschwört eine Dämonengolemin, die mit jedem Kill wächst."
		&"genesis_golem":
			return "Beschwört eine Genesisgolemin, die durch Braves und Holz wächst."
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
		t += _entry(String(e["name"]), facts, _spell_text(e["id"]))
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
