extends TestBase

## The shattering siege stone (ImpactBurst, 2026-12-22). The look itself is checked in
## tests/diag_impact_look.gd.


func test_wall_point_lies_on_the_wall_towards_the_shooter() -> void:
	var rect: Rect2i = Rect2i(10, 10, 4, 4)
	var mid: Vector3 = Vector3(12.0, 5.0, 12.0)
	var west: Vector3 = ImpactBurst.wall_point(Vector3(0.0, 6.0, 12.0), mid, rect, 1.5)
	check(west.is_equal_approx(Vector3(10.0, 6.5, 12.0)), "from the west: the west wall (%s)" % west)
	var south: Vector3 = ImpactBurst.wall_point(Vector3(13.0, 6.0, 30.0), mid, rect, 1.5)
	check(is_equal_approx(south.z, 14.0) and south.x > 12.0 and south.x < 12.3, "from the south: %s" % south)
	var beside: Vector3 = ImpactBurst.wall_point(Vector3(0.0, 6.0, 9.5), Vector3(12.0, 5.0, 9.5), rect, 1.5)
	check(beside.is_equal_approx(Vector3(12.0, 6.5, 9.5)), "a hit beside the footprint stays where it is")
	var above: Vector3 = ImpactBurst.wall_point(mid + Vector3(0.0, 9.0, 0.0), mid, rect, 1.5)
	check(above.is_equal_approx(Vector3(12.0, 6.5, 12.0)), "straight from above: the middle")


func test_slope_follows_the_ground() -> void:
	var td: TerrainData = TerrainData.new()
	for z in range(td.verts):
		for x in range(td.verts):
			td.heights[z * td.verts + x] = 5.0 + 0.3 * float(x)
	var s: Vector2 = ImpactBurst.ground_slope(td, Vector3(60.3, 0.0, 60.0))
	check(s.is_equal_approx(Vector2(0.3, 0.0)), "30 cm per metre to the east (%s)" % s)


func test_mesh_is_small_and_nothing_spawns_headless() -> void:
	var mesh: ArrayMesh = ImpactBurst._burst_mesh()
	var tris: int = mesh.surface_get_array_len(0) / 3
	check(mesh.get_surface_count() == 1 and tris < 200, "one surface, %d triangles" % tris)
	check(ImpactBurst._burst_mesh() == mesh, "shared by all bursts")
	var host: Node3D = Node3D.new()
	check(ImpactBurst.spawn(host, Vector3.ZERO, ImpactBurst.Style.STONE, 1.0, null) == null,
		"none without a scene tree")
	host.free()
