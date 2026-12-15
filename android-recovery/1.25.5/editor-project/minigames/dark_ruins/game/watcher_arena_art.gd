extends Node3D
## Crown of the Watcher: a sunken oath court and two counterweighted iron grilles.
## Visual only. Coordinates are logical x and apparent height above the fighting lane.
const U := 0.035
const FLOOR := 513.0
const SLOPE := 1.85 / 12.0
const LEFT := 2731.0
const RIGHT := 3019.0
const MID := (LEFT + RIGHT) * 0.5
const INK := Color("#101d22")
const IRON := Color("#25363a")
const PATINA := Color("#415858")
const EDGE := Color("#6c807b")
const COPPER := Color("#8c7450")
const BURNISH := Color("#baa47a")
var drop := 0.0
var east_drop := 1.0
var _grille: MeshInstance3D
var _east: MeshInstance3D
var _mat: StandardMaterial3D
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _rand := RandomNumberGenerator.new()

func setup() -> void:
	if is_instance_valid(_grille):
		return
	_rand.seed = 629141
	set_process(false)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_forecourt()
	_finish("TheBrokenProcession")
	_court_arch()
	_seal()
	_finish("OathRelief")
	for side in [-1.0, 1.0]:
		_gate_house(MID + 144.0 * side, side)
	_finish("IronWinches")
	_gate(LEFT)
	_grille = _finish("ApproachGrille")
	_gate(RIGHT)
	_east = _finish("TowerGrille")
	_masonry(2415.0, 2690.0)
	_finish("ApproachVault")
	_masonry(2690.0, 3110.0)
	_finish("ArenaVault")
	_sync()

# Sample the same fixed simulation tick as the guardian. No wall-clock
# animation can drift during hit-stop, pauses or accelerated practice.
func set_grilles(west: float, east: float) -> void:
	if drop == west and east_drop == east:
		return
	drop = west
	east_drop = east
	_sync()

func _sync() -> void:
	_slide(_grille, drop)
	_slide(_east, east_drop)

func _slide(grate: MeshInstance3D, amount: float) -> void:
	if is_instance_valid(grate):
		grate.visible = amount > 0.0
		grate.position.y = (1.0 - smoothstep(0.0, 1.0, amount)) * 70.0 * U

# One opaque vertex-colour surface per frustum-cullable section. No shadow passes.
func _finish(label: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_COLOR] = _c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, _mat)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = am
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	_v = PackedVector3Array()
	_c = PackedColorArray()
	return part

func _pt(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x * U, (FLOOR + p.y) * U + z * SLOPE, z)

func _face(z: float, col: Color, pts: PackedVector2Array) -> void:
	var a := _pt(pts[0], z)
	for i in range(1, pts.size() - 1):
		_v.append(a)
		_v.append(_pt(pts[i], z))
		_v.append(_pt(pts[i+1], z))
		_c.append(col)
		_c.append(col)
		_c.append(col)

func _band(a: Vector2, b: Vector2, width: float, z: float, col: Color) -> void:
	var r := (b-a).orthogonal().normalized() * (width * 0.5)
	_face(z, col, [a-r, b-r, b+r, a+r])

func _box(x: float, y: float, w: float, h: float, z: float, col: Color) -> void:
	_band(Vector2(x, y), Vector2(x + w, y), h, z, col)

func _gem(p: Vector2, w: float, h: float, z: float, col: Color) -> void:
	_face(z, col, [p+Vector2(0,h),p+Vector2(w,0),p-Vector2(0,h),p-Vector2(w,0)])

func _arc(p: Vector2, r: float, w: float, start: float, angle: float, steps: int, z: float, col: Color) -> void:
	var a := Vector2.from_angle(start)
	for i in range(1, steps+1):
		var b := Vector2.from_angle(start + angle * float(i) / float(steps))
		if r == w:
			_face(z, col, [p+a*r,p+b*r,p])
		else:
			_face(z, col, [p+a*r, p+b*r, p+b*(r-w), p+a*(r-w)])
		a = b

