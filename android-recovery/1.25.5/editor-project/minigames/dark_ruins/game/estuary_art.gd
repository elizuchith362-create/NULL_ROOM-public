extends "res://minigames/dark_ruins/game/drowned_forest_art.gd"
## 雾沉林：用原场景的雾、水面、林地材质、流式分块和真实可走建筑。
## 林子保留视差；石岸、支桩、船坞和绞盘都落在世界坐标上，不随镜头漂。
const MASON:=Color("#53666b")
const PIER:=Color("#694e41")
const IRON:=Color("#434e52")
const BRASS:=Color("#bca16a")
const ROPE:=Color("#a18663")
const MOSS:=Color("#789267")
const STAINS:=Color("#304d4b")
const DEEP:=Color("#1a363a")
const LEAF:=Color("#698570")
const SIGNAL:=Color("#ffd98d")
const WET_Y:=-preload("res://minigames/dark_ruins/game/map_deep.gd").ESTUARY_DEPTH*.035
const PULLEY_Y:=3.34
const MILL_Y:=-.55
const SECOND_HOOK:=Vector3(8787.65*.035,1.34,-.66)
const CARRIAGE_Y:=2.06
const DRESS:=[
	"Mooring_481","Creels_765",
	"Reedbed_1278",
	"Gate_3310","Paddles_4356","Wheel_7647","Reeds_11587"
]
var _wheels:Array=[]
var _cables:Array=[]
var _slings:Array=[]
var _barge_index:=-1

func setup(d:Dictionary)->void:
	super.setup(d)
	# Cull the old generic banks and the submerged rescue volumes. Their only
	# purpose is returning a falling player: neither is a surface to aim for.
	for cell in bins.keys():
		var rows:Array=bins[cell]
		for i in range(rows.size()-1,-1,-1):
			var row:Array=rows[i]
			if row[0]=="land" or (row[0]=="p" and row[4]=="rescue"):rows.remove_at(i)
		if rows.is_empty():bins.erase(cell)
	# Props smaller than one half-camera are baked in the same stream as terrain.
	for pair:Array in [
		[186,"pilgrim"],[346,"rushes"],[1421,"oars"],
		[2310,"rack"],[2832,"cradle"],[3676,"ferry"],[4356,"spindle"],
		[4680,"oars"],[5926,"fallen"],
		[7160,"caisson"],[7647,"gantry"],
		[9510,"rushes"],[11472,"rushes"],[11705,"pilgrim"]
	]:
		var x:=float(pair[0])
		var y:=0.
		for pf:Dictionary in data.platforms:
			if pf.kind=="floor" and pf.x0<=x and x<pf.x1:
				y=pf.y
				break
		_add_bin(Vector2i(floori(x/CX),floori(y/CY)),["mill",{"x":x,"y":y,"id":pair[1]}],0)
	# The old posts were baked down to their former bank, not to the
	# bed of the new cuts. Pin only exposed feet; keep the route fully open.
	for row:Array in [
		[1797.,51.,4.9],[1841.,51.,4.9],[1934.,51.,4.9],[1976.,51.,4.9],
		[2735.,41.,4.9],[5435.,-65.,5.6],[6327.,9.,6.4],[6376.,9.,6.4],
		[6446.,9.,8.4],[10999.,9.,5.3]]:
		var x:=float(row[0])
		var y:=float(row[1])
		if d.gaps.any(func(g):return x+row[2]>g.a+20. and x-row[2]<g.a+20.+g.width):
			_add_bin(Vector2i(floori(x/CX),floori(y/CY)),["mill",{"x":x,"y":y,"id":"foot","w":row[2]}],0)
	# One shared mesh for both moving cables. The rider's simulation determines
	# the visible length (no detached timer, even on pause).
	var ink:=Ink.new()
	ink.limb(Vector3.ZERO,Vector3.UP,.018,.018,ROPE,5)
	var string_mesh:=ink.to_mesh(mat)
	for idx:int in d.hoist:
		var deck:Dictionary=d.platforms[idx]
		var middle:float=(deck.x0+deck.x1)*.5*U
		var cable:=attach_mesh(self,string_mesh,Vector3(middle,PULLEY_Y,-.86))
		cable.hide() # First paint supplies the actual endpoints.
		_cables.append(cable)
	for j in d.platforms.size():
		var pf:Dictionary=d.platforms[j]
		if pf.kind=="moving" and not pf.vertical and pf.x0>8000:
			_barge_index=j
			for _k in 2:
				var sling:=attach_mesh(self,string_mesh,SECOND_HOOK)
				sling.hide()
				_slings.append(sling)
			break
	# Mount the second ferry's fixed hook to the actual walkable roof.
	# Batch with nearby scenery, not a separate collider or fake foothold.
	if _barge_index>=0:
		for roof:Dictionary in d.platforms:
			if roof.get("prop","")!="Lift_8659":continue
			var hook_x:=SECOND_HOOK.x/U
			if roof.x0+12.<hook_x and hook_x<roof.x1-12.:
				_add_bin(Vector2i(floori(hook_x/CX),floori(float(roof.y)/CY)),["mill",{"x":hook_x,"y":roof.y,"id":"roof_hoist"}],0)
			break
	child_entered_tree.connect(_woodland_ready)

