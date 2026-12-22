extends SceneTree

## Übersichtsbild des Sonnensystems (2026-12-22): alle 30 Bahnen der Kampagnenkarte
## (SolarSystemView) mit ALLEN Welten, auch denen der Kampagnen, die es noch nicht gibt.
## Deren Bahnen und Aussehen stehen nur hier und sind ein Vorschlag nach
## docs/kampagne/03_welten.md; die der Wölfin kommen aus CampaignCatalog. Ohne --headless:
##   -s res://tests/diag_solar_system_concept.gd -- <ordner>

const PICTURE: Vector2i = Vector2i(2560, 1440)
## In der Übersicht sind die Welten vergrössert, sonst wären sie nur Punkte.
const OVERVIEW_SCALE: float = 7.5
const TURN_PER_WORLD: float = 0.80

## Von aussen nach innen: Name und Aussehen; leer = freie Bahn.
const WORLDS: Array = [
	["Dornwildnis", &"dornwildnis"], ["Spanwelt", &"spanwelt"], ["Nebeltal", &"nebeltal"],
	["Furtwacht", &"furtwacht"], ["Steinhain", &"steinhain"], ["Kahle Höhe", &"kahle_hoehe"],
	["Perlgrund", &"c_pearl"], ["Hütergrund", &"c_lake"], ["Totemgrund", &"c_totem"], ["Tausendbecken", &"c_isles"],
	["", &""], ["Himmelsspiegel", &"c_mirror"],
	["Glutpfad", &"c_glow"], ["Aschenschüssel", &"c_ash"], ["Schlackenweg", &"c_glow"], ["", &""], ["Sonnenstufe", &"c_sun"],
	["Stillwinkel", &"c_quiet"], ["Mondschale", &"kahle_hoehe"], ["", &""], ["Spiegelmoor", &"c_moor"],
	["Hochhorst", &"c_eyrie"], ["Kliffgang", &"spanwelt"], ["", &""], ["", &""],
	["Stummwelt", &"c_mute"], ["Vortor", &"furtwacht"], ["", &""], ["", &""], ["Weltennabel", &"c_navel"],
]
## Kampagne, erste und letzte Bahn (von aussen gezählt, ab 0), Farbe.
const BANDS: Array = [
	[ShamanKind.WEREWOLF, 0, 5, Color(0.86, 0.90, 1.0)],
	[ShamanKind.LAMIA, 6, 11, Color(1.0, 0.36, 0.42)],
	[ShamanKind.DRAGON_MAID, 12, 16, Color(0.32, 0.90, 0.55)],
	[ShamanKind.FAIRY_QUEEN, 17, 20, Color(1.0, 0.56, 0.92)],
	[ShamanKind.HARPY, 21, 24, Color(0.98, 0.86, 0.36)],
	[ShamanKind.FOX_MAGE, 25, 29, Color(1.0, 0.56, 0.20)],
]
const LOOKS: Dictionary = {
	&"c_pearl": {"low": Color(0.80, 0.72, 0.50), "high": Color(0.88, 0.82, 0.62), "tree_count": 40, "trees": "models/trees/tree_palm.glb",
		"water_shallow": Color(0.35, 0.85, 0.85), "water_deep": Color(0.10, 0.52, 0.66), "air": Color(0.4, 0.9, 1.0)},
	&"c_lake": {"low": Color(0.24, 0.44, 0.20), "high": Color(0.40, 0.55, 0.28), "tree_count": 260, "air": Color(0.3, 0.7, 1.0)},
	&"c_totem": {"low": Color(0.34, 0.33, 0.30), "high": Color(0.40, 0.50, 0.28), "tree_count": 90, "air": Color(1.0, 0.6, 0.5)},
	&"c_isles": {"low": Color(0.34, 0.50, 0.22), "high": Color(0.50, 0.58, 0.30), "tree_count": 160, "trees": "models/trees/tree_palm.glb"},
	&"c_mirror": {"low": Color(0.62, 0.66, 0.62), "high": Color(0.75, 0.78, 0.74), "tree_count": 20,
		"water_shallow": Color(0.70, 0.84, 0.95), "water_deep": Color(0.40, 0.58, 0.82), "air": Color(0.7, 0.85, 1.0)},
	&"c_glow": {"low": Color(0.12, 0.11, 0.12), "high": Color(0.22, 0.19, 0.19), "sand": Color(0.45, 0.14, 0.04), "tree_count": 0,
		"rock": Color(0.16, 0.14, 0.15), "under": Color(0.20, 0.12, 0.11), "water_shallow": Color(1.0, 0.46, 0.06),
		"water_deep": Color(0.85, 0.16, 0.02), "air": Color(1.0, 0.35, 0.12)},
	&"c_ash": {"low": Color(0.28, 0.24, 0.24), "high": Color(0.42, 0.36, 0.34), "tree_count": 12, "sand": Color(0.36, 0.26, 0.24),
		"water_shallow": Color(0.62, 0.08, 0.08), "water_deep": Color(0.30, 0.02, 0.04), "air": Color(1.0, 0.25, 0.25)},
	&"c_sun": {"sea": false, "low": Color(0.72, 0.56, 0.28), "high": Color(0.86, 0.72, 0.40), "tree_count": 40,
		"trees": "models/trees/tree_palm.glb", "air": Color(1.0, 0.85, 0.4)},
	&"c_quiet": {"low": Color(0.34, 0.52, 0.26), "high": Color(0.56, 0.62, 0.36), "tree_count": 150, "trees": "models/trees/tree_leaf.glb",
		"air": Color(1.0, 0.6, 0.9)},
	&"c_moor": {"low": Color(0.24, 0.26, 0.22), "high": Color(0.36, 0.34, 0.36), "tree_count": 90, "air": Color(0.7, 0.35, 1.0),
		"water_shallow": Color(0.36, 0.26, 0.46), "water_deep": Color(0.16, 0.10, 0.26)},
	&"c_eyrie": {"low": Color(0.50, 0.46, 0.40), "high": Color(0.66, 0.62, 0.52), "tree_count": 50},
	&"c_mute": {"sea": false, "low": Color(0.30, 0.30, 0.31), "high": Color(0.44, 0.44, 0.45), "tree_count": 0, "air": Color(0.5, 0.5, 0.6)},
	&"c_navel": {"sea": false, "low": Color(0.30, 0.28, 0.36), "high": Color(0.52, 0.48, 0.60), "tree_count": 0, "air": Color(1.0, 0.8, 0.4)},
}

