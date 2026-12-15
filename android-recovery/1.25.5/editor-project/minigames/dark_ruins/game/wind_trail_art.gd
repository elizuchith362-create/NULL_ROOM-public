extends "res://minigames/dark_ruins/game/windwood_art.gd"
## 折枝林 • Timber line
## Camera parallax bands are bounded, reused meshes, not a bitmap scrolling
## under the player. The silhouette opens gradually over the ridge and mill.
## Movement, the sails and the load line share the chapter's fixed tick.
const SKY4 = """
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform float drift = 0.;
uniform float canopy = 0.;
uniform float ridge = 0.;
uniform float dusk = 0.;
void fragment() {
	vec2 q = UV;
	float haze = smoothstep(.235,.623,q.y);
	vec3 day = mix(vec3(.30,.49,.59), vec3(.78,.81,.66), haze);
	vec3 hill = mix(vec3(.29,.45,.60), vec3(.98,.81,.53), haze);
	vec3 night = mix(vec3(.19,.36,.47), vec3(.85,.65,.43), haze);
	vec3 c = mix(mix(day, night, dusk), hill, ridge);
	vec2 ray = (q - vec2(.584 - (drift - 1.65)*.086, .444))*vec2(2.15,1.);
	float d = dot(ray,ray);
	c += (ridge + dusk*.35)*vec3(.24,.16,.062)*(.014/(d+.015));
	c = mix(c,vec3(1.,.95,.76),ridge*(1.-smoothstep(.00121,.00139,d)));
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
"""
var _rig:Node3D
var _sail:Node3D
var _west_rope:Node3D
var _east_rope:Node3D
var _weight:Node3D
var _tie:Node3D
var _lift_index:=-1
var _old_dusk:=-1.
var _old_ridge:=-1.
func setup(d:Dictionary)->void:
	super.setup(d)
	# Supersede legacy random props, not hazards, lanterns or signs.
	for key in bins.keys():
		var rows:Array=bins[key]
		for i in range(rows.size()-1,-1,-1):
			if rows[i][0] in ["land","set_dressing"]:rows.remove_at(i)
		if rows.is_empty():bins.erase(key)
	for i in d.platforms.size():
		var pf:Dictionary=d.platforms[i]
		if pf.kind=="moving" and pf.vertical:_lift_index=i
	if sky_mat!=null:
		var light:=Shader.new()
		light.code=SKY4
		sky_mat.shader=light

func _landmark(_b,_x:float,_y:float,_kind:int,_mini:bool=false)->void:
	pass

func paint(cx:float,cy:float,tick:int,platforms:Array,lane:int=0)->void:
	super.paint(cx,cy,tick,platforms,lane)
	if sky_plane==null:return
	var ridge:=smoothstep(1390.,2310.,cx)*(1.-smoothstep(2570.,3080.,cx))
	var mill:=smoothstep(3380.,3840.,cx)*(1.-smoothstep(4140.,4540.,cx))
	var dusk:=smoothstep(3440.,5090.,cx)
	if absf(_old_dusk-dusk)>.00001:
		sky_mat.set_shader_parameter("dusk",dusk)
		_old_dusk=dusk
	if absf(_old_ridge-ridge)>.00001:
		sky_mat.set_shader_parameter("ridge",ridge)
		_old_ridge=ridge
	for i in range(1,planes.size()):
		var offset:=-(1.96 if i==1 else 6.9)*ridge
		if i>1:offset-=mill*4.3
		# Recess upper branches to keep the mobile silhouette legible.
		var dz:=-4.18 if i==3 else 0.
		if i==3:offset=3.5*(ridge+mill)
		for part:MeshInstance3D in planes[i].draw:
			part.position+=Vector3(0.,offset+dz*TILT,dz)
	if _rig==null:
		_rig=get_node_or_null("Woodland")
		if not _rig:return
		# Keep one main kite and the inhabited bells. Extra matching streamers,
		# secondary kite/fence and the old bypass deck did not carry anything.
		for name in ["BorderDeck","KitePair_1437","Ridge_359","Streamers_2264","Streamers_4140","Ridge_5007","Fence_5206"]:
			var decor:=_rig.get_node_or_null(NodePath(name))
			if decor:
				decor.hide()
				decor.queue_free()
		_sail=_rig.get_node_or_null("Rotor")
		_west_rope=_rig.get_node_or_null("TackleWest")
		_east_rope=_rig.get_node_or_null("TackleEast")
		_weight=_rig.get_node_or_null("Counterweight")
		_tie=_rig.get_node_or_null("CounterLine")
		_shrine_pier_bond()
	if cx>3450. and cx<4450. and _sail and _lift_index>=0 and _lift_index<platforms.size():
		var elevation:float=platforms[_lift_index].y
		_sail.rotation.z=-tick*.0045
		_west_rope.scale.y=(elevation+128.)*U
		_east_rope.scale.y=(elevation+128.)*U
		var counter:float=-(elevation+21.)*U
		_weight.position.y=126.*U-counter
		_tie.scale.y=counter

