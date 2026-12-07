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
	check(spells.contains("187 Mana"), "tree growth costs shown from the spell (187)")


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
	check(units.contains("15 % ihrer Körpergröße"), "straight-line step rule")
	check(Handbook.demon_start_height() > Balance.DEMON_GOLEM_START_HEIGHT, "the demon is summoned above 2 m")
	check(Handbook._spell_text(&"demon_golem").contains("120 m zerfällt"), "spell text names the decay")
