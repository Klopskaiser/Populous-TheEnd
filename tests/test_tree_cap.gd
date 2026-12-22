extends TestBase

## Caps of the skirmish maps (user spec 2026-12-22: 1000 / 4000 / 8000 trees, ferns root of
## that x 15), their shares per region, and the growth list that makes them affordable.

const FERN: TreeResource.TreeType = TreeResource.TreeType.FERN


func _forest(size: int, h: float = 6.5) -> Dictionary:
	var td: TerrainData = TerrainData.new(size)
	td.heights.fill(h)
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	return {"td": td, "nav": nav, "tm": tm}


func test_caps_by_map_size() -> void:
	var trees: Dictionary = {"island": 1000, "plateau": 1000, "seenland": 4000, "island_large": 4000,
		"flusstal": 4000, "vulkanwelt": 4000, "kontinent": 8000, "inselreich": 8000, "rampen": 8000}
	var ferns: Dictionary = {1000: 474, 4000: 949, 8000: 1342}
	var tm: TreeManager = TreeManager.new()
	check(tm.max_trees == TreeManager.MAX_TREES, "without a map's word (campaign) it stays at 1000")
	for map_id in MapGenerator.map_ids():
		check(MapGenerator.max_trees(map_id) == trees[map_id], "%s: %d trees" % [map_id, trees[map_id]])
		tm.set_max_trees(MapGenerator.max_trees(map_id))
		check(tm.fern_cap() == ferns[trees[map_id]], "%s: %d ferns" % [map_id, tm.fern_cap()])
	tm.free()


func test_regions_share_the_cap_and_a_felled_wood_grows_back_in_place() -> void:
	var w: Dictionary = _forest(MapGenerator.LARGE_SIZE)
	var tm: TreeManager = w.tm
	tm.set_max_trees(320)
	var sum: int = 0
	for share in tm._region_cap:
		sum += share
	check(sum >= 320 and sum <= 320 + tm._region_cap.size(), "the shares add up to the cap (%d)" % sum)
	# Fill the region around the middle to its share: nothing more sprouts there ...
	var full: Vector2i = Vector2i(100, 100)
	var r: int = tm._region_of(full)
	var spot: Vector2i = Vector2i(76, 76)
	while tm._region_count[r] < tm._region_cap[r]:
		tm.spawn_tree(spot, 4)
		spot = spot + Vector2i(4, 0) if spot.x < 138 else Vector2i(76, spot.y + 4)
	check(not tm.has_room_at(TreeResource.TreeType.STANDARD, full), "a full region takes no more")
	check(tm.has_room_at(TreeResource.TreeType.STANDARD, Vector2i(180, 180)), "its neighbour still does")
	check(tm.has_room_at(FERN, full), "ferns do not ask for the region")
	# ... until something is felled in it.
	tm.fell_tree(tm.tree_at(Vector2i(76, 76)))
	check(tm.has_room_at(TreeResource.TreeType.STANDARD, full), "a felled tree makes room where it stood")
	tm.free()


func test_a_small_map_is_one_region() -> void:
	var w: Dictionary = _forest(MapGenerator.STANDARD_SIZE)
	w.tm.set_max_trees(3)
	for i in range(3):
		check(w.tm.has_room_at(TreeResource.TreeType.STANDARD, Vector2i(60, 60)), "room for tree %d" % i)
		w.tm.spawn_tree(Vector2i(20 + i * 5, 70), 4)
	check(not w.tm.has_room_at(TreeResource.TreeType.STANDARD, Vector2i(60, 60)), "then the map is full")
	w.tm.free()


## Only growing trees cost time: full-grown ones and those off their ground leave the list,
## a cut one comes back.
func test_growth_list_holds_only_what_grows() -> void:
	var w: Dictionary = _forest(128)
	var tm: TreeManager = w.tm
	var grown: TreeResource = tm.spawn_tree(Vector2i(40, 40), 4)
	var young: TreeResource = tm.spawn_tree(Vector2i(60, 60), 1)
	tm.spawn_tree(Vector2i(80, 80), 1, TreeResource.TreeType.PALM)   # on grass: pauses
	check(tm._growing.size() == 1 and young.growing, "one of three grows (%d)" % tm._growing.size())
	tm.harvest_tree(grown)
	check(grown.growing, "cut down a stage it grows again")
	for i in range(8):
		tm.tick(50.0)
	check(young.growth == 4.0 and tm._growing.all(func(t) -> bool: return not is_instance_valid(t) \
		or t.wants_growth()), "done they leave the list")
	young.ignite()
	check(tm.burning_trees() == [young], "a burning tree is on the other list")
	tm.tick(5.0)
	check(tm.burning_trees().is_empty() and not tm.has_tree_at(Vector2i(60, 60)), "and leaves it burnt down")
	tm.free()


## A long list is worked off in turns; nobody grows slower for it.
func test_growth_in_turns_loses_no_time() -> void:
	var w: Dictionary = _forest(MapGenerator.LARGE_SIZE)
	var tm: TreeManager = w.tm
	var count: int = TreeManager.GROW_PER_TICK * 2 + 100
	for i in range(count):
		tm.spawn_tree(Vector2i(80 + (i % 40) * 3, 90 + (i / 40) * 3), 1)
	for i in range(300):
		tm._clock += 0.1
		tm._tick_growth()
	var expected: float = 1.0 + 30.0 / TreeResource.GROWTH_TIME
	var worst: float = 0.0
	for tree in tm.trees:
		worst = maxf(worst, absf(tree.growth - expected))
	check(worst <= 0.3 / TreeResource.GROWTH_TIME + 0.0001, "all within three ticks of 30 s growth (off by %.4f)" % worst)
	tm.free()


func test_minimap_picture_shows_trees_not_ferns() -> void:
	var w: Dictionary = _forest(128)
	w.tm.spawn_tree(Vector2i(64, 32), 3)
	w.tm.spawn_tree(Vector2i(32, 64), 4, FERN)
	var img: Image = Minimap.tree_image(w.tm.trees, 128, 128.0, true)
	check(img.get_pixel(64, 32).a == 1.0, "the tree has its pixel")
	check(img.get_pixel(32, 64).a == 0.0 and img.get_pixel(64, 64).a == 0.0, "a fern and bare ground have none")
	w.tm.free()


func test_wild_animals_stop_at_their_own_cap() -> void:
	var w: Dictionary = _forest(MapGenerator.LARGE_SIZE)
	var am: AnimalManager = AnimalManager.new()
	am.tree_manager = w.tm
	for i in range(Balance.ANIMAL_CAP_MAX * 2 + 200):
		w.tm.spawn_tree(Vector2i(70 + (i % 50) * 3, 70 + (i / 50) * 3), 4)
	check(am.animal_cap() == Balance.ANIMAL_CAP_MAX, "1200 trees feed %d animals" % am.animal_cap())
	check(am.animal_cap(true) == Balance.ANIMAL_CAP_MAX * int(Balance.PLAGUE_CAP_FACTOR), "a plague four times as many")
	am.free()
	w.tm.free()