# A single source of truth for accessible timber: a retired shelf must never
# leave a painted ledge in the background. Match the same spans as TrailSurfaces.
func _woodland_ready(node:Node)->void:
	if node.name!=&"Woodland":return
	var spans:={}
	for pf:Dictionary in data.platforms:
		if pf.has("prop"):spans[pf.prop]=Vector3(pf.x0,pf.x1,pf.y)
	for part in node.get_children():
		if part is AnimationPlayer and part.has_animation("breeze"):
			# Its two wheel tracks would otherwise turn during pause and compete
			# with the movement of the winch. Both wheels use game time below.
			part.active=false
			part.autoplay=""
		if not part is MeshInstance3D:continue
		var key:=str(part.name)
		if part.has_meta("walk_span"):
			var span:Vector3=part.get_meta("walk_span")
			part.visible=spans.has(key) and span.distance_to(spans[key])<.02
		else:part.visible=key in DRESS
		if key=="EastCedar_9983" and part.visible:
			# Only the east trunk below the branch bends into the right bank.
			# Keep the original bark, shading and collision-bearing crown.
			var bark:Mesh=part.mesh
			var surface:=bark.surface_get_arrays(0)
			var positions:PackedVector3Array=surface[Mesh.ARRAY_VERTEX]
			for i in positions.size():
				var pos:Vector3=part.transform*positions[i]
				if pos.x<10035.*U:continue
				positions[i].x+=smoothstep(-82.,-38.,-pos.y/U)*53.*U
			surface[Mesh.ARRAY_VERTEX]=positions
			var cedar:=ArrayMesh.new()
			cedar.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
			cedar.surface_set_material(0,bark.surface_get_material(0))
			part.mesh=cedar
		if key in ["Paddles_4356","Wheel_7647"]:
			var centre:Vector3=part.mesh.get_aabb().get_center()
			var target:Vector3=part.transform*centre
			target.y=MILL_Y if key=="Paddles_4356" else 1.59
			target.z=-1.44 if key=="Paddles_4356" else -1.96
			part.position=target-centre
			_wheels.append([part,centre,target,key=="Wheel_7647"])

func paint(cx:float,cy:float,tick:int,platforms:Array,lane:int=0)->void:
	super.paint(cx,cy,tick,platforms,lane)
	var show_pans:=absf(cx-7647.)<375.
	for k in _cables.size():
		var rope:MeshInstance3D=_cables[k]
		rope.visible=show_pans
		if show_pans:
			var knot:float=-platforms[data.hoist[k]].y*U+.62
			rope.position.y=knot
			rope.scale.y=PULLEY_Y-knot
	var show_barge:=_barge_index>=0 and absf(cx-8788.)<360.
	for sling:MeshInstance3D in _slings:sling.visible=show_barge
	if show_barge:
		var deck:Dictionary=platforms[_barge_index]
		for k in _slings.size():
			var fix:=Vector3(deck.x0*U+.154 if k==0 else deck.x1*U-.154,-deck.y*U-.015,-.66)
			var arm:=SECOND_HOOK-fix
			var spin:=Basis(Vector3.BACK,-atan2(arm.x,arm.y))
			_slings[k].transform=Transform3D(spin.scaled_local(Vector3(1.,arm.length(),1.)),fix)
	for part:Array in _wheels:
		var pin:Vector3=part[2]
		if absf(pin.x-cx*U)>12.:continue
		var angle:float=(platforms[data.hoist[0]].y+10.)*U/1.42 if part[3] else -float(tick)*.003
		var turn:=Basis(Vector3.BACK,angle)
		part[0].transform=Transform3D(turn,pin-turn*Vector3(part[1]))

# Variations in reflected light, not abrupt scene swaps. Inherited section
# blending ties the light to world position in both directions.
func section_sun(index:int)->Color:
	return [Color("#e4ecd6"),Color("#eae3c4"),Color("#c6dfe9"),Color("#ece3c3"),
		Color("#b7d4d7"),Color("#bce3ec"),Color("#ded1ba"),Color("#ffe2ba")][clampi(index,0,7)]

# One quad looking towards the river, and one horizontal tread. Avoid building
# hidden rear, side or bottom faces for every block in a continuous stone wall.
func _face(b,l:float,r:float,low:float,high:float,z:float,c:Color)->void:
	b.quad(Vector3(l,low,z),Vector3(r,low,z),Vector3(r,high,z),Vector3(l,high,z),c)
func _top(b,l:float,r:float,h:float,rear:float,z:float,c:Color)->void:
	b.quad(Vector3(l,h,z),Vector3(r,h,z),Vector3(r,h,rear),Vector3(l,h,rear),c)