# Asymmetrical abandoned stakes, hanging votive tablets and a sagging chain before the arena.
func _forecourt() -> void:
	var last := Vector2.ZERO
	for row in [[2431.,35.],[2518.,49.],[2610.,63.]]:
		var x: float = row[0]
		var h: float = row[1]
		var top := Vector2(x, h)
		var lean := _rand.randf_range(-5.,5.)
		var foot := Vector2(x + lean, -3.)
		_band(foot, top, 9., -3.9, Color("#203237"))
		_band(foot+Vector2(3.,0), top+Vector2(3.,0), 2., -3.86, Color("#324448"))
		_band(foot-Vector2(4.,0), top-Vector2(4.,0), .7, -3.83, PATINA)
		_box(x-6.,h-3.,12.,3.,-3.8,INK)
		_box(x-6.,h-2.,12.,.9,-3.77,Color("#6a674e"))
		_gem(top+Vector2(0.,3.), 3.5,6.,-3.73,IRON)
		_gem(top+Vector2(0.,3.), 1.2,3.,-3.71,Color("#707963"))
		if last != Vector2.ZERO:
			_chain(last,top-Vector2(0.,6.),14.,-3.4)
		last = top - Vector2(0.,6.)
	for i in range(15):
		var x := 2421.0 + i*18.
		var h := _rand.randf_range(5.,16.)
		_face(-3.1,Color("#17282c"), [Vector2(x,-2.), Vector2(x+18.,-2.),Vector2(x+17.,h),Vector2(x+3.,h+1.)])
		_band(Vector2(x+3.,h+1.),Vector2(x+17.,h),1.6,-3.05,Color("#354642"))
	for x in [2475.,2553.,3060.]:
		_tablet(x, _rand.randf_range(24.,41.), -2.8)

func _tablet(x: float, h: float, z: float) -> void:
	_face(z,INK,[Vector2(x-8,0),Vector2(x+7,0),Vector2(x+7,h-4),Vector2(x+1,h),Vector2(x-6,h-2)])
	_face(z+.03,IRON,[Vector2(x-6,0),Vector2(x+3,0),Vector2(x+4,h-4),Vector2(x,h-1),Vector2(x-5,h-3)])
	_band(Vector2(x-5,h-2),Vector2(x+1,h),.85,z+.05,EDGE)
	_gem(Vector2(x-1,h-8),2.7,3.6,z+.05,Color("#6e6954"))
	_gem(Vector2(x-1,h-8),1.3,2.2,z+.07,INK)
	for j in range(3):
		_box(x-4.,h-14.-j*2.4,6.-j*.7,.82,z+.06,PATINA)
	# Break the symmetry of uninscribed stone with chipped corners and mineral drips.
	_face(z+.081,Color("#1b2e31"),[Vector2(x+1,h*.25),Vector2(x+3,h*.73),Vector2(x+3,0),Vector2(x-3,0)])
	_band(Vector2(x+1,h+0.2),Vector2(x+6,h-3.4),.9,z+.09,PATINA)
	_band(Vector2(x-5,h-4),Vector2(x-5,h*.50),.7,z+.1,Color("#51625d"))
	_face(z+.11,Color("#17272c"),[Vector2(x-6,h*.48),Vector2(x-2,h*.44),Vector2(x-6,h*.40)])

func _chain(a: Vector2, b: Vector2, sag: float, z: float) -> void:
	var n := maxi(5, roundi(a.distance_to(b)/4.2))
	var last := a
	for i in range(1,n+1):
		var t := float(i)/n
		var p := a.lerp(b,t) - Vector2(0.,4.*sag*t*(1.-t))
		var d := (p-last).normalized()
		var l := last - d*.35
		var r := p + d*.35
		_band(l,r,1.25 if i%2 else 2.45,z,INK)
		if not i%2:
			_band(last+d*.5,p-d*.5,.8,z+.02,Color("#384947"))
			_band(l+Vector2(.6,.85),p+Vector2(.1,.85),.46,z+.03,Color("#667267"))
		if i%7 == 3:
			_band(p,p-Vector2(0,4),.7,z+.03,INK)
			_gem(p-Vector2(0.,5.2),1.5,2.6,z+.05,Color("#695c45"))
		last = p

