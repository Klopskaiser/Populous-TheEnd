extends RefCounted

## Trailer Nr. 8: die Krieger der Fuchsmagierin und die Braves, die sie in die Schlange zwingen. Rechts vom Ende des Stegs
## steht frei einer, hinter ihm der STOSSER; zu Zeit.STOSS bekommt er den Schild in den Ruecken, stolpert auf den Steg und reiht sich ein. Zwei weiter hinten
## gehen danach aus Angst von selbst. Ab 7 s gehoert das Bild der Fuchsmagierin: der STOSSER geht mit der Schlange und verschwindet links, ebenso der Krieger
## auf dem Steg. Der TREIBER tritt von der anderen Seite in die Schlange und geht darin mit gezogenem Schwert bis zum Altar, so bleibt der
## Zwang sichtbar; einer wacht links auf der Plattform. Wird von moor_leute.gd aufgestellt und gestellt.
## Zeiten in s; Richtungen: Gier 0 = +z, -PI/2 = -x (zur Rampe). Haende und Klinge im Raum der Figur: vorn +z, ihre Linke +x (siehe moor_leute.gd).

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const S: float = Zeit.STOSS
## Schild: Mitte, Aussenseite und Halbmesser in der Grundhaltung der Figur
const SCHILD: Vector3 = Vector3(0.558, 1.0934, 0.016)
const SCHILD_VORN: Vector3 = Vector3(0.7071, 0.7071, 0.0)
const SCHILD_RUND: float = 0.258
## Wo der Gestossene steht
const ZIEL: Vector2 = Vector2(1.16, 10.22)

## Schild vor der Brust, Schwert gezogen
const WACHT: Dictionary = {"gl": 1.0, "gr": 1.0, "hl": Vector3(0.20, 1.13, 0.36), "el": Vector3(0.9, -0.5, -0.1), "il": Vector3(0.25, 0.0, 1.0),
	"hr": Vector3(-0.36, 1.12, 0.26), "er": Vector3(-0.8, -0.6, -0.3), "klinge": Vector3(-0.10, 0.90, 0.42), "tief": 0.03}

var _leute: RefCounted = null


func aufstellen(szene: SceneTree, leute: RefCounted, brave: Node3D) -> void:
	_leute = leute
	var vorlage: Node3D = Figuren.laden("nah/krieger.glb")
	_bemalen(vorlage, szene)
	Figuren.stufen(vorlage)
	_haeuflein(brave)
	_krieger(vorlage, brave)
	vorlage.free()


## Merkt sich je Punkt des Schilds seinen Ort auf der Scheibe (UV2) und gibt ihm die Bemalung.
func _bemalen(vorlage: Node3D, szene: SceneTree) -> void:
	var schild: MeshInstance3D = vorlage.find_children("Schild", "MeshInstance3D", true, false)[0]
	var alt: ArrayMesh = schild.mesh
	var a: Array = alt.surface_get_arrays(0)
	var mat: BaseMaterial3D = alt.surface_get_material(0)
	var uv2: PackedVector2Array = PackedVector2Array()
	var quer: Vector3 = Vector3(-SCHILD_VORN.y, SCHILD_VORN.x, 0.0)
	for i in a[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i] - SCHILD
		var vorn: bool = a[Mesh.ARRAY_NORMAL][i].dot(SCHILD_VORN) > 0.2
		uv2.append(Vector2(p.z, p.dot(quer)) / SCHILD_RUND * 0.5 + Vector2(0.5, 0.5) if vorn else Vector2(-1, -1))
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var neu: ArrayMesh = ArrayMesh.new()
	neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, alt.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	neu.surface_set_material(0, szene._stoff("moor_schild", {"farbe": mat.albedo_color, "stamm": _leute.STAMM, "bild": mat.albedo_texture, "bild_rau": mat.roughness_texture,
		"bild_normal": mat.normal_texture, "normal_stark": mat.normal_scale, "zeichen": Kreis._spirale(), "uv_mal": Vector2(mat.uv1_scale.x, mat.uv1_scale.y)}))
	schild.mesh = neu


