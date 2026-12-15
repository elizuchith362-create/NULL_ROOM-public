extends MeshInstance3D
# One shared, unlit shard batch on a plane between the armour and the hero.
# All coordinates below are logical pixels relative to the two planted feet.
const U:=.035
const TILT:=1.85/12.
const Z:=.105
const FROST:=Color("#c1e3f3")
const OCHRE:=Color("#e59c50")
const CORE:=Color("#fff0ae")
const COAL:=Color("#702f22")
const CRIMSON:=Color("#ff4541")
var ribbon:=ImmediateMesh.new()
var _count:=0

func _init()->void:
	mesh=ribbon
	var pigment:=StandardMaterial3D.new()
	pigment.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pigment.cull_mode=BaseMaterial3D.CULL_DISABLED
	pigment.vertex_color_use_as_albedo=true
	pigment.vertex_color_is_srgb=true
	pigment.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	pigment.render_priority=-1
	material_override=pigment
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position=Vector3(0.,Z*TILT,Z)
	hide()

func _vertex(p:Vector2)->void:
	ribbon.surface_add_vertex(Vector3(p.x*U,p.y*U,0.))

func _tri(a:Vector2,b:Vector2,c:Vector2,ink:Color)->void:
	if _count==0:ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_count+=1
	ribbon.surface_set_color(ink)
	_vertex(a)
	_vertex(b)
	_vertex(c)

func _cut(a:Vector2,b:Vector2,wide:float,ink:Color)->void:
	var n:=(b-a).orthogonal().normalized()*wide*.5
	var m:=a.lerp(b,.33)
	_tri(a,m+n,m-n,ink)
	_tri(b,m-n,m+n,ink)

func _dot(p:Vector2,r:float,ink:Color)->void:
	_cut(p-Vector2(0.,r),p+Vector2(0.,r),r*1.6,ink)

func _crest(b,trail:Dictionary)->void:
	var d:float=trail.d
	var root:=Vector2(trail.x-b.x,b.y-trail.y)
	var tick:=float(b.clock-trail.birth)
	var pulse:=sin(tick*1.27)
	var front:=root+Vector2(0.,.7)
	var crown:=root+Vector2(-2.2*d,7.7+.42*pulse)
	var elbow:=root+Vector2(-2.6*d,3.4+.36*sin(.62*tick))
	var span:=minf(25.,absf(float(trail.x)-float(trail.start))+5.)
	var heel:=root+Vector2(-d*span,.42)
	# Gold travels in a narrow curl; only its luminous lip is dangerous.
	_tri(heel,root+Vector2(0.,.22),crown,Color(COAL,.34))
	_tri(root+Vector2(-d*span*.67,.77),elbow,front,Color(OCHRE,.49))
	_tri(front,crown,elbow,Color(OCHRE,.82))
	_cut(front,crown,1.44,CORE)
	_cut(elbow,crown+Vector2(-3.*d,-1.5),.92,Color(CORE,.83))
	_cut(front+Vector2(0.,-.12),heel,.99,CORE)
	_cut(front+Vector2(-4.*d,1.5),heel+Vector2(0.,.1),.62,Color(OCHRE,.71))
	for i in 4:
		var q:=fposmod(float(i)*.241+tick*.124,1.)
		var h:=sin(q*PI)
		var at:=root+Vector2(-d*(q*span*.85+1.),.7+(2.4+float(i%4)*1.24)*h)
		var off:=Vector2(-d*(1.5 if i%3==0 else .73),.86-1.9*q)
		_cut(at-off,at+off,.65+h*.3,Color(CORE if i%3==0 else OCHRE,1.-q*.86))
		if i==1:_cut(at+Vector2(-d*2.,-1.8),at+Vector2(-d*3.,-2.2),.7,Color(COAL,.9-q*.6))

func _wall(b,w:Dictionary)->void:
	var p:=float(w.age)/12.
	var d:float=w.d
	var base:=Vector2(w.x-b.x,b.y-w.y)
	for i in 4:
		var u:=(float(i)+.5)/4.
		var velocity:=Vector2(-d*(1.-u)*15.,(4.+u*14.))
		var pt:=base+velocity*p-Vector2(0.,4.*p*p)
		_cut(pt,pt+velocity*.17*(1.-p),.79,Color(CORE if i%2 else OCHRE,1.-p*.82))

