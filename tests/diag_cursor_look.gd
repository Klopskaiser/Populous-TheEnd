extends SceneTree

## Optik-Diagnose (2026-12-12): Bogen mit allen Bildern des Blitz-Mauszeigers
## (GameCursor), vierfach vergroessert. Zeilen: ohne Licht (Spiel) und mit Licht
## (Menue) fuer jedes Zusatzsymbol (keins, Laufen, Schwert, Hammer, Axt, Schild);
## Spalten: die Animationsbilder. Links je Zeile ein Bild in Originalgroesse auf
## Gelaende- und auf Menue-Farbe. Ziel: erstes Argument nach -- (sonst user://).
##
##   godot --path . --headless -s res://tests/diag_cursor_look.gd -- <ziel.png>

const ZOOM: int = 4
const PAD: int = 6
const C_GROUND: Color = Color(0.36, 0.42, 0.24)
const C_MENU: Color = Color(0.09, 0.06, 0.04)


func _initialize() -> void:
	var out: String = "user://cursor_look.png"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var s: int = GameCursor.SIZE + 2 * GameCursor.GLOW_MARGIN   # the larger image (with light)
	var cell: int = s * ZOOM + PAD
	var rows: Array = []
	for glow in [false, true]:
		for badge in range(GameCursor.Badge.size()):
			rows.append([glow, badge])
	var w: int = PAD + (s + PAD) * 2 + cell * GameCursor.FRAMES
	var h: int = PAD + cell * rows.size()
	var sheet: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.2, 0.2, 0.2))
	for r in range(rows.size()):
		var glow: bool = rows[r][0]
		var badge: int = rows[r][1]
		var y: int = PAD + r * cell
		var at: Vector2i = Vector2i.ONE * (GameCursor.GLOW_MARGIN - GameCursor.margin_for(glow))
		# Original size on the ground colour and on the menu colour.
		for k in range(2):
			var bg: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
			bg.fill(C_GROUND if k == 0 else C_MENU)
			bg.blend_rect(GameCursor.cursor_image(0, glow, badge), Rect2i(0, 0, s, s), at)
			sheet.blit_rect(bg, Rect2i(0, 0, s, s), Vector2i(PAD + k * (s + PAD), y))
		for f in range(GameCursor.FRAMES):
			var img: Image = GameCursor.cursor_image(f, glow, badge)
			var bg2: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
			bg2.fill(C_MENU if glow else C_GROUND)
			bg2.blend_rect(img, Rect2i(0, 0, s, s), at)
			bg2.resize(s * ZOOM, s * ZOOM, Image.INTERPOLATE_NEAREST)
			sheet.blit_rect(bg2, Rect2i(0, 0, s * ZOOM, s * ZOOM),
				Vector2i(PAD + (s + PAD) * 2 + f * cell, y))
	sheet.save_png(out)
	print("Bild: ", out)
	quit(0)
