class_name MoonStones extends Node3D

## The stones out of the three pits (campaign I.5 and I.6): slabs with a light in their cracks.
## They lie on the wagon, then in the niche where she studies them. Look only; hashed, no dice.

const SLABS: Array = [   # place, size, tilt (degrees)
	[Vector3(-0.42, 0.0, 0.1), Vector3(0.42, 1.05, 0.2), Vector3(-9.0, 14.0, 4.0)],
	[Vector3(0.12, 0.0, -0.25), Vector3(0.5, 1.25, 0.22), Vector3(7.0, -8.0, -3.0)],
	[Vector3(0.5, 0.0, 0.3), Vector3(0.36, 0.85, 0.19), Vector3(-5.0, -30.0, 8.0)]]
const ROCK: Color = Color(0.30, 0.32, 0.38)
const GLOW: Color = Color(0.45, 0.78, 1.0)

## 0 = asleep, 1 = she reads in them: brighter and restless.
var awake: float = 0.0

var _light: OmniLight3D = null
var _marks: StandardMaterial3D = null
var _clock: float = 0.0


static func create(size: float = 1.0, p_awake: float = 0.0) -> MoonStones:
	var out: MoonStones = MoonStones.new()
	out.name = "MoonStones"
	out.scale = Vector3.ONE * size
	out.awake = p_awake
	var rock: StandardMaterial3D = StandardMaterial3D.new()
	rock.albedo_color = ROCK
	rock.roughness = 0.9
	out._marks = StandardMaterial3D.new()
	out._marks.albedo_color = Color(0.1, 0.2, 0.3)
	out._marks.emission_enabled = true
	out._marks.emission = GLOW
	for entry in SLABS:
		var box: Vector3 = entry[1]
		var slab: Node3D = Node3D.new()
		slab.position = entry[0]
		slab.rotation_degrees = entry[2]
		out.add_child(slab)
		_box(slab, box, Vector3(0.0, box.y * 0.5, 0.0), rock)
		# Lines of signs on both faces.
		for i in range(5):
			var width: float = box.x * (0.45 + 0.3 * absf(sin(float(i) * 2.3 + box.y * 9.0)))
			_box(slab, Vector3(width, 0.035, box.z + 0.02),
				Vector3((box.x * 0.8 - width) * 0.4 * (1.0 if i % 2 == 0 else -1.0), box.y * (0.22 + 0.14 * float(i)), 0.0), out._marks)
	out._light = OmniLight3D.new()
	out._light.light_color = GLOW
	out._light.position = Vector3(0.0, 1.3, 0.0)
	out._light.omni_range = 7.0
	out.add_child(out._light)
	out._process(0.0)
	return out


static func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = mat
	parent.add_child(node)


func _process(delta: float) -> void:
	_clock += delta
	var slow: float = 0.5 + 0.5 * sin(_clock * 1.3)
	var quick: float = 0.5 + 0.5 * sin(_clock * 7.1 + 2.0 * sin(_clock * 2.7))
	var power: float = lerpf(0.5 + 0.3 * slow, 0.9 + 1.6 * quick, awake)
	_marks.emission_energy_multiplier = power
	_light.light_energy = power * lerpf(0.5, 1.6, awake)
