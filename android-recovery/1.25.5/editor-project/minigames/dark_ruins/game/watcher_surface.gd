extends Node3D
## Hand-cut cel-shaded paving. No images, UVs, canvas effects or run-time shaders.
## Visual mesh only. The route owns every landing and every moving support.
const MAP = preload("res://minigames/dark_ruins/game/map_watcher.gd")
const U := .035
const TILT := 1.85 / 12.
const BUCKET := 296.
const INK := Color("#111820")
const DARK := Color("#202530")
const FOG := Color("#435059")
const COPPER := Color("#95724d")
const GOLD := Color("#d3ac70")
const WOOD := Color("#79594a")
const PLANK := Color("#4a3939")
const STEEL := Color("#404d57")
const CUT := Color("#677070")
const ROCK := Color("#323e48")
const MOSS := Color("#515e4b")
const LEAF := Color("#82744c")
const TOPS := [Color("#768885"),Color("#788a90"),Color("#879183"),Color("#998981"),Color("#93715a"),Color("#858b7f"),Color("#87969a")]
const BASES := [Color("#35414c"),Color("#30404c"),Color("#2d4549"),Color("#443e47"),Color("#473636"),Color("#293841"),Color("#303942")]
var _mat := StandardMaterial3D.new()
var _vertices := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _bearings: Dictionary = {}
var _pieces: Dictionary = {}
var _active: Dictionary = {}
var _beams: Array[Dictionary] = []
var _focus := -100000
var _eaves: Dictionary = {}
var _landings:Dictionary = {}
var _channels:Dictionary = {}
var _water_edges:Dictionary = {}
var _fittings:Dictionary = {}
var _arcades:Dictionary = {}
var _arcade_styles:Dictionary = {}
var _spike_beds:Dictionary = {}
var _bridge_edges:Dictionary = {}
var _source := RandomNumberGenerator.new()

func setup(data:Dictionary) -> void:
	if not _pieces.is_empty():return
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Upper paths are held up by real rear bents. These are part of the
	# static mesh; they do not add a single collision body or draw call.
	for gap:Dictionary in data.gaps:
		if gap.has("waterline"):
			# Bin true gaps, not the stone floor in front of water. Keep
			# clipped fills in every touched chunk, even one with no piers.
			var lo:=float(gap.x)
			var hi:=lo+float(gap.width)
			# Keep real bank ends separate from internal mesh joins.
			_water_edges[lo]=float(gap.waterline)
			_water_edges[hi]=float(gap.waterline)
			while lo<hi-.0001:
				var k:=floori(lo/BUCKET)
				var end:=minf(hi,float(k+1)*BUCKET)
				if not _channels.has(k):_channels[k]=[]
				if not _pieces.has(k):_pieces[k]=[]
				_channels[k].append(Vector3(lo,end,float(gap.waterline)))
				lo=end
		elif MAP.DISTRICTS[4]<=gap.x and gap.x<MAP.DISTRICTS[5]:
			_bridge_edges[float(gap.x)]=true
			_bridge_edges[float(gap.x)+float(gap.width)]=true
	# Waystones share the forest render path. Only gate sockets are baked here.
	for door:Dictionary in data.get("doors",[]):
		_register_fitting(door.crank_x,door.y)
	# Batch each bed exactly once, including those astride a paving seam.
	for s:Dictionary in data.hazards:
		var k:=floori((float(s.x0)+float(s.x1))*.5/BUCKET)
		if not _spike_beds.has(k):_spike_beds[k]=[]
		_spike_beds[k].append(Vector3(s.x0,s.y,float(s.x1)-float(s.x0)))
	for i in range(data.platforms.size()):
		var tile:Dictionary = data.platforms[i]
		if tile.kind == "rescue":continue
		var a := float(tile.x0)
		var b := float(tile.x1)
		var y := float(tile.y)
		if tile.has("fitting"):
			var k:=floori((a+b)*.5/BUCKET)
			if not _pieces.has(k):_pieces[k]=[]
			if not _bearings.has(k):_bearings[k]=[]
			_bearings[k].append(tile)
			_arcades[a]=true
		if tile.kind == "moving" or tile.get("fragile",false):
			# One rigid mesh per moving support. Never cache or mutate its collider.
			_deck(a,b,y,0,true,true)
			if tile.has("fitting"):_carriage(tile)
			var beam := _commit("Beam%d"%i)
			var pack:={"index":i,"mesh":beam,"x":a,"y":y}
			if tile.get("fitting","")=="wheel":
				_mill_wheel(float(tile.amp)+4.)
				var rotor:=_commit("Rotor%d"%i)
				rotor.position=Vector3((a+b)*.5*U,-(y+12.)*U,0.)
				pack.rotor=rotor
			if tile.get("fitting","") in ["scale","censer"] and tile.vertical:
				# Both ropes use the real carriage elevation, and share one mesh.
				var half_span:=(b-a)*.23*U
				for side:float in [-1.,1.]:
					var sx:=side*half_span
					_quad(Vector3(sx-.025,0.,0.),Vector3(sx+.025,0.,0.),Vector3(sx+.025,1.,0.),Vector3(sx-.025,1.,0.),OAK_L)
				var cables:=_commit("Suspension%d"%i)
				cables.hide()
				pack.cables=cables
				pack.cable_top=y-44.
			_beams.append(pack)
			continue
		if a == MAP.DISTRICTS[0] and tile.kind == "floor": a = -310.
		var district := 0
		while district < 6 and a >= MAP.DISTRICTS[district+1]:district += 1
		# Mark only the lower town galleries for a course of blue roof tiles.
		if tile.kind=="shelf" and tile.has("foot"):
			if tile.has("arcade"):
				_arcades[a]=true
				_arcade_styles[a]=str(tile.arcade)
			_landings[a]=[float(tile.foot),district,int(tile.get("branch",0))]
		if tile.kind=="shelf" and district==0:
			var mid := (a+b)*.5
			for f:Dictionary in data.platforms:
				if f.kind=="floor" and mid>=f.x0 and mid<f.x1 and float(f.y)-y<55.:
					_eaves[a]=true
					break
		# Clip the artwork, not the terrain, at fixed world-space boundaries.
		var x := a
		while x < b - .0001:
			var k := floori(x/BUCKET)
			var end := minf(b, float(k+1)*BUCKET)
			if not _pieces.has(k):_pieces[k] = []
			_pieces[k].append([x,end,y,district,tile.kind == "shelf",a,b])
			x = end
	paint(data.start.x,data.platforms)

func paint(x:float,tiles:Array,clock:int=0) -> void:
	var k := floori(x/BUCKET)
	if k != _focus:
		_focus = k
		# Two spare buckets either way: build well before the camera gets here.
		for i in _active.keys():
			if absi(i-k) > 2:
				_active[i].hide()
				_active[i].queue_free()
				_active.erase(i)
		for i in range(k-2,k+3):
			if _active.has(i) or not _pieces.has(i):continue
			for part:Array in _pieces[i]:
				_deck(part[0],part[1],part[2],part[3],part[4],false,part[5],part[6])
			for pool:Vector3 in _channels.get(i,[]):_millrace(pool.x,pool.y,pool.z,-1.07)
			for fit:Dictionary in _bearings.get(i,[]):_fitting_fixed(fit)
			for bed:Vector3 in _spike_beds.get(i,[]):_spikes(bed.x,bed.y,bed.z)
			for item:Vector2 in _fittings.get(i,[]):
				_winch(item.x,item.y)
			_active[i] = _commit("Street%d"%i)
	for b:Dictionary in _beams:
		var n:MeshInstance3D = b.mesh
		n.visible = absf(x-float(b.x)) < 400.
		if b.has("rotor"):b.rotor.visible=n.visible
		if b.has("cables"):b.cables.visible=n.visible
		if n.visible and b.index < tiles.size():
			var t:Dictionary = tiles[b.index]
			var shake:=0.
			if t.has("crack_tick"):
				var age:=clock-int(t.crack_tick)
				if age>0 and age<29:
					shake=sin(age*1.94)*.65
				elif age>=29 and age<175:
					n.hide()
			if b.has("rotor"):
				b.rotor.rotation.z=-TAU*float(clock)/float(t.period)-float(t.phase)
			n.position = Vector3((float(t.x0)-float(b.x)+shake)*U,(float(b.y)-float(t.y))*U,0.)
			if b.has("cables"):
				var bottom:=float(t.y)+1.
				var top:=float(b.cable_top)
				b.cables.position=_p((float(t.x0)+float(t.x1))*.5,bottom,-.70)
				b.cables.scale.y=maxf(.001,(bottom-top)*U)