# A recessed stone bond joins the upper WindShrine seat to its existing
# plinth. It has no separate cap and never contributes a collision shape.
func _shrine_pier_bond()->void:
	var source:=_rig.get_node_or_null(^"WindShrine") as MeshInstance3D
	if source==null or source.mesh==null:return
	var v:=PackedVector3Array()
	var c:=PackedColorArray()
	var z:=-.84
	# upper abutment over plinth, and a recessed sleeve on the mill mast
	for bond: Dictionary in [
		{"x0":2485., "x1":2491., "x2":2494., "y":-149.25, "step":6.8, "courses":4, "a":Color("53574c"), "b":Color("393e36")},
		{"x0":3906.25, "x1":3911.25, "x2":3914.25, "y":-59., "step":26.5, "courses":1, "a":Color("44352c"), "b":Color("302a25")},
	]:
		for course in int(bond.courses):
			var y:float=bond.y+float(bond.step)*course
			for face in 2:
				var x0:float=bond.x0 if face==0 else bond.x1
				var x1:float=bond.x1 if face==0 else bond.x2
				var y1:float=y+bond.step
				var clr:Color=bond.a if face==0 else bond.b
				clr=clr.darkened(.05*float(course%3))
				for p:Vector2 in [Vector2(x0,y),Vector2(x1,y),Vector2(x1,y1),Vector2(x0,y),Vector2(x1,y1),Vector2(x0,y1)]:
					v.append(Vector3(p.x*U,-p.y*U+z*TILT,z))
					c.append(clr)
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_COLOR]=c
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,source.mesh.surface_get_material(0))
	var bond:=MeshInstance3D.new()
	bond.name="ShrinePierBond"
	bond.mesh=mesh
	bond.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(bond)

# Two rows of broken mountain silhouettes, with shading on the flank that
# faces the sun. Consecutive tiles share the same ends, no skyline cuts.
func _edge(b,layer:int,id:int,r):
	var n:=6 if layer==0 else 11
	var base:=-1.06 if layer==0 else -1.85
	var top:=base
	var xx:=0.
	for k in range(n):
		var to:=10.*(k+1)/n
		var crest:float=base if k==n-1 else (r.randf_range(.32,1.62) if (k+id)%2 else r.randf_range(-.67,.15))+base*.26
		var z:=-.021*layer
		var a:=Vector3(xx,top,z)
		var d:=Vector3(to,crest,z)
		var foot:=Vector3(lerpf(xx,to,.43),minf(top,crest)-1.39,z)
		var c:=Color("7798a1") if layer==0 else Color("567f82")
		if crest>top:c=c.lerp(Color("cfb87f"),.17)
		b.tri(a,d,foot,c.lightened(.04 if k%2 else .0))
		b.tri(a,foot,Vector3(xx,-8.,z),c)
		b.tri(d,Vector3(to,-8.,z),foot,c.darkened(.048))
		b.tri(foot,Vector3(to,-8.,z),Vector3(xx,-8.,z),c)
		top=crest;xx=to

# Tilted branches resolved into pointed split tips rather than round discs.
func _needle(b,o:Vector3,h:float,w:float,base:Color,r):
	var lean:float=r.randf_range(-.32,.09)
	var top:=o+Vector3(lean,h,0.)
	b.tri(o-Vector3(.043,.48,0.),top,o+Vector3(.045,-.48,0.),base.darkened(.1))
	for i in range(5):
		var f:=.34+.126*i
		var stem:=o.lerp(top,f)
		var width:=w*(1.-f)
		for side in [-1.,1.]:
			var t:float=width*side*r.randf_range(.85,1.17)
			var tip:=stem+Vector3(t,-.054*h,.03)
			var high:=o.lerp(top,minf(1.,f+.24))
			var notch:=stem+Vector3(t*.6,.013*h,.025)
			var dark:=base if side>0 else base.lightened(.063)
			b.tri(high,tip,stem,dark)
			b.tri(stem-Vector3(0,.1*h,0.),notch,high,dark)
			b.tri(notch,tip,tip-Vector3(t*.32,.026*h,0.),dark)
