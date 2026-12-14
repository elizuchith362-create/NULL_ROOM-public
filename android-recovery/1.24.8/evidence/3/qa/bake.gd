extends SceneTree

## Rebuild Woodland from the shipped 1.24.8 materials, art fragments and the
## revised run geometry. This editor-only tool is NOT shipped at runtime.
## Usage: ./qa/check.sh ../base qa/bake.gd "$PWD/overlay/.../map_ash.gd" "$PWD/overlay/.../woodland_3.scn"
const Forest=preload("res://minigames/dark_ruins/game/forest_art.gd")
const Current=preload("res://minigames/dark_ruins/game/woodland_3.scn")
const U:=.035
const T:=1.85/12.
const SOOT:=Color("2a302e")
const IRON:=Color("485155")
const LIMESTONE:=Color("938e79")
const SLATE:=Color("505d5f")
const WOOD:=Color("684e40")
const OAK:=Color("957050")
const MOSS:=Color("6e784b")
const FLAG:=Color("813b2e")
const BRASS:=Color("bc955c")
const LIGHT:=Color("ffe3a3")
const LIT:=Color("ffcf83")
const BARK:=Color("513c36")
var model:=Node3D.new()
var paint:=StandardMaterial3D.new()
var lacquer:StandardMaterial3D
var b=Forest.Ink.new()
var vtx:=0
var old

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var map=load(args[0]).new().build()
	model.name="Woodland"
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=1.
	lacquer=paint.duplicate()
	lacquer.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	old=Current.instantiate()
	# Retain selected 1.24.8 story-art, with foundations adjusted to the
	# new route. Exclude all former semi-floating platform meshes.
	for entry in [
		["Stumps_257",0,0],["Signal_620",0,0],
		["SawPit_1645",-11,22],["Cart_2064",0,0],
		["Bundle_3350",-40,0],["Stumps_3695",22,0],
		["Ricks_4890",0,0],
		["LeapingHart_7921",0,0],["Hart_8510",0,0],
		["Signal_8800",0,-8],["Stumps_9122",-15,0],
		["AntlerShrine_10749",0,-69],["Offerings_13240",0,0],
	]:
		var s=old.get_node(entry[0])
		var n:=MeshInstance3D.new()
		n.name=s.name
		n.mesh=s.mesh.duplicate(true)
		n.mesh.surface_set_material(0,paint)
		n.transform=s.transform
		n.position+=Vector3(entry[1]*U,entry[2]*U,0.)
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(n)
		n.owner=model
		vtx+=n.mesh.surface_get_array_len(0)
	for p:Dictionary in map.platforms:
		if p.kind!="shelf":continue
		_structure(p.prop,p.x0,p.x1,-p.y)
		_finish(p.prop,Vector3(p.x0,p.x1,p.y))
	for i in map.traps.size():
		var t=map.traps[i]
		_arrow_bough(t.x,-t.head,i)
		_finish("Hook"+str(i))
	# These are distant silhouettes, not traversable duplicate platforms.
	_setpieces()
	var scene:=PackedScene.new()
	var code:=scene.pack(model)
	if code==OK:code=ResourceSaver.save(scene,args[1],ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)
	print("Saved ",model.get_child_count()," props; ",vtx," vertices; ",error_string(code))
	model.free()
	old.free()
	quit(code)

func _finish(key:String,span:=Vector3.INF)->void:
	var n:=MeshInstance3D.new()
	n.name=key
	n.mesh=b.to_mesh(lacquer)
	if span!=Vector3.INF:n.set_meta("walk_span",span)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(n)
	n.owner=model
	vtx+=n.mesh.surface_get_array_len(0)
	b=Forest.Ink.new()

func v(x:float,h:float,z:float)->Vector3:
	return Vector3(x,h+z*T,z)*U

func plane(l:float,r:float,top:float,base:float,z:float,c:Color)->void:
	b.quad(v(l,base,z),v(r,base,z),v(r,top,z),v(l,top,z),c)

