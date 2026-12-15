extends Node3D
## The five-storey vertical shaft of Watcher. No textures, collision, actors or gameplay.
## Vertex-lit facets keep the same values under all three lighting presets.
const U := .035
const TILT := 1.85/12.
const INK := Color("#101d22")
const IRON := Color("#25363a")
const PATINA := Color("#415858")
const EDGE := Color("#6c807b")
const BRASS := Color("#8c7450")
const GOLD := Color("#ba9f71")
const LIGHT := Color("#e7ce99")
const COPPER := Color("#9a7454")
const BLUE := Color("#344d56")
const LEAF := Color("#344e41")
var _vertices := PackedVector3Array()
var _colors := PackedColorArray()
var _paint := StandardMaterial3D.new()
var _rng := RandomNumberGenerator.new()
var _sky: MeshInstance3D
var _air: StandardMaterial3D
var _peaks: MeshInstance3D
var _trees: MeshInstance3D
var _middle: MeshInstance3D
var _dust: MeshInstance3D

func setup(data: Dictionary) -> void:
	if _sky: return
	_rng.seed = 62921
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.vertex_color_is_srgb = true
	_paint.vertex_color_use_as_albedo = true
	# The same 20 collision planes drive the brackets; no decorative false treads.
	for ledge: Dictionary in data.platforms:
		if not ledge.has("flight"):
			_vault(ledge.x0,ledge.x1,-ledge.y)
	_finish("TowerUndercroft")
	_horizon()
	var floor_y:=550.
	var storey:=0
	for ledge:Dictionary in data.platforms:
		if not ledge.get("gallery",false):continue
		var next_y:float=-ledge.y
		_hall(floor_y,next_y,storey)
		_batch("ShaftStorey%d"%storey,-5.7)
		floor_y=next_y
		storey+=1
	for ledge: Dictionary in data.platforms:
		if ledge.kind=="moving":
			_hoist(ledge.x0,ledge.x1,-ledge.y,ledge.amp)
		elif ledge.has("flight"):
			_corbel(ledge.x0,ledge.x1,-ledge.y,int(ledge.flight))
	_batch("StoneCorbels",-1.46)
	# All four surviving relics are stacked in the same shaft, not a street.
	_armoury()
	_display("OldArmoury",3159.,550.,3314.,550.,.92)
	_cell()
	_display("IronCells",3257.,588.,3217.,733.,.88)
	_oath()
	_display("OathStone",3358.,621.,3324.,870.,.96)
	_bell()
	_display("SilentBell",3458.,660.,3195.,1099.,1.03)
	_belfry()
	_batch("BelfryRoof",-3.6)
	_crown(float(data.exit.x),-float(data.exit.y))
	_batch("SummitVane",-2.6)
	for i in range(145):
		var x := _rng.randf_range(3118.,3427.)
		var y := _rng.randf_range(555.,1520.)
		var s := _rng.randf_range(.14,.44)
		_jewel(Vector2(x,y),s,s*1.2,-.73,EDGE if i%4 else GOLD)
	_dust = _finish("CopperDust")
	hide()

func paint(x: float, y: float, clock: int) -> void:
	visible = x>1450.
	if not visible: return
	var height := -y
	# Casts enter from beyond the widest screen; no silhouette materialises
	# when this section wakes. By the end of the bridge their pace settles.
	var approach := 1.-smoothstep(1450.,2380.,x)
	_sky.visible = x>1950.
	_sky.position = _pt(Vector2(x-(x-2380.)*.067+sin(clock*.0014)*3.,height-maxf(0.,height-570.)*.006),-16.8)
	_air.albedo_color = Color(1.,1.,1.,smoothstep(1950.,2380.,x))
	# Separate parallax origins preserve the route on both approach and return.
	var climbed:=maxf(0.,height-570.)
	_peaks.position = _pt(Vector2(2380.+(x-2380.)*.87+420.*approach,height-climbed*.032),-14.)
	_middle.position = _pt(Vector2(2380.+(x-2380.)*.77+270.*approach,height-climbed*.064),-12.)
	_trees.position = _pt(Vector2(2380.+(x-2380.)*.42,height-climbed*.176),-9.2)
	_dust.position = Vector3(sin(clock*.012)*.14,sin(clock*.018)*.095,0.)

func _pt(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x*U,p.y*U+z*TILT,z)

func _batch(label: String,z: float) -> MeshInstance3D:
	var m := _finish(label)
	m.position = Vector3(0,z*TILT,z)
	return m

# Local vertices are expressed in real 3D units, rather than billboard pixels.
func _tri(a:Vector3,b:Vector3,c:Vector3,ink:Color) -> void:
	_vertices.append(a*U); _vertices.append(b*U); _vertices.append(c*U)
	_colors.append(ink); _colors.append(ink); _colors.append(ink)

func _panel(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color) -> void:
	_tri(a,b,c,ink)
	_tri(c,d,a,ink)

func _gradient(a:Vector3,b:Vector3,c:Vector3,d:Vector3,upper:Color,lower:Color) -> void:
	_panel(a,b,c,d,upper)
	var k := _colors.size()
	_colors[k-4]=lower
	_colors[k-3]=lower
	_colors[k-2]=lower