func _commit(label:String) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _vertices
	a[Mesh.ARRAY_COLOR] = _colors
	a[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.name = label
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = _mat
	add_child(n)
	_vertices = PackedVector3Array()
	_colors = PackedColorArray()
	_indices = PackedInt32Array()
	return n

# Points are in projected game pixels. The camera has a fixed pitch in main.gd.
# A deck's top runs from z=-.82 to z=.33, with its contact plane at exactly t.y.
func _p(x:float,y:float,z:float) -> Vector3:
	return Vector3(x*U,-y*U+z*TILT,z)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color) -> void:
	var i:=_vertices.size()
	_vertices.append(a); _vertices.append(b); _vertices.append(c); _vertices.append(d)
	_colors.append(col); _colors.append(col); _colors.append(col); _colors.append(col)
	_indices.append(i); _indices.append(i+1); _indices.append(i+2)
	_indices.append(i); _indices.append(i+2); _indices.append(i+3)

func _tri(z:float,col:Color,x0:float,y0:float,x1:float,y1:float,x2:float,y2:float) -> void:
	var i:=_vertices.size()
	_vertices.append(_p(x0,y0,z)); _vertices.append(_p(x1,y1,z)); _vertices.append(_p(x2,y2,z))
	_colors.append(col); _colors.append(col); _colors.append(col)
	_indices.append(i); _indices.append(i+1); _indices.append(i+2)

# Paint in the plane of the board, NOT in front of the actor's feet. Match
# the existing camera slope, with a small normal offset to avoid z-fighting.
func _mark(y:float,col:Color,x0:float,y0:float,x1:float,y1:float,x2:float,y2:float) -> void:
	var i:=_vertices.size()
	_vertices.append(_p(x0,y0,(y0-y)*U/TILT+.012))
	_vertices.append(_p(x1,y1,(y1-y)*U/TILT+.012))
	_vertices.append(_p(x2,y2,(y2-y)*U/TILT+.012))
	_colors.append(col); _colors.append(col); _colors.append(col)
	_indices.append(i); _indices.append(i+1); _indices.append(i+2)

func _face(z:float,col:Color,x0:float,y0:float,x1:float,y1:float,x2:float,y2:float,x3:float,y3:float) -> void:
	_quad(_p(x0,y0,z),_p(x1,y1,z),_p(x2,y2,z),_p(x3,y3,z),col)

func _panel(x:float,y:float,w:float,h:float,z:float,col:Color,drift:=0.,taper:=0.) -> void:
	_face(z,col,x,y,x+w,y,x+w+drift-taper,y+h,x+drift+taper,y+h)

func _diamond(x:float,y:float,w:float,h:float,z:float,col:Color) -> void:
	_face(z,col,x-w,y,x,y-h,x+w,y,x,y+h)

func _register_fitting(x:float,y:float)->void:
	var k:=floori(x/BUCKET)
	if not _fittings.has(k):_fittings[k]=[]
	_fittings[k].append(Vector2(x,y))

# A half-wheel and a cast iron foot under the handle. The lever rotates
# about its centre, not its end; keep its two tips and the state light clear.
func _winch(x:float,y:float)->void:
	var axle:=y-23.-.72*TILT/U
	_panel(x-5.8,axle,11.6,y-axle+1.,-1.08,INK,0.,-4.8)
	_panel(x-4.8,axle,9.6,y-axle,-1.06,STEEL,0.,-3.7)
	_panel(x-3.6,axle,6.1,y-axle,-1.045,DARK,0.,-2.5)
	for side:float in [-1.,1.]:
		_panel(x+side*4.-.63,axle,1.26,22.,-1.02,CUT,side*3.31)
		_diamond(x+side*8.3,y-4.,1.12,1.25,-.398,COPPER)
	var prev:=Vector2.LEFT
	for i in range(1,13):
		var q:=Vector2.from_angle(PI+PI*i/12.)
		var a:=Vector2(x,axle)
		var p0:=a+prev*14.4;var p1:=a+q*14.4
		var p2:=a+q*10.9;var p3:=a+prev*10.9
		_face(-.98,INK,p0.x,p0.y,p1.x,p1.y,p2.x,p2.y,p3.x,p3.y)
		var k:=p0.lerp(p1,.1)
		_face(-.96,COPPER if i%3 else CUT,k.x,k.y,p1.x,p1.y,p2.x,p2.y,p3.x,p3.y)
		_tri(-.95,GOLD,k.x,k.y,p1.x,p1.y,p3.x,p3.y)
		prev=q
	_panel(x-13.,y-5.8,26.,7.,-.45,INK,0.,-1.22)
	_panel(x-11.4,y-4.9,22.8,4.9,-.44,ROCK,0.,-1.)
	_panel(x-11.4,y-5.,22.8,1.26,-.43,CUT)
	_diamond(x,axle,7.43,8.03,-.531,INK)
	_diamond(x,axle,6.27,6.97,-.514,COPPER)
	_diamond(x,axle,4.76,5.27,-.503,DARK)
	# Two collars sit either side of the lit diamond, never covering it.
	for side:float in [-1.,1.]:
		_diamond(x+side*5.9,axle,1.42,1.62,-.435,STEEL)
		_diamond(x+side*5.9,axle-.05,.64,.97,-.425,GOLD)

# The socket is let into the walkable top, not the vertical stone face.
# _p compensates camera pitch so the middle point meets the 8.1 high hurt line.
func _spikes(left:float,y:float,width:float)->void:
	var pitch:=width/3.
	_panel(left+.52,y-1.65,width-1.04,2.8,.31,INK,0.,-.52)
	_panel(left+.74,y-1.31,width-1.48,.42,.32,STEEL)
	for j in range(3):
		var x:=left+(float(j)+.5)*pitch
		var apex:=x+(float(j)-1.)*.07*pitch
		var tip:=y-(8.1 if j==1 else 7.57)
		var edge:=pitch*.5
		var seam:=x+pitch*.044
		# One cool bevel facing the sky, one blue-black return and a short
		# nick of light. Leave dark notches between the three teeth.
		_tri(.33,INK,x-edge,y+.15,apex,tip,x+edge,y+.15)
		_tri(.34,Color("#45586c"),x-edge+.51,y,apex,tip+.82,x+edge-.51,y)
		_tri(.35,Color("#9abac5"),x-edge+.51,y,apex,tip+.82,seam,y)
		_tri(.36,Color("#e2edeb"),x-edge*.54,y-2.33,apex,tip+.82,seam-.39,tip+2.87+float(j)*.38)
		_tri(.37,Color("#627c8c"),x-edge+.51,y,seam,y-2.46,seam,y)
		_tri(.38,ROCK,seam,y-2.46,x+edge-.51,y,seam,y)
		_panel(x-edge+.42,y-.17,pitch-.84,.86,.39,Color("#693f35"))
		_panel(x-edge+.42,y-.17,pitch*.43,.38,.4,Color("#a56b4c"))

func _deck(a:float,b:float,y:float,d:int,shelf:bool,moving:bool,left:=0.,right:=0.) -> void:
	if moving:
		left=a; right=b
	var roof:=shelf and not moving and _eaves.has(left)
	var wood:=moving or d==4 or (shelf and d in [0,1,3])
	var z:=.88 if moving else (.81 if d>=5 else .51)
	var h:=5.2 if shelf else (5.9 if d==0 else (7.2 if wood else 7.85))
	# The contact plane goes through exactly (x,-tile.y*U,0). Shape variation
	# affects only the fascia and projected rear edge, never the landing line.
	var back:=-.82
	var front:=.33
	_quad(_p(a,y+back*TILT/U,back-.23),_p(b,y+back*TILT/U,back-.23),_p(b,y+front*TILT/U,front-.23),_p(a,y+front*TILT/U,front-.23),INK)
	_panel(a,y+1.44,b-a,h-1.44,z,INK)
	if not shelf:
		if d==0:_town_bed(a,b,y,left,right)
		elif d==4:_bridge(a,b,y,left,right)
		elif d<5:_wall(a,b,y,d,left,right)
	if not shelf and d==1:
		# The dressed bank stays opaque and distinct from open water.
		# Keep the chapter entrance and exit posts as visual landmarks.
		if a==left and _water_edges.has(a):_quoin(a,y,1.,_water_edges[a])
		if b==right and _water_edges.has(b):_quoin(b,y,-1.,_water_edges[b])
		if a==left and a==MAP.DISTRICTS[1]:_sluice(a,y)
		if b==right and b==MAP.DISTRICTS[2]:_sluice(b,y)
	if shelf and not moving:_props(a,b,y,left,right,wood)
	var seed_id:=absi(roundi(left*109.+y*201.))+2679
	var stride:=8.3 if roof else (18. if wood else (14.5 if d==0 else 22.))
	var count:=maxi(1,roundi((right-left)/stride))
	var pitch:=(right-left)/float(count)
	# Draw each complete stone in one chunk, including any chipped edge which
	# straddles a chunk boundary. The same seed is used when walking back.
	for i in range(maxi(0,floori((a-left)/pitch)-1),mini(count,ceili((b-left)/pitch)+1)):
		var cx:=left+(float(i)+.5)*pitch
		if cx<a or cx>=b:continue
		var x0:=left+float(i)*pitch
		var x1:=x0+pitch
		if i>0:x0+=sin(float(i)*2.193+left)*pitch*.196
		if i<count-1:x1+=sin(float(i+1)*2.193+left)*pitch*.196
		_source.seed=seed_id+i*1103
		var f0:=x0+.34
		var f1:=x1-.24
		var tone:Color=TOPS[d]
		if wood:tone=Color("#9e795b") if moving else Color("#906f59")
		if roof:tone=Color("#537184")
		var top:Color=[tone,tone.darkened(.155),tone.darkened(.075),tone][int(_source.randi()%4)]
		var lean:=.0 if i==0 else .78
		var skew:=.0 if i==count-1 else .78
		var back_y:=y-3.04+_source.randf_range(-.23,.35)
		_quad(_p(f0+lean,back_y,(back_y-y)*U/TILT),_p(f1+skew,back_y,(back_y-y)*U/TILT),_p(f1,y+1.52,1.52*U/TILT),_p(f0,y+1.52,1.52*U/TILT),top)
		if wood:_timber(f0,f1,y,h,z,top,roof)
		else:_flag(f0,f1,y,h,z,top)
		if not shelf and i>0 and i<count-1 and d<4 and _source.randf()<.06:
			_sprig(cx,y-2.7,-.66,d)
	if shelf and not moving and d==0:
		if a==left:_roof_chalk(a,1.,y,z)
		if b==right:_roof_chalk(b,-1.,y,z)
	if moving:
		for x:float in [left+2.,right-5.5]:_band(x,y,z,true)
		# Counterweight under the moving ferry, never a new landing.
		var mid:=(left+right)*.5
		_panel(mid-9.,y+4.67,18.,3.92,z+.023,INK,0.,3.)
		_panel(mid-7.3,y+5.1,14.6,2.76,z+.039,STEEL,0.,2.5)
		_diamond(mid,y+6.3,3.1,2.6,z+.063,INK)
		_diamond(mid,y+6.3,2.,1.53,z+.081,GOLD)
	elif d in [2,5,6]:
		_panel(a,y+h-1.5,b-a,.56,z+.082,Color("#967e54"))
		if a==left:_band(a+1.,y,z,false)
		if b==right:_band(b-4.5,y,z,false)