## haut, haar: Nummer in leute.gd. Einer, der aus dem Stand (letzter Eintrag in `staende`) in die Schlange kommt. weiter: [[Zeit, m ab dem Stand, Tempo], ..], drin: ab dann geht er im
## Takt der Schlange; ein: dort (z) schwenkt er auf den Steg.
func _dazu(brave: Node3D, platz: int, haut: int, haar: int, staende: Array, ein: float, schwung: Vector2, weiter: Array, drin: float, zeiten: Array) -> Dictionary:
	var m: Dictionary = _leute.brave(brave, platz, haut, haar)
	m["staende"] = staende
	m["weg"] = _leute.weg_von(m["seit"], staende[-1][2], staende[-1][3], ein, schwung)
	var s0: float = _leute.ENDE - (m["weg"].size() - 1) * 0.02
	for w in weiter:
		m["bahn"].append([w[0], s0 + w[1], w[2]])
	m["bahn"].append([drin, _leute.TEMPO * (drin - m["an"]), _leute.TEMPO])
	m["werte"] = _leute.spuren(zeiten)
	return m


## So viele Meter bleibt er hinter seinem Platz, damit der Treiber frei zu sehen ist; er holt auf, wenn nur noch ihr Gesicht im Bild ist.
func _dahinter(m: Dictionary, weit: float) -> void:
	m["bahn"][-1][1] -= weit
	m["vorsprung"] = [[10.4, -weit], [minf(m["an"], 12.7) - 0.05, 0.0]]


