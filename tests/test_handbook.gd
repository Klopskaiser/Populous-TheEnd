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
