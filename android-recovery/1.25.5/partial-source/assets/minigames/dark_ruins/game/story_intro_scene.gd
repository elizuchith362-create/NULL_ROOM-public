extends Control
## Two original tableaux, on plates photographed in the chapter maps.
## Never mount a second level, clock, collision world or player. Pose origins
## are feet in source pixels; the ball travels between actual hand positions.
const DIR := "res://minigames/dark_ruins/game/intro_"
const STAGE := Vector2(1200.,540.)
const SHOE := [
	[Vector2(177,343),Vector2(149,346),Vector2(155,344),Vector2(165,321)],
	[Vector2(186,348),Vector2(152,346),Vector2(151,346),Vector2(165,323)],
	[Vector2(182,345),Vector2(157,345),Vector2(147,345),Vector2(165,322)]
]
# Palm landmarks are local to SHOE. Feet, rather than the image rectangle,
# are the origin for every pose. For a held ball these offsets include its radius.
const PALM := [
	[Vector2(16,-155),Vector2(126,-207),Vector2(104,-297),Vector2(120,-237)],
	[Vector2(16,-155),Vector2(137,-222),Vector2(126,-296),Vector2(129,-239)],
	[Vector2(16,-155),Vector2(133,-254),Vector2(126,-312),Vector2(129,-236)]
]
const GIRL := 397.
const HERO := 591.
const BOY := 808.
const GIRL_CLEAR := 467.
const HERO_CURB := 369.
const PICKUP_ANCHOR := Vector2(177.,343.)
const BALL_RADIUS := 8.5
const BALL_CURB := Vector2(320.,321.)
const BALL_BOUNCE := Vector2(421.,309.)
const MOTION_DWELL := {"pass":1.38,"catch":1.35,"call":1.68,"run_back":1.02,
	"caught":.89,"toss_home":1.24,"tomorrow":.43,"wake":1.16,"listen":.75,
	"remember":.55,"forward":.6}
const WAKING := [
	Rect2(40,107,434,325),Rect2(549,54,426,378),Rect2(1043,28,458,404),
	Rect2(32,553,411,447),Rect2(545,482,399,518),Rect2(1098,435,287,565)
]
const WEIGHT := [Vector2(193,312),Vector2(187,365),Vector2(180,391),Vector2(221,432),Vector2(208,505),Vector2(169,554)]
const BASE := Color("#101b20")
var _imgs := {}
var _set := ""
var _cue := ""
var _beat := 0.
var _clock := 0.
var _transition := 0.
var _active := false
var _focus := true
var _stage_scale := 1.
var _offset := Vector2.ZERO
var _drift := Vector2.ZERO
var _host:WeakRef
var _pickup:Texture2D

func install(game:Node) -> void:
	_host = weakref(game)
	name = "OpeningStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_active = true

func _asset(key:String, ext:String) -> void:
	if _imgs.has(key): return
	var image := Image.new()
	var data := FileAccess.get_file_as_bytes(DIR + key + ext)
	var err := image.load_webp_from_buffer(data) if ext == ".webp" else image.load_png_from_buffer(data)
	if err != OK:
		push_warning("Missing story art: "+key)
		return
	_imgs[key] = ImageTexture.create_from_image(image)

func preface_seconds(node:Dictionary) -> float:
	# During a short action, the dialogue input doesn't advance before its
	# trajectory can finish. Renamed/authored nodes have no implicit hold.
	var key := str(node.get("id",""))
	var scene := str(node.get("scene",""))
	if scene=="forest" and key not in ["wake","listen","remember","forward"]:return 0.
	if scene=="town" and key in ["wake","listen","remember","forward"]:return 0.
	return float(MOTION_DWELL.get(key,0.))

func _load_pickup() -> void:
	# The memory outfit is a separate illustration: never borrow a pose from
	# the forest waking sheet, where the boy is already wearing his travel cape.
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + "town_pickup.png"))!=OK:
		push_warning("Missing town-only pickup pose")
		return
	_pickup=ImageTexture.create_from_image(img)

func present(node:Dictionary) -> void:
	var next_scene := str(node.get("scene",""))
	if next_scene not in ["town","forest"]: return
	if _set != next_scene:
		_set = next_scene
		# No references survive the cut between the two worlds.
		_imgs.clear()
		_asset(_set,".webp")
		_asset("friends" if _set=="town" else "waking",".png")
		_pickup=null
		if _set=="town":_load_pickup()
		_transition = 0.49
		_clock = 0.
	_cue = str(node.get("id",""))
	_beat = 0.
	queue_redraw()

func finish() -> void:
	_active = false
	set_process(false)
	hide()
	_imgs.clear()
	_pickup=null
	_host=null
	queue_redraw()