func block(l:float,r:float,h:float,d:float,z:float,c:Color,bevel:=.85)->void:
	plane(l,r,h,h-d,z,c)
	b.quad(v(l,h,z),v(r,h,z),v(r,h+bevel,z-bevel/T),v(l,h+bevel,z-bevel/T),c.lightened(.16))
	plane(l,l+.64,h,h-d,z+.03,c.lightened(.09))
	plane(l,r,h-d+.88,h-d,z+.08,c.darkened(.25))

func beam(x0:float,h0:float,x1:float,h1:float,w:float,z:float,c:Color)->void:
	var p:=Vector2(h0-h1,x1-x0).normalized()*w*.5
	var a:=v(x0-p.x,h0-p.y,z)
	var e:=v(x1-p.x,h1-p.y,z)
	var f:=v(x1+p.x,h1+p.y,z)
	var g:=v(x0+p.x,h0+p.y,z)
	b.quad(a,e,f,g,c)
	b.quad(g,f,f+Vector3(0,.007,-.067),g+Vector3(0,.007,-.067),c.lightened(.17))
	var off:=Vector3(0,.00083,.0054)
	b.quad(a+off,e+off,e.lerp(f,.18)+off,a.lerp(g,.18)+off,c.darkened(.23))

func rod(l:float,h0:float,r:float,h1:float,rad:float,z:float,c:Color)->void:
	b.limb(v(l,h0,z),v(r,h1,z),rad*U,rad*.81*U,c,5)

func stud(x:float,h:float,w:float,z:float,c:Color)->void:
	var sides:=6 if w<=1.6 else 9
	for i in sides:
		var a:=TAU*i/sides
		var e:=TAU*(i+1)/sides
		var p:=v(x+w*cos(a),h+w*sin(a),z)
		var q:=v(x+w*cos(e),h+w*sin(e),z)
		b.tri(p,q,v(x-.2*w,h+.24*w,z+.26),c.lightened(.083*maxf(0.,sin(a))).darkened(.12*maxf(0.,-sin(a))))

func mark(l:float,h:float,di:float,z:float)->void:
	for i in 2:
		var a:=l+di*(2.5+2.86*i)
		b.quad(v(a,h,z),v(a+1.39*di,h,z),v(a+2.78*di,h-3.37,z),v(a+1.39*di,h-3.37,z),LIGHT)

func rim(l:float,r:float,h:float,stone:=false)->void:
	# The entire marked strip, and only the strip, can be stood on. Tile
	# cuts follow the collision bounds instead of an offset generic shelf.
	plane(l,r,h-.2,h-5.5,-10.5,SOOT)
	var n:=roundi((r-l)/(16. if stone else 30.))
	for i in n:
		var x0:=lerpf(l,r,float(i)/n)+.18
		var x1:=lerpf(l,r,float(i+1)/n)-.18
		var col:Color=(LIMESTONE if stone else OAK).darkened(.055*posmod(i*7,4))
		block(x0,x1,h-.42,4.67,-9.8,col,1.52)
		var a:=lerpf(x0,x1,.11+.07*absf(cos(i)))
		plane(a,lerpf(a,x1,.47),h-1.34,h-1.96,-9.,col.lightened(.19))
		if not stone:
			plane(x0+2.,x0+3.,h-2.2,h-3.2,-8.8,SOOT)
			plane(x1-3.,x1-2.,h-2.2,h-3.2,-8.8,SOOT)
	plane(l+.16,r-.16,h+.53,h-.39,-9.7,Color("e2cd98") if stone else Color("e5b97b"))
	mark(l,h,1.,-8.)
	mark(r,h,-1.,-8.)

func lantern(x:float,h:float,z:float)->void:
	rod(x,h,x,h-4.,.54,z-1.,IRON)
	block(x-2.8,x+2.8,h-4.5,7.1,z-1.,SOOT)
	plane(x-1.97,x+1.97,h-5.,h-10.4,z,LIT)
	plane(x-.81,x+.81,h-5.8,h-10.,z+.2,LIGHT.lightened(.21))
	plane(x-3.4,x+3.4,h-3.6,h-5.1,z+.4,BRASS)
	plane(x-3.1,x+3.1,h-10.7,h-11.95,z+.4,BRASS)
	rod(x,h-12.,x,h-14.,.59,z-1.,IRON)