func _flag(l:float,r:float,y:float,h:float,z:float,tone:Color) -> void:
	var w:=r-l
	var f:=y+1.46
	var base:=y+h-.5
	var big:=_source.randf()<.45
	var chip:=_source.randf_range(1.2,3.5) if big else .31
	var offset:=minf(chip,(base-f)*.56)
	var mid:=l+w*_source.randf_range(.24,.72)
	var main:=tone.lerp(ROCK,.59)
	var shadow:=main.lerp(INK,.21)
	var lit:=tone.lightened(.20)
	# Five broad facets, cut on opposite diagonals. The top rim is deliberately
	# broken in places; the dark rear contour always reads against the scenery.
	_face(z+.015,main,l,f,r,f,r-.34,base-.4,l+.18,base)
	_face(z+.026,shadow,l+.1,base-.67,mid,base-.8,r,f+1.18,r-.21,base-.05)
	_tri(z+.03,tone.lerp(ROCK,.32),l,f,l+minf(w*.37,4.),f,l,f+1.47)
	# Thin, matte wear on the actual stones, never a bright rim on scenery.
	_face(z+.034,lit,l,f,r-minf(.58,chip),f,r-.68,f+.52,l,f+.75)
	_tri(z+.038,INK,r-chip,f-.015,r+.13,f-.015,r,f+offset)
	_tri(z+.039,shadow,r-chip-.7,f+.05,r-chip,f,r,f+offset+.43)
	# A hand-inked hairline or tiny gap, never a grain/noise texture.
	if w>12. and _source.randf()<.32:
		_tri(z+.045,INK,mid,f+.28,mid+.75,f+.26,mid-1.44,f+1.9)
		_tri(z+.046,INK,mid-1.48,f+1.9,mid-.92,f+1.62,mid-.61,base)
	if w>8. and _source.randf()<.23:
		_mark(y,tone.darkened(.24),l+.78,y-2.74,l+w*.67,y-2.53,l+1.85,y-.32)
	if w>12. and _source.randf()<.19:
		_mark(y,tone.lightened(.12),mid-2.,y+.75,mid+2.,y+.53,mid+.04,y+.07)

func _timber(l:float,r:float,y:float,h:float,z:float,tone:Color,roof:bool) -> void:
	var f:=y+1.46
	var under:=y+h-.5
	var w:=r-l
	if roof:
		# Overlapping cut slate shingles with a recessed wooden soffit.
		var end_y:=under-_source.randf_range(.25,.78)
		_face(z+.013,Color("#344859"),l,f,r,f,r-.65,end_y,l+.58,end_y)
		_tri(z+.02,Color("#253242"),l,f,r-.64,end_y,l+.56,end_y)
		_face(z+.023,Color("#8197a1"),l+.27,f,r-.26,f,r-.31,f+.56,l+.88,f+.28)
		_mark(y,tone.lightened(.13),l+.87,y-2.57,l+2.2,y-2.59,l+.4,y+1.2)
		_panel(l,under-.18,w,.31,z+.03,PLANK)
	else:
		var light:=tone.lerp(Color("#d6b17c"),.41)
		_face(z+.013,PLANK,l,f,r,f,r-.09,under-.38,l+.12,under)
		_face(z+.026,tone.lerp(PLANK,.57),l,f,r,f,r-.65,f+.84,l,f+1.64)
		_face(z+.031,light,l,f,r-.46,f,r-.75,f+.56,l,f+.34)
		_mark(y,tone.darkened(.26),r-.43,y+.94,r-1.7,y-1.89,r-w*.61,y-2.25)
		if w>9. and _source.randf()<.76:
			_tri(z+.036,INK,l+1.1,f+1.12,l+w*.76,f+1.3,l+w*.45,f+1.64)
			_mark(y,tone.darkened(.4),l+1.2,y+.05,l+5.,y+.33,l+1.6,y+.53)
		if w>10. and _source.randf()<.52:
			_diamond(l+2.33,f+1.26,.88,.72,z+.04,INK)
			_diamond(l+2.23,f+1.15,.43,.38,z+.05,COPPER)

func _band(x:float,y:float,z:float,gilded:bool) -> void:
	var tint:=GOLD if gilded else COPPER
	_quad(_p(x+.4,y-3.4,-.736),_p(x+3.6,y-3.4,-.736),_p(x+3.2,y+1.5,.4),_p(x,y+1.5,.4),tint)
	_panel(x-.18,y+1.52,3.53,3.88,z+.066,INK,0.,.36)
	_panel(x+.18,y+1.61,2.8,3.22,z+.079,tint.darkened(.17),0.,.32)
	_panel(x+.33,y+1.6,2.34,.63,z+.093,tint.lightened(.18))
	_diamond(x+1.6,y+3.22,.83,.91,z+.103,DARK)
	_diamond(x+1.41,y+3.01,.37,.41,z+.112,tint)

func _props(a:float,b:float,y:float,left:float,right:float,wood:bool) -> void:
	var size:=right-left
	var count:=maxi(1,ceili(size/94.))
	var seat:Array=_landings.get(left,[])
	# The real roof has its own supports, not another set of freestanding
	# piers through its central opening. Brass ends match the route knots.
	if _arcades.has(left):
		# The base ascent artist handles the old arcade tags. These new
		# fixtures are built here from the exact shelf footprint, not as
		# a separate backdrop with its own unrelated roof.
		if a==left:
			match str(_arcade_styles.get(left,"")):
				"west_bell":_bell_arcade(left,right,y)
				"choir":_choir_loft(left,right,y)
		if left+6.5>=a and left+6.5<b:_brass_knot(left+6.5,y,true)
		if right-6.5>=a and right-6.5<b:_brass_knot(right-6.5,y,false)
		return
	if not seat.is_empty() and int(seat[2])!=0:
		var begin:=int(seat[2])>0
		var post:=left+6.5 if begin else right-6.5
		if post>=a and post<b:_brass_knot(post,y,begin)
		if begin and size>=139. and right-6.5>=a and right-6.5<b:
			_brass_knot(right-6.5,y,false)
	for i in range(count):
		var x:=left+size*(float(i)+.5)/float(count)
		if x<a or x>=b:continue
		if not seat.is_empty():
			var zone:=int(seat[1])
			if zone<2 or ((i+count)%2==1 and zone<=4):
				_rear_pier(x,y,float(seat[0]),zone)
		var col:=PLANK if wood else STEEL
		var h:=10.+sin(left+i)*2.7
		_panel(x-2.,y+4.6,4.,h,-.79,INK,.0,.42)
		_panel(x-1.33,y+4.66,1.95,h-.75,-.76,col)
		for s:float in [-1.,1.]:
			var sx:=x+s*minf(h+1.5,size*.23)
			var ofs:=x-sx+s*1.12
			_panel(sx-1.66,y+4.8,3.32,h-1.,-.69,INK,ofs)
			_panel(sx-1.08,y+4.71,2.16,h-1.71,-.65,col.lightened(.047),ofs)
		_panel(x-4.1,y+4.12,8.2,2.86,-.5,INK,0.,.84)
		_panel(x-3.48,y+4.68,6.96,1.63,-.47,col,0.,.62)
		_diamond(x,y+5.78,1.22,1.06,-.45,COPPER if not wood else WOOD)

