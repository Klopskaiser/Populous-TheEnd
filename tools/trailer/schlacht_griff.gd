extends RefCounted

# Sweep rings around a path. Explicit normals keep the fibres smooth at seams.
static func surface():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func ring(st,center,x,y,radius,shade,row,n=12,offset=0):
	for i in n:
		var theta=i*TAU/n
		var normal=cos(theta)*x+sin(theta)*y
		st.set_normal(normal.normalized())
		st.set_uv(Vector2(theta,center.y))
		st.set_color(shade.srgb_to_linear())
		st.add_vertex(center+normal*radius)
		if row==0: continue
		var a=row*n+i
		var b=row*n+(i+1)%n
		for idx in [a-n,a,b,b,b-n,a-n]:
			st.add_index(idx+offset)

static func painted(st):
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.76
	st.set_material(mat)
	return st.commit()

static func forearm():
	var st=surface()
	var row=0
	for p in [[-.009,.013,"472113"],[-.006,.032,"341409"],[-.002,.036,"603620"],
		[.002,.037,"db9950"],[.006,.037,"a76534"],[.01,.036,"452019"],
		[.028,.037,"713c29"],[.034,.037,"4c291e"],[.036,.039,"9d5632"],
		[.04,.039,"713c23"],[.044,.038,"381e14"],[.048,.039,"925830"],
		[.051,.039,"d1974c"],[.054,.039,"60311e"],[.057,.038,"422019"],
		[.073,.04,"6c3925"],[.078,.041,"4c281a"],[.081,.042,"9c6130"],
		[.084,.042,"d19446"],[.087,.041,"502513"],[.092,.042,"663622"],
		[.111,.044,"49261c"],[.114,.045,"bd7431"],[.117,.045,"ddac60"],
		[.12,.044,"422213"],[.121,.04,"83482c"],[.143,.041,"b4713f"],
		[.235,.051,"b87747"],[.32,.046,"ab6234"],[.6,.057,"ad663c"]]:
		ring(st,Vector3.BACK*p[0],Vector3.RIGHT,Vector3.UP*.83,p[1],Color(p[2]),row,36)
		row+=1
	return painted(st)

static func rope():
	var st=surface()
	for j in 3:
		for i in 401:
			var d=.01*i
			var a=d*TAU/.134+j*TAU/3.
			var r=Vector3(cos(a),0,-sin(a))
			var tangent=Vector3.UP+.46*Vector3.UP.cross(r)
			var color=Color(["b97e42","e0ad68","cb934e"][j])
			ring(st,Vector3.UP*d+r*.0098,r,tangent.cross(r).normalized(),.0104,color,i,10,j*4010)
	var mesh=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
uniform float span;
uniform float bow;
void vertex(){
	VERTEX.y=min(VERTEX.y,span);
	VERTEX.x+=bow*sin(3.14159265*VERTEX.y/span);
}
void fragment(){
	float thread=UV.x*7.+UV.y*325.;
	float grain=.89+.08*sin(thread)+.045*sin(2.*thread+1.3);
	ALBEDO=COLOR.rgb*grain*(.77+.23*cos(UV.x));
	ROUGHNESS=.88;
}
"""
	mesh.surface_set_material(0,mat)
	return mesh
