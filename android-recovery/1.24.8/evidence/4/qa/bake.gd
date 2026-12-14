extends SceneTree
## Bake from 1.24.8 Woodland and the new map, not from the staged output.
## Coordinates below are in logical screen units with positive Y pointing up.
const Ink=preload("res://minigames/dark_ruins/game/watcher_ascent_art.gd").Ink
const G="res://minigames/dark_ruins/game/"
const STONE=Color("#485661")
const SHALE=Color("#687782")
const SLATE=Color("#445665")
const LIP=Color("#899493")
const SEAM=Color("#202d33")
const WOOD=Color("#574235")
const PALE=Color("#996f4b")
const BEAM=Color("#3f3430")
const IRON=Color("#343d42")
const FLAME=Color("#e4ac62")
const CHALK=Color("#fff0bc")
const PITCH=.154166667
const UNIT=.035
var m:=StandardMaterial3D.new()
var wood:Node3D
var old:Node3D
var data:Dictionary
var b:=Ink.new()
var parts:=0
var tris:=0
var rng:=RandomNumberGenerator.new()

func _initialize()->void:
	var output:=OS.get_cmdline_user_args()[0]+"/overlay/minigames/dark_ruins/game/"
	data=load(output+"map_storm.gd").new().build()
	old=load(G+"woodland_5.scn").instantiate()
	wood=Node3D.new()
	wood.name="Woodland"
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	for n in ["Border_180","Embankment_961","Embankment_2648","Moorings_5851","Runoff_1326","Wreck_632","Rubble_775","Rushes_3640","GreyStones_5795","Garlands_6155"]:
		_keep(n)
	for p:Dictionary in data.platforms:
		if p.kind=="shelf":
			if old.has_node(NodePath(p.prop)):
				_keep(p.prop)
				continue
			var w:float=p.x1-p.x0
			match p.prop:
				"FloodPine_271": _pine(w)
				"SluicePier_2482": _pier(w,113.,true)
				"Spandrel_3030": _bridge(w,118.,false)
				"FloodCut_4818": _pier(w,101.,false)
				"CatchBay_4888": _rafts(w)
				"DyersCanal_5879": _market(w)
				"Cart_6764": _cart(w)
				"BelfryWalk_6837": _bridge(w,138.,true)
				_:push_error("Unassigned landing "+p.prop);quit(1);return
			_chalk(w)
			var obj:=_finish(p.prop,p.x0,-p.y)
			obj.set_meta("walk_span",Vector3(p.x0,p.x1,p.y))
		if p.kind=="floor":_ground(p)
		if p.kind=="moving":_deck(p)
	for g in data.gaps:_stream(g)
	_machine()
	_scenery()
	_hinterland()
	var scene:=PackedScene.new()
	var err:=scene.pack(wood)
	assert(err==OK)
	err=ResourceSaver.save(scene,output+"woodland_5.scn",ResourceSaver.FLAG_COMPRESS)
	assert(err==OK)
	print("Baked ",parts," groups, ",tris," new triangles plus heritage buildings and boundary details")
	old.free()
	wood.free()
	quit()

func _keep(n:String)->void:
	var child:=old.get_node(n)
	child.owner=null
	old.remove_child(child)
	wood.add_child(child)
	child.owner=wood
	parts+=1

func _finish(n:String,x:float,y:float,dynamic:=false)->MeshInstance3D:
	var obj:=MeshInstance3D.new()
	obj.mesh=b.build(m)
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.name=n
	obj.position=Vector3(x,y,0)*UNIT
	obj.visible=not dynamic
	wood.add_child(obj)
	obj.owner=wood
	parts+=1
	tris+=b.idx.size()/3
	b=Ink.new()
	return obj
func v(x:float,y:float,z:float)->Vector3:
	return Vector3(x,y+z*PITCH,z)
func rect(x:float,y:float,w:float,h:float,z:float,col:Color,hi:=Color.TRANSPARENT)->void:
	b.face(v(x,y,z),v(x+w,y,z),v(x+w,y+h,z),v(x,y+h,z),col,hi)
func bar(x:float,y:float,u:float,t:float,w:float,z:float,col:Color)->void:
	var a:=v(x,y,z)
	var d:=v(u,t,z)
	var q:=Vector3(y-t,u-x,0).normalized()*w*.5
	b.face(a-q,d-q,d+q,a+q,col)
func rod(x:float,y:float,u:float,t:float,w:float,z:float,col:Color)->void:
	b.stem(v(x,y,z),v(u,t,z),w*.5,w*.5,col,5)
func peg(x:float,y:float,z:float,r:=1.1,c:=IRON)->void:
	b.gem(v(x,y,z),r,r,r*.48,c,6)
func arch(x:float,y:float,z:float,rx:float,ry:float,w:float,c:Color,seg:=16)->void:
	b.ring(x,y+z*PITCH,z,rx,ry,w,5.,c,seg,true)
func ring(x:float,y:float,z:float,r:float,w:float,c:Color,seg:=16)->void:
	b.ring(x,y+z*PITCH,z,r,r,w,3.,c,seg)
func _chalk(w:float)->void:
	for f in [2.1,5.8]:
		bar(f,-4.3,f+1.8,-.2,1.85,-7.4,CHALK)
		bar(w-f,-4.3,w-f-1.8,-.2,1.85,-7.4,CHALK)
func _plate(x:float,y:float,w:float,z:float,c:=STONE)->void:
	var n:=maxi(1,roundi(w/14.5))
	rect(x,y-5.5,w,5.5,z,SEAM)
	for j in n:
		var q:=x+w*j/n
		var face:=c.lightened(.048*(j%3))
		rect(q+.1,y-4.35,w/n-.23,4.,z+.4,face.darkened(.22),face)
		rect(q+.1,y-1.25,w/n-.35,1.12,z+.55,face.lightened(.19))
		if j%4==1:bar(q+.65,y-1.26,q+3.9,y-1.26,.54,z+.61,LIP)
