extends SceneTree

## TERRAIN TEXTURES — builds assets/textures/terrain/*.png (NOT part of the suite).
##
##   godot --path . --headless -s res://tests/tool_terrain_textures.gd
##   godot --path . --headless -s res://tests/tool_terrain_textures.gd -- <source dir> <output dir>
##
## Defaults: sources from tools/terrain_textures/quelle/, output to
## assets/textures/terrain/. Afterwards run `--headless --import` once.
## Documentation: tools/terrain_textures/LIESMICH.md.
##
## Ground (sand, grass, rock) from photos, per image:
##   1. centre crop to a square — the triplanar shader tiles a square in world
##      space, a 3:2 photo would be stretched;
##   2. resize to its target size (power of two, for clean mipmaps);
##   3. flatten the low-frequency lighting: the photos are 10-15 % brighter on one
##      side, which repeats as a light/dark checkerboard every 4 m tile;
##   4. make it seamless: blend with a copy shifted by half a tile, first along x,
##      then along y (each copy's own seam lies where its weight is 0). The blend is
##      variance-preserving so the blend zone does not go flat.
##
## Water is NOT a photo: a seamless grey detail map (mean 0.5), generated from
## periodic noise. water.gdshader takes the colour from the same `deep`/`crest`
## uniforms as the waterfall and only modulates brightness with this map — a
## coloured texture multiplied in had turned the sea near-black ultramarine.
##
## Deterministic: no randf(); all noise comes from an integer hash.

const GROUND: Dictionary = {
	"sand.png": 512,
	"grass.png": 1024,
	"rock.png": 512,
}
const WATER_SIZE: int = 512
## Low-frequency grid for the lighting flatten (cells per side).
const FLATTEN_CELLS: int = 8
## Fraction of the half tile, measured from the border, over which the shifted
## copy fades out. Wider = softer seam cure, but more of the image is a blend.
const SEAM_BLEND: float = 0.55

var _src_dir: String = "res://tools/terrain_textures/quelle"
var _out_dir: String = "res://assets/textures/terrain"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_src_dir = args[0]
	if args.size() > 1:
		_out_dir = args[1]
	var src: String = ProjectSettings.globalize_path(_src_dir)
	var out: String = ProjectSettings.globalize_path(_out_dir)
	DirAccess.make_dir_recursive_absolute(out)
	var failed: bool = false
	for file_name: String in GROUND:
		var img: Image = Image.load_from_file(src.path_join(file_name))
		if img == null or img.is_empty():
			push_error("Quelle fehlt: " + src.path_join(file_name))
			failed = true
			continue
		var done: Image = _ground(img, GROUND[file_name])
		done.save_png(out.path_join(file_name))
		print("%s  %dx%d -> %dx%d  %s" % [file_name, img.get_width(), img.get_height(),
			done.get_width(), done.get_height(), _report(done)])
	var water: Image = _water(WATER_SIZE)
	water.save_png(out.path_join("water.png"))
	print("water.png  erzeugt %dx%d  %s" % [WATER_SIZE, WATER_SIZE, _report(water)])
	quit(1 if failed else 0)


# --- Ground ------------------------------------------------------------------

func _ground(src: Image, size: int) -> Image:
	var img: Image = src.duplicate() as Image
	img.convert(Image.FORMAT_RGB8)
	var side: int = mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i(
		(img.get_width() - side) / 2, (img.get_height() - side) / 2, side, side))
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	var ch: Array = _to_channels(img)
	_flatten(ch, size)
	for axis in [0, 1]:
		_seamless(ch, size, axis)
	return _from_channels(ch, size)


