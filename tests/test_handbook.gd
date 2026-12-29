extends TestBase

## Ingame-Handbuch (Nutzervorgabe 2026-12-06): jede Seite hat Text, jedes Gebaeude
## und jeder Zauber der Seitenleiste steht drin, mit einer Beschreibung.


func test_every_page_has_text() -> void:
	for i in range(Handbook.TAB_TITLES.size()):
		check(Handbook.page_text(i).length() > 200, "page %s has text" % Handbook.TAB_TITLES[i])


func test_every_building_and_spell_is_described() -> void:
	var buildings: String = Handbook.buildings_page()
	for e in Sidebar.default_build_entries():
		check(buildings.contains(String(e["name"])), "%s listed" % e["name"])
		check(Handbook._building_text(e["id"]) != "", "%s described" % e["name"])
	var spells: String = Handbook.spells_page()
	for e in Sidebar.default_spell_entries():
		check(spells.contains(String(e["name"])), "%s listed" % e["name"])
		check(Handbook._spell_text(e["id"]) != "", "%s described" % e["name"])
	check(spells.contains("210 Mana"), "tree growth costs shown from the spell (210)")
	check(spells.contains("Kreis von 10 m Durchmesser 4-mal so schnell") and spells.contains("(×4, ×16, ×64)"),
		"tree growth: circle and factor shown from the balance values")


## Nutzervorgabe 2026-12-25: jeder Zauber hat ein Bild, jede Baumart und jede Tierart auch.
func test_every_spell_tree_and_animal_is_pictured() -> void:
	var spells: String = Handbook.spells_page()
	for e in Sidebar.default_spell_entries():
		var path: String = Handbook.image_path(Handbook.SPELL_IMAGES.get(e["id"], &""))
		check(path != "" and spells.contains(path), "spell %s pictured" % e["name"])
	var terrain: String = Handbook.terrain_page()
	for id in [&"tree_thorn", &"tree_magic_thorn", &"terrain_water", &"terrain_slope", &"terrain_decor",
			&"weather_fog", &"weather_rain", &"weather_storm"]:
		check(Handbook.image_path(id) != "" and terrain.contains(Handbook.image_path(id)), "%s pictured" % id)
	var idx: int = Handbook.TAB_TITLES.find("Tiere")
	check(idx >= 0 and Handbook.page_text(idx) == Handbook.animals_page(), "the tab shows the animals page")
	var animals: String = Handbook.animals_page()
	for id in [&"animal_deer", &"animal_stag", &"animal_monkey", &"animal_plague"]:
		check(Handbook.image_path(id) != "" and animals.contains(Handbook.image_path(id)), "%s pictured" % id)
	check(animals.contains("Rechtsklick auf ein Tier") and animals.contains("+25 %"), "hunting and its meat")


## Nutzervorgabe 2026-12-25: das Gebaeude heisst Tierzucht, nirgends mehr Tierfarm.
func test_animal_farm_is_called_tierzucht() -> void:
	for i in range(Handbook.TAB_TITLES.size()):
		check(not Handbook.page_text(i).contains("Tierfarm"), "page %s without the old name" % Handbook.TAB_TITLES[i])
	check(Handbook.buildings_page().contains("Tierzucht"), "the new name on the buildings page")


func test_golemin_naming() -> void:
	var units: String = Handbook.units_page()
	for name in ["Golemin", "Dämonengolemin", "Genesisgolemin"]:
		check(units.contains(name), "%s on the units page" % name)


## Nutzervorgabe 2026-12-07: Startgroessen, Maximalgroessen, Unterhalt und der Zerfall der Daemonengolemin
## stehen im Handbuch, aus Balance gerechnet.
func test_golem_sizes_upkeep_and_decay() -> void:
	var units: String = Handbook.units_page()
	check(units.contains("800 Leben, 4,7 m groß (bis 80 m)"), "golem: start and max size")
	check(units.contains("520 Leben, 5 m groß (bis 120 m)"), "demon golem: summoned at 5 m with 520 hp")
	check(units.contains("1000 Leben, 5 m groß (bis 100 m)"), "genesis golem: start and max size")
	check(units.contains("Bei 120 m zerfällt sie") and units.contains("478 Kills") and units.contains("119 m"),
		"demon golem decays at 120 m")
	check(units.contains("8 % des Mana-Einkommens") and units.contains("die Genesisgolemin 5 %"), "upkeep")
	check(Balance.GOLEM_SIT_MIN_HEIGHT == Balance.GOLEM_WATER_WALK_HEIGHT
		and Balance.GOLEM_FLATTEN_MIN_HEIGHT == Balance.GOLEM_WATER_WALK_HEIGHT,
		"sitting, levelling and wading start at the same height (one sentence in the handbook)")
	check(Handbook.demon_start_height() > Balance.DEMON_GOLEM_START_HEIGHT, "the demon is summoned above 2 m")
	check(Handbook._spell_text(&"demon_golem").contains("120 m zerfällt"), "spell text names the decay")


