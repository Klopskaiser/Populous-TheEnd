extends "einstellung_9.gd"
# 59 s camera and action study. Angles are heading from +Z, pitch and bank.
# Launch in the same standalone render project as shot 9.
const Ruins = preload("schlacht_truemmer.gd")
# Screen seconds to action time. The title overlaps the last camera lift.
const TIMING = [
[0.,0.],[3.2,3.],[4.32,3.68],[6.68,4.87],[7.,5.],[7.95,5.43],[8.95,5.88],
[10.15,6.34],[11.52,7.06],[12.25,7.56],[13.17,8.1],[14.45,8.8],[15.4,9.55],
[17.1,10.8],[18.25,11.4],[19.65,11.75],[20.25,12.1],[21.75,12.63],[23.85,13.45],
[25.75,14.48],[28.6,16.9],[29.6,17.6],[33.5,19.8],[37.4,22.6],[40.1,24.6],
[42.,26.],[46.,29.92],[47.86,31.57],[49.45,32.62],[51.,33.92],[53.5,36.5],[55.1,39.],[59.,45.]]
const DURATION=59
const SHOT = [
[0,28.22,4.59,1,90,-13,0],[.74,29.7,4.59,1,90,0,1],
[1.4,29.74,4.59,1,90,6,0],[2.83,29.74,4.59,1,90,6,0],
[3.18,29.74,4.59,1.52,32,-8,4],[3.48,29.61,4.59,2.77,-58,-29,-3],
[3.68,29.24,4.59,3.22,-91,-35,1],[4.29,27.21,3.04,3.23,-90,-32,1],
[4.84,25.22,1.59,3.23,-90,-14,-2],[5,24.4,1.59,3.23,-90,-4,0],
[5.33,22.5,1.59,3.22,-76,-5,1],[5.61,22.17,1.57,3.15,-16,3,4],
[5.78,22.,1.54,3.11,-13,2,1],[6.03,21.6,1.55,2.91,-80,-3,-3],[6.31,20.78,1.55,2.18,-116,-5,-3],
[6.49,20.2,1.51,1.72,-119,-6,-2],[7,19.1,1.57,.14,-116,-7,2],[7.38,18.53,1.57,-.44,-109,-10,2],
[7.68,18.,1.54,-1.48,-111,-11,1],[8.03,17.22,1.51,-2.36,-127,-12,0],[8.37,16.37,1.47,-3.12,-153,-3,-2],
[8.75,15.47,1.26,-3.93,-154,3,-4],[9.15,13.45,1.22,-4.78,-139,1,-5],
[9.56,10.87,1.34,-5.7,-115,-4,-4],[10,8.35,1.55,-8.6,-168,-4,3],
[10.48,7.37,1.55,-10.9,-201,-6,1],[10.69,6.83,1.55,-12.1,-206,-7,1],[11.12,6.1,1.55,-14.43,-151,-6,-3],[11.69,5.97,1.54,-15.08,-141,-6,-1],
[11.92,5.9,1.5,-16.2,-142,-3,-1],[12.35,6.01,1.55,-16.95,-149,-5,1],[12.68,6.24,1.52,-18.05,-158,-5,1],
[13.21,6.46,1.32,-20.4,-175,-5,4],[13.76,7.08,1.43,-22.04,-225,-23,-3],[14.02,7.47,1.46,-22.98,-241,-26,0],
[14.48,9.25,1.53,-25.5,-236,4,1],[14.98,12.25,1.58,-25.4,-191,38,-5],
[15.33,13.55,1.05,-24.95,-227,-16,16],[15.67,14.18,.37,-25.02,-253,-39,23],
[16.13,14.26,.45,-25.1,-259,-23,14],[16.9,15.92,1.32,-26.1,-248,-1,4],
[17.61,17.92,1.47,-27.5,-159,9,0],[18.45,18.48,1.53,-30.41,-161,10,-2],
[19.3,18.6,1.57,-34.2,-173,10,0],[20.6,18.23,1.56,-40.22,-185,17,-3],
[22,16.9,1.5,-46.1,-174,26,-1],[23.36,15.41,1.54,-51.1,-169,22,3],
[24.08,15,1.61,-52,-175,17,1],[24.6,15,1.37,-52,-179,26,-5],
[25.3,15,1.56,-52,-175,39,4],[26,15,1.42,-52,-176,0,-2],
[27,15,1.48,-52,-176,6,0],[29.92,15,1.48,-52,-176,31,2],
[30.97,15,1.57,-52,-175,29.8,0],[31.57,15,1.56,-52,-175,24,0],
[32.76,15,1.46,-52,-176,12,1],[33.41,15,1.22,-52,-176,9,0],[33.92,15,1.,-52,-176,7,1],
[34.1,15,.84,-52,-176,6,1],[34.6,15,.83,-52,-176,4,0],
[35.82,15,.75,-52,-177,-12,1],[36.6,15,.63,-52,-177,-12,1]]
const HOUSES = [
["watchtower",-9.5,21,0],["watchtower",10.5,20,0],["hut3",-13,5,70],["hut2",13.5,7.8,-65],
["hut4",-14.5,-10,95],["warrior_camp",17,-14,-80],["hut1",-25,3,60],
["training_hall",-20,-27,70],["hut2",13,-31,-40],["temple",1,-52,0],
["hut4",-13,-45,35],["hut1",24,-39,-60],["workshop",-34,-14,80],
["hut2",33,-22,-80],["sawmill",-33,-40,50],["hut4",1,-8,0],["hut2",-.8,-31,45],
["hut3",29,-52,-70],["hut1",-7,-20,90],["hut2",26,-9,-30]]
var events = []
var blaze = []
var clouds = []
var shards = []
const Grip = preload("schlacht_griff.gd")
var hands = []
var fingers = []
var arms = []
var soil_material
var grip_at = Vector3.ZERO
var cord_down = Vector3.DOWN
var sky_flash
var flood
var label
var overlay
var hot = StandardMaterial3D.new()
var flashes_at = [8.78,11.78,15.05,30.9]
var stage_sun
var funnel = []
var sound_sources = {}
var lava_material
var sparks
var ridge_army
var title
var decor = {}
var temp_people = []
var army_mesh

func _initialize():
	seed(4242)
	RenderingServer.global_shader_parameter_add("film_zeit",RenderingServer.GLOBAL_VAR_TYPE_FLOAT,0.)
	var args = OS.get_cmdline_user_args()
	outdir = args[0]
	DirAccess.make_dir_recursive_absolute(outdir)
	# "double" renders two samples per exposure. Average consecutive pairs for 24 fps.
	if args.size()>1 and args[1]=="double":
		sample_pair = true
		frames = range(int(args[2]) if args.size()>2 else 0,DURATION*48)
	elif args.size()>1:
		for f in args[1].split(","): frames.append(int(f))
	else: frames = range(DURATION*24)
	stage.size = Vector2i(1280,720)
	stage.msaa_3d = Viewport.MSAA_2X
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(cam)
	cam.near = .022
	cam.far = 1050
	hot.albedo_color = Color("ffbe54")
	hot.emission_enabled = true
	hot.emission = Color(5,1.15,.16)
	world()
	home()
	battle()
	disaster()
	last_act()
	pasture()
	wind()
	verges()
	pursuit()
	congregation()
	crossroads()
	# Peripheral impacts, timed in world space independently of the camera.
	catapult(5.32,6.65,Vector3(-19,2,-8),Vector3(6.85,0,3.24),6.2,Vector3(10.15,0,1.67),.78,0)
	catapult(17.16,18.86,Vector3(9,3,-68),Vector3(19.42,0,-48.9),8.6,Vector3(16.29,0,-47.38),.78,1)
	fire_pair()
	graphics()
	call_deferred("pose",frames[0]/24.)
	RenderingServer.frame_post_draw.connect(capture)

func group(parent,location=Vector3.ZERO):
	var n = Node3D.new()
	parent.add_child(n)
	n.position = location
	return n

func blob(parent,at,size,color):
	if not decor.has(color):
		var sphere = SphereMesh.new()
		sphere.radial_segments = 12
		sphere.rings = 7
		sphere.material = StandardMaterial3D.new()
		sphere.material.albedo_color = Color(color)
		decor[color] = sphere
	var m = mesh_at(decor[color],at,parent)
	m.scale = size
	return m

func segment(parent,a,b,r,color):
	var rod = CylinderMesh.new()
	rod.radial_segments = 8
	rod.top_radius = r
	rod.bottom_radius = r*1.08
	rod.height = 1.
	var o = mesh_at(rod,Vector3.ZERO,parent,color)
	line(o,a,b)
	return o

func line(o,a,b):
	o.position = (a+b)*.5
	o.scale = Vector3(1,maxf(.001,a.distance_to(b)),1)
	o.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func asset(path,at,size,yaw):
	var o = model(path)
	o.position = at
	o.rotation_degrees.y = yaw
	o.scale = Vector3.ONE*size
	for mi in o.find_children("*","MeshInstance3D",true,false):
		for j in mi.mesh.get_surface_count():
			var mat = mi.mesh.surface_get_material(j)
			if not mat: continue
			var key = mat.resource_name.to_lower()
			if "stamm" in key or "flag" in key or "schild" in key or "ballon" in key or "emblem" in key:
				mat.vertex_color_use_as_albedo = false
				mat.albedo_texture = null
				mat.albedo_color = Color("887967")
		if "Flag" in mi.name: mi.visible = false
	return o

func glow(at,r,energy):
	var l = OmniLight3D.new()
	stage.add_child(l)
	l.position = at
	l.omni_range = r
	l.light_color = Color("ff7831")
	l.light_energy = energy
	return l

func smoke(parent,at,width,light=false):
	var q = mesh_at(QuadMesh.new(),at,parent)
	q.scale = Vector3.ONE*width
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = width*2
	var mat = ShaderMaterial.new()
	mat.shader = preload("ballen.gdshader")
	mat.set_shader_parameter("hell",Color("ac9b8a") if light else Color("524440"))
	mat.set_shader_parameter("dunkel",Color("443634") if light else Color("190f13"))
	mat.set_shader_parameter("eigen",randf()*37.)
	mat.set_shader_parameter("weich",.75)
	q.material_override = mat
	return q

func fire(parent,at,size,count=19):
	var node = MultiMeshInstance3D.new()
	parent.add_child(node)
	node.position = at
	node.scale = Vector3.ONE*size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 6.
	var m = MultiMesh.new()
	node.multimesh = m
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = QuadMesh.new()
	m.instance_count = count
	var mat = ShaderMaterial.new()
	mat.shader = preload("feuer.gdshader")
	node.material_override = mat
	blaze.append([m,randf(),count])
	return node

func burning(at,size):
	fire(stage,at,size)
	glow(at+Vector3.UP*1.1,size*3.,4.6)
	for i in 6:
		clouds.append([smoke(stage,at,2),at,size,randf(),randf()])

func burst(at,t,size,embers_only=false):
	var flash = fire(stage,at,1.,38)
	var l = glow(at,11,0)
	events.append(func(now):
		var a = now-t
		flash.visible = a>-.07 and a<2.1
		flash.scale = Vector3.ONE*size*(.15+.93*smoothstep(-.07,.15,a))*(1.001-smoothstep(.22,2.1,a))
		l.light_energy = 20.*exp(-absf(a)*6.))
	for i in 35:
		var b = box(stage,at,Vector3(randf_range(.04,.18),randf_range(.1,1.3),.12),"482c1c")
		var v = Vector3(randf_range(-1,1),randf_range(.1,1.3),randf_range(-1,1))*randf_range(3.,10.)
		if embers_only:
			b.scale=Vector3(.32,.08,.32)
			b.material_override=hot
			v*=.42
		shards.append([b,at,v,t,.52 if embers_only else 5.])
		if i%6==0: fire(b,Vector3.ZERO,.21,6)
	for i in 8:
		var puff = smoke(stage,at,5)
		var drift = Vector3(randf_range(-2.,2.),randf_range(2.,5.),randf_range(-2.,2.))
		events.append(func(now):
			var a = now-t
			puff.visible = a>.1 and a<6
			puff.position = at+a*drift
			puff.scale = Vector3.ONE*(size*.75+smoothstep(.05,1.,a)*size*1.1)
			puff.material_override.set_shader_parameter("kraft",1.-smoothstep(2.,6.,a)))


