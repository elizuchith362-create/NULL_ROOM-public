extends "res://minigames/dark_ruins/game/ash_gallery_art.gd"

## 赤杉密林 • fir mist / redwood shafts / overhanging canopy. No new live
## lights, particles, per-frame meshes or extra full-screen effects.
const RISE:=1.85/12.
const CEDAR_SUN:=[Color("ffdcaf"),Color("eff1c8"),Color("c9dfcf"),Color("daecc6"),Color("ffe1b0"),Color("bdcfdf"),Color("afcbc2"),Color("f5d8af")]

func setup(d:Dictionary)->void:
	super.setup(d)
	active_sun.light_energy=.72
	# Gameplay cues have hand-painted lit / shadow facets; do not modulate
	# berth colours with parallax sun across regions. Keep the live light on
	# the trees, whose material was already assigned during super.setup.
	mat=unlit
	for pair in movers:pair[1].mesh.surface_set_material(0,unlit)
	# Avoid front-band silhouettes obscuring a jump or warning. The existing
	# parallax follows the same screen track at a safer optical depth.
	var back:=Node3D.new()
	back.name="CedarShade"
	back.position=Vector3(0,-4.35*RISE,-4.35)
	add_child(back)
	for piece:MeshInstance3D in planes[3].draw:piece.reparent(back,false)
	for key in bins.keys():
		var rows:Array=bins[key]
		for j in range(rows.size()-1,-1,-1):
			if rows[j][0] in ["land","set_dressing"]:rows.remove_at(j)
		if rows.is_empty():bins.erase(key)

func section_sun(index:int)->Color:
	return CEDAR_SUN[clampi(index,0,7)]

func _make_sky()->void:
	super._make_sky()
	sky_mat.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform float drift=0.;
uniform float canopy=0.;
void fragment(){
	vec2 p=(UV-vec2(.51,.47))*vec2(2.6,4.7);
	float glow=exp(-dot(p,p)*.74);
	vec3 woods=mix(vec3(.28,.39,.38),vec3(.13,.23,.26),canopy);
	vec3 dust=mix(vec3(.76,.82,.72),vec3(.56,.7,.72),canopy);
	vec3 c=mix(woods,dust,glow);
	c+=.012*cos(56.*UV.y+sin(drift+23.*UV.x));
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}"""

func _make_shafts()->void:
	super._make_shafts()
	shaft_mat.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
uniform float drift=0.;
uniform float time_tick=0.;
void fragment(){
	float p=fract(UV.x*2.01-UV.y*.67+drift)-.5;
	float a=exp(-p*p*99.)+.48*exp(-(p-.138)*(p-.138)*509.)+.54*exp(-(p+.122)*(p+.122)*5215.);
	ALBEDO=OUTPUT_IS_SRGB?vec3(.95,.95,.85):vec3(.9,.9,.69);
	ALPHA=a*(.129+.018*cos(time_tick+UV.y*4.))*(1.-smoothstep(.2,.84,UV.y));
}"""

func _needles(b,o:Vector3,w:float,tint:Color,seedv:int)->void:
	# Offset cedar boughs seen from below. Build a lobed crown out of three
	# irregular groups sharing a stem, not a regular row of serrations.
	var span:=Vector3(w,.19*w*sin(seedv*2.93),.11)
	var mid:=o+span*.18*sin(seedv*1.46)
	var side:=1. if seedv%2 else -1.
	for i in 3:
		var where:=.44*(i-1)*side
		var k:=sin(2.184*seedv+4.7*i)
		var a:=mid+span*where+Vector3(.06*k,.23*w if i==1 else w*.093*k,.14*i)
		var sx:=w*(.52+.16*k)
		var dy:=w*(.24+.056*sin(i-seedv))
		var l:=a+Vector3(-sx,-dy*.28,.011)
		var f:=a+Vector3(-sx*(.38+.21*k),dy*.77,.026)
		var g:=a+Vector3(sx*.28,dy*(.88-.24*k),.014)
		var r:=a+Vector3(sx,-.11*dy,-.012)
		var d:=a+Vector3(sx*(.22+.31*k),-dy*.69,.04)
		var j:=a+Vector3(-sx*.48,-dy*.5,.02)
		var q:=a+Vector3(.23*sx*k,.08*dy,.09)
		var tone:=tint.darkened(.046*(2-i))
		b.tri(l,j,q,tone.darkened(.112))
		b.quad(j,d,r,q,tone.darkened(.045))
		b.tri(l,q,f,tone)
		b.tri(q,g,f,tone.lightened(.042))
		b.tri(q,r,g,tone.lightened(.016))