func _board(x:float,y:float,w:float,z:float,c:=WOOD)->void:
	rect(x,y-6.,w,5.9,z,BEAM)
	rect(x+.2,y-4.2,w-.4,3.7,z+.5,c,c.lightened(.14))
	rect(x,y-1.35,w,1.35,z+.8,c.lightened(.33))
	for j in range(6,int(w),13):
		rect(x+j,y-4.45,.56,4.28,z+1.,BEAM)
		rect(x+j+1.1,y-3.18,3.7,.5,z+1.08,c.darkened(.2))

func _pine(w:float)->void:
	# A snapped trunk with a clean top and its roots anchored below the water.
	b.stem(v(-5,-57,-21),v(16,-11,-21),11,8,Color("#544136"),7)
	b.stem(v(-5,-58,-21),v(-19,-82,-21),10,4,Color("#493932"),7)
	for pair in [[-30,-42],[-18,-24],[-9,-84],[17,-58],[23,-79]]:
		b.stem(v(-4,-53,-22),v(pair[0],pair[1],-22),4.4,.3,Color("#423931"),5)
	b.stem(v(7,-24,-21),v(57,-10,-21),6,3.2,WOOD,6)
	for j in 4:
		var x:=11.+j*10.
		b.tri(v(x,-9,-20),v(x+6,-9,-20),v(x+11,-28-j*3,-20),Color("#292e2d"))
		b.stem(v(x,-11,-18),v(x+13,-28,-18),1.45,.3,Color("#403830"),4)
	rect(0,-11,w,10.7,-14,Color("#382f2b"),Color("#8d6b48"))
	for loc in [7.,26.,42.]:
		bar(loc,-7.,loc+9.,-6.4,1.15,-13,Color("#504235"))
		bar(loc+1.,-5.,loc+13.,-4.6,.5,-13,Color("#96784b"))
	for x in [0.,w-4.]:
		b.tri(v(x,-3,-14),v(x+4,-7,-14),v(x+8,-16,-14),Color("#614536"))
	for edge in [[0.,13.],[15.,41.],[42.,w]]:
		rect(edge[0],-2.,edge[1]-edge[0],1.86,-12,Color("#65846a"),Color("#a8ad81"))
	for piece in [[0,2,10],[36,37,47],[51,52,56]]:
		b.tri(v(piece[0],-1,-12),v(piece[1],-3.4,-12),v(piece[2],-1.3,-12),Color("#557762"))

func _pier(w:float,h:float,sluice:bool)->void:
	var mid:=w*.5
	var half:=w*(.29 if sluice else .34)
	rect(mid-half,-h,half*2,h-7,-21,SEAM,STONE)
	for j in range(0,10):
		var bottom:=-17.8-j*10.25
		if bottom < -h:break
		rect(mid-half+1.,bottom,half*2.-2.,9.8,-19,SEAM.lerp(STONE,.7),STONE.lightened(.033*(j%4)))
		if j%2==0:rect(mid+half*.2,bottom,.55,9.8,-18.9,SEAM)
	for x in [mid-half,mid+half-3]:
		rect(x,-h,3,h-7,-18,Color("#26383d"),Color("#61717b"))
	for side in [-1,1]:
		var u:float=mid+side*(half-.9)
		bar(u,-22.,mid+side*(mid-3.),-5,4.,-15,STONE)
		rect(u-1.4,-13.,2.8,6.,-14,IRON)
	if sluice:
		for j in 4:
			var y:=-28.-j*12.5
			rect(mid-6.5,y,13.,6.,-14,SEAM)
			rect(mid-5.8,y+.6,11.6,4.58,-13.9,IRON)
			peg(mid-4,y+3.,-13.4,.62,LIP)
			peg(mid+4,y+3.,-13.4,.62,LIP)
	else:
		for j in 3:
			var d:=.75+j*2.2
			bar(mid-6.-d,-10.,mid+7.-d,-58.,1.5,-14.,Color("#466462").darkened(.08*j))
		for j in 5:
			var d:=.75+j*4.3
			b.tri(v(mid-7.,-14.-d,-13.),v(mid-13.,-17.-d,-13.),v(mid-5.,-21.-d,-13.),Color("#547267"))
	rect(3,-10,w-6,5,-13,SEAM,STONE)
	_plate(0,0,w,-11,SHALE)
func _bridge(w:float,h:float,lofty:bool)->void:
	var u:=w*.5
	var footing:=-38. if lofty else -31.
	var radius:=u-6.
	if lofty:
		_gable(u,3.,-57.,55.)
	else:
		for side in [-1,1]:
			var x:float=u+side*(u-7.)
			b.stem(v(x,-72.,-30),v(x-side*11.,-56.,-30),3.8,1.,Color("#3b4338"),5)
			b.stem(v(x,-68.,-30),v(x+side*14.,-78.,-30),3.1,.6,Color("#394137"),5)
	for x in [1.,w-13.]:
		rect(x,-h,12.,h+footing+1.,-23,SEAM,STONE)
		for j in range(4):
			rect(x+.4,footing-16*j-16.,11.2,15.42,-20,SEAM,STONE.darkened(.072*j))
		rect(x-1.,footing-4.,14.,4.75,-17.,IRON,SHALE)
		rect(x+2.,-h+12.,1.65,h+footing-17.,-16.,Color("#374c51"))
	for j in 18:
		var a:=PI*(j+.045)/18.
		var d:=PI*(j+.955)/18.
		var p:=v(u+cos(a)*radius,footing+sin(a)*(-footing-12.),-18)
		var q:=v(u+cos(d)*radius,footing+sin(d)*(-footing-12.),-18)
		b.face(p,q,v(u+cos(d)*(u-1.),-4.5,-18),v(u+cos(a)*(u-1.),-4.5,-18),STONE.darkened(.09),STONE.lightened(.015*(j%3)))
	arch(u,footing,-14.,radius+1.,-footing-11.,6.5,SHALE,18)
	rect(u-3.1,-19.,6.2,11.7,-12.8,STONE,LIP)
	rect(.3,-8.,w-.6,4.,-11.9,SEAM,STONE)
	_plate(0,0,w,-11,SHALE)