func _haeuflein(brave: Node3D) -> void:
	const RECHT: Vector2 = Vector2(0.0, 0.0)          # Fuesse wie in der Grundhaltung
	# duckt sich beim Stoss, die Arme ueber dem Kopf, dreht sich in drei Schritten zum Steg und geht als erster
	_dazu(brave, 6, 1, 4, [[0.0, 0.0, Vector2(1.22, 8.42), 0.55, RECHT, 0], [S + 0.10, 0.42, Vector2(1.14, 8.30), 0.15, RECHT, 1],
		[S + 0.54, 0.40, Vector2(1.12, 8.29), -0.85, RECHT, 1], [S + 0.96, 0.40, Vector2(1.10, 8.28), -1.9, RECHT, 1]], 7.55, Vector2(0.35, 0.30), [[S + 1.38, 0.0, 0.0]], S + 3.8, [
		[0.0, {"beugt": 0.30, "tief": 0.08, "bebt": 1.0, "kopf": Vector2(0.25, 0.25), "schultern": 0.4, "gl": 1.0, "gr": 1.0,
			"hl": Vector3(0.05, 1.18, 0.30), "hr": Vector3(-0.05, 1.14, 0.30)}],
		[S + 0.02, {"beugt": 0.30, "tief": 0.08, "kopf": Vector2(0.25, 0.25), "hl": Vector3(0.05, 1.18, 0.30), "hr": Vector3(-0.05, 1.14, 0.30)}],
		[S + 0.30, {"beugt": 0.50, "tief": 0.17, "kopf": Vector2(0.0, 0.45), "hl": Vector3(0.13, 1.44, 0.42), "hr": Vector3(-0.12, 1.46, 0.40)}],
		[S + 0.75, {"beugt": 0.46, "tief": 0.14, "kopf": Vector2(0.1, 0.35), "hl": Vector3(0.12, 1.36, 0.42), "hr": Vector3(-0.11, 1.38, 0.40)}],
		[S + 1.60, {"beugt": 0.38, "tief": 0.0, "bebt": 0.3, "kopf": Vector2(0.0, 0.48), "hl": Vector3(0.05, 1.12, 0.28), "hr": Vector3(-0.05, 1.10, 0.28), "schultern": 1.0}]])
	# steht zum Stoss hin (50 Grad neben der Kamera), weicht zwei Schritte davor zurueck und haelt die Haende abwehrend vor die Brust
	var b: Dictionary = _dazu(brave, 7, 2, 3, [[0.0, 0.0, Vector2(1.47, 8.00), -0.30, RECHT, 0], [S + 0.12, 0.50, Vector2(1.57, 7.74), -0.48, Vector2(0.02, -0.05), 0],
		[S + 0.66, 0.42, Vector2(1.62, 7.62), -0.52, Vector2(0.02, 0.03), 1], [S + 1.22, 0.60, Vector2(1.54, 7.62), -1.75, RECHT, 1]], 7.10, Vector2(0.45, 0.25), [[S + 1.75, 0.0, 0.0]], S + 3.9, [
		[0.0, {"beugt": 0.14, "tief": 0.04, "bebt": 1.0, "kopf": Vector2(0.0, 0.10), "gl": 1.0, "gr": 1.0, "schultern": 0.5,
			"hl": Vector3(-0.06, 1.14, 0.22), "hr": Vector3(0.08, 1.10, 0.20), "il": Vector3.ZERO, "ir": Vector3.ZERO}],
		[S, {"beugt": 0.14, "kopf": Vector2(0.0, 0.10), "hl": Vector3(-0.06, 1.14, 0.22), "hr": Vector3(0.08, 1.10, 0.20), "il": Vector3(0, 0, 1), "ir": Vector3(0, 0, 1)}],
		[S + 0.35, {"beugt": -0.16, "kopf": Vector2(0.05, 0.0), "hl": Vector3(0.19, 1.37, 0.29), "hr": Vector3(-0.16, 1.31, 0.32), "tief": 0.06, "el": Vector3(0.45, -0.9, -0.1), "er": Vector3(-0.45, -0.9, -0.1)}],
		[S + 1.15, {"beugt": -0.06, "kopf": Vector2(0.10, 0.05), "hl": Vector3(0.18, 1.33, 0.28), "hr": Vector3(-0.15, 1.27, 0.31), "gl": 1.0, "gr": 1.0, "bebt": 1.0, "schultern": 0.5}],
		[S + 1.90, {"beugt": 0.34, "kopf": Vector2(0.0, 0.45), "hl": Vector3(0.10, 1.10, 0.26), "hr": Vector3(-0.08, 1.08, 0.26), "tief": 0.0, "bebt": 0.3, "schultern": 1.0}]])
	_dahinter(b, 1.00)
	# der Gestossene: steht frei neben dem Steg
	var a: Dictionary = _dazu(brave, 8, 0, 1, [[0.0, 0.0, ZIEL, -1.60, RECHT, 0]], 8.75, Vector2(1.05, 0.55),
		[[S, 0.0, 0.9], [S + 0.42, 0.62, 1.55], [S + 0.90, 1.16, 0.80], [S + 1.20, 1.40, 0.85]], S + 3.4, [
		[0.0, {"beugt": 0.10, "dreht": 0.30, "kopf": Vector2(0.75, 0.10), "tief": 0.05, "vor": 0.0, "bebt": 1.0, "schultern": 0.6, "arme": 0.55,
			"gl": 1.0, "gr": 1.0, "hl": Vector3(0.09, 1.20, 0.25), "hr": Vector3(-0.07, 1.16, 0.25), "el": Vector3(0.6, -0.8, -0.2), "er": Vector3(-0.6, -0.8, -0.2)}],
		[2.7, {"dreht": 0.30, "kopf": Vector2(0.75, 0.10)}], [3.2, {"dreht": -0.10, "kopf": Vector2(-0.35, 0.15)}],
		[3.6, {"dreht": -0.10, "kopf": Vector2(-0.35, 0.15), "beugt": 0.10}], [3.95, {"dreht": 0.45, "kopf": Vector2(0.95, 0.0), "beugt": 0.02}],
		[S - 0.02, {"dreht": 0.40, "kopf": Vector2(0.80, 0.0), "beugt": 0.05, "vor": 0.0, "tief": 0.05, "hl": Vector3(0.09, 1.20, 0.25), "hr": Vector3(-0.07, 1.16, 0.25)}],
		[S + 0.13, {"beugt": -0.22, "vor": 0.10, "kopf": Vector2(0.15, -0.55), "dreht": 0.05, "hl": Vector3(0.48, 1.22, 0.10), "hr": Vector3(-0.46, 1.30, 0.05)}],
		[S + 0.42, {"beugt": 0.66, "dreht": 0.30, "vor": 0.0, "kopf": Vector2(0.10, -0.35), "tief": 0.10, "hl": Vector3(0.34, 1.06, 0.62), "hr": Vector3(-0.34, 1.14, 0.58), "bebt": 0.0}],
		[S + 0.80, {"beugt": 1.02, "tief": 0.27, "kopf": Vector2(0.10, -0.20), "hl": Vector3(0.27, 0.46, 0.60), "hr": Vector3(-0.24, 0.52, 0.62)}],
		[S + 0.98, {"beugt": 0.98, "dreht": 0.30, "tief": 0.25, "kopf": Vector2(0.10, -0.05), "hl": Vector3(0.25, 0.46, 0.56), "hr": Vector3(-0.22, 0.54, 0.56), "gl": 1.0, "gr": 1.0, "schultern": 0.6}],
		[S + 1.75, {"beugt": 0.42, "dreht": 0.0, "tief": 0.02, "kopf": Vector2(0.45, 0.25), "schultern": 1.2, "gl": 0.0, "hl": Vector3(0.24, 0.80, 0.20), "gr": 1.0, "hr": Vector3(0.10, 1.08, 0.22)}],
		[S + 2.60, {"beugt": 0.36, "tief": 0.0, "kopf": Vector2(0.0, 0.50)}]])
	a["lang"] = 1.05 * a["gross"]
	_dahinter(a, 1.00)