func world():
	var env = Environment.new()
	cam.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky.shader = preload("stillwinkel_himmel.gdshader")
	sky.set_shader_parameter("wolken",texture(WORK+"trailer/karten/strand_wolken.png"))
	sky.set_shader_parameter("sonne",Vector3(1,.168,-.024))
	sky.set_shader_parameter("groesse",.115)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3cff3")
	env.ambient_light_energy = .41
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.
	env.fog_enabled = true
	env.fog_density = .0032
	env.fog_sky_affect = 0
	env.fog_light_color = Color("978783")
	env.glow_enabled = true
	env.glow_intensity = .62
	stage_sun = DirectionalLight3D.new()
	stage.add_child(stage_sun)
	stage_sun.rotation_degrees = Vector3(-26,94,0)
	stage_sun.light_color = Color("ffdfa6")
	stage_sun.shadow_enabled = true
	stage_sun.directional_shadow_max_distance = 74
	var soil = PlaneMesh.new()
	soil.size = Vector2(640,640)
	var ground = mesh_at(soil,Vector3.ZERO,stage)
	shader(ground,"""
shader_type spatial;
uniform sampler2D dirt:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D turf:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 palm_l;
uniform vec3 palm_r;
varying vec2 world;
void vertex(){world=VERTEX.xz;}
float contact(vec2 p, vec3 hand){
	vec2 delta=(p-hand.xz)*vec2(.65,1.);
	return exp(-dot(delta,delta)*345.)*(1.-smoothstep(.02,.15,hand.y));
}
void fragment(){
vec2 p=world;
float g=sin(p.x*.9+sin(p.y*.45))*.17+sin(p.y*.8)*.21;
float wear=1.-smoothstep(10.,23.,length(p-vec2(12.,-15.))+g*6.);
ALBEDO=mix(texture(turf,p*.16).rgb*vec3(.44,.46,.39),texture(dirt,p*.23).rgb*vec3(.55,.41,.32),wear);
float detail=texture(dirt,p*1.72).r;
ALBEDO*=mix(1.,.51+detail*.87,wear);
ALBEDO*=1.-.69*max(contact(p,palm_l),contact(p,palm_r));
ROUGHNESS=.91;
}""")
	soil_material=ground.material_override
	ground.material_override.set_shader_parameter("dirt",texture("../assets/textures/terrain/sand.png"))
	ground.material_override.set_shader_parameter("turf",texture("../assets/textures/terrain/grass.png"))
	# Slopes meet at x=68. Infantry follows this same surface on both sides.
	var hill=PlaneMesh.new()
	hill.size=Vector2(80.,212.)
	hill.subdivide_width=79
	hill.subdivide_depth=105
	var hill_node=mesh_at(hill,Vector3(68,0,0),stage)
	hill_node.extra_cull_margin=12.
	shader(hill_node,"""
shader_type spatial;
uniform sampler2D grass:source_color,repeat_enable,filter_linear_mipmap_anisotropic;
void vertex(){
	VERTEX.y=10.08-.009*VERTEX.z*VERTEX.z-.38*sqrt(VERTEX.x*VERTEX.x+4.)-.08*VERTEX.x;
	NORMAL=normalize(vec3(.38*VERTEX.x/sqrt(VERTEX.x*VERTEX.x+4.)+.08,1.,.018*VERTEX.z));
}
void fragment(){
	vec2 p=UV*vec2(13.,35.);
	float flecks=texture(grass,p).g*.49+texture(grass,p*.34).g*.38;
	float trail=1.-smoothstep(.17,.56,abs(p.y-17.5+sin(p.x*1.1)*.49));
	ALBEDO=mix(vec3(.026,.039,.014),vec3(.11,.072,.036),trail)+vec3(.34,.32,.18)*flecks;
}
""")
	hill_node.material_override.set_shader_parameter("grass",ground.material_override.get_shader_parameter("turf"))
	for j in 35:
		var angle = randf_range(.66,5.62)
		blob(stage,Vector3(165*cos(angle),-8,160*sin(angle)),Vector3(100,randf_range(42,112),120),"4a4950")
	var trees = Trees.new()
	var leaves = leaf_mat("laub")
	bark.albedo_texture = texture(WORK+"trailer/karten/rinde.png")
	for i in 4: crowns.append(trees.laubbaum(320+i,1,leaves,bark))
	for i in 610:
		var x = randf_range(-120,110)
		var z = randf_range(-155,86)
		if abs(x)<39 and z<27 and z> -64: continue
		if x>0 and abs(z)<x*.58: continue
		if abs(x-12)<43 and z< -64 and z> -125: continue
		var tree = mesh_at(crowns.pick_random(),Vector3(x,-.1,z),stage)
		tree.scale = Vector3.ONE*randf_range(5.,14.)
		tree.rotation.y = randf()*TAU
	for i in 22:
		var th = randf_range(.14,1.08) if i%2 else randf_range(2.07,PI-.17)
		var tree = mesh_at(crowns.pick_random(),Vector3(12+cos(th)*31,0,-92+sin(th)*31),stage)
		tree.scale = Vector3.ONE*randf_range(4.,8.)
		events.append(func(t):
			tree.rotation.z = -signf(cos(th))*1.56*smoothstep(26.6+th*.39,28.6+th*.39,t)
			tree.rotation.x = sin(th)*.81*smoothstep(26.8,29.,t))
	for row in HOUSES:
		var at = Vector3(row[1],0,row[2])
		var house = asset("../assets/models/buildings/"+row[0]+".glb",at,1.65,row[3])
		if row[1]==13:
			events.append(func(t): house.visible = t<15.07)
			var beams = group(stage,at)
			for x in [-2,2]:
				for z in [-2,2]:
					segment(beams,Vector3(x,0,z),Vector3(x,3,z),.14,"362119")
				segment(beams,Vector3(x,3,-2),Vector3(x,3,2),.12,"281913")
				segment(beams,Vector3(x,3,-2),Vector3(0,5,-2),.14,"291b15")
			fire(beams,Vector3.ZERO,2.4)
			events.append(func(t): beams.visible = t>=15.07)
		elif row[1] not in [-13,1,33] or row[2]==5:
			burning(at+Vector3(1.3,2.25,1.27),randf_range(1.6,2.9))
	for a in [Vector3(21,0,-5),Vector3(3,0,-12),Vector3(12,0,-21),Vector3(22,0,-32),Vector3(8,0,-41),Vector3(25,0,-49)]:
		burning(a,1.35)
	for j in 130:
		var pos2 = Vector3(randf_range(-2.,26.),.03,randf_range(-48.,3.))
		var debris = box(stage,pos2,Vector3(.09,.07,randf_range(.18,1.31)),"432d22")
		debris.rotation.y = randf()*TAU
	army()
	var random=RandomNumberGenerator.new()
	random.seed=73625
	for i in 156:
		var dx=random.randf_range(-18.,-3.)
		var z=random.randf_range(-21.,21.)
		var y=10.08-.009*z*z-.38*sqrt(dx*dx+4.)-.08*dx
		if absf(z+sin((dx+40.)*.179)*2.97)<1.9: continue
		var place=Vector3(68.+dx,y-.18,z)
		if i%6==0 and absf(z)>10.:
			var tree=mesh_at(crowns[i%4],place,stage)
			tree.scale=Vector3.ONE*random.randf_range(3.,7.)
		elif i%3==0:
			var stone=blob(stage,place,Vector3(1.7,1.1,2.1),["555149","746758","635543"][i%5%3])
			stone.scale*=random.randf_range(.41,1.32)
			stone.rotation=Vector3(.32,i,.56)
		else:
			var bush=mesh_at(crowns[i%4],place-Vector3.UP*.47,stage)
			bush.scale=Vector3.ONE*random.randf_range(1.1,2.05)

	hillside_grass(random)

func hillside_grass(random):
	var grass=MultiMeshInstance3D.new()
	stage.add_child(grass)
	grass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm=MultiMesh.new()
	grass.multimesh=mm
	mm.transform_format=MultiMesh.TRANSFORM_3D
	var blades=SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 7:
		var base=Vector3(random.randf_range(-.11,.11),-.04,random.randf_range(-.12,.12))
		for p in [Vector3(-.028,0,0),Vector3(.028,0,0),Vector3(.114,random.randf_range(.21,.41),.02)]:
			blades.add_vertex(base+p.rotated(Vector3.UP,j*2.39))
	blades.generate_normals()
	mm.mesh=blades.commit()
	mm.instance_count=65000
	for i in mm.instance_count:
		var dx=random.randf_range(-29.,.5)
		var z=random.randf_range(-20.,20.)
		var y=10.08-.009*z*z-.38*sqrt(dx*dx+4.)-.08*dx
		var distance=absf(z+sin((dx+40.)*.179)*2.97)
		var h=(.96+.24*sin(dx*1.6+z)+.22*cos(z-dx))*(.12+smoothstep(.85,2.1,distance))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,random.randf()*TAU).scaled(Vector3(1.,h,1.)),Vector3(68.+dx,y,z)))
	shader(grass,"""
shader_type spatial;
render_mode cull_disabled;
uniform float time;
varying float h;
varying float tone;
void vertex(){
	h=clamp(VERTEX.y*2.85,0.,1.);
	vec3 p=MODEL_MATRIX[3].xyz;
	tone=.72+.19*sin(p.x*1.3+p.z*.8)+.11*sin(p.z*2.);
	VERTEX.z+=.11*h*sin(time*3.+p.x+p.z*1.8);
}
void fragment(){
	NORMAL=mat3(VIEW_MATRIX)*normalize(vec3(-.24,1.,0.));
	ALBEDO=mix(vec3(.022,.038,.009),vec3(.29,.34,.06),h)*tone;
}
""")


func army():
	ridge_army = group(stage)
	# Instanced silhouettes on the ridge, in multiple ranks.
	for idx in 4:
		var many = MultiMeshInstance3D.new()
		ridge_army.add_child(many)
		var mm = MultiMesh.new()
		many.multimesh = mm
		var unit = CapsuleMesh.new()
		unit.radial_segments = 6
		unit.rings = 2
		unit.radius = [.265,.166,.032,.13][idx]
		unit.height = [1.71,.37,2.68,.78][idx]
		mm.mesh = unit
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = 440
		many.extra_cull_margin=12.
		shader(many,"""
shader_type spatial;
uniform float time;
void vertex(){
	float dx=MODEL_MATRIX[3].x-68.;
	VERTEX.y+=.047*sin(15.*time+float(INSTANCE_ID)*4.3)-.38*sqrt(dx*dx+4.)-.08*dx;
}
void fragment(){ ALBEDO=vec3(.009,.007,.015); }
""")
		for i in mm.instance_count:
			var z = (i%110-55)*1.36+sin(i*3.1)*.24
			var h = 10.08-.009*z*z
			var at = Vector3(1.65*floor(i/110.)+.81*sin(i*8.),h+[.81,1.824,1.56,1.22][idx],z+[0.,0.,.37,-.34][idx])
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.FORWARD,[0.,0.,-.19,.76][idx]),at))
	events.append(func(t):
		ridge_army.position = Vector3(75.65-minf(6.,t)*3.,0,0))

# A 3 m storey with 15 risers, a full landing at either end and a clear door.
const STAIR_TOP=29.18
const TREAD=.275
const RISE=.20
func home():
	var room=group(stage)
	var timber="58382a"
	var mud="875639"
	for z in [-1.57,3.57]:
		box(room,Vector3(30.42,3,z),Vector3(.24,6,2.18),mud)
	for z in [-.39,2.39]:
		box(room,Vector3(30.42,4.6,z),Vector3(.33,2.4,.15),timber)
	box(room,Vector3(30.42,1.97,1),Vector3(.32,3.94,3.1),mud)
	box(room,Vector3(30.42,5.85,1),Vector3(.34,.88,3.3),timber)
	box(room,Vector3(30.31,3.94,1),Vector3(.63,.14,3.08),timber)
	box(room,Vector3(24.31,3,-.17),Vector3(.27,6,5.17),mud)
	box(room,Vector3(24.31,4.17,3.32),Vector3(.27,3.66,1.92),timber)
	box(room,Vector3(24.31,3,4.29),Vector3(.28,6,.48),timber)
	for z in [-2.57,4.52]:
		box(room,Vector3(27.35,3,z),Vector3(6.36,6,.22),mud)
		for j in 9:
			box(room,Vector3(24.55+.70*j,3,z-sign(z)*.14),Vector3(.11,6,.12),timber)
	for i in 14:
		var x=STAIR_TOP-(i+.5)*TREAD
		var y=3.-(i+1)*RISE
		box(room,Vector3(x,y-.05,3.21),Vector3(TREAD+.025,.1,1.72),"825535" if i%2 else "794b31")
		box(room,Vector3(x-.122,y-.145,3.21),Vector3(.045,.15,1.67),timber)
		box(room,Vector3(x-.13,y-.027,3.21),Vector3(.046,.063,1.74),"ad7647")
		if i%2==0:
			segment(room,Vector3(x,y,2.4),Vector3(x,y+.9,2.4),.036,timber)
	for z in [2.4,4.06]:
		segment(room,Vector3(STAIR_TOP,3.82,z),Vector3(STAIR_TOP-14*TREAD,1.02,z),.052,"966040")
		segment(room,Vector3(STAIR_TOP,2.82,z),Vector3(STAIR_TOP-14*TREAD,.02,z),.088,timber)
	for j in 6:
		var x=STAIR_TOP-.15-.82*j
		segment(room,Vector3(x,3,2.26),Vector3(x,3.89,2.26),.05,timber)
	segment(room,Vector3(24.46,3.89,2.26),Vector3(29.04,3.89,2.26),.055,timber)
	for i in 12:
		box(room,Vector3(27.37,5.96,-2.36+i*.61),Vector3(6.3,.26,.59),timber)
		box(room,Vector3(27.37,-.061,-2.36+i*.61),Vector3(6.26,.12,.607),"744329")
	box(room,Vector3(29.8,2.91,1),Vector3(1.24,.18,7.05),timber)
	box(room,Vector3(26.76,2.91,-.12),Vector3(4.84,.18,4.94),timber)
	for i in 5: box(room,Vector3(27.4,5.71,-2+i*1.52),Vector3(6.29,.28,.16),"35211e")
	var warm=glow(Vector3(27.1,3.6,3.34),4.6,2.65)
	var doorway=glow(Vector3(23.,1.4,3.26),4.5,2.7)
	doorway.light_color=Color("fce2bd")
	var shell=asset("../assets/models/buildings/hut3.glb",Vector3(27.4,0,1),1.65,-50)
	events.append(func(t):
		warm.visible=t<7.
		doorway.visible=t<7.
		room.visible=t<7.
		shell.visible=t>=7.)

func stair_height(x):
	# A footfall takes two treads. The eyes descend smoothly between plants.
	var down=clampf((STAIR_TOP+.5*TREAD-x)/TREAD,0.,15.)
	var phase=down*PI
	return 4.59-down*RISE+(.042*sin(phase)-.018*sin(phase*2.))*sin(PI*down/15.)


