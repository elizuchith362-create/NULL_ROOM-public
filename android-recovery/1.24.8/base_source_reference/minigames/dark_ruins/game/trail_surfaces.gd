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

static func install(scenics:Node3D, data:Dictionary)->void:
	var level:int=data.get("id",1)
	if level==2:_extend_water(scenics)
	var woodland:=scenics.get_node_or_null("Woodland")
	if woodland==null or scenics.has_node("TrailSurfaces"):return
	if level<1 or level>5:return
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