func _notification(what:int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _focus = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _focus = true

func _process(delta:float) -> void:
	if not _active or not is_visible_in_tree() or not _focus: return
	var dt := minf(delta,.08)
	_transition = maxf(0.,_transition-dt)
	_clock += dt
	var previous := _beat
	_beat += dt
	if _cue=="call" and previous<1.03 and _beat>=1.03: _sound("land")
	# A final quiet footstep, then the familiar street falls away.
	if _cue=="tomorrow" and previous<.34 and _beat>=.34: _sound("step")
	queue_redraw()

func _sound(key:String) -> void:
	if not _host:return
	var host:Variant=_host.get_ref()
	if is_instance_valid(host) and host.has_method("_story_cue"):host.call("_story_cue",key)

func _place(pos:Vector2,scale_factor:Vector2=Vector2.ONE,angle:float=0.) -> void:
	draw_set_transform(_offset+(pos+_drift)*_stage_scale, angle, scale_factor*_stage_scale)

func _camera() -> Vector2:
	# Pitch/scale values belong to the shot, not the display. Follow the
	# errant throw only once, then gently widen on the goodbye.
	var t := _beat
	match _cue:
		"promise": return Vector2(1.022,-8.)
		"pass": return Vector2(1.022,-8.).lerp(Vector2(1.041,-2.),smoothstep(.35,1.25,t))
		"tease": return Vector2(1.041,-2.)
		"catch": return Vector2(1.041,-2.).lerp(Vector2(1.068,-22.),smoothstep(.45,1.23,t))
		"call": return Vector2(1.068,-22.).lerp(Vector2(1.113,52.),smoothstep(.21,1.60,t))
		"drift": return Vector2(1.113,52.)
		"run_back": return Vector2(1.113,52.).lerp(Vector2(1.144,62.),smoothstep(.10,.95,t))
		"caught": return Vector2(1.144,62.)
		"toss_home": return Vector2(1.144,62.).lerp(Vector2(1.104,42.),smoothstep(.4,1.21,t))
		"tomorrow": return Vector2(1.104,42.).lerp(Vector2(1.064,18.),smoothstep(0.,2.,t))
		"wake": return Vector2(1.09,-4.)
		"listen": return Vector2(1.09,-4.).lerp(Vector2(1.064,-2.),smoothstep(.1,.73,t))
		"remember": return Vector2(1.064,-2.)
		"forward": return Vector2(1.064,-2.).lerp(Vector2(1.018,0.),smoothstep(.1,1.6,t))
	return Vector2(1.022,0.)

func _draw() -> void:
	if not _active or size.x<1. or size.y<1. or _set.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO,size),BASE)
	# Keep the full action inside the central 16:9 area. Wider devices
	# reveal the sides; above 20:9 the extra margins stay in shadow.
	var camera := _camera()
	_stage_scale = minf(size.y/540.,size.x/960.)*camera.x
	_offset = .5*(size-STAGE*_stage_scale)
	var town := _set=="town"
	_drift = Vector2(camera.y,(camera.x-1.)*36.)
	_place(Vector2.ZERO)
	if _imgs.has(_set):
		draw_texture_rect(_imgs[_set],Rect2(-15,-6,1230,553.5),false,Color(1.23,1.03,.84) if town else Color(.71,.83,.88))
	if town:
		draw_rect(Rect2(-15,-6,1230,553.5), Color(1.,.56,.22,.081))
		if _imgs.has("friends"): _town()
	elif _imgs.has("waking"):
		_forest()
	_place(Vector2.ZERO)
	# Tiny airborne dust in the street; falling motes pick up the forest light.
	for i in 16:
		var phase := float(i)*1.531+_clock*.8
		var p := Vector2(fposmod(i*183.+_clock*(7. if town else -15.),1230.)-15.,fposmod(i*391.+_clock*(3. if town else 11.),340.)+sin(phase)*7.)
		draw_circle(p,1.+.6*sin(phase),Color(1.,.89,.58,(.26+.18*sin(phase*1.31))*(1.-smoothstep(299.,337.,p.y))),true,-1.,true)
	draw_set_transform(Vector2.ZERO)
	if _transition>0.: draw_rect(Rect2(Vector2.ZERO,size),Color(BASE,smoothstep(0.,.49,_transition)))
	# Match the folio masking. The bands remain while its text waits for a
	# shot, so there is no single-frame change in framing at each caption.
	var band:=size.y*.021
	draw_rect(Rect2(0.,0.,size.x,band),Color("#030b0f"))
	draw_rect(Rect2(0.,size.y-band,size.x,band),Color("#030b0f"))