# Culverts only under the old upper weirs. Keep a glimpse of water and the
# submerged foundations instead of sealing the whole level with a tile wall.
func _culvert(b,a:float,z:float,crown:float,r:RandomNumberGenerator)->void:
	var count:=maxi(1,roundi((z-a)/3.46))
	var step:=(z-a)/count
	var leg:=minf(.219,step*.11)
	var radius:=step*.5-leg
	var arch:=minf(crown-WET_Y-.52,minf(radius*.83,.892))
	var spring:=crown-arch-.112
	var stone:=MASON.lerp(STAINS,.42).darkened(.28)
	for i in count:
		var mid:=a+(i+.5)*step
		for d in [-1.,1.]:
			var x:float=mid+radius*d
			var l:float=minf(x,x+leg*d);var h:float=maxf(x,x+leg*d)
			_face(b,l,h,WET_Y-.08,crown,.217,stone.darkened(.16))
			# Solid jamb, edge of the recess and water-darkened base.
			b.quad(Vector3(x,spring,.217),Vector3(x,WET_Y,.217),Vector3(x,WET_Y,-.44),Vector3(x,spring,-.44),stone.darkened(.5))
			_face(b,l,h,spring-.078,spring+.025,.223,stone.lightened(.066))
			_face(b,l,h,WET_Y-.04,WET_Y+.133,.220,DEEP)
		var last:=Vector3(mid-radius,spring,.221)
		var old:=last+Vector3(-.106,0,.002)
		for j in range(1,12):
			var angle:=PI*(1.-j/11.)
			var radial:=Vector3(cos(angle),sin(angle),0)
			var pt:=Vector3(mid+radius*radial.x,spring+arch*radial.y,.221)
			var outer:=pt+radial*.106+Vector3.BACK*.002
			var fill:=stone.darkened(.14 if j<6 else .16)
			b.quad(last,pt,Vector3(pt.x,crown,.215),Vector3(last.x,crown,.215),fill)
			b.quad(last,pt,pt-Vector3.BACK*.67,last-Vector3.BACK*.67,DEEP.darkened(.28))
			var lintel:=stone.lightened(.102 if j==6 else r.randf_range(.005,.068))
			b.quad(last.lerp(pt,.019)+Vector3.BACK*.005,pt+Vector3.BACK*.005,outer+Vector3.BACK*.005,old.lerp(outer,.02)+Vector3.BACK*.005,lintel)
			last=pt
			old=outer

func _stain(b,l:float,r:float,h:float,low:float,z:float,c:Color,n:RandomNumberGenerator)->void:
	var x:=lerpf(l,r,n.randf_range(.14,.79))
	var w:=minf(r-x,n.randf_range(.069,.23))
	var y:=lerpf(h,low,n.randf_range(.18,.49))
	var fleck:=c.lightened(.062) if n.randi()%3 else c.darkened(.137)
	b.tri(Vector3(x,y,z),Vector3(x+.31*w,y+.032,z),Vector3(x+w,y+.013,z),fleck)
	if w>.134:b.tri(Vector3(x+w*.46,y-.026,z),Vector3(x+w*.76,y-.04,z),Vector3(x+w,y-.03,z),fleck)

func _stone(b,a:float,z:float,h:float,r:RandomNumberGenerator)->void:
	var reach:=(a+z)*.5/U
	var open_span:=h>-.1 and z-a>2.09 and (reach<414. or (reach>3880. and reach<4940.) or (reach>9652. and reach<10649.))
	var bottom:=h-.56 if open_span else minf(h-.37,WET_Y-.21)
	if open_span:_culvert(b,a,z,bottom,r)
	_face(b,a,z,bottom,h,.226,DEEP)
	var row:=0
	var y:=h
	while y>bottom+.008:
		var next:=maxf(bottom,y-(.24 if row==0 else .32 if row==1 else .45 if row==2 else .64))
		var c:Color=MASON.lerp(STAINS,clampf((h-y)*.5,0.,1.)).lerp(DEEP,clampf((h-y)*.39,0.,.82))
		var left:=a
		while left<z-.004:
			var w:=r.randf_range(.53,.95) if row<2 else r.randf_range(.81,1.6)
			var right:=minf(z,left+w)
			if z-right<.29:right=z
			var shade:=c.lightened(r.randf_range(.0,.08) if row==0 else r.randf_range(.0,.051)).darkened(r.randf_range(.0,.137))
			if row>=2:shade=shade.lerp(STAINS,r.randf_range(.04,.225))
			var depth:=.277 if row==0 else .236
			_face(b,left+.009,right-.007,next+.011,y-.005,depth,shade)
			if right-left>.27 and r.randf()<.51:_stain(b,left,right,y,next,depth+.006,shade,r)
			var cut:=minf((right-left)*.24,r.randf_range(.04,.11))
			b.tri(Vector3(left,y,depth+.003),Vector3(left,y-cut*.78,depth+.003),Vector3(left+cut,y,depth+.003),shade.darkened(.32))
			if row==0:
				var moss:=MOSS.lerp(Color("#aac293"),r.randf_range(.23,.78))
				_top(b,left,right,y,-.48,depth,moss.lightened(.07))
				_face(b,left+.01,right-.01,y-.024,y,depth+.005,moss.lightened(.39))
				var k:float=(left+right)*.5
				b.quad(Vector3(left+.01,y-.024,.281),Vector3(left+cut,y-r.randf_range(.033,.096),.281),Vector3(k,y-.055,.281),Vector3(right-.01,y-.024,.281),moss.darkened(.08))
				if r.randf()<.19:_grass(b,Vector3(k,y-.043,-.24),.207,r)
				if right-left>.43 and r.randf()<.083:
					var tuft:=Vector3(k,y-.024,.295)
					_reed_frond(b,tuft,r.randf_range(.23,.62),MOSS.darkened(.28),row)
					_reed_frond(b,tuft+Vector3(.108,.0,.004),r.randf_range(.11,.4),MOSS.darkened(.16),row+1)
			elif row<3 and r.randf()<.42:
				_face(b,left+.023,right-cut,y-.027,y-.009,depth+.002,shade.lightened(.11))
			left=right
		y=next
		row+=1
	if not open_span and h>WET_Y+.02:_face(b,a,z,WET_Y-.06,WET_Y+.03,.251,Color("#224246"))