var _out: String = "user://"
## Gerendert wird in einen eigenen Viewport: das Bild darf grösser sein als der Monitor.
var _stage: SubViewport = null


## Eine Welt, deren Aussehen nur hier steht.
class ConceptPlanet extends DiscPlanet:
	var extra: Dictionary = {}

	func _begin(id: StringName) -> void:
		super(id)
		_look.merge(extra, true)

	func height_at(p: Vector2) -> float:
		var h: float = super(p)
		if look_id == &"c_isles" or look_id == &"c_pearl" or look_id == &"c_glow" or look_id == &"c_moor":
			h += _noise.get_noise_2dv(p * 150.0 + Vector2(77, 13)) * 1.1 - 0.22
		elif String(look_id).begins_with("c_"):
			h += maxf(_noise.get_noise_2dv(p * 110.0 + Vector2(77, 13)), 0.0) * 1.3
			if look_id == &"c_lake" or look_id == &"c_mirror" or look_id == &"c_totem":
				h -= 0.9 * (1.0 - smoothstep(0.22, 0.42, p.length()))
		return h


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	_stage = SubViewport.new()
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_stage.disable_3d = true
	root.add_child(_stage)
	await process_frame   # vorher ist noch nichts im Baum
	await _overview()
	quit(0)


## Bahn (1 = innen) des Eintrags in WORLDS.
static func orbit_of(world: int) -> int:
	return CampaignCatalog.ORBITS - world


static func band_of(world: int) -> Array:
	for band in BANDS:
		if world >= band[1] and world <= band[2]:
			return band
	return BANDS[0]


# --- Übersicht -------------------------------------------------------------------------------