func _make_back_chunk(b,layer:int,id:int,r)->void:
	match layer:
		0:
			for i in 7:
				var o:=Vector3(i*(10./7.)+r.randf_range(.06,.9),-2.78,r.randf_range(-.5,.3))
				_fir(b,r,o,r.randf_range(2.82,5.32),Color("768e8c").lerp(Color("a2b3a8"),r.randf()))
		1:
			for i in 6:
				var o:=Vector3(i*(10./6.)+r.randf_range(.1,.94),-3.3,r.randf_range(-.31,.19))
				var col:=Color("59736f").lerp(Color("7c9287"),r.randf())
				var distal:=o+Vector3(r.randf_range(-.57,.44),8.6,0)
				b.limb(o,distal,r.randf_range(.101,.19),.063,col,5)
				for j in 3:
					var from:=o.lerp(distal,r.randf_range(.28,.69))
					var tip:=from+Vector3((1.-2.*((i+j)%2))*r.randf_range(.4,1.2),.51,.08)
					b.limb(from,tip,.065,.019,col,4)
					_needles(b,tip,.49+.13*((id+i+j)%4),col,i-j+id)
				b.hull(o+Vector3(0,.56,.31),Vector3(1.52,r.randf_range(.78,1.79),.4),Color("4b6861"),i,6)
		2:
			for i in (1 if id==2 else 2):
				var x:float=[1.64,7.11,9.59][i]+r.randf_range(-.52,.32)
				if id==3:x=[.71,3.64,8.52][i]
				var o:=Vector3(x,-2.35,r.randf_range(-.51,.21))
				var bark:=Color("65766d").lerp(Color("7e806f"),r.randf())
				var girth:float=r.randf_range(.144,.266)
				var lean:float=r.randf_range(-.41,.42)
				b.limb(o+Vector3(0,-2.,0),o+Vector3(0,.64,0),girth*1.61,girth,bark.darkened(.19),7)
				b.limb(o+Vector3(0,.63,0),o+Vector3(lean,8.,0),girth,girth*.56,bark,7)
				for side in [-1.,1.]:
					b.limb(o+Vector3(side*.91,-.32,.09),o+Vector3(0,1.26,0),.031,girth*.79,bark.darkened(.125),5)
				for j in 4:
					var origin:=o+Vector3(girth*(-.54+.35*j),.49,.94*girth)
					b.limb(origin,origin+Vector3(lean*.54,r.randf_range(1.56,6.2),-.058),.04,.004,bark.darkened(.105) if j%3 else bark.lightened(.045),3)
				for j in 4:
					var level:float=r.randf_range(3.27,5.7)
					var stem:=o+Vector3(lean*(level-.63)/7.37,level,0)
					var point:=stem+Vector3((1.-2.*(j%2))*r.randf_range(.7,1.72),r.randf_range(-.04,.7),.12)
					b.limb(stem,point,.104,.026,bark.darkened(.1),5)
					var leaf:=Color("526d60").lerp(Color("677d6c"),r.randf())
					_needles(b,point,r.randf_range(.87,1.54),leaf,i+j+id*5)
					if j%2==0:_needles(b,stem.lerp(point,.5)-Vector3.UP*.08,.91,leaf.darkened(.14),i*j+id)
				# No dark, nearly horizontal root shelf inside the playable pits.
		3:
			var o:=Vector3(r.randf_range(.64,9.3),3.81,0)
			var tip:=o+Vector3(2.16,-1.12,0)
			b.limb(o,tip,.215,.034,Color("395650"),6)
			for i in 4:
				_needles(b,o.lerp(tip,.3+.22*i),.91,Color("435e53").lightened(.012*i),id+i)
			if id!=1:_vine(b,tip,.53,.096,id,Color("436052"))

func _v(x:float,h:float,z:float)->Vector3:
	return Vector3(x,h+z*RISE,z)*U

func _face(b,l:float,r:float,h:float,down:float,z:float,col:Color)->void:
	b.quad(_v(l,h-down,z),_v(r,h-down,z),_v(r,h,z),_v(l,h,z),col)

func _flash(b,l:float,dir:float,h:float,z:float)->void:
	for i in 2:
		var a:=l+dir*(2.3+2.62*i)
		b.quad(_v(a,h,z),_v(a+1.3*dir,h,z),_v(a+2.65*dir,h-3.2,z),_v(a+1.35*dir,h-3.2,z),Color("ffe7a6"))