func _timber(b,a:float,z:float,h:float,r:RandomNumberGenerator)->void:
	# Split planks visually only, never the collision rail. All uprights reach water.
	var count:=maxi(1,roundi((z-a)/.65))
	var width:=(z-a)/float(count)
	for i in count:
		var l:=a+width*i;var v:=l+width
		var plank:=PIER.lightened(r.randf_range(.09,.21))
		_top(b,l,v,h,-.53,.277,plank.lightened(.21))
		_face(b,l,v,h-.132,h,.277,plank)
		_face(b,l,v,h-.027,h,.286,plank.lightened(.33))
		_face(b,l,l+.019,h-.132,h,.285,PIER.darkened(.48))
		if width>.15:_face(b,l+.067,v-.044,h-.086,h-.076,.281,plank.darkened(.24))
	_face(b,a,z,h-.247,h-.132,.235,PIER.darkened(.35))
	var n:=maxi(1,roundi((z-a)/1.85))
	var postw:=minf(.083,(z-a)*.10)
	for j in n+1:
		var x:=lerpf(a+postw,z-postw,float(j)/n)
		var t:=Vector3(x,h-.12,.025)
		b.box(Vector3(x-postw,WET_Y-.18,-.18),t+Vector3(postw,.0,.216),PIER.darkened(.22))
		_face(b,x-postw-.018,x+postw+.018,h-.35,h-.235,.247,IRON)
		_face(b,x-.025,x+.025,h-.31,h-.27,.251,BRASS)
		_face(b,x-postw-.008,x+postw+.008,WET_Y-.055,WET_Y+.164,.246,Color("#374c4a"))
		if j<n and z-a>.45:
			var nx:=lerpf(a+postw,z-postw,float(j+1)/n)
			var d:=minf(h-WET_Y-.07,(nx-x)*.68)
			b.limb(Vector3(x,h-.18,0),Vector3(nx,h-d,0),.081,.07,PIER.darkened(.4),4)
			b.limb(Vector3(nx,h-.23,-.16),Vector3(x,h-d,-.16),.063,.07,PIER.darkened(.34),4)

func _platform(b,x0:float,x1:float,y:float,kind:String,cap0:bool,cap1:bool,idx:int)->void:
	if kind=="rescue":return
	if kind=="shelf":
		# Only called when the matching named mesh is unavailable.
		super._platform(b,x0,x1,y,kind,cap0,cap1,idx)
		return
	var a:=x0*U;var z:=x1*U;var h:=-y*U
	var r:=RandomNumberGenerator.new()
	r.seed=7127+idx*137+roundi(x0*2.)
	if kind=="moving":
		_carrier(b,z-a,bool(data.platforms[idx].vertical),data.platforms[idx].x0<7000)
		return
	var root_x:=float(data.platforms[idx].x0)
	if (root_x>=1370 and root_x<2985) or (root_x>=3168 and root_x<3890) or (root_x>=7316 and root_x<7741) or (root_x>=8384 and root_x<9050):
		_timber(b,a,z,h,r)
	else:_stone(b,a,z,h,r)

func _carrier(b,w:float,lift:bool,cable_ferry:bool)->void:
	var core:=PIER if lift else Color("#746143")
	var end:=w-.056
	if lift:
		b.box(Vector3(.035,-.21,-.32),Vector3(end,-.058,.22),IRON)
		b.limb(Vector3(.1,0,-.88),Vector3(w*.5,.625,-.86),.024,.024,ROPE,4)
		b.limb(Vector3(end-.045,0,-.88),Vector3(w*.5,.625,-.86),.024,.024,ROPE,4)
		b.hull(Vector3(w*.5,.622,-.86),Vector3(.06,.065,.046),BRASS,3,5)
	else:
		for j in 3:
			var f:=Vector3(0,-.14,-.30+j*.20)
			b.limb(f,f+Vector3(w,0,0),.09,.092,core.darkened(j*.09),6)
	if cable_ferry:
			var runner:=Vector3(w*.5,CARRIAGE_Y,-.64)
			for i in [.154,w-.154]:
				b.limb(Vector3(i,-.018,-.66),runner,.022,.024,ROPE,5)
			b.limb(runner-Vector3.BACK*.11,runner+Vector3.BACK*.126,.105,.109,IRON,8)
			b.limb(runner+Vector3.BACK*.124,runner+Vector3.BACK*.142,.064,.057,BRASS,8)
	b.box(Vector3(0,-.101,-.91 if lift else -.74),Vector3(w,0,.24),core.lightened(.17))
	_face(b,0,w,-.028,.0,.248,Color("#f4dfad"))
	for i in [0.112,w-.19]:
		b.box(Vector3(i,-.23,-.39),Vector3(i+.083,.012,.251),BRASS if lift else ROPE)
		_face(b,i+.008,i+.07,-.08,-.019,.254,SIGNAL)