func pursuit():
	var tank=asset(WORK+"trailer/modelle/tank_cannon_near.glb",Vector3(20.1,0,14.),1.39,175)
	var wheels=tank.find_children("Wheel_*","Node3D",true,false)
	var turret=tank.find_child("Turret",true,false)
	var flywheel=tank.find_child("Flywheel",true,false)
	var piston=tank.find_child("Piston",true,false)
	var rod=tank.find_child("ConRod",true,false)
	var origin=piston.position
	var axle=rod.position
	events.append(func(t):
		var run=clampf(t-3.,0.,3.86)
		var d=6.9*run-3.45*pow(maxf(0.,run-2.86),2.)
		tank.position.z=34.81-d
		tank.position.x=18.6+.084*d
		tank.rotation.z=.013*sin(2.1*d)
		var a=d/(.725*1.39)
		for wheel in wheels: wheel.rotation.x=a
		turret.rotation.y=.14+.396*smoothstep(5.31,5.73,t)
		var crank=a/.5417
		flywheel.rotation.x=crank
		var offset=.06*sin(crank)
		piston.position=origin-Vector3(0,0,.06*(1.-cos(crank))+.28-sqrt(.0784-offset*offset))
		rod.position=axle+Vector3(0,-offset,.06*(cos(crank)-1.))
		rod.rotation.x=-asin(offset/.28))
	for side in [-1,1]:
		for j in 12:
			var puff=smoke(stage,Vector3.ZERO,1.3,j%3==0)
			events.append(func(t):
				var u=fposmod(t*.82+j/12.+side*.13,1.)
				var exhaust=j%3!=0
				puff.position=tank.position+Vector3(.56*side+u*sin(j),4.13+u*3.,2.+u*6.) if exhaust else tank.position+Vector3(side*(1.46+u*1.96),.93+u*.88,-.4+u*3.)
				puff.scale=Vector3.ONE*(.67+2.6*u)
				puff.material_override.set_shader_parameter("kraft",.88*sin(PI*sqrt(u))))
	# Scouts scatter in front of the approaching tracks.
	for i in [1,3]:
		var actor=person("brave" if i%2 else "krieger",Vector3.ZERO,-100)
		events.append(func(t):
			var u=clampf(t-4.1-.14*i,0.,4.)
			actor.position=Vector3(17.25-2.69*u,0,14.4+i*1.12-.62*u)
			march(actor,u*1.8+i*.27,"walk" if u<4. else "stand"))

	fire_tank(tank)

# The driver and gunner ride inside. One shot as the camera looks back.
func fire_tank(tank):
	var muzzle=tank.find_child("Muzzle",true,false)
	sound_sources["tank"]=muzzle
	var sled=tank.find_child("Sled",true,false)
	var rest=sled.position
	var at=5.728
	var wall=Vector3(16.02,2.08,6.74)
	var transit=.302
	wall_strike(wall,at+transit)
	var flash=fire(stage,Vector3.ZERO,1.,27)
	var light=glow(Vector3.ZERO,9.,0.)
	var ball=blob(stage,Vector3.ZERO,Vector3.ONE*.245,"261f1b")
	var steam_cloud=[]
	for j in 17:
		steam_cloud.append(smoke(stage,Vector3.ZERO,1.,true))
	events.append(func(t):
		var age=t-at
		var forward=muzzle.global_transform.basis.z.normalized()
		var base=muzzle.global_position+forward*.13
		var u=clampf(age,0.,.74)
		sled.position=rest-Vector3.BACK*.23*smoothstep(.0,.046,u)*(1.-smoothstep(.049,.39,u))
		tank.rotation.x=-.028*sin(PI*smoothstep(0.,.21,u))
		flash.visible=age>0 and age<.105
		flash.position=base+forward*(.65+3.*u)-Vector3.UP*.43
		flash.scale=Vector3.ONE*maxf(.001,1.42*(1.-smoothstep(.037,.106,u)))
		light.position=base+forward*.93
		light.light_energy=38.*smoothstep(-.012,.013,age)*(1.-smoothstep(.035,.18,u))
		ball.visible=age>0. and age<transit
		# Fire from the muzzle at discharge, independent of subsequent recoil.
		var progress=clampf(age/transit,0.,1.)
		ball.position=Vector3(19.66,2.48,14.22).lerp(wall,progress)+Vector3.UP*.43*progress*(1.-progress)
		for j in steam_cloud.size():
			var puff=steam_cloud[j]
			var s=clampf(age-.003*j,0.,1.4)
			var theta=j*2.39
			puff.visible=age>0. and age<1.46
			var spread=.38+1.86*sqrt(j/16.)
			puff.position=base+forward*(.38+s*(3.+1.7*sin(j)))+Vector3(cos(theta)*spread,sin(theta)*spread+1.2,.26)*sqrt(s)
			puff.scale=Vector3.ONE*(.45+s*3.4)
			puff.material_override.set_shader_parameter("kraft",.73*smoothstep(.0,.06,s)*(1.-smoothstep(.3,1.39,s))))
	# On the left of the reverse view, a burning farm and a broken fence.
	var hut=asset("../assets/models/buildings/hut3.glb",Vector3(30.,0,16.9),1.59,212.)
	burning(hut.position+Vector3(-1.11,2.1,-1.69),1.82)
	burning(Vector3(26.5,0,14.4),.84)
	for i in 9:
		var p=Vector3(25.46+i*.98,0,10.43+.33*i)
		var post=box(stage,p+Vector3.UP*.57,Vector3(.126,1.15,.126),"563522")
		post.rotation.z=.14*sin(i*.88)
		if i<8:
			for h in [.4,.9]:
				segment(stage,p+Vector3.UP*h,p+Vector3(1.,h*(.2 if i==2 else 1.),.33),.047,"805334")
	for j in 13:
		var tree=mesh_at(crowns[j%4],Vector3(25.+j*1.14,0,22.+3.*sin(j*.8)),stage)
		tree.scale=Vector3.ONE*(5.+2.*sin(j*3.4))
	for j in 3:
		var runner=person("brave" if j%2==0 else "krieger",Vector3.ZERO,114)
		events.append(func(t):
			var u=clampf(t-4.1-.27*j,0.,4.7)
			runner.position=Vector3(23.61+2.67*u,0,10.96-.82*j-1.42*u)
			march(runner,1.86*u+.48*j,"walk" if u<4.7 else "stand"))


# A grazing shot tears plaster and lath off the east gable of hut2.
func wall_strike(wall,when):
	var out=Vector3(.9063,0,-.4226)
	var along=Vector3.UP.cross(out)
	var mark=group(stage,wall)
	sound_sources["gable"]=mark
	var rng=RandomNumberGenerator.new()
	rng.seed=515
	# Broken plaster, dark recess, and exposed ends of the wall laths.
	var rim=[]
	for j in 31:
		var theta=TAU*j/31.
		rim.append((along*cos(theta)+Vector3.UP*sin(theta))*rng.randf_range(.48,.84))
	for k in 2:
		var face=SurfaceTool.new()
		face.begin(Mesh.PRIMITIVE_TRIANGLES)
		var d=out*(.034+.015*k)
		for j in rim.size():
			face.add_vertex(d)
			face.add_vertex(d+rim[j]*(1. if k==0 else .81))
			face.add_vertex(d+rim[(j+1)%rim.size()]*(1. if k==0 else .81))
		face.generate_normals()
		var shell=mesh_at(face.commit(),Vector3.ZERO,mark,"653c23" if k==0 else "1a100b")
		shell.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
		shell.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for j in 8:
		var p=rim[j*4]
		var crack=p
		for k in 3:
			var tip=crack+p*rng.randf_range(.09,.36)+along*rng.randf_range(-.12,.12)
			segment(mark,crack+out*.05,tip+out*.05,.024-.006*k,"42291e")
			crack=tip
	for j in 5:
		var p=out*.083+Vector3.UP*(j-2)*.204
		for sign_x in [-1,1]:
			var end=p+along*rng.randf_range(.1,.45)*sign_x
			segment(mark,p+along*.64*sign_x,end,.037,"835432")
	var flash=fire(stage,wall+out*.27,1.,27)
	var light=glow(wall+out*.7,6.,0.)
	events.append(func(t):
		var age=t-when
		mark.visible=age>=0.
		flash.visible=age>=0. and age<.54
		flash.scale=Vector3.ONE*(.01+1.04*(1.-smoothstep(.024,.158,age)))
		light.light_energy=11.*smoothstep(-.012,.01,age)*(1.-smoothstep(.026,.174,age)))
	for j in 31:
		var chip=box(stage,wall,Vector3(.068,rng.randf_range(.09,.42),.074),
			["b99164","755033","50301b","dbc299"][j%4])
		var launch=wall+along*rng.randf_range(-.46,.46)+Vector3.UP*rng.randf_range(-.44,.44)
		var speed=out*rng.randf_range(2.,6.2)+along*rng.randf_range(-6.3,5.8)+Vector3.UP*rng.randf_range(-4.1,7.)
		var settle=(speed.y+sqrt(speed.y*speed.y+19.6*(launch.y-.05)))/9.8
		events.append(func(t):
			var age=clampf((t-when)*1.76,0.,settle)
			chip.visible=t>=when
			chip.position=launch+speed*age+Vector3.DOWN*4.9*age*age
			chip.rotation=Vector3(11.*age,1.9*j+age*7.,13.*age))
	for j in 10:
		var dust=smoke(stage,wall,2.,true)
		var drift=out*rng.randf_range(.6,1.74)+along*rng.randf_range(-1.5,1.2)+Vector3.UP*rng.randf_range(-.8,1.4)
		events.append(func(t):
			var age=maxf(0.,t-when-.011*j)
			dust.visible=age>0. and age<3.1
			dust.position=wall+drift*sqrt(age)+Vector3.UP*age*.59
			dust.scale=Vector3.ONE*(.46+2.6*sqrt(age))
			dust.material_override.set_shader_parameter("kraft",.79*smoothstep(0.,.09,age)*(1.-smoothstep(.25,3.1,age))))

# Play both halves of a blow from the same clock. A short counter lands
# between swings. Only the finishing strike drops the opponent.
func duel(center,angle,finish,kick,variant):
	var pace=.87+.065*(variant%4)
	var axis=Vector3(sin(angle),0,cos(angle))
	var winner=person("krieger",center)
	var defender=person("brave" if variant%3!=1 else "krieger",center)
	sound_sources["fight%d"%variant]=defender
	events.append(func(t):
		var age=t-finish
		var clock=minf(0.,age)*pace
		var circle=Basis(Vector3.UP,.27*sin(clock*2.7))*axis
		var side=Vector3.UP.cross(circle)
		var step_back=.16*minf(1.,-clock)
		var lunge=pow(maxf(0.,cos(clock*TAU)),3.)*(1.-smoothstep(.06,.41,age))
		var counter=pow(maxf(0.,-cos(clock*TAU)),3.)
		var recoil=sin(PI*smoothstep(-.51,-.24,fposmod(clock+.81,1.)-.81))
		var last=age>-.36
		var strike=kick and last
		var range_now=.92+step_back+.09*sin(clock*4.9)
		var recover=smoothstep(.35,1.08,age)
		var sway=side*(.21*sin(clock*4.2))
		var yaw=atan2(circle.x,circle.z)
		var distance=range_now*.5-lunge*(.05 if strike else .18)
		winner.position=center+sway-circle*(distance+.11*recoil+.32*recover)
		winner.rotation.y=yaw+recover*(.54 if variant%2 else -.65)
		var sk=march(winner,.49+clampf(age,-.48,.5) if strike else .41+minf(.58,age*pace),"kick" if strike else "punch")
		turn(sk,"spine",Vector3.RIGHT,.12*lunge-.26*recoil+.13*recover)
		turn(sk,"head",Vector3.UP,.42*recover*sin(2.4*t))
		if not strike:
			reach(sk,"upper_arm.R","forearm.R","hand.R",Vector3(-.084,1.32,.68),Vector3(-.4,-1.,-.1),lunge)
		turn(sk,"forearm.L",Vector3.RIGHT,-.9*recover)
		var guard=march(defender,.91+clock,"punch")
		if counter>0.:
			reach(guard,"upper_arm.R","forearm.R","hand.R",Vector3(-.1,1.34,.66),Vector3(-.4,-1.,-.1),counter)
		knock_down(defender,guard,center+sway+circle*(range_now*.5-.19*counter),circle,age,kick,variant,lunge))

func knock_down(defender,guard,body,circle,age,kick,variant=0,lunge=0.):
	var yaw=atan2(circle.x,circle.z)
	var fall=smoothstep(.014,.54+.055*(variant%3),age)
	var contact=smoothstep(0.,.09,age)*(1.-fall)
	body+=circle*.12*contact
	var away=circle.rotated(Vector3.UP,.22 if variant%2 else -.24)
	var tilt=-1.565*fall
	var collapse=Basis(Vector3.UP,yaw+PI+.23*fall)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,.29*sin(PI*fall))
	defender.basis=collapse
	var hip=body+away*(1.17 if kick else .94)*sin(fall*PI*.5)
	hip.y=.17+.74*cos(fall*PI*.5)+.095*sin(PI*fall)
	defender.position=hip-collapse*Vector3.UP*.91
	turn(guard,"spine",Vector3.RIGHT,-.34*contact-.19*lunge*(1.-fall))
	turn(guard,"head",Vector3.UP,.68*fall+.44*contact)
	for hand in [-1,1]:
		var suffix=".L" if hand>0 else ".R"
		turn(guard,"upper_arm"+suffix,Vector3.BACK,hand*(.84+.26*hand)*fall)
		turn(guard,"forearm"+suffix,Vector3.RIGHT,-.38*contact-.17*fall)
		turn(guard,"thigh"+suffix,Vector3.BACK,hand*.22*fall)
		turn(guard,"thigh"+suffix,Vector3.RIGHT,-.49*sin(PI*fall))
		turn(guard,"shin"+suffix,Vector3.RIGHT,.74*sin(PI*fall))