# Cut away behind the actor's plane: an ink-dark tenon directly meets the
# existing Y-shaped brace, then a faceted shaft widens into a dressed footing.
# West gate's broken belfry. The blue tiles of _deck are its actual
# walkable lintel. Two masonry piers and an old bronze bell carry the
# silhouette over the lane; the bell hangs clear of the collision plane.
func _bell_arcade(a:float,b:float,y:float)->void:
	var cx:=(a+b)*.5
	var w:=b-a
	_panel(a+1.,y+4.,w-2.,7.,-1.02,ROCK)
	_panel(a+1.,y+6.,w-2.,1.3,-.99,EDGE_L)
	for side:float in [-1.,1.]:
		var p:=cx+side*(w*.5-8.)
		_old_post(p,y+7.,39.,10.5,true)
		_panel(p-8.,y+40.,16.,6.,-.96,QUOIN)
		_rail(p,y+20.,p-side*14.,y+7.,2.8,-.93,ROCK)
		_rail(p,y+20.,p-side*14.,y+7.,.8,-.92,EDGE_L)
	# A shallow segmental arch is joined to both sides of the existing
	# playable lintel. Its recessed alley is visible through the opening.
	var radius:=w*.5-12.
	for i in 15:
		var u:=PI*(float(i)+.035)/15.
		var v:=PI*(float(i)+.965)/15.
		var tone:=QUOIN.lerp(STONE_L,.26 if i%3 else .56)
		if i==7:tone=Color("#94785a")
		_face(-.98,tone,cx+radius*cos(u),y+30.-24.*sin(u),cx+radius*cos(v),y+30.-24.*sin(v),cx+(radius-5.)*cos(v),y+30.-18.5*sin(v),cx+(radius-5.)*cos(u),y+30.-18.5*sin(u))
	for side:float in [-1.,1.]:
		var x:=cx+side*(radius-2.)
		_panel(x-3.,y+29.,6.,16.,-.985,ROCK)
		_panel(x-4.,y+28.,8.,2.2,-.97,STONE_L)
		_panel(x-3.,y+30.,1.1,14.,-.97,QUOIN)
	_panel(cx-17.,y+9.,34.,2.5,-.91,OAK_L)
	_rail(cx,y+11.,cx,y+16.,2.1,-.86,GILT)
	_face(-.85,VERDIGRIS,cx-8.,y+15.,cx+8.,y+15.,cx+14.,y+33.,cx-14.,y+33.)
	_face(-.83,GILT,cx-6.,y+16.,cx-4.,y+16.,cx-8.,y+31.,cx-11.,y+31.)
	_face(-.84,Color("#244345"),cx+3.,y+15.,cx+8.,y+15.,cx+14.,y+33.,cx+4.,y+33.)
	_panel(cx-8.5,y+15.,17.,1.1,-.81,GILT)
	_panel(cx-12.5,y+29.,25.,.7,-.81,Color("#826947"))
	_panel(cx-16.,y+32.,32.,3.,-.82,OXIDE)
	_panel(cx-16.,y+32.,32.,.75,-.80,GILT)
	_rail(cx,y+34.,cx,y+39.,1.,-.79,IRON_SHADE)
	_diamond(cx,y+40.,2.8,3.5,-.78,GILT)

# Choir loft is an optional playable line above the patrol. Alternating
# timber bents support the continuous floor; grouped organ pipes and
# dark stalls distinguish this building from the ordinary stone road.
func _choir_loft(a:float,b:float,y:float)->void:
	var w:=b-a
	_panel(a,y+6.,w,4.,-1.05,QUOIN)
	_panel(a,y+6.,w,.9,-1.01,GILT)
	var n:=maxi(2,ceili(w/43.))
	for i in range(n+1):
		var x:=a+4.+(w-8.)*float(i)/n
		var on_bank:=x<=MAP.CHOIR_TRENCH.x or x>=MAP.CHOIR_TRENCH.y
		var reach:=37. if on_bank else 96.
		_old_post(x,y+9.,reach,5.,true)
		_panel(x-4.7,y+reach+4.,9.4,5.,-.96,QUOIN)
		if not on_bank:
			# Continue the load path into a stone footing in the cut;
			# these piers stay behind the player, with no unseen steps.
			_panel(x-5.4,y+reach+8.,10.8,22.,-.97,INK)
			_panel(x-4.36,y+reach+8.,7.7,19.,-.93,QUOIN)
			_panel(x-4.36,y+reach+9.,7.7,1.25,-.91,MORTAR)
		var s:=1. if i<n else -1.
		_rail(x,y+25.,x+s*13.,y+9.,1.9,-.94,OAK)
		_rail(x,y+25.,x+s*13.,y+9.,.55,-.93,OAK_L)
	for i in range(n):
		var x:=a+w*(float(i)+.5)/n
		if i%2==0:
			# Pipe screen stops well below the deck and reads as one
			# furniture assembly, not another fake playable platform.
			for j in range(5):
				var h:=28.-absf(float(j)-2.)*5.
				var u:=x+5.*(j-2)
				_panel(u-2.,y+40.-h,4.,h,-.88,IRON_SHADE)
				_panel(u-1.4,y+40.-h,2.6,h,-.86,VERDIGRIS)
				_panel(u-1.4,y+40.-h,2.6,.85,-.84,GILT)
			_panel(x-14.,y+39.,28.,2.8,-.82,OAK)
		else:
			_panel(x-14.,y+28.,28.,4.,-.87,OAK_L)
			_panel(x-14.,y+34.,28.,3.,-.86,OAK)
			for s:float in [-1.,1.]:_panel(x+s*12.-1.,y+33.,2.,13.,-.85,OAK)
		_diamond(x,y+14.,2.,3.3,-.79,WICK)

func _rear_pier(x:float,y:float,floor_y:float,d:int)->void:
	if d==1:
		# _channels is a spatial index of clipped strips, not x -> width.
		for pool:Vector3 in _channels.get(floori(x/BUCKET),[]):
			if x>=pool.x and x<pool.y:
				floor_y=maxf(floor_y,pool.z+13.)
				break
	var stone:=d in [1,2]
	var z:=-1.27
	var w:=4.35 if stone else 3.48
	var tone:Color=[Color("#524446"),Color("#344f5a"),Color("#34484e"),Color("#503e46"),Color("#4e3e3b")][d]
	var edge:=tone.lerp(Color("#b3a384") if not stone else Color("#93b9b6"),.29)
	var shade:=tone.darkened(.32)
	var foot:=floor_y-13.
	var h:=foot-y-4.
	_panel(x-w-.44,y+4.,w*2.+.88,h+6.,z,Color("#1e2b33"))
	_panel(x-w,y+4.,w*2.,h+5.,z+.025,shade)
	_panel(x-w,y+4.,w*1.31,h+5.,z+.038,tone)
	_panel(x-w,y+4.,.62,h-2.,z+.044,edge)
	_tri(z+.058,shade,x-w,y+10.,x+w,y+10.,x+w,y+25.)
	if stone:
		for j in range(1,floori(h/15.)):
			var line:=y+10.+15.*float(j)
			_panel(x-w,line,w*2.,.64,z+.058,shade)
			_panel(x-w,line+.71,w*.93,.35,z+.065,edge)
	else:
		_panel(x-.82,y+8.,.56,h*.65,z+.066,shade,.45)
	for v:float in [y+13.,foot]:
		_panel(x-w-1.1,v,2.*w+2.2,3.33,z+.077,Color("#1a2831"),0.,.29)
		_panel(x-w-.56,v+.47,2.*w+.83,2.04,z+.082,tone)
		_panel(x-w-.56,v+.47,2.*w-.32,.58,z+.088,edge)
		_diamond(x-1.,v+1.47,.76,.77,z+.1,COPPER)
	# On an open truss, stop the foot inside the deck. A long masonry
	# tail would hang visibly beneath the bridge with nothing to bear on.
	_panel(x-w-1.23,foot+2.96,2.*w+2.46,16. if d==4 else 53.,z+.07,Color("#263741"),0.,-1.13)
	_panel(x-w-.9,foot+3.5,w*1.39,15. if d==4 else 20.,z+.086,Color("#41525b"))
	_panel(x-w-2.31,floor_y-5.78,2.*w+4.62,6.75,z+.106,Color("#1f303a"),0.,-.87)
	_panel(x-w-1.95,floor_y-5.14,2.*w+2.81,.88,z+.115,Color("#55606a"))