func _gable(u:float,y:float,z:float,w:float)->void:
	# The two bell slits, west one empty, carry across to chapter six.
	var half:=w*.5
	rect(u-half,y-6,w,39.,z,Color("#31414b"),Color("#455963"))
	for q in [-1.,1.]:
		var c:float=u+q*11.2
		rect(c-7.1,y+4.,14.2,16.,z+.7,Color("#14252d"))
		for j in 9:
			var a:=PI*j/9.
			var d:=PI*(j+1)/9.
			b.tri(v(c,y+20,z+.7),v(c+cos(a)*7.1,y+20.+sin(a)*8.,z+.7),v(c+cos(d)*7.1,y+20.+sin(d)*8.,z+.7),Color("#14252d"))
		arch(c,y+20.,z+1.4,9.1,10.,2.4,Color("#6d7980"),10)
		for side in [-1.,1.]:
			rect(c+side*8.1-1.25,y+4.,2.5,16.,z+1.4,STONE,SHALE)
		rect(c-.52,y+16.,1.,9.,z+1.6,Color("#776553"))
		rect(c-5.,y+24.,10.,1.1,z+1.3,Color("#564d40"))
		if q<0:
			bar(c,y+16.2,c-1.5,y+14.6,.7,z+2.,Color("#776553"))
			continue
		b.face(v(c-4.7,y+10,z+2),v(c+4.7,y+10,z+2),v(c+2.4,y+19,z+2),v(c-2.4,y+19,z+2),Color("#bb7744"),Color("#6f533e"))
		rect(c-5.6,y+9,11.2,1.7,z+2.3,Color("#a86842"),FLAME)
		rect(c-2.3,y+11,1.,6.6,z+2.4,FLAME)
		peg(c,y+7.5,z+2.,1.2,Color("#9d7142"))
	rect(u-half-1.,y+31.,w+2.,2.5,z+2.8,IRON,SHALE)
	rect(u-half-1.,y+2.3,w+2.,2.6,z+2.8,IRON,SHALE)
	b.tri(v(u-half-2.,y+33.,z),v(u+half+2.,y+33.,z),v(u,y+52.,z),Color("#404d54"))
	for q in [-1.,1.]:
		var x:float=u+q*(half+5.)
		bar(u,y+52.,x,y+30.,4.8,z+1.,SEAM)
		bar(u,y+54.,x,y+32.,2.1,z+2.,SHALE)
		bar(u,y+50.,u+q*19.,y+34.,1.3,z+1.5,Color("#6e6352"))
	rect(u-1.,y+34.,2.,15.,z+1.8,BEAM)
	peg(u,y+40.,z+3.,2.,FLAME)
	rect(u-1.3,y+54.,2.6,6.,z+2.,IRON)
	peg(u,y+61.,z+3.,1.8,Color("#956747"))

func _rafts(w:float)->void:
	# The long timber teeth of the flood rack curl under the running board.
	for i in 6:
		var x:float=3.+i*(w-6.)/5.
		rod(x,-4.,x-13.,-84.,5.,-24.,WOOD.lerp(BEAM,i/7.))
		rod(x-1.,-4.,x-13.,-74.,1.1,-20.,Color("#797158"))
	rect(0,-31,w-2.,4.,-18.,BEAM,WOOD)
	bar(3.,-9.,w-8.,-41.,4.,-15.,Color("#755644"))
	bar(5.,-8.,w-8.,-39.,.7,-14.,Color("#977252"))
	for i in 3:
		var y:float=-11.-i*2.6
		bar(-3.,y,11.,y+2.,1.2,-13.,Color("#a69570"))
		bar(w-10.,y,w,y-1.,1.2,-13.,Color("#8c7e67"))
	_board(0,0,w,-11.,Color("#806144"))
func _market(w:float)->void:
	for u in [4.,w-4.]:
		rect(u-3.,-120.,6.,116.,-24.,SEAM,Color("#725843"))
		rect(u-2.4,-54.,.95,41.,-22.,Color("#826951"))
		rect(u-3.8,-48.,7.6,5.,-21.,IRON,Color("#515558"))
		bar(u,-29.,w*.25 if u<10. else w*.75,-8.,4.,-22.,WOOD)
		peg(u,-29.,-20.,1.,SHALE)
	rect(1.,-39.,w-2.,3.,-23.,Color("#3a312b"),WOOD)
	rect(2.,-16.,w-4.,2.5,-21.,BEAM,PALE)
	# Indigo ribbons hung from the same roof as the walkable awning.
	for i in 5:
		var x:float=14.+i*10.5
		var y:float=-38.-[6.,18.,3.,12.,9.][i]
		var col:Color=[Color("#53535c"),Color("#72524a"),Color("#414d50"),Color("#65504b"),Color("#7c715d")][i]
		b.face(v(x-5.,y,-19.),v(x+3.,y+1.,-19.),v(x+8.,-16.,-19.),v(x,-16.,-19.),col.lightened(.085),col.darkened(.23))
		bar(x-4.,y+3.,x+3.,y+4.,.8,-18.8,col.lightened(.24))
	var n:=9
	for j in n:
		var a:=w*j/n
		var f:=w*(j+1)/n
		var c:Color=(Color("#a06d54") if j%2==0 else Color("#c7a37b")).darkened(.065*(j%3))
		b.face(v(a+.85,-13.,-13.),v(f+.85,-13.,-13.),v(f,0,-13.),v(a,0,-13.),c.darkened(.087),c.lightened(.132))
		b.tri(v(a+.85,-13.,-13.),v(f+.85,-13.,-13.),v((a+f)*.5,-(15. if j%3==1 else 16.),-13.),c.darkened(.17))
		rect(a+.84,-12.,f-a,.92,-12.7,c.lightened(.24))
		rect(a+.84,-11.,.52,9.,-12.7,c.darkened(.1))
	rect(0,-1.4,w,1.4,-11.,Color("#c8ac80"),Color("#dbbc85"))