# The first attacker takes the hammer fist. Pivot toward the second as the
# arm comes down, then drive the hoof through his guard. Both stay down.
func stag_melee():
	var at=Vector3(15.28,0,-37.65)
	var stag=person("hirschkrieger",at)
	var punch=17.68
	var kick=18.52
	var right=1.27
	var left=-1.24
	events.append(func(t):
		var pivot=smoothstep(punch+.16,kick-.16,t)
		var recover=smoothstep(kick+.4,kick+1.15,t)
		stag.rotation.y=lerpf(right,left,pivot)-.86*recover
		var kicking=t>punch+.42
		# Contact in the authored 0.8 s clips is at 0.38 and 0.34 s.
		var phase=clampf((t-kick+.34 if kicking else t-punch+.38)/.8,0.,1.)
		var sk=march(stag,phase,"kick" if kicking else "punch")
		turn(sk,"head",Vector3.UP,-.48*sin(PI*pivot)+.24*recover*sin(3.*t))
		turn(sk,"chest",Vector3.RIGHT,.043*sin(t*4.)))
	for i in 2:
		var yaw=right if i==0 else left
		var direction=Vector3(sin(yaw),0,cos(yaw))
		var hit=punch if i==0 else kick
		var target=at+direction*(1.15 if i==0 else 1.06)
		var foe=person("krieger" if i==0 else "feuerkrieger",target)
		sound_sources["fight9" if i==0 else "fight5"]=foe
		events.append(func(t):
			var age=t-hit
			var approach=clampf(-age-.08,0.,1.24)
			var guard=march(foe,-approach*1.52,"walk")
			var brace=1.-smoothstep(0.,.26,approach)
			var counter=sin(PI*smoothstep(-.63,-.26,age))
			turn(guard,"forearm.L",Vector3.RIGHT,-.83*brace*(1.-smoothstep(0.,.37,age)))
			reach(guard,"upper_arm.R","forearm.R","hand.R",Vector3(-.12,1.44,.78),Vector3(-.4,-1.,-.1),counter)
			knock_down(foe,guard,target+direction*approach*1.73,direction,age,i==1))

# A pair in the side street. Use their actual release pose for the launch
# point, with each cast offset so the arcs can be followed independently.
func fire_pair():
	for i in 2:
		var at=Vector3(9.45+1.48*i,0,-6.28-.37*i)
		var target=Vector3(6.56+2.42*i,0,-3.56-.55*i)
		var direction=(target-at).normalized()
		var yaw=atan2(direction.x,direction.z)
		var caster=person("feuerkrieger",at,rad_to_deg(yaw))
		var flames=[hand_flame(caster,i),hand_flame(caster,i+2.3),hand_flame(caster,i+4.1)]
		var release=7.56+.19*i
		var impact=release+.37-.05*i
		var origin=release_point(caster,at,yaw)
		var chest=target+Vector3.UP*1.23
		var foe=person("krieger",target)
		events.append(func(t):
			var phase=clampf((t-release)/1.50,-.85,.56)
			var sk=march(caster,fposmod(phase,1.),"throw")
			var watch=smoothstep(.22,.55,phase)
			turn(sk,"head",Vector3.UP,.32*watch*sin(3.*t+i))
			turn(sk,"chest",Vector3.RIGHT,.045*watch*sin(4.*t+2.*i))
			light_hands(sk,flames,fposmod(phase,1.),1.-smoothstep(.15,.55,phase))
			var age=t-impact
			var advance=clampf(-age,0.,1.5)
			var guard=march(foe,-advance*1.07,"walk")
			knock_down(foe,guard,target+direction*advance*1.32,direction,age,true))
		projectile(release,impact,origin,chest,.31,.52)
		var flame=fire(stage,chest,.5)
		var light=glow(chest,3.,0.)
		events.append(func(t):
			var age=t-impact
			var pulse=smoothstep(-.025,.06,age)*(1.-smoothstep(.08,.47,age))
			light.light_energy=5.*pulse
			flame.visible=pulse>0.
			flame.scale=Vector3.ONE*maxf(.001,.64*pulse))

func release_point(soldier,at,facing):
	var sk=march(soldier,0.,"throw")
	var palm=(fist(sk,".L")+fist(sk,".R"))*.5
	return at+Basis(Vector3.UP,facing)*(palm+Vector3(0.,.084,.05))

# A second melee at the crossroads and people breaking for the far gate.
func crossroads():
	for i in 4:
		var at=Vector3(-3.2+i*.46,0,.8+i*.96)
		var citizen=person("brave" if i%2==0 else "techniker",at)
		events.append(func(t):
			var u=clampf(t-3.1-i*.52,0.,8.5)
			citizen.position=at+Vector3(-.72*u+.42*sin(u*1.92),0,-10.+2.8*u)
			citizen.rotation.y=atan2(-.72+.81*cos(u*1.92),2.8)
			var sk=march(citizen,1.66*u+i*.16,"walk" if u<8.5 else "stand")
			turn(sk,"spine",Vector3.RIGHT,.24))
	duel(Vector3(9.35,0,-.96),-.27,6.61,false,0)
	duel(Vector3(6.7,0,-1.85),2.85,7.36,true,1)
	duel(Vector3(5.1,0,-11.9),-.95,9.52,false,2)
	duel(Vector3(9.5,0,-15.58),1.18,10.06,true,3)
	duel(Vector3(21.54,0,-27.5),-.37,16.53,false,4)
	stag_melee()
	duel(Vector3(21.6,0,-40.6),1.01,19.41,false,6)
	duel(Vector3(13.45,0,-47.8),-1.78,20.78,false,7)
	duel(Vector3(13.45,0,13.55),-.34,5.63,true,8)
	for i in 2:
		var at=Vector3(25.5+2.3*i,0,-41.-i*1.9)
		var runner=person("brave" if i%2 else "krieger",at)
		events.append(func(t):
			var u=clampf(t-14.4-.31*i,0.,10.4)
			runner.position=at+Vector3(-3.04*u,0,-1.12*sin(u*.55+i)-2.36+.56*i)
			runner.rotation.y=atan2(-3.04,-.616*cos(u*.55+i))
			var sk=march(runner,1.75*u+i*.41,"walk" if u<10.4 else "stand")
			turn(sk,"spine",Vector3.RIGHT,.18))


func catapult(start,impact,origin,at,arc,landing,duration,i):
	var end=at+Vector3.UP*.24
	var path=func(t):
		var u=clampf((t-start)/(impact-start),0.,1.)
		return origin.lerp(end,u)+Vector3.UP*4.*arc*u*(1.-u)
	var stone=blob(stage,origin,Vector3(.66,.59,.63),"3a2920")
	sound_sources["shot_%.2f"%start]=stone
	fire(stone,Vector3.DOWN*.23,.92,12)
	events.append(func(t):
		stone.visible=t>=start and t<impact
		stone.position=path.call(t))
	# Short, dissipating wake along the actual curved trajectory.
	for j in 10:
		var w=(j+1.)/10.
		var puff=smoke(stage,origin,.65)
		events.append(func(t):
			var past=t-.27*w
			puff.visible=past>=start and past<impact
			puff.position=path.call(past)+Vector3.UP*(.1+.45*w)
			puff.scale=Vector3.ONE*(.67+.55*w)
			puff.material_override.set_shader_parameter("kraft",.69*(1.-w*w)))
	# Keep the burst local so it doesn't flash the whole frame.
	var flash=glow(end+Vector3.UP*.55,5.,0.)
	var flame=fire(stage,at,1.,28)
	var mark=blob(stage,at,Vector3(1.95,.075,1.63),"30231e")
	events.append(func(t):
		var age=t-impact
		mark.visible=age>=0.
		flash.light_energy=13.*exp(-maxf(age,0.)*9.) if age>=0. else 0.
		flame.visible=age>=0. and age<1.6
		flame.scale=Vector3.ONE*(1.38-.98*smoothstep(.04,.31,age)-.39*smoothstep(.3,1.6,age)))
	for j in 24:
		var side=Vector3(sin(2.4*j),0,cos(2.4*j))
		var v=side*(2.5+1.6*sin(j*7.1))+Vector3.UP*(3.25+2.63*cos(j*4.8))
		var lump=box(stage,end,Vector3(.11,.16,.12)*(1.+.38*sin(j*5.)),"4a3022")
		shards.append([lump,end,v,impact,1.7])
		if j%3: continue
		var dust=smoke(stage,end,1.5,true)
		events.append(func(t):
			var age=clampf(t-impact,0.,2.3)
			dust.visible=age>0. and age<2.3
			dust.position=end+side*(1.-exp(-4.*age))+Vector3.UP*age*(1.1+.6*sin(3.2*j))
			dust.scale=Vector3.ONE*(.63+1.28*smoothstep(0.,.77,age))
			dust.material_override.set_shader_parameter("kraft",.59*(1.-smoothstep(.13,1.9,age))))
	var away=(landing-at).normalized()
	var foot=at+away*.91
	var actor=person("brave",foot)
	sound_sources["flank%d"%i]=actor
	# Approach from inside the fence, then turn into the roll.
	var approach=away if i==0 else Vector3(-.2,0,.98).normalized()
	var heading=atan2(approach.x,approach.z)
	events.append(func(t):
		var age=t-impact
		if age<0.:
			var run=clampf(age,-1.96,0.)
			actor.position=foot+approach*2.35*run
			actor.rotation=Vector3(0,heading,0)
			var sk=march(actor,1.46*t,"walk" if age>-1.96 else "idle")
			turn(sk,"spine",Vector3.RIGHT,.15)
		else:
			thrown_pose(actor,foot+Vector3.UP*.94,landing,heading,duration,age,1.,i,0.,-.64))



func congregation():
	# Some are already kneeling. The last two bow as the priest raises his arm.
	for i in 6:
		var at=[Vector3(-1.78,0,-18.48),Vector3(-.69,0,-18.2),Vector3(.48,0,-18.2),
			Vector3(1.63,0,-18.57),Vector3(2.44,0,-19.5),Vector3(2.69,0,-20.71)][i]
		var face=Vector3(.34,0,-20.3)-at
		var convert=asset(WORK+"trailer/modelle/brave_kneel.glb",at,1.,rad_to_deg(atan2(face.x,face.z)))
		var anim=convert.find_children("*","AnimationPlayer",true,false)[0]
		var sk=convert.find_children("*","Skeleton3D",true,false)[0]
		var clip=["knien_a","knien_c","knien_b"][i%3]
		var begin=[9.4,9.78,10.15,10.87,11.13,11.26][i]
		events.append(func(t):
			sk.reset_bone_poses()
			anim.play(clip)
			anim.seek(clampf((t-begin)*(4.7 if i>=3 else 2.4),0.,anim.current_animation_length-.001),true)
			anim.pause()
			var recoil=smoothstep(11.73,11.97,t)*(1.-smoothstep(12.05,12.65,t))
			turn(sk,"spine",Vector3.RIGHT,.064*sin(7.*t+i)-.41*recoil)
			turn(sk,"head",Vector3.RIGHT,-.21+.11*sin(t*4.+i)+.29*recoil))


func person(kind,at,yaw=0):
	var p = asset(WORK+("trailer/modelle/priest_sermon" if kind=="priest" else "nah/"+kind)+".glb",at,1.,yaw)
	temp_people.append(p)
	return p

func projectile(start,finish,a,b,r,arc):
	var body = blob(stage,a,Vector3.ONE*r,"ff7124")
	sound_sources["shot_%.2f"%start]=body
	body.material_override = hot
	var trail = fire(stage,a,r*.9,12)
	events.append(func(t):
		var u = clampf((t-start)/(finish-start),0.,1.)
		body.visible = t>=start and t<=finish
		trail.visible = body.visible
		body.position = a.lerp(b,u)+Vector3.UP*4.*arc*u*(1.-u)
		trail.position = body.position-Vector3.UP*r*.4)

# Operators stay beside the running gear and follow the handles through the turn.
func crew_cart(cart, crossbow):
	for side in [-1,1]:
		var actor=person("brave" if side<0 else "techniker",Vector3.ZERO)
		var offset=Vector3(side*(1.97 if crossbow else 1.34),0,-.66 if crossbow else -.77)
		if crossbow and side<0: offset=Vector3(-2.39,0,.01)
		var grip=Vector3(offset.x-.39*side,1.08,offset.z+.54)
		var bar=box(cart,grip/cart.scale.x,Vector3(.34,.048,.045),"92552b")
		segment(cart,Vector3(.41*side,.44,-.45),bar.position,.04,"51301e")
		events.append(func(t):
			var age=maxf(0.,t-8.8) if crossbow else 0.
			var rot=Basis(Vector3.UP,cart.rotation.y)
			var shove=smoothstep(0.,.66,age)
			var swept=rot*Vector3(1.13*side,0,-1.42)
			var brace=1.-shove
			actor.position=cart.position+rot*offset+swept*shove+Vector3.UP*(.24*shove+.78*sin(PI*shove))
			actor.rotation=Vector3(-1.51*shove,cart.rotation.y-side*.38,side*.26*shove)
			var moving=not crossbow and t>10.02 and t<12.35
			var phase=(cart.position.x+7.)/1.44+side*.24
			var sk=march(actor,phase if moving else t*2.+side*.24,"walk" if moving else "stand")
			turn(sk,"spine",Vector3.RIGHT,(.29+.045*sin(t*4.)+(.16 if moving else 0.))*brace)
			turn(sk,"head",Vector3.UP,(side*.37+.35*sin(t*3.1))*brace)
			for hand in [-1,1]:
				var suffix=".L" if hand==1 else ".R"
				var to=actor.basis.inverse()*(rot*(grip+Vector3(.16*hand,0,0)-offset))
				reach(sk,"upper_arm"+suffix,"forearm"+suffix,"hand"+suffix,to,Vector3(hand*.43,-1,-.4),brace))

