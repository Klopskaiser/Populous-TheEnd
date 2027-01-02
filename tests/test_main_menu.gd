extends TestBase

## Main menu structure (user spec 2026-12-12): the sub-menus "Kampagne" and "Szenarios";
## since 2026-12-22 the campaign is the solar system (CampaignScreen, test_campaign_screen)
## and the start mission stands under "Szenarios".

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
	check(menu._pages[MainMenu.CAMPAIGN_PAGE] is CampaignScreen, "Kampagne is the solar system page")
	check(not (menu._pages[MainMenu.CAMPAIGN_PAGE] as CampaignScreen).is_built(),
		"which is not built before it is opened")
	check(_buttons(menu, MainMenu.SCENARIOS_PAGE)
			== PackedStringArray(["Survivalszenarien", "Fahrzeugszenarien", "Startmission", "Zurück"]),
		"Szenarios: survival, vehicles, start mission (%s)" % ", ".join(_buttons(menu, MainMenu.SCENARIOS_PAGE)))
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


## The switch for the demon golem's other model (user spec 2026-12-25) shows what is set and is off by default.
## It is not pressed here: that would write the player's settings.cfg.
func test_options_have_the_demon_golems_look() -> void:
	for on in [false, true]:
		GameSettings.preview_demon_ballerina(on)
		var menu: MainMenu = _make_menu()
		var found: CheckButton = null
		for page in menu._pages:
			for n in page.find_children("*", "CheckButton", true, false):
				if (n as CheckButton).text == "Dämonengolemin mit Ballerinas":
					found = n as CheckButton
		check(found != null, "the options have the switch")
		if found != null:
			check(found.button_pressed == on, "it shows the setting (%s)" % on)
			check(found.toggled.is_connected(GameSettings.set_demon_ballerina), "and sets it")
		menu.free()
	GameSettings.preview_demon_ballerina(false)


func test_skirmish_difficulty_selection_and_saves() -> void:
	var menu := _make_menu()
	var option := menu._difficulty_option
	check(option.item_count == 3 and option.selected == MatchConfig.Difficulty.HARD,
		"skirmish starts at the original hard setting")
	for i in range(3):
		option.select(i)
		var config := menu._skirmish_config()
		check(option.get_item_text(i) == ["Leicht", "Mittel", "Schwer"][i], "difficulty label")
		check(config.difficulty == i and MatchConfig.from_dict(config.to_dict()).difficulty == i,
			"the selected level survives saving and loading")
	check(MatchConfig.from_dict({}).difficulty == MatchConfig.Difficulty.HARD,
		"old saves keep the original difficulty")
	menu.free()