func _cart(w:float)->void:
	# A brewer's wagon caught in the fallen lock. Wheel centres project onto
	# the remaining joists, leaving unmistakable holes on either side.
	for x in [6.,w-8.]:
		rect(x-3.,-135.,6.,99.,-25.,SEAM,WOOD)
		rect(x-4.5,-58.,9.,4.,-23.,IRON,Color("#5f635d"))
		bar(x,-80.,w-x,-40.,3.6,-24.,Color("#443a34"))
	rect(-1.,-45.,w+2.,4.,-22.,IRON,WOOD)
	rect(.7,-41.,w-1.4,2.1,-21.,Color("#8a7357"))
	rect(4.,-24.,w-8.,15.,-19.,BEAM,WOOD)
	for i in 4:
		rect(2.,-20.+i*4.1,w-4.,3.6,-18.,WOOD,PALE)
	for x in [5.,w*.5,w-5.]:
		rect(x-1.3,-21.,2.6,18.,-16.,IRON,SHALE)
		peg(x,-7.,-15.,.75,LIP)
		peg(x,-17.,-15.,.75,LIP)
	for x in [10.5,w-10.5]:
		for i in 5:
			var d:=PI*i/5.
			bar(x-cos(d)*8.,-31.-sin(d)*8.,x+cos(d)*8.,-31.+sin(d)*8.,1.2,-17.,Color("#927454"))
		ring(x,-31.,-14.,10.2,2.2,Color("#77634d"))
		ring(x,-31.,-13.4,10.7,1.05,SHALE)
		peg(x,-31.,-12.,3.5,Color("#72513d"))
		peg(x,-31.,-9.,1.6,LIP)
	_board(0,0,w,-11.,Color("#79533b"))
func _ground(p:Dictionary)->void:
	# One mesh per short sightline; no second platform mesh.
	var n:=ceili((p.x1-p.x0)/220.)
	for i in n:
		var x:float=lerpf(p.x0,p.x1,float(i)/n)
		var w:float=(p.x1-p.x0)/n
		rng.seed=roundi(x*100)+55349
		if x>=5050.:_street(w,10.,x)
		else:_bank(w,10.,x)
		_finish("Course_%d_%02d"%[p.x0,i],x,-p.y)
func _bank(w:float,z:float,x:float)->void:
	var damp:=smoothstep(620.,1630.,x)*(1.-smoothstep(3390.,4920.,x))
	var top:=Color("#58795a").lerp(Color("#4e7066"),damp)
	var turf:=Color("#3a654e").lerp(Color("#395650"),damp)
	rect(0,-212,w,212,z-10.,Color("#11222c"),Color("#203e42"))
	var n:=maxi(2,ceili(w/17.))
	var a:=0.
	var f:float=-30.-rng.randf()*21.
	for i in n:
		var d:=minf(w,w*(i+1.+rng.randf_range(-.32,.29))/n) if i<n-1 else w
		var k:=maxf(a+1.,minf(d-1.,lerpf(a,d,rng.randf_range(.27,.84))))
		var h:float=-31.-rng.randf()*21.
		var c:=Color("#19313a").lerp(Color("#27464a"),rng.randf()*.89)
		b.tri(v(a,-5.,z-7.),v(k,-8.,z-7.),v(a,f,z-7.),c.darkened(.12))
		b.face(v(a,f,z-7.),v(d,h,z-7.),v(d,-5.,z-7.),v(k,-8.,z-7.),c.darkened(.23),c)
		b.tri(v(a,f,z-7.),v(d,h,z-7.),v(k,maxf(f,h)-rng.randf_range(7.,18.),z-7.),c.darkened(.25))
		if i%3==0:bar(k,-9.,lerpf(k,d,.42),-24.,.8,z-5.,Color("#32524e"))
		b.face(v(a,-10.-rng.randf()*2.,z-3.),v(d,-10.-rng.randf()*3.,z-3.),v(d,-4.,z-3.),v(a,-4.,z-3.),Color("#203e38"),Color("#36554b"))
		a=d
		f=h
	rect(0,-7.,w,6.55,z-1.,turf.darkened(.21),turf)
	rect(0,-2.6,w,2.6,z,top.darkened(.11),top)
	rect(0,-.9,w,.9,z+.1,top.lightened(.13))
	for j in maxi(1,int(w/6.2)):
		var u:=rng.randf_range(1.,w-4.)
		var l:=minf(rng.randf_range(1.3,8.5),w-u)
		var y:float=-rng.randf_range(.5,6.7)
		rect(u,y,l,.63,z+.3,top.lerp(turf,rng.randf()).lightened(.10 if j%4==0 else .0))
		if j%3==1:b.tri(v(u,y,z+.4),v(u+1.4,y,z+.4),v(u+1.,y-2.7,z+.4),turf.darkened(.24))
	for j in maxi(1,int(w/39.)):
		var u:=rng.randf_range(5.,w-5.)
		for i in 5:
			var q:=u+rng.randf_range(-3.,3.)
			var h:float=rng.randf_range(1.5,5.1)
			b.tri(v(q,-.2,-8.),v(q+1.2,-.25,-8.),v(q-h*.68,h,-8.),top.lerp(turf,rng.randf()))
	# Irregular rainy clefts interrupt the rock beneath long straight banks.
	# These outwash fans are recessed under the lip, not apparent platforms.
	if w>102.:
		var wx:=rng.randf_range(22.,w-38.)
		for j in 4:
			var cut_x:=wx+j*4.2
			var h:=rng.randf_range(12.,35.)
			b.tri(v(cut_x,-9.,z-.6),v(cut_x+4.,-9.,z-.6),v(cut_x-7.,-h,z-.6),Color("#263f3f"))
			bar(cut_x+.8,-10.,cut_x-6.5,-h,.63,z-.35,Color("#41655b"))
		for q in 3:
			var u:=wx+q*5.7+1.
			var h:=rng.randf_range(8.,18.)
			bar(u,-7.,u+1.,-h,1.24,z,Color("#393c32"))
			bar(u+1.,-h,u-2.,-h-5.,.84,z,Color("#55483a"))