# Amber points only where a hazard is actually live. All the points fit within
# its authored width and the silhouette reaches the same 8-unit collision height.
func _teeth(b,e:Dictionary)->void:
	var a:=float(e.x0)*U;var z:=float(e.x1)*U;var h:=-float(e.y)*U
	var n:=maxi(3,roundi((z-a)/.178))
	_face(b,a,z,h-.083,h+.013,.298,IRON.darkened(.36))
	_face(b,a+.024,z-.024,h-.046,h-.02,.299,Color("#d78450"))
	for i in n:
		var x:=lerpf(a,z,(i+.5)/n)
		var base:=Vector3(x,h-.007,.041)
		var p:=base+Vector3(.016,.284,.0)
		b.limb(base,p,.084,.009,Color("#934f4a"),5)
		b.limb(base.lerp(p,.55),p+Vector3.UP*.01,.045,.004,Color("#ffd29b"),5)

func _landmark(_b,_x:float,_y:float,_kind:int,_mini:bool=false)->void:
	pass
func _special(b,k:String,e:Dictionary)->void:
	if k=="h":
		_teeth(b,e)
		return
	if k!="mill":
		super._special(b,k,e)
		return
	var o:=Vector3(e.x*U,-e.y*U-.135,-.87)
	var r:=RandomNumberGenerator.new()
	r.seed=int(e.x*3)
	match e.id:
		"pilgrim":_pilgrim(b,o,r)
		"gantry":_gantry(b,o)
		"spindle":_spindle(b,o)
		"roof_hoist":
			# Two iron-clad timber cheeks tie the eye back to the roof beam.
			# All geometry sits below the existing upper landing, behind play.
			var cap:=Vector3(SECOND_HOOK.x,-float(e.y)*U-.13,SECOND_HOOK.z)
			b.box(cap-Vector3(.39,.12,.29),cap+Vector3(.39,.03,.06),PIER.darkened(.24))
			for side:float in [-1.,1.]:
				var shoulder:=cap+Vector3(side*.30,-.08,-.12)
				b.limb(shoulder,SECOND_HOOK+Vector3(side*.045,.06,-.04),.055,.041,IRON,5)
				b.hull(shoulder,Vector3(.084,.075,.056),BRASS,1,6)
			b.limb(SECOND_HOOK-Vector3.BACK*.12,SECOND_HOOK+Vector3.BACK*.09,.076,.076,IRON,8)
			b.hull(SECOND_HOOK+Vector3.BACK*.10,Vector3(.05,.05,.035),BRASS,1,6)
		"rack":_rack(b,o)
		"cradle":
			# The two original slings were less than a pixel wide on phones.
			for d in [-1.,1.]:
				var pin:=Vector3((2832.5+d*20.3)*U,1.214,-.744)
				var cleat:=Vector3((2832.5+d*16.4)*U,.465,-.744)
				b.limb(pin,cleat,.023,.023,ROPE.darkened(.23),5)
				b.limb(cleat-Vector3.UP*.087,cleat+Vector3.UP*.043,.039,.036,BRASS,5)
			b.limb(Vector3(2811.*U,1.209,-.736),Vector3(2854.*U,1.209,-.736),.046,.046,PIER,5)
		"foot":
			var cx:=o.x
			var h:float=-e.y*U+.242
			var width:float=e.w*U
			var stone:bool=cx>5300.*U and cx<6550.*U
			var base:Color=(MASON if stone else PIER).darkened(.18)
			var front:=-1.62
			_face(b,cx-width,cx+width,WET_Y-.08,h,front,base)
			_face(b,cx-width,cx-width*.37,WET_Y-.08,h,front+.004,base.darkened(.20))
			_face(b,cx-width-.011,cx+width+.011,h-.088,h-.035,front+.009,IRON)
			_face(b,cx-width,cx+width,WET_Y-.06,WET_Y+.19,front+.012,base.lerp(DEEP,.56))
			_face(b,cx-width-.05,cx+width+.084,WET_Y+.003,WET_Y+.028,front+.018,Color("#73968c"))
		"caisson":
			for spec in [[7143.,.21],[7208.,.16],[7226.5,.262]]:
				var x:float=spec[0]*U
				var d:float=spec[1]
				var c:=MASON.darkened(.29)
				b.box(Vector3(x-d,WET_Y-.18,-1.56),Vector3(x+d,-1.23,-1.087),c)
				b.box(Vector3(x-d-.052,WET_Y-.11,-1.59),Vector3(x+d+.052,WET_Y+.286,-1.032),c.lerp(DEEP,.35))
				_face(b,x-d,x+d,-1.68,-1.65,-1.083,DEEP)
				_face(b,x-d-.084,x+d+.07,WET_Y+.006,WET_Y+.038,-1.024,Color("#78988b"))
		"ferry":
			for d in [-1.,1.]:
				var pole:=Vector3(o.x+2.24*d,CARRIAGE_Y,-.66)
				b.limb(pole-Vector3.UP*2.21,pole+Vector3.UP*.244,.083,.061,PIER.darkened(.33),6)
				b.limb(pole-Vector3.UP*.12,pole+Vector3.UP*.108,.09,.09,IRON,7)
				b.limb(pole-Vector3.UP*.049,pole+Vector3.UP*.028,.093,.093,BRASS,7)
				b.limb(pole-Vector3.UP*.23,pole+Vector3(.57*d,-2.21,0),.038,.046,PIER,4)
			b.limb(Vector3(o.x-2.24,CARRIAGE_Y,-.63),Vector3(o.x+2.24,CARRIAGE_Y,-.63),.023,.023,ROPE,5)
		"rushes":
			for j in 5:_grass(b,o+Vector3(r.randf_range(-.55,.55),0,r.randf_range(-.31,.25)),r.randf_range(.19,.52),r)
		"oars":
			for i in [-1,1]:
				var paddle:=o+Vector3(i*.31,1.18,.065*i)
				b.limb(o,paddle,.024,.018,PIER,4)
				b.limb(paddle-Vector3.UP*.23,paddle,.085,.047,PIER.lightened(.17),4)
		"pilings":
			for j in range(-1,2):
				var base:=o+Vector3(.29*j,0,-.15*absf(j))
				var top:=base+Vector3(-.06*j,r.randf_range(.34,.95),-.03)
				b.limb(base,top,.087,.067,PIER.darkened(.36),5)
				b.limb(top-Vector3.UP*.104,top-Vector3.UP*.065,.08,.073,ROPE,5)
		"fallen":
			var end:=o+Vector3(1.4,.35,-.05)
			b.limb(o-Vector3(1.14,.11,.02),end,.15,.09,Color("#354844"),6)
			b.limb(o+Vector3(.31,.14,-.02),o+Vector3(.59,.63,.02),.067,.021,Color("#42544b"),5)
			_grass(b,o+Vector3(.83,0,0),.5,r)

