extends SceneTree
# Stillwinkel. Standalone render from the preview project, +Z points out to sea.
var stage = SubViewport.new()
var cam = Camera3D.new()
var sky = ShaderMaterial.new()
var sun
var flashes = []
var queen
var crews = []
var guns = []
var escort = []
const WORK = "../build/studio/einheiten/out/"
const Rig = preload("../../scripts/units/flak_rig.gd")
const Trees = preload("pflanzen.gd")
const Canopy = preload("laubwerk.gdshader")
const Capuchin = preload("stillwinkel_affe.gd")
var engines = []
var monkey
var steam = []
var ships = []
var dirt = []
var earth_surface
var frames = []
var shaders = []
var models = {}
var outdir
var index = -4
var sample_pair = false

func model(path):
	if not models.has(path):
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		if doc.append_from_file(path,state) != OK:
			quit(1)
			return
		var m = doc.generate_scene(state)
		for mesh in m.find_children("*","MeshInstance3D",true,false):
			for i in mesh.mesh.get_surface_count():
				var mat = mesh.mesh.surface_get_material(i)
				if mat == null: continue
				if mesh.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
					mat.vertex_color_use_as_albedo = true
				if mat.resource_name in ["nah_stamm","tuch","flag"]:
					mat.vertex_color_use_as_albedo = false
					mat.albedo_color = Color("fff7e2")
				if mat.resource_name.begins_with("fee_fluegel"):
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
					mat.albedo_color = Color(1,1,1,.82)
		models[path] = m
	var node = models[path].duplicate()
	stage.add_child(node)
	var anim = node.find_child("*AnimationPlayer*",true,false)
	if anim: anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return node

func mesh_at(mesh, pos, parent, color = null):
	var n = MeshInstance3D.new()
	n.mesh = mesh
	parent.add_child(n)
	n.position = pos
	if color:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		n.material_override = mat
	return n

func box(parent,pos,size,c):
	var b = BoxMesh.new()
	b.size = size
	return mesh_at(b,pos,parent,c)

func shader(n,code):
	var s = ShaderMaterial.new()
	s.shader = Shader.new()
	s.shader.code = code
	n.material_override = s
	shaders.append(s)

func island():
	var env = Environment.new()
	cam.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky.shader = preload("stillwinkel_himmel.gdshader")
	sky.set_shader_parameter("wolken",texture(WORK+"trailer/karten/strand_wolken.png"))
	sky.set_shader_parameter("sonne",Vector3(.51,.21,1.))
	sky.set_shader_parameter("groesse",.079)
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d0e3ff")
	env.ambient_light_energy = .43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.
	env.tonemap_exposure = .76
	env.fog_enabled = true
	env.fog_density = .007
	env.fog_sky_affect = 0
	env.fog_light_color = Color("60799f")
	env.glow_enabled = false
	sun = DirectionalLight3D.new()
	stage.add_child(sun)
	sun.rotation_degrees = Vector3(-29,32,0)
	sun.light_color = Color("a7cfff")
	sun.light_energy = 1.73
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42
	var fill = DirectionalLight3D.new()
	stage.add_child(fill)
	fill.rotation_degrees = Vector3(-26,-105,0)
	fill.light_energy = .41
	var sea = PlaneMesh.new()
	sea.size = Vector2(460,340)
	sea.subdivide_width = 490
	sea.subdivide_depth = 410
	shader(mesh_at(sea,Vector3(0,-5,98),stage),"""
shader_type spatial;
uniform float time;
varying vec3 p;
float swell(vec2 q){
return .36*sin(q.y*.91+time*1.48+sin(q.x*.54))+.19*sin(q.y*1.73+.83*q.x+time*2.15)+.09*sin(2.15*q.y-1.6*q.x+time*2.85);
}
void vertex(){
VERTEX.y+=swell(VERTEX.xz);
p=VERTEX;
}
void fragment(){
vec2 q=p.xz;
float ripple=sin(5.*q.x+9.*q.y+time*4.)+.7*sin(13.*q.y-3.*q.x+time*4.5)+.55*sin(q.y*25.+time*5.+sin(q.x*4.));
float foam=smoothstep(.43,.64,p.y+.065*ripple);
vec2 slope=(vec2(swell(q+vec2(.1,0)),swell(q+vec2(0,.1)))-swell(q)) * 10.;
NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(-slope.x+.08*ripple,1.,-slope.y+.095*ripple));
ALBEDO=mix(mix(vec3(.006,.036,.073),vec3(.017,.193,.24),.52+.64*p.y),vec3(.62,.85,.98),foam);
ROUGHNESS=.21+.38*foam;
}""")
	meadow()
	var rock = SphereMesh.new()
	rock.radial_segments = 9
	rock.rings = 5
	for i in 145:
		var x = randf_range(-48,48)
		var r = mesh_at(rock,Vector3(x,-4.8,randf_range(4.5,6.1)),stage,["685948","938269","60554e"].pick_random())
		r.scale = Vector3(randf_range(2,5),randf_range(3.9,5.1),randf_range(2,5))
		r.rotation.z = randf_range(-.3,.3)
	for i in 22:
		var r = mesh_at(rock,Vector3(randf_range(-105,-36),-7,randf_range(41,63)),stage,"416062")
		r.scale = Vector3(19,randf_range(3,14),14)