func _street(w:float,z:float,x:float)->void:
	var sh:=smoothstep(5050.,6050.,x)
	var top:=Color("#596960").lerp(Color("#5c6971"),sh)
	var wall:=Color("#2b4244").lerp(Color("#304149"),sh)
	rect(0,-230,w,230,z-8.,Color("#122631"),Color("#1a2f3a"))
	for j in 6:
		var y:float=-17.6-j*9.6
		var a:=0.
		while a<w-.05:
			var span:=minf(w-a,rng.randf_range(13.5,26.5))
			var c:=wall.darkened(.06*j+rng.randf()*.135)
			rect(a+.08,y,maxf(.01,span-.23),9.1,z-7.,Color("#142832").lerp(c,.55),c)
			if j<2:rect(a+.15,y+8.5,maxf(.01,span-.6),.58,z-6.8,c.lightened(.085))
			a+=span
	rect(0,-10.,w,4.,z-5.,Color("#192f35"),Color("#394948"))
	if x<5450. and w>90.:
		var count:=roundi(w/58.)
		var lift:=w/count
		for k in count:
			var c:float=(k+.5)*lift
			var r:=lift*.35
			rect(c-r,-101.,r*2.,67.,z-4.,Color("#132631"),Color("#162b35"))
			for j in 12:
				var a:=PI*j/12.
				var d:=PI*(j+1)/12.
				b.tri(v(c,-34.,z-4.),v(c+cos(a)*r,-34.+sin(a)*17.,z-4.),v(c+cos(d)*r,-34.+sin(d)*17.,z-4.),Color("#162b35"))
			arch(c,-34.,z-3.,r+1.6,20.,4.3,Color("#354c51"),12)
			rect(c-2.35,-20.,4.7,7.,z-2.,Color("#3d5459"),Color("#53686b"))
			for side in [-1.,1.]:rect(c+r*side-1.8,-68.,3.6,34.,z-2.7,Color("#1b3038"),Color("#354c51"))
	elif w>75. and (x<6020. or (x>6200. and x<6400.) or x>6980.):
		var c:=rng.randf_range(18.,w-18.)
		rect(c-11.,-27.,22.,13.,z-4.,Color("#10242b"))
		for j in 6:rect(c-10.+j*3.8,-27.,1.55,13.,z-3.,Color("#253941"),Color("#43565a"))
		rect(c-12.,-15.,24.,2.,z-2.,Color("#394d54"))
		rect(c-12.,-28.,24.,2.,z-2.,Color("#283e46"))
	rect(0,-6.75,w,3.,z-1.,Color("#334348"),Color("#49595e"))
	_plate(0.,0.,w,z,top)
	for j in int(w/23.):
		var u:=rng.randf_range(1.5,w-9.)
		rect(u,-.7,rng.randf_range(1.1,6.2),.58,z+1.,LIP)

func _deck(p:Dictionary)->void:
	var w:float=p.x1-p.x0
	if p.vertical:
		# Steel yoke under the cradle. The crank pin runs horizontally through
		# this slot: its vertical centre and the deck always move together.
		for u in [w*.5-17.,w*.5+17.]:
			rect(u-1.2,-30.,2.4,27.,-25.,IRON,SHALE)
			peg(u,-26.,-23.,1.05,LIP)
			peg(u,-4.,-9.,1.05,LIP)
			rect(u-2.,-11.,4.,4.,-17.,IRON,Color("#737568"))
		for y in [-31.,-23.]:
			rect(w*.5-18.,y,36.,2.2,-25.,IRON,SHALE)
			rect(w*.5-17.,y+1.57,34.,.62,-23.,LIP)
		rect(2.,-9.,w-4.,5.,-18.,IRON,SHALE)
		_board(0,0,w,-11.,Color("#7a563d"))
	elif p.get("fragile",false):
		# The light wood exposes its grain. A dark diagonal crack and torn
		# underside signal failure before the player's first contact.
		_board(0,0,w,-11.,Color("#a67b53"))
		for u in [2.,w-7.]:
			rect(u,-8.,4.,7.,-9.,BEAM,WOOD)
			peg(u+2.,-6.5,-8.,.89,IRON)
		for j in 7:
			var u:=11.+j*4.
			b.tri(v(u,-5.,-12.),v(u+3.5,-5.,-12.),v(u+1.,-10.-(j*7)%5,-12.),Color("#75503a").lightened(.03*(j%3)))
		bar(24.,-.08,20.,-3.,1.9,-8.,SEAM)
		bar(20.,-3.,27.,-6.,1.8,-8.,SEAM)
		bar(32.,-.8,29.,-4.,1.,-8.,SEAM)
	else:
		# Cable tram: runners ride the taut line above both banks.
		for u in [w*.5-16.,w*.5+16.]:
			rect(u-1.3,-8.,2.6,8.,-13.,IRON,SHALE)
			rod(u,-6.,u,46.,1.22,-14.,Color("#887859"))
			peg(u,46.,-14.,3.25,Color("#524941"))
			peg(u,46.,-12.,1.43,Color("#b1936a"))
			rect(u-2.,41.,4.,2.55,-12.,IRON,SHALE)
		rect(6.,42.,w-12.,2.,-16.,BEAM,Color("#7e684f"))
		b.face(v(5.,-11.,-16.),v(w-5.,-11.,-16.),v(w,-4.,-16.),v(0,-4.,-16.),BEAM,WOOD)
		_board(0,0,w,-11.,Color("#866443"))
		for u in [9.,w-10.]:
			rect(u,-10.5,1.7,10.,-9.5,IRON,SHALE)
	_chalk(w)
	_finish("Deck_%d"%int(p.x0),0.,0.,true)