func _grass(b,base:Vector3,s:float,r:RandomNumberGenerator)->void:
	for i in 5:
		var lean:=r.randf_range(-.54,.54)
		var root:=base+Vector3(lean*.22*s,0,.012*i)
		var mid:=root+Vector3(lean*.49,.54,0)*s
		var tip:=root+Vector3(lean,r.randf_range(.7,1.2),.04)*s
		var width:=Vector3(s*.068,0,0)
		var tint:=MOSS.lerp(Color("#4b665f"),r.randf())
		b.quad(root-width*.37,root+width*.37,mid+width*.38,mid-width*.5,tint.darkened(.12))
		b.tri(mid-width*.5,mid+width*.38,tip,tint.lightened(.18))
		if i%3==0 and s>.34:b.limb(tip,tip+Vector3(.011,.086,0),.018,.011,BRASS,4)

func _lamp(b,centre:Vector3,s:float)->void:
	b.limb(centre-Vector3.UP*.114*s,centre+Vector3.UP*.104*s,.079*s,.088*s,SIGNAL,7)
	for dy in [-.127,.106]:
		var foot:Vector3=centre+Vector3.UP*dy*s
		b.limb(foot,foot+Vector3.UP*.04*s,.106*s,.103*s,IRON,7)
	b.limb(centre+Vector3.UP*.144*s,centre+Vector3.UP*.223*s,.112*s,.031*s,BRASS.darkened(.23),6)
	b.limb(centre-Vector3.UP*.12*s,centre-Vector3.UP*.25*s,.017*s,.009*s,Color("#b1593e"),4)

func _pilgrim(b,base:Vector3,r:RandomNumberGenerator)->void:
	# Echo the same tree, frayed red cord and lamp on both sides of the journey.
	var bark:=Color("#3c514b")
	var root:=base+Vector3(-.43,-.17,-.25)
	var neck:=root+Vector3(.22,1.98,0)
	var crook:=root+Vector3(.03,3.0,-.13)
	var fork:=root+Vector3(.76,3.69,-.14)
	b.limb(root,neck,.36,.195,bark,7)
	b.limb(neck,crook,.21,.166,bark,7)
	b.limb(crook,fork,.172,.094,bark,7)
	b.limb(fork,fork+Vector3(1.48,.56,0),.099,.008,bark,5)
	for i in 6:
		var bend:=root+Vector3(r.randf_range(-.89,.97),r.randf_range(.28,.53),r.randf_range(-.12,.25))
		b.limb(root+Vector3.UP*r.randf_range(.54,1.59),bend,.126,.092,bark.lightened(.044*i),5)
		b.limb(bend,bend+Vector3(bend.x-root.x,-.46,0),.093,.04,bark,5)
	var knot:=neck+Vector3(.69,.48,.053)
	var branch:=neck+Vector3(1.89,.74,0)
	b.limb(neck,knot,.112,.082,bark,6)
	b.limb(knot,branch,.088,.047,bark,6)
	b.limb(branch,branch+Vector3(.46,.35,0),.047,.014,bark,5)
	b.limb(branch,branch-Vector3.UP*.61,.018,.012,BRASS,4)
	_lamp(b,branch-Vector3.UP*.79,1.13)
	var c:=Color("#ac5741")
	b.limb(neck+Vector3(0,-.24,0),neck+Vector3(0,-.142,0),.229,.221,c,7)
	var mid:=neck+Vector3(.41,-.51,.149)
	b.limb(neck+Vector3(0,-.21,.172),mid,.045,.031,c,4)
	b.limb(mid,mid+Vector3(.084,-.435,0),.043,.02,c.darkened(.12),4)
	for i in 6:
		var sprig:=fork+Vector3(r.randf_range(-1.43,1.34),r.randf_range(-.04,.34),-.38)
		b.limb(crook,sprig,.082,.027,bark,4)
		b.hull(sprig,Vector3(.71,.28,.41),LEAF.darkened(r.randf_range(.08,.32)),i,6)
		for j in 2:_reed_frond(b,sprig+Vector3(j*.16,0,.18),r.randf_range(.38,1.22),LEAF,i+j)
	_grass(b,base+Vector3(-.88,0,.12),.52,r)