# Angles from c_roll in einheiten/bewegung.py. Apply the limb bends before
# pitching the torso, so the arms stay wrapped around the shins throughout.
func roll_pose(sk,tuck,rest):
	for sign_x in [-1,1]:
		var suffix=".L" if sign_x==1 else ".R"
		turn(sk,"forearm"+suffix,Vector3.RIGHT,-deg_to_rad(74.)*tuck-.14*rest)
		turn(sk,"upper_arm"+suffix,Vector3.RIGHT,-deg_to_rad(70.)*tuck+.16*rest)
		turn(sk,"upper_arm"+suffix,Vector3.BACK,sign_x*(.11*tuck+(.87+.22*sign_x)*rest))
		turn(sk,"shin"+suffix,Vector3.RIGHT,deg_to_rad(121.+3.*sign_x)*tuck)
		turn(sk,"thigh"+suffix,Vector3.RIGHT,-deg_to_rad(108.+4.*sign_x)*tuck+.084*rest)
		turn(sk,"thigh"+suffix,Vector3.BACK,sign_x*(.102*tuck+.2*rest))
	turn(sk,"flap_front",Vector3.RIGHT,-deg_to_rad(60.)*tuck)
	turn(sk,"head",Vector3.RIGHT,deg_to_rad(24.)*tuck)
	turn(sk,"head",Vector3.UP,.76*rest)
	turn(sk,"chest",Vector3.RIGHT,deg_to_rad(28.)*tuck)
	turn(sk,"spine",Vector3.RIGHT,deg_to_rad(28.)*tuck)

# Face the direction of travel and turn heels over head about local X.
const SUPPORT = {"hips":.146,"spine":.123,"chest":.146,"jaw":.155,
	"upper_arm.L":.074,"upper_arm.R":.074,"forearm.L":.064,"forearm.R":.064,
	"hand.L":.062,"hand.R":.062,"shin.L":.077,"shin.R":.077,
	"foot.L":.068,"foot.R":.068,"toe.L":.026,"toe.R":.026}

func tumble_angle(progress,rest):
	# Heels come forward over the crown. The last two frames of the game
	# roll lead into a seated curl before the back drops to the ground.
	return PI*(1.5*progress+.37*smoothstep(.32,.84,progress)*(1.-rest))

func place_rolling(actor,sk,center,yaw,pitch,tuck,size,contact):
	var spin=(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)).scaled(Vector3.ONE*size)
	actor.basis=spin
	# Rotate around the folded body's centre of mass, then put the lowest
	# support (feet, shoulders, back or hips) on the ground.
	var pivot=pos(sk,"hips")+Vector3(0.,.062,.224)*tuck
	var base=center-spin*pivot
	var floor_y=0.
	for joint in SUPPORT:
		floor_y=maxf(floor_y,SUPPORT[joint]*size-(spin*pos(sk,joint)).y)
	base.y=lerpf(base.y,floor_y,contact)
	actor.position=base


func thrown_pose(actor,start,landing,heading,duration,age,size,i,spins,swing):
	# Same horizontal momentum and friction as Unit._land_from_throw / _tick_roll.
	var momentum=(landing-start).slide(Vector3.UP)/duration
	var speed=momentum.length()
	var direction=momentum.normalized()
	var flat_heading=atan2(direction.x,direction.z)
	var friction=6.
	var stop_time=speed/friction
	var distance=speed*stop_time*.5
	var sk=march(actor,.16*i,"stand")
	var u=clampf(age/duration,0.,1.)
	var ground=clampf(age-duration,0.,stop_time)
	var travel=ground*(speed-.5*friction*ground)
	var fraction=travel/distance
	var rest=smoothstep(.76,.99,fraction)
	var brace=smoothstep(.74,.986,u)
	var tuck=brace*(1.-rest)
	var curl=sin(PI*u)*(1.-brace)
	for side in [-1,1]:
		var suffix=".L" if side==1 else ".R"
		var spread=smoothstep(0.,.17,u)*(1.-brace)
		turn(sk,"upper_arm"+suffix,Vector3.BACK,side*spread*(1.09+.26*side+.74*curl))
		turn(sk,"forearm"+suffix,Vector3.RIGHT,-.55*curl)
		turn(sk,"thigh"+suffix,Vector3.BACK,side*(.29*spread+.38*curl))
		turn(sk,"thigh"+suffix,Vector3.RIGHT,-(.51+.32*side)*curl)
		turn(sk,"shin"+suffix,Vector3.RIGHT,(.9-.48*side)*curl)
	roll_pose(sk,tuck,rest)
	var yaw=lerp_angle(heading,flat_heading,smoothstep(.04,.91,u))
	var airborne=TAU*u*spins+swing*sin(PI*u)
	var pitch=airborne+tumble_angle(fraction,rest)
	var center=start.lerp(landing+Vector3.UP*.48,u)+direction*travel
	center.y+=4.9*duration*duration*u*(1.-u)
	place_rolling(actor,sk,center,yaw,pitch,tuck,size,smoothstep(.985,1.,u))

# The two hand sprites live on the fists. A third flame charges in the
# gap between them, following the nine throw frames of bewegung.c_throw.
func hand_flame(parent,phase):
	var node=mesh_at(QuadMesh.new(),Vector3.ZERO,parent)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin=.65
	var mat=ShaderMaterial.new()
	mat.shader=preload("schlacht_handfeuer.gdshader")
	mat.set_shader_parameter("phase",phase)
	node.material_override=mat
	return node

func fist(sk,suffix):
	return sk.get_bone_global_pose(sk.find_bone("hand"+suffix))*Vector3(0,.056,0)

func light_hands(sk,flames,phase,casting):
	var left=fist(sk,".L")
	var right=fist(sk,".R")
	var step=phase*9.
	var scale_curve=[1.20,.55,.70,.85,.90,.95,1.,1.,1.05,1.20]
	var radius_curve=[.140,0.,0.,.035,.060,.085,.105,.125,.145,.140]
	var k=mini(8,floori(step))
	var gain=lerpf(1.,lerpf(scale_curve[k],scale_curve[k+1],step-k),casting)
	var charge=lerpf(radius_curve[k],radius_curve[k+1],step-k)*casting
	for j in 3:
		var radius=charge if j==2 else .105*gain
		var flame=flames[j]
		flame.visible=radius>.004
		flame.position=[left,right,(left+right)*.5+Vector3(0.,charge*.60,.05)][j]
		flame.scale=Vector3(3.55,4.4,1.)*maxf(radius,.001)
		flame.material_override.set_shader_parameter("charge",charge/.14)