func _machine()->void:
	# A cable crossing with two actual bank anchors.
	for x in [-71.,71.]:
		var sign_x:=signf(x)
		rect(x-3.,-5.,6.,55.,-38.,BEAM,Color("#785846"))
		bar(x,34.,x+sign_x*16.,-4.,3.7,-37.,WOOD)
		rect(x-5.,1.,10.,7.,-34.,IRON,STONE)
		rect(x-5.,42.,10.,6.,-34.,IRON,STONE)
		rect(x-4.,50.,8.,2.,-34.,STONE,LIP)
		peg(x,46.,-30.,4.,Color("#544331"))
		peg(x,46.,-27.,1.65,Color("#b49a6e"))
		for j in 3:rect(x-3.5,12.+j*1.7,7.,1.18,-34.,Color("#8c7855"))
	bar(-71.,46.,71.,46.,1.37,-28.,Color("#574c3e"))
	bar(-71.,46.45,71.,46.45,.58,-27.8,Color("#99917b"))
	_finish("CableMoorings",1139.,-30.)
	# Wheel mill. Moving parts are centred about the axle; compensating the
	# camera tilt at the node instead of the vertices keeps the pin precise.
	for j in 12:
		var a:=TAU*j/12.
		var end:=Vector2.from_angle(a)
		var side:=end.orthogonal()
		bar(0,0,end.x*40.,end.y*40.,3.1,0.,Color("#503d35"))
		bar(end.x*9.,end.y*9.,end.x*38.,end.y*38.,1.,.11,Color("#76563f"))
		b.face(v(end.x*41.-side.x*4.,end.y*41.-side.y*4.,.15),v(end.x*41.+side.x*4.,end.y*41.+side.y*4.,.15),v(end.x*46.+side.x*4.,end.y*46.+side.y*4.,.15),v(end.x*46.-side.x*4.,end.y*46.-side.y*4.,.15),Color("#433833"),Color("#765644"))
		peg(end.x*38.,end.y*38.,1.6,1.24,Color("#908579"))
	ring(0,0,.48,41.,6.,Color("#624634"),36)
	ring(0,0,.77,40.,1.8,Color("#424844"),36)
	ring(0,0,.97,36.,1.54,Color("#8a7056"),36)
	ring(0,0,1.2,16.,3.9,Color("#695443"),24)
	peg(0.,0.,1.9,7.,IRON)
	peg(0.,0.,5.9,3.4,Color("#928a79"))
	var wheel:=_finish("MillWheel",2358.,21.)
	wheel.position+=Vector3(0.,-38.*PITCH,-38.)*UNIT
	peg(0.,0.,0.,3.,Color("#9d7754"))
	peg(0.,0.,1.8,1.77,Color("#caa779"))
	var pin:=_finish("CrankPin",2372.,21.)
	pin.position+=Vector3(0.,-22.*PITCH,-22.)*UNIT
	# Darken the wheel against an octagonal water house and two slate wings.
	var z:=-80.
	rect(-55.,-66.,110.,122.,z,Color("#20343b"),Color("#455358"))
	b.tri(v(-55,56,z),v(55,56,z),v(-4,83,z),Color("#3f4b50"))
	for j in 12:
		var y:=6.*j-11.
		rect(-53.,y,106.,.6,z+.2,Color("#344248"))
	for side in [-1.,1.]:
		var x:float=side*52.
		bar(-4.,84.,x+7.*side,54.,5.2,z+2.,Color("#26373c"))
		bar(-4.,86.,x+7.*side,56.,1.16,z+3.,Color("#6f7e81"))
		rect(x-2.5,-65,5.,122.,z+1.,BEAM,Color("#50463f"))
		bar(x,36.,x*.25,56.,3.1,z+2.,Color("#473d37"))
		rect(x-3.5,-15.,7.,5.,z+3.,IRON,STONE)
	rect(-56.,53.,112.,4.,z+2.1,SEAM,Color("#614d3f"))
	arch(-3.,65.,z+3.,6.,7.,1.5,Color("#807567"),10)
	rect(-8.,59.,10.,8.,z+2.,Color("#7c5338"),Color("#d19b59"))
	rect(-3.7,59.,1.4,10.,z+3.,BEAM)
	rect(-7.9,62.4,9.8,1.3,z+3.,BEAM)
	for u in [-28.,28.]:
		rect(u-1.9,-57.,3.8,102.,-52.,SEAM,IRON)
	for u in [51.,95.]:
		rect(u-2.4,-74.,4.8,75.,-23.,SEAM,Color("#55423a"))
		bar(u,-22.,u+14. if u<77 else u-14.,0.,3.4,-22.,WOOD)
		rect(u-3.,-3.,6.,3.,-21.8,BEAM,WOOD)
	_finish("MillHouse",2358.,21.)
func _stream(g:Dictionary)->void:
	var x:float=g.a+20.
	var w:float=g.width
	var c:=Color("#31545b") if x<5090. else Color("#364e56")
	rng.seed=roundi(x)+1306
	var beyond:=-34. if absf(x-1080.)<.1 or absf(x-3006.)<.1 else -2.
	rect(0.,-204.,w,204.+beyond,-100.,Color("#112632"),Color("#31515a"))
	if x>5500.:
		# A recessed wet quay joins the far ends of the street. Push its
		# masonry behind props but ahead of the bases of the parallax houses.
		rect(0.,-60.,w,60.,-26.,Color("#152832"),Color("#293d44"))
		for j in 4:
			var y:=-13.-8.85*j
			var u:=0.
			while u<w-.01:
				var k:=minf(w-u,rng.randf_range(15.,24.))
				rect(u+.1,y,maxf(.1,k-.32),8.5,-25.5,Color("#21353e"),Color("#30434a").darkened(.022*j))
				u+=k
		rect(0.,-5.,w,5.,-25.,Color("#283942"),Color("#3c5056"))
		for side in [0.,w-6.]:
			rect(side,-44.,6.,38.,-24.,Color("#182f39"),Color("#405154"))
		for j in range(0,int(w),14):
			bar(j,-2.,minf(w,j+10.),-2.,.55,-24.5,Color("#5d6c72"))
	elif beyond< -10.:
		for j in 16:
			var u:=rng.randf_range(.7,w-8.)
			var y:=rng.randf_range(-43.,beyond)
			rect(u,y,minf(w-u,rng.randf_range(6.,16.)),.52,-98.,Color("#48636a"))
	else:
		for side in [-1.,1.]:
			var corner:float=0. if side<0 else w
			var inner:float=corner-side*w*.19
			b.face(v(corner,-44.,-96.),v(inner,-44.,-96.),v(inner,-18.,-96.),v(corner,-3.,-96.),Color("#203943"),Color("#294749"))
			b.tri(v(inner,-44.,-95.),v(inner,-18.,-95.),v(inner-side*.08*w,-33.,-95.),Color("#233c44"))
		for j in int(w*.27):
			var u:=rng.randf_range(.7,w-6.)
			var y:=rng.randf_range(-43.,-16.)
			rect(u,y,minf(w-u,rng.randf_range(2.,9.)),.52,-92.,Color("#45656a").darkened(rng.randf()*.14))
	rect(0.,-205.,w,162.,-5.,Color("#0f2330"),c)
	rect(0.,-53.,w,10.,-4.9,c,Color("#4b7175"))
	for i in int(w*.72):
		var a:=rng.randf_range(0.,w-3.)
		var y:=-43.-pow(rng.randf(),2.)*37.
		var s:=minf(w-a,rng.randf_range(1.3,13.))
		var col:=c.lightened(rng.randf_range(.08,.46)*(1.-smoothstep(45.,70.,-y)))
		rect(a,y,s,rng.randf_range(.23,.83),-4.5-i*.002,col)
	for i in int(w*.08):
		var a:=rng.randf_range(.3,w-6.)
		b.tri(v(a,-43.,-4.),v(a+5.,-43.,-4.),v(a+3.5,-41.-rng.randf()*1.7,-4.),Color("#698989"))
	_finish("RainChannel_%d"%int(x),x,-g.y)