## Divides out the low-frequency luminance: block means on a coarse grid,
## bilinearly interpolated (wrapping), every pixel scaled by global/local. Only the
## luminance is scaled, so the hue of the photo stays as it is.
func _flatten(ch: Array, n: int) -> void:
	var r: PackedFloat32Array = ch[0]
	var g: PackedFloat32Array = ch[1]
	var b: PackedFloat32Array = ch[2]
	var cells: int = FLATTEN_CELLS
	var cell: float = float(n) / float(cells)
	var block: PackedFloat32Array = PackedFloat32Array()
	block.resize(cells * cells)
	var count: PackedInt32Array = PackedInt32Array()
	count.resize(cells * cells)
	var total: float = 0.0
	for y in range(n):
		var by: int = mini(int(float(y) / cell), cells - 1)
		for x in range(n):
			var i: int = y * n + x
			var l: float = 0.2126 * r[i] + 0.7152 * g[i] + 0.0722 * b[i]
			var k: int = by * cells + mini(int(float(x) / cell), cells - 1)
			block[k] += l
			count[k] += 1
			total += l
	for k in range(block.size()):
		block[k] /= maxf(1.0, float(count[k]))
	var mean: float = total / float(n * n)
	for y in range(n):
		# Block centres sit at (j + 0.5) * cell; interpolate between them, wrapping.
		var fy: float = float(y) / cell - 0.5
		var y0: int = int(floor(fy))
		var ty: float = fy - float(y0)
		var ya: int = posmod(y0, cells)
		var yb: int = posmod(y0 + 1, cells)
		for x in range(n):
			var fx: float = float(x) / cell - 0.5
			var x0: int = int(floor(fx))
			var tx: float = fx - float(x0)
			var xa: int = posmod(x0, cells)
			var xb: int = posmod(x0 + 1, cells)
			var local: float = lerpf(
				lerpf(block[ya * cells + xa], block[ya * cells + xb], tx),
				lerpf(block[yb * cells + xa], block[yb * cells + xb], tx), ty)
			var f: float = mean / maxf(local, 0.001)
			var i: int = y * n + x
			r[i] *= f
			g[i] *= f
			b[i] *= f


## One axis of the seam cure: out = blend(img, img shifted by n/2 along `axis`).
## At the border the output is ALL shifted copy (whose wrap is the original's
## continuous interior), towards the middle it is all original (where the shifted
## copy has its own seam). Variance-preserving: the deviations from the mean are
## divided by the norm of the two weights, so the blend keeps its contrast.
func _seamless(ch: Array, n: int, axis: int) -> void:
	var half: int = n / 2
	var weights: PackedFloat32Array = PackedFloat32Array()
	weights.resize(n)
	for p in range(n):
		var e: float = float(mini(p, n - 1 - p)) / float(half)   # 0 at the border, 1 mid
		weights[p] = 1.0 - smoothstep(0.0, SEAM_BLEND, e)
	for c in range(3):
		var a: PackedFloat32Array = ch[c]
		var mean: float = 0.0
		for v in a:
			mean += v
		mean /= float(a.size())
		var out: PackedFloat32Array = PackedFloat32Array()
		out.resize(a.size())
		for y in range(n):
			for x in range(n):
				var s: float = weights[x] if axis == 0 else weights[y]
				var i: int = y * n + x
				var j: int = (y * n + (x + half) % n) if axis == 0 \
						else (((y + half) % n) * n + x)
				var norm: float = sqrt((1.0 - s) * (1.0 - s) + s * s)
				out[i] = mean + ((1.0 - s) * (a[i] - mean) + s * (a[j] - mean)) / norm
		ch[c] = out


# --- Water -------------------------------------------------------------------

## Seamless grey detail map: soft, domain-warped blotches plus thin bright ridges
## (caustic-like lines). All noise is periodic on the tile, so the map wraps.
func _water(n: int) -> Image:
	var v: PackedFloat32Array = PackedFloat32Array()
	v.resize(n * n)
	for y in range(n):
		for x in range(n):
			var u: float = float(x) / float(n)
			var w: float = float(y) / float(n)
			# Domain warp with two periodic fields — keeps the periodicity.
			var wu: float = u + 0.06 * (_fbm(u, w, 4, 3, 11) - 0.5)
			var ww: float = w + 0.06 * (_fbm(u, w, 4, 3, 23) - 0.5)
			var soft: float = _fbm(wu, ww, 4, 4, 5)
			var ridge: float = 1.0 - absf(2.0 * _fbm(wu, ww, 8, 3, 37) - 1.0)
			v[y * n + x] = 0.7 * soft + 0.3 * pow(ridge, 6.0)
	# Normalise to mean 0.5, std 0.17: the shader reads (t - 0.5) as a signed detail.
	var mean: float = 0.0
	for s in v:
		mean += s
	mean /= float(v.size())
	var variance: float = 0.0
	for s in v:
		variance += (s - mean) * (s - mean)
	var k: float = 0.17 / sqrt(variance / float(v.size()))
	var img: Image = Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * n * 3)
	for i in range(v.size()):
		var byte: int = clampi(int(round((0.5 + (v[i] - mean) * k) * 255.0)), 0, 255)
		data[i * 3] = byte
		data[i * 3 + 1] = byte
		data[i * 3 + 2] = byte
	img.set_data(n, n, false, Image.FORMAT_RGB8, data)
	return img