# A pair of oblique incisions at the ascent / return, not a floating HUD arrow.
func _brass_knot(x:float,y:float,begin:bool)->void:
	var r:=1. if begin else -1.
	for o:float in [-2.48,2.48]:
		var k:=x+o
		_face(.671,INK,k-1.94*r,y+4.75,k+.62*r,y+4.75,k+2.43*r,y+1.59,k-.11*r,y+1.59)
		_face(.688,GOLD,k-1.48*r,y+4.65,k-.06*r,y+4.65,k+1.75*r,y+1.54,k+.25*r,y+1.54)
		_quad(_p(k+.24*r,y+1.52,.366),_p(k+1.76*r,y+1.52,.366),_p(k+1.76*r,y-2.5,-.545),_p(k+.24*r,y-2.5,-.545),COPPER)

# The iron-faced returns mask both ends of the low channel.
func _sluice(x:float,y:float)->void:
	_panel(x-9.3,y+8.,18.6,106.,.88,INK,0.,-1.81)
	_panel(x-8.25,y+8.,16.5,105.,.89,ROCK,0.,-1.55)
	_panel(x-6.5,y+10.,5.8,103.,.91,STEEL,-1.33)
	_panel(x+3.2,y+9.,4.2,105.,.91,DARK,1.4)
	for h:float in [8.,27.,49.,73.]:
		_panel(x-11.,y+h,22.,4.27,.925,INK,0.,.73)
		_panel(x-10.,y+h+.54,20.,2.7,.94,STEEL,0.,.53)
		_panel(x-10.,y+h+.54,20.,.56,.95,CUT)
	_diamond(x,y+19.8,3.84,5.4,.953,DARK)
	_diamond(x,y+19.8,2.03,3.1,.965,COPPER)

# Use the wet rescue line at the front of the channel. Short ripples
# sell depth behind the collision plane, and the dark bed cannot end
# inside a wide or vertically drifting camera, even during a fall.
# Cut granite returns, entirely inside the solid banks. The darker courses
# meet the real water level, even on the high side of the piston lock.
func _quoin(edge:float,y:float,side:float,water:float)->void:
	var head:=y+7.9
	var rows:=maxi(2,roundi((water-head)/9.))
	var pitch:=(water-head)/rows
	var lip:=edge+side*.84
	for j in rows:
		var line:=head+j*pitch
		var w:=6.8 if j%2==0 else 4.4
		var l:=minf(lip,lip+side*w)
		var stone:=Color("#4b5c65").lerp(Color("#243643"),.83*float(j)/rows)
		_panel(l,line,w,pitch-.52,.46,stone)
		_panel(minf(lip,lip+side*.82),line,.82,pitch-.52,.47,stone.darkened(.36))
		_tri(.48,stone.lightened(.13),lip,line,lip+side*w,line,lip+side*.88,line+.78)
	var low:=minf(lip,lip+side*5.6)
	_panel(low,water-2.2,5.6,2.2,.49,Color("#354f52"))
	_panel(low,water,5.6,7.1,.49,Color("#203338"))
	_panel(low,water,5.6,.48,.50,Color("#4f7475"))

func _millrace(a:float,b:float,top:float,z:float)->void:
	_panel(a,top,b-a,216.,z,Color("#152832"))
	_panel(a,top,b-a,21.65,z+.012,Color("#1c353f"))
	_panel(a,top+.37,b-a,3.26,z+.015,Color("#34535d"))
	_panel(a,top+4.32,b-a,6.3,z+.015,Color("#25454e"))
	for j in range(5):
		var step:=float(j)*4.2
		var phase:=float(j)*17.84
		for i in range(floori((a+phase)/27.)-1,ceili((b+phase)/27.)+1):
			var center:=(float(i)+.5)*27.-phase
			if center<a or center>=b:continue
			# Reflections start below contact. Keep every facet in its
			# wet interval; a bucket cut must not create a vertical glint.
			var v:=top+step+1.67*sin(float(i)*4.633+phase)
			if j==0:v=top+1.13+.5*sin(float(i)*4.633+phase)
			var w:=minf(minf(center-a,b-center),6.2+4.68*sin(float(i)*11.67+phase))
			if w<.9:continue
			var col:=Color("#669494") if j==0 else (Color("#436b74") if j<3 else Color("#2c4d58"))
			var l:=maxf(a,center-w)
			var r:=minf(b,center+w)
			_face(z+.031,col,l,v,center,v-.33,r,v-.55,center+.3,v+.85)
			if j==0 and i%3!=0:
				_tri(z+.04,Color("#90b2a9"),l,v,r,v-.56,center,v+.31)
			elif j==2 and i%3==1 and center>a+4. and center<b-4.:
				_panel(center-2.4,v+1.,5.3,.63,z+.047,Color("#847659"),-.84,.41)

func _sprig(x:float,y:float,z:float,d:int) -> void:
	var col:=MOSS if d<3 else Color("#855d55")
	var shade:=col.darkened(.29)
	for i in range(4):
		var k:=float(i)-1.5
		var h:=_source.randf_range(1.75,4.7)
		_tri(z+float(i)*.01,shade if i%2 else col,x+k-1.25,y+.74,x+k*2.38,y-h,x+k+1.5,y+.7)
	_tri(z+.055,LEAF,x-2.,y+.2,x-5.5,y-1.7,x-.16,y-.5)
	_tri(z+.06,col.lightened(.17),x+.45,y+.53,x+3.8,y-2.52,x+1.92,y+.53)

func _wall(a:float,b:float,y:float,d:int,left:float,right:float) -> void:
	var wall:Color=BASES[d]
	var z:=.22
	_panel(a,y+6.5,b-a,216. if d==1 else 147.,z,Color("#111a22"))
	# Staggered bonds set into a dark foundation. Color chosen from three
	# values per course rather than procedural gradients or photo textures.
	var rows:=[8.,17.5,29.,42.,57.,76.,101.]
	for row in range(6):
		var y0:float=y+rows[row]
		var y1:float=y+rows[row+1]-.55
		var pitch:= [24.,30.,37.,28.,42.,47.][row] as float
		var offset:=sin(float(row)*1.717+.92)*13.
		var strength:= [1.,.96,.73,.55,.41,.25][row] as float
		var face:=wall.lerp(INK,1.-strength)
		for i in range(floori((a+offset)/pitch)-1,ceili((b+offset)/pitch)+1):
			var x:=float(i)*pitch-offset
			var l:=maxf(left,x+sin(float(i)*3.1+row)*pitch*.19)
			var r:=minf(right,x+pitch+sin(float(i+1)*3.1+row)*pitch*.19)
			if l>=b or r<=a or r-l<1.24:continue
			var mid:=(l+r)*.5
			if mid<a or mid>=b:continue
			_source.seed=absi(i*1103+row*31+roundi(left*17.))
			var tone:Color=[face,face.lerp(INK,.14),face.lerp(INK,.075)][_source.randi()%3]
			var bevel:=minf((r-l)*.18,_source.randf_range(.45,3.45))
			var top:= y0+_source.randf_range(0.,.65)
			_face(z+.008,tone,l+bevel,top,r-.51,top,r-.48,y1,l+.25,y1)
			_tri(z+.017,tone.lerp(INK,.36),l+.26,y1,l+.4,top+bevel,l+bevel,top)
			if row<4 and _source.randf()<.39:
				_tri(z+.021,tone.lerp(INK,.25),l+.28,y1,r-.47,top+3.61,r-.47,y1)
				if _source.randf()<.64:
					_tri(z+.024,tone.lerp(CUT,.21*strength),l+bevel,top,r-2.1,top,l+bevel+.77,top+.79)
	_panel(a,y+7.5,b-a,2.18,z+.03,INK)
	if d==2:
		_panel(a,y+9.6,b-a,7.2,.29,Color("#223a40"))
		_panel(a,y+9.84,b-a,.81,.31,Color("#816e52"))
		_panel(a,y+15.6,b-a,.73,.31,Color("#625944"))
	var pitch:float=[144.,166.,119.,148.][d]
	for i in range(floori(a/pitch)-1,ceili(b/pitch)+1):
		var x:=float(i)*pitch+16.+sin(float(i)*1.78)*pitch*.134
		if x<a or x>=b or x<left+21. or x>right-21.:continue
		if d==1 or (d==0 and i%4==1): _grating(x,y+16.+sin(float(i)*1.36)*2.5,d==1)
		elif d>1 or i%3!=0: _buttress(x,y+7.7,d)
		if d<2 and i%3==0:_ivy(x+11.,y+7.73,i)
	if a==left or b==right:
		if a==left:_panel(left,y+7.8,1.18,58.,.43,INK)
		if b==right:_panel(right-1.18,y+7.8,1.18,58.,.43,INK)