func _telltale(b,g:Vector2,h:Vector2,tip:Vector2,eye:Vector2,chest:Vector2)->void:
	var d:float=b.face
	var t:float=b.portion()
	var clock:=float(b.clock)
	if b.phase in ["bash_tell","bash"]:
		var hard:bool=b.phase=="bash"
		var v:=clampf(1.-float(b.age())/7.,0.,1.) if hard else smoothstep(.01,.61,t)
		var spot:=g.lerp(h,.25+.34*t)
		_cut(g,h,1.28,Color(FROST,v*.85))
		_cut(spot+Vector2(-d*4.,0.),spot+Vector2(d*1.5,0.),1.7,Color(Color.WHITE,v*.94))
		if hard and b.age()>=b.BASH_CONTACT:
			for i in 3:
				var e:=g.lerp(h,.37+i*.14)
				_cut(e,e+Vector2(-11.*d,float(i-1)),1.13,Color(FROST,v))
	if b.phase in ["quake_tell","quake_slam"]:
		var live:bool=b.phase=="quake_slam"
		var power:=clampf(1.-float(b.age())/b.HAMMER_CONTACT,0.,1.) if live else smoothstep(.27,.76,t)
		# Cinders gather around the raised maul, not in front of the player.
		if power>.001:
			for i in 6:
				var a:=float(i)*TAU/6.+clock*.044
				var ray:=Vector2.from_angle(a)
				var edge:=tip+ray*(4.6+sin(clock*.33+float(i))*.82)
				_cut(edge,edge+ray.orthogonal()*2.9,.75,Color(CORE if i%3==0 else OCHRE,power))
			var root:=Vector2(d*b.WAVE_ORIGIN,.65)
			var radius:=(8.+4.*cos(clock*.34))*power
			_cut(root-Vector2(radius,0.),root+Vector2(radius,0.),.89,Color(OCHRE,power*.9))
			_dot(root,1.28,Color(CORE,power*.95))
	var rite:bool=b.phase=="blood_rite"
	var active:bool=b.blood_left>0
	if not rite and not active:return
	var pulse:=(.55+.45*cos(clock*.23))
	var intensity:=smoothstep(.05,.77,t) if rite else 1.
	var angle:=Vector2(d,0.)
	var glow:=Color(CRIMSON,intensity*(.65+pulse*.33))
	_cut(eye-angle*1.,eye+angle*1.9,1.04,glow)
	_dot(eye+angle*.78,.53,Color(CORE,intensity*.94))
	var age:=float(b.BLOOD_DURATION-b.blood_left)
	var flash:=maxf(1.-age/16.,float(b.immune_blink)/9.) if active else 0.
	if flash>0.:
		for j in 8:
			var v:=Vector2.from_angle(j*.785398+.21)
			var inner:=chest+v*(5.5+(1.-flash)*9.)
			_cut(inner,inner+v*3.,.92,Color(CRIMSON,flash*.87))
	for i in (11 if rite else 5):
		var p:=fposmod(float(i)*.337+clock*(.034 if rite else .021),1.)
		var ray:=Vector2.from_angle(2.4*float(i)+p*.81)
		var pt:=chest+ray*(5.+(1.-p)*15.)
		if not rite:
			pt=chest+Vector2(-d*(4.+float(i%3)*2.2+2.*sin(p*5.+i)),-12.+p*27.)
			ray=Vector2(.2*d,-1.)
		var size:=sin(p*PI)*.94
		_cut(pt,pt-ray*2.6,size+.32,Color(CRIMSON,.88*size))
		if rite:_dot(pt,.55,Color(CORE,size*.85))

func render(b,g:Vector2,h:Vector2,tip:Vector2,eye:Vector2,chest:Vector2)->void:
	var awake:bool=not b.waves.is_empty() or not b.wall_splinters.is_empty() or b.blood_left>0 or b.phase in ["blood_rite","bash_tell","bash","quake_tell","quake_slam"]
	if not awake:
		if visible:hide()
		return
	ribbon.clear_surfaces()
	_count=0
	for wave:Dictionary in b.waves:_crest(b,wave)
	for w:Dictionary in b.wall_splinters:_wall(b,w)
	_telltale(b,g,h,tip,eye,chest)
	visible=_count>0
	if visible:ribbon.surface_end()