func _block(x:float,y:float,z:float,w:float,h:float,d:float,c:Color,lean:=0.) -> void:
	var a:=Vector3(x-w*.5,y,z+d*.5); var b:=Vector3(x+w*.5,y,z+d*.5)
	var r:=Vector3(d*.17,0,-d)
	var t:=Vector3(lean,h,0)
	if h>19.:_gradient(a+t,b+t,b,a,c.lightened(.024),c.darkened(.17))
	else:_panel(a,b,b+t,a+t,c)
	_panel(a+t,b+t,b+t+r,a+t+r,c.lightened(.126))
	_panel(b,b+r,b+r+t,b+t,c.darkened(.28))
	# The camera never passes behind the relief or below it.
	if lean!=0.:_panel(a,a+t,a+t+r,a+r,c.darkened(.15))

func _rod(a:Vector3,b:Vector3,r:float,end:float,c:Color,n:=5) -> void:
	var axis:=(b-a).normalized()
	var v:=axis.cross(Vector3.FORWARD if absf(axis.z)<.93 else Vector3.RIGHT).normalized()
	var u:=axis.cross(v).normalized()
	for i in range(n):
		var t:=TAU*float(i)/n+.22; var q:=TAU*float(i+1)/n+.22
		var s:=u*cos(t)+v*sin(t); var e:=u*cos(q)+v*sin(q)
		var tone:=c.lerp(Color("#c4d3c1"),maxf(0.,s.x*.19+s.y*.15)).darkened(maxf(0.,-s.x*.28))
		if end>0.: _panel(a+s*r,a+e*r,b+e*end,b+s*end,tone)
		else: _tri(a+s*r,a+e*r,b,tone)

func _loop(p:Vector3,rx:float,ry:float,r:float,c:Color,n:=12,start:=0.,span:=TAU) -> void:
	var prev:=p+Vector3(cos(start)*rx,sin(start)*ry,0.)
	for k in range(1,n+1):
		var t:=start+span*float(k)/n
		var next:=p+Vector3(cos(t)*rx,sin(t)*ry,0.)
		_rod(prev,next,r,r,c,4)
		prev=next

func _pine(x:float,y:float,z:float,h:float,c:Color) -> void:
	var lean:=_rng.randf_range(-.1,.05)*h
	var base:=Vector3(x,y,z)
	_rod(base,base+Vector3(lean,h,1.),h*.022,h*.005,c.darkened(.35),4)
	for j in range(4):
		var a:=.15+.18*j
		var w:=h*(.21-.035*j)
		var p:=base+Vector3(lean*a,h*a,0.)
		var top:=p+Vector3(lean*.32,h*(.38-.019*j),-w*.09)
		for k in range(6):
			var b:=k*PI/3.+j*.24
			var l:=Vector3(cos(b)*w,-w*.18*(1.+sin(b*3.)),sin(b)*w)
			var t:=Vector3(cos(b+PI/3.)*w,-w*.18*(1.+sin((b+PI/3.)*3.)),sin(b+PI/3.)*w)
			var col:=c.lightened(.014*j+.055*maxf(0.,cos(b)))
			_tri(p+l,p+t,top,col)
			_tri(p+l.lerp(t,.12),p+l.lerp(t,.72)-Vector3(2.,w*.34,0.),p+t,col.darkened(.04))

# The sky, including the high thin filaments of cloud, is a single folded
# colour field. The ribbons vary along the folds, not across an alpha card.
func _wash(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ca:Color,cb:Color,cc:Color,cd:Color)->void:
	_tri(a,b,c,ca)
	_tri(c,d,a,ca)
	var n:=_colors.size()
	_colors[n-5]=cb
	_colors[n-4]=cc
	_colors[n-3]=cc
	_colors[n-2]=cd

func _dawn() -> void:
	var bands:=[
		[-260.,Color("#354b61")],[-68.,Color("#596f82")],[-30.,Color("#778995")],
		[-14.,Color("#939fa3")],[-10.,Color("#baaa93")],[-8.,Color("#aa9f93")],
		[-3.,Color("#919ba1")],[7.,Color("#8694a0")],[14.,Color("#7d8e9e")],
		[18.,Color("#788a9c")],[19.,Color("#77899b")],[22.,Color("#748698")],
		[29.,Color("#6d8194")],[45.,Color("#566f86")],[46.,Color("#556e85")],
		[49.,Color("#526a82")],[55.,Color("#49647e")],[76.,Color("#364e68")],
		[113.,Color("#253b54")],[235.,Color("#15263b")]]
	var previous:=PackedVector3Array()
	var colours:=PackedColorArray()
	# Long highlights appearing only in patches; leave the centre open.
	for i in 23:
		var x:float=-363.+33.*float(i)
		var p:=PackedVector3Array()
		var t:=PackedColorArray()
		var w:=sin(.016*x+.19)+.36*sin(.061*x+.3)
		var v:=sin(.020*x+1.22)+.21*sin(.055*x-.15)
		for j in bands.size():
			var y:float=bands[j][0]
			var c:Color=bands[j][1]
			if j>=8 and j<=12:
				y+=2.3*w+.019*x
				var lit:=clampf(.28-w*.68,0.,1.)
				if j==9:c=c.lerp(Color("#9ba4a8"),.57*lit)
				if j==10:c=c.lerp(Color("#52677c"),.81*lit)
				if j==11:c=c.lerp(Color("#546a82"),.54*lit)
			elif j>=13 and j<=16:
				y+=1.7*v+.008*x
				var lit:=clampf(.22+v*.65,0.,1.)
				if j==13:c=c.lerp(Color("#81929f"),.46*lit)
				if j==14:c=c.lerp(Color("#385471"),.73*lit)
				if j==15:c=c.lerp(Color("#445a76"),.59*lit)
			p.append(Vector3(x,y,0.))
			t.append(c)
			if i>0 and j>0:_wash(previous[j],p[j],p[j-1],previous[j-1],colours[j],t[j],t[j-1],colours[j-1])
		previous=p
		colours=t