func _make_back_chunk(b,layer:int,id:int,r)->void:
	if layer==0:
		_edge(b,0,id,r)
		# Soft strings of cloud, never a horizontal opaque band.
		for i in range(3):
			var pt:=Vector3(r.randf_range(.43,9.5),r.randf_range(1.25,3.25),-.2)
			var size:float=r.randf_range(.66,1.68)
			b.hull(pt,Vector3(size,.081,.031),Color("b5c6bb"),i,5)
			b.hull(pt+Vector3(size*.17,.06,0.),Vector3(size*.55,.13,.025),Color("c1cec1"),i,5)
		return
	if layer==1:
		for j in range(2):
			var anchor:=Vector3(0,-1.5-j*.34,-1.+j*.5)
			b.quad(anchor+Vector3.DOWN*7,anchor+Vector3(10,-7,0),anchor+Vector3.RIGHT*10,anchor,Color("5b7d7b") if j==0 else Color("426664"))
			for i in range(7):
				var pt:=anchor+Vector3((i+r.randf_range(.12,.89))*10./7.,0,r.randf_range(.0,.25))
				var shade:=Color("668785") if j==0 else Color("426862")
				var height:float=r.randf_range(2.84,5.04)-j*.52
				_needle(b,pt,height,r.randf_range(.75,1.57),shade.lightened(r.randf_range(.012,.083)),r)
		return
	if layer==2:
		for i in range(3):
			var x:float=i*3.35+r.randf_range(.31,2.77)
			var base:=Vector3(x,-3.9,r.randf_range(-.51,.01))
			var mid:=base+Vector3(r.randf_range(-.29,.1),4.57,.03)
			var bent:=mid+Vector3(r.randf_range(-.58,.12),1.73,.11)
			var tip:=bent+Vector3(-.3,r.randf_range(.57,2.6),0.)
			# The middle trees recede into cool air, never share the bright
			# gold/olive rims reserved for solid route lips.
			var bark:=Color("435c55").lightened(r.randf_range(.0,.085))
			var girth:float=r.randf_range(.108,.31)
			b.limb(base,mid,girth*1.44,girth,bark,6)
			b.limb(mid,bent,girth,girth*.72,bark,6)
			b.limb(bent,tip,girth*.74,.048,bark,5)
			for k in range(3):
				var root3:=mid.lerp(bent,k*.39)
				root3.y-=.24
				var side:float=-1. if (k+i)%2 else 1.
				var end:=root3+Vector3(side*r.randf_range(.57,1.67),r.randf_range(.39,.92),.12)
				b.limb(root3,end,.072,.019,bark,4)
				var fork:=end.lerp(root3,.55)
				b.limb(fork,fork+Vector3(.23*side,.49,-.04),.036,.004,bark,4)
				if k!=0 or (i+id)%3==1:
					var c:=Color("416453").lerp(Color("708065"),r.randf_range(.13,.46))
					b.hull(end,Vector3(.72,.24,.35),c,k+i,6)
					if k==2:
						b.hull(end+Vector3(.34*side,.185,-.13),Vector3(.46,.16,.29),c.lightened(.022),k+1,5)
		for i in range(4):
			var pt:=Vector3(r.randf_range(.12,9.8),-2.4,r.randf_range(.25,.45))
			b.hull(pt,Vector3(1.63,r.randf_range(.54,1.15),.48),Color("375a48").lightened(r.randf_range(.0,.04)),id+i,7)
		return
	# Foreground branches only frame the top. Keep three sightlines between
	# successive crowns instead of one blanket above traps and landings.
	if posmod(id,4)!=1:return
	var tip:=Vector3(3.85,3.44,0.)
	var from:=tip+Vector3(-3.76,1.12,-.11)
	b.limb(from,tip,.142,.037,Color("344d41"),6)
	for i in range(4):
		var sprig:=from.lerp(tip,i*.239)
		b.hull(sprig,Vector3(.91,.244,.27),Color("405d4a"),i+id,6)

