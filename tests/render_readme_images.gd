extends SceneTree

## README IMAGES (2026-12-24): the six shamans of the campaign menu in 3D (ShamanStage: same
## light, fur and rock, first pose of the idle clip) for the README. NOT part of the suite.
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens and closes):
##   godot --path . -s res://tests/render_readme_images.gd [-- <output dir>]
## Without an output dir the images go to res://docs/bilder/ (overwritten; a .gdignore there
## keeps Godot from importing them). Rerun this after a model of the menu changed.
##
## All six share one cut-out, so their sizes compare as in the menu.

const OUT_DIR: String = "res://docs/bilder"
## Twice the height of the menu's stage; the pictures are scaled down from it.
const STAGE_SIZE: Vector2i = Vector2i(1500, 1780)
const OUT_HEIGHT: int = 560
const BORDER: int = 12
const WAIT_FRAMES: int = 12


func _initialize() -> void:
	_run()


func _run() -> void:
	var out_dir: String = OUT_DIR
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	await process_frame
	var stage: ShamanStage = ShamanStage.new()
	root.add_child(stage)
	stage.size = Vector2(STAGE_SIZE)

	var images: Dictionary = {}
	var cut: Rect2i = Rect2i()
	for kind in ShamanKind.SELECTABLE:
		stage.show_shaman(kind)
		if stage._player == null:
			push_error("Keine Figur für %s" % kind)
			continue
		stage._player.seek(0.0, true)
		stage._player.pause()
		for i in range(WAIT_FRAMES):
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = stage._viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		images[kind] = image
		cut = image.get_used_rect() if cut.size == Vector2i.ZERO else cut.merge(image.get_used_rect())

	cut = cut.grow(BORDER).intersection(Rect2i(Vector2i.ZERO, STAGE_SIZE))
	for kind in images:
		var image: Image = (images[kind] as Image).get_region(cut)
		image.resize(roundi(float(cut.size.x) * OUT_HEIGHT / cut.size.y), OUT_HEIGHT, Image.INTERPOLATE_LANCZOS)
		var path: String = out_dir.path_join("schamanin_%s.png" % kind)
		image.save_png(path)
		print("%s  %s" % [path, image.get_size()])
	quit(0 if images.size() == ShamanKind.SELECTABLE.size() else 1)