func _folds(profile:Array,ink:Color,fog:Color,z:float)->void:
	var a:=Vector3(profile[0][0],profile[0][1],z)
	for j in range(1,profile.size()):
		var b:=Vector3(profile[j][0],profile[j][1],z+sin(j*1.76)*4.)
		var pale:=ink.lerp(fog,.13 if a.y>b.y else .24)
		var ridge:=a.lerp(b,.63)+Vector3(-6.,-19.+cos(.737*j)*9.,6.)
		var l:=Vector3(a.x-8.,-65.,a.z+7.)
		var r:=Vector3(b.x-8.,-65.,b.z+7.)
		_tri(a,b,ridge,pale)
		_tri(a,ridge,l,ink.lerp(fog,.22))
		_tri(ridge,b,r,ink.lerp(fog,.35))
		_tri(l,r,ridge,ink.lerp(fog,.37))
		_gradient(l,r,r-Vector3.UP*172.,l-Vector3.UP*172.,ink.lerp(fog,.37),ink.darkened(.17))
		a=b

func _bastion(x:float,h:float,side:float) -> void:
	# Only the shoulders of the distant ruin rise over the plain. Nothing
	# tall sits immediately behind a tell, a slam or a change of phase.
	var shade:=Color("#435e6d")
	_block(x,-82.,-2.,22.,h+82.,13.,shade)
	_block(x+side*10.,-73.,.5,4.,h+70.,13.,shade.darkened(.09))
	_block(x,h-3.,-.5,27.,3.4,16.,shade.lightened(.038))
	for j in 3:
		_block(x+side*float(j-1)*8.7,h,1.,4.6,3.8 if j!=1 else 2.,8.,shade)
		_block(x+side*float(j-1)*5.7,h-19.,5.2,2.85,11.3,2.,shade.darkened(.26))
	_block(x+side*27.,-69.,-7.,36.,h+43.,9.,shade.lightened(.05))
	_block(x+side*27.,h-26.,-5.,37.,3.,11.,shade)
	for j in 4:
		_block(x+side*(16.+j*8.),h-23.,-4.,4.8,3.8,9.,shade)

func _horizon() -> void:
	_dawn()
	_sky=_batch("StairDawn",-16.8)
	_air=_paint.duplicate() as StandardMaterial3D
	_air.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_air.render_priority=-11
	_sky.material_override=_air
	# Three staggered silhouettes replace the former wall of identical
	# watchtowers. The valley lines up with the opening of the fighting pit.
	_folds([[-235.,-9.],[-160.,7.],[-139.,2.],[-106.,15.],[-83.,6.],[-49.,26.],[-18.,13.],[-8.,16.],[28.,1.],[43.,6.],[78.,-2.],[102.,5.],[135.,-3.],[185.,16.],[194.,14.],[223.,28.],[238.,18.],[263.,22.],[291.,10.],[326.,19.],[352.,8.],[409.,17.],[516.,1.]],Color("#657a8f"),Color("#82909c"),-3.)
	_peaks=_batch("WesternPeaks",-14.)
	_folds([[-234.,-5.],[-173.,-11.],[-144.,6.],[-93.,-7.],[-55.,8.],[-16.,-4.],[25.,5.],[50.,-10.],[74.,-8.],[105.,-15.],[133.,-9.],[149.,-11.],[194.,2.],[228.,-7.],[253.,-3.],[298.,-11.],[327.,-4.],[361.,-8.],[407.,5.],[448.,-6.],[521.,2.]],Color("#526a7b"),Color("#73899c"),2.)
	_middle=_batch("LowerSpur",-12.)
	_folds([[-121.,-6.],[-72.,2.],[-43.,-14.],[22.,-8.],[51.,-18.],[74.,-12.],[119.,-7.],[158.,-14.],[191.,-12.],[227.,-28.],[280.,-27.],[310.,-32.],[373.,-19.],[415.,-23.],[447.,-10.],[493.,-22.],[531.,-15.],[558.,-20.],[634.,-7.],[786.,-12.]],Color("#2c4959"),Color("#718b92"),-8.)
	for j:float in [-76.,-64.,-27.,22.,38.,89.,154.,173.,393.,408.,421.,477.,513.,578.,599.]:
		_pine(j,-44.,-17.,42.+cos(j*.076)*9.,Color("#385a69"))
	_bastion(124.,21.,-1.)
	_bastion(459.,14.,1.)
	_trees=_batch("TheLostKeep",-9.2)
func _display(label:String,ox:float,oy:float,x:float,y:float,s:float)->void:
	# Keep the old, hand-built room emblems below the value range of
	# real landings, irrespective of the selected graphics preset.
	for i in _colors.size():
		_colors[i]=_colors[i].lerp(Color("#263942"),.33)
	var item:=_batch(label,-3.5)
	item.scale=Vector3.ONE*s
	item.position=_pt(Vector2(x-ox*s,y-oy*s),-3.5)