func _initialize():
	seed(921)
	RenderingServer.global_shader_parameter_add("film_zeit",RenderingServer.GLOBAL_VAR_TYPE_FLOAT,0.)
	var args = OS.get_cmdline_user_args()
	outdir = args[0]
	DirAccess.make_dir_recursive_absolute(outdir)
	if args.size()>1 and args[1]=="double":
		sample_pair=true
		frames=range(1200)
	elif args.size()>1:
		for f in args[1].split(","): frames.append(int(f))
	else: frames = range(600)
	stage.size = Vector2i(1280,720)
	stage.msaa_3d = Viewport.MSAA_4X
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(cam)
	cam.near = .012
	island()
	grove()
	weather()
	queen = model("../assets/models/shamans/fairy_queen.glb")
	queen.scale = Vector3.ONE*1.22
	for i in 3:
		var g = model(WORK+"trailer/modelle/bolt_thrower_near.glb")
		g.scale = Vector3.ONE*1.38
		guns.append(g)
		var rig = Rig.new()
		rig.setup(g)
		engines.append(rig)
		chimney(g)
		var rail_mesh=CylinderMesh.new()
		rail_mesh.top_radius=.0235
		rail_mesh.bottom_radius=.0235
		rail_mesh.height=1.86
		mesh_at(rail_mesh,Vector3(0,.94,-1.30),g,"865432").rotation.z=PI*.5
		for side in [-1,1]:
			box(g,Vector3(.34*side,.7,-1.13),Vector3(.074,.63,.084),"513321").rotation.x = -.61
			box(g,Vector3(.89*side,.94,-1.3),Vector3(.07,.08,.08),"be9141")
			crews.append(model("nah/brave_roh.glb"))
	for i in 6:
		escort.append(model(WORK+"nah/hirschkrieger.glb"))
	var soil = SphereMesh.new()
	soil.radial_segments = 6
	soil.rings = 3
	for i in 58:
		var clod = mesh_at(soil,Vector3.ZERO,stage,["634022","a16d39","814c23"].pick_random())
		dirt.append(clod)
	for i in 5:
		var ship = model(WORK+"trailer/modelle/airship_near.glb")
		ship.scale = Vector3.ONE*2.0
		crew(ship)
		ship.rotation.y = -2.35
		ships.append(ship)
	call_deferred("pose",frames[0]/24.)
	RenderingServer.frame_post_draw.connect(capture)

func capture():
	if index >= frames.size(): return
	if index >= 0:
		stage.get_texture().get_image().save_jpg(outdir+"/%04d.jpg"%frames[index],.97)
	index += 1
	if index == frames.size():
		for m in models.values(): m.free()
		quit()
	elif index >= 0: pose(frames[index]/24.)

func pos(sk,bone):
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin

func turn(sk,bone,axis,angle):
	var i = sk.find_bone(bone)
	var tr = sk.get_bone_global_pose(i)
	tr.basis = Basis(axis,angle)*tr.basis
	sk.set_bone_global_pose(i,tr)

func aim(sk,bone,child,to,weight):
	var i = sk.find_bone(bone)
	var tr = sk.get_bone_global_pose(i)
	var q = Quaternion((pos(sk,child)-tr.origin).normalized(),(to-tr.origin).normalized())
	tr.basis = Basis(Quaternion.IDENTITY.slerp(q,weight))*tr.basis
	sk.set_bone_global_pose(i,tr)

func reach(sk,a,b,c,target,pole,w):
	var start = pos(sk,a)
	var l = start.distance_to(pos(sk,b))
	var r = pos(sk,b).distance_to(pos(sk,c))
	var d = clampf(start.distance_to(target),.08,l+r-.002)
	var u = (target-start).normalized()
	var along = (l*l-r*r+d*d)/(2*d)
	var mid = start+u*along+pole.slide(u).normalized()*sqrt(maxf(0,l*l-along*along))
	aim(sk,a,b,mid,w)
	aim(sk,b,c,target,w)

func march(person,phase,clip):
	person.find_children("*","Skeleton3D",true,false)[0].reset_bone_poses()
	var a = person.find_children("*","AnimationPlayer",true,false)[0]
	if a.current_animation != clip: a.play(clip)
	a.seek(fposmod(phase,1.)*a.current_animation_length,true)
	return person.find_children("*","Skeleton3D",true,false)[0]

func push(person,gun,t,travel):
	var sk = person.find_children("*","Skeleton3D",true,false)[0]
	var size = person.scale.y
	var effort = sin(t*6.)*.048
	var drop = .084+effort*.5
	var hips = sk.get_bone_global_rest(sk.find_bone("hips"))
	hips.origin.y -= drop
	var id = sk.find_bone("hips")
	sk.set_bone_global_pose(id,hips)
	turn(sk,"spine",Vector3.RIGHT,.59+effort)
	turn(sk,"neck",Vector3.RIGHT,-.49)
	for side in [-1,1]:
		var suffix = ".L" if side==1 else ".R"
		var hand = Vector3(side*.195,gun.position.y+1.335,gun.position.z-1.855)-Vector3(0,person.position.y,person.position.z)
		reach(sk,"upper_arm"+suffix,"forearm"+suffix,"hand"+suffix,hand/size,Vector3(side*.43,-1,-.35),1.)
		var step = fposmod(travel/(.82*size)+(.5 if side==1 else 0)+.035,1.)
		var swing = clampf((step-.55)/.45,0.,1.)
		var lift = sin(PI*swing)
		var dz = .19-.82*step+.82*smoothstep(0.,1.,swing)
		var foot = Vector3(side*.14,.073+.118*lift,dz)
		reach(sk,"thigh"+suffix,"shin"+suffix,"foot"+suffix,foot,Vector3(.19*side,0,1),1.)
		var idx = sk.find_bone("foot"+suffix)
		var tr = sk.get_bone_global_pose(idx)
		var flat = sk.get_bone_global_rest(idx).basis.orthonormalized()
		tr.basis = flat
		sk.set_bone_global_pose(idx,tr)

# All three parts of each slipper are oriented in the skeleton's rest space.
# Blending local poses independently would add each parent's rotation twice.
func set_segment(sk,bone,delta,w):
	var id=sk.find_bone(bone)
	var tr=sk.get_bone_global_pose(id)
	var dst=delta*sk.get_bone_global_rest(id).basis.orthonormalized()
	tr.basis=tr.basis.orthonormalized().slerp(dst.orthonormalized(),w).orthonormalized()
	sk.set_bone_global_pose(id,tr)

