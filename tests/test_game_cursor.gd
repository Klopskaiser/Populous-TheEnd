extends TestBase

## The animated bolt cursor (GameCursor, user spec 2026-12-12): its images (bright
## tip, light in menus, badge beside it, animation) and which badge a right-click
## target gets (GameCursor.building_badge, mirroring SelectionManager's orders).

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _alpha_sum(img: Image, rect: Rect2i) -> float:
	var sum: float = 0.0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			sum += img.get_pixel(x, y).a
	return sum


func _badge_rect() -> Rect2i:
	var c: Vector2 = GameCursor.BADGE_CENTER
	var r: int = int(GameCursor.BADGE_RADIUS)
	return Rect2i(int(c.x) - r, int(c.y) - r, 2 * r, 2 * r)


# --- Images --------------------------------------------------------------------------

func test_bolt_image() -> void:
	var img: Image = GameCursor.cursor_image(0, false, GameCursor.Badge.NONE)
	check(img.get_width() == GameCursor.SIZE and img.get_height() == GameCursor.SIZE, "48 x 48")
	var poly: PackedVector2Array = GameCursor.bolt_polygon()
	var axis: Vector2 = (poly[2] + poly[5]) * 0.5 - GameCursor.HOTSPOT
	var tip: Color = img.get_pixelv(Vector2i(GameCursor.HOTSPOT + axis.normalized() * 4.0))
	check(tip.a > 0.8, "the tip is the hotspot (%.2f)" % tip.a)
	var body: Color = img.get_pixelv(Vector2i(GameCursor.HOTSPOT + axis))
	check(tip.s < body.s - 0.2, "the tip is whiter than the body (%.2f / %.2f)" % [tip.s, body.s])
	check(img.get_pixel(GameCursor.SIZE - 1, 0).a == 0.0 and img.get_pixel(0, GameCursor.SIZE - 1).a == 0.0,
		"transparent around it")
	check(_alpha_sum(img, _badge_rect()) < 1.0, "no badge without one")
	for v in GameCursor.bolt_polygon():
		check(Rect2(Vector2(1, 1), Vector2(GameCursor.SIZE - 2, GameCursor.SIZE - 2)).has_point(v),
			"the bolt fits into the image")
		check(v.distance_to(GameCursor.BADGE_CENTER) > GameCursor.BADGE_RADIUS + 1.0, "clear of the badge")


func test_light_only_in_menus() -> void:
	var plain: Image = GameCursor.cursor_image(0, false, GameCursor.Badge.NONE)
	var lit: Image = GameCursor.cursor_image(0, true, GameCursor.Badge.NONE)
	check(_alpha_sum(lit, Rect2i(Vector2i.ZERO, lit.get_size())) > _alpha_sum(plain, Rect2i(Vector2i.ZERO, plain.get_size())) * 1.5, "the light spreads around the bolt")
	# Just outside the bolt, above its tip.
	var out: Vector2i = Vector2i(3, 3)
	check(plain.get_pixelv(Vector2i(GameCursor.hotspot_for(false)) - out).a < 0.05
		and lit.get_pixelv(Vector2i(GameCursor.hotspot_for(true)) - out).a > 0.2,
		"a glow at the tip in the menu, none in the match")


## Bug 2026-12-23: the light around the tip was cut off as a rectangle.
func test_light_is_not_cut_off() -> void:
	for frame in range(GameCursor.FRAMES):
		var img: Image = GameCursor.cursor_image(frame, true, GameCursor.Badge.NONE)
		var last: int = img.get_width() - 1
		var edge: float = 0.0
		for i in range(img.get_width()):
			edge = maxf(edge, maxf(maxf(img.get_pixel(i, 0).a, img.get_pixel(i, last).a),
				maxf(img.get_pixel(0, i).a, img.get_pixel(last, i).a)))
		check(edge < 0.01, "frame %d: the light ends inside the image (%.3f at the edge)" % [frame, edge])


func test_animation_frames_differ() -> void:
	var a: Image = GameCursor.cursor_image(0, false, GameCursor.Badge.NONE)
	var b: Image = GameCursor.cursor_image(GameCursor.FRAMES / 2, false, GameCursor.Badge.NONE)
	check(a.get_data() != b.get_data(), "the bolt is animated")
	var c: Image = GameCursor.cursor_image(GameCursor.FRAMES, false, GameCursor.Badge.NONE)
	check(a.get_data() == c.get_data(), "and loops")
	check(GameCursor.texture_for(1, true, GameCursor.Badge.AXE) == GameCursor.texture_for(1, true, GameCursor.Badge.AXE),
		"every frame is drawn once and cached")


