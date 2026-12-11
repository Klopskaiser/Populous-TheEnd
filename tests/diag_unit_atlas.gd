extends SceneTree

## UNIT ATLAS — writes the unit sprite atlas the game builds (colour, mask and a
## tinted preview) to PNG, and lists per kind which animations came from delivered
## sheets (NOT part of the suite). Image work only, so it runs headless:
##   godot --path . --headless -s res://tests/diag_unit_atlas.gd -- <output dir>
## Without an output dir the files land in user://unit_atlas/.
##
## What it is for: a sheet the library rejects (wrong size, missing variant,
## missing manifest) silently falls back to the 16x24 placeholder. Here that
## shows as a tiny figure in a 64x96 cell, and in the list as "Platzhalter".

var _out_dir: String = "user://unit_atlas"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var atlas: Dictionary = UnitSpriteLibrary.build_atlas(UnitRenderer.KINDS)
	var colour: Image = (atlas.texture as ImageTexture).get_image()
	var mask: Image = (atlas.mask_texture as ImageTexture).get_image()
	colour.save_png(_out_dir.path_join("atlas.png"))
	mask.save_png(_out_dir.path_join("atlas_mask.png"))
	# Tinted like the unit shader: colour * mix(1, tribe colour, mask).
	var tint: Color = Unit.TRIBE_COLORS[0]
	var tinted: Image = colour.duplicate() as Image
	var c: PackedByteArray = tinted.get_data()
	mask.convert(Image.FORMAT_L8)
	var m: PackedByteArray = mask.get_data()
	for p in range(m.size()):
		var k: float = float(m[p]) / 255.0
		c[p * 4] = int(float(c[p * 4]) * lerpf(1.0, tint.r, k))
		c[p * 4 + 1] = int(float(c[p * 4 + 1]) * lerpf(1.0, tint.g, k))
		c[p * 4 + 2] = int(float(c[p * 4 + 2]) * lerpf(1.0, tint.b, k))
	Image.create_from_data(tinted.get_width(), tinted.get_height(), false, Image.FORMAT_RGBA8, c) \
		.save_png(_out_dir.path_join("atlas_blau.png"))
	print("Atlas %dx%d -> %s" % [colour.get_width(), colour.get_height(), _out_dir])
	for kind in UnitRenderer.KINDS:
		var manifest: Dictionary = AssetLibrary.json("units/%s/manifest.json" % kind)
		var real: PackedStringArray = PackedStringArray()
		var placeholder: PackedStringArray = PackedStringArray()
		for anim in PlaceholderSprites._anims_for(kind):
			if UnitSpriteLibrary._slice_sheet(kind, anim, manifest).is_empty():
				placeholder.append(String(anim))
			else:
				real.append(String(anim))
		print("  %-12s Sheets: %s" % [kind, ", ".join(real) if not real.is_empty() else "-"])
		if not placeholder.is_empty():
			print("  %-12s Platzhalter: %s" % ["", ", ".join(placeholder)])
	quit()