func battle():
	var gun=asset(WORK+"trailer/modelle/bolt_thrower_near.glb",Vector3(12.23,0,-9.5),1.64,20)
	sound_sources["flak"]=gun
	var rig=Rig.new()
	rig.setup(gun)
	crew_cart(gun,true)
	chimney(gun)
	var pivot=gun.transform*rig.turret.position+Vector3.UP*.37*gun.scale.y
	var targets=[Vector3(13.95,0,-1.62),Vector3(13.3,0,-4.22)]
	var hits=[7.06,7.56]
	var bearings=[]
	var flight_times=[.089,.061]
	for at in targets:
		bearings.append(atan2(at.x-pivot.x,at.z-pivot.z))
	events.append(func(t):
		gun.visible=t<8.87
		var shot=hits[1]-flight_times[1] if t>=hits[1]-flight_times[1] else hits[0]-flight_times[0]
		var since=t-shot if t>=shot else 1.
		rig.pose_engine(t*8)
		rig.pose_cycle(clampf(since/.45,0.,1.),since,true)
		var bearing=lerpf(bearings[0],bearings[1],smoothstep(7.05,7.34,t))
		var tracked=clampf(t,7.97,8.78)
		var aim=atan2(keyframe(tracked,1)-pivot.x,keyframe(tracked,3)-pivot.z)
		rig.pose_turret(lerpf(bearing,aim,smoothstep(7.97,8.54,t))-gun.rotation.y)
		vapor(t))
	for i in 2:
		var at=targets[i]
		var brave=person("brave",at,-109)
		sound_sources["brave%d"%i]=brave
		var hit=hits[i]
		var air_time=flight_times[i]
		var bolt=segment(stage,Vector3.ZERO,Vector3.UP,.049,"301c11")
		var point=blob(stage,Vector3.ZERO,Vector3(.109,.109,.109),"beb8a2")
		var aim_at=at+Vector3.UP*1.22
		var dir=(aim_at-pivot).normalized()
		var src=pivot+dir*.85
		events.append(func(t):
			var age=maxf(0.,t-hit)
			var fall=smoothstep(0.,.56 if i==0 else .44,age)
			var route=[
				[3.6,23.5,17.],[4.96,22.63,7.4],[5.38,21.62,3.21],[5.87,19.52,1.85],
				[6.32,17.35,.67],[7.06,at.x,at.z]] if i==0 else [
				[3.6,24.,18.],[4.96,23.68,8.71],[5.38,22.44,4.89],[5.87,20.36,2.17],
				[6.32,19.08,-.43],[7.56,at.x,at.z]]
			var before=minf(t,hit)
			var run_dir=Vector3(keyframe(before-.04,1,route)-keyframe(before,1,route),0,keyframe(before-.04,2,route)-keyframe(before,2,route))
			var push_dir=Vector3(dir.x,0,dir.z).normalized()
			var heading=atan2(-run_dir.x,-run_dir.z)
			var forward=Vector3(sin(heading),0,cos(heading))
			var runner=Vector3(keyframe(before,1,route),0,keyframe(before,2,route))
			var phase=before*2.6+.31*i
			var sk=march(brave,phase,"walk")
			var stride=sin(phase*TAU)*(1.-fall)
			for side in [-1,1]:
				var suffix=".L" if side==1 else ".R"
				turn(sk,"upper_arm"+suffix,Vector3.RIGHT,side*.56*stride)
				turn(sk,"forearm"+suffix,Vector3.RIGHT,-.94*(1.-fall))
				turn(sk,"shin"+suffix,Vector3.RIGHT,.63*maxf(0.,side*stride))
			turn(sk,"head",Vector3.UP,-.79*(1.-smoothstep(5.43,6.14,t)))
			turn(sk,"spine",Vector3.RIGHT,.29*(1.-fall))
			var relax=smoothstep(.0,.132 if i==0 else .34,age)
			if relax>0.:
				var previous=[]
				for j in sk.get_bone_count(): previous.append(sk.get_bone_pose(j))
				sk=march(brave,.1,"stand")
				for j in sk.get_bone_count():
					sk.set_bone_pose(j,previous[j].interpolate_with(sk.get_bone_pose(j),relax))
			if i==0 and age>0.:
				# Fold out of the run and turn heels over head, then open on the back.
				var direction=(forward+1.075*push_dir).normalized()
				var ground=clampf((age-.119)/.66,0.,1.)
				var rotation=ground*(1.46-.46*ground)
				var rest=smoothstep(.76,.985,rotation)
				var tuck=relax*(1.-rest)
				roll_pose(sk,tuck,rest)
				var travel=.28*clampf(age/.119,0.,1.)+1.88*rotation
				runner+=direction*travel
				var yaw=lerp_angle(heading,atan2(direction.x,direction.z),relax)
				place_rolling(brave,sk,runner+Vector3.UP*.93,yaw,tumble_angle(rotation,rest),tuck,1.,smoothstep(.0,.085,age))
			else:
				# The other runner takes a short recoil and stays down.
				var recoil=clampf(age/.49,0.,1.)
				heading=lerp_angle(heading,bearings[i]-PI+.25,fall)
				var pitch=-1.56*fall
				runner+=push_dir*.73*(1.-pow(1.-recoil,2.))
				var lift=lerpf(.91,.18,fall*fall)+.14*sin(PI*fall)
				var spin=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,pitch)
				brave.basis=spin
				brave.position=runner+Vector3.UP*lift-spin*Vector3.UP*.91
				turn(sk,"spine",Vector3.RIGHT,-.16*sin(fall*PI))
				turn(sk,"head",Vector3.UP,.56*fall)
				for hand in [-1,1]:
					var side=".L" if hand>0 else ".R"
					turn(sk,"upper_arm"+side,Vector3.BACK,hand*fall*(.87+.28*hand))
					turn(sk,"forearm"+side,Vector3.RIGHT,-.31*fall)
					turn(sk,"thigh"+side,Vector3.BACK,.24*hand*fall)
			# Pass straight through, lose speed, then bury the head in the dirt.
			var velocity=dir*(src.distance_to(aim_at)/air_time)*.79
			var impact=(velocity.y+sqrt(velocity.y*velocity.y+19.6*aim_at.y))/9.8
			var flight=minf(impact,age)
			var loc=src.lerp(aim_at,clampf(1.+(t-hit)/air_time,0.,1.))+velocity*flight+Vector3.DOWN*4.9*flight*flight
			var tail=loc-(velocity+Vector3.DOWN*9.8*flight).normalized()*1.23
			bolt.visible=t>hit-air_time
			point.visible=bolt.visible
			point.position=loc
			line(bolt,tail,loc))


	projectile(8.13,8.8,Vector3(7.,6.7,-14.),gun.position+Vector3.UP*1.4,.91,1.)
	burst(gun.position+Vector3.UP*1.3,8.8,2.38)
	var preacher = person("priest",Vector3(.34,0,-20.3),36)
	sound_sources["priest"]=preacher
	events.append(func(t):
		var player=preacher.find_children("*","AnimationPlayer",true,false)[0]
		player.play("predigt")
		player.seek(clampf(5.58+(minf(t,11.74)-11.28)*2.,0.,player.current_animation_length-.01),true)
		player.pause()
		var hit = smoothstep(11.71,12.19,t)
		preacher.rotation.x = -1.55*hit
		preacher.position.y = .14*hit)
	# The crew pushes in from the side alley while the attackers converge.
	var stop=Vector3(-1.25,0,-24.65)
	var ram=asset("../assets/models/units/fire_ram.glb",stop,1.4,90)
	var nozzle=stop+Vector3(1.15,.42,0)*ram.scale.x
	sound_sources["ram"]=group(ram,Vector3(0,.42,1.15))
	var ignite=12.38
	var speed=15.4
	var wheels=ram.find_children("Wheel_*","Node3D",true,false)
	events.append(func(t):
		var travel=5.75*smoothstep(10.02,12.35,t)
		ram.position=stop-Vector3.RIGHT*(5.75-travel)
		for wheel in wheels: wheel.rotation.x=travel/.32)
	crew_cart(ram,false)
	for i in 3:
		var at=Vector3(4.12+i*1.06,0,nozzle.z+[.12,-.38,.26][i])
		var start=Vector3(8.1+1.29*i,0,-28.5+i*1.12)
		var soldier=person("feuerkrieger",start)
		sound_sources["soldier%d"%i]=soldier
		var facing=atan2(.34-at.x,-20.3-at.z)
		var escape=[Vector3(-.84,0,.54),Vector3(-.24,0,.97),Vector3(.97,0,-.24)][i]
		var hit=ignite+(at.x-nozzle.x)/speed
		var release=11.39+.06*i
		var ready=release-.108
		var flames=[hand_flame(soldier,i*4.3),hand_flame(soldier,i*4.3+2.3),hand_flame(soldier,i*4.3+1.)]
		# Sample the release once so random-access renders launch from the same
		# point between the hands even when the shooter has already fled.
		var origin=release_point(soldier,at,facing)
		var burn=fire(soldier,Vector3(0,.64,-.15),.53,16)
		var flare=fire(soldier,Vector3(.15,1.14,-.24),.32,12)
		events.append(func(t):
			var age=maxf(0.,t-hit)
			var u=smoothstep(.04,.31,age)
			var run=minf(2.85 if i==2 else 1.65,age)
			var dist=3.75*run*smoothstep(0.,.29,run)
			var corner=smoothstep(.72,1.35,run) if i==2 else 0.
			var turn_dist=maxf(0.,dist-3.5)*corner
			var heading=escape.lerp(Vector3(0,0,-1),corner)
			var approach=clampf(1.+(t-ready)/1.32,0.,1.)
			var arrival=1.-pow(1.-approach,1.08)
			var aim=lerp_angle(atan2(at.x-start.x,at.z-start.z),facing,smoothstep(.73,1.,approach))
			soldier.position=start.lerp(at,arrival)+escape*(dist-turn_dist)+Vector3.FORWARD*turn_dist
			soldier.rotation.y=lerp_angle(aim,atan2(heading.x,heading.z),u)
			var sk
			var phase=fposmod((t-release)/1.50,1.)
			var casting=smoothstep(ready-.14,ready+.058,t)*(1.-smoothstep(hit,hit+.14,t))
			if casting<1.:
				var gait=arrival*at.distance_to(start)/1.57+i*.31 if t<hit else age*2.38+i*.26
				sk=march(soldier,gait,"walk")
			if casting>0.:
				var walk=[]
				if casting<1.:
					for j in sk.get_bone_count(): walk.append(sk.get_bone_pose(j))
				sk=march(soldier,phase,"throw")
				for j in walk.size():
					sk.set_bone_pose(j,walk[j].interpolate_with(sk.get_bone_pose(j),casting))
			turn(sk,"spine",Vector3.RIGHT,u*(.35+.07*sin(age*14.)))
			for hand in [-1,1]:
				var side=".L" if hand>0 else ".R"
				turn(sk,"upper_arm"+side,Vector3.BACK,hand*u*(1.56+.62*sin(age*16.+i+hand)))
				turn(sk,"forearm"+side,Vector3.RIGHT,-.83*u)
			light_hands(sk,flames,phase,casting)
			var strength=smoothstep(0.,.13,age)*(1.-smoothstep(1.45,2.4,age))
			burn.visible=strength>0.
			flare.visible=burn.visible
			burn.scale=Vector3.ONE*maxf(.001,strength*.53)
			flare.scale=Vector3.ONE*maxf(.001,strength*.32))
		projectile(release,11.66+.07*i,origin,Vector3(.34,1.21,-20.3),.4,.38)
	burst(Vector3(.34,.66,-20.3),11.72,.72,true)
	for i in 34:
		var distance=i*.34
		var flame=fire(stage,nozzle+Vector3.RIGHT*distance,.36,9)
		# Stretch tongues along the nozzle axis, away from the hull.
		blaze.back().append(true)
		var arrival=ignite+distance/speed
		events.append(func(t):
			var age=t-arrival
			var strength=smoothstep(-.023,.054,age)*(1.-smoothstep(.72,.93,age))
			flame.visible=strength>0.
			flame.scale=Vector3.ONE*maxf(.001,strength*(.33+.071*distance))
			flame.position.y=nozzle.y+.071*sin(t*16.-i)+.025*distance)
	var beam=glow(nozzle,6.,0.)
	events.append(func(t):
		beam.position.x=nozzle.x+clampf((t-ignite)*speed,0.,7.)
		beam.light_energy=8.*smoothstep(ignite,12.58,t)*(1.-smoothstep(13.45,14.4,t)))

	var doe=model(WORK+"trailer/modelle/reh_flucht.glb")
	sound_sources["deer"]=doe
	doe.scale=Vector3.ONE*1.07
	for m in doe.find_children("*","MeshInstance3D",true,false):
		m.extra_cull_margin=1.5
		for surface in m.mesh.get_surface_count():
			var coat=m.mesh.surface_get_material(surface)
			if coat.resource_name=="rh_auge":
				coat.roughness=.21
			else:
				coat.albedo_color=Color.WHITE
				coat.vertex_color_use_as_albedo=true
	var crossing=13.29+(nozzle.z+23.06)/5.3
	assert(ignite+(6.6+(crossing-13.29)*6.6-nozzle.x)/speed < crossing)
	# Keep the emitters upright in world space even as the deer rolls onto its side.
	var fur=fire(stage,Vector3.ZERO,.54)
	var flank=fire(stage,Vector3.ZERO,.29,11)
	events.append(func(t):
		var dt=clampf(t-13.29,-2.14,.59)
		var fall=smoothstep(.13,.56,dt)
		var travel=dt-1.11*pow(maxf(0.,dt-.14),2.)
		var center=Vector3(6.6+6.6*maxf(-.42,travel)+minf(0.,travel+.42)*.21,0.,-23.06+5.3*minf(0.,dt)-3.96*maxf(0.,travel))
		var yaw=lerpf(.061,.9,smoothstep(12.68,13.,t))+1.21*smoothstep(13.16,13.4,t)
		var sk=march(doe,minf(dt,.24)*3.65+.42,"Flucht")
		turn(sk,"neck",Vector3.RIGHT,.74*fall)
		for side in [".L",".R"]:
			turn(sk,"f_low"+side,Vector3.RIGHT,.72*fall)
			turn(sk,"h_low"+side,Vector3.RIGHT,-.49*fall)
		var hip=pos(sk,"hips")
		doe.basis=(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,1.57*fall)*Basis(Vector3.RIGHT,.08*fall)).scaled(Vector3.ONE*1.07)
		doe.position=center+Vector3.DOWN*((doe.basis*hip).y-.205)*fall
		fur.position=doe.transform*(hip+Vector3(0,.057,.14))
		flank.position=doe.transform*(hip+Vector3(0,-.043,.51))
		var strength=smoothstep(crossing,crossing+.085,t)
		fur.visible=strength>0.
		fur.scale=Vector3.ONE*maxf(.001,(.48-.12*fall)*strength)
		flank.visible=fur.visible
		flank.scale=Vector3.ONE*maxf(.001,.27*strength))


	# Paths stay in the alleys, clear of the runner and the walls. The entire
	# crowd is present continuously, including before the camera turns.
	var paths=[
		[2.2,6.,2.8,0],[20.6,-7.2,1.3,1.6],[5.3,-4.8,0,3.4],
		[2.7,-1.,3.2,0],[9.1,-12.5,0,1.4],[2.5,-13.,1.2,1.25],
		[-3.4,-16.,0,2.4],[17.6,-21.,2.8,0],[20.4,-26.,1.5,2.8],
		[6.1,-32.,0,4.7],[10.,-38.,2.6,0],[12.,-45.,0,2.8],
		[13.6,-40.,1.95,0],[8.,-56.2,2.4,0],[20.4,-50.,0,3.8],
		[21.75,-34.,1.4,0],[5.5,-45.,1.4,1.7],[26.,-31.,1.6,2.7],
		[-5.,-36.,0,4.7],[5.,-58.,3.7,0],[-8.,-11.,0,3.3],[27.,-18.,2.4,0]]
	for i in [0,1,6,7,9,10,14,16,17,18,20,21]:
		var path=paths[i]
		var start=Vector3(path[0],0,path[1])
		var across=Vector3(path[2],0,path[3])
		var bend=Vector3.UP.cross(across.normalized())*.61
		var actor=person("brave" if i%2 else "krieger",start)
		var pace=2.27/across.length()
		events.append(func(t):
			var u=t*pace+i*2.7
			actor.position=start+across*sin(u)+bend*cos(u)
			var direction=across*cos(u)-bend*sin(u)
			actor.rotation.y=atan2(direction.x,direction.z)
			march(actor,t*1.35+i*.41,"walk"))

# Farmsteads in two bands. The vortex shears through the rear row before
# the rising crater heaves the nearer farm buildings and trees outwards.
func pasture():
	seed(7129)
	for spec in [
		["watchtower",3,-78,2.1,20],["hut3",12,-76,1.81,-21],
		["hut2",23,-76,1.67,-37],["hut1",32,-80,1.63,26],
		["hut2",3,-68,1.41,26],["hut1",15,-67,1.38,-17],
		["hut4",24,-65,1.54,-39],["hut2",9,-88,1.83,-20],
		["hut3",18,-92,1.65,60],["hut1",-5,-72,1.7,30]]:
		var at = Vector3(spec[1],0,spec[2])
		var house = asset("../assets/models/buildings/"+spec[0]+".glb",at,spec[3],spec[4])
		var swept = spec[2]<=-76 and spec[2]>=-80
		var onset = 18.56+(at.x-3.)/10.8 if swept else 26.28+at.distance_to(Vector3(12,0,-83))*.032
		for part in Ruins.sections(house,stage):
			events.append(Ruins.tumble(part,onset,swept,at))
		dust_cloud(at,onset-.28,5.5)
	# Outlying farms and hedges frame the surviving edges of the valley.
	for h in [[-15,-69],[-22,-86],[-13,-58],[38,-62],[45,-70],[31,-45]]:
		asset("../assets/models/buildings/hut1.glb",Vector3(h[0],0,h[1]),1.62,randf_range(-74.,74.))
	for i in 57:
		var s = -1 if i%2 else 1
		var tree = mesh_at(crowns.pick_random(),Vector3(14+s*randf_range(23.,39.),0,randf_range(-76.,-45.)),stage)
		tree.scale=Vector3.ONE*randf_range(4.,11.)
		tree.rotation.y=randf()*TAU
	for p in [[-6,-80],[0,-78],[7,-76],[17,-74],[19,-77],[28,-79],[34,-78],
			[-3,-65],[8,-70],[12,-69],[20,-66],[27,-70],[2,-73],[18,-72],[11,-84],[24,-84]]:
		var pos2 = Vector3(p[0],0,p[1])
		var tree = mesh_at(crowns.pick_random(),pos2,stage)
		tree.scale=Vector3.ONE*randf_range(4.4,8.2)
		if p[1]<=-74 and p[1]>=-80:
			var start=18.4+(p[0]-3.)/10.8
			events.append(Ruins.tumble(tree,start,true,pos2-Vector3.RIGHT))
			dust_cloud(pos2,start,3.)
		else:
			var start=randf_range(26.36,27.05)
			var dir=Vector3(19.*signf(p[0]-14.),0,p[1]+83).normalized()
			var axis=Vector3.UP.cross(dir)
			events.append(func(t):
				var u=smoothstep(start,start+1.4,t)
				tree.quaternion=Quaternion(axis,1.63*u)
				tree.position=pos2+dir*2.7*u+Vector3.UP*1.6*sin(u*PI))
			dust_cloud(pos2,start+.21,2.4)
	for row in [[-3,-60,8],[21,-60,9],[4,-72,8],[19,-71,9]]:
		var base=Vector3(row[0],0,row[1])
		for i in row[2]:
			var p=base+Vector3(i*1.21,0,.2*sin(i))
			var post=box(stage,p+Vector3.UP*.58,Vector3(.14,1.16,.14),"54361d")
			var rail=box(stage,p+Vector3(.59,.83,0),Vector3(1.24,.13,.09),"855737")
			rail.rotation.y=-.14*cos(i)
			if row[1]<-65:
				for part in [post,rail]: events.append(Ruins.tumble(part,27.+i*.07,false,base))

