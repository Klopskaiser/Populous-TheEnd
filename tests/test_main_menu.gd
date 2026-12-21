extends TestBase

## Main menu structure (user spec 2026-12-12): the sub-menus "Kampagne" (start
## mission) and "Szenarios" (survival scenarios); neither entry stays on the root page.

const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"


func _make_menu() -> MainMenu:
	var menu: MainMenu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	menu._ready()   # builds the pages; the runner's tree does not run _ready for us
	return menu


## Texts of the buttons on page `index`, top to bottom.
func _buttons(menu: MainMenu, index: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var stack: Array[Node] = [menu._pages[index]]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Button and not (n is OptionButton):
			out.append((n as Button).text)
		for c in n.get_children():
			stack.append(c)
	return out


## Presses the button `text` on page `index`.
func _press(menu: MainMenu, index: int, text: String) -> bool:
	var stack: Array[Node] = [menu._pages[index]]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n is Button and (n as Button).text == text:
			(n as Button).pressed.emit()
			return true
		for c in n.get_children():
			stack.append(c)
	return false


func _visible_page(menu: MainMenu) -> int:
	for i in range(menu._pages.size()):
		if menu._pages[i].visible:
			return i
	return -1


func test_root_page_leads_to_the_sub_menus() -> void:
	var menu: MainMenu = _make_menu()
	var root: PackedStringArray = _buttons(menu, 0)
	check("Kampagne" in root, "the root page has \"Kampagne\"")
	check("Szenarios" in root, "and \"Szenarios\"")
	check(not ("Startmission" in root), "the start mission left the root page")
	check(not ("Survivalszenarien" in root), "so did the survival scenarios")
	check("Neues Skirmish" in root and "Beenden" in root, "the rest stays")
	# Since 2026-12-20 the campaign missions (MissionCatalog) stand above the start mission.
	check(_buttons(menu, MainMenu.CAMPAIGN_PAGE) == PackedStringArray([
		"Die Werwölfin · Mission 1: Gejagt", "Startmission", "Zurück"]),
		"Kampagne: the missions, then the start mission (%s)"
			% ", ".join(_buttons(menu, MainMenu.CAMPAIGN_PAGE)))
	check(_buttons(menu, MainMenu.SCENARIOS_PAGE)
			== PackedStringArray(["Survivalszenarien", "Fahrzeugszenarien", "Zurück"]),
		"Szenarios: survival and vehicle scenarios (%s)" % ", ".join(_buttons(menu, MainMenu.SCENARIOS_PAGE)))
	check(_buttons(menu, MainMenu.VEHICLES_PAGE)
			== PackedStringArray(["Katapult", "Feuerramme", "Bolzenwerfer Ausf. A", "Zurück"]),
		"Fahrzeugszenarien: one per ground vehicle (%s)" % ", ".join(_buttons(menu, MainMenu.VEHICLES_PAGE)))
	menu.free()


func test_sub_menu_navigation() -> void:
	var menu: MainMenu = _make_menu()
	check(_visible_page(menu) == 0, "the menu opens on the root page")
	check(_press(menu, 0, "Szenarios") and _visible_page(menu) == MainMenu.SCENARIOS_PAGE, "into Szenarios")
	check(_press(menu, MainMenu.SCENARIOS_PAGE, "Survivalszenarien")
		and _visible_page(menu) == MainMenu.SURVIVAL_PAGE, "on to the survival scenarios")
	check(_press(menu, MainMenu.SURVIVAL_PAGE, "Zurück")
		and _visible_page(menu) == MainMenu.SCENARIOS_PAGE, "back leads to Szenarios")
	check(_press(menu, MainMenu.SCENARIOS_PAGE, "Fahrzeugszenarien")
		and _visible_page(menu) == MainMenu.VEHICLES_PAGE, "on to the vehicle scenarios (2026-12-12)")
	check(_press(menu, MainMenu.VEHICLES_PAGE, "Zurück")
		and _visible_page(menu) == MainMenu.SCENARIOS_PAGE, "back leads to Szenarios")
	check(_press(menu, MainMenu.SCENARIOS_PAGE, "Zurück") and _visible_page(menu) == 0, "and on to the root")
	check(_press(menu, 0, "Kampagne") and _visible_page(menu) == MainMenu.CAMPAIGN_PAGE, "into Kampagne")
	check(_press(menu, MainMenu.CAMPAIGN_PAGE, "Zurück") and _visible_page(menu) == 0, "and back")
	menu.free()
