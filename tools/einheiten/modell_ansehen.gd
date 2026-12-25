extends SceneTree
## Zeigt ein Schamaninnen-Modell (GLB) auf der Buehne des Kampagnenmenues, mit dessen Fell (2026-12-23). Ohne --headless:
##   -s D:/game/Populous-TheEnd/tools/einheiten/modell_ansehen.gd -- <glb> <ordner> <kuerzel> [maul]
## maul = dazu Knurren (idle_b, 5,8 s) und Heulen aus der Naehe (nur wilde Werwoelfin). Schreibt nichts ins Spiel.
func _initialize() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	print("laden: ", doc.append_from_file(a[0], st))
	var stage := ShamanStage.new()
	stage.size = Vector2(1920, 1080)
	root.add_child(stage)
	stage.size = Vector2(1920, 1080)
	var fig: Node3D = doc.generate_scene(st)
	stage._figure = fig
	stage._viewport.add_child(fig)
	for n in fig.find_children("*", "MeshInstance3D", true, false):
		stage._dress(n as MeshInstance3D)
	var ap: AnimationPlayer = fig.find_children("*", "AnimationPlayer", true, false)[0]
	var cam: Camera3D = null
	for c in stage._viewport.get_children():
		if c is Camera3D: cam = c
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.18, 0.24); bg.size = Vector2(1920, 1080)
	root.add_child(bg); root.move_child(bg, 0)
	var sicht := {"ganz": [0.52, null, 23.0], "kopf_vorn": [0.0, 1, 9.0], "kopf_schraeg": [0.65, 1, 8.0], "kopf_seite": [1.5708, 1, 8.0], "kopf_hinten": [2.6, 1, 8.0], "ganz_hinten": [2.6, null, 23.0], "ganz_seite": [1.5708, null, 23.0]}
	ap.play("idle"); ap.seek(0.0, true); ap.pause()
	for k in sicht:
		var v: Array = sicht[k]
		fig.rotation.y = v[0]
		cam.fov = v[2]
		if v[1] == null:
			cam.transform = Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0.0, 1.16, 5.5))
		else:
			cam.transform = Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(0.0, 1.80, 4.2))
		await _shot("%s/%s_%s.png" % [a[1], a[2], k])
	if a.size() > 3:
		ap.play("idle_b"); ap.seek(5.8, true); ap.pause()
		for k in ["kopf_vorn", "kopf_schraeg", "kopf_seite"]:
			fig.rotation.y = sicht[k][0]
			cam.fov = 8.0
			cam.transform = Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(0.0, 1.80, 4.2))
			await _shot("%s/%s_knurrt_%s.png" % [a[1], a[2], k])
		ap.play("gesture"); ap.seek(2.4, true); ap.pause()
		fig.rotation.y = 0.9
		cam.transform = Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0.0, 1.70, 4.2)); cam.fov = 11.0
		await _shot("%s/%s_heult_nah.png" % [a[1], a[2]])
	fig.rotation.y = 0.8
	ap.play("gesture"); ap.seek(2.4, true); ap.pause()
	cam.transform = Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0.0, 1.16, 5.5)); cam.fov = 23.0
	await _shot("%s/%s_heult.png" % [a[1], a[2]])
	quit(0)

func _shot(p: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(510, 0, 900, 1080)).save_png(p)
