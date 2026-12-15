extends Node3D
# Iron Oath: every visible plate, boot and link samples the supplied character
# painting. Coordinates here are rest-space pivots and cut lines, not new art.
const ART:="res://minigames/dark_ruins/game/iron_oath_rig.png"
# The release pack stores the exact 1024x1536 RGBA8 bytes as one Zstd
# frame. The source tree still works with the original PNG, not a duplicate.
const PACKED_ART:="res://minigames/dark_ruins/game/iron_oath_rig.zst"
const ART_BYTES:=1024*1536*4
const FALLBACK:="res://minigames/dark_ruins/game/iron_oath.png"
const U:=.035
const SCALE:=44.5/1508.
const TILT:=1.85/12.
const SHOULDER:=Vector2(608.,308.)
const ELBOW:=Vector2(699.,474.)
const HAND:=Vector2(748.,742.)
const BELT:=Vector2(480.,553.)
const NECK:=Vector2(506.,166.)
const PIVOT:=Vector2(500.,1518.)
const SHIELD:=Vector2(318.,550.)
const MAUL:=Vector2(891.,809.)
var parts:Dictionary={}
var texture:ImageTexture
var steel:StandardMaterial3D
var buckler:StandardMaterial3D
var alerts:Array[MeshInstance3D]=[]
var embers:Array[MeshInstance3D]=[]
var stage:=Node3D.new()
var last_tip:=Vector2.ZERO
var last_clearance:=0.
var last_heel:=Vector2.ZERO
var last_shield:=Vector2.ZERO
var last_helmet:=Vector2.ZERO
var hand_pt:=Vector2.ZERO
var _z:=0
var _ready_art:=false
var _closed:=false
var _rescue:Sprite3D
var _lights:Dictionary={}
var _unit:=BoxMesh.new()
var _shock:MeshInstance3D
var pressure:=preload("res://minigames/dark_ruins/game/oath_pressure.gd").new()
var last_shield_edge:=Vector2.ZERO
func _fabric()->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_texture=texture
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold=.39
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

func _part(id:String,outline:Array)->void:
	var contour:=PackedVector2Array()
	var vertices:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for i in range(0,outline.size(),2):
		var v:=Vector2(outline[i],outline[i+1])
		contour.append(v)
		vertices.append(Vector3(v.x,v.y,0.))
		uv.append(v/Vector2(1024.,1536.))
	var idx:=Geometry2D.triangulate_polygon(contour)
	assert(idx.size()>=3,"No triangles for "+id)
	var buffers:=[]
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX]=vertices
	buffers[Mesh.ARRAY_TEX_UV]=uv
	buffers[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	var item:=MeshInstance3D.new()
	item.name=id
	item.mesh=mesh
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.material_override=buckler if id in ["gauntlet","gate"] else steel
	_z+=1
	item.position.z=_z*.0026
	stage.add_child(item)
	parts[id]=item

func _sliver(key:String)->MeshInstance3D:
	if not _lights.has(key):
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color(key)
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_lights[key]=m
	var a:=MeshInstance3D.new()
	a.mesh=_unit
	a.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.material_override=_lights[key]
	a.hide()
	add_child(a)
	return a

func setup()->void:
	hide()
	add_child(stage)
	add_child(pressure)
	for i in 2:alerts.append(_sliver("#ffca70"))
	for i in 8:embers.append(_sliver(["#ffd480","#fee5b8","#be7746"][i%3]))
	_shock=_sliver("#d2a373")
	# Defer loading the plate until the player reaches the approach.
func _read_sheet()->Image:
	if FileAccess.file_exists(PACKED_ART):
		var pixels:=FileAccess.get_file_as_bytes(PACKED_ART).decompress(ART_BYTES,FileAccess.COMPRESSION_ZSTD)
		if pixels.size()==ART_BYTES:
			return Image.create_from_data(1024,1536,false,Image.FORMAT_RGBA8,pixels)
	var sheet:=Image.new()
	if FileAccess.file_exists(ART) and sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(ART))==OK and sheet.get_size()==Vector2i(1024,1536):
		return sheet
	return null

