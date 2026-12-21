extends SceneTree

## Optik-Diagnose (2026-12-21): oeffnet das Handbuch im Reiter Technologiebaum und speichert
## Bilder nach SHOT_DIR (Standard user://): oben mit der Werwoelfin, unten (gescrollt) mit der
## Drachenmaid. Ohne --headless starten.

var _hb = null
var _out: String = ""


func _initialize() -> void:
	_out = OS.get_environment("SHOT_DIR")
	if _out == "":
		_out = OS.get_user_data_dir()
	_run()


func _run() -> void:
	await process_frame
	var host: Control = Control.new()
	host.size = Vector2(root.size)
	root.add_child(host)
	_hb = load("res://scripts/ui/handbook.gd").new()
	host.add_child(_hb)
	_hb.open((_hb.TAB_TITLES as Array).find("Technologiebaum"))
	await create_timer(0.5).timeout
	await _shot("tech_tree_werewolf")
	_hb._tree.select_shaman(&"dragon_maid")
	_hb._tree._scroll.scroll_vertical = 400
	await create_timer(0.3).timeout
	await _shot("tech_tree_dragon_maid")
	quit()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