func _platform(b,x0:float,x1:float,y:float,kind:String,cap0:bool,cap1:bool,idx:int)->void:
	# Rescue volumes are not ledges. Drawing them would promise a landing.
	if kind=="rescue":return
	var a:=x0*U
	var d:=x1*U
	if d-a<.001:return
	if kind=="moving":
		_cradle(b,d-a,data.platforms[idx])
		return
	if kind!="floor":
		super._platform(b,x0,x1,y,kind,cap0,cap1,idx)
		return
	var h:=-y*U
	var r:=RandomNumberGenerator.new()
	r.seed=1609+idx*211+roundi(x0*3.)
	if data.platforms[idx].has("prop"):
		# Keep the original silhouette on the collision plane. A recessed
		# faceted bank behind the roots and stones seals the old openings.
		var root_bank:bool=data.platforms[idx].prop=="Hornbeam"
		var wall:=Color("232b20") if root_bank else Color("292d28")
		var z:=-1.42
		var top:=h+z*TILT
		b.quad(Vector3(a,top,z),Vector3(a,top-8.,z),Vector3(d,top-8.,z),Vector3(d,top,z),wall.darkened(.34))
		if root_bank:
			var count:=maxi(1,ceili((d-a)/.74))
			for f in count:
				var x:=lerpf(a,d,float(f)/count)
				var end_x:=lerpf(a,d,float(f+1)/count)
				var shade:=wall.lightened(r.randf_range(.0,.093))
				var tip:=Vector3(lerpf(x,end_x,.6),top-r.randf_range(1.86,3.6),z+.04)
				b.quad(Vector3(x,top,z+.02),Vector3(x,top-1.24,z+.03),tip,Vector3(end_x,top,z+.02),shade)
		else:
			for row in 5:
				var yy:=top-row*.332
				var l:=a
				while l<d-.01:
					var edge:=minf(l+r.randf_range(.58,.99),d)
					b.quad(Vector3(l,yy,z+.02),Vector3(l,yy-.314,z+.02),Vector3(edge-.01,yy-.314,z+.02),Vector3(edge-.01,yy,z+.02),wall.lightened(r.randf_range(.015,.077)))
					l=edge
		return
	var stone:bool=(x0>=1811. and x0<2250.) or (x0>=4550. and x0<4850.)
	var late:=smoothstep(3200.,4500.,x0)
	var green:=Color("859955").lerp(Color("a19059"),late)
	var lip:=Color("516442").lerp(Color("6b613d"),late)
	var rock:=Color("384446").lerp(Color("44423b"),late)
	var base:=Vector3(a,h,.10)
	var end:=Vector3(d,h,.10)
	var width:=d-a
	# Deep central mass; light catches the horizontal stones, roots and leaves.
	b.quad(base,base+Vector3.DOWN*8.,end+Vector3.DOWN*8.,end,rock.darkened(.355))
	b.quad(base,end,Vector3(d,h,-.72),Vector3(a,h,-.72),Color("9c9a7f") if stone else green)
	if cap0:
		b.quad(base,Vector3(a,h,-.72),Vector3(a,h-7.,-.72),base+Vector3.DOWN*7.,rock)
	if cap1:
		b.quad(end,end+Vector3.DOWN*7.,Vector3(d,h-7.,-.72),Vector3(d,h,-.72),rock.darkened(.18))
	if stone:
		# Old load-bearing slate walls below the two working stone presses.
		for row in range(5):
			var start:=a
			var yy:=h-row*.36
			while start<d-.003:
				var w:=minf(d-start,r.randf_range(.67,1.33))
				var tint:=Color("73786c") if row==0 else Color("4c5452")
				var c:=tint.darkened(row*.079+r.randf_range(.02,.16))
				var dz:=.186+r.randf_range(.01,.046)
				b.quad(Vector3(start,yy,dz),Vector3(start,yy-.341,dz),Vector3(start+w-.018,yy-.341,dz),Vector3(start+w-.018,yy,dz),c)
				if row<2:
					var xx:=start+r.randf_range(.01,.18)*w
					var dx:=w*r.randf_range(.49,.81)
					b.quad(Vector3(xx,yy,dz+.01),Vector3(xx,yy-.043,dz+.01),Vector3(xx+dx,yy-.019,dz+.01),Vector3(xx+dx,yy,dz+.01),Color("c8bc8d") if row==0 else c.lightened(.09))
				start+=w
		return
	# Irregular facets taper out down the cliff. Most are dark, never
	# duplicate the horizontal highlight used on a real foothold.
	var count:=maxi(1,roundi(width/.84))
	var foot:=Vector3(a,h-.94,.128)
	for i in range(count):
		var l:=a+width*i/count
		var t:=a+width*(i+1.)/count
		var lo:=Vector3(l,h-.11,.19)
		var hi:=Vector3(t,h-.11,.19)
		var other:=Vector3(t,h-r.randf_range(.64,1.98),.145)
		var center:=lo.lerp(other,.49)
		center.z=.285
		var c:=rock.lerp(Color("666d5a"),r.randf_range(.12,.46))
		b.tri(lo,center,hi,c)
		b.tri(lo,foot,center,c.darkened(.16))
		b.tri(center,other,hi,c.darkened(.26))
		b.tri(foot,other,center,c.darkened(.37))
		foot=other
		if t-l>.45 and r.randf()<.4:
			var origin:=Vector3(l+(t-l)*.48,h-.09,.295)
			b.limb(origin,origin+Vector3(-.125,-.37,0.),.039,.013,Color("59523f"),4)
			b.limb(origin+Vector3(-.125,-.37,0.),origin+Vector3(.055,-.7,0.),.013,.004,Color("493d32"),4)
	b.quad(Vector3(a,h,.31),Vector3(a,h-.14,.31),Vector3(d,h-.14,.31),Vector3(d,h,.31),lip.darkened(.07))
	var n:=maxi(1,roundi(width/.44))
	for j in range(n):
		var l:=a+width*j/n
		var t:=a+width*(j+1.)/n
		var thick:float=r.randf_range(.051,.092)
		var tint:=green.lightened(r.randf_range(.01,.084))
		b.quad(Vector3(l,h,.328),Vector3(l,h-thick,.328),Vector3(t,h-thick*.62,.328),Vector3(t,h,.328),tint)
		b.tri(Vector3(l,h-.077,.325),Vector3(l+.33*(t-l),h-r.randf_range(.17,.35),.325),Vector3(t,h-.109,.325),lip)
		if r.randf()<.51:
			var o:=Vector3(lerpf(l,t,.51),h,-.467)
			for blade in range(4):
				var off:=r.randf_range(-.101,.088)
				var stem:=o+Vector3(off,0.,.005*blade)
				b.tri(stem,stem+Vector3(.027,0,0),stem+Vector3(off+.024,r.randf_range(.049,.20),0.),tint.darkened(.22))
	for marker in [[cap0,a,1.],[cap1,d,-1.]]:
		if marker[0]:
			var x:float=marker[1]
			b.tri(Vector3(x,h,.34),Vector3(x,h-.12,.34),Vector3(x+minf(.29,width)*marker[2],h,.34),Color("c4bc7e"))

