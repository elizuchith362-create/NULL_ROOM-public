extends Node3D
## The Bell Ward. A batched little theatre in vertex colour, like Hoshi no Mori.
## All x/y dimensions below are game units; the buildings use the full z axis.
const U:=.035
const TILT:=1.85/12.
const MAP=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const END:=MAP.LATE_SHIFT+2415.
# END stops new scenery, not existing spans. The last suspended deck reaches
# overhangs its cell; keep the outgoing arch until it clears a wide view.
const CLEAR:=END+600.
const STEP:=294.
const RATE:=[.11,.25,.56,.81,1.11]
# Reserve depth behind the anchored, yawed shops. HighStreet drops a 96-unit
# embankment toward the camera, which otherwise cuts through the lower
# facade on climbs. Shift the three far bands together; paint compensates
# with Z * TILT so the projected horizon and parallax are unchanged.
const Z:=[-15.85,-12.05,-8.33,-3.55,-1.57]
const PARALLAX_Y:=[.045,.13,.24,.43,.0]
const NAMES:=["BlueRidge","Belfries","HighStreet","Portico","Overhead"]
const SLATE:=Color("#344b60")
const LEAD:=Color("#283546")
const SHADE:=Color("#202c39")
const OAK:=Color("#403b3e")
const MOSS:=Color("#3d585a")
const BRONZE:=Color("#84745e")
const LIGHT:=Color("#cec08d")
const TONE:=[Color("#61768b"),Color("#55808c"),Color("#506e72"),Color("#705365"),Color("#66869a")]
const SKY_TOP:=[Color("#0e182b"),Color("#0d2332"),Color("#0e1f2a"),Color("#1d172c"),Color("#132136")]
const SKY_LOW:=[Color("#8296b0"),Color("#6e989f"),Color("#698792"),Color("#795d6d"),Color("#778da0")]
const SKY_CODE:="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 deep;
uniform vec3 haze;
uniform float run;
uniform float outdoors;
uniform float moon;
float hash(vec2 p){return fract(sin(dot(p,vec2(31.73,12.37)))*18303.7);}
void fragment(){
	vec2 p=(UV-.5)*vec2(500.0,512.0);
	vec2 s=vec2(p.x+run,p.y);
	float altitude = smoothstep(-104.0,14.0,p.y);
	vec3 c=mix(deep,haze,altitude*.87);
	vec2 star=s/9.0;
	float stipple=hash(floor(star));
	float sparkle=(1.0-smoothstep(.014,.052,length(fract(star)-vec2(.15+stipple*.53,.08+fract(stipple*125.3)*.71))));
	c+=vec3(.46,.56,.6)*stipple*step(.79,stipple)*sparkle*(1.0-altitude)*outdoors;
	float d=length(p-vec2(moon,-62.0));
	float light=exp(-d*.046)*.33+(1.0-smoothstep(9.25,9.65,d))*.83;
	c=mix(c,vec3(.78,.88,.87),min(light,1.0)*outdoors);
	// Two long wisps of moonlit cirrus. No animated noise or alpha overdraw.
	float wisp=abs(p.y+53.0+3.6*sin(s.x*.027)+s.x*.014-13.0*sin(s.x*.0045));
	float fog=smoothstep(.38,.95,altitude)*(1.0-smoothstep(1.5,39.0,abs(p.y+1.5)));
	c+=vec3(.068,.082,.095)*fog;
	c+=vec3(.045,.056,.068)*(1.0-smoothstep(.08,3.8,wisp))*outdoors*(1.0-altitude)*.51;
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
"""
# Solid faceted forms share a single material. Face tones are baked, including
# cool ridge light and warm window light, so enabling shadows is unnecessary.
class Ink:
	var p:=PackedVector3Array()
	var c:=PackedColorArray()
	var idx:=PackedInt32Array()
	var space:=Transform3D.IDENTITY
	var veil:=Color("#486277")
	var dust:=0.
	func frame(x:float,y:float,z:float,yaw:=0.,sx:=1.,sy:=1.)->void:
		space=Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(sx,sy,sx)),Vector3(x,y,z))
	func point(v:Vector3,col:Color)->void:
		var w:=space*v
		p.append(w*.035)
		var tint:=col
		if dust>0.:
			var light:=smoothstep(-37.,51.,w.y)
			tint=col.darkened((1.-light)*.255).lerp(veil,.035*light)
		c.append(tint.lerp(veil,dust))
	func tri(a:Vector3,b:Vector3,d:Vector3,col:Color)->void:
		var i:=p.size()
		point(a,col);point(b,col);point(d,col)
		idx.append(i);idx.append(i+1);idx.append(i+2)
	func face(a:Vector3,b:Vector3,d:Vector3,e:Vector3,col:Color,top:=Color.TRANSPARENT)->void:
		var i:=p.size()
		point(a,col);point(b,col);point(d,col if top.a==0. else top);point(e,col if top.a==0. else top)
		idx.append(i);idx.append(i+1);idx.append(i+2)
		idx.append(i);idx.append(i+2);idx.append(i+3)
	func stone(x:float,y:float,z:float,w:float,h:float,d:float,col:Color,contrast:=.13)->void:
		var a:=Vector3(x-w*.5,y,z)
		var b:=a+Vector3(w,0,0)
		var v:=Vector3(0,h,0)
		var k:=Vector3(0,0,-d)
		var q:=col.darkened(contrast)
		var s:=col.lightened(contrast*.42)
		face(a,b,b+v,a+v,q,col)
		# Fixed orthographic pitch: only the upper cap and the side facing
		# us are visible. This also keeps adjoining shop walls watertight.
		if space.basis.x.z<-.0001:
			face(a+k,a,a+v,a+k+v,q.darkened(.22),q.darkened(.12))
		elif space.basis.x.z>.0001:
			face(b,b+k,b+v+k,b+v,q.darkened(.13),q)
		face(a+v,b+v,b+v+k,a+v+k,s)
	func stem(a:Vector3,b:Vector3,r0:float,r1:float,col:Color,k:=5)->void:
		var axis:=(b-a).normalized()
		var u:=axis.cross(Vector3.FORWARD if absf(axis.z)<.9 else Vector3.UP).normalized()
		var v:=axis.cross(u)
		for j in k:
			var t:=TAU*j/k+.42
			var f:=TAU*(j+1)/k+.42
			var n:=u*cos(t)+v*sin(t)
			var m:=u*cos(f)+v*sin(f)
			var shine:=n.y*.13-n.x*.08
			var tone:=col.lightened(shine*.66) if shine>0. else col.darkened(-shine*1.6)
			face(a+n*r0,a+m*r0,b+m*r1,b+n*r1,tone)
	func beam(x:float,y:float,x2:float,y2:float,z:float,r:float,col:Color)->void:
		stem(Vector3(x,y,z),Vector3(x2,y2,z),r,r,col,4)
	func gem(o:Vector3,w:float,h:float,d:float,col:Color,k:=5)->void:
		for j in k:
			var a:=TAU*j/k+.25
			var b:=TAU*(j+1)/k+.25
			var q:=o+Vector3(cos(a)*w,sin(a*2.)*h*.15,sin(a)*d)
			var s:=o+Vector3(cos(b)*w,sin(b*2.)*h*.15,sin(b)*d)
			var t:=col.lightened(.055*maxf(0.,sin(a))) if j%2>0 else col
			tri(q,s,o+Vector3(-w*.12,h,.1),t)
			tri(q,s,o+Vector3(w*.12,-h,0),t.darkened(.24))
	func ring(x:float,y:float,z:float,rx:float,ry:float,width:float,depth:float,col:Color,k:=16,arch:=false)->void:
		var angle:=PI if arch else TAU
		for j in k:
			var a:=angle*j/k
			var b:=angle*(j+1)/k
			var f:=Vector3(x+rx*cos(a),y+ry*sin(a),z)
			var g:=Vector3(x+rx*cos(b),y+ry*sin(b),z)
			var h:=f-Vector3(cos(a)*width,sin(a)*width,0)
			var i:=g-Vector3(cos(b)*width,sin(b)*width,0)
			var back:=Vector3(0,0,-depth)
			var tone:=col.lightened(.036*(j%3)) if j%4 else col.darkened(.12)
			face(f,g,i,h,tone)
			face(h,i,i+back,h+back,tone.darkened(.39))
			face(f,g,g+back,f+back,tone.lightened(.06))
			if depth>2.:
				face(f+back,g+back,i+back,h+back,tone.darkened(.24))
	func build(material:Material)->ArrayMesh:
		var out:=ArrayMesh.new()
		if p.is_empty():return out
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=p
		arrays[Mesh.ARRAY_COLOR]=c
		arrays[Mesh.ARRAY_INDEX]=idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		out.surface_set_material(0,material)
		return out

var mat:=StandardMaterial3D.new()
var sky_material:=ShaderMaterial.new()
var sky:MeshInstance3D
var bands:Array[Dictionary]=[]
var cache:Dictionary={}
var floors:Array[Dictionary]=[]
var lanterns:Dictionary={}
var active:= -100000
var light_dust:MultiMeshInstance3D
var last_hue:=-20.
func _attach(mesh:Mesh,label:String)->MeshInstance3D:
	var o:=MeshInstance3D.new()
	o.name=label
	o.mesh=mesh
	o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)
	return o

func _district(x:float)->int:
	var d:=0
	while d<4 and x>=float(MAP.DISTRICTS[d+1]):d+=1
	return d

func _ground(x:float)->float:
	var a:=0
	var b:=floors.size()
	while a<b:
		var m:=(a+b)>>1
		if float(floors[m].x0)<=x:a=m+1
		else:b=m
	return float(floors[maxi(a-1,0)].y)

func setup(data:Dictionary)->void:
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=1.
	var shader:=Shader.new()
	shader.code=SKY_CODE
	sky_material.shader=shader
	var sky_frame:=QuadMesh.new()
	sky_frame.size=Vector2(500.,512.)*U
	sky_frame.material=sky_material
	sky=_attach(sky_frame,"UpperAir")
	for f:Dictionary in data.platforms:
		if f.kind=="floor":floors.append(f)
	floors.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.x0<b.x0)
	for i in RATE.size():
		var draw:=[]
		for j in 3:draw.append(_attach(null,NAMES[i]+str(j)))
		# Bridge cables overhang their cell by 245; retain the outgoing span.
		if i==2:draw.append(_attach(null,"HighStreetTrailingSpan"))
		bands.append({"draw":draw,"last":-100000,"sample":-100000,"lo":0.,"hi":0.})
	_waymarks(data)
	_houses()
	_make_fireflies()
	paint(float(data.start.x),-30.,0)

# Seen through the lanes, the valley is a landscape, not a cliff face.
# Joint heights and depths are shared across cells and both riverbanks.
func _valley(b:Ink,iv:int)->void:
	var sky:=Color("#5c7a87")
	var veil:=b.veil
	b.veil=sky
	var dust:=b.dust
	b.dust=.19
	for rear in [true,false]:
		var tone:=Color("#62768b") if rear else Color("#435a6b")
		tone=tone.lerp(sky,.32)
		var haze:=Color("#78949e").lerp(sky,.5)
		var base:=23. if rear else 11.
		var z:=-30. if rear else 0.
		var last:=Vector3(0.,base,z)
		var n:=28 if rear else 24
		for j in range(1,n+1):
			var t:=float(j)/n
			var slope:=sin(PI*t)
			var phase:=iv*2.19+(.36 if rear else 2.17)
			var shoulder:=sin(t*5.1+phase)*9.+sin(t*11.2+phase)*3.8+sin(t*24.9+phase)*1.1
			var high:=base+slope*(shoulder*1.24+(2.4 if rear else -2.3))
			var next:=Vector3(t*STEP,high,z)
			# Let the lower ridge lose contrast in the mist; no vertical
			# shafts of rock or hard level trim behind the skyline.
			b.face(last,next,Vector3(next.x,-30.,z),Vector3(last.x,-30.,z),tone,haze)
			if not rear and j>1 and j<n and shoulder>1.:
				for k in 4:
					var u:=last.lerp(next,.11+k*.247)+Vector3(0.,-.85,.4)
					var h:=2.25+1.5*sin(j*3.72+k*4.05+phase)
					var dx:=Vector3(1.9,0.,0.)
					b.tri(u-dx,u+dx,u+Vector3(.14,h,0.),tone)
			last=next
	b.dust=dust
	b.veil=veil

# Distant serrated escarpments. The low edges are buried in the ravine;
# no straight bottom edge is visible even under the open bridge.
func _ridge(b:Ink,r:RandomNumberGenerator,d:int,id:int)->void:
	if d<2:
		_valley(b,id)
		return
	var core:Color=Color("#39556a").lerp(TONE[d],.4)
	for pass_id in 2:
		var low:=24. if pass_id==0 else 5.
		var c:=core.lightened(.058) if pass_id==0 else core
		var v:=Vector3(-3.,low,-25.+pass_id*27.)
		for i in range(1,15):
			var height:=r.randf_range(-8.,13.)+sin(float(i)*.64+id)*8.
			var f:=Vector3(-3.+300.*i/14.,low+(height if i<14 else 0.),v.z if i==14 else (-25.+pass_id*27.+r.randf_range(-6.,6.)))
			if d==4 and i<14:
				# Broad, receding shoulders give the hanging decks a quiet
				# silhouette instead of fourteen identical sawteeth.
				var phase:=float(i)*PI/14.
				f.y=low+height*.42+sin(phase)*(9.5+12.*sin(phase*3.1+id*1.7))
			var mid:=v.lerp(f,.51)+Vector3(r.randf_range(-3.,3.),r.randf_range(0.,8.)*(.46 if d==4 else 1.),1.)
			var wall:=Vector3(mid.x+3.,-47.,mid.z+11.)
			var feel:=c.lerp(Color("#839fa4"),r.randf_range(.01,.14))
			b.tri(v,mid,wall,feel)
			b.tri(mid,f,wall,feel.darkened(.092))
			b.tri(v,wall,Vector3(v.x,-47.,v.z+7.),c)
			b.tri(f,wall,Vector3(f.x,-47.,f.z+7.),c.darkened(.06))
			b.face(Vector3(v.x,-280.,v.z),Vector3(f.x,-280.,f.z),Vector3(f.x,-45.,f.z+7.),Vector3(v.x,-45.,v.z+7.),c.darkened(.3),c)
			v=f

func _gable(b:Ink,w:float,y:float,h:float,depth:float,tone:Color,detail:bool)->void:
	var f:=depth*.5
	var e:=w*.57
	var peak:=Vector3(0,y+h,f+3.)
	var far:=Vector3(0,y+h,-f-1.)
	var underside:=Color("#202b3b")
	var edge:=tone.lightened(.095)
	var gable:=tone.darkened(.09)
	for sign_x:float in [-1.,1.]:
		var v:=peak
		var u:=far
		for i in range(1,4):
			var t:=float(i)/3.
			var q:=Vector3(sign_x*t*e,y+h*pow(1.-t,1.4),f+3.+t*1.2)
			var p:=Vector3(q.x,q.y,-f-1.)
			var side:=tone.lightened(.077) if sign_x<0. else tone.darkened(.115)
			var a:=Vector3(v.x,y,f)
			var z:=Vector3(q.x,y,f)
			b.face(a,z,Vector3(q.x,q.y,f),Vector3(v.x,v.y,f),gable,gable.darkened(.235))
			b.face(v,q,p,u,side,side.darkened(.14))
			b.face(v,q,q-Vector3.UP*2.2,v-Vector3.UP*2.2,underside)
			if detail:
				b.stem(v+Vector3(0,.22,.32),q+Vector3(0,.22,.32),.69,.58,edge,4)
				b.stem(q+Vector3(0,.25,0),p+Vector3(0,.25,0),.43,.35,tone.lightened(.09),4)
			v=q;u=p
		if detail:
			b.beam(sign_x*.9,y+h-3.,sign_x*e*.8,y-1.,f+1.1,1.0,OAK)
			b.stone(sign_x*e,y-.8,f+5.7,1.7,2.6,depth+6.,edge)
	if detail:
		b.stem(peak,far,1.1,1.,edge,5)
		b.gem(peak,1.1,2.9,1.,edge)
		b.stone(0,y,f+1.1,2.,h-2.,1.6,OAK)

# Flush insets on the glass do not need hidden caps or returns. Keep the
# relief on the sill and the jambs but spend those triangles on the ground.
func _inset(b:Ink,x:float,y:float,z:float,w:float,h:float,col:Color,shade:=.13)->void:
	var l:=Vector3(x-w*.5,y,z)
	var r:=Vector3(x+w*.5,y,z)
	b.face(l,r,r+Vector3.UP*h,l+Vector3.UP*h,col.darkened(shade),col)

func _window(b:Ink,x:float,y:float,z:float,w:float,h:float,on:bool,fine:bool)->void:
	var warm:=Color("#e3ad72")
	var glass:=warm if on else Color("#283746")
	b.stone(x,y-.9,z,w+1.7,h+2.,1.6,Color("#262e39"))
	_inset(b,x,y,z+.47,w,h,glass,.36 if on else .16)
	if fine:
		b.stone(x,y-.9,z+1.15,w+3.,1.1,2.,Color("#75645a"))
		_inset(b,x,y,z+.93,.74,h,OAK)
		_inset(b,x,y+h*.55,z+.94,w,.73,OAK)
		if on:_inset(b,x-w*.24,y+h*.66,z+.98,w*.33,h*.26,LIGHT)
	elif on:
		_inset(b,x,y,z+.8,.71,h,OAK)
		_inset(b,x,y+h*.63,z+.8,w,.63,OAK)

func _masonry(b:Ink,r:RandomNumberGenerator,x:float,top:float,w:float,tone:Color,fine:=true)->void:
	b.stone(x,-234.,9.,w,234.+top,21.,tone,.32)
	b.stone(x,top-5.,10.,w+2.,3.,23.,tone.darkened(.23))
	b.stone(x,top-2.,11.,w+4.,3.6,25.,tone.lightened(.09))
	var k:=top-7.
	for i in range(9 if fine else 4):
		var h:=r.randf_range(5.,11.)
		var v:=r.randf_range(.31,.76)*w
		var sx:=1. if i%2 else -1.
		b.stone(x+(w-v)*.5*sx,k-h,9.5,v,h-.55,1.15,tone.lightened(.02+.026*float(i%3)))
		k-=h
	if fine:
		b.stone(x-w*.41,top-79.,10.,w*.13,74.,2.,tone.lightened(.055))
		b.stone(x+w*.4,top-79.,10.,w*.15,74.,2.,tone.darkened(.19))

func _strand(b:Ink,r:RandomNumberGenerator,o:Vector3,length:float,width:float,tone:Color)->void:
	var v:=o
	for j in 5:
		var t:=float(j+1)/5.
		var p:=o+Vector3(sin(t*5.+o.x)*1.7,-length*t,sin(t*3.)*.4)
		b.stem(v,p,width*(1.-t*.62),width*(1.-t*.74),tone,3)
		var dir:float=-1. if j%2==0 else 1.
		var end:=v+Vector3(r.randf_range(1.9,4.5)*dir,r.randf_range(-4.,-2.),1.)
		b.tri(v,v+Vector3(1.9*dir,.35,1.),end,tone.lightened(.072))
		b.tri(v,p.lerp(v,.6),end,tone)
		v=p

# Each parallax strip has a real street. House sills and paving sample
# the same grade. The boundary heights match in every variant; the last
# block eases down to the towpath, not to a cliff or an open horizon.
func _grade(x:float,iv:int,far:bool,canal:bool,shore:bool)->float:
	var base:=2. if far else -8.8
	var towpath:=-7. if far else -14.
	if canal:return towpath
	var shoulder:=sin(PI*clampf(x/STEP,0.,1.))
	var slope:float=[2.25,-1.65,1.3,-2.45][iv]
	return lerpf(base,towpath,smoothstep(25.,STEP-10.,x) if shore else 0.)+slope*shoulder*shoulder

# Across the camera the lane turns gently, widening and narrowing. The
# rear edge disappears under the buildings; the face drops below the view
# so an opening in the playable wall looks into a cut, not into the sky.
func _streetbed(b:Ink,iv:int,far:bool,canal:bool,shore:bool)->void:
	b.frame(0.,0.,0.)
	var dust:=b.dust
	var veil:=b.veil
	# Keep the street in the same air across the district boundary.
	# The aqueduct above is more distant and uses its own stronger haze.
	b.dust=.5 if far else .43
	b.veil=Color("#547386")
	var slate:=Color("#4a5c68") if far else Color("#48515a")
	var water:=Color("#3b5762")
	var n:=4 if far else 7
	var rear:=Vector3.ZERO
	var curb:=Vector3.ZERO
	var verge:=Vector3.ZERO
	var bank:=Vector3.ZERO
	var shelf:=Vector3.ZERO
	var toe:=Vector3.ZERO
	var bottom:=Vector3.ZERO
	for k in range(n+1):
		var t:=(float(k)+(.24*sin(4.51*k+iv) if k>0 and k<n else 0.))/n
		var x:=t*STEP
		var y:=_grade(x,iv,far,canal,shore)
		var wet:=1. if canal else (smoothstep(.06,.98,t) if shore else 0.)
		var curve:=sin(t*PI)*sin((t*1.6+iv)*PI)*7.
		var q:=Vector3(x,y,-43.)
		var r:=Vector3(x,y-.5,(29. if far else 47.)+curve)
		var s:=Vector3(x,y-1.7,(43. if far else 65.)+curve)
		var h:=Vector3(x,y-4.-wet*4.,82. if far else 93.)
		# Break up the cut with asymmetric bands of rock, receding
		# below the lane. Identical end sections keep each join sealed.
		var wave:=sin(t*PI)*sin(16.*t+iv)
		var ledge:=h+Vector3(0.,-8.+wave*3.9,1.4)
		var foot:=h+Vector3(curve*1.66,-34.-curve*1.58+wave*5.,2.6)
		var deep:=h+Vector3(0.,-195.,3.)
		if k>0:
			var tint:=slate.lerp(water,wet)
			var rock:=tint.lerp(Color("#25353e"),.62)
			# Keep one palette across the road and towpath. Do not
			# switch the entire cross-section on the first wet cell.
			var shore_a:=tint.lerp(rock,.23)
			var shore_b:=tint.lerp(rock,.36)
			var ledge_b:=tint.lerp(rock,.58)
			var foot_b:=rock.darkened(.18)
			b.face(rear,q,r,curb,shore_a,shore_b)
			if not far and not canal and wet<.3:
				# Oblique recesses catch a trace of moonlight on the receding
				# road. Broken joints, never a long playable-looking edge.
				for j in 2:
					var along:=(k+iv+j)%3
					var u:=.1+along*.21
					var depth:=.26+j*.39
					var a:=rear.lerp(curb,depth).lerp(q.lerp(r,depth),u)+Vector3.UP*.36
					var point:=a+Vector3(7.4+3.7*along,.0,-.46)
					b.tri(a,point,a+Vector3(-2.,.0,2.9),shore_a.lightened(.076))
					b.tri(a,point,a+Vector3(2.6,.0,-8.),shore_a.darkened(.12))
			b.face(curb,r,s,verge,shore_b,ledge_b)
			b.face(verge,s,h,bank,ledge_b,rock)
			b.face(bank,h,ledge,shelf,rock,rock.lerp(foot_b,.43))
			b.face(shelf,ledge,foot,toe,rock.lerp(foot_b,.43),foot_b)
			b.face(toe,foot,deep,bottom,foot_b,Color("#172939"))
			if not far and (k+iv)%2:
				var lo:=shelf.lerp(toe,.25)+Vector3.BACK*.7
				var hi:=ledge.lerp(foot,.4)+Vector3.BACK*.7
				var facet:=lo.lerp(hi,.31)-Vector3.UP*6.5
				b.tri(lo,hi,facet,rock.lightened(.029))
		rear=q;curb=r;verge=s;bank=h;shelf=ledge;toe=foot;bottom=deep
	b.dust=dust
	b.veil=veil

# Small roof groups merge into a single skyline. Only chimneys and a
# narrow parish lantern occasionally break the line above the foothills.
func _roofline(b:Ink,r:RandomNumberGenerator,iv:int,canal:bool,shore:bool)->void:
	_streetbed(b,iv,true,canal,shore)
	b.frame(0.,0.,0.)
	var old_dust:=b.dust
	b.dust=.38 if canal else .28
	var slate:=Color("#2a4357").lerp(TONE[1],.21 if canal else .02)
	var mist:=Color("#577387").lerp(TONE[1],.45 if canal else .12)
	var tiles:=Color("#51667a").lerp(TONE[1],.28 if canal else .08)
	var n:=9
	for j in n:
		var t:=float(j)/n
		var s:=float(j+1)/n
		var x0:=STEP*t+sin(t*PI)*sin(iv*1.91+t*9.)*13.
		var x1:=STEP*s+sin(s*PI)*sin(iv*1.91+s*9.)*13.
		var x:=(x0+x1)*.5
		var grade:=_grade(x,iv,true,canal,shore)
		var z:=-6.+3.*posmod(j+iv,3)
		var shoulder:=sin(t*PI)*(4.2+4.8*sin(t*6.2+iv*2.5))
		var y:=grade+7.5+shoulder+2.4*sin(j*2.28+iv)
		var a:=Vector3(x0,y,z)
		var c:=Vector3(x1,y,z)
		var rise:=r.randf_range(5.1,12.4)
		var left:=Vector3(x0+r.randf_range(2.4,5.2),y+rise,z-4.)
		var steep:=(j+iv)%3==0 or j==iv+3
		var right:=Vector3(x1-2.,y+rise-.61,z-4.)
		if steep:
			left.x=x-3.6
			left.y+=1.5
			right.x=x+4.9
		if not steep and (j+iv)%2==0:
			left.x+=2.9;right.x-=4.9;right.y+=2.5
		var wall:=slate.lerp(mist,.07*float((j+iv)%4))
		b.face(Vector3(x0,grade-6.,z),Vector3(x1,grade-6.,z),c,a,slate,wall)
		b.face(a,c,right,left,wall,tiles)
		if steep:
			b.tri(a,c,Vector3(x-3.6,y+rise+.75,z+.23),wall)
			b.stone(x-3.6,y+1.5,z+.48,1.9,3.7,.5,slate.darkened(.42))
		if (j+2*iv)%4==0:
			b.stone(x+1.,y+rise-1.,z-3.,2.5,5.1,2.2,wall)
			b.stone(x+1.,y+rise+4.,z-3.,3.2,.65,2.6,wall)
		if r.randf()<.55:
			var start:=x+r.randf_range(-6.,1.)
			for k in r.randi_range(1,3):
				var q:=Vector3(start+k*3.,y-5.5,z+.22)
				var w:=Vector3(1.15,0.,0.)
				b.face(q,q+w,q+w+Vector3.UP*2.4,q+Vector3.UP*2.4,Color("#756f65"),Color("#b8a377"))
		if (iv==3 and j==4 and not canal) or (iv==2 and j==2 and canal):
			var cap:=Vector3(x,y+18.,z+4.)
			var tip:=cap+Vector3(0.,16.,-1.)
			var w:=Vector3(8.5,0.,0.)
			b.stone(x,grade-4.,cap.z,14.,cap.y-grade+4.,4.,wall)
			b.stone(x,cap.y-2.,cap.z+.17,16.,2.,5.,slate)
			b.tri(cap-w,cap+w,tip,wall)
			b.tri(cap+Vector3(.5,0.,.25),cap+w,tip,tiles)
			b.stone(x,tip.y-1.,tip.z,.55,4.5,.6,slate)
			b.tri(tip+Vector3.UP*3.4,tip+Vector3.UP*1.5,tip+Vector3(5.,2.7,0.),slate)
			for k in [-3.,0.,3.]:
				b.stone(x+k,cap.y-9.,cap.z+.3,1.8,5.6,.5,Color("#182833"))
				b.stone(x+k,cap.y-8.4,cap.z+.5,1.,2.2,.5,BRONZE)
	b.dust=old_dust

# Two short returns turn away from one another into the alleys. Their
# irregular planted tops and shadowed caps cannot be mistaken for playable
# pavement. All shop frontages, doors and stalls stay in the actual street.
func _terrace(b:Ink,r:RandomNumberGenerator,iv:int,far:bool,shore:bool)->void:
	if far:
		_roofline(b,r,iv,false,shore)
		return
	_streetbed(b,iv,false,false,shore)
	var old_dust:=b.dust
	b.dust=.29
	var centre:float=[142.,89.,186.,130.][iv]
	for side:float in [-1.,1.]:
		var x:=centre+side*(15.+iv*3.)
		var a:=x+side*(24.+5.*iv)
		var w:=minf((STEP-a if side>0. else a)-4.,58.+28.*sin(iv*2.73+side*1.12))
		if w<9.:continue
		var y:=_grade(a,iv,false,false,shore)
		var eave:=y+9.+3.*cos(side+iv*2.16)
		var wall:=Color("#384957")
		var shade:=Color("#203444")
		var top:=Vector3(a,eave,24.)
		var back:=Vector3(x,eave-1.,-36.)
		var foot:=Vector3(a,y-6.,24.)
		var end:=Vector3(x,y-5.,-36.)
		var dx:=Vector3(side*w,-3.2,-11.)
		var cap:=Vector3.UP*1.16
		b.face(foot,end,back,top,shade.darkened(.23),shade)
		b.face(foot,foot+dx,top+dx,top,shade.darkened(.28),wall)
		b.face(top,top+dx,top+dx+cap,top+cap,wall,Color("#455663"))
		b.face(top,back,back+cap,top+cap,shade,wall)
		b.stone(a,y-5.,24.6,4.2,eave-y+7.,5.1,wall)
		b.stone(a,eave+2.,24.8,5.2,.94,5.8,wall.lightened(.06))
		# Wind-swept courtyard laurels behind the wall, not a second
		# building that would slide behind doors with the camera.
		var green:=Color("#244049")
		var count:=maxi(2,ceili(w/13.))
		for j in count:
			var u:=(j+.5)/count
			var o:=top+dx*u-Vector3(0.,1.,10.)
			var h:=r.randf_range(6.,10.)+sin(u*PI)*4.
			b.gem(o,8.9,h,6.,green,6)
			b.gem(o+Vector3(-3.,h*.4,3.),5.,h*.65,3.,green.lightened(.027))
		if w>35. and ((side<0.)==(iv%2==0) or iv==2):
			_spire_tree(b,a+side*14.,y-2.,-5.,r.randf_range(32.,46.),green)
			_spire_tree(b,a+side*27.,y-2.,-6.,r.randf_range(22.,27.),green)
		var rear:=back+Vector3(side*w*.75,0.,0.)
		b.face(foot+dx,Vector3(rear.x,y-5.,rear.z),rear,top+dx,shade,wall.darkened(.09))
		var s:=Vector3(a,y+.5,24.4)
		var t:=s+Vector3(-side*8.,-.09,19.)
		var step_x:=Vector3(dx.x,0.,dx.z)
		b.face(s,s+step_x,t+step_x,t,Color("#172835"),Color("#3c4b56"))
	b.dust=old_dust
	if shore:
		# The canal apron rises out of the last stretch of lane, not from
		# a hard vertical cut at the first row of water-facing workshops.
		var veil:=b.veil
		b.dust=.52
		b.veil=Color("#486477").lerp(TONE[1],.81)
		_canal_bank(b,iv,true)
		b.dust=old_dust
		b.veil=veil

func _quay(b:Ink,r:RandomNumberGenerator,iv:int)->void:
	_roofline(b,r,iv,true,false)

# The opposite bank is a retaining apron, not a second traversable arch
# bridge. Bury its lower courses in the terrace and recess its top into the
# bank. Each bank return faces the canal and tapers into the same far datum.
# The real arrival aqueduct is a single world-anchored landmark at 6894.
func _canal_bank(b:Ink,iv:int,approach:=false)->void:
	b.frame(0.,0.,0.)
	var face:=Color("#435b64")
	var slope:=Color("#344d59")
	var start:=STEP*.57 if approach else 0.
	var drop:=Vector3.DOWN*41. if approach else Vector3.ZERO
	var rear:=Vector3(start,-8.,34.)+drop
	var rim:=Vector3(start,-22.,58.)+drop
	var low:=Vector3(start,-34.,61.)+drop
	for i in range(1,7):
		var k:=float(i)/6.
		var x:=lerpf(start,STEP,k)
		var fall:=drop*(1.-smoothstep(0.,.94,k))
		var ripple:=sin(PI*k)*(2.3*sin(k*7.7+iv)-1.5)
		var v:=Vector3(x,-8.+ripple*.6,34.)+fall
		var w:=Vector3(x,-22.+ripple,58.+ripple*.61)+fall
		var z:=Vector3(x,-34.+ripple*.42,61.)+fall
		b.face(rear,v,w,rim,face.darkened(.06),face)
		b.face(rim,w,z,low,slope,face.darkened(.08))
		b.face(low,z,Vector3(x,-50.,64.),Vector3(low.x,-50.,64.),slope.darkened(.09),slope)
		# Buried lengthwise courses, not transverse walkable lips.
		if (i+iv)%3!=1:
			var p:=rim.lerp(w,.17)+Vector3(0.,-4.,1.2)
			var q:=rim.lerp(w,.86)+Vector3(0.,-5.,1.2)
			b.face(p,q,q+Vector3(0.,-1.1,0.),p+Vector3(0.,-1.6,0.),slope.darkened(.081))
		rear=v
		rim=w
		low=z
	# One buttressed drainage outlet faces across the gap; it has no pale
	# top plane or handrail that could read as the player's destination.
	if not approach and iv in [0,2]:
		var x:=108. if iv==0 else 206.
		b.frame(x,0.,61.)
		var shadow:=Color("#2d4049")
		b.stone(0.,-46.,2.7,18.,13.5,4.,shadow)
		b.ring(0.,-33.,3.,10.65,7.2,1.8,2.1,slope,10,true)
		b.stone(0.,-46.,3.6,17.,5.9,1.6,shadow.darkened(.12))

func _column(b:Ink,x:float,z:float,w:float,y:float,tone:Color,red:=false)->void:
	var trim:=Color("#755051") if red else Color("#766452")
	b.stem(Vector3(x,-211.,z),Vector3(x,y,z),w*1.07,w,tone,8)
	for s:float in [-1.,1.]:
		b.beam(x+s*w*.69,-104.,x+s*w*.64,y,z+w*.81,w*.105,tone.lightened(.064))
		b.beam(x+s*w*.89,y-10.,x+s*w*2.6,y+12.,z+w*.23,w*.35,tone.darkened(.08))
	# A fluted edge with five courses catches the lancet's rim light.
	b.beam(x-w*.44,-76.,x-w*.39,y-7.,z+w*.96,w*.094,Color("#776974") if red else Color("#627c7c"))
	b.beam(x+w*.47,-76.,x+w*.42,y-7.,z+w*.93,w*.16,tone.darkened(.34))
	for j in 5:
		var sy:=y-17.-float(j)*16.
		b.stem(Vector3(x,sy,z),Vector3(x,sy+.92,z),w*1.059,w*1.055,tone.darkened(.37),8)
	for h:float in [-48.,y-7.]:
		b.stem(Vector3(x,h,z),Vector3(x,h+2.9,z),w*1.17,w*1.27,trim.darkened(.15),8)
		b.stem(Vector3(x,h+2.5,z),Vector3(x,h+3.6,z),w*1.31,w*1.24,trim,8)
	b.stone(x,y-2.,z+w*1.5,w*3.2,5.5,w*3.,tone.lightened(.065))
	b.stone(x,y+3.,z+w,w*2.,145.,w*2.,tone)
	b.gem(Vector3(x,y-6.,z+w*1.2),w*.54,5.4,3.,trim)
	b.gem(Vector3(x,y-6.,z+w*1.48),w*.24,2.4,2.,Color("#935a5b") if red else Color("#99805c"))

# Light pools at the tops of recessed lancets, falling to a common shadow
# below. The open nave has one hierarchy: sill, narrow ribs, then the nearest
# pier. No second foreground medallion competes with the chapter waymarks.
func _lancet(b:Ink,x:float,head:float,w:float,shade:Color,lit:Color)->void:
	var foot:=-91.
	var low:=shade.darkened(.22)
	var sill:=head-w*.91
	b.stone(x,foot,-3.,w*2.+6.,sill-foot,5.,low)
	var bottom:=shade.lerp(lit,.16)
	for j:int in [-1,0,1]:
		var m:=x+float(j)*(w*.65)
		var half:=w*.282
		var spring:=sill+(1.-float(abs(j)))*w*.27
		var cap:=lit.darkened(.069*float(abs(j)))
		var a:=Vector3(m-half,spring,-2.78)
		var d:=Vector3(m+half,spring,-2.78)
		# Diagonal bars of sky cross all three panes in one continuous
		# direction. Light falls off well above the actual ground route.
		var cut:=sill-27.+float(j)*6.7
		var l:=Vector3(m-half,cut-2.89,-2.78)
		var r:=Vector3(m+half,cut+2.89,-2.78)
		var lead:=shade.lerp(cap,.12)
		var pale:=cap.lightened(.085 if j==0 else .026)
		b.face(Vector3(m-half,foot,-2.78),Vector3(m+half,foot,-2.78),r,l,bottom.darkened(.38),shade.lerp(cap,.52))
		b.face(l,r,d,a,shade.lerp(cap,.76),pale)
		b.tri(a,d,Vector3(m,spring+w*.58,-2.78),pale)
		b.stone(m,sill-8.,-2.08,2.*half+.3,1.28,.98,lead)
		if j==0:
			var center:=Vector3(m,sill-7.4,-1.83)
			var east:=Vector3(5.25,0.,0.)
			var peak:=Vector3(0.,11.,0.)
			b.face(center-east,center-peak,center+east,center+peak,lead)
			center.z+=.23
			b.face(center-east*.73,center-peak*.77,center+east*.73,center+peak*.77,pale,shade.lerp(cap,.66))
			center.z+=.16
			b.tri(center-east*.73,center-peak*.77,center,pale.lightened(.1))
	for sx:float in [-1.,1.]:
		var side:=sx*w
		b.stone(x+side,foot,1.,2.3,sill-foot,6.,shade.lightened(.046))
		b.stem(Vector3(x+side,sill,0.),Vector3(x+side*.67,head-w*.36,0.),1.95,1.78,shade.darkened(.165),4)
		b.stem(Vector3(x+side*.67,head-w*.36,0.),Vector3(x,head+1.,0.),1.78,1.42,shade.darkened(.165),4)

func _choir(b:Ink,r:RandomNumberGenerator,d:int,iv:int,far:bool)->void:
	var red:=d==3
	var tone:=Color("#403340") if red else Color("#2a454b")
	var trim:=Color("#755153") if red else Color("#696253")
	if far:
		var shade:=Color("#323743") if red else Color("#263f4b")
		var shine:=Color("#96716f") if red else Color("#7ca6a5")
		# Recessed wall in the same distant cell as the lights; this keeps
		# the sky out and avoids a second, offset set of full arch outlines.
		b.frame(0.,0.,0.)
		b.stone(147.,-195.,-9.,294.1,345.,12.,shade,.39)
		for i in 2:
			var centre:=float(i)*147.+73.5
			var lit:=shine if (i+iv)%2==0 else shine.darkened(.189)
			var top:=63.+float((i+iv)%3)*6.
			_lancet(b,centre,top,25.,shade,lit)
			for side:float in [-1.,1.]:
				var x:=centre+side*44.
				b.stone(x,-110.,-3.,11.,256.,7.,shade,.31)
				b.stone(x-2.*side,-99.,-1.9,4.7,185.,1.2,shade.lightened(.079))
				b.stone(x+2.7*side,-99.,-1.8,1.5,185.,1.3,shade.darkened(.28))
				b.stone(x+side*5.,-110.,-2.4,1.8,256.,1.,tone.lightened(.048))
				b.stone(x,-26.,-1.8,13.,2.3,8.4,tone.lightened(.045))
				b.stone(x,top-25.,-1.8,14.,3.4,8.4,tone.darkened(.085))
			b.stone(centre,-105.,2.,148.,36.,13.,tone.darkened(.34))
			b.stone(centre,-72.,3.,148.,4.,14.,tone)
		return
	var split:float=[151.,131.,162.,143.][iv]
	for i in 2:
		var half:float=(split if i==0 else STEP-split)*.5
		var x:float=half if i==0 else split+half
		var h:float=24.+float((iv+i)%3)*4.
		b.frame(x,0.,-3.)
		b.ring(0,h,6.,half,52.,7.,11.,tone,12,true)
		b.ring(0,h,6.9,half-1.,51.,1.05,1.3,trim,12,true)
		b.stone(0,h+51.,7.,2.*half,91.,13.,tone)
		_column(b,-half,1.,6.3,h,tone,red)
		if i==1 and iv==3:
			_strand(b,r,Vector3(-half+6.,h+18.,7.),r.randf_range(16.,29.),.86,tone.darkened(.31))
		if red and i==1 and iv%2==0:
			# Narrow, worn choir drape instead of repeated crystalline items.
			var red_oak:=Color("#653c48")
			b.stone(half-22.,h+25.,7.,21.,1.5,3.,trim)
			for k in 3:
				var m:=half-29.35+float(k)*5.
				var edge:=h-18.-float(k%2)*7.
				b.face(Vector3(m,edge,6.),Vector3(m+5.,edge-1.,6.),Vector3(m+5.,h+25.,6.),Vector3(m,h+25.,6.),red_oak.darkened(.36),red_oak.darkened(.084*float(k)))
			b.stone(half-22.,h-11.,6.3,15.,.84,.54,trim)
func _bluff(b:Ink,r:RandomNumberGenerator,x:float,top:float,w:float,base:Color)->void:
	var mid:=Vector3(x,top,0.)
	var old:=Vector3(x-w*.5,top-18.,-3.)
	for i in 7:
		var t:=float(i+1)/7.
		var edge:=mid+Vector3((t-.5)*w,r.randf_range(-7.,1.)-absf(.54-t)*23.,r.randf_range(-4.,6.))
		var low:=old+Vector3(-w*.18,-96.,4.)
		var drop:=Vector3(edge.x-w*.18,-200.,4.)
		var col:=base.lightened(r.randf_range(0.,.099))
		b.face(Vector3(low.x,-200.,3.),drop,edge,old,col.darkened(.34),col)
		b.tri(old,edge,low,col.darkened(.125))
		b.tri(old,edge,mid+Vector3(0,-2.,-13.),col.lightened(.11))
		old=edge

func _spire_tree(b:Ink,x:float,y:float,z:float,h:float,col:Color)->void:
	var o:=Vector3(x,y,z)
	b.stem(o,o+Vector3(0,h*.79,0),h*.04,h*.01,col.darkened(.25),4)
	for i in 3:
		var level:=.24+.18*i
		var width:=h*(.229-.044*i)
		var mid:=o+Vector3(0,h*level,0)
		for j in 6:
			var a:=TAU*j/6.+.2*i
			var s:=TAU*(j+1)/6.+.2*i
			var va:=mid+Vector3(width*cos(a),h*.056*sin(4.*a),width*sin(a))
			var vb:=mid+Vector3(width*cos(s),h*.056*sin(4.*s),width*sin(s))
			var q:=mid+Vector3(0,h*.39,0)
			var c:=col.lightened(float((j+i)%3)*.026)
			b.tri(va,q,va.lerp(vb,.5)+Vector3.UP*h*.05,c)
			b.tri(vb,q,va.lerp(vb,.5)+Vector3.UP*h*.05,c.darkened(.09))

func _escarpment(b:Ink,r:RandomNumberGenerator,iv:int)->void:
	# Broad ridges, long gaps and one windward shoulder instead of rows of
	# equally sized cliff spires. The upper branch keeps a clear sky strip.
	var stone:=Color("#365261")
	var root:float=[43.,231.,166.,72.][iv]
	var ridge:float=[21.,29.,8.,39.][iv]
	b.frame(0.,0.,-12.)
	_bluff(b,r,root,ridge,143.,stone)
	_bluff(b,r,220. if root<120. else 54.,-19.+float(iv)*4.,116.,stone.darkened(.14))
	b.frame(root,0.,6.)
	for j in range(4):
		var dx:=float(j-2)*13.+r.randf_range(-4.,4.)
		var h:=r.randf_range(18.,33.)-absf(dx)*.26
		_spire_tree(b,dx,ridge-7.-absf(dx)*.18,r.randf_range(-5.,3.),h,stone.darkened(.30-.04*float(j)))

func _bridge_pier(b:Ink,r:RandomNumberGenerator,x:float,y:float,tone:Color)->void:
	b.frame(x,0.,0.)
	_masonry(b,r,0.,y-39.,23.,tone)
	b.stone(0.,y-38.,6.,11.,40.,15.,tone)
	b.stone(0.,y-.8,7.,16.,3.2,17.,tone.lightened(.046))
	b.stone(0.,y+2.,6.,10.,2.2,14.,tone)
	b.stone(0.,y-35.,6.7,4.5,26.,1.7,tone.darkened(.30))
	b.stone(0.,y-10.,7.8,13.,1.5,17.,tone.darkened(.22))
	for side:float in [-1.,1.]:
		b.beam(side*6.,y-52.,side*24.,y-60.,3.,1.63,tone.darkened(.083))

func _suspension(b:Ink,r:RandomNumberGenerator,iv:int,terminal:bool)->void:
	var h:=-3.
	var tone:=Color("#416576").lerp(Color("#344e5d"),.36)
	if iv in [1,2]:
		b.frame(0.,0.,-14.)
		_bluff(b,r,240.,h-28.,131.,tone.darkened(.08))
		_spire_tree(b,220.,h-42.,-12.,29.,tone.darkened(.26))
		_spire_tree(b,212.,h-46.,-15.,18.,tone.darkened(.29))
	_bridge_pier(b,r,245.,h+44.,tone)
	if terminal:_bridge_pier(b,r,245.+STEP,h+44.,tone)
	b.frame(245.,0.,0.)
	# An old suspension crossing, now lost below the cables. Retain a
	# distant continuous sag, but no long second deck behind the real lift.
	var a:=Vector3(0,h+44.,-5.)
	for i in range(1,15):
		var t:=float(i)/14.
		var q:=Vector3(t*STEP,h+44.-32.*sin(PI*t),-5.)
		b.stem(a,q,.77,.77,tone.darkened(.12),4)
		if i in [3,9,12]:
			b.stem(q,q-Vector3(0.,8.+float((i+iv)%3)*6.,0.),.49,.44,tone.darkened(.11),3)
		if (i==1 and iv%2==0) or (i==14 and iv==3):
			b.stone(q.x-10.5,h-16.,q.z+1.,19.,2.8,6.,tone.darkened(.20))
		a=q
func _lantern(b:Ink,x:float,y:float,z:float,r:float)->void:
	var metal:=Color("#544b45")
	b.stem(Vector3(x,y-4.*r,z),Vector3(x,y+3.*r,z),2.1*r,2.7*r,Color("#dda967"),6)
	b.stem(Vector3(x,y+3.*r,z),Vector3(x,y+5.5*r,z),3.6*r,.8*r,metal,6)
	b.gem(Vector3(x,y-4.8*r,z),2.8*r,1.3*r,2.6*r,metal,5)
	b.gem(Vector3(x,y-.2*r,z+2.1*r),1.4*r,3.*r,.82*r,Color("#f9cf84"),4)
	for s:float in [-1.,1.]:
		b.beam(x+1.9*s*r,y-4.*r,x+2.6*s*r,y+3.*r,z+.9*r,.38*r,metal)

func _lamp(b:Ink,x:float,y:float,dir:float)->void:
	b.frame(x,y,.0)
	b.stem(Vector3(0,-6.,0.),Vector3(0,44.,0.),1.52,.87,Color("#29343c"),6)
	b.stem(Vector3(0,-4.,0.),Vector3(0,5.,0.),3.,1.68,Color("#313a3d"))
	for j:float in [4.,30.,38.]:b.stem(Vector3(0,j,0),Vector3(0,j+1.1,0.),1.8,1.8,BRONZE)
	b.beam(0,39.,13.*dir,42.,0.,.81,SHADE)
	b.beam(0,32.,9.*dir,41.,0.,.78,SHADE)
	b.beam(11.*dir,41.,11.*dir,37.,0.,.43,BRONZE)
	b.gem(Vector3(0,44.,0.),1.3,2.75,1.3,BRONZE.darkened(.11))
	_lantern(b,11.*dir,31.,0.,1.)

func _rail(b:Ink,x:float,y:float,w:float,d:int)->void:
	b.frame(x,y,0.)
	var col:=Color("#263641")
	var n:=maxi(2,roundi(w/13.))
	var dx:=w/n
	for j in range(n+1):
		b.stone(j*dx,-8.,.9,1.35,19.,1.7,col)
		if j==0 or j==n:
			b.stone(j*dx,-6.,1.,2.8,19.,2.1,col)
			b.gem(Vector3(j*dx,13.6,0),1.55,2.5,1.55,BRONZE.darkened(.24))
		if j<n and d!=4:
			b.beam(j*dx,4.,j*dx+dx*.5,9.,0.,.58,col)
			b.beam(j*dx+dx*.5,9.,j*dx+dx,4.,0.,.58,col)
	b.stone(w*.5,10.,1.4,w+2.,1.3,2.7,col)
	b.stone(w*.5,11.2,1.,w+.5,.42,2.1,Color("#756958"))

func _balcony(b:Ink,r:RandomNumberGenerator,d:int,iv:int)->void:
	var wear:=Color("#263441")
	if d<2:return # Existing porticos and market awnings sit on the playable street.
	elif d in [2,3]:
		b.frame(0.,0.,0.)
		var tone:=Color("#253e43") if d==2 else Color("#332d3c")
		if iv in [1,3]:
			var x:=241. if iv==1 else 52.
			_column(b,x,-4.,8.6,54.,tone,d==3)
			b.stem(Vector3(x-11.,52.,2.),Vector3(x-11.,34.,2.),.52,.52,BRONZE)
			_lantern(b,x-11.,30.,2.,.72)
	else:
		if iv%2==0:return
		b.frame(float(iv)*29.+33.,0.,0.,.10)
		_masonry(b,r,0.,24.,19.,Color("#334854"))
		b.stem(Vector3(0.,24.,0),Vector3(0.,65.,0.),4.,2.7,wear,6)
		b.gem(Vector3(0,63.,0),5.,12.,5.,Color("#625c50"))
		b.stem(Vector3(0.,54.,0),Vector3(82.,100.,-4.),1.72,1.35,wear,5)
		b.stem(Vector3(0.,54.,0),Vector3(-68.,100.,-4.),1.72,1.35,wear,5)
		_strand(b,r,Vector3(-5.,24.,11.),24.,.94,MOSS)

func _eaves(b:Ink,r:RandomNumberGenerator,d:int,iv:int)->void:
	# The upper edge is framed from above and never follows the player's jump.
	var col:=Color("#273443")
	var v:=Vector3(0,116.,0)
	if iv==1 or (d==0 and iv==0) or (d in [2,3] and iv!=2):return
	for j in range(1,15):
		var t:=float(j)/14.
		var q:=Vector3(t*STEP,116.-(48.+float(iv)*4.)*sin(t*PI),0.)
		b.stem(v,q,.72 if d==0 else 1.1,.72 if d==0 else 1.1,col,4)
		if d==0 and j in [4,10]:
			var dip:=r.randf_range(7.,16.)
			b.face(q-Vector3(10.,dip,0.),q-Vector3(1.,dip*.69,.4),q,v.lerp(q,.55),Color("#48313b"))
			b.gem(q-Vector3(5.,3.8,-.5),1.9,2.7,.38,Color("#8b6958"),4)
		elif j==7 and d in [1,2,3]:
			b.stem(q,q-Vector3(0.,8.,0.),.78,.78,col,4)
			_lantern(b,q.x,q.y-15.,0.,1.25)
		elif d==4 and j%2==0:b.beam(q.x,q.y,q.x,130.,0.,.74,col)
		v=q
	if iv==0:
		for i in 3:_strand(b,r,Vector3(35.+15.*float(i),102.,1.),r.randf_range(25.,38.),.8,col)

func _chunk(layer:int,d:int,iv:int,terminal:=false,shore:=false)->Mesh:
	var seed_key:=layer*100+d*10+iv+(1000 if terminal else 0)
	var key:=seed_key+(2000 if shore else 0)
	if cache.has(key):return cache[key]
	var b:=Ink.new()
	b.dust=[.41,.54,.178,.085,.0][layer]
	if d==1:b.dust=[.63,.67,.52,.31,.0][layer]
	elif d in [2,3]:b.dust=[.68,.39,.29,.23,.0][layer]
	elif d==4:b.dust=[.56,.46,.32,.26,.0][layer]
	b.veil=Color("#486477").lerp(TONE[d],.81)
	if d==0 and layer==2:
		b.dust=.47
		b.veil=Color("#435f70")
	if d==3:b.veil=Color("#515566") if layer<2 else Color("#694958")
	if d==2 and layer>=2:b.veil=Color("#48626a")
	var r:=RandomNumberGenerator.new()
	r.seed=4079+seed_key*149
	match layer:
		0:
			_ridge(b,r,d,iv)
		1:
			match d:
				0:_terrace(b,r,iv,true,shore)
				1:
					_quay(b,r,iv)
				2,3:
					_choir(b,r,d,iv,true)
					if shore:
						# First clerestory seen across the canal. A short,
						# stepped abutment breaks the cut edge of the nave.
						b.frame(0.,0.,5.)
						var t:=Color("#28404d")
						b.stone(-4.,-52.,0.,13.,175.,11.,t)
						b.stone(-8.,-52.,1.,3.1,149.,5.,t.lightened(.075))
						b.stone(-4.,59.,2.,16.,3.3,14.,t.lightened(.087))
						b.stone(-4.,62.,2.1,17.,1.1,14.,BRONZE)
						b.face(Vector3(-47.,-54.,-4.),Vector3(-7.,-54.,-4.),Vector3(-7.,51.,-4.),Vector3(-47.,16.,-4.),t.darkened(.16),t)
						b.beam(-47.,17.,-6.,53.,1.,2.2,t.lightened(.13))
						b.stone(-46.,-54.,1.,8.,73.,8.,t)
						b.stone(-46.,18.,2.,11.,2.2,10.,t.lightened(.12))
				4:
					_escarpment(b,r,iv)
		2:
			match d:
				0:_terrace(b,r,iv,false,shore)
				1:
					_streetbed(b,iv,false,true,false)
					_canal_bank(b,iv)
				2,3:_choir(b,r,d,iv,false)
				4:_suspension(b,r,iv,terminal)
		3:_balcony(b,r,d,iv)
		4:_eaves(b,r,d,iv)
	var mesh:Mesh=b.build(mat) if not b.p.is_empty() else null
	cache[key]=mesh
	return mesh

# End houses turn back down short lanes. Their spare ground-floor bays
# face the path: a cooper's arch at the bell, a covered shop behind the
# red stall, then double cargo doors, finally low quay walls and moorings.
# Each bay ends on its own bank, never hanging across the playable water.
# [first cornerstone, last cornerstone, family, face the other way]
const BAYS:=[
	[59,128,0,1], [974,1097,1,1], [1374,1472,0,1],
	[2470,2569,0,-1], [2778,2862,0,1], [3312,3349,3,-1],
	[3453,3568,2,1], [3711,3791,0,1], [4373,4450,0,1],
	[4692,4784,0,-1], [5391,5491,2,-1], [6431,6520,0,1],
	[6669,6774,3,1], [7595,7732,2,-1], [7914,7941,3,1],
	[8222,8326,2,-1], [8321,8383,3,1], [8504,8638,3,1],
	[9169,9292,2,1], [9785,9834,3,-1], [10345,10437,0,-1],
	[10534,10641,2,1], [10812,10902,3,-1], [10902,11027,2,-1],
	[11386,11504,3,1], [11544,11600,0,-1], [12187,12308,3,-1],
	[12347,12410,2,-1], [12520,12650,3,1], [12766,12850,0,1],
	[12948,13060,2,-1], [13156,13305,3,1], [13901,13995,0,1]
]

func _returns(b:Ink,a:float)->void:
	var y:=_ground(a)
	for bay:Array in BAYS:
		var x:float=(bay[0]+bay[1])*.5
		if x<a or x>=a+STEP:continue
		var kind:int=bay[2]
		var w:float=bay[1]-bay[0]
		var s:=float(bay[3])
		# Keep this recessed wing behind the roofs, anchored in the lane.
		var z:=-86. if kind!=3 else -58.
		b.frame(x-a,y-_ground(x)+z*TILT+2.,z,-s*.073)
		b.space.basis.x*=s
		if kind==3:_quay_wall(b,w)
		else:_annex(b,w,kind)

func _quay_wall(b:Ink,w:float)->void:
	var ash:=Color("#394d54")
	var h:=14.5
	b.stone(0.,-5.,0.,w,h+5.,8.,ash,.4)
	for j in 2:
		_inset(b,0.,4.6+j*4.6,.08,w,.5,Color("#23363f"))
		for i in floori(w/19.):
			_inset(b,-w*.5+9.+8.*j+19.*i,4.8+j*4.6,.09,.56,4.45,Color("#273943"))
	b.stone(0.,h-.6,1.,w+1.,1.6,10.,Color("#42535a"))
	for side:float in [-1.,1.]:
		var x:=(w*.5-3.)*side
		b.stone(x,-4.,1.6,6.,22.,13.,HEM,.36)
		b.stone(x,18.,2.4,7.,1.6,14.,Color("#49565c"))
		b.stone(x,19.6,1.7,3.5,3.,4.,Color("#293638"))
		b.stone(x,22.6,2.8,6.,1.1,6.,Color("#4f4f4a"))

func _annex(b:Ink,w:float,kind:int)->void:
	var wet:=kind==2
	var market:=kind==1
	var h:=78. if market else (55. if wet else 47.)
	var l:=-w*.5
	var r:=w*.5
	var ash:=Color("#46525a") if wet else Color("#514d49")
	var oak:=Color("#262e33")
	var slate:=Color("#364658")
	b.stone(0.,-5.,0.,w,h+5.,23.,ash,.56)
	b.stone(0.,-5.,1.,w,12.,10.,Color("#334048"),.47)
	for i in 5:
		var y:=7.+i*7.3
		_inset(b,0.,y,.18,w,.45,ash.darkened(.30))
		for j in floori(w/23.):
			var sx:=l+8.+float(i%2)*9.+j*23.
			_inset(b,sx,y,.23,.48,7.3,ash.darkened(.33))
			if sx+21.<r and (i+j)%4==1:_inset(b,sx+10.6,y+.47,.22,20.4,6.8,ash.darkened(.16),.18)
	var x:=-w*.182
	if wet:
		# Recessed, diagonally braced warehouse shutters.
		var half:=minf(28.,w*.33)
		b.stone(0.,0.,1.6,half*2.+8.,44.,3.,oak)
		for side:float in [-1.,1.]:
			var cx:=side*(half+1.5)
			b.stone(cx,1.,2.,3.,45.,5.,HEM)
			for j in 5:
				_inset(b,side*half*(j+.5)/5.,1.,2.3,half*.2-.39,38.,Color("#424547").darkened(j%3*.055),.42)
			b.beam(side*1.5,10.,side*(half-1.5),32.,2.61,1.06,Color("#292f32"))
			for y:float in [8.,32.]:_inset(b,side*half*.5,y,3.6,half,1.8,Color("#242e32"))
			_inset(b,side*1.7,19.,3.1,1.3,3.2,BRONZE.darkened(.26))
		b.stone(0.,39.5,3.,half*2.+9.,4.5,7.,Color("#37444b"))
		for i in 4:
			_inset(b,(-1.5+i)*half*.4,45.,.6,half*.35,6.,Color("#233440"))
	else:
		# Deep arch and planked cellar door. The arch is continuous with
		# the masonry, not a bright rectangle suggesting an exit.
		var rr:=12.
		b.stone(x,0.,1.2,24.,26.,2.,Color("#1e2a32"))
		for i in 10:
			var u:=PI*i/10.
			var v:=PI*(i+1)/10.
			var c:=Vector3(x,26.,1.24)
			b.tri(c,c+Vector3(rr*cos(u),rr*sin(u),0.),c+Vector3(rr*cos(v),rr*sin(v),0.),Color("#1d2a31"))
		for j in 7:
			_inset(b,x+(j-3)*3.,0.,1.54,2.78,26.,Color("#403d3e").darkened(.03*(j%3)),.34)
		b.ring(x,26.,3.,15.,15.,3.7,2.4,Color("#555758"),10,true)
		for s:float in [-1.,1.]:
			b.stone(x+s*13.3,-2.,3.,3.7,28.,5.,Color("#494e51"))
			b.stone(x+s*13.3,24.,3.4,5.,2.,6.,Color("#555352"))
		_inset(b,x,25.,1.8,23.,1.7,oak)
		_inset(b,x+7.,15.,1.9,1.8,2.3,BRONZE.darkened(.25))
		if not market:_window(b,w*.24,17.,1.4,13.,15.,false,true)
		else:
			b.stone(0.,44.,2.,w+1.,32.,6.,Color("#516167"),.34)
			b.stone(0.,43.7,3.5,w+2.,2.6,6.,oak)
			for i in 3:
				var wx:=(i-1)*w*.31
				_window(b,wx,52.,3.1,15.,17.,i==0,true)
			for s:float in [-1.,1.]:
				for f:float in [.155,.472]:b.stone(s*f*w,43.,3.6,2.4,35.,5.,oak)
				b.beam(s*.47*w,69.,s*.40*w,76.,3.3,1.15,oak)
	# The mono-pitch roof is in shadow, without a dry playable lip.
	b.stone(0.,h-3.,3.,w+3.,3.,7.,oak)
	for k in 4:
		var a:=Vector3(l-3.,h+4.1*k,5.-6.*k)
		var d:=Vector3(w+6.,0.,0.)
		var v:=Vector3(0.,4.1,-6.)
		b.face(a,a+d,a+d+v,a+v,slate.darkened(.21),slate)
		# Running bond of short blue slates. A cool lip on the lower edge
		# of selected slates takes moonlight; no horizontal platform stripe.
		var step:=9.5
		var gap:=v*.05
		for tile in ceili(d.x/step):
			var off:=step*(tile+.5*(k%2))
			if off>=d.x-.3:break
			var start:=a+Vector3(off,.08,.1)
			var span:=Vector3(minf(step-.24,d.x-off),0.,0.)
			var tint:=slate.darkened(.036*((k+tile*3)%5))
			b.face(start,start+span,start+span+v-gap,start+v-gap,tint.darkened(.18),tint)
			if (tile+k*2)%5==2:b.face(start,start+span,start+span+gap,start+gap,tint.lightened(.08))
	b.stone(0.,h-.4,5.,w+6.,.94,4.,Color("#283740"))
	for side:float in [-1.,1.]:
		var p:=(w*.5-1.6)*side
		b.stone(p,-4.,2.4,3.4,h+3.,5.,oak)
		b.stone(p,1.,3.1,5.,8.,6.,HEM)
		if not market:b.beam(p,h-13.,p-side*10.,h-2.,2.5,1.07,oak)


func _street(k:int)->Mesh:
	var r:=RandomNumberGenerator.new()
	r.seed=938035+absi(k)*957
	var b:=Ink.new()
	var a:=k*STEP
	for j in 2:
		var wx:=a+j*147.+r.randf_range(23.,60.)
		if wx>=END-108.:continue
		var d:=_district(wx)
		var y:=_ground(wx)
		var relative:float=-y+_ground(a)
		var road:=false
		var length:=0.
		for f:Dictionary in floors:
			if wx>=float(f.x0)+8. and wx<float(f.x1)-13.:
				road=true
				length=float(f.x1)-wx-6.
				break
		var covered:=false
		for f:Dictionary in fixtures:
			if absf(wx-f.x)<float(f.clearance):
				covered=true
				break
		if not road or covered:continue
		if (k+j)%3==0:_lamp(b,wx-a,relative,1. if k%2==0 else -1.)
		if d!=0 and length>68. and j==1 and k%3!=1:
			_rail(b,wx-a+6.,relative,minf(length-7.,r.randf_range(47.,83.)),d)
	if a<MAP.DISTRICTS[2]:_returns(b,a)
	return null if b.p.is_empty() else b.build(mat)


func _make_fireflies()->void:
	var b:=Ink.new()
	b.gem(Vector3.ZERO,.51,.28,.21,Color("#dfc183"),4)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=b.build(mat)
	mm.instance_count=12
	light_dust=MultiMeshInstance3D.new()
	light_dust.multimesh=mm
	light_dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light_dust.name="QuietAsh"
	add_child(light_dust)

func _air(x:float,y:float,t:float)->void:
	sky.position=Vector3(x*U,-y*U-18.*TILT,-18.)
	var d:=0
	while d<4 and x>float(MAP.DISTRICTS[d+1])+430.:d+=1
	var dd:=mini(4,d+1)
	var q:=smoothstep(float(MAP.DISTRICTS[d+1])-430.,float(MAP.DISTRICTS[d+1])+430.,x) if d!=dd else 0.
	var phase:=float(d)+q
	if not is_equal_approx(last_hue,phase):
		last_hue=phase
		var top:Color=SKY_TOP[d].lerp(SKY_TOP[dd],q)
		var end:Color=SKY_LOW[d].lerp(SKY_LOW[dd],q)
		sky_material.set_shader_parameter("deep",Vector3(top.r,top.g,top.b))
		sky_material.set_shader_parameter("haze",Vector3(end.r,end.g,end.b))
		sky_material.set_shader_parameter("outdoors",1.-smoothstep(1.,2.,phase)+smoothstep(3.,4.,phase))
	sky_material.set_shader_parameter("run",x*.038)
	sky_material.set_shader_parameter("moon",fposmod(308.+112.-x*.036,616.)-308.)
	light_dust.visible=x<END-135.
	if not light_dust.visible:return
	light_dust.position=Vector3(x*U,-y*U-2.14*TILT,-2.14)
	for j in 12:
		var xx:=fposmod(j*114.31+sin(t*.43+j)*7.2-x*.71+1.85*t,376.)-188.
		var yy:=fposmod(j*37.72+sin(j*1.17)*6.7-t*(1.42+j*.09),166.)-70.
		var rot:=Basis(Vector3.BACK,j*.75+t*.17).scaled(Vector3.ONE*(.56+.36*sin(t*.72+.75*j)))
		light_dust.multimesh.set_instance_transform(j,Transform3D(rot,Vector3(xx*U,yy*U,0.)))

func paint(cx:float,cy:float,clock:int)->void:
	visible=cx<CLEAR
	if not visible:return
	var strip:=floori(cx/STEP)
	if strip!=active:
		# Discard outgoing landmarks even on a teleport or rewind.
		for f:Dictionary in _near_marks:
			f.node.visible=false
			if f.rotor!=null:f.rotor.visible=false
		_near_marks=_mark_bins.get(strip,[])
	for f:Dictionary in _near_marks:
		var nearby:=absf(cx-f.x)<MARK_RANGE
		f.node.visible=nearby
		if f.rotor!=null:
			f.rotor.visible=nearby
			if nearby:f.rotor.rotation.z=-float(clock)*.0047
	_show_shops(cx)
	_air(cx,cy,float(clock)/60.)
	for i in RATE.size():
		var band:Dictionary=bands[i]
		var speed:=float(RATE[i])
		var pos:=cx*speed
		var step:=floori(pos/STEP)
		# One shared datum per depth band. The aqueduct and suspension
		# cables are continuous, even when our route changes height below.
		# Heights are from fixed floors. Cache only the two endpoint reads,
		# not the interpolation: it still follows every fraction of movement.
		var delta:=0.
		if PARALLAX_Y[i]!=0.:
			var sample:=pos/STEP-.5
			var idx:=floori(sample)
			if idx!=band.sample:
				band.sample=idx
				band.lo=_ground((idx+.5)*STEP/speed)
				band.hi=_ground((idx+1.5)*STEP/speed)
			var ground:=lerpf(band.lo,band.hi,smoothstep(0.,1.,sample-idx))
			delta=(cy+30.-ground)*float(PARALLAX_Y[i])
		for j:int in band.draw.size():
			var cell:=step+j-1 if j<3 else step-2
			var anchor:=(cell+.5)*STEP/speed
			var nd:MeshInstance3D=band.draw[j]
			if step!=band.last:
				var d:=_district(anchor)
				var iv:=posmod(cell*3+floori(float(cell)/3.)+floori(float(cell)/7.),4)
				var tail:=END-265./speed
				var terminal:=d==4 and i==2 and anchor+STEP/speed>=tail
				var shore:=d==0 and (i==1 or i==2) and anchor+STEP/speed>=float(MAP.DISTRICTS[1])
				if i==1 and d==2 and anchor-STEP/speed<float(MAP.DISTRICTS[2]):shore=true
				nd.mesh=_chunk(i,d,iv,terminal,shore) if anchor<tail and (j<3 or d==4) else null
			if nd.mesh==null:continue
			nd.position=Vector3((cx+cell*STEP-pos)*U,(-cy+delta)*U+float(Z[i])*TILT,float(Z[i]))
		band.last=step
	if strip!=active:
		active=strip
		for k:int in lanterns.keys():
			if absi(k-strip)>1:
				lanterns[k].queue_free()
				lanterns.erase(k)
		for k in range(strip-1,strip+2):
			if lanterns.has(k):continue
			var item:=_attach(_street(k),"Fence"+str(k))
			item.position=Vector3(k*STEP*U,-_ground(k*STEP)*U-1.27*TILT,-1.27)
			lanterns[k]=item

# The route has fixed landmarks independent of the repeating distant facades.
# Batch one mesh per family; never create per-object materials or per-frame images.
var fixtures:Array[Dictionary]=[]
const MARK_RANGE:=370.
var _mark_bins:Dictionary={}
var _near_marks:Array=[]
const NIGHT:=Color("#172531")
const HEM:=Color("#39454c")
const VERDIGRIS:=Color("#436462")
const BELL:=Color("#b08a51")
const HONEY:=Color("#efc072")
const RED:=Color("#733c41")
const ASH:=Color("#797468")

func _waymarks(data:Dictionary)->void:
	var family:={}
	for mark:Dictionary in data.get("waymarks",[]):
		var tag:String=mark.kind
		var span:=float(mark.get("span",0.))
		var key:=tag+str(int(span))
		if not family.has(key):
			var b:=Ink.new()
			match tag:
				"barrow","dye","sluice","skiff","reliquary","votive":_arcade(b,span,tag)
				"bell":_bell_frame(b)
				"basin":_font(b)
				"mast":_signal(b)
				"well":_well(b)
				"stall":_stall(b)
				"port":_gatehouse(b)
				"dial":_dial(b)
				"aqueduct":_aqueduct(b)
				"wheel":_mill(b)
				"sentinel":_sentinel(b)
				"rosette":_rose(b)
				"hoist":_hoist(b)
				"anchor":_mooring(b)
				_:continue
			family[key]=b.build(mat)
		var n:=_attach(family[key],"Road_"+tag+"_"+str(int(mark.x)))
		var s:=float(mark["size"])
		if tag=="sentinel":s=clampf(s,-.80,.80)
		if tag=="dial":s=clampf(s,-1.1,1.1)
		if tag=="rosette":s=clampf(s,-.97,.97)
		n.scale=Vector3(s,absf(s),absf(s))
		n.position=Vector3(mark.x*U,-mark.y*U-2.22*TILT,-2.22)
		var rotor:MeshInstance3D
		if tag=="wheel":
			if not family.has("rotor"):
				var blade:=Ink.new()
				_paddle(blade)
				family.rotor=blade.build(mat)
			rotor=_attach(family.rotor,"Water_"+str(int(mark.x)))
			rotor.position=n.position+Vector3(0.,39.*s,5.*s)*U
			rotor.scale=Vector3.ONE*s
		var f:={"node":n,"x":mark.x,"rotor":rotor,"clearance":maxf(70.,span*.5+30.)}
		fixtures.append(f)
		n.visible=false
		if rotor!=null:rotor.visible=false
		# A mark can appear from either side of a camera cell. Index
		# its full original visibility range; no change to the cutoff.
		for i in range(floori((mark.x-MARK_RANGE)/STEP),floori((mark.x+MARK_RANGE)/STEP)+1):
			if not _mark_bins.has(i):_mark_bins[i]=[]
			_mark_bins[i].append(f)

func _well(b:Ink)->void:
	b.frame(0.,0.,0.,.16)
	b.stem(Vector3(0,-4,0),Vector3(0,4,0),23.,21.,HEM,10)
	b.stem(Vector3(0,4,0),Vector3(0,16,0),18.,19.,Color("#585751"),10)
	b.stem(Vector3(0,16,0),Vector3(0,19,0),22.,22.,ASH,10)
	b.stem(Vector3(0,19,0),Vector3(0,19.2,0),16.,16.,NIGHT,10)
	for s:float in [-1.,1.]:
		b.stone(s*18.,8.,2.,3.5,39.,7.,OAK)
		b.beam(s*18.,33.,s*8.,45.,3.,1.15,OAK)
		b.stone(s*18.,18.,2.5,4.,2.7,8.,BRONZE)
	b.stone(0,43.,4.,47.,3.,9.,OAK)
	b.stem(Vector3(-21,34,0),Vector3(24,34,0),1.7,1.7,BRONZE,6)
	for i in 5:b.stem(Vector3(-4+i*1.2,34,0),Vector3(-3+i*1.2,34,0),2.8,2.8,BELL,7)
	b.beam(-2.,34.,-2.,24.,2.,.53,BELL)
	b.stem(Vector3(-2,21,2),Vector3(-2,26,2),2.9,3.7,OAK)
	_gable(b,46.,46.,15.,24.,VERDIGRIS,true)
	_lantern(b,20.,35.,10.,.6)

func _stall(b:Ink)->void:
	# Red draper: keep the striped awning but hang its load from the posts.
	# The cloth used to intersect the crossbeam and look like a shelf.
	b.frame(0.,0.,0.,-.076)
	for s:float in [-1.,1.]:
		b.stone(s*36.,-5.,7.,2.7,41.,4.,OAK)
		b.beam(s*36.,26.,s*25.,36.,7.,1.1,Color("#665344"))
		b.stone(s*36.,26.,7.3,3.1,1.6,5.,HEM)
	b.stone(0.,35.,7.,80.,2.4,8.,NIGHT)
	b.stone(0.,-5.,9.,72.,16.,14.,OAK)
	b.stone(0.,10.,10.,78.,2.5,17.,Color("#79624c"))
	for i in 9:
		var x:=(i-4)*9.
		var tone:=RED if i%2 else Color("#986351")
		var a:=Vector3(x-4.5,39.,11.)
		var d:=Vector3(9.,0.,0.)
		var slope:=Vector3(0.,10.,-22.)
		var lip:=Vector3(0.,-3.,.65)
		b.face(a,a+d,a+d+slope,a+slope,tone.darkened(.25),tone)
		b.face(a+lip,a+d+lip,a+d,a,tone.darkened(.09),tone)
		b.tri(a+lip,a+d+lip,a+lip+Vector3(4.5,-2.6,.24),tone.darkened(.1))
	# Closed shutters and bolts of linen behind the lantern.
	b.stone(0.,11.,-9.,72.,24.,4.,Color("#332e30"),.23)
	for j in 3:
		var x:=12.+2.*j
		b.stone(x,12.5+2.4*j,9.,23.-3.*j,2.38,6.,[VERDIGRIS,Color("#856750"),Color("#70464b")][j])
	for j in 2:
		var x:=-16.+9.*j
		b.stem(Vector3(x,12.5,6.),Vector3(x,17.+2.*j,6.),2.36,3.94,HEM if j==1 else VERDIGRIS,6)
		b.stem(Vector3(x,17.+2.*j,6.),Vector3(x,20.+2.*j,6.),3.94,1.43,HEM if j==1 else VERDIGRIS,6)
		b.stone(x,20.+2.*j,8.,3.5,1.8,4.,BRONZE)
	b.beam(-28.,35.,-28.,30.,7.2,.44,BRONZE)
	_lantern(b,-28.,26.,8.,.79)


func _gatehouse(b:Ink)->void:
	b.frame(0.,0.,0.)
	for side:float in [-1.,1.]:
		var x:=side*24.
		b.stone(x,-7.,3.,13.,70.,14.,HEM)
		b.stone(x,-4.,6.,19.,19.,19.,NIGHT)
		b.stone(x,14.,6.,16.,3.,17.,BRONZE)
		b.stone(x,48.,5.,18.,9.,17.,SLATE)
		b.stone(x,55.,6.,20.,2.,17.,BELL)
		b.stone(x,20.,5.,6.,25.,3.,NIGHT)
		b.gem(Vector3(x,26,7),2.,4.,1.3,BRONZE)
		b.stone(x,61.,5.,15.,7.,13.,HEM)
		b.stem(Vector3(x,68,0),Vector3(x,83,0),8.,.7,VERDIGRIS,5)
		b.gem(Vector3(x,81,0),1.8,4.,1.8,BELL)
	b.ring(0.,55.,4.,25.,25.,7.,12.,HEM,20,true)
	b.ring(0.,55.,5.7,19.7,19.7,1.28,1.25,BELL,20,true)
	b.gem(Vector3(0,81,5),4.,7.,2.,HONEY,4)
	for i in 2:
		var x:=-33. if i==0 else 33.
		b.beam(x,49.,x,41.,0.,.73,BRONZE)
		_lantern(b,x,37.,0.,.84)

func _dial(b:Ink)->void:
	b.stone(0.,-5.,3.,30.,10.,14.,HEM)
	b.stone(0.,4.,2.,19.,16.,11.,NIGHT)
	b.stone(0.,18.,2.3,25.,3.,13.,BELL)
	b.stem(Vector3(0,20,0),Vector3(0,41,0),10.,6.,VERDIGRIS,6)
	b.ring(0.,57.,.4,21.,21.,2.4,5.,BRONZE,20)
	b.ring(0.,57.,1.,7.,19.,1.45,2.,BELL,22)
	b.beam(-24.,48.,24.,66.,2.,1.35,BRONZE)
	b.beam(0.,33.,0.,85.,3.,.74,BRONZE)
	b.gem(Vector3(0,57,3),3.6,6.,3.,HONEY)
	b.gem(Vector3(0,85,3),1.3,3.,1.,BELL)

func _aqueduct(b:Ink)->void:
	b.frame(0.,0.,0.,-.22)
	for k in 3:
		var x:=(k-1)*63.
		b.ring(x,31.,1.,33.,31.,7.,13.,Color("#334955"),16,true)
		b.ring(x,31.,2.,26.,25.,1.,2.,VERDIGRIS,16,true)
		b.stone(x,60.,2.,63.,8.,16.,HEM)
		b.stone(x,68.,2.5,63.,1.,17.,BRONZE)
	for j in 4:
		var x:=(j-1.5)*63.
		b.stone(x,-30.,3.,12.,66.,18.,HEM)
		b.stone(x,30.,4.,17.,5.,19.,VERDIGRIS)
		b.stone(x,54.,2.,8.,23.,12.,HEM)
		b.gem(Vector3(x,76,2),3.,6.,3.,BRONZE)
		if j%2:_lantern(b,x,24.,7.,.82)

func _mill(b:Ink)->void:
	for side:float in [-1.,1.]:
		b.stone(side*47.,-19.,-1.,14.,71.,21.,HEM)
		b.stone(side*47.,50.,-.5,19.,5.,22.,VERDIGRIS)
		b.beam(0.,39.,side*37.,-5.,.3,3.4,OAK)
		b.stone(side*47.,52.,-.5,4.,29.,4.,BRONZE)
	b.stone(0,77.,-1.,119.,6.,12.,HEM)
	b.stone(0,82.,-.5,120.,2.,10.,VERDIGRIS)
	_lantern(b,-48.,40.,5.,.78)

func _paddle(b:Ink)->void:
	b.ring(0.,0.,0.,37.,37.,5.,7.,OAK,24)
	b.ring(0.,0.,1.,35.,35.,1.32,1.,Color("#836b50"),24)
	for i in 12:
		var a:=Vector3(cos(TAU*i/12.),sin(TAU*i/12.),0.)
		b.stem(a*5.,a*34.,1.72,1.48,Color("#705e4f"),4)
		b.stem(a*38.,a*43.,3.9,3.7,VERDIGRIS,5)
	b.gem(Vector3(0.,0.,2.),8.,8.,9.,BRONZE,9)
	b.gem(Vector3(0.,0.,8.),2.7,2.7,4.,Color("#c99f65"),7)

func _sentinel(b:Ink)->void:
	# A bowed bronze mourner, not another live enemy. Scale, green patina
	# and plinth separate it from the jailer even when he is motionless.
	var green:=Color("#395756")
	b.frame(0.,0.,0.,.12)
	b.stone(0.,-6.,9.,61.,13.,21.,NIGHT)
	b.stone(0.,7.,7.,48.,10.,19.,HEM)
	b.stone(0.,16.,8.,53.,3.,22.,BRONZE)
	b.stem(Vector3(0,19,0),Vector3(-3,65,0),22.,12.,green,8)
	b.stem(Vector3(-3,62,0),Vector3(-3,78,0),12.,21.,green.darkened(.12),7)
	for i in 6:
		var x:=(i-2.5)*5.7
		b.tri(Vector3(x-2.,20,16.-absf(x)*.17),Vector3(x+2.,20,16.-absf(x)*.17),Vector3(-2+x*.6,61,12.-absf(x)*.17),green.lightened(.06) if i%2 else NIGHT)
	b.ring(3,88,-7.,25.,25.,2.,3.,BRONZE,20)
	b.stem(Vector3(0,74,2),Vector3(6,96,1),11.,9.,HEM,8)
	b.gem(Vector3(6.,92.,3.),12.,14.,10.,green,7)
	b.stem(Vector3(4,89,12),Vector3(13,82,12),5.,2.,NIGHT)
	b.beam(3.,90.,15.,86.,15.,1.,BRONZE)
	for i:float in [-1.,1.]:
		b.stem(Vector3(-4+i*15,75,3),Vector3(2+i*18,57,5),8.,6.,VERDIGRIS,6)
		b.stem(Vector3(2+i*18,58,5),Vector3(16.,66.,12.),5.,3.4,green,5)
	b.beam(20.,19.,20.,94.,12.,1.2,BRONZE)
	b.gem(Vector3(20.,94.,12.),3.,6.,3.,BELL)
	b.gem(Vector3(0.,11.,9.),2.,4.,1.,HONEY)

func _rose(b:Ink)->void:
	for side:float in [-1.,1.]:
		b.stone(53.*side,-15.,0.,11.,73.,22.,NIGHT)
		b.stone(53.*side,51.,2.,15.,7.,23.,BRONZE)
	b.ring(0.,54.,1.,58.,62.,7.,12.,HEM,24,true)
	b.ring(0.,55.,3.,41.,41.,4.,6.,BRONZE,24)
	b.ring(0.,55.,4.,36.,36.,1.5,2.,ASH,24)
	for i in 8:
		var a:=TAU*i/8.
		var radial:=Vector3(cos(a),sin(a),0)
		var side:=Vector3(-sin(a),cos(a),0)
		var o:=Vector3(0,55,3)
		var tone:=RED if i%2 else Color("#476568")
		b.face(o+radial*5.,o+radial*23.+side*7.,o+radial*36.,o+radial*23.-side*7.,tone,tone.lightened(.09))
		b.stem(o+radial*6.+Vector3.BACK,o+radial*35.+Vector3.BACK,.6,1.1,BRONZE,5)
		b.gem(o+radial*22.+Vector3(0,0,3),1.7,2.,1.6,BELL)
	b.gem(Vector3(0.,55.,4.),8.,8.,4.,VERDIGRIS)
	b.gem(Vector3(0.,55.,7.),3.,6.,2.,HONEY)

func _hoist(b:Ink)->void:
	b.frame(0.,0.,0.,-.17)
	b.stone(-33.,-10.,2.,9.,101.,12.,HEM)
	b.stone(-33.,10.,3.,12.,4.,13.,BRONZE)
	b.beam(-68.,75.,48.,93.,2.,3.,OAK)
	b.beam(-32.,36.,24.,89.,1.,2.8,HEM)
	b.beam(-32.,23.,-62.,76.,1.,1.7,HEM)
	b.beam(40.,91.,40.,38.,2.,.85,BRONZE)
	b.beam(32.,90.,32.,38.,2.,.92,BRONZE)
	b.ring(36.,89.,3.,5.,5.,1.8,2.,BELL,10)
	b.stem(Vector3(36.,37.,3.),Vector3(36.,22.,3.),5.,9.,HEM,6)
	b.stem(Vector3(36.,29.,3.),Vector3(36.,26.,3.),8.,8.,BRONZE,6)
	_lantern(b,-34.,40.,6.,.83)

func _mooring(b:Ink)->void:
	b.frame(0.,0.,0.,-.17)
	b.stone(0.,-12.,7.,51.,19.,17.,NIGHT)
	for side:float in [-1.,1.]:
		b.stem(Vector3(side*13.,4.,0.),Vector3(0.,44.,1.),7.,3.5,HEM,6)
		b.beam(0.,40.,side*89.,-19.,2.,1.4,BRONZE)
		for i in range(1,8):
			b.ring(side*i*11.,40.-i*7.25,3.,4.,3.,.96,1.,HEM,8)
	b.ring(0.,43.,5.,14.,14.,4.,6.,BRONZE,15)
	b.gem(Vector3(0.,43.,4.),5.,8.,3.,VERDIGRIS)
	b.gem(Vector3(0.,43.,7.),2.,4.,1.,BELL)

# Anchored under the walkable deck. The physical roof is the shelf itself;
# there is no second roof or decorative platform to confuse the landing.
func _arcade(b:Ink,w:float,tag:String)->void:
	var side:=w*.5-5.
	var temple:=tag=="votive" or tag=="reliquary"
	var canal:=tag=="sluice" or tag=="skiff"
	var outer:=HEM if temple else (Color("#314b52") if canal else OAK)
	var finish:=BRONZE if temple else (VERDIGRIS if canal else Color("#705549"))
	b.frame(0.,0.,0.)
	b.stone(0.,38.6,5.,w-1.,5.,13.,outer)
	b.stone(0.,38.7,5.7,w-3.,.9,14.,finish)
	for sign_x:float in [-1.,1.]:
		var x:=side*sign_x
		b.stone(x,-4.,4.,5.,45.,8.,outer)
		b.stone(x,-2.,5.,9.,9.,10.,NIGHT)
		b.stone(x,6.,5.5,8.,1.5,11.,finish)
		b.stone(x,32.,5.,7.,6.,10.,finish)
		b.beam(x,23.,x-sign_x*16.,39.,2.,1.65,outer)
		b.gem(Vector3(x,35.,5.7),1.55,1.9,1.05,BELL,4)
	match tag:
		"barrow":
			# Covered cart. Offset handspike and two unequal, banded casks.
			b.stone(-7.,8.5,5.,54.,3.,12.,OAK)
			b.beam(17.,9.,40.,18.,2.,1.25,BRONZE)
			b.beam(14.,9.,16.,-2.,3.,1.6,OAK)
			b.ring(-19.,7.,7.,9.,9.,1.55,4.,HEM,14)
			for j in 4:
				var dx:=cos(j*PI*.25)*8.
				var dy:=sin(j*PI*.25)*8.
				b.beam(-19.-dx,7.-dy,-19.+dx,7.+dy,6.,.54,BRONZE)
			b.gem(Vector3(-19.,7.,7.),2.,2.,1.5,BELL)
			for x:float in [-19.,-2.]:
				var top:=25. if x< -10. else 21.
				b.stem(Vector3(x,11.,0.),Vector3(x,top,0.),7.,6.5,Color("#65473b"),8)
				for y:float in [13.,top-2.]:b.stem(Vector3(x,y,0.),Vector3(x,y+1.,0.),7.24,7.2,HEM,8)
			_lantern(b,side-12.,32.,6.,.82)
		"dye":
			# Indigo, madder and undyed flax hanging from the beam.
			for j in 7:
				var x:=(j-3)*16.5
				var tone:Color=[Color("#574558"),Color("#734044"),Color("#8a7964"),Color("#384c64")][(j*3)%4]
				var low:=10.+sin(j*2.2)*4.
				b.face(Vector3(x-7.,38.,1.),Vector3(x,38.,1.),Vector3(x+3.,low,3.),Vector3(x-5.,low+3.,3.),tone,tone.darkened(.27))
				b.face(Vector3(x,38.,1.),Vector3(x+7.,38.,1.),Vector3(x+9.,low+3.,1.),Vector3(x+3.,low,3.),tone.lightened(.08),tone.darkened(.14))
				b.beam(x-5.,low+4.5,x+4.,low+2.,3.6,.43,BRONZE)
		"sluice":
			# Vertical lock bars, slatted driven rack and a broad handwheel.
			for i in 13:b.stone((i-6)*9.,-4.,-1.,6.,40.,6.,Color("#29434a") if i%2 else NIGHT)
			for y:float in [8.,29.]:b.stone(0.,y,1.,115.,3.,4.,HEM)
			var cx:=-side*.42
			b.stone(cx,0.,2.,5.,39.,4.,BRONZE)
			b.ring(cx,20.,7.,13.5,13.5,2.,4.,VERDIGRIS,16)
			for i in 6:b.beam(cx,20.,cx+cos(i*PI/3.)*12.,20.+sin(i*PI/3.)*12.,6.,.9,BRONZE)
			b.gem(Vector3(cx,20.,8.),3.,3.,3.,BELL)
			for j in 7:b.stone(side-5.,j*4.+6.,6.,6. if j%2==0 else 3.,.8,2.,ASH)
		"skiff":
			# A shallow punt suspended from the boatyard rafters.
			b.beam(-58.,39.,-49.,18.,.6,.64,BRONZE)
			b.beam(41.,39.,37.,16.,.6,.64,BRONZE)
			b.face(Vector3(-64.,21.,4.),Vector3(54.,17.,4.),Vector3(41.,7.,5.),Vector3(-46.,8.,5.),OAK,NIGHT)
			b.tri(Vector3(44.,9.,5.),Vector3(47.,17.,4.),Vector3(65.,23.,4.),Color("#684844"))
			b.beam(-64.,21.,51.,17.,5.,1.3,Color("#82634f"))
			b.beam(51.,17.,65.,23.,5.,1.2,BRONZE)
			b.beam(-44.,8.,40.,7.,5.7,.68,BRONZE)
			b.beam(-38.,14.,30.,30.,7.,1.,OAK)
			b.gem(Vector3(26.,29.,7.),7.,2.,2.,BRONZE)
			_lantern(b,side-10.,31.,7.,.9)
		"reliquary","votive":
			var count:=3 if w>120. else 2
			var step:=(side*2.-1.)/count
			for j in count:
				var x:=step*(j+.5)-side+.5
				b.ring(x,20.,-2.,step*.5,18.,3.,8.,HEM,12,true)
				b.ring(x,20.,-.8,step*.5-3.,15.,.82,1.,BRONZE,12,true)
				if j:b.stone(x-step*.5,-2.,0.,5.,24.,6.,HEM)
				b.stone(x,-3.,5.,21.,9.,13.,NIGHT)
				b.stone(x,5.,6.,23.,2.,14.,BRONZE)
				if tag=="reliquary":
					b.stem(Vector3(x,7.,0.),Vector3(x,18.,0.),7.,6.,VERDIGRIS,6)
					b.gem(Vector3(x,18.,.3),8.,6.,7.,BRONZE,6)
					b.gem(Vector3(x,14.,7.),1.8,3.,.75,BELL,4)
				else:
					for k in 3:
						var u:=x+(k-1)*4.
						var h:=4.+float((j*3+k*5)%7)
						b.stone(u,7.,3.,1.7,h,2.,ASH)
						b.gem(Vector3(u,h+8.8,4.),.88,2.,.72,HONEY,4)

func _bell_frame(b:Ink)->void:
	b.frame(0.,0.,0.,-.12)
	for s:float in [-1.,1.]:
		b.stone(s*29.,-7.,4.,6.,85.,8.,HEM)
		b.stone(s*29.,-6.,6.,15.,15.,12.,NIGHT)
		b.beam(s*29.,41.,s*12.,67.,2.,2.8,OAK)
		b.stone(s*29.,63.,5.,10.,5.,9.,BRONZE)
	b.stone(0.,67.,5.,78.,5.,10.,OAK)
	b.ring(0.,61.,2.,7.,7.,2.5,6.,BELL,12)
	b.stem(Vector3(0.,53.,0.),Vector3(0.,33.,0.),9.,15.,VERDIGRIS,10)
	b.stem(Vector3(0.,34.,0.),Vector3(0.,26.,0.),15.,22.,Color("#507471"),10)
	b.stem(Vector3(0.,27.,0.),Vector3(0.,24.,0.),22.5,22.,BRONZE,10)
	b.stem(Vector3(0.,27.,0.),Vector3(1.5,17.,0.),1.,1.5,OAK,6)
	b.gem(Vector3(1.5,17.,0.),3.,3.,3.,BELL)
	b.gem(Vector3(0.,37.,14.),2.8,5.5,.7,BELL,4)

func _font(b:Ink)->void:
	b.frame(0.,0.,0.,.09)
	b.stem(Vector3(0.,-4.,0.),Vector3(0.,8.,0.),32.,20.,HEM,12)
	b.stem(Vector3(0.,7.,0.),Vector3(0.,21.,0.),13.,9.,NIGHT,8)
	b.stem(Vector3(0.,20.,0.),Vector3(0.,31.,0.),12.,33.,Color("#525462"),12)
	b.stem(Vector3(0.,31.,0.),Vector3(0.,33.,0.),34.,34.,BRONZE,12)
	b.stem(Vector3(0.,33.,0.),Vector3(0.,33.25,0.),30.,30.,Color("#497980"),12)
	b.ring(0.,55.,-5.,13.,21.,1.8,3.,BRONZE,16)
	b.gem(Vector3(0.,51.,-4.),3.,7.,3.,HONEY,4)

func _signal(b:Ink)->void:
	b.frame(0.,0.,0.,-.08)
	b.stem(Vector3(0.,-5.,0.),Vector3(0.,94.,0.),3.,1.25,HEM,7)
	b.stone(0.,-4.,7.,19.,13.,15.,NIGHT)
	b.beam(-22.,75.,25.,75.,2.,1.28,OAK)
	b.beam(-22.,75.,0.,90.,1.,.65,BRONZE)
	b.beam(0.,90.,25.,75.,1.,.65,BRONZE)
	b.beam(0.,60.,38.,-2.,.5,.67,OAK)
	b.gem(Vector3(0.,94.,0.),1.8,4.,1.6,BELL)
	for i in 3:
		var x:=(i-1)*16.
		var tone:Color=[RED,VERDIGRIS,Color("#8d704f")][i]
		var low:=49.+sin(i*3.9)*6.
		b.face(Vector3(x-5.,75.,2.),Vector3(x+5.,75.,2.),Vector3(x+9.,low+6.,1.),Vector3(x-1.,low,3.),tone,tone.darkened(.33))
		b.tri(Vector3(x-1.,low,3.),Vector3(x+9.,low+6.,1.),Vector3(x+12.,low-13.,2.),tone.darkened(.12))

# Build only the hamlet's original house geometry. No forest, rain, thunder,
# lightning, ornaments with implied collision, or other Stage 5 state is run.
# Doors and shutters are in the street's world coordinates, never camera-relative.
const HAMLET = preload("res://minigames/dark_ruins/game/storm_art.gd")
const HOUSE_PLASTER:="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec2 lime;
varying float sky;
void vertex() {
	lime=vec2(VERTEX.x,VERTEX.y-.154*VERTEX.z);
	sky=clamp(NORMAL.y*.86-NORMAL.x*.19,0.,1.);
}
void fragment() {
	float grit=texture(grain,lime*vec2(.48,.54)).r-.5;
	float stain=texture(grain,lime*vec2(2.17,.20)).r-.5;
	float sill=smoothstep(-.49,.99,lime.y+.62*grit+.36*stain);
	vec3 chalk=COLOR.rgb*vec3(.72,.77,.83)*(1.+grit*.154+stain*.12);
	vec3 dusk=mix(chalk*vec3(.6,.72,.78)+vec3(.018,.036,.042),chalk,sill);
	dusk+=vec3(.036,.054,.071)*sky*(.84+grit);
	// One cool atmospheric step behind the dry coping and working timber.
	dusk=mix(dusk,vec3(.19,.28,.32),.29);
	ALBEDO=OUTPUT_IS_SRGB?dusk:pow(max(dusk,vec3(0.)),vec3(2.2));
}
"""

# Frontages follow the actual stone roads. The last two numbers set the
# facade width and storey pitch in game units: fit the entrance to a person,
# not the tiny hamlet across the valley. Reserve apertures for playable spans.
const FRONTAGES:=[
	# Entry bell, lamp shops, inn and covered market
	[-100,6,-4,7,94,90], [8,0,5,0,112,98],
	[318,4,4,1,120,95], [433,3,-7,8,110,98], [547,0,5,3,112,91],
	[688,5,4,4,124,105], [803,2,-4,2,110,96], [922,1,-4,11,118,89],
	[1182,0,-8,4,110,96], [1327,4,4,0,117,94],
	# Gables either side of the broken night market. Keep the pits open.
	[1855,4,-8,8,126,99], [2020,2,4,5,130,96], [2152,3,6,7,119,90],
	[2414,2,8,7,122,95], [2626,4,-6,5,119,101], [2735,1,8,9,100,92],
	[3402,0,-6,1,122,95], [3663,6,8,8,101,88],
	[4085,0,2,2,130,92], [4209,4,-8,11,116,93], [4322,3,-3,6,110,98],
	[4528,6,8,2,96,90], [4640,2,-7,8,122,100], [4829,1,6,2,114,94],
	[4957,4,3,10,106,98], [5343,8,-4,1,118,101],
	[5544,5,7,6,119,102], [5890,3,-7,4,113,96], [6003,1,6,10,103,91],
	[6382,4,4,6,123,99], [6621,6,4,5,104,92],
	# Shops give way to water-facing workshops; the millrace, boats,
	# chain lift and final lock always have clean negative space behind them.
	[7390,0,5,9,106,93], [7543,4,-7,6,119,95],
	[7805,3,-6,4,117,94], [7982,6,6,6,101,90], [8444,0,-3,11,130,102],
	[8731,6,0,5,108,94], [9117,3,8,12,116,94], [9916,2,-7,9,134,98],
	[10067,3,8,2,122,99], [10484,1,-5,11,114,91], [11084,0,-3,5,131,95],
	[11332,2,-6,10,128,101], [11653,1,5,7,125,94],
	[12463,0,-8,8,130,96], [12710,8,-6,7,123,101], [13107,1,6,5,113,91],
	[13847,0,-4,6,130,99]
]
const SHOPS:=[
	["shed",2.95,1.93,5], ["gable",2.62,1.75,9],
	["inn",3.14,1.95,13], ["gable",3.00,2.06,3],
	["market",3.12,1.94,7], ["shed",3.46,2.27,15],
	["gable",2.17,1.67,11], ["belfry",2.59,1.83,9],
	["market",2.72,2.23,3]
]
var fronts:Dictionary={}
var front_strip:=-1000

# The village builder batches its *distant* silhouettes with the glowing
# panes. Keep only the near glass and trim, otherwise every house carries a
# second roof across the moon and these silhouettes stick to the player lane.
# Build once per design from the tiny non-indexed triangles, never per frame.
func _panes(src:Mesh,depth:float)->Mesh:
	var data:=src.surface_get_arrays(0)
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var tints:PackedColorArray=data[Mesh.ARRAY_COLOR]
	var pane:=Ink.new()
	for i in range(0,points.size()-2,3):
		if points[i].z<depth-1.8:continue
		for j in range(i,i+3):
			pane.idx.append(pane.p.size())
			pane.p.append(points[j])
			pane.c.append(tints[j].lerp(Color("#394e59"),.22))
	return pane.build(mat)

func _houses()->void:
	var yard:=HAMLET.new()
	yard.mat=mat
	yard.unlit=mat
	# Share one grain sampler and material across every baked house.
	var plaster:=ShaderMaterial.new()
	var surface_shader:=Shader.new()
	surface_shader.code=HOUSE_PLASTER
	plaster.shader=surface_shader
	plaster.set_shader_parameter("grain",yard._rain_material().get_shader_parameter("grain"))
	yard.masonry=plaster
	var depth:=-3.45
	var designs:Array[Array]=[]
	for spec:Array in SHOPS:
		yard.add_hamlet_house(0.,depth,spec[1],spec[2],spec[0],spec[3])
		var house:Dictionary=yard.hamlet_blocks.back()
		designs.append([house.shell.mesh,_panes(house.lit.mesh,depth)])
	yard.free()
	for row:Array in FRONTAGES:
		var x:=float(row[0])
		var style:int=row[1]
		var yaw:=deg_to_rad(float(row[2]))
		var z:=depth-float(row[3])*U
		var y:=(-_ground(x)+2.2)*U+z*TILT
		var front:=_attach(designs[style][0],"Frontage%d"%int(x))
		front.rotation.y=yaw
		var spec:Array=SHOPS[style]
		front.scale=Vector3(float(row[4])*U/float(spec[1]),float(row[5])*U/float(spec[2]),1.)
		front.position=Vector3(x*U,y,z)-front.basis*Vector3(0.,depth*TILT,depth)
		var glass:=_attach(designs[style][1],"Shutters%d"%int(x))
		glass.transform=front.transform
		front.visible=false;glass.visible=false
		var strip:=floori(x/STEP)
		if not fronts.has(strip):fronts[strip]=[]
		fronts[strip].append(front);fronts[strip].append(glass)

func _show_shops(cx:float)->void:
	var strip:=floori(cx/STEP)
	if strip==front_strip:return
	# cx is the actual camera centre. One complete 294-unit strip on
	# either side exceeds half the wide view plus the widest half-roof.
	for i in range(front_strip-1,front_strip+2):
		if absi(i-strip)>1 and fronts.has(i):
			for f:MeshInstance3D in fronts[i]:f.visible=false
	for i in range(strip-1,strip+2):
		if fronts.has(i):
			for f:MeshInstance3D in fronts[i]:f.visible=true
	front_strip=strip
