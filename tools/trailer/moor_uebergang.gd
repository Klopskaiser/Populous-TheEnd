extends RefCounted

## Trailer Nr. 8: beide Uebergaenge. Anfang: der neutral weisse Dunst vom Ende der Nr. 7 (Bildwert 0.941 = 240) faerbt sich violett und reisst wolkig
## auf, erst die Bildebene (moor_uebergang_decke.gdshader), dann Schwaden im Raum, die Nahes zuerst freigeben (moor_uebergang_raum.gdshader).
## Schluss: das Blau ihrer Iris waechst strahlig aus der Pupille ueber das Bild (moor_uebergang_blau.gdshader).

const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const Hose: GDScript = preload("res://tools/trailer/wasserhose.gd")
## Bildwert der letzten Bilder (286, 287): Nr. 9 beginnt mit genau diesem gleichmaessigen Blau, sRGB (31, 150, 255)
const BLAU_FARBE: Color = Color(31.0 / 255.0, 150.0 / 255.0, 1.0)
## Bildwert, mit dem Nr. 7 aufhoert (strand_dunst_decke.gdshader)
const WEISS: float = 0.941
## Bis hier (s) ist die Bildebene ganz aufgerissen; die Schwaden im Raum sind erst bei Zeit.DUNST.y weg
const DECKE_AUF: float = 1.35
## Hier (s) ist das ganze Bild blau, etwas vor Zeit.BLAU.y, damit die Bilder 286 und 287 sicher gleichmaessig sind
const BLAU_ZU: float = 11.90
## Nebeldichte im Spiegelbild: es hat nicht die Tafel, sondern Nebel nach der Tiefe. Ruhig etwas dichter als die gleichmaessige Ferne, weil dort die
## Schwaden fehlen; solange der Dunst aufreisst, so viel mehr (sonst zeigte der Teich schon, was darueber noch verborgen ist)
const SPIEGEL_DUNST: Vector2 = Vector2(0.030, 0.55)
## Halbmesser ihrer Iris (m)
const IRIS: float = 0.0136

var _szene: SceneTree = null
var _raum: MeshInstance3D = null
var _decke: ColorRect = null
var _blau: ColorRect = null


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	var tafel: QuadMesh = QuadMesh.new()
	tafel.size = Vector2(2, 2)
	_raum = szene._setzen(tafel, szene._stoff("moor_uebergang_raum", {"rausch": Hose.raumrauschen()}), Vector3.ZERO)
	_raum.material_override.render_priority = 110
	_raum.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000))
	_raum.layers = 2           # wie der Dunst nur fuer die Hauptkamera, nicht im Spiegelbild
	var ebene: CanvasLayer = CanvasLayer.new()
	ebene.layer = 20
	szene._buehne.add_child(ebene)
	_decke = _bildebene(ebene, "moor_uebergang_decke", {"weiss": WEISS})
	_blau = _bildebene(ebene, "moor_uebergang_blau", {"farbe": Vector3(BLAU_FARBE.r, BLAU_FARBE.g, BLAU_FARBE.b)})


func _bildebene(ebene: CanvasLayer, stoff: String, werte: Dictionary) -> ColorRect:
	var feld: ColorRect = ColorRect.new()
	feld.size = Vector2(_szene._buehne.size)
	feld.material = _szene._stoff(stoff, werte)
	ebene.add_child(feld)
	return feld


func stellen(zeit: float) -> void:
	var auf: float = clampf((zeit - Zeit.DUNST.x) / (Zeit.DUNST.y - Zeit.DUNST.x), 0.0, 1.0)
	var riss: float = clampf((zeit - Zeit.DUNST.x) / (DECKE_AUF - Zeit.DUNST.x), 0.0, 1.0)
	_raum.visible = auf < 1.0
	_raum.material_override.set_shader_parameter("lauf", auf)
	_szene._teile["moor"]._auge.environment.fog_density = SPIEGEL_DUNST.x + SPIEGEL_DUNST.y * pow(1.0 - auf, 2.6)
	_decke.visible = riss < 1.0
	_decke.material.set_shader_parameter("lauf", riss)
	var zu: float = clampf((zeit - Zeit.BLAU.x) / (BLAU_ZU - Zeit.BLAU.x), 0.0, 1.0)
	_blau.visible = zu > 0.0
	_blau.material.set_shader_parameter("zu", zu)
	var kamera: Camera3D = _szene._kamera
	var pupille: Vector3 = _szene._pupille()
	if zu > 0.0 and not kamera.is_position_behind(pupille):
		var hoch: float = 2.0 * tan(deg_to_rad(kamera.fov) * 0.5) * kamera.position.distance_to(pupille)
		_blau.material.set_shader_parameter("iris", IRIS / hoch)
		_blau.material.set_shader_parameter("mitte", kamera.unproject_position(pupille) / Vector2(_szene._buehne.size))