func _platform(b,x0:float,x1:float,y:float,kind:String,cap0:bool,cap1:bool,idx:int)->void:
	if kind=="rescue":return
	if kind=="shelf":
		super._platform(b,x0,x1,y,kind,cap0,cap1,idx)
		return
	var h:=-y
	if kind=="moving":
		var lift:bool=data.platforms[idx].vertical
		_face(b,x0+1.,x1-1.,h-3.,5.,-8.,Color("302e2d"))
		_face(b,x0,x1,h,5.,-7.,Color("896443"))
		_face(b,x0,x1,h,1.3,-6.8,Color("dbb782"))
		for dir in [-1.,1.]:
			var at:=lerpf(x0,x1,.5-dir*.37)
			_face(b,at-1.7,at+1.7,h,7.4,-6.,Color("585953"))
			_face(b,at-1.2,at+1.2,h,1.6,-5.7,Color("a2ad99"))
			_flash(b,x0 if dir>0. else x1,dir,h,-5.5)
			if lift:
				_face(b,at-2.48,at+2.48,h+.28,10.8,-6.54,Color("364347"))
				_face(b,at-1.46,at+1.46,h-6.48,1.6,-5.86,Color("bd945f"))
			else:
				var end:float=(x0+x1)*.5-dir*15.
				var rise:=h+54.
				b.limb(_v(at,h-4.,-17.),_v(end,rise,-17.),.025,.021,Color("735942"),5)
				b.limb(_v(end,rise,-19.),_v(end,rise,-12.),.121,.121,Color("534941"),8)
				b.limb(_v(end,rise,-12.),_v(end,rise,-11.),.055,.055,Color("ae8758"),8)
		return
	if x1<=x0:return
	var r:=RandomNumberGenerator.new()
	r.seed=3402+idx*291+roundi(x0)
	var accent:=Color("899254") if x0<3050. else (Color("8c8352") if x0<8620. else Color("64806a"))
	var width:=x1-x0
	var n:=maxi(1,roundi(width/22.7))
	_face(b,x0,x1,h-.1,230.,5.4,Color("1a2927"))
	for i in n:
		var l:=lerpf(x0,x1,float(i)/n)
		var right:=lerpf(x0,x1,float(i+1)/n)
		var d:float=r.randf_range(14.,28.)
		var cut:float=lerpf(l,right,r.randf_range(.13,.67))
		# Strata go to the base of the camera, including a tall bank seen
		# from a lower route. No suspended rectangular island underneath.
		var slate:=Color("263934").lerp(Color("3c4b40"),r.randf())
		b.quad(_v(l,h-d,5.9),_v(right,h-d*.6,5.9),_v(right,h,5.9),_v(l,h,5.9),slate)
		b.tri(_v(l,h-d,5.9),_v(cut,h-d-18.,5.9),_v(right,h-d*.6,5.9),slate.darkened(.27))
		b.tri(_v(cut,h-d-18.,6.),_v(right,h-d*.6,6.),_v(right,h-3.,6.),slate.darkened(.19))
		var moss:=accent.darkened(r.randf_range(.006,.14))
		var lip:float=r.randf_range(5.1,8.3)
		_face(b,l,right,h,lip,6.5,moss.darkened(.47))
		b.tri(_v(l,h-lip,6.6),_v(cut,h-lip-1.7,6.6),_v(right,h-lip,6.6),moss.darkened(.53))
		_face(b,l,right,h,2.32,7.,moss)
		_face(b,l,right,h+.42,1.07,7.4,moss.lightened(.24))
		if right-l>11.:
			_face(b,cut,cut+4.5,h-2.41,.71,7.1,moss.darkened(.25))
			if r.randf()<.32:
				b.tri(_v(cut-2.,h,8.),_v(cut+1.,h,8.),_v(cut-3.4,h+r.randf_range(1.1,3.1),8.),moss)
				b.tri(_v(cut,h,8.),_v(cut+2.,h,8.),_v(cut+3.8,h+r.randf_range(1.3,2.7),8.),moss.darkened(.15))
			if r.randf()<.4:
				_face(b,cut,cut+6.,h-lip-2.,.87,7.,slate.lightened(.096))
	if width>14.:
		if cap0:_flash(b,x0,1.,h,7.8)
		if cap1:_flash(b,x1,-1.,h,7.8)

func _special(b,k:String,e:Dictionary)->void:
	if k!="h":
		super._special(b,k,e)
		return
	var h:float=-e.y
	var n:=maxi(2,roundi((e.x1-e.x0)/5.2))
	_face(b,e.x0,e.x1,h+.8,2.3,8.7,Color("632b28"))
	for i in n:
		var c:=lerpf(e.x0,e.x1,(i+.5)/n)
		var side:float=(e.x1-e.x0)*.5/n
		var tip:=_v(c-.6,h+8.1-.25*(i%2),10.)
		var foot:=_v(c+.3,h-.5,10.)
		b.tri(_v(c-side,h,10.),foot,tip,Color("f39163"))
		b.tri(foot,_v(c+side,h,10.),tip,Color("972f33"))
		b.tri(_v(c-1.23,h+5.,10.3),_v(c+.26,h+5.,10.3),tip+Vector3(0,0,.014),Color("ffe9bb"))