func grasp(sk,gun,t,side,suffix):
	var beat=.074 if side==1 else 0.
	var reach_bar=smoothstep(6.31+beat,6.99+beat,t)*(1.-smoothstep(9.99+beat,10.49+beat,t))
	if reach_bar<=0.: return
	var squeeze=smoothstep(7.10+beat,7.47+beat,t)*(1.-smoothstep(9.53+beat,9.85+beat,t))
	# Wrist is behind the rail. The middle of the shoe rests on the top,
	# its tip rolls around the far side as the elbows come under load.
	var bar=gun.position+Vector3(-.5+.185*side,.94*gun.scale.y,-1.30*gun.scale.z)
	var draw_back=1.-smoothstep(6.84+beat,7.23+beat,t)+smoothstep(9.74+beat,10.04+beat,t)
	var target=queen.to_local(bar)+Vector3(0,.034+.075*(1.-squeeze),-.056-.165*draw_back)
	var pole=Vector3(.58*side,-.84,-.23)
	reach(sk,"upper_arm"+suffix,"forearm"+suffix,"hand"+suffix,target,pole,reach_bar)
	var align=Basis(Vector3.UP,-side*PI*.5)
	var curl=[-.61*squeeze,.43+.14*squeeze,.52+1.40*squeeze]
	var parts=["hand","hand2","hand3"]
	for i in 3:
		set_segment(sk,parts[i]+suffix,Basis(Vector3.RIGHT,curl[i])*align,reach_bar)

func pointe(sk,side,suffix,travel,load,grounded,t):
	# A stance advances with the wheel travel. The heel starts rising before
	# the wagon moves and the forefoot stays planted while the arch curves.
	var step=fposmod(travel/(.84*queen.scale.y)+(.5 if side==1 else 0.)+.025,1.)
	var swing=smoothstep(.57,.995,step)
	var lift=sin(PI*swing)
	var pressure=smoothstep(.29,.55,step)*(1.-smoothstep(.59,.82,step))
	var jump=smoothstep(9.92,10.36,t)
	var arch=(.24+.49*load)*pressure+.55*jump*(1.-lift)
	var angle=arch+.29*lift+.22*jump*lift-.13*(1.-smoothstep(0.,.16,step)+smoothstep(.87,1.,step))
	var ankle=Basis(Vector3.RIGHT,angle)
	var mid=Basis(Vector3.RIGHT,angle-.26*arch)
	var toes=Basis(Vector3.RIGHT,angle-arch)
	# Positions of the arch, the ball and the two ends of the sole measured
	# from the ankle. Keep the loaded part of the sole at ground height.
	var ball=ankle*Vector3(0,-.0502,.0561)+mid*Vector3(0,-.01955,.06637)
	var support=ball+toes*Vector3(0,-.03045,0)
	var heel=ankle*Vector3(0,-.1002,-.051)
	var toe_tip=ball+toes*Vector3(0,-.025,.059)
	var height_at_floor=-minf(heel.y,minf(support.y,toe_tip.y))
	var z=.191-.84*step+.84*swing+(.12247-support.z)*pressure
	var foot=Vector3(.134*side,height_at_floor+.111*lift+.043*jump,z)
	reach(sk,"thigh"+suffix,"shin"+suffix,"foot"+suffix,foot,Vector3(.17*side,0,1),grounded)
	set_segment(sk,"foot"+suffix,ankle,grounded)
	set_segment(sk,"arch"+suffix,mid,grounded)
	set_segment(sk,"toe"+suffix,toes,grounded)

func queen_push(sk,gun,t,w,travel):
	var grounded=smoothstep(5.85,7.02,t)*(1.-smoothstep(10.16,10.83,t))
	if grounded<=0.: return
	var load=smoothstep(6.8,7.72,t)*(1.-smoothstep(9.57,10.08,t))
	var drive=sin(TAU*travel/(.84*queen.scale.y))
	var strain=.026*sin(5.7*t)*load
	var id=sk.find_bone("hips")
	var hips=sk.get_bone_global_rest(id)
	hips.origin+=Vector3(.023*drive,.0,.029*load)
	hips.origin.y-=.088+.036*load+strain*.48+.012*drive*drive
	sk.set_bone_global_pose(id,sk.get_bone_global_pose(id).interpolate_with(hips,grounded))
	turn(sk,"spine",Vector3.RIGHT,(.46+strain)*w)
	turn(sk,"chest",Vector3.RIGHT,.15*w)
	turn(sk,"chest",Vector3.UP,-.035*drive*w)
	turn(sk,"neck",Vector3.RIGHT,-.49*w)
	for side in [-1,1]:
		var suffix=".L" if side==1 else ".R"
		grasp(sk,gun,t,side,suffix)
		pointe(sk,side,suffix,travel,load,grounded,t)