func _ivy(x:float,y:float,id:int) -> void:
	_source.seed=absi(1753+id*71)
	for j in range(3):
		var px:=x-9.+4.8*j
		var h:=_source.randf_range(5.,20.)
		_panel(px,y,.74,h,.64,INK,float(j)-1.)
		for k in range(ceili(h/3.)):
			var side:=1. if k%2==0 else -1.
			var py:=y+float(k)*2.94
			var dx:=3.1*side
			var tone:=MOSS if (k+j)%3==0 else Color("#36483d")
			_tri(.66,INK,px,py,px+dx*1.32,py+.72,px+dx,py+3.72)
			_tri(.68,tone,px,py,px+dx*1.14,py+.93,px+dx,py+3.02)

func _buttress(x:float,y:float,d:int) -> void:
	var tone:Color=BASES[d]
	_panel(x-6.34,y,12.68,74.,.323,INK,.0,1.66)
	_panel(x-5.52,y+.3,11.04,41.,.335,tone,.0,1.55)
	_tri(.348,tone.lerp(INK,.54),x-5.,y+41.,x+5.,y+13.,x+5.,y+41.)
	_panel(x-9.,y,18.,5.34,.359,INK,.0,2.7)
	_panel(x-7.94,y+.76,15.88,3.8,.369,STEEL,.0,2.)
	_panel(x-7.94,y+.77,15.46,.73,.377,CUT)
	_panel(x-6.77,y+8.45,13.54,3.26,.383,INK,.0,.7)
	_panel(x-5.92,y+9.04,11.84,1.57,.397,PLANK if d==0 else COPPER)
	if d>=2:
		_diamond(x,y+14.,6.06,9.8,.412,INK)
		_diamond(x,y+14.,5.26,8.32,.421,COPPER if d==2 else Color("#865655"))
		_diamond(x,y+14.,3.77,6.5,.427,Color("#244347") if d==2 else Color("#502e39"))
		_tri(.435,GOLD if d==2 else Color("#b97561"),x-2.2,y+13.,x+.17,y+9.,x+.44,y+15.)

func _grating(x:float,y:float,canal:bool) -> void:
	var r:=14.5 if canal else 8.2
	var foot:=y+r
	var base:=foot+(28. if canal else 18.)
	_panel(x-r,foot,2.*r,base-foot,.33,INK)
	for j in range(11):
		var a:=float(j)*PI/11.
		var b:=a+PI/11.
		var start:=Vector2(x,foot)
		var va:=Vector2(cos(a),-sin(a))
		var vb:=Vector2(cos(b),-sin(b))
		var inner:=start+va*r
		var other:=start+vb*r
		var extent:=5.7 if j==5 else 3.22
		var u:=inner+va*extent
		var v:=other+vb*extent
		_tri(.33,INK,x,foot,inner.x,inner.y,other.x,other.y)
		_face(.34,INK,u.x,u.y,v.x,v.y,other.x,other.y,inner.x,inner.y)
		var color:Color=[STEEL,ROCK,Color("#394854")][j%3]
		var k:=u.lerp(v,.11)
		var m:=v.lerp(u,.09)
		_face(.35,color,k.x,k.y,m.x,m.y,other.x,other.y,inner.x,inner.y)
		_tri(.36,CUT,k.x,k.y,m.x,m.y,inner.x*.34+k.x*.66,inner.y*.34+k.y*.66)
	for side:float in [-1.,1.]:
		_panel(x+side*(r+1.6)-1.6,foot,3.2,base-foot,.35,ROCK)
	for i in range(-2,3):
		var at:=float(i)*r*.34
		var rise:=sqrt(r*r-at*at)
		_panel(x+at-.58,foot-rise,1.16,rise+base-foot,.382,Color("#2f393d"))
		_panel(x+at-.58,foot-rise,.4,rise+3.,.391,STEEL)
	_panel(x-r-4.,base,2.*r+8.,3.,.397,INK,0.,.84)
	_panel(x-r-3.7,base+.35,2.*r+7.4,1.72,.402,STEEL,0.,.82)

func _bridge(a:float,b:float,y:float,left:float,right:float) -> void:
	_panel(a,y+6.,b-a,7.85,.25,INK)
	_panel(a,y+8.22,b-a,4.04,.27,PLANK)
	_panel(a,y+8.37,b-a,.84,.29,WOOD)
	# Recessed, cold iron returns distinguish the fixed bank from the
	# warm brass on a ferry, even if the far bridge aligns with the gap.
	if a==left and _bridge_edges.has(a):_bridge_end(a,y,1.)
	if b==right and _bridge_edges.has(b):_bridge_end(b,y,-1.)
	var n:=maxi(1,roundi((right-left)/68.))
	var dx:=(right-left)/float(n)
	for i in range(n):
		var x:=left+(float(i)+.5)*dx+sin(i*2.5+left)*dx*.05
		if x<a or x>=b:continue
		_panel(x-3.67,y+12.,7.34,99.,.081,INK,.0,.64)
		_panel(x-2.94,y+12.,4.53,82.,.094,PLANK,.0,.37)
		_panel(x-2.73,y+12.,1.2,56.,.105,WOOD)
		var span:=minf(27.,dx*.38)
		for side:float in [-1.,1.]:
			var drift:=-side*(span-1.2)
			_panel(x+side*span-2.23,y+13.,4.46,span,.147,INK,drift)
			_panel(x+side*span-1.74,y+13.,2.73,span-.9,.161,PLANK,drift)
			_panel(x+side*span-1.68,y+13.,.77,span-2.,.171,WOOD,drift)
		_panel(x-7.,y+12.,14.,4.42,.321,INK,.0,1.49)
		_panel(x-6.12,y+12.52,12.24,2.71,.33,WOOD,.0,1.22)
		_panel(x-2.26,y+5.55,4.52,10.22,.59,INK,.0,.42)
		_panel(x-1.64,y+5.91,3.28,9.36,.61,STEEL,.0,.36)
		_diamond(x,y+9.,1.03,1.03,.64,COPPER)

func _bridge_end(x:float,y:float,side:float)->void:
	var center:=x+side*3.75
	_panel(center-3.75,y+1.5,7.5,16.5,.731,INK,0.,1.06)
	_panel(center-3.12,y+1.64,6.24,14.36,.743,STEEL,0.,.92)
	_panel(center-2.91,y+1.72,5.82,1.26,.751,Color("#a3aa9b"))
	_panel(center-1.94,y+4.,3.88,9.6,.755,DARK,0.,.58)
	for h:float in [5.2,11.3]:
		_diamond(center,y+h,1.17,1.23,.769,COPPER)
		_diamond(center-.22,y+h-.22,.46,.51,.78,GOLD)

# A run of lamp shops meets a shallow, worn kerb. Below it is cut soil with
# a broken seam of slate, never the prison grille or a hanging bridge wall.
func _town_bed(a:float,b:float,y:float,left:float,right:float)->void:
	if left<1615.:
		# Continue the village retaining wall until the first broken block.
		_wall(a,b,y,0,left,right)
		_panel(a,y-4.8,b-a,8.,-1.45,Color("#37484b"))
		_panel(a,y+5.4,b-a,2.5,.28,Color("#253942"))
		_panel(a,y+6.1,b-a,.39,.29,Color("#46545a"))
		return
	var span:=right-left
	var n:=maxi(1,roundi(span/38.))
	var pitch:=span/n
	_panel(a,y+4.9,b-a,153.,.17,Color("#10212c"))
	_panel(a,y+3.,b-a,6.,.24,Color("#21383d"))
	# A thin return behind the walk line ties side streets and alcoves to
	# the doorway thresholds without adding a second playable rim.
	_panel(a,y-4.83,b-a,7.4,-1.45,Color("#37484b"))
	for i in range(maxi(0,floori((a-left)/pitch)-1),mini(n,ceili((b-left)/pitch)+1)):
		var l:=left+pitch*i
		var r:=l+pitch
		if l+pitch*.5<a or l+pitch*.5>=b:continue
		var top:=y+10.
		var m:=l+pitch*(.41+sin(i*17.78+left)*.22)
		var s:=l+pitch*.5
		var u:=top+sin(l*.22)*2.3+1.9
		var v:=top+sin(r*.22)*2.3+1.9
		var low:=y+38.+sin(l*.054)*6.37
		var end:=y+38.+sin(r*.054)*6.37
		var dark:=Color("#142b35")
		var shale:=Color("#1c353d")
		var moss:=Color("#233f3d")
		_face(.20,dark,l,y+7.,r,y+7.,r,end,l,low)
		_face(.208,shale.darkened(.07*posmod(i,3)),l,u,m,top+3.,s,low-1.,l,low)
		_tri(.211,shale,m,top+2.,r,v,s,low-1.)
		if i%3!=1:_tri(.214,dark.darkened(.06),l,low,l+pitch*.17,low*.48+u*.52,m,top)
		_face(.25,moss,l,y+6.,r,y+6.,r,v,l,u)
		_tri(.26,moss.lerp(dark,.23),l,u,m,y+6.3,r,v)
		_tri(.265,moss,m,y+7.,r,v,m+pitch*.16,v+2.65)
		if posmod(roundi(left)+i,9)==1 and pitch>22.:
			_ivy(s,y+5.7,roundi(s))
		if i%3==2:
			_tri(.274,Color("#2c4549"),l+pitch*.07,u+3.1,m,u+2.,l+pitch*.35,u+6.)
			_tri(.28,Color("#213b3c"),s,u+10.,s+pitch*.35,u+5.,s+pitch*.17,u+7.)
		if posmod(roundi(left)+i,5)==0:
			_source.seed=absi(roundi(l*397.))
			_sprig(m,y-3.6,-.84,0)

