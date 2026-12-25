extends SceneTree

## Optik-Diagnose (2026-12-24): Wasserkante und Wasserfall der Scheibenplaneten im
## Kampagnenmenue. Ohne --headless starten:
##   -s res://tests/diag_planet_water_look.gd -- <ordner> [look ...]
## Ohne Namen alle Welten mit Meer. Je Welt vier Seiten als ein Bild (<look>.png), dazu die
## Wasserkante der ersten Welt alle 0,25 s untereinander (zeit.png).

const PICTURE: Vector2i = Vector2i(1600, 1000)
const CROP: Rect2i = Rect2i(490, 270, 680, 440)
const STRIP: Rect2i = Rect2i(490, 510, 680, 190)
const STRIPS: int = 8


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	var looks: Array[StringName] = []
	for id in DiscPlanet.LOOKS:
		if bool(DiscPlanet.look_of(id)["sea"]) and (args.size() < 2 or args.has(String(id))):
			looks.append(id)
	root.size = PICTURE
	var view: SolarSystemView = SolarSystemView.new()
	view.size = PICTURE
	root.add_child(view)
	await process_frame
	view.set_process(false)
	for look in looks:
		view.setup([look] as Array[StringName], [24] as Array[int], [false] as Array[bool], 0)
		view.advance(SolarSystemView.GROW_TIME)
		if look == looks[0]:
			await _time_strips(out)
		var sheet: Image = Image.create_empty(CROP.size.x * 2, CROP.size.y * 2, false, Image.FORMAT_RGB8)
		for side in range(4):
			view._planets[0].set_spin(TAU * side / 4.0)
			sheet.blit_rect(await _picture(), CROP, Vector2i(side % 2, side / 2) * CROP.size)
		sheet.save_png("%s/%s.png" % [out, look])
		print("Bild: %s/%s.png" % [out, look])
	quit(0)


func _time_strips(out: String) -> void:
	var sheet: Image = Image.create_empty(STRIP.size.x, STRIP.size.y * STRIPS, false, Image.FORMAT_RGB8)
	for i in range(STRIPS):
		sheet.blit_rect(await _picture(), STRIP, Vector2i(0, STRIP.size.y * i))
		var start: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - start < 220:
			await process_frame
	sheet.save_png("%s/zeit.png" % out)


func _picture() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image