func ivy(x:float,h:float,depth:float,z:float,flip:=1.)->void:
	var length:=maxi(3,roundi(depth/4.))
	var origin:=v(x,h,z)
	for i in length:
		var dest:=v(x+flip*(sin(i*.91)*1.94+(i%2)),h-depth*float(i+1)/length,z+.07*i)
		b.limb(origin,dest,.011,.01,Color("474f33"),3)
		var signv:=flip*(1.-2.*(i%2))
		var ofs:=Vector3(signv*3.,-1.1,.1)*U
		b.tri(dest,dest+ofs+Vector3(.02,-.148,.01),dest+ofs,MOSS.darkened(.08*(i%3)))
		origin=dest

func pennant(x:float,h:float,w:float,length:float,z:float,cloth:=FLAG)->void:
	var c:=w*.5
	block(x-c-1.75,x+c+1.75,h,1.95,z+1.,BRASS)
	b.quad(v(x-c,h-length,z),v(x+c,h-length*.82,z),v(x+c,h-1.,z),v(x-c,h-1.,z),cloth)
	plane(x-c+1.3,x-c+2.,h-2.,h-length*.94,z+.3,Color("ad6650"))
	for s in [-1.,1.]:
		beam(x,h-6.,x+s*c*.57,h-6.-c*.57,1.,z+.4,Color("d9b77f"))
		beam(x+s*c*.57,h-6.-c*.57,x,h-6.-c*1.14,1.,z+.4,Color("d9b77f"))

func pier(x:float,h:float,floor_h:float,width:float,z:float)->void:
	# A slightly flared foot, with varying courses and iron collar.
	var n:=maxi(1,ceili((h-floor_h)/8.4))
	var depth:=(h-floor_h)/n
	plane(x-width*.48,x+width*.48,h,floor_h,z-2.,SOOT)
	for i in n:
		var top:=h-i*depth
		var w:=width*(.48+.075*float(i)/n)
		var col:=SLATE.lerp(LIMESTONE,.14+.07*(i%3)).darkened(.27*float(i)/n)
		block(x-w,x+w,top,depth+.05,z,col)
		plane(x+w*.39,x+w,top,top-depth,z+.31,col.darkened(.23))
	block(x-width*.69,x+width*.69,h+.7,4.6,z+1.,SLATE.lightened(.073))
	block(x-width*.57,x+width*.57,h-5.,2.,z+1.,IRON)
	if floor_h> -40.:block(x-width*.696,x+width*.696,floor_h+5.2,6.,z+1.,SLATE)

func arch(l:float,r:float,top:float,bottom:float,z:float,thick:=6.3)->void:
	var w:=(r-l)*.5
	var x:=(l+r)*.5
	var dy:=top-bottom
	var count:=11 if w>27. else 9
	for i in count:
		var a:=PI*float(i)/count+.004
		var t:=PI*float(i+1)/count-.004
		var key:=i*2==count-1
		var d:=thick*(1.32 if key else 1.)
		var col:=SLATE.lerp(LIMESTONE,.89 if key else .27+.105*posmod(i*3,4))
		var e:=v(x+w*cos(a),bottom+dy*sin(a),z)
		var f:=v(x+w*cos(t),bottom+dy*sin(t),z)
		var m:=v(x+(w-d)*cos(a),bottom+(dy-d)*sin(a),z)
		var n:=v(x+(w-d)*cos(t),bottom+(dy-d)*sin(t),z)
		b.quad(m,e,f,n,col)
		b.quad(m,n,n+Vector3(0,-.088,-.238),m+Vector3(0,-.088,-.238),col.darkened(.4))
		var off:=Vector3(0,.00083,.0054)
		b.quad(m+off,n+off,n.lerp(f,.16)+off,m.lerp(e,.16)+off,col.darkened(.15))