func dust_cloud(at,onset,size):
	for j in 6:
		var offset=Vector3(randf_range(-2.,2.),.25,randf_range(-2.,2.))
		var puff=smoke(stage,at,size,true)
		var start=onset+.09*j
		events.append(func(t):
			var u=clampf((t-start)/2.4,0.,1.)
			puff.visible=u>0. and u<1.
			puff.position=at+offset*(1.+u)+Vector3(1.,3.,1.)*u
			puff.scale=Vector3.ONE*size*(.32+u*1.34)
			puff.material_override.set_shader_parameter("kraft",.69*sin(PI*sqrt(u))))

func wind():
	for i in 32:
		var puff=smoke(stage,Vector3.ZERO,3.8,true)
		var a=i*TAU/32.
		events.append(func(t):
			var d=a-4.1*t
			puff.position=Ruins.path(t)+Vector3(cos(d)*4.8,1.+sin(d*3.+a),sin(d)*4.8)
			puff.material_override.set_shader_parameter("kraft",.46*(1.-smoothstep(24.,26.,t))))
	for i in 65:
		var r=randf_range(3.,7.6)
		var phase=randf_range(0.,TAU)
		var splinter=box(stage,Vector3.ZERO,Vector3(.1,randf_range(.27,1.45),.09),"422c1f")
		events.append(func(t):
			var a=phase-3.8*t
			var y=fposmod(i*2.71+t*7.,26.)
			splinter.position=Ruins.path(t)+Vector3(cos(a)*r-.14*y,y,sin(a)*r)
			splinter.rotation=Vector3(a*2.,a*.81,a*1.3)
			splinter.scale=Vector3.ONE*maxf(.001,smoothstep(0.,1.,y)*(1.-smoothstep(21.,26.,y))*(1.-smoothstep(24.,26.,t))))


func verges():
	# Approach to the landing, a woodpile and staggered tree lines.
	for pos2 in [Vector3(10,0,-47),Vector3(6,0,-54),Vector3(23,0,-48),
			Vector3(25,0,-45),Vector3(23,0,-56),Vector3(7,0,-38)]:
		var tree=mesh_at(crowns.pick_random(),pos2,stage)
		tree.scale=Vector3.ONE*randf_range(4.2,6.1)
		tree.rotation.y=randf_range(0.,TAU)
	for side in [-1,1]:
		var edge=Vector3(16+side*5.5,0,-49.)
		for i in 5:
			var p=edge+Vector3(-.14*i,0,-i)
			box(stage,p+Vector3.UP*.48,Vector3(.13,.96,.13),"654128")
			if i==4: continue
			for h in [.38,.74]:
				segment(stage,p+Vector3.UP*h,p+Vector3(-.14,h,-1.),.058,"966032")
	for i in 6:
		var p = Vector3(10.3+i%3*.33,.17+.29*floor(i/3.),-44)
		segment(stage,p,p+Vector3(-.32,0,-1.96),.159,"764522")

func distant_world():
	# Keep every transparent layer on the far side of the storm, including
	# the atmosphere and the cloud decks of the neighbouring world.
	var far_sky=SubViewport.new()
	far_sky.size=Vector2i(288,288)
	far_sky.own_world_3d=true
	far_sky.transparent_bg=true
	far_sky.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.add_child(far_sky)
	var lens=Camera3D.new()
	far_sky.add_child(lens)
	lens.fov=16.
	lens.far=640.
	lens.environment=Environment.new()
	lens.environment.background_mode=Environment.BG_COLOR
	lens.environment.background_color=Color.BLACK
	sky.set_shader_parameter("perlgrund",far_sky.get_texture())
	sky.set_shader_parameter("half_span",tan(deg_to_rad(lens.fov*.5)))
	var disc=preload("grosse_welt.gd").new()
	far_sky.add_child(disc)
	disc.bauen("perlgrund",WORK+"trailer/karten",Vector3(-.84,.39,-.12).normalized(),false)
	disc.position=Vector3(-137.,139.,-272.)
	disc.rotation=Vector3(.89,0.,-.23)
	disc.scale=Vector3.ONE*(5.36*.90)
	for layer in disc.find_children("*","MeshInstance3D",true,false):
		var material=layer.material_override
		if material.shader.resource_path.ends_with("welt_wolken.gdshader"):
			material.set_shader_parameter("ton",Color("96afce"))
	events.append(func(t):
		var ray=disc.position-cam.position
		var forward=ray.normalized()
		lens.transform=Transform3D(Basis.looking_at(forward),cam.position)
		sky.set_shader_parameter("disc_dir",forward)
		sky.set_shader_parameter("disc_distance",ray.length())
		disc.drehen(.7+t*.003,t))

func disaster():
	distant_world()
	var bolt = SurfaceTool.new()
	bolt.begin(Mesh.PRIMITIVE_TRIANGLES)
	strike(bolt,Vector3.ZERO,24.,.094,0.,true)
	var mesh = mesh_at(bolt.commit(),Vector3(13,4.76,-29.4),stage)
	mesh.rotation.x=PI
	mesh.material_override = hot.duplicate()
	mesh.material_override.emission=Color(7.,10.,15.)
	mesh.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	events.append(func(t): mesh.visible=t>14.86 and t<15.23)
	burst(Vector3(13,3.8,-31),15.04,3.5)

	for i in 104:
		var y = i*.35
		var puff = smoke(stage,Vector3.ZERO,3.2+.34*y)
		puff.material_override.set_shader_parameter("kraft",.88)
		funnel.append([puff,y,i*2.39])
	var blimp = asset(WORK+"trailer/modelle/airship_near.glb",Vector3(15,4,-56),1.38,70)
	sound_sources["ship"]=blimp
	var rescue = person("brave",Vector3.ZERO)
	rescue.reparent(blimp,false)
	rescue.position = Vector3(-.47,.60,.87)
	rescue.rotation.y = -1.2
	rescue.scale = Vector3.ONE*.79
	var passengers=[rescue]
	for i in 3:
		var sailor=person("brave" if i==0 else "techniker",Vector3.ZERO)
		sailor.reparent(blimp,false)
		sailor.position=Vector3([.41,-.39,.38][i],.60,[.88,-.65,-.84][i])
		sailor.scale=Vector3.ONE*.77
		sailor.rotation.y=[1.06,-1.34,.82][i]
		passengers.append(sailor)
	var twine=mesh_at(Grip.rope(),Vector3.ZERO,stage)
	sound_sources["rope"]=twine
	# Short, unbound fibres can slide freely through the palm.
	for j in 9:
		var v=Vector3(sin(2.4*j),0,cos(2.4*j))
		segment(twine,Vector3.UP*.009+v*.009,Vector3.DOWN*(.029+.013*sin(j*4.))+v*.014,.0048,["c98845","ae6a37","e0ad68"][j%3])
	events.append(func(t):
		var u = smoothstep(24.,30.85,t)
		var pass_by = 1.-smoothstep(17.,23.95,t)
		blimp.position=Vector3(15.24-9.*u+4.1*pass_by+24.*(1.-smoothstep(16.75,21.22,t)),3.9+6.*u+.082*sin(t*3.)+3.*pass_by,-54.1-9.*u-9.*pass_by)
		blimp.visible=t<30.95
		var sk = march(rescue,minf(t,30.9)*.6,"idle")
		turn(sk,"upper_arm.R",Vector3.FORWARD,-2.36)
		turn(sk,"forearm.R",Vector3.FORWARD,-.42+.54*sin(t*9.))
		blimp.get_node("Propeller").rotation.z=24*t
		twine.visible=t>19.5 and t<30.89
		var anchor=blimp.position+Vector3(1.,1.14,1.29)
		var drift=.27*sin(t*3.-1.8)*(1.-smoothstep(22.5,23.93,t))
		var drop=3.34*smoothstep(19.45,22.64,t)-1.65*smoothstep(24.06,25.32,t)
		var end=blimp.position+Vector3(-.24+drift,1.14-drop,1.502)
		var up=(anchor-end).normalized()
		var right=up.cross(Vector3.BACK).normalized()
		twine.transform=Transform3D(Basis(right,up,right.cross(up)),end)
		var span=end.distance_to(anchor)
		var bow=.085*sin(3.*t)*(1.-smoothstep(22.6,23.8,t))
		var mat=twine.mesh.surface_get_material(0)
		mat.set_shader_parameter("span",span)
		mat.set_shader_parameter("bow",bow)
		grip_at=end+up*.145
		cord_down=-up)
	# Keep the four actual actors after the hull is destroyed. They leave the
	# gondola at different velocities and settle independently on the pasture.
	var landings=[Vector3(13.13,0,-58.02),Vector3(15.96,0,-59.6),Vector3(9.55,0,-58.85),Vector3(11.13,0,-60.72)]
	for i in passengers.size():
		var sailor=passengers[i]
		var seat=sailor.transform
		sailor.reparent(stage,false)
		sound_sources["crew%d"%i]=sailor
		var size=1.38*seat.basis.get_scale().y
		var duration=[1.78,1.93,1.66,1.84][i]
		var heading=deg_to_rad(70.)+seat.basis.get_euler().y
		var landing=landings[i]
		var start=Vector3(6.24,9.9+.082*sin(30.9*3.),-63.1)+blimp.basis*(seat*Vector3.UP*.91)
		events.append(func(t):
			var age=t-30.9
			if i>0: march(sailor,minf(t,30.9)*.52+(i-1)*.27,"idle")
			var deck=blimp.transform*seat
			if age<0.:
				sailor.transform=deck
				return
			thrown_pose(sailor,start,landing,heading,duration,age,size,i,1.,[.44,-.85,.96,-.37][i]))

	projectile(29.98,30.9,Vector3(12,21,-83),Vector3(6.24,13.4,-63.1),1.85,4.)
	burst(Vector3(6.24,13.4,-63.1),30.9,5.1)


const CRATER = """
shader_type spatial;
uniform float time;
float rock(vec2 p){return sin(p.x*.92+cos(p.y*1.41))+sin(p.y*1.54+cos(p.x*1.71))+sin(p.x*4.+p.y*2.)*.33;}
float altitude(vec2 p){
	float r=length(p);
	float a=atan(p.x,p.y+.00001);
	float f=cos(a*13.)*.7+sin(a*25.)*.43+rock(p)*.37;
	float rim=min(25.8-1.21*r+f,16.+1.06*r+f*.23);
	return max(0.,rim)*smoothstep(26.,29.9,time);
}
"""

func last_act():
	var terrain=PlaneMesh.new()
	terrain.size=Vector2(70,70)
	terrain.subdivide_depth=279
	terrain.subdivide_width=279
	var cone=mesh_at(terrain,Vector3(12,-.16,-83),stage)
	cone.custom_aabb=AABB(Vector3(-35,-1,-35),Vector3(70,27,70))
	cone.ignore_occlusion_culling=true
	shader(cone,CRATER+"""
varying vec3 q;
void vertex(){
	VERTEX.y=altitude(VERTEX.xz);
	q=VERTEX;
}
void fragment(){
float r=length(q.xz);float a=atan(q.x,q.z);
float h=abs(sin(a*7.+.06*rock(q.xz)+.12*sin(r-time*.81)));
float v=1.-smoothstep(.013,.085,h);
float glow=max(1.-smoothstep(3.,4.5,r),v*smoothstep(4.,12.,q.y));
ALBEDO=vec3(.113,.081,.064)*(.76+.23*rock(q.xz*2.1));
NORMAL=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
EMISSION=vec3(3.2,.37,.017)*glow;
}""")
	var stream = PlaneMesh.new()
	stream.size = Vector2(26.,102.)
	stream.subdivide_depth=407
	stream.subdivide_width=103
	flood=mesh_at(stream,Vector3(13.5,0,-32),stage)
	flood.custom_aabb=AABB(Vector3(-13,-1,-51),Vector3(26,28,102))
	flood.ignore_occlusion_culling=true
	shader(flood,CRATER+"""
varying vec3 point;
float hash_lava(vec2 p){
 vec3 j=fract(p.xyx*vec3(.1031,.103,.0973));
 j+=dot(j,j.yzx+33.33);
 return fract((j.x+j.y)*j.z);
}
float n(vec2 p){
 vec2 a=floor(p),u=fract(p);
 u=u*u*(3.-2.*u);
 return 2.*mix(mix(hash_lava(a),hash_lava(a+vec2(1,0)),u.x),
               mix(hash_lava(a+vec2(0,1)),hash_lava(a+vec2(1)),u.x),u.y)-1.;
}
void vertex(){
vec2 p=VERTEX.xz;
float at=p.y+51.;
float age=max(0.,time-29.82);
float front=min(96.,age*(3.46+.302*age));
float v=at-front+.32*sin(p.x*1.6)+.69*sin(p.x*.8)-.25*n(p.xy);
float width=mix(1.33,5.67,smoothstep(3.,32.,at))+.028*at+.65*sin(at*.4);
float course=mix(-1.5,0.,smoothstep(1.,27.,at))+1.47*sin(at*.2)*smoothstep(1.,20.,at);
float d=abs(p.x-course);
float coverage=smoothstep(-.4,.4,width-d)*(1.-smoothstep(-1.85,.16,v));
float surge=.44+.16*n(vec2(p.x,p.y-time*4.))+.63*exp(-abs(v+1.6)*.46);
VERTEX.y=altitude(vec2(p.x+1.5,at))-.24+coverage*(surge+.16);
point=VERTEX;
}
void fragment(){
vec2 p=point.xz*vec2(2.1,1.54)-vec2(.35,time*5.);
vec2 q=p*.57+vec2(.57*n(p*1.1),.6*n(p*.79));
float v=abs(n(q)+.4*n(q*2.7)+.21*n(p*4.3)+.09*n(p*11.));
float crust=smoothstep(.075,.52,v);
float melt=1.-smoothstep(.0,.19,v);
ALBEDO=vec3(.105,.029,.013);
EMISSION=mix(vec3(4.,.23,.009)+vec3(3.,1.4,.05)*melt,vec3(.128,.009,.002),crust);
}""")
	var mouth=fire(stage,Vector3(12,19.65,-83),4.6,45)
	var throat=glow(Vector3(12,21.5,-83),18.,0.)
	events.append(func(t):
		var pulse=.5+.5*cos(6.7*(t-30.))
		mouth.scale=Vector3.ONE*(2.34+2.6*pulse)*maxf(.001,smoothstep(29.48,29.93,t))
		throat.light_energy=(12.+17.*pulse)*smoothstep(29.21,29.91,t))
	# Repeated lateral jets and incandescent rocks even after the ship is hit.
	for k in 16:
		var theta=k*2.39
		var distance=24.+10.*sin(k*4.88)
		var dest=Vector3(12.+cos(theta)*distance,1.,-83.+sin(theta)*distance)
		var start=30.76+.86*k
		var duration=2.14+.24*sin(k*2.)
		projectile(start,start+duration,Vector3(12,20,-83),dest,1.56,13.+2.*sin(k*3.1))
		for j in 4:
			var coal=blob(stage,Vector3.ZERO,Vector3.ONE*(.18+.064*j),"fe9743")
			coal.material_override=hot
			events.append(func(t):
				var age=t-start-j*.046
				var u=clampf(age/duration,0.,1.)
				coal.visible=age>=0. and u<1.
				coal.position=Vector3(12,20,-83).lerp(dest,u)+Vector3(2.*cos(j*2.7),10.+j,2.*sin(j*3.5))*4.*u*(1.-u))

	var l=glow(Vector3(15,2,-56),27,0)
	events.append(func(t):
		cone.visible=t>26.
		flood.visible=t>29.9
		mouth.visible=t>29.48
		l.light_energy=17.*smoothstep(31.,35.65,t))
	for i in 55:
		var ash=smoke(stage,Vector3.ZERO,15.)
		var d=Vector3(randf_range(-1.,1.),randf_range(.76,1.9),randf_range(-.65,.65))
		var delay=randf_range(0.,2.8)
		events.append(func(t):
			var age=t-28.68-delay
			ash.visible=age>0.
			ash.position=Vector3(12,15,-83)+d*minf(24.,age*3.8)+Vector3(-1.,0,.41)*age
			ash.scale=Vector3.ONE*maxf(.001,minf(33.,age*5.2))
			ash.material_override.set_shader_parameter("kraft",.88-.54*smoothstep(36.,43.,t)))
	for i in 34:
		var x = randf_range(-37,37)
		var z = randf_range(-56,16)
		var f = fire(stage,Vector3(x,0,z),2.16)
		var start = randf_range(36.,41.)
		events.append(func(t): f.visible=t>start)