# A pair of battered return walls gives the tower real depth at its
# edges. All five storeys share corner coordinates. The face recedes into
# the sky instead of ending in a bright strip like a jumpable ledge.
func _return_wall(edge:float,d:float,y:float,top:float,level:int)->void:
	var widths:=[46.,39.,33.,27.,20.,10.]
	var w:float=widths[level]
	var w2:float=widths[level+1]
	var low:=y if level>0 else 495.
	var high:=top if level<4 else top-14.
	var shadows:=[Color("#1f303c"),Color("#2a404b"),Color("#354b58")]
	var steps:=[0.,.28,.65,1.]
	for i in 3:
		var t:float=steps[i]
		var u:float=steps[i+1]
		var col:Color=shadows[i]
		var a:=Vector3(edge+d*w*t,low,-6.-t*27.)
		var b:=Vector3(edge+d*w*u,low,-6.-u*27.)
		var c:=Vector3(edge+d*w2*u,high,-6.-u*27.)
		var e:=Vector3(edge+d*w2*t,high,-6.-t*27.)
		# Bake the joints into the surface. An offset strip over this
		# twisted triangle pair breaks up in motion at shallow angles.
		for course in 5:
			var k:=float(course)/5.
			var next:=float(course+1)/5.
			var lo:=a.lerp(e,k)
			var ri:=b.lerp(c,k)
			var left:=a.lerp(e,next)
			var right:=b.lerp(c,next)
			var split:=.96 if course==4 else .98
			var u0:=lo.lerp(left,split)
			var u1:=ri.lerp(right,split)
			_gradient(u0,u1,ri,lo,col.lightened(.008*float((i+course)%3)),col.darkened(.095))
			_panel(u0,u1,right,left,col.darkened(.26))
		if level==4:
			_panel(e,c,Vector3(edge+d*w2*u,top-4.-u*10.,c.z+3.),Vector3(edge+d*w2*t,top-4.-t*10.,e.z+3.),col.lightened(.07))

func _hall(y:float,top:float,level:int)->void:
	# The open slots reveal the real mountains behind the shaft. The stone
	# divisions share identical x coordinates from floor to floor.
	var a:=3110.
	_return_wall(a,-1.,y,top,level)
	_return_wall(a+326.,1.,y,top,level)
	var h:=top-y
	var base:Color=[Color("#273a40"),Color("#243442"),Color("#234043"),Color("#303b46"),Color("#354451")][level]
	for k in range(4):
		var left:=a+81.5*k
		var mid:=left+40.75
		var slot:= (k==0 or k==3) if level!=2 else (k<2)
		if level==4:slot=true
		var glass:=21. if level<4 else 31.
		var crown:=top-(57. if level<4 else 46.)
		var sill:=y+(39. if level<4 else 9.)
		if slot:
			for side:float in [-1.,1.]:
				var w:=40.75-glass
				_block(mid+(glass+w*.5)*side,y,-5.,w+.1,h,12.,base)
				_block(mid+glass*side,sill,2.,4.,crown-sill,8.,BLUE)
				# A bevel catches the sky only on the inner return of the jamb.
				_block(mid+(glass-1.6)*side,sill+2.8,6.4,1.26,crown-sill-2.75,1.48,EDGE.darkened(.21))
				_block(mid+(glass+2.4)*side,sill+2.8,6.3,1.74,crown-sill-2.72,1.39,base.darkened(.26))
			_block(mid,y,-5.,glass*2.+.1,sill-y,11.,base)
			_block(mid,sill,2.,glass*2.+5.,3.1,8.,PATINA)
			_block(mid,sill-3.3,2.,glass*2.+7.,3.3,6.,base.darkened(.33))
			_block(mid,sill+2.8,4.,glass*2.+6.,1.,6.,EDGE.darkened(.14))
			_block(mid,crown+glass,-5.,glass*2.+.1,top-crown-glass,12.,base)
			for i in range(12):
				var u:=PI*i/12.;var v:=PI*(i+1)/12.
				var p:=Vector3(mid+cos(u)*glass,crown+sin(u)*glass,1.25)
				var q:=Vector3(mid+cos(v)*glass,crown+sin(v)*glass,1.25)
				_panel(p,q,Vector3(q.x,crown+glass,1.25),Vector3(p.x,crown+glass,1.25),base)
				# Use a continuous moulding and bevel instead of a necklace of
				# individual rods. No open ends or back-facing facets.
				var o:=Vector3(mid,crown,0.)
				var n:=Vector3(cos(u),sin(u),0.)
				var m:=Vector3(cos(v),sin(v),0.)
				var front:=o+Vector3.BACK*6.
				var dark:=glass-2.
				var edge:=glass+3.
				_panel(o+n*dark,o+m*dark,front+m*dark,front+n*dark,IRON)
				_panel(front+n*dark,front+m*dark,front+m*edge,front+n*edge,BLUE if i%3 else BLUE.lightened(.041))
				_panel(front+n*dark,front+m*dark,front+m*(dark+.77)+Vector3.BACK*.95,front+n*(dark+.77)+Vector3.BACK*.95,EDGE.darkened(.23))
			_block(mid,sill,1.,1.6,crown+glass-sill,3.,Color("#324346"))
			_block(mid,crown-3.,1.,glass*2.,1.4,3.,Color("#324346"))
		else:
			_block(mid,y,-5.,81.55,h,12.,base.darkened(.24))
			for j in range(floori(h/14.5)):
				var sy:=y+float(j)*14.5
				var tone:=base.lightened(.008*float((j*7+k)%4)).darkened(.12*(1.-sin(PI*(sy-y)/h)))
				var seam:=left+(23. if j%2 else 49.)
				for i in 2:
					var a0:=left if i==0 else seam+.64
					var a1:=seam if i==0 else left+81.5
					var p:=Vector3(a0,sy+.8,1.42)
					var q:=Vector3(a1,sy+.8,1.42)
					var rise:=Vector3.UP*13.68
					var ink:=tone.lightened(.016*float(i))
					_gradient(p+rise,q+rise,q,p,ink,ink.darkened(.08))
					_panel(p,p+Vector3(0.,.54,.1),q+Vector3(0.,.54,.1),q,ink.lightened(.03))
		if k and level!=4:
			_pier(left,y,top-2.,8.,7.)
	for side:float in [3114.,3432.]:
		_pier(side,y-2.,top-2.,16.,10.)
		for j in range(floori((h-42.)/49.)+1):
			_block(side,y+16.+float(j)*49.,21.,5.,26.,1.4,Color("#17272f"))
			_block(side,y+38.+float(j)*49.,22.,3.3,2.5,.85,BRASS)
	_block(3273.,top-9.,7.,325.,9.,11.,Color("#192b33"))
	_block(3273.,top-7.,14.,326.,1.1,1.5,BRASS)
	# A frayed remnant and one lamp per storey mark the way around.
	var lx:=3191.5 if level%2==0 else 3354.5
	var edge:=3151. if level%2 else 3400.
	if level in [1,3]:_pennant(edge,top-10.,14.,24.)
	_block(lx,y+26.,11.,7.,15.,6.,INK)
	_block(lx,y+28.,14.5,4.3,10.,1.,Color("#ad7b4e"))
	_block(lx,y+28.,15.4,1.6,8.,.5,GOLD)
	_block(lx,y+41.,13.,9.,2.,6.,BRASS)