func post(x:float,h:float,floor_h:float,z:float,w:=7.)->void:
	block(x-w*.5,x+w*.5,h,h-floor_h,z,WOOD)
	plane(x-w*.35,x-w*.21,h-.72,floor_h+5.,z+.31,OAK.darkened(.07))
	plane(x+w*.16,x+w*.5,h-.72,floor_h+5.,z+.31,WOOD.darkened(.25))
	block(x-w*.73,x+w*.73,floor_h+4.8,6.,z+1.,SLATE)
	for band in [h-4.7,floor_h+7.1]:
		block(x-w*.66,x+w*.66,band,2.55,z+1.,IRON,.38)
		stud(x,band-1.25,.76,z+2.2,BRASS)

func wheel(x:float,h:float,s:float,z:float)->void:
	# Tilted buckets mounted between the two races of the old mill.
	for i in 18:
		var a:=float(i)*TAU/18.
		var a1:=float(i+1)*TAU/18.
		var u:=Vector2(cos(a),sin(a))
		var e:=Vector2(cos(a1),sin(a1))
		if i%2==0:
			beam(x,h,x+u.x*s*.96,h+u.y*s*.96,3.,z-2.,WOOD)
		for band in [z-7.,z]:
			beam(x+u.x*s,h+u.y*s,x+e.x*s,h+e.y*s,4.,band,WOOD if band==z else WOOD.darkened(.3))
		var edge:=Vector2(x,h)+u*s
		beam(edge.x,edge.y,edge.x+u.x*4.-u.y*2.,edge.y+u.y*4.+u.x*2.,3.35,z-.1,OAK)
		stud(edge.x,edge.y,.83,z+.3,IRON)
	stud(x,h,8.,z+.4,SOOT)
	stud(x,h,6.,z+1.5,OAK)
	stud(x,h,3.,z+2.5,IRON)
	stud(x,h,1.14,z+3.17,BRASS)

func roof(l:float,r:float,h:float,floor_h:float,variant:int)->void:
	var n:=3 if variant==1 else 2
	var gap:=(r-l-28.)/float(n)
	var center:=(r+l)*.5
	var eave:=h-9.
	var dark:=Color("384748")
	for j in n+1:
		var at:=l+14.+j*gap
		post(at,eave,floor_h,-25.,8.)
		if j>0:beam(at,eave-22.,at-gap*.29,eave,4.,-22.,WOOD)
		if j<n:beam(at,eave-22.,at+gap*.29,eave,4.,-22.,WOOD)
	for j in n:
		var at:=l+14.+j*gap
		if (variant==0 and j!=0) or (variant==1 and j!=1) or (variant==2 and j==0):
			# Contrasting bay and narrow slits. The central door stays open.
			plane(at,at+gap,eave,floor_h,-35.,dark)
			var ct:=maxi(1,roundi(gap/8.))
			for i in ct:
				var a:=at+i*gap/ct
				block(a,a+gap/ct-.4,eave,eave-floor_h,-31.,WOOD.darkened(.24+.028*(i%3)))
			beam(at,floor_h+6.,at+gap,eave-4.,4.,-28.,WOOD)
			block(at,at+gap,floor_h+7.,4.,-28.,WOOD)
			if variant!=2:
				var window:=at+gap*.5
				block(window-9.,window+9.,eave-8.,16.,-23.,IRON)
				plane(window-7.,window+7.,eave-10.,eave-22.,-22.,SOOT)
				for off in [-4.5,0.,4.5]:
					plane(window+off-1.45,window+off+1.45,eave-10.,eave-20.,-21.6,Color("cc9257") if variant==0 else Color("778780"))
				block(window-10.1,window+10.1,eave-21.,2.42,-20.,OAK)
			if variant==2:
				for i in 4:
					var a:=at+14.+i*10.7
					stud(a,floor_h+6.,5.8,-13.,WOOD)
					stud(a,floor_h+6.,4.27,-12.,OAK)
					stud(a,floor_h+6.,2.85,-11.,WOOD)
		else:lantern(at+gap*.72,eave,-17.)
	# Broken rhythm: the ridge is visibly inclined behind the horizontal,
	# brass-bound front catwalk which is the collision surface.
	var apex:=center+(14. if variant==0 else -12.)
	var peak:=h+(14. if variant==1 else 9.)
	for side in [l+3.,r-3.]:
		b.tri(v(side,h-4.,-33.),v(apex,peak,-33.),v(apex,h-4.,-33.),dark)
		beam(side,h-3.,apex,peak,3.2,-31.,SLATE)
	for i in 2:
		var at:=l+13. if i==0 else r-13.
		block(at-3.,at+3.,h+2.,11.,-17.,IRON)
		stud(at,h-2.7,1.41,-15.,BRASS)
	block(l+2.,r-2.,h-4.,5.6,-16.,dark)
	var slates:=roundi((r-l-4.)/9.)
	for i in slates:
		var x0:=lerpf(l+2.,r-2.,float(i)/slates)
		var x1:=lerpf(l+2.,r-2.,float(i+1)/slates)
		block(x0+.15,x1-.15,h-4.7,4.42+.31*(i%3),-13.,SLATE.darkened(.056*posmod(i*5,3)))
	plane(l+3.,r-3.,h-9.6,h-10.63,-12.9,SOOT)
	rim(l,r,h)
	if variant==0:
		pennant(l+17.,h-9.,12.,24.,-12.5,Color("465c55"))
		ivy(r-23.,h-5.,18.,-11.)
	elif variant==1:
		# Offset dormer and a standing chimney behind the winch.
		pier(r-38.,h+21.,h-1.,11.,-39.)
		beam(l+54.,h+1.,l+70.,h+12.,3.,-28.,IRON)
		beam(l+70.,h+12.,l+85.,h+1.,3.,-28.,IRON)
		plane(l+65.,l+74.,h+7.,h,-29.,Color("ae8454"))
		ivy(r-11.,h-4.,21.,-10.)
	else:
		pier(l+26.,h+36.,h-1.,14.,-38.)
		pier(l+46.,h+22.,h-1.,8.,-38.)
		ivy(r-31.,h-5.,13.,-11.)
		ivy(r-37.,h-5.,17.,-11.)