func prepare()->void:
	if _ready_art or _rescue!=null:return
	var sheet:=_read_sheet()
	if sheet==null:
		sheet=Image.new()
		# A missing optional high-res source must not produce a grey rectangle.
		if FileAccess.file_exists(FALLBACK) and sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(FALLBACK))==OK:
			_rescue=Sprite3D.new()
			_rescue.texture=ImageTexture.create_from_image(sheet)
			_rescue.pixel_size=U*44.5/float(sheet.get_height())
			_rescue.position.y=22.25*U
			_rescue.shaded=false
			add_child(_rescue)
		return
	sheet.generate_mipmaps()
	texture=ImageTexture.create_from_image(sheet)
	steel=_fabric()
	buckler=_fabric()
	# Layer from the farther foot to the near hand. Adjacent masks overlap at
	# each joint, keeping the chainmail beneath visible when a plate rotates.
	_part("far_leg",[324,942,460,942,471,1074,467,1174,456,1205,351,1218,333,1148,318,1074])
	_part("far_greave",[339,1139,402,1057,462,1103,473,1188,456,1214,419,1325,431,1383,385,1414,331,1390,354,1305,352,1222])
	_part("far_boot",[341,1334,416,1341,431,1438,434,1496,208,1508,208,1463,290,1434,333,1399])
	_part("rear_tabard",[555,578,601,587,649,751,672,851,762,1064,761,1225,685,1143,640,1117,637,997,549,879])
	_part("leg",[478,898,640,901,666,980,628,1052,638,1120,595,1170,514,1119,502,1061])
	_part("greave",[515,1009,602,1028,665,1120,682,1199,668,1287,696,1346,675,1403,596,1398,550,1203,541,1141,505,1090])
	_part("boot",[598,1352,682,1348,699,1411,711,1506,507,1533,513,1478,579,1442])
	_part("far_arm",[313,486,379,472,456,420,488,575,386,609,314,649])
	_part("skirt",[384,504,511,505,599,557,630,677,661,892,677,991,574,1024,509,1046,446,1011,332,1019,310,995,325,869,336,744,353,656])
	_part("sash",[378,593,454,564,473,569,451,803,456,959,428,990,421,1145,395,1100,389,1045,377,1072,370,1019,351,1046,361,807,372,680,355,646])
	_part("cuirass",[369,352,441,287,513,154,573,138,623,209,654,322,628,443,583,504,587,550,498,564,411,554,384,520,391,459,370,395])
	_part("cincture",[377,503,421,480,517,495,578,520,598,558,606,606,528,577,448,571,383,597])
	_part("chain",[497,532,545,532,552,566,560,586,539,613,549,662,565,686,557,714,582,743,585,901,556,914,496,909,489,752,513,717,508,682,524,653,516,613,496,587])
	_part("helm",[392,76,452,8,534,7,587,71,575,123,604,155,554,179,526,208,464,185,412,212,404,164,391,133])
	_part("barbels",[436,184,477,156,525,144,528,177,514,206,501,192,485,229,465,290,440,319,452,276,440,283,424,264,411,308,399,292,371,303,382,275,403,263,395,271,392,246,410,221])
	_part("pauldron",[524,205,584,175,632,172,640,191,695,222,710,277,706,313,733,412,749,452,721,495,653,500,628,467,607,417,582,375,565,311,527,286,493,273])
	_part("bracer",[642,466,705,415,748,428,777,498,766,580,788,683,777,721,712,719,690,652,684,585,649,512])
	_part("gauntlet",[294,478,330,482,358,516,376,550,365,594,345,611,345,644,324,678,301,678])
	_part("gate",[131,466,156,287,171,235,209,170,207,136,234,111,261,131,269,160,308,212,329,251,291,1442,130,1429])
	# Separate grip, haft and head preserve the outline of the original maul
	# while the arm opens from a foreshortened rest into the swing plane.
	_part("haft",[782,750,864,777,846,817,767,789])
	_part("weight",[851,735,871,690,905,679,975,704,971,762,958,768,941,867,944,875,929,941,900,955,810,923,830,855,842,849,847,826,832,819,849,768,861,767])
	_part("hand",[638,715,655,698,686,709,700,715,712,680,743,655,777,679,795,755,793,772,768,802,722,800,693,782,683,763,635,744])
	_ready_art=true