# One open barrel vault joins the two gate piers. The middle of the
# aperture stays clear for the guardian and attack telegraphs. Reuse
# the recessed relief's material, culling bounds and atmospheric tint.
func _court_arch() -> void:
	const N:=28
	var deep:=Color("#172730")
	var stone:=Color("#39484c")
	var trim:=Color("#837655")
	var p:=Vector2(MID,36.)
	for d:float in [-1.,1.]:
		var x:=MID+d*142.
		_box(x-12.,16.,24.,40.,-6.42,deep)
		_box(x-6.,16.,12.,40.,-6.36,stone)
		_box(x-7.,36.,14.,3.2,-6.26,IRON)
		_box(x-9.,34.,18.,1.4,-6.22,trim)
	for j in N:
		var a:=Vector2.from_angle(PI*j/N)
		var b:=Vector2.from_angle(PI*(j+1)/N)
		var reveal:=Vector2(130.,62.)
		var rim:=Vector2(137.,67.)
		var edge:=Vector2(154.,81.)
		var key:=j==N/2 or j==N/2-1
		var face:=stone.lightened(.04*float((j*13)%5)) if not key else trim
		_face(-6.44,deep,[p+a*reveal,p+b*reveal,p+b*edge,p+a*edge])
		var u:=a.lerp(b,.026)
		var v:=b.lerp(a,.026)
		_face(-6.32,face,[p+u*rim,p+v*rim,p+v*edge,p+u*edge])
		_band(p+a*rim,p+b*rim,1.45,-6.18,trim)
		_band(p+a*edge,p+b*edge,1.7,-6.18,deep)

# The buried crown breaks the horizon but never acts as a second gameplay platform.
func _seal() -> void:
	# Sink just the old crown relief. Above the waist, the boss's
	# pose and telegraphs read against the open sky instead of stone.
	var centre := Vector2(MID,-31.)
	_arc(centre,54.,54.,0.,PI,38,-5.4,Color("#243738"))
	for i in range(21):
		var a := PI*i/21.
		var angle := PI/21. - .014
		var r := 54.0 - (4.0 if i in [2,6,14,15] else 0.0)
		var tint := PATINA.lerp(IRON,_rand.randf_range(.41,.92))
		_arc(centre,r,8.,a,angle,3,-5.25,tint)
		_arc(centre,r,1.05,a,angle,3,-5.21,tint.lightened(.096))
		if i%3 == 1:
			_gem(centre + Vector2.from_angle(a+angle*.5)*(r-4.),1.1,1.55,-5.15,Color("#6c664d"))
	_arc(centre,44.,1.2,0.,PI,36,-5.08,Color("#786649"))
	_arc(centre,40.,2.7,0.,PI,36,-5.02,Color("#192b2d"))
	for d in [-1.,1.]:
		var root := Vector2(MID+36.*d,1.)
		var tip := root+Vector2(44.*d,11.)
		_band(root,tip,6.,-5.0,IRON)
		_band(root+Vector2(0.,2.6),tip+Vector2(0.,2.6),1.1,-4.96,Color("#5a6050"))
		for i in range(4):
			var p := root.lerp(tip,.2+i*.22)
			_face(-4.9,Color("#2b3e40"),[p-Vector2(5*d,2),p+Vector2(5*d,3),p+Vector2(7*d,6.+i*1.04)])
			_band(p+Vector2(5*d,3),p+Vector2(7*d,6.+i*1.04),.72,-4.87,PATINA)
		for k in range(3):
			var p := root.lerp(tip,.28+k*.26)
			_gem(p,1.55,2.,-4.8,Color("#625c47"))
	# The inner inscription is buried below the lane.
	for i in range(14):
		var x := LEFT+18.+float(i)*18.
		var h := _rand.randf_range(4.,8.)
		_box(x,h*.5,17.6,h,-3.6,Color("#1d2e31"))
		_box(x,h,17.6,1.5,-3.57,Color("#344946"))
	for d in [-1.,1.]:
		_tablet(MID+d*106.,22.,-3.)
		_tablet(MID+d*91.,17.,-2.9)
	# Atmospheric perspective applies only to OathRelief, not to the
	# gate winches, collision plane or combat VFX, which share no material.
	for i in _c.size():
		_c[i]=_c[i].lerp(Color("#526977"),.49)

