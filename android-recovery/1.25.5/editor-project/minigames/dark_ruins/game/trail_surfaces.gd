extends RefCounted
## Streaming scenery: a roof, bridge or tree is the single visible landing.
## Keep the procedural shelf as a fallback if this area lacks its 3D artwork.

# Old procedural landmarks use the original area's flat datum, not the
# ground under the item. Don't project logs or tufts into a new ferry gap.
static func _floats(row:Array,data:Dictionary)->bool:
	if row[0]!="land" and row[0]!="set_dressing":return false
	var obj:Dictionary=row[1]
	for t:Dictionary in data.platforms:
		if t.kind=="floor" and obj.x>=t.x0 and obj.x<=t.x1:
			return obj.y<t.y-2.
	return true

# A camera-relative crown used to cross the landing silhouettes on low banks.
# Move the parallax band behind the structural layer once, in view direction.
# The projected branches stay in place; no changes to input, camera or physics.
static func _recess_crown(scenics:Node3D)->void:
	if scenics.has_node("BackOfTrail") or scenics.planes.size()<=3:return
	var backdrop:=Node3D.new()
	backdrop.name="BackOfTrail"
	backdrop.position=Vector3(0.,-4.1*.154,-4.1)
	scenics.add_child(backdrop)
	for piece:Node3D in scenics.planes[3].draw:
		piece.reparent(backdrop,false)

# These meshes came from the previous route's terrain. If a map opens a pit
# beneath them, keep the sculpted lip only over a real bank. The projected
# collider remains unchanged (and the deck above still uses its walk span).
static func _fit_bank(part:MeshInstance3D, x0:float,x1:float)->void:
	var bounds:=part.mesh.get_aabb()
	var xf:=part.transform
	xf.basis.x=Vector3.RIGHT*((x1-x0)*.035/bounds.size.x)
	xf.origin.x=x0*.035-xf.basis.x.x*bounds.position.x
	part.transform=xf

# The baked mill loft has two infill bays. Open them as part of the
# existing gantry; the road goes below its deck rather than through a house.
static func _open_mill_bays(part:MeshInstance3D)->void:
	if part==null or not part.visible or part.mesh==null or not part.has_meta("walk_span"):return
	var source:=part.mesh
	if source.get_surface_count()!=1:return
	var surface:=source.surface_get_arrays(0)
	var vertices:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
	if vertices.size()!=2385 or surface[Mesh.ARRAY_INDEX]!=null:return
	var colours:PackedColorArray=surface[Mesh.ARRAY_COLOR]
	# Both bays have the same planking colour and depth at their first face.
	# Reject a re-export with a different triangle order.
	for face:int in [38,448]:
		if colours[face*3].to_html(false)!="514236" or not is_equal_approx((part.transform*vertices[face*3]).z,-1.365):return
	var keep:=PackedInt32Array()
	for i in range(0,vertices.size(),3):
		var face:=i/3
		# Bay panels, glazing, mouldings and their window ledges only.
		if (face>=38 and face<124) or (face>=448 and face<534):continue
		keep.append(i)
		keep.append(i+1)
		keep.append(i+2)
	surface[Mesh.ARRAY_INDEX]=keep
	var mill:=ArrayMesh.new()
	mill.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	mill.surface_set_material(0,source.surface_get_material(0))
	part.mesh=mill

# Treat the distant aqueduct as a hazy landmark, never as a second
# usable bridge behind the narrow sunny pier.
static func _mist_the_far_arch(part:MeshInstance3D)->void:
	if part==null or not part.visible or part.mesh==null or part.has_meta("walk_span"):return
	var source:=part.mesh
	var surface:=source.surface_get_arrays(0)
	var colours:PackedColorArray=surface[Mesh.ARRAY_COLOR]
	for i in colours.size():colours[i]=colours[i].lerp(Color("#8aa19a"),.42)
	surface[Mesh.ARRAY_COLOR]=colours
	var arch:=ArrayMesh.new()
	arch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	arch.surface_set_material(0,source.surface_get_material(0))
	part.mesh=arch
	part.position+=Vector3(-.30,-.46,-1.54)