func _hoist(a:float,b:float,h:float,travel:float)->void:
	# These two decks shuttle horizontally. A recessed rail under the
	# carriage spans its exact stroke; no disconnected rope or pulley
	# hovering over a moving platform between the end stops.
	var left:=a-travel
	var right:=b+travel
	var centre:=(left+right)*.5
	_block(centre,h-7.,-6.,right-left,3.4,5.,IRON)
	_block(centre,h-6.6,-2.,right-left,.8,1.,PATINA)
	for x:float in [left+1.9,right-1.9]:
		_block(x,h-8.,0.,3.8,5.,4.,INK)
		_block(x,h-7.,3.,2.2,1.7,1.,BRASS)

func _corbel(a:float,b:float,h:float,step:int)->void:
	var wide:=b-a>200.
	for side:float in [-1.,1.]:
		var x:float=a+7. if side<0. else b-7.
		_block(x,h-11.,0.,6.,8.,7.,IRON)
		_block(x,h-10.,4.,6.,1.1,2.,BRASS)
		_rod(Vector3(x,h-17.,-6.),Vector3(x-side*13.,h-4.,0.),1.25,1.7,PATINA,4)
	if wide:
		_block((a+b)*.5,h-6.2,0.,b-a,1.5,2.,BRASS)
	else:
		var x:=a+8. if (step-1)%8<4 else b-8.
		_block(x,h-7.5,5.,2.4,2.4,1.,LIGHT)

func _belfry()->void:
	# Last gallery opens out. Retain the central suspension and two distinct
	# bronze counterweights above it; the horizon moves down past the windows.
	for side:float in [-1.,1.]:
		var p:=Vector3(3273.+61.*side,1462.,4.)
		_rod(p,p+Vector3(-side*45.,-55.,0.),3.,2.,BLUE)
		var q:=p+Vector3(-side*45.,-55.,0.)
		_rod(q,q+Vector3(0.,-72.,0.),.86,.86,BRASS)
		_rod(q+Vector3(0.,-72.,0.),q+Vector3(0.,-92.,0.),4.,6.,COPPER,7)
		_rod(q+Vector3(0.,-92.,0.),q+Vector3(0.,-97.,0.),6.,.2,BRASS,7)
	for j in 4:
		var spoke:=Vector3(cos(j*PI*.25),sin(j*PI*.25),0.)*16.
		var hub:=Vector3(3273.,1407.,8.)
		_rod(hub-spoke,hub+spoke,1.,1.,PATINA,4)
	_rim(Vector3(3273.,1407.,9.))
	_rod(Vector3(3273.,1407.,6.),Vector3(3273.,1407.,15.),4.6,2.1,PATINA)

# The rim is continuous, with shared bevels rather than a chain of short
# cylinders. This avoids one-pixel daylight flashing between the segments.
func _rim(p:Vector3)->void:
	for i in 24:
		var a:=Vector3(cos(TAU*i/24.),sin(TAU*i/24.),0.)
		var b:=Vector3(cos(TAU*(i+1)/24.),sin(TAU*(i+1)/24.),0.)
		var dark:=Color("#364049").lightened(.035*maxf(a.y,0.))
		var brass:=Color("#926f4d").lightened(.12*maxf(-a.x*.68+a.y*.57,0.))
		var front:=p+Vector3.BACK*1.3
		_panel(p+a*18.4,p+b*18.4,front+b*17.35,front+a*17.35,dark)
		_panel(front+a*17.35,front+b*17.35,front+b*14.8,front+a*14.8,brass)
		_panel(front+a*14.8,front+b*14.8,p+b*13.9,p+a*13.9,dark)