func root_span(l:float,r:float,h:float,mode:int)->void:
	var x:float=[l+30.,r-21.,l+87.][mode]
	var floor_h:=h-46. if mode!=2 else h-45.
	var lean:float=[12.,-13.,4.][mode]
	var foot:=v(x,floor_h-3.,-24.)
	var mid:=v(x+lean,h+15.,-24.)
	var height:float=[169.,55.,158.][mode]
	var crown:=v(x+lean*.43,h+height,-25.)
	b.limb(foot,mid,10.*U,6.*U,BARK,8)
	b.limb(mid,crown,6.*U,3.4*U,BARK.darkened(.058),8)
	if mode==1:
		# Lightning snag with a splintered crown. The fallen timber below
		# carries the player over the pursuer's reach.
		for k in 4:
			var to:=crown+Vector3((k-1.5)*.117,[.22,.49,.13,.33][k],.2)
			var arm:=crown+Vector3((k-1.5)*.052,-.11,.13)
			b.tri(arm-Vector3.RIGHT*.046,arm+Vector3.RIGHT*.053,to,OAK.darkened(.077*k))
		var base:=mid.lerp(crown,.65)
		b.limb(base,base+Vector3(.71,.34,.04),.147,.103,BARK,6)
		b.limb(base+Vector3(.71,.34,.04),base+Vector3(.84,.74,.14),.115,.046,OAK.darkened(.23),4)
		ivy(base.x/U+18.,base.y/U-base.z/U*T+9.,31.,-20.)
	elif mode==2:
		b.limb(foot,v(x+34.,h+34.,-26.),.223,.154,BARK.darkened(.18),7)
		b.limb(v(x+34.,h+34.,-26.),v(x+71.,h+151.,-26.),.154,.097,BARK.darkened(.21),7)
	for k in [5,1,4][mode]:
		var side:=1. if k%2 else -1.
		var a:=mid.lerp(crown,.019+.127*k)
		var e:=a+Vector3(side*(.93+k*.18),.79-.22*cos(k*2.),-.07)
		if mode==2:e+=Vector3(-.11,.54,0)
		var pivot:=a.lerp(e,.48)+Vector3(0,-.18,.055)
		b.limb(a,pivot,3.25*U,2.16*U,BARK,6)
		b.limb(pivot,e,2.16*U,.88*U,BARK,6)
		var leaf:=Color("3a5646").lerp(Color("6d784e"),.16*k)
		if mode==2:leaf=Color("526143").lerp(Color("977445"),.15*k)
		for j in 3:
			var p:=e+Vector3((j-1)*.47,.21*(j%2)+.076*cos(3.6*k+j),j*.047)
			b.hull(p,Vector3(.55+.19*cos(k+.4*j),.19+.064*j,.36),leaf.darkened(.067*j),k+j,6)
		if k==1 or k==4:ivy((e.x/U),e.y/U-e.z/U*T,19.,-20.,side)
	for side in [-1.,1.]:
		b.limb(foot+Vector3(0,.71,0),v(x+side*30.,floor_h-3.,-23.),4.4*U,.9*U,BARK,6)
		var edge:=l+3. if side<0 else r-3.
		b.limb(foot+Vector3(0,.39,0),v(lerpf(x,edge,.83),h-6.,-21.),3.55*U,1.*U,WOOD,6)
	# A long fallen bole caught in a fork; mossy cut side and under-bark.
	beam(l+1.,h-5.,r-1.,h-5.,8.,-14.,WOOD)
	beam(l+.84,h-6.,r-.84,h-6.,1.,-13.6,BARK)
	var n:=roundi((r-l)/11.)
	for i in n:
		var x0:=lerpf(l,r,float(i)/n)
		var x1:=lerpf(l,r,float(i+1)/n)
		var moss:=MOSS.darkened(.061*(i%3))
		plane(x0,x1,h,h-2.8-.37*sin(i*2.),-11.,moss)
		b.tri(v(x0,h-2.,-10.9),v(x0+4.,h-4.-1.*sin(i),-10.9),v(x1,h-2.,-10.9),moss)
		plane(x0+.18,x1-.17,h+.35,h-.68,-10.8,moss.lightened(.45))
	for edge in [l+7.,r-11.]:
		for i in 3:beam(edge+i*1.4,h-.1,edge+2.+i*1.4,h-8.9,.77,-9.3,BRASS)
	for s in [.27,.56,.61,.88]:ivy(lerpf(l,r,s),h-5.,14.+7.*cos(s*14.),-11.)
	mark(l,h,1.,-8.)
	mark(r,h,-1.,-8.)

