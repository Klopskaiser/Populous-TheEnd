extends SceneTree

## Trailer Nr. 7: malt einmal, was der Himmel am Strand nur als Bild braucht: das Wolkenpanorama (strand_wolken.gdshader) und zwei blasse
## Nachbarwelten (grosse_welt.gd). Schreibt strand_wolken.png, strand_welt_a.png und strand_welt_b.png nach karten. Rund 20 s:
##   --path D:/game/Populous-TheEnd --resolution 320x180 -s res://tools/trailer/strand_malen.gd -- [wolken | welten]

const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const BREIT: int = 4096
const HOCH: int = 1024
const TEIL: int = 256
const WELTEN: Dictionary = {"a": "stillwinkel", "b": "hochhorst"}

var _warm: int = 0
var _feld: SubViewport = null
var _platte: ColorRect = null
var _bild: Image = null
var _kachel: int = -1
var _fotos: Dictionary = {}


func _initialize() -> void:
	RenderingServer.global_shader_parameter_add("film_zeit", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 20.0)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() == 0 or args[0] == "wolken":
		_wolken()
	if args.size() == 0 or args[0] == "welten":
		for name in WELTEN:
			_welt(name)


func _wolken() -> void:
	var daten: PackedByteArray = FileAccess.get_file_as_bytes(KARTEN + "/wolken3d.bin")
	var schichten: Array[Image] = []
	for i in 128:
		schichten.append(Image.create_from_data(128, 128, false, Image.FORMAT_RG8, daten.slice(i * 32768, (i + 1) * 32768)))
	var rauschen: ImageTexture3D = ImageTexture3D.new()
	rauschen.create(Image.FORMAT_RG8, 128, 128, 128, false, schichten)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://tools/trailer/strand_wolken.gdshader")
	mat.set_shader_parameter("rauschen", rauschen)
	_feld = SubViewport.new()
	_feld.size = Vector2i(TEIL, TEIL)
	_feld.transparent_bg = true
	_feld.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_feld)
	_platte = ColorRect.new()
	_platte.size = Vector2(BREIT, HOCH)
	_platte.material = mat
	_feld.add_child(_platte)
	_bild = Image.create(BREIT, HOCH, false, Image.FORMAT_RGBA8)
	_kachel = 0


func _welt(name: String) -> void:
	var foto: SubViewport = SubViewport.new()
	foto.size = Vector2i(1280, 640)
	foto.own_world_3d = true
	foto.transparent_bg = true
	foto.msaa_3d = Viewport.MSAA_4X
	foto.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(foto)
	var welt: Node3D = GrosseWelt.new()
	foto.add_child(welt)
	welt.bauen(WELTEN[name], KARTEN, Vector3(-0.6, 0.6, 0.3).normalized())
	welt.schein.visible = false
	var kamera: Camera3D = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.size = 6.6
	foto.add_child(kamera)
	kamera.transform = Transform3D(Basis(), Vector3(0, 7.0, 26)).looking_at(Vector3(0, -1.0, 0), Vector3.UP)
	_fotos[name] = foto


func _process(_delta: float) -> bool:
	_warm += 1
	if _warm < 6:
		return false
	if _kachel >= 0:
		RenderingServer.force_draw(false)
		var ort: Vector2i = Vector2i(_kachel % (BREIT / TEIL), _kachel / (BREIT / TEIL)) * TEIL
		if _warm > 6:
			_bild.blit_rect(_feld.get_texture().get_image(), Rect2i(0, 0, TEIL, TEIL), ort)
			_kachel += 1
		if _kachel < BREIT * HOCH / TEIL / TEIL:
			ort = Vector2i(_kachel % (BREIT / TEIL), _kachel / (BREIT / TEIL)) * TEIL
			_platte.position = -Vector2(ort)
			RenderingServer.force_draw(false)
			return false
		_bild.save_png(KARTEN + "/strand_wolken.png")
		_kachel = -1
	for name in _fotos:
		RenderingServer.force_draw(false)
		_fotos[name].get_texture().get_image().save_png(KARTEN + "/strand_welt_%s.png" % name)
	print("fertig")
	return true