## Periodic fBm on the unit square: `period` lattice cells at the first octave,
## doubled each octave, so every octave wraps at 1.0.
func _fbm(u: float, w: float, period: int, octaves: int, salt: int) -> float:
	var sum: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var p: int = period
	for o in range(octaves):
		sum += amp * _gradient_noise(u * float(p), w * float(p), p, salt + o * 101)
		norm += amp
		amp *= 0.5
		p *= 2
	return sum / norm


## Periodic GRADIENT noise in [0, 1]. Not value noise: value noise keeps its
## lattice visible as soft squares — exactly the "Rechtecke" this map is meant to
## get rid of.
func _gradient_noise(x: float, y: float, period: int, salt: int) -> float:
	var x0: int = int(floor(x))
	var y0: int = int(floor(y))
	var fx: float = x - float(x0)
	var fy: float = y - float(y0)
	var a: float = _grad(posmod(x0, period), posmod(y0, period), salt, fx, fy)
	var b: float = _grad(posmod(x0 + 1, period), posmod(y0, period), salt, fx - 1.0, fy)
	var c: float = _grad(posmod(x0, period), posmod(y0 + 1, period), salt, fx, fy - 1.0)
	var d: float = _grad(posmod(x0 + 1, period), posmod(y0 + 1, period), salt, fx - 1.0, fy - 1.0)
	# Quintic fade: continuous second derivative, no creases along the lattice.
	var tx: float = fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
	var ty: float = fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0)
	return clampf(0.5 + 0.7 * lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty), 0.0, 1.0)


## Dot product of the lattice point's pseudo-random unit gradient with the offset.
func _grad(ix: int, iy: int, salt: int, dx: float, dy: float) -> float:
	var angle: float = _hash(ix, iy, salt) * TAU
	return cos(angle) * dx + sin(angle) * dy


## Integer hash to [0, 1) — no RNG state involved.
func _hash(x: int, y: int, salt: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + salt * 2147483647) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)


# --- Helpers -----------------------------------------------------------------

func _to_channels(img: Image) -> Array:
	var n: int = img.get_width() * img.get_height()
	var data: PackedByteArray = img.get_data()
	var r: PackedFloat32Array = PackedFloat32Array()
	var g: PackedFloat32Array = PackedFloat32Array()
	var b: PackedFloat32Array = PackedFloat32Array()
	r.resize(n)
	g.resize(n)
	b.resize(n)
	for i in range(n):
		r[i] = float(data[i * 3]) / 255.0
		g[i] = float(data[i * 3 + 1]) / 255.0
		b[i] = float(data[i * 3 + 2]) / 255.0
	return [r, g, b]


func _from_channels(ch: Array, n: int) -> Image:
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * n * 3)
	for c in range(3):
		var a: PackedFloat32Array = ch[c]
		for i in range(n * n):
			data[i * 3 + c] = clampi(int(round(a[i] * 255.0)), 0, 255)
	var img: Image = Image.create_empty(n, n, false, Image.FORMAT_RGB8)
	img.set_data(n, n, false, Image.FORMAT_RGB8, data)
	return img


## Seam check for the console: mean luminance step across the wrap vs. inside the
## image (both axes), and the spread of the 2x2 quadrant means (lighting gradient).
func _report(img: Image) -> String:
	var n: int = img.get_width()
	var inner: float = 0.0
	var wrap: float = 0.0
	for p in range(n):
		inner += absf(_lum(img, n / 2, p) - _lum(img, n / 2 + 1, p))
		inner += absf(_lum(img, p, n / 2) - _lum(img, p, n / 2 + 1))
		wrap += absf(_lum(img, n - 1, p) - _lum(img, 0, p))
		wrap += absf(_lum(img, p, n - 1) - _lum(img, p, 0))
	var q: Array[float] = []
	for qy in 2:
		for qx in 2:
			var s: float = 0.0
			var k: int = 0
			for y in range(qy * n / 2, (qy + 1) * n / 2, 4):
				for x in range(qx * n / 2, (qx + 1) * n / 2, 4):
					s += _lum(img, x, y)
					k += 1
			q.append(s / float(k))
	return "Naht %.4f (innen %.4f)  Quadranten %.3f..%.3f" % [
		wrap / float(2 * n), inner / float(2 * n), q.min(), q.max()]


func _lum(img: Image, x: int, y: int) -> float:
	var c: Color = img.get_pixel(x, y)
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