func _shadow(p:Vector2,w:float) -> void:
	_place(p,Vector2(w,6.))
	draw_circle(Vector2.ZERO,1.,Color(.03,.05,.06,.27),true,-1.,true)
	draw_circle(Vector2.ZERO,.7,Color(.03,.05,.06,.24),true,-1.,true)

func _person(row:int,pose:int,x:float,direction:float,hop:float=0.) -> Vector2:
	var unit:float = _unit(row)
	var center := Vector2(x,_feet(row))
	_shadow(center,42.-hop*.24)
	center.y -= hop
	var sc := Vector2(direction*unit,unit*(1.+.005*sin(3.5*_clock+float(row))))
	_place(center,sc)
	var src := Rect2(362*pose+1,362*row+1,360,360)
	draw_texture_rect_region(_imgs.friends,Rect2(-SHOE[row][pose]+Vector2.ONE,src.size),src,Color(1.,.98,.92))
	return center+PALM[row][pose]*sc

func _arc(a:Vector2,b:Vector2,t:float,h:float) -> Vector2:
	var u := clampf(t,0.,1.)
	return a.lerp(b,u) - Vector2(0.,4.*u*(1.-u)*h)

func _unit(row:int) -> float:
	return [.511,.46,.44][row]

func _feet(row:int) -> float:
	return [312.,305.,307.][row]

func _hand(row:int,pose:int,x:float,dir:float) -> Vector2:
	var body := Vector2(x,_feet(row))
	var unit := _unit(row)
	return body+PALM[row][pose]*Vector2(dir*unit,unit)

func _ball(pos:Vector2,spin:float) -> void:
	# Matte red hide, tight cream seams. No light/energy on an ordinary ball.
	_place(pos,Vector2.ONE,spin)
	draw_circle(Vector2.ZERO,BALL_RADIUS,Color("#342921"),true,-1.,true)
	draw_circle(Vector2.ZERO,BALL_RADIUS-1.,Color("#994938"),true,-1.,true)
	draw_circle(Vector2(-1,-1.5),6.,Color("#ab5941"),true,-1.,true)
	draw_arc(Vector2(-7.3,0),8.2,-.93,.93,16,Color("#dbb58a"),1.,true)
	draw_arc(Vector2(7.3,0),8.2,PI-.93,PI+.93,16,Color("#dbb58a"),1.,true)
	draw_circle(Vector2(-2,-3),1.3,Color("#d08a61"),true,-1.,true)

func _foot_run(t:float,start:float,end:float,duration:float) -> Vector2:
	var u := clampf(t/duration,0.,1.)
	# Three short strides; finish exactly on the planted stance (no glide).
	var raised := absf(sin(u*3.*PI))*(8.+6.*sin(u*PI))
	return Vector2(lerpf(start,end,smoothstep(0.,1.,u)),raised)

func _pickup_pose(c:Vector2) -> void:
	_shadow(c,47.)
	var unit := _unit(0)
	_place(c,Vector2(-unit,unit))
	draw_texture(_pickup,-PICKUP_ANCHOR,Color(1.,.98,.92))

