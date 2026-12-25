extends SceneTree

## PORTRAIT OF THE FAIRY QUEEN (2026-12-25) — takes the head shot for the campaign menu
## (assets/ui/campaign/portrait_fairy_queen.png) from her menu figure, the same model and
## wing shader as next to it. The other portraits come from tools/einheiten/portraets.py;
## the sheet version of her wings is too coarse at this size. NOT part of the suite.
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens and closes):
##   godot --path . -s res://tests/render_fairy_portrait.gd [-- <output file>]
## Then run `--headless --import` once.

const OUT_FILE: String = "res://assets/ui/campaign/portrait_fairy_queen.png"
const OUT_SIZE: int = 192
const RENDER_SIZE: int = 768
const CLIP: String = "idle"
const TURN: float = 0.22
## Middle of the picture and its height in metres.
const FOCUS: Vector3 = Vector3(-0.04, 1.385, 0.0)
const HEIGHT: float = 0.62
const DISTANCE: float = 6.0
## A little brighter than on the stage: the small picture stands on a dark ground.
const EXPOSURE: float = 1.35


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else OUT_FILE
	var stage: ShamanStage = ShamanStage.new()
	root.add_child(stage)
	stage.stretch = false
	stage._viewport.size = Vector2i(RENDER_SIZE, RENDER_SIZE)
	stage.show_shaman(&"fairy_queen")
	stage.set_process(false)
	var player: AnimationPlayer = stage._figure.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(CLIP)
	player.seek(0.0, true)
	player.pause()
	stage._figure.rotation.y = TURN
	var camera: Camera3D = stage._viewport.find_children("*", "Camera3D", true, false)[0]
	camera.v_offset = 0.0
	camera.fov = rad_to_deg(2.0 * atan(HEIGHT * 0.5 / DISTANCE))
	camera.global_transform = Transform3D(Basis.IDENTITY, FOCUS + Vector3(0.0, 0.0, DISTANCE))
	var world: WorldEnvironment = stage._viewport.find_children("*", "WorldEnvironment", true, false)[0]
	world.environment.tonemap_exposure = EXPOSURE
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = stage._viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_LANCZOS)
	var error: Error = image.save_png(out)
	print("Portraet %s: %s" % [out, error_string(error)])
	quit(0 if error == OK else 1)