## Nutzervorgabe 2026-12-12: Bilder neben Gebaeuden, Einheiten und einigen Zaubern
## (tests/render_handbook_images.gd), die Schamaninnen mit ihren Gaben (seit 2026-12-19 sechs).
func test_pictures_next_to_the_entries() -> void:
	var buildings: String = Handbook.buildings_page()
	for e in Sidebar.default_build_entries():
		if e["id"] == &"fireram_workshop":
			continue   # retired, no picture
		check(Handbook.image_path(e["id"]) != "", "%s has a picture" % e["name"])
		check(buildings.contains(Handbook.image_path(e["id"])), "%s shows it" % e["name"])
	var units: String = Handbook.units_page()
	for id in [&"brave", &"warrior", &"firewarrior", &"preacher", &"technician", &"shaman",
			&"shaman_werewolf", &"shaman_harpy", &"shaman_fox_mage", &"shaman_lamia",
			&"shaman_dragon_maid", &"shaman_fairy_queen",
			&"golem", &"demon_golem", &"genesis_golem", &"siege", &"fireram", &"airship", &"flak"]:
		check(units.contains(Handbook.IMAGE_DIR + String(id) + ".png"), "%s pictured" % id)
	var spells: String = Handbook.spells_page()
	for id in Handbook.SPELL_IMAGES.keys():
		check(Handbook.image_path(Handbook.SPELL_IMAGES[id]) != "", "spell %s has a picture" % id)
		check(spells.contains(Handbook.image_path(Handbook.SPELL_IMAGES[id])), "spell %s shows it" % id)
	check(Handbook._entry("X", "", "y").find("[table") < 0, "no picture: plain entry as before")
	check(Handbook.image_tag(&"does_not_exist") == "", "a missing picture is left out")


func test_shamans_and_their_buildings() -> void:
	var units: String = Handbook.units_page()
	for kind in ShamanKind.SELECTABLE:
		check(units.contains(ShamanKind.display_name(kind)), "%s on the units page" % kind)
	check(units.contains("300 Leben, 4,8 m/s"), "werewolf facts from Balance")
	check(units.contains("immer 1 Leben/s") and units.contains("6 statt 5 Leben/s"), "lamia boons")
	check(units.contains("nach 10 s statt 20 s"), "fox mage respawn")
	check(units.contains("Bolzenwerfer"), "the crossbow flak is described")
	check(Handbook.shaman_speed_note(&"warrior_camp") == "Mit der Werwölfin doppelt so schnell (1 s).",
		"barracks note (%s)" % Handbook.shaman_speed_note(&"warrior_camp"))
	check(Handbook.shaman_speed_note(&"temple").contains("Lamia")
		and Handbook.shaman_speed_note(&"temple").contains("(2 s)"), "temple note")
	check(Handbook.shaman_speed_note(&"workshop") == "Mit der Harpie doppelt so schnell.", "workshop note")
	check(Handbook.shaman_speed_note(&"steam_factory") == "Mit der Harpie doppelt so schnell.", "steam factory note")
	check(Handbook.shaman_speed_note(&"hut") == "", "no note for the hut")
	check(Handbook.buildings_page().contains("Mit der Fuchsmagierin doppelt so schnell (0,75 s)."),
		"ritual chamber note on the page")


## Nutzervorgabe 2026-12-12 (Handbuch entschlackt): „Gigantin“ und „gehärtet“ sind einmal in der
## Einleitung erklärt; die drei Goleminnen nennen nur noch den Begriff.
func test_giant_and_hardened_are_explained_once() -> void:
	var intro: String = Handbook.golems_intro()
	check(intro.contains("[b]Gigantin:[/b]") and intro.contains("[b]Gehärtet:[/b]"), "both explained in the intro")
	check(intro.contains("Blitze treffen sie doppelt"), "lightning hits twice until hardened")
	for text in [Handbook.golem_text(), Handbook.demon_golem_text(), Handbook.genesis_golem_text()]:
		check(text.contains("[b]Gigantin[/b]"), "the golem text names the giant")
		check(not text.contains("gerade Wege") and not text.contains("Gebäude nieder"), "without repeating it")
	check(Handbook.golem_text().contains("[b]gehärtet[/b]") and Handbook.genesis_golem_text().contains("[b]gehärtet[/b]"),
		"golem and genesis golem get hardened")
	check(Handbook.demon_golem_text().contains("nie gehärtet"), "the demon never does")
	check(not Handbook.units_page().contains("nicht zur Schamanin"), "no word about the shaman not being trained")