func test_badges_are_drawn_and_distinct() -> void:
	var seen: Array[PackedByteArray] = []
	for badge in [GameCursor.Badge.WALK, GameCursor.Badge.SWORD, GameCursor.Badge.HAMMER,
			GameCursor.Badge.AXE, GameCursor.Badge.SHIELD]:
		var img: Image = GameCursor.cursor_image(0, false, badge)
		check(_alpha_sum(img, _badge_rect()) > 200.0, "badge %d sits beside the bolt" % badge)
		var crop: PackedByteArray = img.get_region(_badge_rect()).get_data()
		check(not (crop in seen), "badge %d looks like no other" % badge)
		seen.append(crop)
	check(GameCursor.cursor_key(3, true, GameCursor.Badge.SWORD) != GameCursor.cursor_key(3, false, GameCursor.Badge.SWORD)
		and GameCursor.cursor_key(3, true, GameCursor.Badge.SWORD) != GameCursor.cursor_key(3, true, GameCursor.Badge.AXE),
		"frame, light and badge each change the cursor")


# --- Which badge --------------------------------------------------------------------------

func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 6.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "tribes": tribes, "unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm}


func _free_world(w: Dictionary) -> void:
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _place(w: Dictionary, scene: String, cell: Vector2i, built: bool = true) -> Building:
	return w.building_manager.place(load(scene), w.tribes[0], cell, 0, built)


func test_building_badges_for_braves() -> void:
	var w: Dictionary = _make_world()
	var braves: Array[Unit] = [w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(20, 6, 60))]
	var none: Array[Unit] = []
	var hut: Building = _place(w, "res://scenes/buildings/hut.tscn", Vector2i(10, 10))
	var forester: Building = _place(w, "res://scenes/buildings/forester.tscn", Vector2i(30, 10))
	var workshop: Building = _place(w, "res://scenes/buildings/workshop.tscn", Vector2i(50, 10))
	var wharf: Building = _place(w, "res://scenes/buildings/airship_wharf.tscn", Vector2i(70, 10))
	var camp: Building = _place(w, "res://scenes/buildings/warrior_camp.tscn", Vector2i(10, 30))
	var site: Building = _place(w, "res://scenes/buildings/temple.tscn", Vector2i(30, 30), false)
	var tower: Building = _place(w, "res://scenes/buildings/watchtower.tscn", Vector2i(50, 30))
	var depot: Building = _place(w, "res://scenes/buildings/wood_depot.tscn", Vector2i(70, 30))
	var B = GameCursor.Badge
	check(GameCursor.building_badge(site, braves, false) == B.HAMMER, "a construction site: hammer")
	check(GameCursor.building_badge(camp, braves, false) == B.SHIELD, "an intact training building: shield")
	check(GameCursor.building_badge(hut, braves, false) == B.SHIELD, "a hut with room: shield")
	check(GameCursor.building_badge(forester, braves, false) == B.SHIELD, "a forester with room: shield")
	check(GameCursor.building_badge(workshop, braves, false) == B.SHIELD, "a workshop with room: shield")
	check(GameCursor.building_badge(wharf, braves, false) == B.WALK,
		"the wharf takes no braves, so only a walk there")
	check(GameCursor.building_badge(depot, braves, false) == B.WALK, "the depot is no quarter")
	# Damaged: no longer usable, so the right-click repairs it.
	camp.health = int(camp.max_health * 0.5)
	check(GameCursor.building_badge(camp, braves, false) == B.HAMMER, "a damaged building: hammer (repair)")
	hut.health = int(hut.max_health * 0.5)
	check(GameCursor.building_badge(hut, braves, false) == B.HAMMER, "a damaged hut, too")
	# A hut without room.
	var full_hut: Hut = _place(w, "res://scenes/buildings/hut.tscn", Vector2i(10, 50)) as Hut
	for i in range(full_hut.crew_capacity()):
		var housed: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(14, 6, 56))
		housed.garrison_target = full_hut
		full_hut.crew.append(housed)
	check(GameCursor.building_badge(full_hut, braves, false) == B.WALK, "a full hut takes nobody: walk")
	# Without braves (warriors only) every work badge falls away.
	check(GameCursor.building_badge(site, none, true) == B.WALK, "warriors do not build")
	check(GameCursor.building_badge(workshop, none, true) == B.WALK, "nor work in a workshop")
	check(GameCursor.building_badge(forester, none, true) == B.WALK, "nor plant")
	# The watchtower is for those who may garrison it.
	check(GameCursor.building_badge(tower, none, true) == B.SHIELD, "a watchtower for warriors: shield")
	check(GameCursor.building_badge(tower, braves, false) == B.WALK, "braves cannot garrison it")
	_free_world(w)