func _overview() -> void:
	_stage.size = PICTURE
	var view: SolarSystemView = SolarSystemView.new()
	view.size = Vector2(PICTURE)
	_stage.add_child(view)
	view.set_process(false)
	var space: SubViewport = view._viewport
	view._sun_light.shadow_enabled = false
	view._sky.scale = Vector3.ONE * 3.0
	var camera: Camera3D = view._camera
	camera.far = 40000.0
	camera.near = 20.0
	camera.fov = 36.0
	var zoom: float = SolarSystemView.orbit_radius(CampaignCatalog.ORBITS) / 1260.0
	camera.look_at_from_position(Vector3(-355, 1930, 2690) * zoom, Vector3(-355, 0, 155) * zoom)
	view._sky.position = camera.position
	view._aim(view._sun_light, Vector3(-0.45, -0.85, -0.25))
	view._aim(view._fill_light, Vector3(0.3, -0.5, -0.8))
	var overlay: Control = Control.new()
	overlay.size = Vector2(PICTURE)
	var route: PackedVector2Array = PackedVector2Array()
	for i in range(CampaignCatalog.ORBITS):
		var angle: float = 1.15 + i * TURN_PER_WORLD
		var at: Vector3 = view.on_orbit(angle, SolarSystemView.orbit_radius(orbit_of(i)))
		var band: Array = band_of(i)
		var line: ShaderMaterial = view._lines[orbit_of(i) - 1].material_override
		line.set_shader_parameter("tint", band[3])
		line.set_shader_parameter("head", fposmod(angle / TAU, 1.0))
		line.set_shader_parameter("gap", 0.0000001)
		line.set_shader_parameter("ticks", 0.0)
		line.set_shader_parameter("far_strength", 1.0)   # hier sollen gerade alle zu sehen sein
		line.set_shader_parameter("strength", 0.34)
		line.set_shader_parameter("trail", 0.10)
		line.set_shader_parameter("trail_strength", 1.6)
		route.append(camera.unproject_position(at))
		if WORLDS[i][0] == "":
			continue
		var planet: ConceptPlanet = _make_planet(i)
		space.add_child(planet)
		planet.build(WORLDS[i][1], 1)
		planet.position = at
		planet.scale = Vector3.ONE * OVERVIEW_SCALE
		planet.set_spin(i * 1.3)
		var name_label: Label = _label(overlay, WORLDS[i][0], 21, (band[3] as Color).lerp(Color.WHITE, 0.35))
		name_label.position = route[i] + Vector2(-150, 24)
		name_label.size = Vector2(300, 30)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(overlay)
	_legend(overlay)
	await _wait(2.0)
	await _shot("sonnensystem_uebersicht")
	view.queue_free()
	overlay.queue_free()


func _legend(overlay: Control) -> void:
	_label(overlay, "Ein Sonnensystem für alle Kampagnen", 44, UiTheme.GOLD_BRIGHT).position = Vector2(56, 40)
	_label(overlay, "30 Bahnen, 23 Welten nach dem jetzigen Konzept, 7 Bahnen frei. Die Reise führt von außen nach innen.",
		24, UiTheme.TEXT).position = Vector2(58, 100)
	for b in range(BANDS.size()):
		var band: Array = BANDS[b]
		var y: float = PICTURE.y - 60.0 - (BANDS.size() - b) * 92.0
		var picture: TextureRect = TextureRect.new()
		picture.texture = AssetLibrary.texture("ui/campaign/portrait_%s.png" % band[0])
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.position = Vector2(58, y)
		picture.size = Vector2(78, 78)
		overlay.add_child(picture)
		_label(overlay, "%d. %s" % [b + 1, CampaignCatalog.campaign_title(band[0])], 28, band[3]).position = Vector2(152, y + 2)
		_label(overlay, "Bahn %d bis %d" % [orbit_of(band[1]), orbit_of(band[2])], 21, UiTheme.TEXT).position = Vector2(153, y + 40)


func _make_planet(world: int) -> ConceptPlanet:
	var planet: ConceptPlanet = ConceptPlanet.new()
	planet.extra = LOOKS.get(WORLDS[world][1], {})
	return planet


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.04, 0.85))
	label.add_theme_constant_override("outline_size", 7)
	parent.add_child(label)
	return label


func _wait(seconds: float) -> void:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		await process_frame


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	_stage.get_texture().get_image().save_png("%s/%s.png" % [_out, file])
	print("Bild: %s/%s.png" % [_out, file])