func graphics():
	for side in [-1,1]:
		var hand = group(cam)
		hands.append(hand)
		var palm=model(WORK+"trailer/modelle/"+("greifhand.glb" if side==1 else "stuetzhand.glb"))
		palm.reparent(hand,false)
		var mesh=palm.find_children("*","MeshInstance3D",true,false)[0]
		var mat=mesh.mesh.surface_get_material(0)
		mat.albedo_color=Color.WHITE
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.74
		fingers.append(mesh)
		var arm=mesh_at(Grip.forearm(),Vector3.ZERO,cam)
		arms.append(arm)
		for j in 12:
			var a=j*TAU/12
			blob(arm,Vector3(.041*cos(a),.034*sin(a),.082),Vector3(.007,.007,.008),"e7ac58")
	overlay = ColorRect.new()
	stage.add_child(overlay)
	overlay.size=Vector2(1280,720)
	label=Label.new()
	stage.add_child(label)
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["DejaVu Serif"])
	font.font_weight=700
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",82)
	label.add_theme_constant_override("outline_size",7)
	label.add_theme_color_override("font_outline_color",Color("221009"))
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.size=Vector2(1280,150)
	label.position.y=257
	label.text="P O P U L O U S"
	title=label.duplicate()
	stage.add_child(title)
	title.text="T H E   E N D"
	title.position.y=372
	title.add_theme_font_size_override("font_size",46)

func hands_pose(t):
	soil_material.set_shader_parameter("palm_l",Vector3.UP)
	soil_material.set_shader_parameter("palm_r",Vector3.UP)
	for j in 2:
		var side=j*2-1
		var h=hands[j]
		var arm=arms[j]
		var grip=.0
		h.visible=false
		arm.visible=false
		if t>12.82 and t<13.54 and j==1:
			var u=sin(PI*(t-12.82)/.72)
			h.position=Vector3(.17-.115*u,-.46+.669*u,-.49+.095*u)
			h.rotation=Vector3(.41*u-.18,.93+.21*u,-.87+.34*u)
			grip=.26+.19*sin(6.*u)
		elif t>15.29 and t<16.66:
			var u=sin(PI*pow((t-15.29)/1.37,.69))
			var reach=cam.basis*Vector3(.217*side,-.55+.47*u,-.47)
			reach.y=maxf(.026-cam.position.y,reach.y)
			var land=smoothstep(15.43,15.64,t)*(1.-smoothstep(15.98,16.33,t))
			var planted=Vector3(14.55,.022,-25.16)+Vector3(.059,0,.209)*side
			h.position=(cam.basis.inverse()*reach).lerp(cam.to_local(planted),land)
			var front=(-cam.basis.z).slide(Vector3.UP).normalized().slerp(Vector3(.956,0,-.292).normalized(),land)
			h.basis=cam.basis.inverse()*Basis.looking_at(front.rotated(Vector3.UP,-.14*side))
			grip=.24*(1.-u)
			soil_material.set_shader_parameter("palm_l" if j==0 else "palm_r",h.to_global(Vector3.FORWARD*.083))
		elif t>22.03 and t<25.38 and j==1:
			var u=smoothstep(22.03,23.91,t)*(1.-smoothstep(24.38,25.38,t))
			h.position=Vector3(.31-.209*u,-.39+.435*u,-.36-.18*u)
			h.basis=Basis.from_euler(Vector3(.54*u,.3,-1.34*u))
			var lock=smoothstep(23.54,23.95,t)*(1.-smoothstep(24.32,24.52,t))
			var x=(cam.basis.inverse()*cord_down).normalized()
			var z=Vector3(.11,-.03,1.).slide(x).normalized()
			var hold=Basis(x,z.cross(x),z).orthonormalized()
			var slide=.234*smoothstep(24.12,24.43,t)
			var wrist=cam.to_local(grip_at+slide*cord_down)-hold*Vector3(0,-.031,-.098)
			h.position=h.position.lerp(wrist.limit_length(.68),lock)
			h.basis=h.basis.slerp(hold,lock).orthonormalized()
			grip=.14*(1.-u)+.96*smoothstep(23.8,24.04,t)*(1.-smoothstep(24.13,24.42,t))
		elif t>33.41 and t<35.6:
			var u=sin(PI*(t-33.41)/2.19)
			h.position=Vector3((.22+.04*u)*side,-.45+.23*u,-.47)
			h.rotation=Vector3(.33*u,.24*side,-.73*side*u)
			grip=.17+.32*u
		else:
			continue
		h.visible=true
		arm.visible=true
		for i in 5:
			fingers[j].set_blend_shape_value(i,clampf(1.-absf(grip*5.-(i+1)),0.,1.))
		var back=(Vector3(.34*side,-.31,.04)-h.position).normalized()
		back=back.slerp(h.basis.z,.23)
		var across=h.basis.y.cross(back).normalized()
		arm.transform=Transform3D(Basis(across,back.cross(across),back),h.position)

func keyframe(t,k,track=SHOT):
	var i=0
	while i<track.size()-2 and t>track[i+1][0]: i+=1
	var p=track[maxi(0,i-1)]
	var a=track[i]
	var b=track[i+1]
	var n=track[mini(track.size()-1,i+2)]
	var h=b[0]-a[0]
	var u=clampf((t-a[0])/h,0.,1.)
	var m0=(b[k]-p[k])*h/(b[0]-p[0])
	var m1=(n[k]-a[k])*h/(n[0]-a[0])
	if (a[k]-p[k])*(b[k]-a[k])<=0.: m0=0.
	if (n[k]-b[k])*(b[k]-a[k])<=0.: m1=0.
	return lerpf(a[k],b[k],u*u*(3.-2.*u))+u*(1.-u)*((1.-u)*m0-u*m1)

func camera(t):
	var running = smoothstep(3.,4.,t)*(1.-smoothstep(14.98,15.25,t))+smoothstep(16.6,17.6,t)*(1.-smoothstep(23.3,24.,t))
	var shake = smoothstep(23.97,24.3,t)*(1.-smoothstep(29.,30.6,t))
	var step = 10.4*t
	var yaw = deg_to_rad(keyframe(t,4))
	var pitch = deg_to_rad(keyframe(t,5)+running*.68*sin(step*2.)+shake*1.1*sin(37*t))
	var bank = deg_to_rad(keyframe(t,6)+running*.91*sin(step))
	cam.position = Vector3(keyframe(t,1),keyframe(t,2),keyframe(t,3))+Vector3(.045*sin(step)*running,.044*sin(2.*step)*running+.058*shake*sin(38*t),0)
	if t>=3.33 and t<=5.:
		cam.position.y=stair_height(cam.position.x)
		bank+=deg_to_rad(1.34*sin((STAIR_TOP-cam.position.x)*PI/(2.*TREAD))*smoothstep(3.55,3.72,t))
	cam.fov = 49.-10.*smoothstep(.5,1.8,t)+10.*smoothstep(2.7,3.6,t)
	cam.fov+=7.*smoothstep(3.,3.57,t)*(1.-smoothstep(7.7,8.22,t))
	cam.fov+=9.*smoothstep(10.73,11.11,t)*(1.-smoothstep(11.94,12.47,t))
	cam.look_at(cam.position+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch)))
	cam.rotate_object_local(Vector3.BACK,bank)
	cam.basis=cam.basis.orthonormalized()
	if t>=36.5:
		var u = clampf((t-36.5)/8.5,0.,1.)
		cam.position=Vector3(15.-15.*u,3.5*pow(60.,u*(1.55-.55*u)),lerpf(-51.,-40.,u))
		cam.rotation=Vector3(-PI*.5,0,0)
		cam.fov=52.
		for h in hands: h.visible=false

func pose(t):
	if index < 3 or index%240 == 0: print("Sample ",index," of ",frames.size())
	if sample_pair: t=maxf(0.,t*.5-.25/24.)
	var seconds=t
	t=keyframe(seconds,1,TIMING)
	RenderingServer.global_shader_parameter_set("film_zeit",seconds)
	for s in shaders: s.set_shader_parameter("time",t)
	camera(t)
	for event in events: event.call(t)
	hands_pose(t)
	for row in blaze:
		var mm = row[0]
		for i in row[2]:
			var u=fposmod(i/float(row[2])+seconds*1.06+row[1],1.)
			var loc=Vector3(.34*sin(i*7.+row[1])+.35*u,1.45*u,.34*cos(3.74*i))
			var r=.94-.36*u
			var jet=row.size()>3
			if jet:
				loc=Vector3(1.36*u,.26*sin(i*7.+row[1])+.33*u,.36*cos(i*3.74))
				r=1.05-.23*u
			mm.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,0. if jet else PI/2).scaled(Vector3.ONE*r),loc))
			mm.set_instance_custom_data(i,Color(u,i*.14,1.72 if jet else .83,float(i)))
	for row in clouds:
		var u=fposmod(row[3]+t*.223,1.)
		row[0].position=row[1]+Vector3(4.*u+.43*sin(row[4]*25.),2.3+u*12.,1.04*cos(row[4]*31.))
		row[0].scale=Vector3.ONE*row[2]*(1.47+u*2.6)
		row[0].material_override.set_shader_parameter("kraft",.76*sin(PI*pow(u,.63)))
	for row in shards:
		var age=t-row[3]
		var piece=row[0]
		piece.visible=age>0 and age<row[4]
		piece.position=row[1]+age*row[2]+Vector3.DOWN*4.9*age*age
		piece.position.y=maxf(.07,piece.position.y)
		piece.rotation=Vector3(2.,1.3,3.2)*minf(1.75,age)*row[2].x
	for f in funnel:
		var y=f[1]
		var a=f[2]+t*4.1
		var r=1.22+.21*y
		var bend=sin(.22*y-t*2.)*minf(1.7,y*.23)
		f[0].position=Ruins.path(t)+Vector3(sin(a)*r-.14*y+bend,y,cos(a)*r)
		f[0].material_override.set_shader_parameter("kraft",.88*(1.-smoothstep(24.,26.,t)))
	var flash=0.
	for when in flashes_at: flash+=exp(-absf(t-when)*14.)
	stage_sun.light_energy=(1.68 if t<26 else .47+1.21*(1.-smoothstep(26.,31.,t)))+flash*6.
	cam.environment.fog_density=.0013+.008*smoothstep(3.,5.,t)-.007*smoothstep(17.,19.,t)+.006*smoothstep(29.,32.,t)-.007*smoothstep(36.,38.,t)
	var heat = smoothstep(35.68,35.99,t)*(1.-smoothstep(36.52,37.21,t))
	overlay.color=Color(1.,.28,.032,heat)
	if t<34:
		overlay.color=Color(1.,.93,.79,.19*exp(-absf(t-5.)*6.)+.83*exp(-absf(t-15.07)*10.))
	var end = smoothstep(40.5,41.9,t)
	if t>40.5: overlay.color=Color(.037,.013,.012,end*.34)
	for l in [label,title]: l.modulate=Color(1.,.81,.53,end)