## Nutzervorgabe 2026-12-12: Durchmarschieren steht einmal als Eigenschaft aller Goleminnen in der
## Einleitung, nicht bei einer einzelnen; dass sich die Genesisgolemin wehrt, steht nicht extra da.
func test_walking_through_units_is_a_trait_of_all_golemins() -> void:
	var intro: String = Handbook.golems_intro()
	check(intro.contains("[b]Durchmarschieren:[/b]") and intro.contains("alle Goleminnen durch Einheiten"),
		"the intro names it for all golemins")
	for text in [Handbook.golem_text(), Handbook.demon_golem_text(), Handbook.genesis_golem_text()]:
		check(not text.contains("durch Einheiten"), "no golem text repeats it")
	check(not Handbook.genesis_golem_text().contains("wehrt sie sich"), "the genesis golem's self-defence is not singled out")


## Nutzervorgabe 2026-12-12: Bilder der Effekte von Vulkan, Blitz, Feuerregen und Baumwachstum.
func test_more_spell_effect_pictures() -> void:
	var spells: String = Handbook.spells_page()
	for id in [&"volcano", &"lightning", &"firestorm", &"tree_growth"]:
		check(Handbook.SPELL_IMAGES.has(id), "spell %s has a picture id" % id)
		var path: String = Handbook.image_path(Handbook.SPELL_IMAGES.get(id, &""))
		check(path != "" and spells.contains(path), "spell %s shows its picture" % id)


## Nutzervorgabe 2026-12-12: eigener Reiter fuer Gelaende und Baeume.
func test_terrain_and_trees_page() -> void:
	var idx: int = Handbook.TAB_TITLES.find("Gelände")
	check(idx >= 0 and Handbook.page_text(idx) == Handbook.terrain_page(), "the tab shows the terrain page")
	var t: String = Handbook.terrain_page()
	for name in ["Wasser", "Sand", "Gras", "Fels", "Verbrannter Boden", "Hänge", "Bodendeko",
			"Nadelbaum", "Laubbaum", "Bambus", "Palme"]:
		check(t.contains(name), "%s on the terrain page" % name)
	for id in [&"terrain_sand", &"terrain_grass", &"terrain_rock", &"terrain_scorched",
			&"tree_standard", &"tree_leaf", &"tree_bamboo", &"tree_palm", &"tree_fern"]:
		check(Handbook.image_path(id) != "" and t.contains(Handbook.image_path(id)), "%s pictured" % id)
	check(t.contains("Wächst nur auf Sand") and t.contains("nur zum Ansehen"), "palm on sand only, decoration only to look at")
	check(t.contains("bis 2 Holz") and t.contains("bis 3 Holz") and t.contains("bis 4 Holz"), "wood per type from Balance")
	check(t.contains("75 %"), "palm share at the start from Balance")
	check(Handbook.page_text(Handbook.TAB_TITLES.find("Zauber")) == Handbook.spells_page(), "the other tabs moved along")
	check(Handbook.page_text(Handbook.TAB_TITLES.size() - 1) == Handbook.controls_page(), "controls stay last")
	check(t.contains("nur 0,75-mal"), "growth factors keep their two decimals")


## User request 2026-12-12: the vehicles show their lives (fire ram 3, airship 2
## and the lightning that destroys it at once), from Balance.
func test_vehicles_show_their_lives() -> void:
	var units: String = Handbook.units_page()
	check(units.contains("1 Leben, Reichweite %s–" % Handbook._num(Balance.SIEGE_MIN_RANGE)),
		"catapult: one life")
	check(units.contains("%d Leben, Reichweite" % Balance.FIRERAM_FIRE_LIVES), "fire ram: three lives")
	check(units.contains("%d Leben[/color]" % Balance.AIRSHIP_HULL_HITS), "airship: two lives")
	check(units.contains("Ein Blitz zerstört es sofort"), "airship: lightning destroys it")
	check(units.contains("1 Leben, Reichweite %s–" % Handbook._num(Balance.FLAK_MIN_RANGE)),
		"crossbow flak: one life")
	check(Handbook.vehicle_lives_intro().contains("Feuer"), "what costs a vehicle a life")