func _roof_chalk(x:float,dir:float,y:float,z:float)->void:
	for j in 2:
		var s:=x+dir*(1.1+3.2*j)
		_face(z+.14,Color("#ffe5a5"),s,y-.51,s+1.52*dir,y-.51,s+dir*3.,y+3.06,s+dir*1.48,y+3.06)

# The silhouette of the obstruction and its footing are one object. All of the
# static work below is built once into the same 296-unit chunks as the lane.
# The moving car/cage and its runner stay separate, because only the former
# follows the simulation. All coordinates are in game units, positive Y down.
const MORTAR := Color("#202D33")
const QUOIN := Color("#485661")
const STONE_L := Color("#687782")
const EDGE_L := Color("#899493")
const OAK := Color("#3F3430")
const OAK_L := Color("#79604C")
const IRON_SHADE := Color("#343D42")
const GILT := Color("#BB8451")
const WICK := Color("#E4AC62")
const VERDIGRIS := Color("#386365")
const OXIDE := Color("#71453C")

func _rail(ax:float,ay:float,bx:float,by:float,r:float,z:float,c:Color):
	var per:= Vector2(ay-by,bx-ax).normalized()*r
	_face(z,c,ax+per.x,ay+per.y,bx+per.x,by+per.y,bx-per.x,by-per.y,ax-per.x,ay-per.y)

func _rim(cx:float,cy:float,rx:float,ry:float,r:float,z:float,c:Color,n:int=16,start:float=0.0,end:float=TAU):
	var prev:=Vector2(cx+rx*cos(start),cy+ry*sin(start))
	for i in range(1,n+1):
		var a:=lerpf(start,end,float(i)/n)
		var cur:=Vector2(cx+rx*cos(a),cy+ry*sin(a))
		_rail(prev.x,prev.y,cur.x,cur.y,r,z,c)
		prev=cur

func _old_post(x:float,y:float,h:float,w:float,stone:bool=false):
	var shade:=MORTAR if stone else OAK
	var lit:=STONE_L if stone else OAK_L
	_panel(x-w*.5,y,w,h,-1.01,shade)
	_panel(x-w*.36,y,w*.56,h,-.98,shade.lerp(lit,.53))
	_panel(x-w*.35,y,w*.12,h,-.96,lit)
	_panel(x-w*.57,y+3.3,w*1.13,2.8,-.90,IRON_SHADE)
	_panel(x-w*.53,y+3.3,w*.84,.68,-.88,EDGE_L)
	if stone:
		for j in range(13,int(h)-5,10):
			_panel(x-w*.47,y+j,w*.87,1,-.9,shade)
		_panel(x-w*.69,y+h-7,w*1.38,7,-.92,QUOIN)

func _shrine_arch(x:float,y:float,w:float,h:float,bronze:bool):
	var span:=minf(.4*w,30.)
	var rise:=minf(.44*h,.58*span)
	if h<15.: return
	for s in [-1.,1.]:
		_old_post(x+s*(span-1),y+2,h-2,clampf(.17*w,5,10),true)
		if bronze:
			_panel(x+s*(span-1)-1.45,y+4,2.9,h-10,-.79,GILT)
			_panel(x+s*(span-1)-.7,y+7,1.4,h-13,-.75,VERDIGRIS)
	var cy:=y+9+rise
	_rim(x,cy,span-2.,rise,4.,-1.04,MORTAR,12,PI,TAU)
	_rim(x,cy,span-2.,rise,2.7,-.77,GILT if bronze else QUOIN,12,PI,TAU)
	_rim(x,cy,span-4.,rise-2.,.66,-.74,IRON_SHADE if bronze else EDGE_L,12,PI,TAU)
	_panel(x-3.,y+5,6.,6.7,-.71,GILT if bronze else STONE_L)
	_panel(x-1.8,y+6,3.6,.86,-.68,WICK if bronze else EDGE_L)

func _underhouse(x:float,y:float,w:float,h:float):
	# Walkable gutter caps form the only roofline here; no second floor sprite.
	_panel(x,y+2,w,h,-1.03,MORTAR)
	_panel(x+3,y+6,w-6,h-7,-1.0,QUOIN)
	_panel(x+5,y+9,w-8,h-10,-.98,Color("#514c48"))
	var n:=maxi(1,int(w/22.))
	var cell:float=w/n
	for i in n:
		var u:=x+(i+.5)*cell
		var hw:=minf(cell*.32,8)
		_panel(u-hw,y+12,2*hw,h-13,-.93,OAK)
		_panel(u-hw+1,y+13,2*hw-2,h-15,-.91,MORTAR)
		if i==0:
			_panel(u-hw+1.8,y+14,2*hw-3.6,7.6,-.90,OAK_L)
			_panel(u-hw+2.8,y+14.7,hw-3.35,6.3,-.87,WICK)
			_panel(u-hw+1,y+17.6,hw*2.-2,1.,-.84,OAK)
		for s in [-1.,1.]:
			_rail(u+s*(cell*.5-1),y+15,u+s*hw*.44,y+6,1.4,-.80,OAK)
		_panel(u-hw-1.,y+22.,2*hw+2.,1.9,-.79,IRON_SHADE)
		_panel(u-hw-1.,y+22.,2*hw+2.,.65,-.78,EDGE_L)
		_old_post(u-cell*.5+1.,y+5,h-6,3.8)
	_old_post(x+w-1,y+5,h-6,3.8)
	_panel(x-1,y+4,w+2,3.6,-.75,QUOIN)
	for j in range(0,int(w)-3,5):
		_panel(x+j+.5,y+4.5,4,1.8,-.70,STONE_L if j%3 else EDGE_L)

# The framed space below each footing is a pit, not a flat pedestal.
# Let narrow, shadowed piles recede into it. Keep the bright masonry,
# window proportions and stone caps where they are. Batched with the wall.
func _root(x:float,at:float,w:float,wood:bool=false)->void:
	var shade:=PLANK if wood else MORTAR
	var rim:=OAK_L if wood else QUOIN
	_panel(x-w*.5,at-1.,w,155.,-1.056,INK)
	_quad(_p(x-w*.41,at,-1.04),_p(x+w*.31,at,-1.04),_p(x+w*.31,at+88.,-1.04),_p(x-w*.41,at+88.,-1.04),shade)
	_colors[-1]=INK
	_colors[-2]=INK
	_panel(x-w*.56,at-1.,w*1.12,2.1,-.86,IRON_SHADE)
	_panel(x-w*.51,at-.67,w*.76,.56,-.85,rim)