func _rack(b,o:Vector3)->void:
	var rail:=o+Vector3(0,1.19,0)
	for i in [-1,1]:
		var foot:=o+Vector3(i*1.17,0,0)
		b.limb(foot,foot+Vector3(0,1.33,0),.065,.049,PIER)
		b.limb(foot+Vector3.UP*1.11,foot+Vector3.UP*1.18,.073,.073,ROPE)
	var last:=rail-Vector3.RIGHT*1.17
	for j in range(1,10):
		var t:=float(j)/9.
		var tip:=rail+Vector3(2.34*t-1.17,-.23*sin(t*PI),0)
		b.limb(last,tip,.012,.014,ROPE,3)
		if j in [2,3,6,8]:
			var tail:=tip+Vector3(.1,-.29,0)
			b.limb(tip,tail,.047,.015,Color("#899792"),4)
			b.tri(tail,tail+Vector3(.086,-.088,0),tail+Vector3(-.04,-.104,0),Color("#899792"))
		last=tip

func _spindle(b,o:Vector3)->void:
	var pin:=Vector3(o.x,MILL_Y,-1.72)
	b.limb(pin-Vector3.BACK*.4,pin+Vector3.BACK*.73,.107,.126,IRON,8)
	b.hull(pin+Vector3.BACK*.74,Vector3(.085,.085,.065),BRASS,2,7)
	for i in [-1,1]:
		b.limb(pin,pin+Vector3(1.41*i,-1.72,0),.114,.129,PIER.darkened(.28),5)
		b.limb(pin,o+Vector3(i*1.27,2.56,-.93),.071,.086,PIER.darkened(.18),5)

func _gantry(b,o:Vector3)->void:
	var x:=o.x
	var beam:=Vector3(x,PULLEY_Y,-1.72)
	# The only pulleys are above the two pans. Their shared axle, support
	# braces and ropes are behind the playable plane, not false platforms.
	for dir in [-1.,1.]:
		var pillar:=beam+Vector3(3.09*dir,0,0)
		var foot:=Vector3(pillar.x,WET_Y-.18,pillar.z)
		b.box(foot-Vector3(.146,0,.12),pillar+Vector3(.146,.41,.205),PIER.darkened(.12))
		b.limb(pillar-Vector3.UP*1.1,pillar+Vector3(-1.25*dir,.03,0),.083,.06,PIER.darkened(.27),4)
		b.limb(pillar-Vector3.UP*2.29,beam-Vector3.UP*1.75,.104,.121,PIER.darkened(.28),5)
		for dy in [-.04,-.41,-2.34]:
			var sleeve:Vector3=pillar+Vector3.UP*dy
			b.box(sleeve-Vector3(.164,.05,.161),sleeve+Vector3(.164,.051,.218),IRON)
		var sheave:=Vector3(x+dir*40.5*U,PULLEY_Y,-.9)
		b.limb(sheave-Vector3.BACK*.85,sheave+Vector3.BACK*.065,.128,.143,IRON,9)
		b.hull(sheave+Vector3.BACK*.08,Vector3(.084,.084,.046),BRASS,1,7)
		b.limb(sheave,Vector3(x,1.59,-.94),.035,.036,ROPE,4)
		b.limb(pillar+Vector3.UP*.25,pillar+Vector3(-dir*.59,.25,0),.043,.027,PIER,5)
		b.limb(pillar+Vector3(-dir*.50,.25,.0),pillar+Vector3(-dir*.50,.064,.29),.015,.017,ROPE,4)
		_lamp(b,pillar+Vector3(-dir*.50,-.11,.29),.87)
	b.box(beam-Vector3(3.42,.104,.194),beam+Vector3(3.42,.122,.16),PIER.darkened(.22))
	b.limb(Vector3(x,WET_Y-.11,-1.67),Vector3(x,1.59,-1.67),.155,.104,IRON)
	b.limb(Vector3(x,1.59,-1.9),Vector3(x,1.59,-.81),.14,.11,IRON,8)
	b.hull(Vector3(x,1.59,-.78),Vector3(.076,.076,.04),BRASS,1,8)