func _structure(key:String,l:float,r:float,h:float)->void:
	var x:=(l+r)*.5
	match key:
		"TollHouse":roof(l,r,h,0.,0)
		"BrokenPier":
			pier(x,h-5.,-90.,35.,-24.)
			for side in [-1.,1.]:
				beam(x,h-41.,x+side*32.,h-6.,6.,-20.,WOOD)
				block(x+side*22.-5.,x+side*22.+5.,h-5.,6.,-17.,SLATE)
			ivy(l+21.,h-5.,38.,-14.)
			ivy(l+16.,h-5.,24.,-13.)
			rim(l,r,h,true)
		"Sling":
			for at in [x-39.,x+39.]:
				plane(at-2.,at+2.,h-3.,h-10.,-12.,IRON)
				stud(at,h-7.,1.15,-11.,BRASS)
			for i in 2:
				beam(l+4.,h-6.-i*3.1,r-4.,h-6.-i*3.1,3.1,-15.,OAK.darkened(.04+.16*i))
			rim(l,r,h)
		"MillLoft":
			# The wheel hangs from the end of the flume, not a second deck.
			beam(l+6.,h-7.,r-3.,h-7.,6.,-18.,WOOD)
			post(r-14.,h-7.,-46.,-28.)
			post(l+26.,h-9.,-129.,-34.)
			beam(l+26.,h-41.,l+76.,h-8.,5.,-28.,WOOD)
			beam(l+37.,h-8.,r-16.,h-49.,4.,-27.,WOOD)
			wheel(l+29.,h-49.,34.,-24.)
			block(l+24.,l+34.,h-48.,72.,-17.,WOOD)
			stud(l+29.,h-49.,4.,-14.,IRON)
			stud(l+29.,h-49.,2.4,-13.,BRASS)
			lantern(r-27.,h-10.,-18.)
			rim(l,r,h)
		"Aqueduct":
			for at in [l+7.,x,r-7.]:pier(at,h-5.,0.,12.,-24.)
			arch(l+6.,x+1.,h-6.,h-33.,-19.)
			arch(x-1.,r-6.,h-6.,h-33.,-19.)
			ivy(x+6.,h-4.,18.,-14.)
			rim(l,r,h,true)
		"LodgedCedar":root_span(l,r,h,0)
		"Roots":root_span(l,r,h,1)
		"SplitCedar":root_span(l,r,h,2)
		"Gallery":
			for j in 4:
				var at:=lerpf(l+14.,r-14.,float(j)/3.)
				pier(at,h-48.,0. if j==0 else -27.,14.,-23.)
				post(at,h-9.,h-49.,-24.)
				if j<3:beam(at,h-38.,at+31.,h-9.,4.8,-19.,WOOD)
				if j>0:beam(at-31.,h-9.,at,h-38.,4.8,-19.,WOOD)
				block(at-7.,at+7.,h-6.,5.,-17.,IRON)
			beam(l+3.,h-7.,r-3.,h-7.,5.,-18.,WOOD)
			for i in 13:
				var at:=l+14.+21.*i
				var sag:=h-13.-15.*sin(i*PI/12.)
				if i>0:rod(at,sag,at-21.,h-13.-15.*sin((i-1)*PI/12.),.51,-15.,BARK)
				if i%3==1:lantern(at,sag,-14.)
			ivy(l+18.,h-5.,19.,-14.)
			ivy(r-16.,h-8.,27.,-15.)
			rim(l,r,h)
		"Storehouse":roof(l,r,h,34.,1)
		"Gantry":
			pier(l+18.,h-6.,0.,17.,-32.)
			pier(r-73.,h-6.,0.,17.,-32.)
			arch(l+13.,r-70.,h-5.,h-37.,-24.)
			beam(r-69.,h-42.,r-6.,h-8.,7.,-19.,WOOD)
			beam(r-83.,h-8.,r-3.,h-8.,5.5,-18.,WOOD)
			ivy(l+49.,h-4.,19.,-12.)
			ivy(l+58.,h-4.,11.,-12.)
			rim(l,r,h,true)
		"WestArcade","EastArcade":
			var west:=key=="WestArcade"
			var at:=l+19. if west else r-15.
			var ravine:=r-12. if west else l+9.
			pier(at,h-5.,0.,16.,-32.)
			pier(ravine,h-5.,-108.,21.,-31.)
			arch(minf(at,ravine)-3.,maxf(at,ravine)+3.,h-5.,h-39.,-23.,9.)
			ivy(ravine-5.,h-5.,34.,-13.)
			ivy(ravine+3.,h-5.,24.,-12.)
			if west:lantern(x,h-14.,-20.)
			else:pennant(ravine,h-7.,11.,28.,-20.)
			rim(l,r,h,true)
		"AntlerShrine":
			for at in [l+13.,r-13.]:
				pier(at,h-4.,-160.,22.,-26.)
				pennant(at,h-11.,15.,44.,-18.)
			arch(l+5.,r-5.,h-5.,h-51.,-22.,9.3)
			lantern(x,h-17.,-15.)
			ivy(l+26.,h-5.,24.,-11.)
			ivy(l+32.,h-5.,14.,-11.)
			rim(l,r,h,true)
		"CharcoalHut":roof(l,r,h,40.,2)