static func _clean_woodland(woodland:Node3D,data:Dictionary,level:int)->void:
	var spans:={}
	for p:Dictionary in data.platforms:
		if p.has("prop"):spans[p.prop]=Vector3(p.x0,p.x1,p.y)
	for node in woodland.get_children():
		if node is MeshInstance3D and node.has_meta("walk_span"):
			var id:=str(node.name)
			var span:Vector3=node.get_meta("walk_span")
			if not spans.has(id) or span.distance_to(spans[id])>=.02:node.hide()
	if level!=1:return
	_open_mill_bays(woodland.get_node_or_null(^"MillLoft_5890") as MeshInstance3D)
	_mist_the_far_arch(woodland.get_node_or_null(^"Conduit_6953") as MeshInstance3D)
	# Keep a readable negative silhouette under the branch, and do not
	# stack the decorative aqueduct behind functional structures.
	for name:String in ["Conduit_1415","Conduit_4618","Conduit_5160","Conduit_8375","Elm_4346","Elm_8512"]:
		var decor:=woodland.get_node_or_null(NodePath(name)) as MeshInstance3D
		if decor and not decor.has_meta("walk_span"):decor.hide()
	# The tree was rooted in the bank cut away for this crossing. Bend the
	# lower trunk back into the far wall, not the playable top of the bough.
	var hawthorn:=woodland.get_node_or_null(^"Hawthorn_4175") as MeshInstance3D
	if hawthorn and hawthorn.visible and hawthorn.mesh and hawthorn.has_meta("walk_span") and data.gaps.any(func(g):return g.a==4252. and g.width==102.):
		var source:=hawthorn.mesh
		var arrays:=source.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point:Vector3=hawthorn.transform*vertices[i]
			var arch:=smoothstep(-61.,-22.,-point.y/.035)
			vertices[i].x+=arch*.035*46.
		arrays[Mesh.ARRAY_VERTEX]=vertices
		var tree:=ArrayMesh.new()
		tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		tree.surface_set_material(0,source.surface_get_material(0))
		hawthorn.mesh=tree
	# Level 1's widened arch cut and new hawthorn crossing used to retain
	# their old authored banks; those facades could look like solid land.
	for spec:Array in [[3022.,3080.,"Bank_3022"],[3202.,3266.,"Bank_3148"],[4146.,4272.,"Bank_4146"],[4374.,4428.,"Bank_4146"]]:
		if not data.platforms.any(func(p):return p.kind=="floor" and p.x0==spec[0] and p.x1==spec[1]):continue
		var part:=woodland.get_node_or_null(NodePath(spec[2])) as MeshInstance3D
		if part==null or part.mesh==null:continue
		if spec[0]==4374.:
			part=part.duplicate() as MeshInstance3D
			part.name="HawthornFarBank"
			woodland.add_child(part)
		_fit_bank(part,spec[0],spec[1])
	if data.gaps.any(func(g):return g.a==3060. and g.width==122.):
		# The narrow old water panel also painted a false lip across the cut.
		var pool:=woodland.get_node_or_null(^"Pool_3111") as MeshInstance3D
		if pool:pool.hide()

static func install(scenics:Node3D, data:Dictionary)->void:
	var level:int=data.get("id",1)
	if level==2:_extend_water(scenics)
	var woodland:=scenics.get_node_or_null("Woodland")
	if woodland==null or scenics.has_node("TrailSurfaces"):return
	if level<1 or level>5:return
	_clean_woodland(woodland,data,level)
	var replaced:={}
	for i in data.platforms.size():
		var p:Dictionary=data.platforms[i]
		if p.kind!="shelf" or not p.has("prop"):continue
		var part:=woodland.get_node_or_null(NodePath(p.prop)) as MeshInstance3D
		if part==null or part.mesh==null:continue
		# Edge coordinates are generated from the same map row as physics.
		# Float32 vertices at x>10000 can round by .001 logical pixels.
		var span:Vector3=part.get_meta("walk_span",Vector3.INF)
		if span.distance_to(Vector3(p.x0,p.x1,p.y))<.02:
			replaced[i]=true
	# setup() split broad shelves at streaming-cell seams. Remove every slice
	# of each represented shelf before the first visible chunk is baked.
	if replaced.is_empty():return
	if level<=2:_recess_crown(scenics)
	for key in scenics.bins.keys():
		var rows:Array=scenics.bins[key]
		for j in range(rows.size()-1,-1,-1):
			var row:Array=rows[j]
			var bare_mast:bool=level==2 and row[0]=="land" and row[1].type==7 and absf(row[1].x-11040.)<1.
			if bare_mast or _floats(row,data) or (row[0]=="p" and row[4]=="shelf" and replaced.has(row[7])):
				rows.remove_at(j)
		if rows.is_empty():scenics.bins.erase(key)