# The shoulder counters the bank first. Wrists and tips settle later.
func balance(sk, end, side, clock, fly, gesture):
	var bank = clampf((heading(clock+.55).x-heading(clock-.35).x)*1.8,-1.,1.)
	var lift = sin(clock*4.-.42)
	var sweep = sin(clock*2.35+side*1.35)
	var brake = smoothstep(10.3,12.4,clock)-smoothstep(12.4,13.4,clock)
	var launch = smoothstep(17.,18.38,clock)-smoothstep(18.38,19.65,clock)
	var counter = side*(bank-.65*launch)
	var arm = .45*fly*(1.-gesture if side<0 else 1.)
	turn(sk,"upper_arm"+end,Vector3.BACK,side*arm*(.38+.23*counter+.12*sweep+.27*brake+.17*launch))
	turn(sk,"upper_arm"+end,Vector3.RIGHT,arm*(.24+.13*lift-.34*brake))
	turn(sk,"forearm"+end,Vector3.BACK,side*arm*(.12+.09*sin(clock*2.35+side*1.35-.4)))
	var axis = (pos(sk,"hand"+end)-pos(sk,"forearm"+end)).normalized()
	turn(sk,"forearm"+end,axis,side*arm*(.35+.32*counter+.29*sin(clock*2.1-.6)))
	turn(sk,"hand"+end,Vector3.BACK,side*arm*(.38+.28*sin(clock*3.1+side-.6)+.24*counter))
	turn(sk,"hand"+end,Vector3.RIGHT,arm*(.24*sin(clock*4.-1.)-.18*brake))
	for i in 2:
		turn(sk,["hand2","hand3"][i]+end,Vector3.BACK,side*arm*(.09+.16*sin(clock*3.1+side-.97-.32*i)))

	# Offset the legs, then steer each sole independently of the knee.
	var kick = sin(clock*2.35+side*1.35-.45)
	turn(sk,"thigh"+end,Vector3.RIGHT,fly*(.21+.11*side+.055*kick-.16*brake))
	turn(sk,"thigh"+end,Vector3.BACK,fly*(.045*side+.038*bank+.02*lift))
	turn(sk,"shin"+end,Vector3.RIGHT,fly*(.44-.17*side-.08*sweep+.11*launch))
	var phase = clock*2.35+side*1.35-1.
	var roll = Basis(Vector3.BACK,side*(.08+.075*sin(phase)+.06*counter))
	var yaw = Basis(Vector3.UP,side*(.11+.09*cos(phase)+.06*counter))
	for i in 3:
		var pitch = .95+.15*i+.14*sin(phase-.33*i)+.045*sin(clock*4.-.9-.24*i)-(.56+.1*i)*brake
		set_segment(sk,["foot","arch","toe"][i]+end,roll*yaw*Basis(Vector3.RIGHT,pitch),fly)

# Refit the new helper bones after the procedural poses override the idle clip.
# Work in the parent's rest space, as in tools/einheiten/fee_gelenke.py.
func fit_leg(sk,end):
	var thigh = sk.find_bone("thigh"+end)
	var delta = sk.get_bone_pose_rotation(thigh)*sk.get_bone_rest(thigh).basis.get_rotation_quaternion().inverse()
	var axis = sk.get_bone_rest(thigh).basis.y.normalized()
	var bend = Quaternion(axis,delta*axis)
	for part in ["hip_half","thigh_a","thigh_b"]:
		var id = sk.find_bone(part+end)
		var rot = Quaternion.IDENTITY.slerp(bend,.5) if part=="hip_half" else bend.slerp(delta,.12 if part=="thigh_a" else .55)
		sk.set_bone_pose_rotation(id,rot*sk.get_bone_rest(id).basis.get_rotation_quaternion())

	var foot = sk.find_bone("foot"+end)
	var rest = sk.get_bone_rest(foot)
	var rel = sk.get_bone_pose_rotation(foot)*rest.basis.get_rotation_quaternion().inverse()
	var shin = sk.get_bone_global_rest(sk.find_bone("shin"+end)).basis
	var forward = shin*(rel*(shin.inverse()*Vector3.BACK))
	var shift = shin.inverse()*Vector3.BACK*.032*smoothstep(0.,PI/3.,atan2(-forward.y,forward.z))
	sk.set_bone_pose_position(foot,rest.origin+shift)
	for part in ["ankle_front","ankle_back"]:
		var id = sk.find_bone(part+end)
		var base = sk.get_bone_rest(id)
		var length = .133094 if part=="ankle_front" else .147167
		var bottom = rest.origin+shift+rel*(base.origin-rest.origin)
		var span = base.origin+base.basis.y*length-bottom
		var half_rot = Quaternion.IDENTITY.slerp(rel,.5)*base.basis.get_rotation_quaternion()
		var rot = Quaternion(half_rot*Vector3.UP,span.normalized())*half_rot
		var ratio = span.length()/length
		if part=="ankle_back":
			bottom += (shin.inverse()*Vector3.FORWARD).slide(span.normalized()).normalized()*.024*(1.-smoothstep(.44,.68,ratio))
		sk.set_bone_pose_position(id,bottom)
		sk.set_bone_pose_rotation(id,rot)
		sk.set_bone_pose_scale(id,Vector3(1.,ratio,1.))


# Three staggered pairs trot up between the wagons. The gait covers 2.1 m
# per cycle (0.84 m on the ground over 40% of the cycle).
func escort_pose(actor,i,t):
	var lane = i%2
	var stop = 6.42+.19*i
	var travel = 2.13*minf(t,stop)
	var z = -11.85+travel-2.67*floor(i/2.)-1.08*lane
	var x = 2.08+1.67*lane+.17*sin(i*3.67)+.19*sin(z*.49)
	actor.position = Vector3(x,height(x,z),z)
	var notice = t-.21*(5-i)
	var glance = smoothstep(.1,.76,notice)*(1.-smoothstep(2.15,3.54,notice))
	var halt = smoothstep(stop-.19,stop+.34,t)
	var watch = smoothstep(stop,stop+.92,t)
	actor.rotation.y = .09*cos(z*.49)-.16*glance-.62*watch
	var sk = march(actor,travel/2.1+.31*i,"walk")
	if halt>0.:
		var running = []
		for k in sk.get_bone_count(): running.append(sk.get_bone_pose(k))
		march(actor,0.,"stand")
		for k in sk.get_bone_count():
			sk.set_bone_pose(k,running[k].interpolate_with(sk.get_bone_pose(k),halt))
	var breath = sin(t*3.6+2.7*i)*halt
	turn(sk,"chest",Vector3.RIGHT,.025*breath)
	turn(sk,"neck",Vector3.UP,-.48*glance-.24*watch)
	turn(sk,"head",Vector3.UP,-.46*glance+.13*watch*sin(t*1.6+i))
	turn(sk,"head",Vector3.RIGHT,-.21*glance-.18*watch+.043*breath)