# A split board, a lifting cradle and a crossing suspended from an iron
# traveller have separate profiles. Only the two live machines are banded.
func _cradle(b,w:float,p:Dictionary):
	var broken:bool=p.get("fragile",false)
	var tint:=Color("a96c43") if broken else Color("926c47")
	var dark:=Color("513a30")
	var metal:=Color("474c47")
	b.box(Vector3(0,-.154,-.51),Vector3(w,-.044,.241),dark)
	var n:=roundi(w/.35)
	for j in range(n):
		var left:=w*j/n
		var right:=w*(j+1.)/n
		b.box(Vector3(left,-.108,-.521),Vector3(right-.015,0,.26),tint.lightened(.065*(j%3)))
		b.box(Vector3(left,-.038,.255),Vector3(right-.015,0,.283),Color("dec580"))
	if broken:
		for edge in [.26,.62]:
			var origin:=Vector3(w*edge,0,.29)
			var pt:=origin+Vector3(.057,-.08,0.)
			var col:=Color("352928")
			b.limb(origin,pt,.025,.02,col,4)
			b.limb(pt,pt+Vector3(-.09,-.082,0),.018,.014,col,4)
			b.tri(pt+Vector3(.044,-.041,0),pt+Vector3(.321,-.131,0),pt+Vector3(.238,-.0,0),tint)
		return
	for x in [.16,w-.16]:
		b.box(Vector3(x-.067,-.23,-.527),Vector3(x+.064,.018,.304),metal)
		b.hull(Vector3(x,-.092,.313),Vector3(.042,.042,.024),Color("c6bc87"),0,6)
		if not p.vertical:
			b.limb(Vector3(x,-.021,-.52),Vector3(w*.5,1.493,-.52),.028,.027,Color("5c4436"),4)
	if p.vertical:
		b.limb(Vector3(.14,-.17,0.),Vector3(w*.5,-.39,0.),.062,.061,tint,5)
		b.limb(Vector3(w*.5,-.39,0.),Vector3(w-.14,-.17,0.),.061,.065,tint,5)
	else:
		var hook:=Vector3(.5*w,1.496,-.50)
		b.hull(hook,Vector3(.159,.159,.121),metal,0,10)
		b.hull(hook+Vector3(0,0,.126),Vector3(.092,.092,.056),Color("d0ad66"),0,8)