func _mann(vorlage: Node3D, staende: Array, zeiten: Array) -> Dictionary:
	var m: Dictionary = _leute.figur("krieger", vorlage, Color(0.92, 0.86, 0.82), Color(0.5, 0.45, 0.42), false)
	m["gross"] *= 1.05
	m["staende"] = staende
	m["werte"] = _leute.spuren([[0.0, WACHT]] + zeiten)
	return m


func _krieger(vorlage: Node3D, brave: Node3D) -> void:
	# STOSSER: holt aus, macht einen Schritt und stoesst mit dem Schild; danach folgt er ihm rechts neben dem Steg, im Bild immer
	# rechts von ihm, damit beide zu sehen sind; die Fahrt nimmt sie nacheinander links aus dem Bild
	const HIN: float = -1.60
	var ab: Vector2 = ZIEL + Vector2(0.82, 0.10)
	var stoss: Dictionary = _mann(vorlage, [[0.0, 0.0, ZIEL + Vector2(1.10, 0.14), HIN, Vector2(0.07, 0.06), 0], [S - 0.24, 0.30, ZIEL + Vector2(0.70, 0.10), HIN, Vector2(0.08, 0.17), 0],
		[S + 0.50, 0.45, ab, HIN, Vector2(0.03, 0.04), 1]], [
		[2.6, {"kopf": Vector2(0.0, 0.05), "hr": Vector3(-0.36, 1.12, 0.26), "klinge": Vector3(-0.10, 0.90, 0.42), "beugt": 0.0}],
		[2.95, {"hr": Vector3(-0.40, 1.38, 0.40), "klinge": Vector3(-0.38, 0.28, 0.90), "beugt": 0.08}], [3.35, {"hr": Vector3(-0.40, 1.36, 0.40), "klinge": Vector3(-0.38, 0.32, 0.90), "beugt": 0.08}],
		[S - 0.55, {"hl": Vector3(0.20, 1.13, 0.36), "il": Vector3(0.25, 0.0, 1.0), "dreht": 0.0, "beugt": 0.0, "tief": 0.03, "hr": Vector3(-0.36, 1.12, 0.26), "klinge": Vector3(-0.10, 0.90, 0.42)}],
		[S - 0.22, {"hl": Vector3(0.26, 1.12, 0.24), "il": Vector3(0.15, 0.0, 1.0), "dreht": 0.38, "beugt": 0.04, "tief": 0.07, "hr": Vector3(-0.40, 1.20, 0.18), "klinge": Vector3(-0.30, 0.90, 0.05)}],
		[S, {"hl": Vector3(0.05, 1.10, 0.53), "il": Vector3(0.0, 0.0, 1.0), "dreht": -0.42, "beugt": 0.26, "tief": 0.09}],
		[S + 0.14, {"hl": Vector3(0.04, 1.13, 0.60), "dreht": -0.50, "beugt": 0.36, "tief": 0.09, "hr": Vector3(-0.42, 1.12, -0.05), "klinge": Vector3(-0.45, 0.80, -0.30)}],
		[S + 0.60, {"hl": Vector3(0.20, 1.10, 0.36), "il": Vector3(0.25, 0.0, 1.0), "dreht": 0.0, "beugt": 0.10, "tief": 0.04, "hr": Vector3(-0.32, 1.30, 0.25), "klinge": Vector3(-0.1, 0.8, 0.6), "kopf": Vector2(0.0, 0.05)}],
		[S + 1.10, {"hr": Vector3(-0.34, 1.40, 0.36), "klinge": Vector3(-0.05, 0.50, 0.85), "beugt": 0.10, "tief": 0.0, "kopf": Vector2(0.0, 0.05), "hl": Vector3(0.22, 1.10, 0.34)}],
		[S + 1.60, {"kopf": Vector2(0.25, 0.05), "hl": Vector3(0.10, 1.10, 0.32), "il": Vector3(-0.15, 0.0, 1.0)}], [S + 2.00, {"hr": Vector3(-0.34, 1.34, 0.34), "klinge": Vector3(-0.05, 0.62, 0.75), "beugt": 0.06, "kopf": Vector2(0.20, 0.05)}],
		[S + 2.70, {"kopf": Vector2(-0.30, 0.05)}]])
	stoss["weg"] = _leute.weg_durch([ab, Vector2(1.52, 9.98), Vector2(1.04, 9.68), Vector2(0.55, 9.70), Vector2(0.05, 9.95)] as Array[Vector2], HIN)
	var s0: float = _leute.ENDE - (stoss["weg"].size() - 1) * 0.02
	stoss["bahn"] = [[S + 1.0, s0, 0.0], [S + 1.7, s0 + 0.55, 1.05], [S + 2.3, s0 + 1.12, 0.70], [S + 3.5, s0 + 2.05, 0.90]]
	stoss["lang"] = 1.12
	stoss["bis"] = S + 3.4
	# kommt auf dem Steg heran, haelt, waehrend vor ihm gestossen wird, und bleibt links zurueck; hinter ihm wartet der naechste
	var mit: Dictionary = _mann(vorlage, [], [[0.0, {"kopf": Vector2(0.0, 0.06), "beugt": 0.05, "hr": Vector3(-0.34, 1.20, 0.26)}],
		[S - 0.40, {"kopf": Vector2(0.0, 0.06), "hr": Vector3(-0.34, 1.20, 0.26), "klinge": Vector3(-0.10, 0.90, 0.42), "beugt": 0.05}],
		[S + 0.40, {"kopf": Vector2(-0.30, 0.04), "hr": Vector3(-0.38, 1.34, 0.40), "klinge": Vector3(-0.22, 0.90, 0.30), "beugt": 0.08}]])
	mit["lang"] = 1.10
	_leute.kommt(mit, 11.30, 4.6, 5)
	mit["bis"] = 7.6
	var letzter: Dictionary = _leute.brave(brave, -1, 0, 0)
	letzter["lang"] = 1.05
	letzter["werte"] = _leute.spuren([[0.0, _leute.HALTUNGEN[2]]])
	_leute.kommt(letzter, 12.45, 4.9, 5)
	letzter["bis"] = 7.6
	# TREIBER: steht erst auf der anderen Seite des Stegs, tritt dann in die Schlange und treibt den vor ihm mit erhobenem Schwert zum Altar
	const DORT: Vector2 = Vector2(-1.75, 8.70)
	var schlag: Array = [[0.0, {"kopf": Vector2(-0.1, 0.10)}]]
	for i in 3:
		var t: float = 1.6 + i * 1.7 - 0.6 * maxi(i - 1, 0)
		schlag.append([t, {"hr": Vector3(-0.16, 1.24, 0.34), "er": Vector3(-0.9, -0.3, 0.1), "klinge": Vector3(-0.05, 0.97, 0.15), "dreht": -0.12, "kopf": Vector2(-0.25, 0.10)}])
		schlag.append([t + 0.35, {"hr": Vector3(-0.08, 1.36, 0.38), "er": Vector3(-0.9, -0.2, 0.2), "klinge": Vector3(0.10, 0.92, 0.35), "dreht": 0.22, "kopf": Vector2(0.15, 0.12)}])
		schlag.append([t + (0.80 if i < 2 else 0.70), {"hr": Vector3(-0.10, 1.32, 0.36), "er": Vector3(-0.9, -0.2, 0.2), "klinge": Vector3(0.08, 0.93, 0.33), "dreht": 0.16, "kopf": Vector2(0.10, 0.12)}])
	# mit der Drehung (S+0.80) kommt der Arm mit herum, dann hebt er ihn zuegig; so bleibt die Breitseite der Klinge im Bild
	schlag.append([5.42, {"hr": Vector3(-0.32, 1.38, 0.34), "er": WACHT["er"], "klinge": Vector3(0.45, 0.70, 0.40), "dreht": 0.16}])
	schlag.append([5.70, {"hr": Vector3(-0.32, 1.38, 0.34), "er": WACHT["er"], "klinge": Vector3(0.40, 0.74, 0.38), "dreht": 0.10}])
	schlag.append([6.08, {"hr": Vector3(-0.40, 1.60, 0.02), "er": Vector3(-0.8, -0.2, 0.5), "klinge": Vector3(-0.28, 0.93, 0.12), "dreht": -0.14, "kopf": Vector2(0.0, 0.06)}])
	# holt aus: Hand hinter dem Kopf, Klinge steil; schnellt vor: ganzer Arm und Rumpf. Die Klinge geht im Bild nie durch die Richtung des Unterarms,
	# so ist immer ihre Breitseite zu sehen; er droht, bevor die Schleife des Manastroms (ab 8.8 s dicht rechts von ihm) die Klinge erreicht
	for i in 3:
		var t: float = [6.5, 8.1, 9.45][i]
		schlag.append([t, {"hr": Vector3(-0.40, 1.62, -0.02), "er": Vector3(-0.8, -0.2, 0.5), "klinge": Vector3(-0.28, 0.93, 0.10), "dreht": -0.20, "kopf": Vector2(0.0, 0.06), "beugt": -0.02}])
		schlag.append([t + 0.28, {"hr": Vector3(-0.40, 1.60, [0.38, 0.38, 0.34][i]), "er": Vector3(-0.4, -0.6, 0.5), "klinge": Vector3(-0.32, [0.60, 0.60, 0.70][i], [0.74, 0.74, 0.64][i]), "dreht": 0.22, "kopf": Vector2(-0.05, 0.14), "beugt": 0.20}])
		schlag.append([t + 0.95, {"hr": Vector3(-0.40, 1.63, 0.22), "er": Vector3(-0.6, -0.4, 0.5), "klinge": Vector3(-0.32, 0.70, 0.60), "dreht": 0.04, "kopf": Vector2(0.0, 0.08), "beugt": 0.06}])
	schlag.append([11.0, {"hr": Vector3(-0.40, 1.62, -0.02), "er": Vector3(-0.8, -0.2, 0.5), "klinge": Vector3(-0.45, 0.87, 0.15), "dreht": -0.08, "kopf": Vector2(0.0, 0.08), "beugt": 0.0}])
	var treibt: Dictionary = _mann(vorlage, [[0.0, 0.0, DORT, 1.15, Vector2(0.06, 0.05), 0], [S + 0.80, 0.45, DORT, 2.3, Vector2(0.03, 0.04), 1]], schlag)
	treibt["schulter"] = 0.0          # sonst klafft die Weste unter dem hohen Arm
	treibt["handgelenk"] = 0.55
	treibt["takt"] = _leute.ankunft(6) + 0.60
	treibt["weg"] = _leute.weg_von(-0.25, DORT,          # links hinter ihm, sonst liegt der Schwertarm im Bild um dessen Hals
		 2.3, 6.9, Vector2(0.55, 0.55))
	for i in treibt["weg"].size():          # vor dem Altar tritt er nach links zur Seite, aus dem Bild
		treibt["weg"][i].x -= 1.3 * smoothstep(3.4, 2.2, treibt["weg"][i].y)
	treibt["bahn"] = [[S + 1.28, _leute.ENDE - (treibt["weg"].size() - 1) * 0.02, 0.0], [8.8, _leute.TEMPO * (8.8 - treibt["takt"]), _leute.TEMPO]]
	_dahinter(treibt, 0.65)          # sonst liegt sein Schwertarm im Bild vor dem Hals des Braves vor ihm
	treibt["lang"] = 1.16
	treibt["bis"] = 12.3
	# Wache links auf der Plattform, sieht den Kommenden entgegen
	_mann(vorlage, [[0.0, 0.0, Vector2(-2.75, 1.90), 1.15, Vector2(0.06, 0.02), 0]], [[0.0, {"hl": Vector3(0.10, 1.06, 0.34), "il": Vector3(-0.7, 0.0, 0.7), "hr": Vector3(-0.30, 1.05, 0.24), "klinge": Vector3(-0.05, 1.0, 0.05), "kopf": Vector2(0.0, 0.08)}]])