func pose(clock):
	if sample_pair: clock=maxf(0.,clock*.5-.25/24.)
	var t = clock-7.
	vapor(clock)
	storm(clock)
	RenderingServer.global_shader_parameter_set("film_zeit",clock)
	monkey.animate(clock,reach)
	for s in shaders: s.set_shader_parameter("time",t)
	var move = smoothstep(7.68,10.48,t)
	var stuck = smoothstep(4.2,5.25,t)
	var released = smoothstep(8.,8.55,t)
	var distance = 1.94*move
	var z = minf(0.,t-4.9)*.92*(1.-smoothstep(4.32,4.92,t))+distance+.027*sin(8*t)*stuck*(1.-released)
	for i in guns.size():
		var g = guns[i]
		var roll = z if i==0 else minf(3.2,(-5.65+1.12*t) if i==1 else (-8.65+1.04*t))
		g.position = Vector3([0,6.35,10.8][i],-.115*stuck*(1-released) if i==0 else 0.,roll)
		engines[i].pose_engine(t*(7.4+.24*i)+i*2.3)
		engines[i].pose_turret([.18,-.34,.4][i]*smoothstep(10.,13.6,t))
		for wheel in g.find_children("Wheel*","",true,false): wheel.rotation.x = roll/.386
		for j in 2:
			var p = crews[i*2+j]
			p.position = g.position+Vector3((.34 if j==0 else .96) if i==0 else (j-.5)*1.12,-g.position.y,-2.53)
			var sk = march(p,t,"stand")
			push(p,g,t,roll)
			turn(sk,"head",Vector3.UP,-.87*smoothstep(12.,14.,t))
	for i in escort.size():
		escort_pose(escort[i],i,t)
	for i in dirt.size():
		var u = (t-8.08-.32*float(i%11)/11.)/.55
		var clod = dirt[i]
		clod.visible = u>0 and u<1
		clod.position = Vector3(-.79-.32*u*sin(i*1.35),u*(1-u)*(.74+.54*sin(i*2.7)),.38-u*(.72+.65*cos(i*4.)))
		clod.scale = Vector3.ONE*(.022+.018*sin(i*123.))*(1.-clampf(u,0.,1.))
	for i in ships.size():
		var ship = ships[i]
		ship.visible = true
		ship.position = Vector3(-23+i*11.-(t-13.)*1.5,1.3+sin(i*4.+t)*.38+[1,4,0,3,1][i],47+abs(i-2)*10.-(t-13.)*2.65+155.*(1.-smoothstep(-2.,8.,t)))
		ship.get_node("Propeller").rotation.z = 24*t
	var land = smoothstep(4.65,7.08,t)
	var leave = smoothstep(9.92,11.76,t)
	var contact = smoothstep(6.34,7.36,t)*(1-smoothstep(9.79,10.32,t))
	var fly = 1-land+leave
	var incoming = rail(clock)
	var front = heading(clock)
	queen.position = incoming+Vector3(-1.65*smoothstep(10.23,11.19,t)+.91*smoothstep(11.25,12.4,t),leave*(1.15+.09*sin(t*4.)),distance+smoothstep(10.92,12.4,t)*3.47)
	queen.position.y += (1.-land)*(.089*sin(clock*4.)+.06*sin(clock*1.5))
	queen.rotation.y = atan2(front.x,front.z)*(1.-smoothstep(10.1,13.4,clock))
	queen.rotation.z = .14*(heading(clock+.51).x-heading(clock-.51).x)*(1.-land)
	var sk = march(queen,t*.33,"idle")
	for name in ["neck","head"]:
		sk.reset_bone_pose(sk.find_bone(name))
	turn(sk,"neck",Vector3.UP,-.56*(smoothstep(2.54,3.55,clock)-smoothstep(3.68,4.68,clock))+.38*(smoothstep(7.7,8.7,clock)-smoothstep(9.2,10.3,clock)))
	turn(sk,"spine",Vector3.RIGHT,.16*(1.-land))
	var gesture = smoothstep(13.45,14.18,t)
	if gesture>0:
		var arm = ["shoulder.R","upper_arm.R","forearm.R","hand.R","hand2.R","hand3.R"]
		var old = []
		for part in arm: old.append(sk.get_bone_pose_rotation(sk.find_bone(part)))
		var player = queen.find_children("*","AnimationPlayer",true,false)[0]
		var clip = player.get_animation("wave")
		var sample_time = 1.68*smoothstep(13.45,15.74,t)+.27*smoothstep(15.74,17.92,t)
		for j in clip.get_track_count():
			if clip.track_get_type(j)!=Animation.TYPE_ROTATION_3D: continue
			var key = String(clip.track_get_path(j)).get_slice(":",1)
			if key in arm:
				sk.set_bone_pose_rotation(sk.find_bone(key),old[arm.find(key)].slerp(clip.rotation_track_interpolate(j,sample_time),gesture))
		turn(sk,"forearm.R",Vector3.FORWARD,-.13*gesture*sin((t-15.)*2.7))
		turn(sk,"hand.R",Vector3.RIGHT,.15*gesture*sin((t-15.35)*2.7))
	for side in [-1,1]:
		var end = ".L" if side==1 else ".R"
		for part in ["wing_up","wing_low"]:
			var bone = sk.find_bone(part+end)
			sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion())
			turn(sk,part+end,Vector3.UP,side*(.66+.48*sin(t*19.2)*fly+.38*contact))
		balance(sk,end,side,clock,fly,gesture)
	turn(sk,"head",Vector3.RIGHT,.45*(smoothstep(3.9,5.1,t)-land)+.08*leave)
	turn(sk,"neck",Vector3.UP,-.98*smoothstep(17.,17.65,t))
	queen_push(sk,guns[0],t,contact,distance)
	for suffix in [".L",".R"]:
		fit_leg(sk,suffix)
		var joint=sk.find_bone("toe"+suffix)
		var ball=sk.get_bone_global_pose(joint)*(sk.get_bone_global_rest(joint).basis.inverse()*Vector3(0,-.031,0))
		earth_surface.set_shader_parameter("ball_"+suffix.right(1),queen.to_global(ball))
	camera(t)