func _fitting_fixed(t:Dictionary):
	var a:=float(t.home_x0)
	var w:=float(t.x1)-float(t.x0)
	var x:=a+w*.5
	var y:=float(t.get("home_y",t.y))
	var role:=String(t.fitting)
	var canal:bool=a>=MAP.DISTRICTS[1] and a<MAP.DISTRICTS[2]
	var h:=maxf(17.,maxf(float(t.bank),float(t.last_bank))+41.-y)
	# A descending organ formerly had 17 units to fit an arch and five
	# reeds, resulting in negative reed lengths and a severed arch.
	if role in ["organ","effigy"]:h=maxf(h,54.)
	var bottom:=y+h
	match role:
		"gable":
			_underhouse(a,y,w,h)
			_root(x,bottom-1.,w*.94)
		"crate":
			var stack:=ceili(h/17.)
			_root(x,y+3.+stack*17.,w*.90,true)
			for j in stack:
				var f:=w-(0. if j==0 else 2.)
				var d:=x-f*.5
				var b:=y+3+j*17
				_panel(d,b,f,17.,-.93,OAK)
				_panel(d+1.8,b+1.8,f-3.6,13.4,-.92,Color("#554237"))
				for k in [1,2,3]:_panel(d+k*f/4,b+2,.72,13.,-.90,OAK)
				for s in [-1.,1.]:
					_rail(x+s*(f*.45-1.),b+2.,x-s*(f*.45-1.),b+15.,.88,-.84,OAK_L)
					_panel(x+s*(f*.5-2)-.87,b,1.74,17,-.82,IRON_SHADE)
					_panel(x+s*(f*.5-2)-.53,b+2.,1.06,1.,-.80,GILT)
		"drain","arch","organ","effigy":
			var bronze:=role in ["effigy","organ"]
			_shrine_arch(x,y,w,h,bronze)
			if not canal:
				for side:float in [-1.,1.]:
					_root(x+side*(minf(.4*w,30.)-1.),bottom,clampf(.17*w,5.,10.)*1.16)
			if role=="organ":
				for i in 5:
					var u:=x+(i-2)*4.8
					var d:=h-12-absf(float(i)-2.)*5
					_panel(u-2.,bottom-d,4,d,-.78,IRON_SHADE)
					_panel(u-1.7,bottom-d,2.4,d,-.76,VERDIGRIS)
					_panel(u-1.4,bottom-d,.6,d,-.73,EDGE_L)
					_panel(u-2,bottom-d+2,4.,1.5,-.72,GILT)
			elif role=="effigy":
				_panel(x-2.,y+9,4.,h-9,-.74,MORTAR)
				for s in [-1.,1.]:
					_tri(-.71,VERDIGRIS,x,y+25,x+s*(w*.31),y+13,x+s*3,y+36)
					_rail(x,y+21,x+s*(w*.31),y+13,.6,-.68,GILT)
				_diamond(x,y+19,3.5,6.,-.65,WICK)
		"pile","plinth":
			_old_post(x,y+2,h,maxf(7,w*.38),role=="plinth")
			if not canal:_root(x,bottom+2.,maxf(7.,w*.38),role=="pile")
			_panel(a+2,y+4,w-4,4.,-.75,QUOIN if role=="plinth" else OAK_L)
			for s in [-1.,1.]:
				_rail(x,y+23,x+s*(w*.41),y+6,1.5,-.72,IRON_SHADE)
				_rail(x,y+22,x+s*(w*.4),y+6,.5,-.71,GILT)
		"cantilever","joint":
			_rail(x-w*.42,y+5,x+w*.42,y+5,1.7,-.87,OAK)
			var hand:=1. if float(t.bank)>float(t.last_bank) else -1.
			_old_post(x+hand*w*.38,y+4,h,6.,role=="cantilever")
			_root(x+hand*w*.38,bottom+4.,6.,role=="joint")
			_rail(x+hand*w*.38,y+30,x-hand*w*.38,y+5,2.3,-.84,IRON_SHADE)
			_rail(x+hand*w*.38,y+29,x-hand*w*.38,y+4,1.,-.8,OAK_L)
			_rail(x,y+5,x+hand*w*.38,y+30,1.1,-.84,GILT)
		"saddle","spar","split","trolley","scale","censer":
			var run:=absf(float(t.get("amp",0))) if role=="trolley" else 0.
			var height:=54. if role=="trolley" else (36. if role=="spar" or role=="split" else 47.)
			var bridge:=role in ["spar","split","saddle"]
			for s in [-1.,1.]:
				var u:float=x+s*(run+w*.5+5.)
				_old_post(u,y-height,h+height,4.,false)
				if not canal:_root(u,bottom,4.,true)
				_rail(u,y-height+16.,u-s*10.,y-height+3.,1.5,-.93,OAK_L)
				if bridge:
					_rail(u,y-height+2.,x+s*(w*.5-3.),y+3,.81,-.77,IRON_SHADE)
					_rail(u-.5,y-height+2.,x+s*(w*.5-3.)-.5,y+3,.31,-.75,GILT)
				if role in ["scale","censer"]:
					_panel(x+s*(w*.40)-.6,y-height+2.,1.2,height+24,-.75,IRON_SHADE)
				_panel(u-2.7,y-height-1,5.4,1.8,-.74,GILT)
			if not bridge:
				_panel(a-run-8.,y-height,w+2*run+16.,3,-.83,OAK)
				_panel(a-run-8.,y-height,w+2*run+16.,.9,-.77,EDGE_L)
		"wheel":
			_old_post(x,y-19,h+19.,7.5)
			_panel(x-5.,y-23.,10.,4.,-.80,OAK_L)
		"piston":
			for s in [-1.,1.]:
				var u:float=x+s*w*.33
				_old_post(u,y-42,h+42,6.7,true)
				_panel(u-1.1,y-39,2.2,h+39.,-.72,IRON_SHADE)
				_panel(u-1.1,y-39,.6,h+39.,-.70,GILT)
				_panel(u-4.,y-43,8,3,-.72,GILT)

func _carriage(t:Dictionary):
	var a:=float(t.x0)
	var w:=float(t.x1)-a
	var x:=a+w*.5
	var y:=float(t.y)
	var role:=String(t.fitting)
	match role:
		"boat":
			# The ferry runs on floats. Moving colliders stay on the dry deck;
			# the submerged hull tracks the same horizontal transform.
			var water:=float(t.get("waterline",float(t.bank)+MAP.CANAL_DROP))
			for side:float in [-1.,1.]:
				var foot:=x+side*w*.28
				_panel(foot-1.8,y+10.,3.6,water-y-11.,-.77,PLANK)
				_panel(foot-1.35,y+10.,.82,water-y-12.,-.75,OAK_L)
				_rail(foot,y+11.,x,water-4.,1.18,-.72,OAK)
				_rail(foot,y+11.,x,water-4.,.35,-.70,OAK_L)
			_panel(a+2.,water-5.,w-4.,6.,-.68,INK,0.,4.)
			_panel(a+3.,water-4.42,w-6.,4.34,-.67,OAK,0.,3.)
			_panel(a+3.,water-4.42,w-6.,.8,-.66,OAK_L)
			_panel(a+4.,water-.52,w-8.,1.55,-.64,Color("#34535d"))
			for side:float in [-1.,1.]:
				_panel(x+side*(w*.41)-4.,water,8.,.58,-.63,Color("#90b2a9"))
			_face(-.65,OAK,a-3.,y+4.,a+w+3.,y+4.,a+w-5.,y+13.,a+5.,y+13.)
			_face(-.61,Color("#654c39"),a,y+6.,a+w,y+6.,a+w-4.,y+10.,a+4.,y+10.)
			_panel(a-2.,y+5,w+4.,1.2,-.58,GILT)
			for s in [-1.,1.]:
				_panel(x+s*w*.38-1.,y+4.,2.,6.7,-.56,IRON_SHADE)
				_panel(x+s*w*.26-3.,y+11.,8.,.65,-.53,EDGE_L)
		"trolley","scale","censer":
			if role=="trolley":
				_panel(x-8.,y-54.,16.,4.,-.73,IRON_SHADE)
				for s in [-1.,1.]:
					_rail(x+s*4,y-52.,x+s*(w*.45),y+3.,.96,-.66,OAK)
					_rim(x+s*5,y-52,2.4,2.4,.73,-.61,GILT,8)
			if role in ["scale","censer"]:
				_panel(x-w*.30,y-1.,w*.60,3.,-.70,IRON_SHADE)
				for side:float in [-1.,1.]:
					_panel(x+side*w*.23-1.,y-2.,2.,3.,-.69,GILT)
			for s in [-1.,1.]:
				_panel(x+s*w*.4-2.,y-2.,4.,10.,-.54,IRON_SHADE)
				_panel(x+s*w*.4-1.4,y-1.,2.8,1.5,-.51,GILT)
				_rail(x+s*w*.38,y+5,x,y+13,1.2,-.55,VERDIGRIS)
			_panel(x-3.,y+8.,6.,7.,-.49,MORTAR)
			_diamond(x,y+12,1.88,2.62,-.47,WICK)
		"wheel","piston":
			_panel(a+3,y+5,w-6,4,-.62,IRON_SHADE)
			for s in [-1.,1.]:
				_panel(x+s*w*.32-3.6,y+1.,7.2,8.,-.53,GILT)
				_panel(x+s*w*.32-2.,y+3.,4.,4.,-.51,OAK)
				_rail(x+s*w*.34,y+8.,x,y+13.,1.3,-.55,OAK)
		"spar","split":
			for j in [-1.,1.]:
				_panel(x+j*w*.32-2.,y+.83,4.,6.5,.92,OXIDE)
				_panel(x+j*w*.32-1.,y+1.,1.3,5.4,.94,GILT)
			_rail(x-1.,y+.2,x+1.9,y+2.8,.85,.96,MORTAR)
			_rail(x+1.9,y+2.8,x-.8,y+5.3,.78,.97,MORTAR)
			_rail(x-.8,y+5.3,x+1.3,y+7.3,.71,.98,MORTAR)

func _mill_wheel(radius:float):
	for j in 10:
		var a:=TAU*float(j)/10
		var p:=Vector2(cos(a),sin(a))*radius
		_rail(0,0,p.x,p.y,1.24,-1.32,OAK)
		_rail(0,0,p.x,p.y,.44,-1.31,OAK_L)
		var s:=Vector2(p.y,-p.x).normalized()*3.
		_rail(p.x-s.x,p.y-s.y,p.x+s.x,p.y+s.y,2.07,-1.28,OAK_L)
	_rim(0,0,radius-3.,radius-3.,1.7,-1.26,OAK,20)
	_rim(0,0,radius-2.,radius-2.,.57,-1.23,GILT,20)
	_rim(0,0,3.3,3.3,2.,-1.19,IRON_SHADE,10)
	_diamond(0,0,2.9,2.9,-1.17,GILT)