func _scenery()->void:
	# Support the paired arrow housings with one raised truss.
	for x in [-81.,73.]:
		rect(x-3.1,-5.,6.2,103.,-42.,SEAM,Color("#615341"))
		rect(x-4.2,-2.,8.4,14.,-40.,IRON,STONE)
		bar(x,57.,x-signf(x)*30.,92.,4.5,-40.,WOOD)
		rect(x-4.,83.,8.,11.,-39.,IRON,STONE)
		for i in 3:rect(x-3.6,19.+i*1.65,7.2,1.1,-40.,Color("#938269"))
		peg(x,90.,-38.,1.64,Color("#9b896d"))
	rect(-88.,92.,168.,4.,-39.,BEAM,Color("#755640"))
	rect(-88.,96.,168.,1.33,-37.,LIP)
	for x in [-33.,33.]:
		rect(x-3.,85.,6.,10.,-33.,SEAM,IRON)
		peg(x,91.,-31.,2.,Color("#827864"))
	_finish("RainGallery",4101.,-32.)
	# Two weights from different structures: a root-caught block by the
	# decoy, and an abandoned freight crane at the upper weir.
	var c:=Color("#403d33")
	b.stem(v(39.,-9.,-52.),v(35.,64.,-52.),8.,5.4,c,6)
	b.stem(v(35.,63.,-52.),v(12.,84.,-52.),5.7,4.,c,6)
	b.stem(v(12.,84.,-52.),v(-31.,79.,-52.),4.8,.58,c,5)
	b.stem(v(18.,79.,-52.),v(-1.,101.,-52.),3.,.3,c,5)
	rod(.5,80.,0.,64.,1.6,-50.,Color("#876c4a"))
	_finish("OmenSnare",3470.,0.)
	rect(37.,-4.,9.,100.,-42.,Color("#423832"),Color("#624938"))
	rect(34.,-3.,15.,14.,-41.,IRON,STONE)
	rect(-9.,84.,57.,6.,-40.,WOOD,Color("#835f42"))
	bar(42.,43.,5.,86.,5.,-39.,WOOD)
	rect(35.,76.,13.,7.,-38.,IRON,STONE)
	peg(.5,86.,-36.,5.,BEAM)
	peg(.5,86.,-32.,2.7,LIP)
	rod(0.,84.,0.,63.,1.5,-37.,PALE)
	rect(29.,-4.,9.,27.,-29.,BEAM,WOOD)
	peg(33.,19.,-26.,6.,IRON)
	peg(33.,19.,-22.,1.85,LIP)
	_finish("WeightCrane",4620.,0.)