# The sunken landing puts the old near edge in view. Lengthening a horizontal
# plane alone hits the camera's near clip at 16:9. Fold only the new part down
# and keep sampling the same water in the original projected world coordinates.
static func _extend_water(scenics:Node3D)->void:
	var water:=scenics.get("water") as MeshInstance3D
	if water==null or not (water.mesh is PlaneMesh):return
	var plane:=water.mesh as PlaneMesh
	var mat:=water.get_active_material(0) as ShaderMaterial
	if mat==null or mat.shader==null:return
	const POSITION:="scene=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;"
	if not mat.shader.code.contains(POSITION):return
	var ripple:=Shader.new()
	ripple.code=mat.shader.code.replace(POSITION,POSITION+"""
	// Projection of one unit of vertical drop onto the original water plane.
	scene.z-=VERTEX.y*VIEW_MATRIX[1][1]/max(abs(VIEW_MATRIX[2][1]),0.001);
	""")
	mat.shader=ripple
	# Keep the original quad's vertices and winding. Both faces share their
	# middle edge, one draw and the same animated material/clock.
	var x:=plane.size.x*.5
	var z:=plane.size.y*.5
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([
		Vector3(x,0,z),Vector3(-x,0,z),Vector3(x,0,-z),Vector3(-x,0,-z),
		Vector3(x,-44.,z),Vector3(-x,-44.,z)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,1,3,2,4,5,0,5,1,0])
	var surface:=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface.surface_set_material(0,mat)
	water.mesh=surface