func _crown(x:float,y:float)->void:
	# A weather vane, a broken stone rim and a brass surveying instrument.
	# There is no portal or island beyond the top of the tower.
	for i in range(11):
		var p:=3133.+i*28.
		_block(p,y-3.,-9.,11.,10.+float(i%2)*3.,10.,IRON)
		_block(p,y+6.+float(i%2)*3.,-9.,13.,2.,12.,PATINA)
		if i<10:_block(p+14.,y+1.,-9.,28.,2.15,5.,BLUE)
	for p:float in [3132.,3424.]:
		_pier(p,y-7.,y+18.,13.,-3.)
	var root:=Vector3(x,y,1.)
	_block(x,y,-1.,26.,4.,15.,IRON)
	_block(x,y+3.,-1.,20.,2.,17.,BRASS)
	_rod(root+Vector3(0.,5.,0.),root+Vector3(0.,27.,0.),7.,4.5,BLUE,9)
	_rod(root+Vector3(0.,24.,0.),root+Vector3(0.,27.,0.),9.,9.,BRASS,9)
	_rim(root+Vector3(0.,42.,0.))
	_loop(root+Vector3(0.,42.,0.),7.,15.,1.23,GOLD,15)
	_rod(root+Vector3(-17.,38.,0.),root+Vector3(17.,46.,0.),1.45,1.45,COPPER,5)
	_rod(root+Vector3(0.,38.,2.),root+Vector3(0.,43.,2.),.15,4.,LIGHT,6)
	_rod(root+Vector3(0.,43.,2.),root+Vector3(0.,48.,2.),4.,.15,LIGHT,6)
	_rod(root+Vector3(0.,56.,0.),root+Vector3(0.,68.,0.),1.55,.17,Color("#755b3c"))
	_rod(Vector3(3162.,y,0.),Vector3(3162.,y+82.,0.),2.,1.,IRON)
	_pennant(3146.,y+74.,1.,37.)
	_rod(Vector3(3162.,y+78.,0.),Vector3(3162.,y+87.,0.),3.,0.,GOLD)

func _pier(x:float,y:float,top:float,w:float,z:float) -> void:
	_block(x,y,z,w,top-y,w,IRON)
	_block(x+w*.21,y,z+w*.48,w*.32,top-y,2.,BLUE)
	for h in [y+2.,top-5.]:
		_block(x,h,z,w*1.27,4.5,w*1.2,INK)
		_block(x,h+3.4,z,w*1.32,1.1,w*1.26,BRASS)
	_block(x,top,z,w*.88,3.,w*.82,PATINA)

func _pennant(x:float,y:float,z:float,h:float) -> void:
	var root:=Vector3(x,y,z)
	for j in range(4):
		var p:=root+Vector3(j*3.2,0.,0.)
		var fall:=Vector3(-3.,-h*.65,2.)
		var tip:=Vector3(1.4,-h*float([.85,1.,.62,.79][j]),4.)
		var c:=Color("#5c3433").lightened(.028*float(j%2))
		_panel(p,p+Vector3.RIGHT*3.3,p+fall+Vector3.RIGHT*3.3,p+fall,c)
		_tri(p+fall,p+fall+Vector3.RIGHT*3.3,p+tip,c.darkened(.15))
	_rod(root+Vector3(-2.,0.,0.),root+Vector3(15.,0.,0.),1.,1.,BRASS)

func _armoury() -> void:
	# A shield hung in an armoury niche. No pointed rack behind the
	# player's feet or slanted roof protruding through the platform above.
	var wood:=Color("#483e38")
	_block(3159.,550.,-7.,79.,82.,6.,Color("#192c36"))
	for side:float in [-1.,1.]:
		_pier(3159.+side*39.,550.,630.,8.,-1.)
		_rod(Vector3(3159.+side*38.,612.,1.),Vector3(3159.+side*21.,630.,1.),2.6,2.6,wood,4)
		_pennant(3152.+side*24.,629.,6.,51.)
	_block(3159.,629.,1.,89.,5.,9.,wood)
	_block(3159.,628.,6.,88.,.9,1.,BRASS)
	_block(3159.,605.,5.,2.,23.,2.,Color("#604e40"))
	# Single hammered escutcheon, mounted above head height.
	var s:=Vector3(3159.,590.,12.)
	for j in range(10):
		var a:=float(j)*TAU/10.; var b:=a+TAU/10.
		var p:=s+Vector3(16.*cos(a),19.*sin(a),0.)
		var q:=s+Vector3(16.*cos(b),19.*sin(b),0.)
		_tri(p,q,s+Vector3(0.,0.,7.),Color("#385057").lightened(.09*maxf(cos(a),0.)))
		_rod(p,q,.89,.89,BRASS,4)
		var nip:=s.lerp(p,.79)+Vector3.BACK*1.7
		var tip:=s.lerp(q,.79)+Vector3.BACK*1.7
		_rod(nip,tip,.54,.54,IRON,4)
	var jewel:=s+Vector3.BACK*7.5
	for d:float in [-1.,1.]:
		var edge:=jewel+Vector3.RIGHT*7.*d
		_rod(edge,jewel+Vector3.UP*11.,1.,1.,BRASS,4)
		_rod(edge,jewel-Vector3.UP*11.,1.,1.,BRASS,4)
	_rod(s+Vector3(0,0,6.),s+Vector3(0,0,10.),4.,1.9,COPPER,7)

