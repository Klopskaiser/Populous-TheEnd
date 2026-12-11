extends SceneTree

## Optik-Diagnose (Phase 10n): Skirmish-Seite des Hauptmenues mit den Auswahlfeldern fuer
## Wesen und Schamanin als Bild. Ohne --headless starten; Ziel: erstes Argument nach --.

func _initialize() -> void:
	var out: String = "user://menu_skirmish.png"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	root.size = Vector2i(1600, 900)
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in range(5):
		await process_frame
	menu._ai_count_option.select(2)
	menu._update_personality_rows()
	menu._show_page(1)
	for i in range(10):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("Bild: ", out)
	quit(0)