# A single process-free drawing for each real checkpoint. The six chapters
# share the HUD's hexagonal lamp, old bronze ribs and a split stone plinth.
# Keep an amber pilot visible *before* contact; after ignition a tall flame,
# a lit seal and brighter glass distinguish the current respawn even at 1x.
class Waystones:
	const UNIT:=.035
	const INK:=Color("#172026")
	const BRONZE:=Color("#a67a4d")
	const LIGHT:=Color("#f5d38d")
	const STEEL:=Color("#496162")
	var lamps:Array[MeshInstance3D]=[]
	var cold:ArrayMesh
	var hot:ArrayMesh
	var spent:ArrayMesh
	var current:=-1
	var st:SurfaceTool
	var depth:float

	func set_checkpoint(index:int)->void:
		if index==current:return
		# Arrival, backtracking and restored progress all derive from the same
		# live checkpoint index, never sparse external save identifiers.
		current=index
		for i in lamps.size():
			lamps[i].mesh=hot if current==i else (spent if i<current else cold)

	# Convex facets in projected map units, positive Y up. A shallow inset
	# compensates for the orthographic camera pitch; the entire lantern sits
	# behind characters and stays rooted at the sensor's real X,Y.
	func face(col:Color,xy:Array)->void:
		depth+=.004
		st.set_color(col)
		for j in range(2,xy.size()-2,2):
			for k:int in [0,j,j+2]:
				st.add_vertex(Vector3(xy[k]*UNIT,xy[k+1]*UNIT+depth*(1.85/12.),depth))

	func band(col:Color,y:float,r:float,top:float,rt:float)->void:
		face(col,[-r,y,r,y,rt,top,-rt,top])

	func build(lit:bool,material:StandardMaterial3D,banked:=false)->ArrayMesh:
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(material)
		depth=-.39
		# Stepped, chipped granite shoe and a shadow beneath the copper collar.
		band(INK,-.45,8.3,2.4,7.7)
		band(INK,1.8,6.5,10.2,4.4)
		band(STEEL,2.1,5.7,9.6,3.8)
		face(Color("#819088"),[-5.8,2.2,-3.5,2.2,-2.5,9.5,-3.8,9.5])
		face(Color("#31444a"),[2.4,2.1,5.7,2.1,3.8,9.5,2.8,9.5])
		band(Color("#354549"),.2,7.5,2.2,7.)
		face(Color("#a2aa97"),[-7.,2.2,1.6,2.2,2.6,1.52,-7.3,1.52])
		face(INK,[0,1.4,2.36,5.3,0,9.4,-2.36,5.3])
		face(LIGHT if lit or banked else BRONZE,[0,2.9,1.37,5.3,0,7.8,-1.37,5.3])
		# Chalice-shaped lantern: dark socket, hexagonal gold gallery, hood.
		band(INK,8.,4.8,12.8,7.6)
		band(BRONZE,9.,4.7,12.3,6.6)
		band(INK,10.2,4.3,12.9,5.6)
		band(INK,12.3,7.4,23.,7.4)
		band(Color("#f2aa51") if lit else Color("#4b3024"),12.7,5.9,22.4,5.9)
		band(Color("#ffda7b") if lit else Color("#283a3e"),13.,3.9,22.,3.9)
		for side:float in [-1.,1.]:
			face(BRONZE,[side*6.,12.,side*6.8,12.,side*6.8,22.,side*6.,22.])
			face(LIGHT,[side*6.,19.,side*6.8,20.,side*6.8,22.,side*6.,22.])
			face(INK,[side*3.7,12.,side*4.4,12.,side*4.4,22.4,side*3.7,22.4])
		band(LIGHT,11.64,6.4,12.42,6.8)
		# Two asymmetric tongues light up, not a floating pickup or a flame trap.
		if lit:
			face(Color("#fffbd5"),[-2.8,16.,.5,21.8,1.2,17.,.2,13.,-2.,13.5])
			face(Color("#fffbd5"),[0,13.,3.,18.,2.5,14.,1.1,13.])
		elif banked:
			face(Color("#cca064"),[-2.8,13.,0,14.4,2.8,13.])
		else:
			face(Color("#edac55"),[-2.3,15.,.4,19.9,2.3,15.6,1.1,13.5,-1.4,13.5])
			face(Color("#fff1ab"),[-1.2,14.,.4,17.3,1.,14.])
		# A peaked roof with a brass boss. No flat ledge that reads as a shelf.
		band(INK,21.55,9.1,23.,9.1)
		band(INK,22.8,9.1,27.35,1.4)
		band(STEEL,23.,7.3,26.5,1.3)
		face(Color("#9fa997"),[-7.3,23.,-3.3,23.,0,26.5,-1.3,26.5])
		face(Color("#314249"),[3.3,23.,7.3,23.,1.3,26.5,0,26.5])
		band(LIGHT if lit else BRONZE,22.,8.5,22.7,8.5)
		face(INK,[-1.8,27.,0,29.8,1.8,27.,0,24.9])
		face(LIGHT,[0,28.7,1.,27.,0,26.,-1.,27.])
		var result:=st.commit()
		st=null
		return result

static func install_waystones(scenics:Node3D,data:Dictionary)->Waystones:
	# Retire only the former decorative checkpoint row before the first
	# streaming bake. Signs, triggers, movement and save IDs are untouched.
	if int(data.get("id",1))<6:
		for key in scenics.bins.keys():
			var rows:Array=scenics.bins[key]
			for j in range(rows.size()-1,-1,-1):
				if rows[j][0]=="c":rows.remove_at(j)
			if rows.is_empty():scenics.bins.erase(key)
	if data.checks.is_empty():return null
	var rig:=Waystones.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	rig.cold=rig.build(false,mat)
	rig.hot=rig.build(true,mat)
	if data.checks.size()>1:rig.spent=rig.build(false,mat,true)
	for c:Dictionary in data.checks:
		var lamp:=MeshInstance3D.new()
		lamp.name="Waystone%d"%rig.lamps.size()
		lamp.mesh=rig.cold
		lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.position=Vector3(c.x*Waystones.UNIT,-c.y*Waystones.UNIT,0.)
		scenics.add_child(lamp)
		rig.lamps.append(lamp)
	return rig