func _arrow_bough(x:float,h:float,i:int)->void:
	# Each trigger's actual head is painted by Arrow Gallery. Give it a
	# supporting branch and binding, without obscuring the warning.
	var s:=1. if i%2 else -1.
	var a:=x+s*(64.+(i%3)*6.)
	var start:=v(a,h-86.,-43.)
	var root:=v(a-s*6.,h-7.,-45.)
	var bark:=Color("423f35")
	b.limb(start,root,.27,.17,bark,8)
	b.limb(root,v(a+s*14.,h+68.,-45.),.17,.13,bark,8)
	b.limb(v(a-s*4.,h-22.,-43.),v(x+s*20.,h+8.,-44.),.127,.084,bark,6)
	b.limb(v(x+s*20.,h+8.,-44.),v(x-s*22.,h+5.,-42.),.087,.03,bark,6)
	for edge in [x-6.,x+6.]:
		rod(edge,h+6.,edge,h-2.,.81,-32.,OAK)
		plane(edge-1.,edge+1.,h+7.,h+5.,-31.,BRASS)
	if i!=2:ivy(x+s*21.,h+7.,19.,-29.,s)
	for j in 3:
		b.hull(v(x+s*(22.+j*15.),h+16.-8.*j,-46.),Vector3(.65,.19,.24),Color("385442"),i+j,6)