func _reed_frond(b,start:Vector3,h:float,c:Color,id:int)->void:
	var last:=start
	var length:=clampi(int(h*4),3,7)
	for j in range(1,length+1):
		var t:=float(j)/length
		var p:=start+Vector3(h*.062*sin(4.*t+id),-h*t,.033*t)
		var off:=Vector3(.013*(1.-t*.61),0,0)
		b.quad(last-off,p-off,p+off,last+off,c.darkened(.07))
		var curl:=Vector3(.079 if posmod(j+id,2) else -.079,-.145,.01)
		b.tri(last,p+curl,p,c.lightened(.12 if j%3 else .0))
		last=p

func _drooping_tree(b,r:RandomNumberGenerator,x:float,base:float,high:float,c:Color,w:float,lush:bool)->void:
	var root:=Vector3(x,base,r.randf_range(-.46,.36))
	var knee:=Vector3(x+r.randf_range(-.25,.22),-.77,root.z+.053)
	var neck:=Vector3(x+r.randf_range(-.38,.43),1.13+r.randf_range(-.23,.45),root.z-.072)
	var crown:=Vector3(x+r.randf_range(-.36,.7),high,root.z-.013)
	b.limb(root,knee,w*1.27,w,c,5)
	b.limb(knee,neck,w,w*.67,c,5)
	b.limb(neck,crown,w*.68,w*.27,c,5)
	for d in [-1.,1.]:
		var mid:=neck+Vector3(d*r.randf_range(.49,1.03),r.randf_range(.46,.94),.08)
		var point:=mid+Vector3(d*r.randf_range(.56,1.37),r.randf_range(.14,.54),-.11)
		b.limb(neck,mid,w*.54,w*.26,c,5)
		b.limb(mid,point,w*.28,.011,c,4)
		var twig:=mid+Vector3(d*.13,.53,.052)
		b.limb(mid,twig,w*.188,.019,c,4)
		if not lush:continue
		for k in 3:
			var o:=point.lerp(mid,.35*k)+Vector3(.096*k,.15-.04*k,-.11)
			var tint:=c.lerp(LEAF,.44+r.randf_range(0,.19)).lightened(.09 if k==1 else .0)
			b.hull(o,Vector3(.69+.12*k,.23+.043*k,.38),tint,k,6)
			_reed_frond(b,o+Vector3(r.randf_range(-.34,.21),0,.2),r.randf_range(.47,1.47),tint,k+2)
	if lush:
		b.hull(crown,Vector3(1.49,.71,.79),c.lerp(LEAF,.42),5,7)
		b.hull(crown+Vector3(.52,-.44,0),Vector3(1.33,.48,.59),c.lightened(.065),1,6)

func _make_back_chunk(b,layer:int,id:int,r)->void:
	match layer:
		0:
			for j in 4:
				var x:float=(j+r.randf_range(.12,.85))*2.5
				_drooping_tree(b,r,x,-5.,4.,Color("#62908c").lightened(r.randf_range(.0,.025)),r.randf_range(.05,.13),false)
		1:
			for j in range(2+id%2):
				var x:float=(j+r.randf_range(.1,.9))*10./(2+id%2)
				var bark:=Color("#547776").lightened(r.randf_range(.0,.10))
				_drooping_tree(b,r,x,-5.,r.randf_range(2.74,3.73),bark,r.randf_range(.12,.27),false)
			if id==3:
				var c:=Color("#71918b")
				for k in 3:
					var o:=Vector3(2.+k*2.78,.39-k*.13,.41)
					b.box(o+Vector3(-.254,-4.,-.36),o+Vector3(.256,.31,.13),c)
					b.box(o+Vector3(-.319,.25,-.39),o+Vector3(.321,.36,.15),c.lightened(.03))
					if k==2:continue
					var last:=o+Vector3(.18,-.99,.01)
					for q in range(1,10):
						var ang:=PI-q*PI/9.
						var point:=o+Vector3(1.39+1.23*cos(ang),-.99+1.11*sin(ang)-.13*q/9.,.01)
						b.quad(last,point,Vector3(point.x,.51,.42),Vector3(last.x,.51,.42),c)
						last=point
		2:
			for j in range([2,2,1,2][id]):
				var x:float=[1.32,4.01,5.31,2.37][id]+j*4.78
				var c:=Color("#597b77").lightened(r.randf_range(.0,.055))
				_drooping_tree(b,r,x,-4.45,r.randf_range(3.12,3.86),c,r.randf_range(.093,.175),true)
		3:
			var o:=Vector3(2.+id*2.,3.65,.0)
			var end:=o+Vector3(1.73,-.27,.27)
			b.limb(o+Vector3(-1.01,.54,0),end,.17,.047,Color("#243c3e"))
			for k in (2 if id==2 else 4):
				var s:=o+Vector3(.47*k,-.14*k,.08)
				b.hull(s,Vector3(.89,.51,.43),Color("#25473f").lightened(k*.014),k,6)
				if k%2:_reed_frond(b,s,r.randf_range(.8,1.55),Color("#31534c"),id+k)

