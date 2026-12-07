extends TestBase

## Vehicle wreck (user spec 2026-12-07, VehicleWreck): a destroyed vehicle's model
## breaks into pieces — the fire ram is blown apart, the catapult only splinters.
## Headless the imported models have no mesh data, so these tests cut a model made of
## primitive meshes (their arrays exist without a renderer). The look itself is checked
## with tests/diag_vehicle_wreck.gd.


## A fake vehicle at (30, 5, 30): a 2 m hull, a wheel and a hidden stone.
func _model() -> Node3D:
	var model: Node3D = Node3D.new()
	var hull: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 0.5, 2.0)
	box.material = StandardMaterial3D.new()
	hull.mesh = box
	hull.position = Vector3(0.0, 0.6, 0.0)
	model.add_child(hull)
	var wheel: MeshInstance3D = MeshInstance3D.new()
	wheel.name = "Wheel"
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.2
	cyl.bottom_radius = 0.2
	cyl.height = 0.1
	cyl.material = box.material
	wheel.mesh = cyl
	wheel.position = Vector3(0.6, 0.2, 0.7)
	model.add_child(wheel)
	var stone: MeshInstance3D = MeshInstance3D.new()
	stone.mesh = SphereMesh.new()
	stone.visible = false
	model.add_child(stone)
	model.position = Vector3(30.0, 5.0, 30.0)
	return model


func test_no_meshes_no_pieces() -> void:
	check(VehicleWreck.shatter(null, VehicleWreck.BLAST, null) == null, "no model, no pieces")
	var empty: Node3D = Node3D.new()
	empty.add_child(MeshInstance3D.new())
	check(VehicleWreck.shatter(empty, VehicleWreck.BLAST, null) == null,
		"a model without mesh data gives no pieces (the caller falls back to debris)")
	empty.free()


func test_pieces_follow_the_model() -> void:
	var model: Node3D = _model()
	var splinter: BuildingShards = VehicleWreck.shatter(model, VehicleWreck.SPLINTER, null, 3)
	var blast: BuildingShards = VehicleWreck.shatter(model, VehicleWreck.BLAST, null, 3)
	check(splinter != null and blast != null, "both styles give pieces")
	if splinter == null or blast == null:
		model.free()
		return
	check(splinter.piece_count() >= 3, "the hull breaks into several pieces (%d)" % splinter.piece_count())
	check(blast.piece_count() > splinter.piece_count(),
		"the fire ram style breaks into more, smaller pieces (%d > %d)"
		% [blast.piece_count(), splinter.piece_count()])
	check(blast.piece_count() <= VehicleWreck.MAX_PIECES, "capped")
	var box: AABB = AABB(Vector3(29.4, 4.9, 28.9), Vector3(1.5, 1.1, 2.2))
	var inside: bool = true
	for p in splinter._pieces:
		var node: MeshInstance3D = p.node
		inside = inside and box.has_point(node.transform.origin)
		var mat: BaseMaterial3D = node.get_surface_override_material(0) as BaseMaterial3D
		check(mat != null and mat.cull_mode == BaseMaterial3D.CULL_DISABLED,
			"pieces carry the model's material, double-sided (a chunk is an open shell)")
	check(inside, "every piece starts where its part of the model was")
	check(_mean_speed(blast) > _mean_speed(splinter) * 2.0,
		"the fire ram blows apart, the catapult only falls apart (%.1f vs %.1f m/s)"
		% [_mean_speed(blast), _mean_speed(splinter)])
	splinter.free()
	blast.free()
	model.free()


func test_wheel_stays_whole_and_hidden_parts_stay_out() -> void:
	var model: Node3D = _model()
	var shards: BuildingShards = VehicleWreck.shatter(model, VehicleWreck.BLAST, null, 1)
	var wheel_pieces: int = 0
	var sphere_pieces: int = 0
	for p in shards._pieces:
		var node: MeshInstance3D = p.node
		if node.transform.origin.distance_to(Vector3(30.6, 5.2, 30.7)) < 0.01:
			wheel_pieces += 1
		if node.transform.origin.distance_to(Vector3(30.0, 5.0, 30.0)) < 0.01:
			sphere_pieces += 1
	check(wheel_pieces == 1, "a wheel smaller than a chunk flies as one piece")
	check(sphere_pieces == 0, "a hidden part (the flying stone) is left out")
	shards.free()
	model.free()


func test_same_wreck_twice() -> void:
	var model: Node3D = _model()
	var a: BuildingShards = VehicleWreck.shatter(model, VehicleWreck.BLAST, null, 9)
	var b: BuildingShards = VehicleWreck.shatter(model, VehicleWreck.BLAST, null, 9)
	var same: bool = a.piece_count() == b.piece_count()
	for i in range(mini(a.piece_count(), b.piece_count())):
		same = same and (a._pieces[i].vel as Vector3).is_equal_approx(b._pieces[i].vel)
	check(same, "the same seed throws the same wreck (no randf)")
	check(VehicleWreck.jitter(9, 4, 2) == VehicleWreck.jitter(9, 4, 2), "jitter is deterministic")
	a.free()
	b.free()
	model.free()


func test_landed_chunk_keeps_its_tilt() -> void:
	var shards: BuildingShards = BuildingShards.new()
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	var tilt: Basis = Basis(Vector3(1, 0, 1).normalized(), 0.8)
	piece.transform = Transform3D(tilt, Vector3(0.0, 0.5, 0.0))
	shards.add_piece(piece, Vector3(0.0, -1.0, 0.0), Vector3.ZERO, BuildingShards.LIE_KEEP, 0.1)
	for i in range(30):
		shards.tick(1.0 / 30.0)
	check(float(shards._pieces[0].landed) >= 0.0, "the chunk landed")
	check(piece.transform.basis.is_equal_approx(tilt), "it lies tilted as it fell")
	check(is_equal_approx(piece.transform.origin.y, 0.1), "it rests on the ground")
	shards.free()


func test_styles_per_vehicle() -> void:
	var cat: SiegeEngine = (load("res://scenes/units/siege_engine.tscn") as PackedScene).instantiate()
	var ram: FireRam = (load("res://scenes/units/fire_ram.tscn") as PackedScene).instantiate()
	check(cat.wreck_style() == VehicleWreck.SPLINTER, "the catapult splinters")
	check(ram.wreck_style() == VehicleWreck.BLAST, "the fire ram is blown apart")
	var ship: Airship = (load("res://scenes/units/airship.tscn") as PackedScene).instantiate()
	check(ship.wreck_style() == VehicleWreck.BLAST, "the airship explodes like the fire ram")
	check(ship.wreck_cell() > VehicleWreck.CELL[VehicleWreck.BLAST],
		"the coarse airship model breaks into bigger panels")
	check(cat.wreck_cell() <= 0.0 and ram.wreck_cell() <= 0.0, "ground vehicles use the style's cell")
	cat.free()
	ram.free()
	ship.free()


func _mean_speed(shards: BuildingShards) -> float:
	var sum: float = 0.0
	for p in shards._pieces:
		sum += (p.vel as Vector3).length()
	return sum / float(maxi(shards.piece_count(), 1))