func _town() -> void:
	var t := _beat
	var ball:=_hand(1,1,GIRL,1.)
	var spin:=0.
	match _cue:
		"promise":
			_person(1,1,GIRL,1.)
			_person(2,0,BOY,-1.)
			_person(0,0,HERO,-1.)
		"pass":
			var u := clampf((t-.39)/.83,0.,1.)
			var girl_pose := 1 if t<.24 else (2 if t<.7 else 0)
			var hero_pose := 0 if t<.62 else 1
			_person(1,girl_pose,GIRL,1.)
			_person(2,0,BOY,-1.)
			_person(0,hero_pose,HERO,-1.)
			var release := _hand(1,2,GIRL,1.)
			var catch := _hand(0,1,HERO,-1.)
			ball = ball.lerp(release,smoothstep(.1,.39,t)) if t<.39 else _arc(release,catch,u,60.)
			spin=u*TAU
		"tease":
			_person(1,0,GIRL,1.)
			_person(2,0,BOY,-1.)
			_person(0,1,HERO,-1.)
			ball=_hand(0,1,HERO,-1.)
		"catch":
			var u := clampf((t-.54)/.69,0.,1.)
			var turns := t>.18
			var hero_pose := 1 if t<.35 else (2 if t<.74 else 0)
			_person(1,0,GIRL,1.)
			_person(2,0 if t<.67 else 1,BOY,-1.)
			_person(0,hero_pose,HERO,1. if turns else -1.)
			var get_it := _hand(2,1,BOY,-1.)
			var release := _hand(0,2,HERO,1.)
			var held := _hand(0,1,HERO,-1.).lerp(Vector2(HERO,211.),smoothstep(0.,.18,t))
			ball= held.lerp(release,smoothstep(.18,.54,t)) if t<.54 else _arc(release,get_it,u,41.)
			spin=u*TAU
		"call":
			var t0 := .24
			var t1 := 1.03
			var t2 := 1.39
			var release := _hand(2,2,BOY,-1.)
			var skid := Vector2(372.,314.)
			var yhop := sin(clampf((t-.33)/.60,0.,1.)*PI)*20.
			# She makes room on the sidewalk as the return goes wide.
			var side := smoothstep(.25,.84,t)
			var step_out := sin(side*PI)*11.
			_person(1,3 if step_out>.8 else 0,lerpf(GIRL,GIRL_CLEAR,side),1. if side<.93 else -1.,step_out)
			_person(2,1 if t<.15 else (2 if t<.65 else 0),BOY,-1.)
			_person(0,3 if yhop>.5 else 0,HERO,1. if t<.79 else -1.,yhop)
			if t<t0:
				ball = _hand(2,1,BOY,-1.).lerp(release,smoothstep(0.,t0,t))
			elif t<t1:
				ball = _arc(release,BALL_BOUNCE,(t-t0)/(t1-t0),85.)
			elif t<t2:
				ball = _arc(BALL_BOUNCE,skid,(t-t1)/(t2-t1),18.)
			else:
				ball = skid.lerp(BALL_CURB,smoothstep(t2,1.67,t))
			spin=smoothstep(t0,1.67,t)*-4.*TAU
		"drift":
			_person(1,0,GIRL_CLEAR,-1.)
			_person(2,0,BOY,-1.)
			_person(0,0,HERO,-1.)
			ball=BALL_CURB
		"run_back":
			var step := _foot_run(t,HERO,HERO_CURB,.91)
			_person(1,0,GIRL_CLEAR,1. if step.x>=GIRL_CLEAR else -1.)
			_person(2,0,BOY,-1.)
			_person(0,3 if step.y>.6 else 0,step.x,-1.,step.y)
			ball=BALL_CURB
		"caught":
			_person(1,0,GIRL_CLEAR,-1.)
			_person(2,0,BOY,-1.)
			if t>=.08 and t<.48 and _pickup!=null:
				_pickup_pose(Vector2(HERO_CURB,_feet(0)))
			else:
				_person(0,0 if t<.08 else 1,HERO_CURB,-1.)
			ball=BALL_CURB.lerp(_hand(0,1,HERO_CURB,-1.),smoothstep(.37,.68,t))
		"toss_home":
			var handoff := .42
			var u := clampf((t-handoff)/.64,0.,1.)
			var release := _hand(0,2,HERO_CURB,1.)
			var get_it := _hand(1,1,GIRL+100.,-1.)
			_person(1,0 if t<.23 else 1,GIRL_CLEAR+30.*smoothstep(0.,.34,t),-1.)
			_person(2,0,BOY,-1.)
			_person(0,1 if t<.26 else (2 if t<.7 else 0),HERO_CURB,-1. if t<.16 else 1.)
			ball=_hand(0,1,HERO_CURB,-1.).lerp(release,smoothstep(0.,handoff,t)) if t<handoff else _arc(release,get_it,u,43.)
			spin=u*TAU
		"tomorrow":
			_person(1,1,GIRL+100.,-1.)
			var goodbye := _foot_run(maxf(0.,t-.30),BOY,BOY+58.,1.12)
			_person(2,3 if goodbye.y>.58 else 0,goodbye.x,1. if t>.24 else -1.,goodbye.y)
			_person(0,0,HERO_CURB,1.)
			ball=_hand(1,1,GIRL+100.,-1.)
		_:
			_person(1,1,GIRL,1.)
			_person(2,0,BOY,-1.)
			_person(0,0,HERO,-1.)
	_ball(ball,spin)

func _forest() -> void:
	var pose := 5
	match _cue:
		"wake":
			pose=0 if _beat<.97 else 1
		"listen":
			pose=1 if _beat<.21 else 2
		"remember":
			pose=2 if _beat<.18 else 3
		"forward":
			pose=3 if _beat<.15 else (4 if _beat<.43 else 5)
	var centre := Vector2(570.,305.)
	var sc := .317
	_shadow(centre,67. if pose<3 else 44.)
	_place(centre,Vector2(sc,sc*(1.+.005*sin(_clock*2.6))))
	var src:Rect2 = WAKING[pose]
	draw_texture_rect_region(_imgs.waking,Rect2(-WEIGHT[pose],src.size),src,Color(.88,.92,.94))