func anchored(a:Vector2,b:Vector2,angle:float,sx:=1.,sy:=1.)->Transform2D:
	var t:=Transform2D(angle,Vector2.ZERO)
	t.x*=sx
	t.y*=sy
	t.origin=b-t.basis_xform(a)
	return t

func bone(a:Vector2,b:Vector2,start:Vector2,finish:Vector2,width:=1.)->Transform2D:
	var v:=b-a
	var u:=finish-start
	var theta:=v.angle()
	var t:=Transform2D(u.angle(),Vector2.ZERO)
	t.x*=u.length()/v.length()
	t.y*=width
	t=t*Transform2D(-theta,Vector2.ZERO)
	t.origin=start-t.basis_xform(a)
	return t

func bind_part(id:String,t:Transform2D)->void:
	var item:MeshInstance3D=parts[id]
	var d:=item.position.z
	item.transform=Transform3D(Basis(Vector3(t.x.x,t.x.y,0.),Vector3(t.y.x,t.y.y,0.),Vector3.BACK),Vector3(t.origin.x-PIVOT.x,t.origin.y-PIVOT.y,d))

func _legs(far:bool,foot:Vector2,pelvis:Vector2,bend:float,toe:float)->void:
	var hip0:=Vector2(384.,962.) if far else Vector2(552.,962.)
	var knee0:=Vector2(392.,1111.) if far else Vector2(570.,1070.)
	var ankle0:=Vector2(389.,1366.) if far else Vector2(634.,1368.)
	var ankle:=ankle0+foot
	var hip:=hip0+pelvis
	var knee:=knee0+pelvis*.38+foot*.42+Vector2(-bend,0.)
	var key:="far_" if far else ""
	bind_part(key+"leg",bone(hip0,knee0,hip,knee))
	bind_part(key+"greave",bone(knee0,ankle0,knee,ankle))
	bind_part(key+"boot",anchored(ankle0,ankle,toe))

func _glints(b)->void:
	var tell:bool=b.phase in ["charge_tell","hammer_tell"]
	for i in alerts.size():
		var a:=alerts[i]
		a.visible=tell
		if tell:
			var pulse:=1.+.14*sin(b.age()*.31)
			a.position=Vector3(b.face*4.2,(54. if i==0 else 49.6)+pulse,0.)*U
			a.position.z=.52
			a.position.y+=.52*TILT
			a.scale=Vector3(1.53 if i==0 else 1.65,5.*pulse if i==0 else 1.65,.5)*U
	var phase_life:=float(b.spark_age)/17.
	var glint:bool=phase_life<1.
	if _closed and not glint:return
	_closed=not glint
	var point:=Vector2(b.spark_at.x-b.x,b.y-b.spark_at.y)
	var is_shield:bool=b.spark_kind=="shield"
	var collision:bool=b.spark_kind=="wall"
	for i in embers.size():
		var flare:=embers[i]
		flare.visible=glint
		if not glint:continue
		var direction:=(float(i)-3.5)*.32+(0. if is_shield else .1)
		var angle:=direction if is_shield else (PI*.5+direction*.99 if not collision else (PI+direction))
		var displacement:=Vector2.from_angle(angle)*(1.+phase_life*(12.+float(i%3)*3.))
		displacement.y-=phase_life*phase_life*(6. if is_shield else 9.)
		displacement.x*=b.spark_face
		var v:=point+displacement
		flare.position=Vector3(v.x*U,v.y*U+.47*TILT,.47)
		flare.rotation.z=Vector2(displacement.x,displacement.y-phase_life*2.).angle()
		flare.scale=Vector3(2.9*maxf(.1,1.-phase_life),.62*(1.-phase_life),.18)*U
	_shock.visible=glint and not is_shield
	if _shock.visible:
		_shock.position=Vector3(point.x*U,point.y*U+.40*TILT,.4)
		_shock.scale=Vector3(5.+phase_life*20.,1.25*(1.-phase_life),.18)*U
		_shock.rotation.z=PI*.5 if collision else 0.