func _cell() -> void:
	var p:=Vector3(3257.,652.,-3.)
	_loop(p,40.,38.,6.6,BLUE,15,0.,PI)
	_loop(p+Vector3(0.,0.,5.),35.,34.,1.26,BRASS,16,0.,PI)
	_pier(3217.,588.,652.,12.,-2.)
	_pier(3297.,588.,652.,12.,-2.)
	for k in range(7):
		var x:=3227.+10.*k
		var top:=672.+(3.-absf(k-3.))*4.
		var lower:=Vector3(x,588.,2.)
		if k in [3,4]:
			_rod(lower,Vector3(x-3.,609.+k,2.),1.45,.33,IRON)
			lower=Vector3(x+4.,643.-k,3.)
		_rod(lower,Vector3(x,top,0.),1.55,1.45,IRON)
	for y:float in [599.,659.]:
		_block(3257.,y,4.,76.,4.,4.,IRON)
		for k in range(7):_block(3227.+10.*k,y+1.2,6.,1.4,1.5,1.,BRASS)
	# One empty, open manacle hangs where a bar has given way.
	for j in range(6):
		_loop(Vector3(3279.,656.-j*5.4,9.),.64 if j%2 else 2.1,3.8,.75,Color("#67513e"),7)
	_loop(Vector3(3279.,620.,9.),7.8,7.7,1.45,COPPER,12,-.46,PI*1.58)
	_pennant(3208.,670.,8.,26.)

func _oath() -> void:
	# A relief, not a decal: lifted lids, offset inset facets, coiled tentacles.
	var p:=Vector3(3358.,690.,9.)
	_block(3357.,621.,-20.,99.,106.,20.,Color("#21343d"))
	for j in range(6):
		var x:=3316.+16.*j
		var h:float=[1.,12.,18.,13.,24.,4.][j]
		_block(x,719.,-18.,15.6,h+7.,17.,Color("#293e48"),1.4)
	for j in range(13):
		_block(3358.+(j%3)*4.,627.+j*7.7,-9.6,78.,.73,1.4,Color("#152731"))
	_pier(3310.,621.,728.,9.,-5.)
	_pier(3402.,621.,746.,12.,-6.)
	for side:float in [-1.,1.]:
		for k in range(3):
			var point:=p+Vector3(side*(3.+k*6.),-8.,0.)
			for j in range(12):
				var u:=float(j+1)/12.
				var now:=p+Vector3(side*(3.+k*6.+10.*sin(u*5.+k*.61)+16.*u),-8.-u*(44.-7.*k),-.2*j)
				_rod(point,now,3.-2.58*(u-.083),3.-2.58*u,Color("#397161") if k%2 else Color("#4c7468"),5)
				point=now
	for j in range(12):
		var a:=float(j)*PI/11.
		var axis:=Vector3(cos(a),sin(a),0.)
		_rod(p+axis*18.,p+axis*(27.+(j%3)*4.),1.6,.19,BRASS,4)
	for s:float in [-1.,1.]:
		var start:=p+Vector3(-35.,0.,12.)
		for j in range(1,13):
			var a:=float(j)/12.
			var next:=p+Vector3(70.*a-35.,sin(PI*a)*14.*s,12.)
			_tri(start,next,p+Vector3(0.,0.,7.),Color("#0e2429"))
			_rod(start,next,1.7,1.7,COPPER,5)
			start=next
	_loop(p+Vector3(0.,0.,11.),11.,11.,2.,Color("#579f8b"))
	_rod(p+Vector3(0.,0.,10.),p+Vector3(0.,0.,15.),10.,6.,Color("#7bbaa0"),10)
	_rod(p+Vector3(0.,-8.,16.),p+Vector3(0.,0.,16.),.2,2.55,INK)
	_rod(p+Vector3(0.,0.,16.),p+Vector3(0.,8.,16.),2.55,.2,INK)

func _bell() -> void:
	# A real flared hollow shell, modelled in horizontal courses with a split lip.
	var p:=Vector3(3458.,686.,5.)
	_pier(3413.,660.,753.,11.,-2.)
	_pier(3503.,660.,753.,13.,-2.)
	_block(3457.,752.,-1.,104.,7.,17.,Color("#3c3b35"))
	_rod(Vector3(3414.,755.,-3.),Vector3(3459.,787.,-5.),4.4,3.9,IRON)
	_rod(Vector3(3458.,787.,-5.),Vector3(3506.,755.,-3.),4.2,4.4,BLUE)
	for s:float in [-1.,1.]:
		_rod(Vector3(3458.+s*41.,731.,-.8),Vector3(3458.+s*20.,755.,-.8),3.7,3.7,IRON)
		_rod(Vector3(3458.+s*35.,752.,2.),Vector3(3458.+s*9.,730.,1.),.79,.76,BRASS)
	_loop(Vector3(3458.,743.,4.),5.5,9.5,2.,COPPER)
	var rings:=[[0.,29.],[2.,29.8],[4.,27.5],[8.,24.],[13.,21.],[28.,17.5],[31.,18.],[32.,17.],[37.,16.],[43.,12.],[46.,7.],[47.,2.]]
	for i in range(1,rings.size()):
		var a:Array=rings[i-1]; var b:Array=rings[i]
		var metal:=Color("#3e6966") if i not in [1,2,4,7,10] else Color("#987d53")
		_rod(p+Vector3(0,a[0],0),p+Vector3(0,b[0],0),a[1],b[1],metal,16)
	_rod(p,p+Vector3(0.,.65,0),29.,.01,INK,16)
	_rod(p,p-Vector3(0,6.,0),1.4,1.8,Color("#3b3732"),6)
	_rod(p-Vector3(0.,6.,0.),p-Vector3(0.,10.,0.),4.,1.8,BRASS,8)
	_loop(p+Vector3(0.,20.,20.),5.8,5.8,1.,BRASS)
	for j in range(4):
		var a:=Vector3(3418.+j*7.,757.,8.)
		_rod(a,a+Vector3(5.,-18.+j*3.,2.),.83,.23,LEAF)
	_pennant(3482.,753.,10.,21.)