func camera(t):
	var q = queen.position
	var eye = q+Vector3(0,1.79,0)
	var a = smoothstep(-7.,-5.22,t)
	var b = smoothstep(3.3,6.6,t)
	var c = smoothstep(9.6,12.25,t)
	var d = smoothstep(13.15,16.96,t)
	var angle = lerpf(-.045-1.515*smoothstep(.15,2.65,t)+.47*b,-.24,c)-2.65*d
	var radius = lerpf(.34,3.8,a)+.75*smoothstep(-1.,2.,t)+b*.36-c*1.29-d*1.67-.95*b*(1-c)
	var focus = eye+Vector3(-.33,.26,-.24).lerp(Vector3(-.94*(smoothstep(-6.,-5.,t)-smoothstep(-3.6,-2.,t)),-.52,.62),a)+Vector3(0,-.31,.31)*b
	focus = focus.lerp(eye+Vector3(1.27,.02,2.4)*(1.-smoothstep(13.18,14.7,t)),c)
	focus = focus.lerp(eye+Vector3(-.14,.15,0),d)
	cam.position = eye+Vector3(sin(angle)*radius,-.27-.42*b+c*1.24-d*.74,-cos(angle)*radius)
	var clock = t+7.
	var chase = (q-rail(clock-1.)).normalized()
	var back = -Vector3(chase.x,0,chase.z).normalized()
	var side = Vector3(back.z,0,-back.x)
	var peek = smoothstep(1.9,3.05,clock)*(1.-smoothstep(3.83,5.15,clock))
	var trail = eye+back*(.42+3.45*a)+Vector3.UP*(.20-.46*a)+side*(.29-.53*peek)
	var target = eye+side*(.28*(1-a)+.94*peek)+Vector3.UP*(.25-.77*a)-back*.63*a
	target -= side*1.53*(smoothstep(6.11,7.92,clock)-smoothstep(8.57,10.45,clock))
	var orbit = smoothstep(7.7,11.13,clock)
	cam.position = trail.lerp(cam.position,orbit)
	cam.look_at(target.lerp(focus,orbit))
	cam.rotate_object_local(Vector3.BACK,queen.rotation.z*.48*(1.-orbit))
	cam.fov = 40.-d*6.-19*(1.-a)

func crew(ship):
	var types = ["feuerkrieger","krieger","krieger","feuerkrieger","brave","techniker"]
	for i in 6:
		var actor = model(WORK+"nah/"+types[i]+".glb")
		actor.reparent(ship,false)
		actor.position = Vector3(.36 if i%2==0 else -.36,.60,[1.12,.70,.27,-.18,-.62,-1.06][i])
		actor.scale = Vector3.ONE*.8
		actor.rotation.y = randf_range(-.6,.6)
		march(actor,randf(),"idle" if i not in [0,3] else "stand")
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			for k in mesh.mesh.get_surface_count():
				var mat = mesh.mesh.surface_get_material(k)
				if mat and mat.resource_name=="nah_stamm":
					mat.albedo_color = Color("bd2517")

func chimney(gun):
	var quad = QuadMesh.new()
	var m = ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying float age;
void vertex(){
age=INSTANCE_CUSTOM.x;
MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),
vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
vec2 p=UV-.5;
float w=length(p)+.025*sin(p.x*23.+age*12.)*cos(p.y*18.-age*8.);
ALBEDO=vec3(1.,.98,.93);
ALPHA=(1.-smoothstep(.06,.48,w))*(1.-age)*.45;
}"""
	var effect = MultiMeshInstance3D.new()
	gun.add_child(effect)
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.material_override = m
	var mm = MultiMesh.new()
	effect.multimesh = mm
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 32
	steam.append(mm)

func vapor(t):
	for j in steam.size():
		var mm = steam[j]
		for i in mm.instance_count:
			var a = fposmod(t*.68+i/32.+j*.22,1.)
			var r = .20+a*.74+.065*sin(i*1.8)
			var p = Vector3(-.13+1.26*a*a+.14*a*sin(i*2.),1.53+1.65*a,-.7-.74*a+.18*a*sin(i*3.))
			mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),p))
			mm.set_instance_custom_data(i,Color(a,0,0))


# Distances in metres. The approach curves into the column from its western flank.
const ROUTE = [
	Vector3(-13,1.34,-36), Vector3(-9.2,1.03,-29), Vector3(-11.45,.76,-22),
	Vector3(-10.2,1.38,-15.4), Vector3(-5.3,1.1,-11), Vector3(-1.65,.85,-7.65),
	Vector3(-1.12,.76,-4.24), Vector3(-.5,0,-2.58), Vector3(-1.12,.76,-4.24)]
func rail(clock):
	if clock<=0: return ROUTE[0]+(ROUTE[1]-ROUTE[0])*(clock*.5)
	if clock>=14: return ROUTE[7]
	var j = int(clock*.5)
	var prior = ROUTE[j-1] if j>0 else 2.*ROUTE[0]-ROUTE[1]
	return ROUTE[j].cubic_interpolate(ROUTE[j+1],prior,ROUTE[j+2],clock*.5-j)

func heading(clock):
	var v = rail(clock+.12)-rail(clock-.12)
	return Vector3(v.x,0,v.z).normalized()

func texture(path):
	var im = Image.load_from_file(path)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func leaf_mat(name):
	var mat = ShaderMaterial.new()
	mat.shader = Canopy
	mat.set_shader_parameter("bild",texture(WORK+"trailer/karten/"+name+".png"))
	mat.set_shader_parameter("ton_a",Vector3(.51,.81,.65))
	mat.set_shader_parameter("ton_b",Vector3(1.,1.02,.68))
	mat.set_shader_parameter("wind",.32)
	return mat

func height(x,z):
	var high = smoothstep(13.,31.,-z)+smoothstep(13.,35.,absf(x))
	if x<0 and z > -42.: high *= smoothstep(0.,6.,absf(x+10.8)-2.5)
	return high*(2.2+1.15*sin(x*.195+z*.13)+.67*sin(z*.56-x*.16)+.45*sin(x*.72))

func meadow():
	var terrain = PlaneMesh.new()
	terrain.size = Vector2(108,74)
	terrain.subdivide_width = 215
	terrain.subdivide_depth = 147
	var arrays = terrain.get_mesh_arrays()
	var v = arrays[Mesh.ARRAY_VERTEX]
	var normals = arrays[Mesh.ARRAY_NORMAL]
	for i in v.size():
		var x = v[i].x
		var z = v[i].z-31.
		v[i].y = height(x,z)
		normals[i] = Vector3(height(x-.2,z)-height(x+.2,z),.4,height(x,z-.2)-height(x,z+.2)).normalized()
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = normals
	var surface = ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var ground = mesh_at(surface,Vector3(0,0,-31),stage)
	shader(ground,"""