func _setpieces()->void:
	pier(1704.,-43.,-142.,15.,-44.)
	_finish("MillAbutment")

	# Buried opposed guides track the brass collars on the lift itself.
	# Vertical timbers occupy the exact projected guide centres.
	for side in [-1.,1.]:
		var at:float=5221.+side*.37*62.
		var stop:=5198. if side<0 else 5244.
		var end:=5135. if side<0 else 5307.
		post(end,79.,0.,-35.,8.)
		beam(end,43.,at,75.,6.,-33.,WOOD)
		beam(end,75.,at,75.,8.,-27.,OAK)
		beam(end,-1.,at,-45.,8.,-40.,SOOT)
		plane(at-1.63,at+1.63,72.,-74.,-27.,IRON)
		plane(at-.83,at+.03,72.,-74.,-26.,LIMESTONE)
		for base in [-8.,43.]:
			block(at-4.4,at+4.4,base,4.,-21.,IRON)
			plane(at-2.7,at+2.7,base-1.2,base-2.55,-20.,BRASS)
		stud(stop,75.,7.,-19.,SOOT)
		stud(stop,75.,4.84,-18.,OAK)
		stud(stop,75.,1.89,-17.,BRASS)
		ivy(end-side*6.,72.,19. if side<0 else 31.,-20.)
	beam(5198.,75.,5244.,75.,5.,-32.,WOOD)
	lantern(5150.,79.,-21.)
	_finish("LiftGuides")
	# The cable meets the top of each moving hanger at any position.
	post(9322.,67.,-1.,-31.)
	post(9581.,66.,-1.,-30.)
	beam(9322.,20.,9346.,58.,4.,-24.,WOOD)
	beam(9555.,58.,9581.,29.,4.,-25.,WOOD)
	rod(9322.,57.,9581.,57.,.84,-24.,IRON)
	for at in [9322.,9581.]:
		stud(at,57.,5.2,-18.,IRON)
		stud(at,57.,3.,-16.,OAK)
		stud(at,57.,1.4,-15.,BRASS)
	lantern(9579.,42.,-17.)
	for i in 2:
		var at:=9390.+i*115.
		pier(at,-22.-26.*i,-134.,19.,-62.)
		ivy(at-4.,-23.-26.*i,34.,-57.)
	_finish("RavineTackle")
	# A plinth behind the shrine anchors its broader rear pillars.
	pier(10674.,47.,-159.,23.,-48.)
	pier(10824.,47.,-159.,23.,-48.)
	arch(10674.,10824.,45.,-32.,-48.,12.)
	_finish("Sacristy")
	# Near the exit, recapitulate the arch and leave the mage unobstructed.
	pier(13205.,73.,0.,14.,-39.)
	pier(13391.,73.,0.,14.,-39.)
	arch(13198.,13398.,114.,59.,-40.,11.)
	for at in [13205.,13391.]:
		pennant(at,62.,17.,38.,-26.)
		ivy(at-8.,72.,27.,-29.)
		ivy(at-14.,69.,22.,-29.)
	lantern(13298.,101.,-32.)
	_finish("PostGate")
