extends RefCounted

# Split the actual GLB triangles into small wall and roof sections. Build once
# at load time, so even a single-frame render starts with identical geometry.
static func sections(building, stage):
	var cells = {}
	for m in building.find_children("*","MeshInstance3D",true,false):
		if not m.visible: continue
		var trs = m.transform
		var ancestor = m.get_parent()
		while ancestor != stage:
			trs = ancestor.transform * trs
			ancestor = ancestor.get_parent()
		for surface in m.mesh.get_surface_count():
			var a = m.mesh.surface_get_arrays(surface)
			var vertices = a[Mesh.ARRAY_VERTEX]
			var indices = a[Mesh.ARRAY_INDEX]
			var mat = m.mesh.surface_get_material(surface).duplicate()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if indices == null: indices = range(vertices.size())
			for i in range(0,indices.size(),3):
				var center = (vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.
				var sector = floori(atan2(center.z,center.x)*4./PI)
				var key = Vector2i(sector,floori(center.y*1.14))
				if not cells.has(key):
					cells[key] = [trs*center,{}]
				var cell = cells[key]
				if not cell[1].has(mat):
					var builder = SurfaceTool.new()
					builder.begin(Mesh.PRIMITIVE_TRIANGLES)
					builder.set_material(mat)
					cell[1][mat] = builder
				var st = cell[1][mat]
				for j in 3:
					var v = indices[i+j]
					if a[Mesh.ARRAY_TEX_UV] != null: st.set_uv(a[Mesh.ARRAY_TEX_UV][v])
					if a[Mesh.ARRAY_COLOR] != null: st.set_color(a[Mesh.ARRAY_COLOR][v])
					st.set_normal((trs.basis*a[Mesh.ARRAY_NORMAL][v]).normalized())
					st.add_vertex(trs*vertices[v]-cell[0])
	var parts = []
	for cell in cells.values():
		var part = MeshInstance3D.new()
		var mesh = ArrayMesh.new()
		for st in cell[1].values(): st.commit(mesh)
		part.mesh = mesh
		stage.add_child(part)
		part.position = cell[0]
		parts.append(part)
	building.free()
	return parts

# Funnel advances across the far side of the pasture and recedes to the east.
static func path(t):
	var u = clampf(t-18.5,-5.5,12.)
	return Vector3(3.+10.8*u,0,-78.+3.6*sin(.92*u)-.57*u*u)

static func tumble(part, start, swept, origin):
	var p = part.position
	var time = start + randf_range(-.12,.24) - minf(p.y*.067,.58)
	var spin = Vector3(randf_range(-4.,4.),randf_range(-2.,2.),randf_range(-5.,5.))
	var lift = randf_range(3.,10.)+.67*p.y
	var side = (p-origin).normalized()
	var angle = atan2(side.z,side.x)
	var radius = randf_range(4.,8.5)
	var along = Vector3(p.x-12.,0,p.z+92.).normalized()
	var v = (along*randf_range(2.,6.) + Vector3(side.x,0,side.z)*3.1)
	if not swept:
		# Throw debris laterally down the crater slopes, leaving a channel for lava.
		v.x += signf(p.x-14.)*3.4
		v.z = minf(v.z, maxf(.45,(-60.-p.z)/3.2))
		lift *= .84
	var carry = randf_range(1.05,2.4)
	var rest = randf_range(.04,.44)
	return func(t):
		var a = t-time
		if a<=0.:
			part.position=p
			part.rotation=Vector3.ZERO
			return
		var q = p
		var fall = a
		if swept:
			var d = minf(a,carry)
			var th = angle-3.82*d
			var orbit = path(time+d)+radius*Vector3(cos(th),0,sin(th))
			var weight = smoothstep(0.,.62,d)
			q = p.lerp(orbit,weight)
			q.y = p.y + d*(lift+2.)
			fall = minf(3.4,a-d)
			q += Vector3(9.+sin(th)*6.,2.,-3.-cos(th)*6.)*fall
		else:
			fall = minf(3.,a)
			q += (v + Vector3.UP*lift)*fall
		var height = q.y - 6.2*fall*fall
		if height<=rest:
			var speed = 2. if swept else lift
			var ground = p.y+(carry*(lift+2.) if swept else 0.)
			var land = (speed+sqrt(speed*speed+24.8*maxf(0.,ground-rest)))/12.4
			var after = maxf(0.,a-land-(carry if swept else 0.))
			var velocity = v
			if swept:
				var th = angle-3.82*carry
				velocity = Vector3(9.+sin(th)*6.,0,-3.-cos(th)*6.)
			q += velocity*(land-fall+.13*(1.-exp(-after*7.)))
			height = rest + .26*absf(sin(after*10.))*exp(-after*5.)
			a -= after
		q.y = height
		part.position=q
		part.rotation=spin*a