func _surface(label: String, arr: Array, m: StandardMaterial3D) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	item.mesh = am
	item.material_override = m
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func _finish(label: String) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _vertices
	arr[Mesh.ARRAY_COLOR] = _colors
	var item := _surface(label, arr, _paint)
	_vertices = PackedVector3Array()
	_colors = PackedColorArray()
	return item

func _face(pts: PackedVector2Array, z: float, c: Color) -> void:
	for i in range(1, pts.size()-1):
		_vertices.append(_pt(pts[0], z))
		_vertices.append(_pt(pts[i], z))
		_vertices.append(_pt(pts[i+1], z))
		_colors.append(c)
		_colors.append(c)
		_colors.append(c)

func _line(a: Vector2, b: Vector2, width: float, z: float, c: Color) -> void:
	var s := (b-a).normalized().orthogonal() * width * .5
	_face([a+s, b+s, b-s, a-s], z, c)

func _bar(x: float, y: float, width: float, height: float, z: float, c: Color) -> void:
	_line(Vector2(x, y), Vector2(x+width, y), height, z, c)

func _jewel(p: Vector2, w: float, h: float, z: float, c: Color) -> void:
	_face([p+Vector2(0,h),p+Vector2(w,0),p-Vector2(0,h),p-Vector2(w,0)],z,c)

func _arc(p: Vector2, r: float, w: float, a: float, b: float, n: int, z: float, c: Color) -> void:
	var s := Vector2.from_angle(a)
	for j in range(1, n+1):
		var v := Vector2.from_angle(lerpf(a,b,float(j)/float(n)))
		_face([p+s*r, p+v*r, p+v*(r-w), p+s*(r-w)],z,c)
		s = v

# The base vault continues the arena's stonework without altering the
# top edge of a single platform. Every triangle lies below the walkable lip.
func _vault(x: float, stop: float, y: float) -> void:
	var span := stop - x
	var count := roundi(span / 50.)
	var bay := span / float(count)
	_bar(x, y-83., span, 158., .625, INK)
	# Expose the return of the step where the court meets the shaft.
	# Its lower quoin is continuous with the existing road, not a dark pit.
	for i in 4:
		var fy:=y-8.-7.5*float(i)
		_bar(x,fy,5.3 if i%2 else 4.3,7.3,.806,Color("#3c5052"))
		_bar(x,fy,1.1,7.3,.815,Color("#536263"))
	for row in range(2):
		var start := x
		var ty := y - 8.5 - 8.*row
		while start < stop - .7:
			var width := minf(stop-start, _rng.randf_range(12., 24.))
			var stone := IRON.lerp(PATINA, _rng.randf_range(.1,.6)).darkened(.19*row)
			_bar(start+.2,ty,width-.4,7.45,.64,stone)
			_bar(start+.35,ty+3.4,width-.7,.55,.662,stone.lightened(.078))
			start += width
	_bar(x, y-4.1, span, 1.6, .678, Color("#334344"))
	_bar(x, y-20.6, span, 1., .67, Color("#4b4b43"))
	for k in range(count):
		var p := Vector2(x+(float(k)+.5)*bay,y-19.-bay*.45)
		var radius := bay * .47
		_bar(p.x-radius,p.y-57.,2.*radius,114.,.676,Color("#0b181d"))
		for j in range(11):
			var a := j * PI / 11.
			var b := (j+1.) * PI / 11. - .019
			var col := IRON.lerp(PATINA, _rng.randf_range(.05,.45))
			_arc(p,radius,6.,a,b,3,.71,col)
			_arc(p,radius,.77,a,b,3,.73,col.lightened(.09))
			_arc(p,radius-6.,1.6,a,b,3,.735,Color("#182b30"))
		for side: float in [-1.,1.]:
			var cx := p.x+side*(radius-3.)
			_bar(cx-3.,p.y-44.,6.,88.,.74,Color("#1d3134"))
			_bar(cx-3.7,p.y+1.,7.4,2.1,.75,Color("#394745"))
		_jewel(Vector2(p.x,y-20.),3.2,5.3,.77,Color("#6d6149"))
		_jewel(Vector2(p.x,y-20.),2.1,4.,.785,IRON)
		# Irregular oxidised streaks and hanging weed, never over a player.
		for j in range(5):
			var top := p+Vector2(_rng.randf_range(-10.,10.),radius-6.1)
			var end := top+Vector2(_rng.randf_range(-2.,2.),-_rng.randf_range(3.,18.))
			var color := Color("#263a33") if j%2 else Color("#394337")
			_face([top+Vector2(-1.,1),top+Vector2(1.,1),end],.792,color)