func _gate_house(x: float, d: float) -> void:
	var axle := Vector2(x,76.)
	var foot := Vector2(x+19.*d,-2.)
	var peak := Vector2(x+23.*d,91.)
	# Counterweight support deliberately sits OUTSIDE each barrier.
	_band(foot,peak,12.,-2.1,INK)
	_band(foot+Vector2(d*3.,0.),peak+Vector2(d*3.,0.),3.9,-2.05,IRON)
	_band(foot-Vector2(d*5.4,0.),peak-Vector2(d*5.4,0.),.85,-2.01,PATINA)
	_band(foot+Vector2(d*18.,0.),peak-Vector2(0.,20.),6.,-1.99,IRON)
	_band(foot+Vector2(d*15.,0.),peak-Vector2(d*3.,20.),1.,-1.95,PATINA)
	for y in [9.,27.,59.,84.]:
		var p := foot.lerp(peak,y/91.)
		_box(p.x-7.8,p.y,15.6,4.,-1.92,INK)
		_box(p.x-7.8,p.y+1.5,15.6,.72,-1.9,Color("#776747"))
		_gem(p,1.,1.,-1.88,Color("#5b685f"))
	# Terminate both cables in iron sockets, not above the stone.
	var socket:=Vector2(x+77.*d,34.)
	_chain(peak-Vector2(0.,8.),socket,8.,-2.45)
	_tablet(socket.x,40.,-2.6)
	_arc(socket,2.2,1.05,0.,TAU,8,-2.4,Color("#796d50"))
	_band(axle,peak-Vector2(0.,6.),8.,-1.83,IRON)
	_band(axle+Vector2(0.,3.3),peak-Vector2(0.,2.7),1.35,-1.8,PATINA)
	_band(axle,foot.lerp(peak,.48),4.,-1.78,INK)
	_band(axle-Vector2(1.4*d,0.),foot.lerp(peak,.48)-Vector2(1.4*d,0.),.94,-1.75,PATINA)
	# A tapering, hollow hood conceals the ascending grille.
	for side in [-1.,1.]:
		var rail: float = x + 5.3 * side
		_band(Vector2(rail,73.),Vector2(rail,142.),1.65,-1.68,INK)
		_band(Vector2(rail+.6,75.),Vector2(rail+.6,142.),.65,-1.64,PATINA)
	_face(-.77,INK,[Vector2(x-8.,73.),Vector2(x+8.,73.),Vector2(x+7.,144.),Vector2(x-7.,144.)])
	_box(x-5.4,110.,10.8,69.,-.74,IRON)
	_box(x-3.4,110.,6.8,69.,-.71,Color("#18292c"))
	for h in [87.,103.,125.]:
		_gem(Vector2(x,h),5.2,9.,-.68,PATINA)
		_gem(Vector2(x,h),3.9,7.6,-.65,INK)
		_gem(Vector2(x,h),1.1,3.1,-.62,Color("#786649"))
	for h in [93.,114.,136.]:
		_box(x-8.,h,16.,3.,-.60,INK)
		_box(x-8.,h+1.,16.,.78,-.59,Color("#726549"))
		for edge in [-6.,6.]:
			_gem(Vector2(x+edge,h),.88,.94,-.58,COPPER)
	_box(x-10.,72.,20.,9.,-.66,INK)
	_box(x-10.,75.,20.,1.15,-.62,EDGE)
	_arc(axle,9.,8.96,0.,TAU,16,-.58,Color("#142327"))
	_arc(axle,8.,1.65,0.,TAU,16,-.55,Color("#826b49"))
	_arc(axle,8.,.8,.33,1.9,6,-.51,BURNISH)
	for i in range(6):
		_band(axle,axle+Vector2.from_angle(i*PI/3.)*6.,1.75,-.48,PATINA)
	_gem(axle,3.6,4.8,-.45,COPPER)
	_gem(axle,1.65,2.6,-.42,INK)
	# Heavy foot socket aligns with the true edge even while the passage is open.
	_box(x-7.,.8,14.,2.8,-.35,IRON)
	_box(x-6.5,2.1,13.,.7,-.33,COPPER)