func _hinterland()->void:
	# The cable crossing cuts across a cascade, not a chamber of still sky.
	# Draw in the dip between the near pines and the moving ferry rig.
	var z:=-112.
	rng.seed=6102
	for loc in [812.,1090.,1325.]:
		var x:float=-136.
		var h:=rng.randf_range(40.,80.)
		while x<146.:
			var u:=x+rng.randf_range(15.,39.)
			var k:=rng.randf_range(.28,.66)
			var n:=clampf(h+rng.randf_range(-19.,18.),33.,78.)
			var offset:=rng.randf_range(-11.,5.)
			var c:=Color("#2e484d").lerp(Color("#40545b"),rng.randf())
			b.face(v(x,-104.,z),v(u,-104.,z),v(u,n,z),v(x,h,z),Color("#233f47"),c.darkened(.15))
			b.face(v(x-offset,-92.,z+.5),v(u-offset,-92.,z+.5),v(u,n-6.,z+.5),v(x,h-6.,z+.5),Color("#25434b"),c)
			b.tri(v(x-offset,-65.,z+1.),v(lerpf(x,u,k),lerpf(h,n,k)-12.,z+1.),v(u,n-7.,z+1.),c.darkened(.17))
			bar(x,h-1.,u,n-1.,2.3,z+1.,Color("#455e5d"))
			x=u
			h=n
		_finish("Floodwall_%d"%int(loc),loc,-41. if loc<1250. else -78.)
	for pair in [[895.,17.,12.],[1032.,21.,18.],[1095.,53.,6.],[1167.,13.,10.],[1358.,34.,-27.]]:
		var w:float=pair[1]
		var offset:=rng.randf_range(7.,14.)
		z=-102.
		# Buttresses frame each break in the sill. Never start a tongue
		# of water against open sky, even when seen from below the bank.
		var l:=rng.randf_range(8.,20.)
		var u:=w+rng.randf_range(8.,22.)
		b.face(v(-l-10.,-80.,z-4.),v(u+8.,-80.,z-4.),v(u,3.,z-4.),v(-l,3.,z-4.),Color("#273e46"),Color("#3b5459"))
		b.tri(v(-l-7.,-59.,z-3.9),v(-l,4.,z-3.9),v(-2.,4.,z-3.9),Color("#314950"))
		b.tri(v(u+1.,-55.,z-3.8),v(u,4.,z-3.8),v(w-2.,4.,z-3.8),Color("#334d54"))
		b.tri(v(-l,3.,z-3.),v(-l*.54,7.,z-3.),v(3.,2.8,z-3.),Color("#496467"))
		b.tri(v(u,3.,z-3.),v((u+w)*.5,5.4,z-3.),v(w-2.,2.9,z-3.),Color("#415f60"))
		rect(-2.,-.5,w+4.,4.,z-1.,Color("#5d777a"),Color("#587677"))
		# Cold chalk along the lip, green-blue shadows between ribbons.
		b.face(v(-offset,-118.,z),v(w-offset,-118.,z),v(w,0.,z),v(0.,0.,z),Color("#2f535b"),Color("#678485"))
		for j in maxi(2,roundi(w*.47)):
			var a:=rng.randf_range(.01,w-1.3)
			var h0:=rng.randf_range(9.,84.)
			var h1:=h0+rng.randf_range(14.,34.)
			var c:=Color("#6f8a8a").lerp(Color("#87a3a2"),rng.randf())
			bar(a-offset*h0/118.,-h0,a-offset*h1/118.,-h1,rng.randf_range(.29,.88),z+.18,c)
			bar(a,0.,a-offset*h0/118.,-h0,1.5,z+.2,Color("#4c7074").lerp(c,rng.randf()))
		for j in int(w*.37):
			var a:=rng.randf_range(-1.4,w)
			b.tri(v(a,-.55,z+.35),v(a+2.8,-.43,z+.35),v(a+1.,-rng.randf_range(3.,9.),z+.35),Color("#86a19c"))
		rect(-1.,-.5,w+3.,1.12,z+.5,Color("#89a9a1"))
		_finish("Cataract_%d"%int(pair[0]),pair[0],pair[2])

	# The sunken chapel is a single landmark with the city's missing-bell
	# motif. The player meets the remaining arch in the next foreground gap.
	z=-115.
	b.tri(v(-18.,107.,z-2.),v(42.,107.,z-2.),v(10.,126.,z-2.),Color("#40575d"))
	for i in 4:
		var u:=i*59.-80.
		var h:float=[44.,78.,82.,48.][i]
		rect(u-5.,-43.,11.,43.+h,-114.7,Color("#2a4148"),Color("#364d53"))
		rect(u-6.,h-5.,13.,4.,-114.6,Color("#394d53"),Color("#546b6e"))
	var murk:=Color("#31464e")
	var ash:=Color("#405960")
	var rim:=Color("#526970")
	for i in 5:
		var x:=i*59.-108.
		var h:float=[44.,78.,109.,82.,48.][i]
		var rad:=17. if i!=2 else 18.5
		rect(x-26.,-55.,54.,h+55.,z,murk,ash)
		var ay:=h-25.
		rect(x-rad,-58.,rad*2.,58.+ay,z+.14,Color("#253f45"),Color("#243c44"))
		for k in 9:
			var a:=PI*k/9.
			var b0:=PI*(k+1)/9.
			b.tri(v(x,ay,z+.14),v(x+cos(a)*rad,ay+sin(a)*rad,z+.14),v(x+cos(b0)*rad,ay+sin(b0)*rad,z+.14),Color("#243c44"))
		arch(x,ay,z+1.,rad+1.,rad+1.,2.,rim,14)
		for u in [x-rad-2.,x+rad]:
			rect(u,-35.,2.,ay+35.,z+1.,murk,rim)
		rect(x-26.,h-4.,54.,4.,z+1.1,ash,rim)
		for j in 2:bar(x-28.,h-j*3.,x+26.,h-j*3.,1.3,z+1.5,Color("#596e70") if j==0 else murk)
		if i==2:
			ring(x,ay,z+1.,14.,2.,ash,16)
			ring(x,ay,z+1.,5.,2.,ash,10)
			for k in 8:
				var d:=Vector2.from_angle(TAU*k/8)
				bar(x+d.x*4.,ay+d.y*4.,x+d.x*14.,ay+d.y*14.,1.4,z+1.6,ash)
			bar(x-29.,h,x-1.,h+17.,4.7,z+1.4,ash)
			bar(x+29.,h,x-1.,h+17.,4.7,z+1.4,ash)
			continue
		# Broken tracery strips: leave the door bay dark.
		for j in 2:
			var u:=x-6.+j*11.
			rect(u,-10.,1.9,ay+22.,z+.4,Color("#294148"),ash)
		for j in 5:
			var u:=x+rng.randf_range(-19.,17.)
			bar(u,h-2.,u-3.,h-rng.randf_range(8.,20.),1.23,z+1.7,Color("#303f3a"))
	_finish("SunkenChapel",3040.,-7.)
	# The storm has pushed a heavy old root through one side of the arch.
	var root_color:=Color("#493f34")
	for side in [-1.,1.]:
		var x:float=side*62.-12.
		var end:float=x+side*14.
		var height:float=37.-side*5.
		b.stem(v(x+side*17.,-3.,-13.),v(end,height*.55,-13.),4.36,3.7,root_color,6)
		b.stem(v(end,height*.55,-13.),v(x,height,-13.),3.9,2.8,root_color,6)
		b.stem(v(x,height,-13.),v(x-side*17.,42.,-13.),2.8,1.65,root_color,6)
		b.stem(v(x-side*17.,42.,-13.),v(x-side*28.,33.,-13.),1.7,.18,root_color,5)
		b.stem(v(end,height*.55,-13.),v(x-side*5.,6.,-13.),2.65,.5,root_color,5)
		b.stem(v(x,height,-13.),v(x+side*7.,45.,-13.),2.7,.33,root_color,5)
		bar(x+side*.7,height+1.,end+side*1.,height*.55,.65,-10.,Color("#6f5a42"))
	_finish("StranglingRoots",3355.,0.)
	# Architectural bases under the wall-mounted launchers avoid free-
	# floating mechanisms while preserving their original warning flashes.
	for xy in [[1824.,-28.],[5660.,34.]]:
		rect(-7.,-2.,13.,14.,-9.,BEAM,WOOD)
		rect(-8.,8.,15.,4.,-8.,IRON,SHALE)
		for u in [-6.,3.]:
			rect(u,1.,2.,10.,-7.,IRON,Color("#696a5b"))
			peg(u+1.,6.,-6.,.8,Color("#938269"))
		_finish("ArrowNiche_%d"%int(xy[0]),xy[0],xy[1])
	# Carry the paving past the locked end of the camera without extending
	# the simulation or creating a new post-exit path.
	_street(264.,10.,7200.)
	_finish("TownBeyondThreshold",7200.,0.)
	_bank(285.,10.,-265.)
	_finish("TrackFromWindwood",-265.,0.)