## Nutzervorgabe 2026-12-21: Technologiebaum mit Gebaeuden, Einheiten, Fahrzeugen und den
## freigeschalteten Zaubern (ohne Startzauber); an der Seite die Schamanin mit ihren Gaben.
func test_tech_tree() -> void:
	var idx: int = Handbook.TAB_TITLES.find("Technologiebaum")
	check(idx == Handbook.TECH_TREE_TAB and Handbook.page_text(idx) == TechTree.page_text(), "the tab shows the tree")
	var ids: Dictionary = {}
	for n in TechTree.NODES:
		check(not ids.has(n["id"]), "%s placed once" % n["id"])
		ids[n["id"]] = n
		check(int(n["col"]) < TechTree.COLUMNS and int(n["row"]) < TechTree.ROWS, "%s inside the grid" % n["id"])
		if int(n["kind"]) != TechTree.Kind.BUILDING:
			var from: Dictionary = TechTree.node_by_id(n["from"])
			check(not from.is_empty() and int(from["kind"]) == TechTree.Kind.BUILDING
				and int(from["col"]) == int(n["col"]) and int(n["row"]) > int(from["row"]),
				"%s hangs below its building" % n["id"])
		check(TechTree.image_path_of(n) != "", "%s has a picture" % n["id"])
	for e in Sidebar.default_build_entries():
		if e["id"] == &"fireram_workshop":
			continue
		check(ids.has(e["id"]), "building %s in the tree" % e["id"])
	for id in Tribe.BUILDING_PREREQUISITES.keys():
		check(ids.has(id), "%s in the tree" % id)
		for p in Tribe.BUILDING_PREREQUISITES[id]:
			check(ids.has(p), "its prerequisite %s too" % p)
	# Buildings sit in the band of their depth; nothing collides.
	var cells: Dictionary = {}
	for n in TechTree.NODES:
		var cell: Vector2i = Vector2i(int(n["col"]), int(n["row"]))
		check(not cells.has(cell), "%s has its own cell" % n["id"])
		cells[cell] = true
		if int(n["kind"]) == TechTree.Kind.BUILDING:
			check(TechTree.band_of_row(int(n["row"])) == TechTree.depth_of(n["id"]),
				"%s in band %d" % [n["id"], TechTree.depth_of(n["id"])])
	# Unlocked spells are in, under the building that unlocks them; start spells are not.
	for e in Sidebar.default_spell_entries():
		var needs: Array = Tribe.SPELL_PREREQUISITES.get(e["id"], [])
		if needs.is_empty():
			check(not ids.has(e["id"]), "start spell %s not in the tree" % e["id"])
		else:
			check(ids.has(e["id"]) and int(ids[e["id"]]["kind"]) == TechTree.Kind.SPELL
				and needs.has(ids[e["id"]]["from"]), "spell %s under its building" % e["id"])
	for id in [&"brave", &"warrior", &"stag_warrior", &"firewarrior", &"preacher", &"technician", &"siege", &"fireram",
			&"airship", &"flak", &"steam_tank_crossbow", &"steam_tank_cannon"]:
		check(ids.has(id), "%s in the tree" % id)
	check(TechTree.requirement_text(&"watchtower") == "Tempel oder Feuertempel", "either temple")
	check(TechTree.requirement_text(&"ritual_chamber") == "Wachturm", "the chamber after the tower")
	check(TechTree.node_tooltip(TechTree.node_by_id(&"steam_factory")).contains("Bretter")
		and TechTree.node_tooltip(TechTree.node_by_id(&"steam_factory")).contains("Braucht: Sägewerk"),
		"tooltip with cost and prerequisite")
	check(TechTree.node_tooltip(TechTree.node_by_id(&"golem")).contains("Ritualkammer"), "spell tooltip")


func test_tech_tree_shamans() -> void:
	for kind in ShamanKind.SELECTABLE:
		var marks: Dictionary = TechTree.shaman_marks(kind)
		check(not marks.is_empty(), "%s lights up something" % kind)
		for id in marks.keys():
			check(not TechTree.node_by_id(id).is_empty(), "%s: %s is in the tree" % [kind, id])
			check(TechTree.mark_note(kind, id) != "", "%s: %s explained" % [kind, id])
		check(TechTree.boons_text(kind).contains(ShamanKind.display_name(kind)), "%s boons shown" % kind)
	check(TechTree.shaman_marks(&"werewolf").get(&"warrior_camp", "") == "×2", "werewolf: barracks ×2")
	check(TechTree.shaman_marks(&"dragon_maid").has(&"sawmill")
		and TechTree.shaman_marks(&"dragon_maid").has(&"steam_tank_cannon"), "dragon maid: sawmill and tanks")
	check(TechTree.node_tooltip(TechTree.node_by_id(&"temple"), &"lamia").contains("Mit der Lamia doppelt so schnell"),
		"the shaman's line in the tooltip")