func _gate(x: float) -> void:
	# Iron cross-bracing and a brass seal instead of a red light curtain.
	for i in [-1.,0.,1.]:
		var cx: float = x+i*4.4
		_box(cx-1.5,38.,3.,68.,-1.53,INK)
		_box(cx-.6,38.,1.6,68.,-1.50,PATINA)
		_box(cx+.65,38.,.55,68.,-1.47,EDGE)
		_face(-1.45,INK,[Vector2(cx-2.3,8.),Vector2(cx+2.3,8.),Vector2(cx,0.)])
		_face(-1.42,EDGE,[Vector2(cx,7.),Vector2(cx+1.5,7.),Vector2(cx,1.)])
	for i in range(3):
		var h := 10.+18.*i
		_band(Vector2(x-5.,h),Vector2(x+5.,h+16.),1.7,-1.4,IRON)
		_band(Vector2(x+5.,h),Vector2(x-5.,h+16.),1.7,-1.38,Color("#556259"))
	for y in [9.,27.,45.,63.]:
		_box(x-7.,y,14.,3.75,-1.35,INK)
		_box(x-6.8,y+.7,13.6,1.3,-1.32,COPPER)
		for dx in [-4.7,4.7]:
			_gem(Vector2(x+dx,y),.8,.95,-1.29,BURNISH)
	var centre := Vector2(x,36.)
	_gem(centre,8.,12.,-1.25,INK)
	_gem(centre,6.9,9.8,-1.22,COPPER)
	_gem(centre,5.6,8.4,-1.19,IRON)
	_gem(centre,5.2,2.9,-1.16,Color("#b44c39"))
	_gem(centre,1.25,3.5,-1.13,Color("#ffd48a"))

func _masonry(first: float, last: float) -> void:
	# The foreground extends only below the walkable lip; no occlusion of actor feet.
	var span := last-first
	_box(first,-45.,span,81.,.635,Color("#101d22"))
	_box(first,-10.,span,10.,.657,Color("#1e3034"))
	for row in range(2):
		var x := first
		var y := -9.-row*9.
		while x < last-.5:
			var w := minf(last-x,_rand.randf_range(15.,32.))
			var col := IRON.lerp(PATINA,_rand.randf_range(.02,.59)).darkened(.15*row)
			_box(x+.23,y,w-.46,8.25,.679,col)
			_box(x+.26,y+3.9,w-.52,.72,.691,col.lightened(.048))
			if w > 8.0:
				var notch := Vector2(x+w*.71,y+3.95)
				_face(.696,col.darkened(.26),[notch,notch+Vector2(3.,0.),notch-Vector2(1.,2.1)])
				_band(Vector2(x+1.,y-3.7),Vector2(x+w*.67,y-3.6),.66,.695,col.darkened(.23))
			x += w
	var n := roundi(span/69.)
	var w := span/n
	for j in range(n):
		var cx := first+(j+.5)*w
		var p := Vector2(cx,-25.-w*.35)
		_arc(p,w*.5,w*.49,0.,PI,22,.709,Color("#101d22"))
		_box(cx-w*.49,p.y-25.,w*.98,50.,.708,Color("#0d181e"))
		for i in range(13):
			var a := PI*i/13.
			var tint := IRON.lerp(PATINA,_rand.randf_range(.06,.45))
			_arc(p,w*.49,6.5,a,PI/13.-.012,2,.73,tint)
			_arc(p,w*.49,1.,a,PI/13.-.012,2,.745,tint.lightened(.075))
		for d in [-1.,1.]:
			var x: float = cx+d*(w*.5-4.)
			_box(x-3.3,p.y-16.,6.6,32.,.744,Color("#19282d"))
			_box(x-3.9,p.y+5.,7.8,3.,.754,Color("#364645"))
		_gem(Vector2(cx,-19.),5.,8.,.775,INK)
		_gem(Vector2(cx,-19.),3.6,6.1,.79,Color("#70664e"))
		_gem(Vector2(cx,-19.),2.4,4.5,.805,IRON)
		_gem(Vector2(cx,-19.),.8,2.1,.82,Color("#94845f"))
		# The outline catches the sky while the vault itself disappears into shadow.
		_arc(p,w*.49-6.6,1.,.4,2.3,14,.742,Color("#1f3030"))
		for s in range(4):
			var top := Vector2(cx+_rand.randf_range(-20.,20.),-21.)
			var tip := top + Vector2(_rand.randf_range(-1.5,1.5),_rand.randf_range(-12.,-2.))
			var moss := Color("#23392f").lerp(Color("#324238"),_rand.randf())
			_face(.76,moss,[top+Vector2(-1.2,0),top+Vector2(1.2,0),tip])
			var mid := top.lerp(tip,.38)
			_face(.765,moss.darkened(.15),[mid,mid-Vector2(3.,.7),mid-Vector2(2.,3.5)])
	_box(first,-5.4,span,1.3,.84,Color("#303e40"))