func _loom(v:Vector2,d:float)->Vector2:
	return (PIVOT-v)*Vector2(d,1.)*SCALE

func paint(b)->void:
	if not is_visible_in_tree():return
	if not _ready_art:prepare()
	var depth:=-.122
	position=Vector3(b.x*U,-b.y*U+depth*TILT,depth)
	_glints(b)
	if not _ready_art:
		if _rescue!=null:_rescue.flip_h=b.face>0.
		return
	var t:float=b.portion()
	var tick:int=b.age()
	var c:=float(b.clock)
	var gait:float=b.gait
	var stride:float=b.stride
	var rush:float=b.rush
	var dying:=t if b.phase=="fallen" else 0.
	if b.phase=="fallen" and b.duration==0:dying=1.
	var drop:=smoothstep(.04,.39,dying)
	var collapse:=smoothstep(.42,.88,dying)
	var open:=0.
	if b.phase=="open":open=smoothstep(0.,7.,float(tick))*smoothstep(0.,13.,float(b.frames))
	var kneel:=maxf(open,drop)
	var sleep:=1. if b.phase=="dormant" else (1.-smoothstep(.08,.80,t) if b.phase=="intro" else 0.)
	var twist:=sin(PI*t) if b.phase in ["turn","rebound"] else 0.
	var ram:=rush
	if b.phase=="charge_tell":ram=smoothstep(.2,.88,t)*.92
	elif b.phase=="charge":ram=.92+.08*rush
	elif b.phase=="rebound":ram=1.-.62*sin(t*PI)
	var wind:=0.
	var arc:=0.
	var contact:=0.
	var recover:=0.
	var parried:bool=b.phase=="open" and b.last_phase in ["hammer_slam","quake_slam"] and b.duration==30
	var heavy:bool=b.phase in ["quake_tell","quake_slam","quake_recover"] or parried and b.last_phase=="quake_slam"
	var bash_parry:bool=b.phase=="open" and b.last_phase=="bash" and b.duration==30
	var poised:=0.
	var thrust:=0.
	var rite:=0.
	var surge:=0.
	if b.phase=="bash_tell":
		poised=smoothstep(0.,.72,t)
	elif b.phase=="bash":
		var travel:=smoothstep(0.,float(b.BASH_CONTACT),float(tick))
		poised=1.-travel
		thrust=travel*(1.-.28*smoothstep(float(b.BASH_CONTACT+1),10.,float(tick)))
	elif b.phase=="bash_recover":thrust=.72*(1.-smoothstep(0.,.82,t))
	elif bash_parry:thrust=1.-smoothstep(0.,.29,t)
	if b.phase=="blood_rite":
		rite=smoothstep(.00,.37,t)*(1.-smoothstep(.70,.96,t))
		surge=smoothstep(.62,.88,t)
	elif b.blood_left>0:
		surge=1.-smoothstep(0.,8.,float(b.BLOOD_DURATION-b.blood_left))
	if b.phase in ["hammer_tell","quake_tell"]:
		wind=smoothstep(.02,.67 if heavy else .82,t)
	elif b.phase in ["hammer_slam","quake_slam"]:
		wind=1.
		arc=smoothstep(.01,1.,float(tick)/float(b.HAMMER_CONTACT))
		contact=smoothstep(.29,1.,arc)
	elif b.phase in ["recover","quake_recover"] or parried:
		recover=smoothstep(.06,.61,t) if parried else smoothstep(.08,.95,t)
		wind=1.-recover
		arc=1.
		contact=1.-recover
	if parried:kneel*=recover
	var hit:=float(b.flash)/10.
	var block:=float(b.shield_ping)/12.
	var kick:=sin(hit*PI*.77)
	var recoil:=sin(block*PI*.75)
	var spin:=float(b.last_hit_dir*b.face)
	var inhale:=sin(c*.052)
	var rock:=sin(gait)
	var step_bob:=(1.-cos(gait*2.))*.5*stride
	var shift:=Vector2(-ram*80.-contact*151.+twist*12.-kneel*53.-collapse*81.+kick*spin*45.+recoil*21.,
		ram*133.+contact*272.+twist*44.+kneel*236.+collapse*355.+step_bob*31.+sleep*22.+kick*13.)
	var loft:=wind*(1.-arc) if heavy else 0.
	shift+=Vector2(74.*poised-129.*thrust+19.*rite-24.*surge+22.*loft,51.*poised+73.*thrust+117.*rite-14.*surge-18.*loft)
	var waist:=BELT+shift
	var lean:=-.025-.29*ram-.465*contact-.24*kneel-.96*collapse+.07*twist+.165*wind*(1.-arc)-.044*sleep+kick*spin*.122+recoil*.067+inhale*.009
	lean+=.202*poised-.249*thrust-.202*rite+.144*surge-.071*loft
	waist.y+=9.*inhale+12.*(1.-wind)*cos(gait*2.)*stride
	var chest:=anchored(BELT,waist,lean,1.-twist*.18)
	var pelvis:=anchored(BELT,waist,-.07*ram-.09*contact-.18*kneel-.46*collapse+rock*.024*stride,1.,1.-.23*kneel-.26*collapse)
	var leg_shift:=Vector2(shift.x*.78,shift.y*.62+34.*collapse)
	var stride_px:=stride*(177.+105.*rush)
	var roll_angle:=cos(gait)*float(b.gait_dir)
	var far_sole:=Vector2(-rock*stride_px-40.*kneel-26.*contact+twist*78.,-maxf(0.,roll_angle)*stride*(93.+79.*rush)-32.*twist)
	var close_sole:=Vector2(rock*stride_px+110.*kneel+96.*contact+46.*ram-twist*60.+111.*collapse,-maxf(0.,-roll_angle)*stride*(93.+79.*rush)-60.*collapse)
	var fold:=92.*kneel+80.*contact+55.*ram+226.*collapse+22.*twist
	fold+=44.*poised+35.*thrust+58.*rite
	far_sole.x-=51.*thrust
	close_sole.x+=21.*poised+12.*thrust
	_legs(true,far_sole,leg_shift,fold-far_sole.y*.57,-maxf(0.,roll_angle)*.18*stride-.07*kneel)
	_legs(false,close_sole,leg_shift,fold-close_sole.y*.54,maxf(0.,-roll_angle)*.22*stride-.51*collapse)
	bind_part("skirt",pelvis)
	bind_part("cincture",pelvis)
	var cloth:=.056*sin(c*.10)+.12*stride*cos(gait*.84)
	bind_part("rear_tabard",anchored(Vector2(601,635),pelvis*Vector2(601,635),-.19*ram+.39*collapse-.07+cloth,1.,1.-.22*kneel-.30*collapse))
	bind_part("sash",anchored(Vector2(441,586),pelvis*Vector2(441,586),.115*contact-.26*ram+cloth-.12*kneel-.47*collapse,1.,1.-.08*kneel-.32*collapse))
	bind_part("chain",anchored(Vector2(523,560),pelvis*Vector2(523,560),-.085*ram+.28*contact+.105*stride*cos(gait-.35)+.035*sin(c*.081)-.68*collapse,1.,1.-.25*collapse))
	bind_part("cuirass",chest)
	var head_angle:=lean*.55-.051+inhale*.032-.12*sleep+.12*wind*(1.-arc)-.16*contact-.31*kneel+.14*twist+spin*kick*.13-.4*collapse
	head_angle+=.073*poised-.078*thrust-.187*rite+.23*surge
	var head:=anchored(NECK,chest*NECK+Vector2(5.*inhale,-7.*inhale+9.*kick),head_angle,1.-twist*.2)
	bind_part("helm",head)
	bind_part("barbels",anchored(Vector2(476,173),head*Vector2(476,173),head_angle+.073*sin(c*.117)-.14*ram+.125*contact))
	last_helmet=head*Vector2(489,11)
	# The gate moves on its own arm; impact pushes the entire grip inward,
	# while fatigue and recovery change how much of its face remains visible.
	var guard:=0.
	match b.phase:
		"guard","dormant","intro":guard=1.
		"turn":guard=1.-.68*twist
		"hammer_tell","quake_tell":guard=1.-smoothstep(.55,.98,t)
		"bash_tell","bash","bash_recover":guard=1.
		"blood_rite":guard=1.-smoothstep(0.,.23,t)+smoothstep(.75,1.,t)
		"recover","quake_recover":guard=smoothstep(.69,.99,t)
		"charge_tell":guard=1.-smoothstep(.06,.89,t)
		"open":guard=1.-smoothstep(0.,13.,float(b.frames))
	var sp:=sin(c*.046)*7.+step_bob*17.
	var retreat:=1.-guard
	var shield_pt:=SHIELD+Vector2(-56.*guard-124.*ram+recoil*84.+twist*150.-contact*77.-kneel*65.-109.*collapse,
		sp+58.*retreat-29.*guard-62.*ram+recoil*22.+164.*contact+228.*kneel+508.*collapse+sleep*43.)
	var gate_tilt:=-.015+.09*guard+.029*stride*rock-.13*recoil-.17*ram-.23*contact-.43*kneel-.96*collapse
	var gate_y:=1.-.06*retreat-.17*contact-.20*kneel-.22*collapse
	shield_pt+=Vector2(47.*poised-315.*thrust-72.*rite,-58.*poised+36.*thrust+142.*rite+35.*surge)
	gate_tilt+=.225*poised-.298*thrust-.18*rite
	var gate:=anchored(SHIELD,shield_pt,gate_tilt,1.-.47*retreat-.34*twist+.22*ram,gate_y)
	last_shield=gate*Vector2(221,1434)
	last_shield_edge=_loom(gate*Vector2(131,834),b.face)
	bind_part("gate",gate)
	bind_part("gauntlet",gate)
	bind_part("far_arm",bone(Vector2(407,489),Vector2(317,548),chest*Vector2(426,451),shield_pt,1.))
	# Articulated rear shoulder, elbow, wrist and maul. Rest pose is drawn
	# three-quarter; the striking pose turns the haft into the screen plane.
	var shoulder:=chest*SHOULDER
	var a0:=1.12+.145*stride*rock-.43*ram+.05*inhale+.34*kneel+.27*collapse
	var a1:=1.37+.11*stride*rock-.49*ram+.18*kneel+.42*collapse
	var a2:=.45+.15*stride*rock-.52*ram+.093*inhale+.17*kneel-.27*collapse
	var lever:=287.+79.*ram-42.*twist
	a0+=.52*poised-.24*thrust+.31*rite-.32*surge
	a1+=.39*poised-.195*thrust+.19*rite-.22*surge
	a2+=.22*poised-.22*thrust+.73*rite-.43*surge
	var a:=a0
	var e:=a1
	var w:=a2
	if b.phase in ["hammer_tell","hammer_slam","recover","quake_tell","quake_slam","quake_recover"] or parried:
		var top_a:=-1.29 if heavy else -.64
		var top_e:=-1.79 if heavy else -1.91
		var top_w:=-1.47 if heavy else -1.79
		var high:=512. if heavy else 427.
		a=lerpf(a0,top_a,smoothstep(.0,.85,wind))
		e=lerpf(a1,top_e,smoothstep(.1,1.,wind))
		w=lerpf(a2,top_w,smoothstep(.15,1.,wind))
		lever=lerpf(lever,high,wind)
		if b.phase in ["hammer_slam","quake_slam"]:
			a=lerpf(top_a,-3.59,arc)
			e=lerpf(top_e,-4.22,arc)
			w=lerpf(top_w,-4.12,arc)
			lever=lerpf(high,594.,arc)
		elif b.phase in ["recover","quake_recover"] or parried:
			a=lerpf(-3.59,a0-TAU,recover)
			e=lerpf(-4.22,a1-TAU,recover)
			w=lerpf(-4.12,a2-TAU,recover)
			lever=lerpf(594.,287.,smoothstep(.03,.68,recover))
	var elbow:=shoulder+Vector2.from_angle(a)*189.
	var hand:=elbow+Vector2.from_angle(e)*274.
	var tip:=hand+Vector2.from_angle(w)*lever
	if tip.y>1375.:tip.y=1375.
	if b.phase not in ["hammer_tell","hammer_slam","recover","quake_tell","quake_slam","quake_recover"] and not parried:
		tip=tip.lerp(Vector2(852.,1372.),kneel*.93)
	if twist>0.:
		tip.x=lerpf(tip.x,671.,twist)
		hand.x=lerpf(hand.x,548.,twist)
		elbow.x=lerpf(elbow.x,649.,twist)
	# Keep the actual bottom of the metal on the board at HAMMER_CONTACT,
	# irrespective of breathing or player hitstop. Early frames do not touch.
	var maul_angle:=0.
	var want_contact:bool=(b.phase in ["hammer_slam","quake_slam"] and tick>=b.HAMMER_CONTACT) or ((b.phase in ["recover","quake_recover"] or parried) and recover<.08)
	var gap:=0.
	if b.phase in ["hammer_slam","quake_slam"] and tick<b.HAMMER_CONTACT:
		gap=48.*(b.HAMMER_CONTACT-tick)
	elif b.phase=="open" and not parried:gap=10.*(1.-kneel)
	for k in 3:
		maul_angle=(tip-hand).angle()-(MAUL-HAND).angle()
		var bottom:=-INF
		for corner:Vector2 in [Vector2(873,690),Vector2(905,680),Vector2(973,704),Vector2(968,762),Vector2(939,874),Vector2(926,934),Vector2(899,950),Vector2(813,921),Vector2(827,855)]:
			bottom=maxf(bottom,((corner-MAUL)*1.17).rotated(maul_angle).y)
		var bound:=PIVOT.y-bottom
		if want_contact:tip.y=bound
		else:tip.y=minf(tip.y,bound-gap)
		last_clearance=(bound-tip.y)*SCALE
	last_tip=tip
	hand_pt=hand
	var glove:=anchored(HAND,hand,maul_angle)
	var iron:=anchored(MAUL,tip,maul_angle,1.17,1.17)
	bind_part("pauldron",bone(SHOULDER,ELBOW,shoulder,elbow))
	bind_part("bracer",bone(ELBOW,HAND,elbow,hand))
	bind_part("weight",iron)
	bind_part("haft",bone(Vector2(780,770),Vector2(852,796),glove*Vector2(780,770),iron*Vector2(852,796)))
	bind_part("hand",glove)
	var d:float=b.face
	pressure.render(b,_loom(gate*Vector2(140,421),d),_loom(gate*Vector2(136,1277),d),_loom(tip,d),_loom(head*Vector2(426,98),d),_loom(chest*Vector2(467,418),d))
	var peak:=1. if b.flash>6 else .35*hit
	var brightness:=1.-.15*sleep-.43*collapse
	steel.albedo_color=Color((1.015+.6*peak)*brightness,(1.044+.43*peak)*brightness,(1.069+.27*peak)*brightness)
	buckler.albedo_color=Color((1.+.57*block)*brightness,(1.04+.48*block)*brightness,(1.07+.18*block)*brightness)
	if b.blood_left>0 or b.phase=="blood_rite":
		var lit:=smoothstep(.15,.97,t) if b.phase=="blood_rite" else 1.
		lit*=.81+.14*sin(c*.157)+.09*sin(c*.085)
		lit+=.56*float(b.immune_blink)/9.
		steel.albedo_color*=Color(1.+lit*.51,1.-lit*.19,1.-lit*.16)
		buckler.albedo_color*=Color(1.+lit*.24,1.-lit*.09,1.-lit*.11)
	# At the crossing point of a turn, foreshorten the shoulders and put the
	# shield edge on axis. Never scale the complete portrait to fake an attack.
	stage.transform=Transform3D(Basis(Vector3(-b.face*U*SCALE*(1.-.145*twist),0.,0.),Vector3(0.,-U*SCALE,0.),Vector3.BACK),Vector3.ZERO)