shader_type spatial;
uniform sampler2D grass : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 ball_L;
uniform vec3 ball_R;
float contact(vec2 p,vec3 ball) {
	vec2 gap=(p-ball.xz+vec2(0.,.042))*vec2(1.,.51);
	return exp(-dot(gap,gap)*158.)*(1.-smoothstep(.0,.13,ball.y));
}
uniform sampler2D sand : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec2 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
vec3 a=texture(grass,p*.22).rgb;
vec3 b=texture(sand,p*.27).rgb;
float mottling=sin(p.x*.62+sin(p.y*.78))+sin(p.y*.3+p.x*.2);
float rut=abs(abs(p.x+.19*sin(p.y*.74)+.33*sin(p.y*.33))-.72);
float wear=(1.-smoothstep(.045,.45,rut+.1*sin(p.y*6.+a.r*7.)))*smoothstep(-15.,-5.,p.y);
ALBEDO=mix(a*vec3(.64,.83,.47)*(1.+.13*mottling),b*vec3(.66,.49,.35),wear*.8);
ALBEDO*=1.-.61*max(contact(p,ball_L),contact(p,ball_R));
ROUGHNESS=.72;
}""")
	earth_surface=ground.material_override
	for key in ["grass","sand"]:
		ground.material_override.set_shader_parameter(key,texture("../assets/textures/terrain/"+key+".png"))
	var grass = MultiMeshInstance3D.new()
	stage.add_child(grass)
	var mm = MultiMesh.new()
	grass.multimesh = mm
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var blade = SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 7:
		var base = Vector3(randf_range(-.077,.077),0,randf_range(-.077,.077))
		var h = randf_range(.1,.31)
		for point in [Vector3(-.011,0,0),Vector3(.011,0,0),Vector3(.083,h,.032)]:
			blade.add_vertex(base+point.rotated(Vector3.UP,j*2.39))
	blade.generate_normals()
	mm.mesh = blade.commit()
	mm.instance_count = 208000
	for i in mm.instance_count:
		var x = randf_range(-18,20)
		var z = randf_range(-39,5.97)
		var patch = .84+.22*sin(x*2+z)+.14*sin(z*2.6-x*1.53)
		var h = randf_range(.44,1.25)*patch
		if z>-13: h *= .15+.85*smoothstep(.45,1.58,abs(x+.16*sin(z)))
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,randf()*TAU).scaled(Vector3(1,h,1)),Vector3(x,height(x,z),z)))
	shader(grass,"""
