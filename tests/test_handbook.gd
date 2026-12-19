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
	check(spells.contains("170 Mana"), "tree growth costs shown from the spell (170)")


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
	check(units.contains("300 Leben, 4,6 m/s"), "werewolf facts from Balance")
	check(units.contains("8 statt 5 Leben/s") and units.contains("1,5-mal so lang"), "lamia boons")
	check(units.contains("nach 10 s statt 20 s"), "fox mage respawn")
	check(units.contains("Bolzenwerfer"), "the crossbow flak is described")
	check(Handbook.shaman_speed_note(&"warrior_camp") == "Mit der Werwölfin doppelt so schnell (1 s).",
		"barracks note (%s)" % Handbook.shaman_speed_note(&"warrior_camp"))
	check(Handbook.shaman_speed_note(&"temple").contains("Lamia")
		and Handbook.shaman_speed_note(&"temple").contains("(2 s)"), "temple note")
	check(Handbook.shaman_speed_note(&"workshop") == "Mit der Harpie doppelt so schnell.", "workshop note")
	check(Handbook.shaman_speed_note(&"hut") == "", "no note for the hut")
	check(Handbook.buildings_page().contains("Mit der Fuchsmagierin doppelt so schnell (0,5 s)."),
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
			"Tanne", "Laubbaum", "Bambus", "Palme"]:
		check(t.contains(name), "%s on the terrain page" % name)
	for id in [&"terrain_sand", &"terrain_grass", &"terrain_rock", &"terrain_scorched",
			&"tree_standard", &"tree_leaf", &"tree_bamboo", &"tree_palm"]:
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
