extends RefCounted

## Trailer Nr. 7, Schluss: neutral weisser Dunst zieht vom Meer her zu (Uebergang zur naechsten Szene). Erst Schwaden im Raum
## (strand_dunst.gdshader, richtet sich nach der Tiefe: die Lamia bleibt am laengsten), dann eine Bildebene (strand_dunst_decke.gdshader),
## die am letzten Bild alles gleichmaessig deckt.

const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const Hose: GDScript = preload("res://tools/trailer/wasserhose.gd")
## Die Schwaden stehen schon etwas vor Zeit.DUNST weit draussen; hier (s) sind Bucht und Himmel zu, hier das ganze Bild
const VOR: float = 0.30
const FERN_ZU: float = 19.86
const DECKE: Vector2 = Vector2(19.45, 19.96)

var _raum: MeshInstance3D = null
var _decke: ColorRect = null


func aufstellen(szene: SceneTree) -> void:
	var tafel: QuadMesh = QuadMesh.new()
	tafel.size = Vector2(2, 2)
	_raum = szene._setzen(tafel, szene._stoff("strand_dunst", {"rausch": Hose.raumrauschen()}), Vector3.ZERO)
	_raum.material_override.render_priority = 100
	_raum.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000))
	var ebene: CanvasLayer = CanvasLayer.new()
	ebene.layer = 20
	szene._buehne.add_child(ebene)
	_decke = ColorRect.new()
	_decke.size = Vector2(szene._buehne.size)
	_decke.material = szene._stoff("strand_dunst_decke")
	ebene.add_child(_decke)


func stellen(zeit: float) -> void:
	var lauf: float = clampf((zeit - Zeit.DUNST + VOR) / (FERN_ZU - Zeit.DUNST + VOR), 0.0, 1.0)
	var zu: float = clampf((zeit - DECKE.x) / (DECKE.y - DECKE.x), 0.0, 1.0)
	_raum.visible = lauf > 0.0 and zu < 1.0
	_decke.visible = zu > 0.0
	_raum.material_override.set_shader_parameter("lauf", lauf)
	_decke.material.set_shader_parameter("zu", zu)