shader_type spatial;
render_mode cull_disabled;
uniform float time;
varying float h;
varying float patch_tone;
void vertex(){
h=VERTEX.y*3.4;vec3 p=MODEL_MATRIX[3].xyz;
patch_tone=.72+.18*sin(p.x*1.3+p.z*.8)+.11*sin(p.z*2.);
VERTEX.x+=h*(.067*sin(time*4.+p.x+p.z*1.8)+.04);
}
void fragment(){NORMAL=mat3(VIEW_MATRIX)*vec3(0.,1.,0.); ALBEDO=mix(vec3(.021,.065,.016),vec3(.26,.39,.068),h)*patch_tone; }
""")

var bark = StandardMaterial3D.new()
var crowns = []
var shrubs = []
func plant(x,z,h,small=false):
	var tree = mesh_at(shrubs.pick_random() if small else crowns.pick_random(),Vector3(x,height(x,z)-.06,z),stage)
	tree.scale = Vector3(h*randf_range(.76,1.1),h,h)
	tree.rotation.y = randf()*TAU

func branch(a,b,r,s):
	var wood = CylinderMesh.new()
	wood.top_radius = s
	wood.bottom_radius = r
	wood.height = a.distance_to(b)
	var limb = mesh_at(wood,(a+b)*.5,stage)
	limb.material_override = bark
	limb.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func fern():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 9:
		var dir = Vector3.FORWARD.rotated(Vector3.UP,j*2.4)
		var right = dir.cross(Vector3.UP)
		var long = randf_range(.51,.96)
		var rise = randf_range(.5,.98)
		var prev = Vector3.ZERO
		for i in range(1,16):
			var t = i/15.
			var pt = dir*long*pow(t,1.5)+Vector3.UP*rise*t*(2.-1.65*t)
			var spread = .111*sin(t*2.9+.3)
			for side in [-1,1]:
				var e = right*side
				for v in [prev,pt,e*spread+pt+dir*.045-Vector3.UP*.036,prev,pt,prev+.01*e]:
					st.set_color(Color("386624").lightened(t*.09))
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
			prev = pt
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()

func grove():
	var flora = Trees.new()
	var foliage = leaf_mat("laub")
	bark.albedo_texture = texture(WORK+"trailer/karten/rinde.png")
	for i in 5:
		crowns.append(flora.laubbaum(400+i,2,foliage,bark))
		shrubs.append(flora.busch(640+i,foliage))
	var frond = fern()
	for i in 540:
		var x = randf_range(-45.,48.)
		var z = randf_range(-58.,1.)
		if z > -39 and x > -20 and x < 20 and z>-29.: continue
		if x < -5. and x > -19. and z > -43.: continue
		plant(x,z,randf_range(4.,15.))
	for i in 225:
		var t = randf_range(-1.,6.6)
		var f = heading(t)
		var side = Vector3(f.z,0,-f.x)*(1. if i%2 else -1.)
		var at = rail(t)+side*randf_range(3.35,8.35)
		if at.x>-6.7 and at.z>-19: continue
		plant(at.x,at.z,randf_range(7.7,14.4))
		var under = rail(t)+side*randf_range(2.45,5.25)
		plant(under.x,under.z,randf_range(.6,2.4),true)
	for i in 620:
		var t = randf_range(-.5,7.3)
		var f = heading(t)
		var loc = rail(t)+Vector3(f.z,0,-f.x)*randf_range(-4.4,4.4)
		loc.y = height(loc.x,loc.z)
		var bush = mesh_at(frond,loc,stage)
		bush.scale = Vector3.ONE*randf_range(.38,1.34)
		bush.rotation.y = randf()*TAU
	# Houses on staggered terraces, woods and a lower thicket behind the infantry.
	for row in [[4.,-23.,"hut2"],[11.,-21.,"hut3"],[16.,-16.,"watchtower"],[19.,-10.,"hut4"],[20.,-3.,"hut2"],[1.,-31.,"temple"],[7.,-34.,"watchtower"],[-17.,-6.,"hut3"]]:
		var house = model("../assets/models/buildings/"+row[2]+".glb")
		house.position = Vector3(row[0],height(row[0],row[1])-.15,row[1])
		house.rotation.y = randf_range(-1.2,.34)
		house.scale = Vector3.ONE*1.9
	for i in 85:
		var x = randf_range(12.6,24.)
		var z = randf_range(-27.,1.)
		if i%2:
			x = randf_range(-5.,13.)
			z = randf_range(-31.,-21.)
		plant(x,z,randf_range(4.,9.) if i%3 else randf_range(1.,2.6),i%3==0)
	for i in 53:
		plant(randf_range(-21.,-12.),randf_range(-14.,3.),randf_range(3.,11.))
	var seat = rail(3.82)+Vector3(-1.64,.75,-.42)
	var tree = seat-Vector3(1.49,.25,0)
	branch(tree-Vector3.UP*2.,tree+Vector3.UP*6.,.41,.24)
	branch(tree,seat-Vector3.UP*.125,.235,.133)
	branch(seat-Vector3.UP*.125,seat+Vector3(.84,-.07,.05),.135,.069)
	branch(seat+Vector3(.66,-.08,.04),seat+Vector3(1.14,.28,.09),.068,.016)
	monkey = Capuchin.new()
	stage.add_child(monkey)
	monkey.position = seat
	monkey.rotation.y = 2.26
	monkey.build(model(WORK+"trailer/modelle/affe_ast.glb"))


func strike(st,root,length,width,drift,depth):
	var v = root
	for i in 26:
		var b = v+Vector3(randf_range(-.069,.069)+drift,-1./26,randf_range(-.029,.029))*length
		var r = Vector3(1.,0.,-.64)*width*(1.-i*.025)
		for p in [v-r,v+r,b+r,b+r,b-r,v-r]:
			st.add_vertex(p)
		if depth and i in [6,10,14,19]: strike(st,v,length*randf_range(.19,.42),width*.43,randf_range(-.056,.056),false)
		v = b

func weather():
	for pt in [Vector3(90,35,80),Vector3(104,33,44),Vector3(28,26,116)]:
		var light = SurfaceTool.new()
		light.begin(Mesh.PRIMITIVE_TRIANGLES)
		strike(light,pt,pt.y+6.,.28,0.,true)
		var bolt = mesh_at(light.commit(),Vector3.ZERO,stage,"f4faff")
		bolt.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		bolt.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		bolt.material_override.disable_fog = true
		bolt.material_override.emission_enabled = true
		bolt.material_override.emission = Color(5.,6.,8.)
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flashes.append(bolt)
	var rain = MultiMeshInstance3D.new()
	stage.add_child(rain)
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.extra_cull_margin = 60.
	var mm = MultiMesh.new()
	rain.multimesh = mm
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 18000
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(randf_range(-11,11),randf()*12.,randf_range(-11,11))))
	shader(rain,"""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;
uniform float time;
varying float fade;
void vertex(){
vec3 orig=MODEL_MATRIX[3].xyz;
vec3 local=mod(orig+vec3(3.2,-12.-abs(orig.x)*.24,.9)*time-CAMERA_POSITION_WORLD+vec3(11.,6.,11.),vec3(22.,12.,22.))-vec3(11.,6.,11.);
float d=length(local);
fade=smoothstep(1.3,3.,d)*(1.-smoothstep(7.,10.,d))*smoothstep(-6.,3.,time);
vec2 corner=UV-.5;
VERTEX=CAMERA_POSITION_WORLD+local+INV_VIEW_MATRIX[0].xyz*.009*corner.x+vec3(.059,-.23,.019)*corner.y;
}
void fragment(){ALBEDO=vec3(.71,.86,1.);ALPHA=.18*fade*(1.-abs(UV.y*2.-1.));}
""")

func storm(t):
	var flash = 0.
	for i in flashes.size():
		var age = t-[7.54,12.41,19.36][i]
		var pulse = exp(-absf(age)*14.)+.5*exp(-absf(age-.178)*23.)
		flash += pulse
		flashes[i].visible = pulse>.215
	sun.light_energy = .95+.14*sin(t*.71)+flash*2.7
	sky.set_shader_parameter("zuck",flash*.55)


# With --disable-render-loop the offscreen viewport also renders while the
# desktop window is occluded. The image sequence uses only the timeline above.
func _process(_delta):
	if not RenderingServer.render_loop_enabled and index < frames.size():
		RenderingServer.force_draw(false, 1./48.)
	return false
