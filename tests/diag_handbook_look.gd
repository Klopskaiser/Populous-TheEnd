extends SceneTree

## Optik-Diagnose (2026-12-06): oeffnet das Handbuch in einem Fenster und speichert Bilder
## der Reiter Zauber, Gebaeude und Einheiten sowie das Icon von Baumwachstum nach SHOT_DIR (Standard
## user://). Ohne --headless starten. Seit 2026-12-12 auch der Reiter Gelaende (oben und
## Baeume) und die Zauberseite weiter unten (Vulkan, Blitz, Feuerregen, Baumwachstum).

## Untyped and loaded at runtime: in -s mode the autoloads (GameState, used by the
## Sidebar the handbook reads) do not exist yet when this script compiles.
var _hb = null
var _out: String = ""


func _initialize() -> void:
	_out = OS.get_environment("SHOT_DIR")
	if _out == "":
		_out = OS.get_user_data_dir()
	_run()


func _run() -> void:
	await process_frame
	# Full-window host like the sidebar / main menu that carry it in the game.
	var host: Control = Control.new()
	host.size = Vector2(root.size)
	root.add_child(host)
	_hb = load("res://scripts/ui/handbook.gd").new()
	host.add_child(_hb)
	_hb.open(_tab("Zauber"))
	await create_timer(0.5).timeout
	await _shot("handbook_spells")
	_hb._text.scroll_to_line(_hb._text.get_line_count() / 3)
	await create_timer(0.3).timeout
	await _shot("handbook_spells_effects")
	_hb.show_tab(_tab("Gelände"))
	await create_timer(0.3).timeout
	await _shot("handbook_terrain")
	_hb._text.scroll_to_line(_hb._text.get_line_count() * 3 / 5)
	await create_timer(0.3).timeout
	await _shot("handbook_terrain_trees")
	_hb.show_tab(_tab("Gebäude"))
	await create_timer(0.3).timeout
	await _shot("handbook_buildings")
	# Pictures next to the entries (2026-12-12): the units page, scrolled to the shamans.
	_hb.show_tab(_tab("Einheiten"))
	await create_timer(0.3).timeout
	await _shot("handbook_units")
	_hb._text.scroll_to_line(_hb._text.get_line_count() / 3)
	await create_timer(0.3).timeout
	await _shot("handbook_units_shamans")
	# The vehicles with their lives (2026-12-12).
	_hb._text.scroll_to_line(_hb._text.get_line_count() * 3 / 5)
	await create_timer(0.3).timeout
	await _shot("handbook_units_vehicles")
	_hb._text.scroll_to_line(_hb._text.get_line_count() * 9 / 20)
	await create_timer(0.3).timeout
	await _shot("handbook_units_vehicles_b")
	# The animals (2026-12-25) and the last spells (hypnosis, stampede).
	_hb.show_tab(_tab("Tiere"))
	await create_timer(0.3).timeout
	await _shot("handbook_animals")
	_hb._text.scroll_to_line(_hb._text.get_line_count())
	await create_timer(0.3).timeout
	await _shot("handbook_animals_hunt")
	_hb.show_tab(_tab("Zauber"))
	_hb._text.scroll_to_line(_hb._text.get_line_count() * 11 / 20)
	await create_timer(0.3).timeout
	await _shot("handbook_spells_hypnosis")
	_hb.show_tab(_tab("Technologiebaum"))
	await create_timer(0.3).timeout
	await _shot("handbook_tech_tree")
	var icon: Image = load("res://scripts/ui/ui_theme.gd").icon(&"tree_growth").get_image()
	icon.resize(96, 96, Image.INTERPOLATE_NEAREST)
	icon.save_png(_out.path_join("icon_tree_growth.png"))
	quit()


func _tab(title: String) -> int:
	return (_hb.TAB_TITLES as Array).find(title)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
