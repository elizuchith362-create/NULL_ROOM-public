extends Node3D
## In-game anime ink sprites. Moves, collisions and input are owned by Run.
## Hero and humanoid enemy visuals are exclusively local painted raster sprite atlases.
const Roster = preload("res://minigames/dark_ruins/game/ruin_patrol.gd")
var arena = null
var arena_tick := 0
const Fence=preload("res://minigames/dark_ruins/game/fencing.gd")
const ImpactFX=preload("res://minigames/dark_ruins/game/combat_fx.gd")
const Cloth=preload("res://minigames/dark_ruins/game/painted_cloth.gd")
const UNIT:=.035
const HERO_FILE:="res://minigames/dark_ruins/art/painted/hero.png"
const COLLAPSE_FILE:="res://minigames/dark_ruins/art/painted/hero_collapse.png"
const COLLAPSE_PINS:=[Vector2(170,182),Vector2(222,236)]
const DRAW_FILE:="res://minigames/dark_ruins/art/painted/hero_draw.png"
const DRAW_PIN:=Vector2(112,85)/256.0
const DRAW_MID:=16
const COMBO_FILE:="res://minigames/dark_ruins/art/painted/triptych.png"
const POINT_FILE:="res://minigames/dark_ruins/art/painted/point_drive.png"
const POINT_CELL:=416.
const POINT_FEET:=[Vector2(137,328),Vector2(138,328)]
const POINT_PINS:=[Vector2(159,182),Vector2(198,188)]
const POINT_HILTS:=[Vector2(186,226),Vector2(288,202)]
const POINT_TIPS:=[Vector2(263,198),Vector2(363,171)]
const POINT_TRAIL_DIM:=Vector2i(190,156)
const Pursuer=preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
const PURSUER_FILE:="res://minigames/dark_ruins/art/painted/blade_pursuer.png"
const Guard=preload("res://minigames/dark_ruins/game/ruin_poise.gd")
const PURSUER_ANCHOR:=Vector2(145,277)/320.
const STORM_BAT=preload("res://minigames/dark_ruins/game/storm_bat.gd")
const STORM_BAT_FILE:="res://minigames/dark_ruins/art/painted/storm_bat_painted.png"
const STORM_BAT_PIN:=Vector2(.50,91./192.)
const HUSK_FILE:="res://minigames/dark_ruins/art/painted/husk.png"
const CAPE_FILE:="res://minigames/dark_ruins/art/painted/cape.png"
const ARC_DIM:=Vector2(110,100)
const ARC_FOOT:=Vector2(44,92)
const ARC_PIXEL:=UNIT*.44
const COMBO_GRID:=Vector2i(3,2)
const COMBO_FOOT:=Vector2(138,286)/320.0
const SWING_TIPS:=[Vector2(249,86),Vector2(245,31),Vector2(299,213),Vector2(278,268)]
const COMBO_PINS:=[Vector2(154,158),Vector2(139,144),Vector2(126,143),Vector2(119,140),Vector2(136,140),Vector2(142,153)]
# These larger transparent cels keep room overhead without shrinking the boy.
const TRAIL_DIM:=Vector2i(160,156)
const TRAIL_FOOT:=Vector2(64,131)
const HERO_CELL:=Vector2i(4,4)
const HUSK_CELL:=Vector2i(4,2)
# Motion IDs 100..105 address the six painted cels in triptych.png.
const LIFT_LOAD:=100
const LIFT_HIT:=101
const LIFT_END:=102
const OVERHEAD:=103
const CHOP_HIT:=104
const CHOP_END:=105
const THRUST_HIT:=13
const THRUST_LOW:=14
const HERO_ANCHOR:=Vector2(115,232)/256.0
const HUSK_ANCHOR:=Vector2(.535,.901)
# Authored seam pins measured at the attached collar of each normalized cel.
# Keep these normalized against the painting sheet, not against world units.
const CAPE_PINS:=[Vector2(111,85),Vector2(111,85),Vector2(111,83),Vector2(111,83),Vector2(133,109),Vector2(133,104),Vector2(133,113),Vector2(133,108),Vector2(109,78),Vector2(128,106),Vector2(122,115),Vector2(124,101),Vector2(109,78),Vector2(99,79),Vector2(105,76),Vector2(92,90)]
const PIN_CELL:=Vector2(256,256)
const SkillPose=preload("res://minigames/dark_ruins/game/skill_pose_data.gd")
const SKILL_CELS:=SkillPose.FRAMES
const REWIND_MOUNTS:=[Vector2(111,79),Vector2(112,82),Vector2(114,84),Vector2(115,86),Vector2(117,88),Vector2(118,90),Vector2(120,92),Vector2(121,94),Vector2(124,98),Vector2(125,100),Vector2(126,101),Vector2(125,101),Vector2(124,101),Vector2(121,99),Vector2(118,97),Vector2(115,95),Vector2(112,93),Vector2(109,92),Vector2(107,91),Vector2(109,90),Vector2(112,90),Vector2(117,91),Vector2(117,90),Vector2(117,88),Vector2(116,86),Vector2(114,83),Vector2(112,81),Vector2(111,79)]
const BowStance=preload("res://minigames/dark_ruins/game/bow_stance.gd")
var skill_banks:Dictionary={}
var bow_angles:Texture2D
var bow_cels:Dictionary={}
func bow_cel(i:int)->Texture2D:
	if bow_cels.has(i):return bow_cels[i]
	if bow_angles==null:bow_angles=load("res://minigames/dark_ruins/art/painted/crossbow_angles.png") as Texture2D
	if bow_angles==null:return null
	var a:=AtlasTexture.new()
	a.atlas=bow_angles
	a.region=Rect2(posmod(i,SkillPose.BOW_COLS)*256,floori(float(i)/SkillPose.BOW_COLS)*256,256,256)
	a.filter_clip=true
	bow_cels[i]=a
	return a
func lab_pose_cel(id:int,f:int)->Texture2D:
	# Small devices should never need a 7168-pixel-wide sheet. Load only
	# the relevant bank and preserve the original 28-column socket indices.
	var group:=0 if id<6 else (1 if id<13 else 2)
	if not skill_banks.has(group):
		var path:="rope_grip_left_view" if group==2 else "skill_actions_%d"%group
		var atlas:=source("res://minigames/dark_ruins/art/painted/"+path+".png")
		if atlas==null:return null
		var cells:=atlas_cells(atlas,Vector2i(14, [12,14,2][group]))
		skill_banks[group]=cells
	var local:int=id-[0,6,13][group]
	return skill_banks[group][local*SKILL_CELS+f]
var rage_cels:Dictionary={}
func raging_texture(original:Texture2D)->Texture2D:
	if not original is AtlasTexture:return original
	var a:=original as AtlasTexture
	if a.atlas==null:return original
	var src:=a.atlas.resource_path
	if src.get_file() not in ["hero.png","hero_draw.png","point_drive.png","triptych.png","wing_flight_motion.png"]:return original
	var key:=src+str(a.region)
	if not rage_cels.has(key):
		var copy:=a.duplicate() as AtlasTexture
		copy.atlas=load(src.get_basename()+"_rage.png") as Texture2D
		rage_cels[key]=copy if copy.atlas!=null else original
	return rage_cels[key]

const STRIDE_SEAMS:=[
	Vector4(168,99,131,96),Vector4(175,90,150,82),Vector4(167,96,135,93),Vector4(175,90,149,82),
	Vector4(179,89,151,82),Vector4(178,82,163,71),Vector4(181,95,146,65),Vector4(178,80,154,72)]
const STRIDE_BOB:=[Vector2(0,0),Vector2(1,2),Vector2(0,0),Vector2(1,2),
	Vector2(4,8),Vector2(5,3),Vector2(3,10),Vector2(4,5)]
# Frame ink and angled body poses are baked. Use one ordinary transparent
# Sprite3D for every tier; never replace its material mid-animation.
const STRIDE_DIR := "res://minigames/dark_ruins/art/painted/stride_"
# Only cache the currently requested extra empowered action. Shared air and
# roll bookends use their matching original red-sword gait drawing.
var hot_row:=-1
var hot_bank:Array[AtlasTexture]=[]
func hot_motion(frame:int,base:Texture2D)->Texture2D:
	var id:=floori(float(frame)/SKILL_CELS)
	var c:=frame%SKILL_CELS
	if id in [3,10,12,13]:
		if id==12 and c>=25:return raging_texture(hero_cels[11])
		if id!=hot_row:
			var file:=STRIDE_DIR+"hot_%d.res"%id
			if not ResourceLoader.exists(file):return base
			var img:=load(file) as Image
			if img==null or img.get_size()!=Vector2i(1792,1024):return base
			hot_bank=atlas_cells(ImageTexture.create_from_image(img),Vector2i(7,4))
			hot_row=id
		return hot_bank[c]
	if id==5 and c in [1,26]:return raging_texture(hero_cels[9])
	if (id==7 and c==0) or (id==9 and c<3):return raging_texture(hero_cels[10])
	if id in [7,9,11] and c>=26:return raging_texture(hero_cels[11])
	return base

var stride_sheet:Image
var stride_kind:=""
var stride_pixels:Image
var stride_texture:ImageTexture
var stride_key:=Vector4i(-1,-1,0,0)

# Rows 2–3 of the reload atlas hold eleven tilted torso cels. Four
# continuous hip-to-boot drawings occupy the spare cells in row 1.
const JOG_ORIGIN=[Vector2(115,138),Vector2(117,134),Vector2(116,133),Vector2(116,133),Vector2(115,133),Vector2(115,133),Vector2(113,135),Vector2(113,135),Vector2(112,135),Vector2(120,134),Vector2(119,134)]
const JOG_TARGET=[Vector2i(112,164),Vector2i(110,158),Vector2i(111,168),Vector2i(111,162)]
const JOG_LEAN=.315

func jog_reload(idx:int,step:int,pin:Vector2)->Vector2:
	var hip:Vector2i=JOG_TARGET[step-4]
	var stamp:=Vector4i(idx,step,0,0)
	if stride_key!=stamp:
		stride_pixels.fill(Color.TRANSPARENT)
		stride_pixels.blit_rect(stride_sheet,Rect2i((step-1)*192,144,192,128),Vector2i(20,128))
		var upper:=Rect2i((idx%8)*192,288+(idx/8)*144,192,144)
		stride_pixels.blend_rect(stride_sheet,upper,hip+Vector2i(-64,-104))
		update_stride(stamp)
	body.texture=stride_texture
	return (Vector2(hip)+(pin*256.-JOG_ORIGIN[idx]).rotated(JOG_LEAN))/256.

func update_stride(stamp:Vector4i)->void:
	if stride_texture==null:stride_texture=ImageTexture.create_from_image(stride_pixels)
	else:stride_texture.update(stride_pixels)
	stride_key=stamp

func paint_stride(which:String,phase:int,step:int,pin:Vector2)->Vector2:
	if step>=gait_source.size():return pin
	var bow:=which=="crossbow"
	if which!=stride_kind:
		var path:=STRIDE_DIR+which+".res"
		if not ResourceLoader.exists(path):return pin
		var img:=load(path) as Image
		if img==null or img.get_size()!=Vector2i(1536,1104 if bow else 1824):return pin
		stride_sheet=img
		stride_kind=which
		stride_key.x=-1
		if stride_pixels==null:stride_pixels=Image.create(256,256,false,Image.FORMAT_RGBA8)
	var idx:=phase-(16 if bow else 1)
	var bob:=Vector2i(STRIDE_BOB[step])
	if bow and step>=4:return jog_reload(idx,step,pin)
	var lean:float=.014 if bow else 0.
	var drift:=Vector2i.ZERO if bow else Vector2i(cast_delta.round())
	var stamp:=Vector4i(idx,step,drift.x,drift.y)
	var waist:=141 if bow else 150
	var off:=Vector2(bob+drift)+Vector2(roundf(lean*(waist-pin.y*256.)),0.)
	if stamp!=stride_key:
		stride_pixels.fill(Color.TRANSPARENT)
		var seam:=int(STRIDE_SEAMS[step].x)
		var leg:=gait_source[step]
		# Remove the sheathed blade but retain each heel, including airborne steps.
		for y in range(seam,seam+24):
			var x:=maxi(0,ceili(STRIDE_SEAMS[step].w-(y+.5-seam)*2.25-.5))
			stride_pixels.blit_rect(leg,Rect2i(x,y,256-x,1),Vector2i(x,y))
		stride_pixels.blit_rect(leg,Rect2i(0,seam+24,256,232-seam),Vector2i(0,seam+24))
		var join:=Vector2i(step*192,576+idx*48)
		stride_pixels.blit_rect(stride_sheet,Rect2i(join,Vector2i(192,seam-136)),Vector2i(48,136))
		var tile:=Vector2i((idx%8)*192,(idx/8)*144)
		if drift==Vector2i.ZERO and not bow:
			stride_pixels.blit_rect(stride_sheet,Rect2i(tile,Vector2i(192,waist-8)),bob+Vector2i(48,8))
		else:
			# Carry the head rigidly through acceleration; taper only below collar.
			var crease:=clampi(roundi(pin.y*256.)+drift.y,24,waist-2)
			var move:=Vector2i(off)-bob
			stride_pixels.blit_rect(stride_sheet,Rect2i(tile,Vector2i(192,crease-8-move.y)),bob+move+Vector2i(48,8))
			for y in range(crease,waist):
				var delta:=Vector2i((Vector2(move)*float(waist-1-y)/(waist-1-crease)).round())
				var origin:=tile+Vector2i(0,y-8-delta.y)
				stride_pixels.blit_rect(stride_sheet,Rect2i(origin,Vector2i(192,1)),bob+Vector2i(48+delta.x,y))
		# Keep the casting hand fixed to its launch socket while moving.
		# Use narrow columns through the forearm to taper the stride bob.
		if which=="fireball" and phase>=2 and phase<8:
			var hold:=1.-smoothstep(2.,8.,float(phase))
			for x in range(153,222):
				var amount:=1.-hold*smoothstep(153.,171.,float(x))
				var u:=x-roundi((bob.x+drift.x)*amount)
				var v:=roundi((bob.y+drift.y)*amount)
				stride_pixels.blit_rect(stride_sheet,Rect2i(tile.x+u-48,tile.y,1,141),Vector2i(x,8+v))
		update_stride(stamp)
	body.texture=stride_texture
	return pin+off/256.

func skill_active_frame(hero:Dictionary)->int:
	return SkillPose.index(hero)

var hero_cels:Array[AtlasTexture]=[]
const PLANTED_FILE:="res://minigames/dark_ruins/art/painted/hero_planted.png"
var planted_cels:Array[AtlasTexture]=[]
var collapse_cels:Array[AtlasTexture]=[]
var draw_cel:AtlasTexture
var chain_cels:Array[AtlasTexture]=[]
var point_cels:Array[AtlasTexture]=[]
var chain_trails:Array[Texture2D]=[]
var husk_cels:Array[AtlasTexture]=[]
var pursuer_cels:Array[AtlasTexture]=[]
var pursuer_flash:Texture2D
var bat_cels:Array[AtlasTexture]=[]
var bat_flash:Texture2D
var flash_cel:Texture2D
var arcs:Array[Texture2D]=[]
var husk_nodes:Array[Sprite3D]=[]
var omen_nodes:Array[Sprite3D]=[]
var omen:Texture2D
var opening_mark:Texture2D
var body:Sprite3D
var cape:MeshInstance3D
var trail:MeshInstance3D
var contacts:=ImpactFX.new()
var arc:Sprite3D
var cape_rig:=Cloth.new()
var last_tick:=-1
var gait_at:=0.0
const FlightArt=preload("res://minigames/dark_ruins/game/wing_flight_mounts.gd")
var quiet_flight_lean:=0.0
var airborne_age:=0
var flight_mix:=Vector2.ZERO
var flight_sheet:Texture2D
var flight_cels:Dictionary={}
var flight_vis_frame:=-1
func flight_texture(i:int)->Texture2D:
	if flight_cels.has(i):return flight_cels[i]
	if flight_sheet==null:
		flight_sheet=load("res://minigames/dark_ruins/art/painted/wing_flight_motion.png") as Texture2D
	if flight_sheet==null:return null
	var a:=AtlasTexture.new()
	a.atlas=flight_sheet
	a.region=Rect2(posmod(i,FlightArt.COLUMNS)*256,floori(float(i)/FlightArt.COLUMNS)*256,256,256)
	a.filter_clip=true
	flight_cels[i]=a
	return a

var last_state:=""
var last_step:=-1
var shown_swing:=0
var shown_pose:=-1
var shown_lean:=0.0
var incoming_pose:=-1
var incoming_lean:=0.0
var relay_armed:=false
var dust_nodes:Array[Sprite3D]=[]
var dust:Array[Dictionary]=[]
func source(file:String)->Texture2D:
	if not ResourceLoader.exists(file):
		push_warning("Missing painted character artwork: "+file)
		return null
	var tex:=load(file) as Texture2D
	return tex
func atlas_cells(source_tex:Texture2D,grid:Vector2i)->Array[AtlasTexture]:
	var frames:Array[AtlasTexture]=[]
	if source_tex==null:return frames
	var cell:=Vector2i(source_tex.get_size())/grid
	for row in grid.y:
		for col in grid.x:
			var a:=AtlasTexture.new()
			a.atlas=source_tex
			a.region=Rect2(Vector2(col,row)*Vector2(cell),Vector2(cell))
			a.filter_clip=true
			frames.append(a)
	return frames
var coin_texture:ImageTexture
var coin_sprites:Array[Sprite3D]=[]

func make_coin_texture()->ImageTexture:
	var im:=Image.create(13,13,false,Image.FORMAT_RGBA8)
	for y in 13:
		for x in 13:
			var a:=absi(x-6)
			var b:=absi(y-6)
			if a>5 or b>5 or a+b>8:continue
			var c:=Color("#624221")
			if a<5 and b<5 and a+b<=7:
				c=Color("#d1953c") if x+y>11 else Color("#f6d279")
				if a<=2 and b<=3 and a+b<=4:
					c=Color("#8f5e27") if x<6 else Color("#e7b957")
				if a==0 and b<=2:c=Color("#ffeead")
			if (x+y) in [5,6]:c=Color("#ffe4a1")
			im.set_pixel(x,y,c)
	return ImageTexture.create_from_image(im)

func paint_coin_drops(drops:Array,hero_x:float,lane:int,tick:int)->void:
	var use:=0
	for c:Dictionary in drops:
		if c.lane!=lane or absf(c.x-hero_x)>265.:continue
		if use>=24:break
		if use==coin_sprites.size():
			if coin_texture==null:coin_texture=make_coin_texture()
			var node:=sprite("DroppedCoin_%d"%use,4)
			node.texture=coin_texture
			node.pixel_size=UNIT*.62
			coin_sprites.append(node)
		var n:=coin_sprites[use]
		var spin:=cos((float(tick)+float(c.age)*.25+float(use)*3.)*.15)
		n.position=Vector3(float(c.x)*UNIT,-float(c.y)*UNIT,.083)
		n.scale=Vector3(.28+.72*absf(spin),1.,1.)
		n.visible=true
		use+=1
	for j in range(use,coin_sprites.size()):coin_sprites[j].hide()


func sprite(n:String,priority:int)->Sprite3D:
	var s:=Sprite3D.new()
	s.name=n
	s.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.centered=true
	s.shaded=false
	s.render_priority=priority
	s.double_sided=true
	s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	return s
func applied(s:Sprite3D,tex:Texture2D,pivot:Vector2,h:float,visible_content_portion:float)->void:
	s.texture=tex
	if tex==null:return
	var dims:=tex.get_size()
	s.pixel_size=h*UNIT/(maxf(1.,dims.y)*visible_content_portion)
	s.offset=Vector2(dims.x*(.5-pivot.x),dims.y*(pivot.y-.5))
func effect_cel(f:int)->Texture2D:
	var im:=Image.create(int(ARC_DIM.x),int(ARC_DIM.y),false,Image.FORMAT_RGBA8)
	var center:=ARC_FOOT+Vector2(2,-45)
	var lo:=float([-2.73,-2.50,-1.83,-1.15][f])
	var hi:=float([-1.66,-.72,.29,1.13][f])
	for y in im.get_height():
		for x in im.get_width():
			var d:=Vector2(x,y)-center
			d.y*=1.14
			var a:=d.angle()
			if a<lo or a>hi:continue
			var q:=(a-lo)/(hi-lo)
			var wave:=sin(q*PI)
			var r:=d.length()
			var curtain:=39.+q*13.5
			var w:=.32+q*wave*8.4
			if absf(r-(curtain+3.2))<.89 and q>.36:
				im.set_pixel(x,y,Color(.72,.80,.84,.45*wave))
			if r>curtain or r<curtain-w:continue
			var t:=(curtain-r)/w
			var outer:=Color(.99,.98,.87,.97)
			var inner:=Color(.51,.67,.73,.23)
			im.set_pixel(x,y,outer.lerp(inner,t)*Color(1,1,1,.64+wave*.36))
	return ImageTexture.create_from_image(im)
# Thin hand-painted-looking trail. The leading tip grows along a path; old ink fades.
# Original enemy arcs remain independent. Built only at setup, never per tick.
func ink_dot(im:Image,at:Vector2,r:float,intensity:float,c:Color)->void:
	var xi:=floori(at.x);var yi:=floori(at.y);var pad:=ceili(r+.65)
	for y in range(maxi(0,yi-pad),mini(im.get_height(),yi+pad+2)):
		for x in range(maxi(0,xi-pad),mini(im.get_width(),xi+pad+2)):
			var dist:=Vector2(x+.5,y+.5).distance_to(at)
			var a:=clampf(r+.65-dist,0.,1.)*intensity
			if a>im.get_pixel(x,y).a:im.set_pixel(x,y,Color(c.r,c.g,c.b,a))
func chain_trail(which:int,frame:int)->Texture2D:
	if which==3:return point_trail(frame)
	var im:=Image.create(TRAIL_DIM.x,TRAIL_DIM.y,false,Image.FORMAT_RGBA8)
	# The rising and falling cuts have their established curves.
	var col:=Color("#d4eee9") if which==1 else Color("#ffe7c4")
	var a:=Vector2(109,108) if which==1 else Vector2(31,33)
	var b:=Vector2(125,103) if which==1 else Vector2(75,13)
	var c:=Vector2(131,67) if which==1 else Vector2(137,47)
	var e:=Vector2(110,50) if which==1 else Vector2(126,98)
	if frame>=3:
		a=e
		if which==1:
			b=Vector2(113,43);c=Vector2(107,31);e=Vector2(103,27)
		else:
			b=Vector2(129,104);c=Vector2(125,115);e=Vector2(118,118)
	var lead:float=[.95,1.,1.,.89,.99,1.][frame]
	var tail:float=[.06,.29,.55,.02,.31,.55][frame]
	# Only the brightest end of the afterimage follows the measured tip of
	# the redrawn sword. Keep the authored curve and its existing timing.
	var tip_id:=int(frame>=2) if which==1 else (2+int(frame>=3))
	var angle:=.022 if which==1 else -.04
	if tip_id==1:angle=lerpf(.048,.024,smoothstep(2.,7.,float(frame)))
	elif tip_id==2:angle=lerpf(.024,-.040,smoothstep(-1.,3.,float(frame)))
	var sword_tip:Vector2=SWING_TIPS[tip_id]
	var projected_tip:Vector2=TRAIL_FOOT+(sword_tip-COMBO_FOOT*320.).rotated(-angle)*(34./(.76*256.*.44))
	var tip_shift:Vector2=projected_tip-a.bezier_interpolate(b,c,e,lead)
	for k in 84:
		var u:=k/83.;var q:=lerpf(tail,lead,u)
		var pt:=a.bezier_interpolate(b,c,e,q)+tip_shift*smoothstep(.18,1.,u)
		var shape:=pow(maxf(0.,sin(u*PI)),.72)
		var rad:=.24+(1.35 if which==2 else .88)*shape
		ink_dot(im,pt,rad,.85*shape,col)
		if which==2 and u>.12 and u<.87:
			ink_dot(im,pt+Vector2(2.1,-2.0),.30,.45*shape,col)
	return ImageTexture.create_from_image(im)
func drive_lean(age:int,first:int)->float:
	# Both boots remain close to their authored sole height. The sharply
	# extended pose shows forward weight, and braking does not grow the blade.
	if age<first+2:return lerpf(.037,.011,smoothstep(float(first-3),float(first+1),float(age)))
	if age<first+7:return lerpf(.011,-.019,smoothstep(float(first+1),float(first+3),float(age)))
	return lerpf(-.016,0.,smoothstep(float(first+7),float(first+10),float(age)))

func point_trail(frame:int)->Texture2D:
	var im:=Image.create(POINT_TRAIL_DIM.x,POINT_TRAIL_DIM.y,false,Image.FORMAT_RGBA8)
	var j:=0 if frame<2 else 1
	var begin:=Fence.first(3)
	var ang:=drive_lean(begin+frame,begin)
	var chart:=34./(.76*256.*.44)
	var hand:Vector2=POINT_HILTS[j]-POINT_FEET[j]
	var tip:Vector2=POINT_TIPS[j]-POINT_FEET[j]
	var axis:Vector2=(tip-hand).rotated(-ang).normalized()
	tip=TRAIL_FOOT+tip.rotated(-ang)*chart
	# Attach the narrow light facet to the actual tip, not a large crescent.
	# At the peak, the glint reaches the leading edge of the damage band.
	var advance:float=[5.,14.,5.,8.,5.,2.][frame]
	var back:float=[11.,15.,16.,22.,19.,12.][frame]
	for i in 84:
		var u:=i/83.;var strength:=pow(sin(u*PI),.86)
		var pt:=tip+axis*lerpf(-back,advance,u)
		var width:=.31+(1.32 if frame==3 else .9)*strength
		ink_dot(im,pt,width,.85*strength,Color("#fff0ce"))
		if frame==3 and u>.28 and u<.90:
			var glint:=pt+Vector2(-axis.y,axis.x)*2.4
			ink_dot(im,glint,.31,.57*strength,Color("#eadaa5"))
	return ImageTexture.create_from_image(im)

func bright_flash(t:AtlasTexture)->Texture2D:
	var src:=t.atlas.get_image()
	if src==null:return t
	var im:=src.get_region(Rect2i(t.region))
	im.convert(Image.FORMAT_RGBA8)
	for y in im.get_height():
		for x in im.get_width():
			var c:=im.get_pixel(x,y)
			if c.a>.01:
				var u:=clampf(c.get_luminance()*1.54,.22,1.)
				var v:=Color("#f5d5d0").lerp(Color("#fffef0"),u)
				v.a=c.a;im.set_pixel(x,y,v)
	return ImageTexture.create_from_image(im)
func particle_image()->Texture2D:
	var im:=Image.create(16,16,false,Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var distance:=Vector2((x-7.5)*.8,(y-8.0)*1.3).length()
			var alpha:=clampf(1.-distance*.16,0.,1.)
			if alpha>.05:im.set_pixel(x,y,Color(.94,.85,.66,alpha*alpha*.88))
	return ImageTexture.create_from_image(im)
func make_omen(opening:bool=false)->Texture2D:
	var im:=Image.create(32,36,false,Image.FORMAT_RGBA8)
	for y in 36:
		for x in 32:
			var px:=absf(x-15.5)
			var dy:=absf(y-17.5)
			var core:bool=(px+dy*.80<5.8) if opening else ((px<1.65 and y>8 and y<21) or (px<1.6 and y>22 and y<26))
			var ring:=absf(px+dy*.76-13.)
			if core:
				im.set_pixel(x,y,Color(1.,.88,.63,1.))
			elif ring<1.4:
				im.set_pixel(x,y,Color(1.0,.73,.36,.98) if opening else Color(1.,.33,.16,.95))
			elif ring<4.:
				im.set_pixel(x,y,Color(.97,.61,.26,(4.-ring)*.11) if opening else Color(.93,.13,.08,(4.-ring)*.11))
	return ImageTexture.create_from_image(im)

func setup()->void:
	if is_instance_valid(body):return
	hero_cels=atlas_cells(source(HERO_FILE),HERO_CELL)
	planted_cels=atlas_cells(source(PLANTED_FILE),Vector2i(2,1))
	prepare_gait()
	collapse_cels=atlas_cells(source(COLLAPSE_FILE),Vector2i(2,1))
	var draw_bank:=atlas_cells(source(DRAW_FILE),Vector2i.ONE)
	if not draw_bank.is_empty():draw_cel=draw_bank[0]
	point_cels=atlas_cells(source(POINT_FILE),Vector2i(2,1))
	chain_cels=atlas_cells(source(COMBO_FILE),COMBO_GRID)
	for which in range(1,4):
		for k in 6:chain_trails.append(chain_trail(which,k))
	husk_cels=atlas_cells(source(HUSK_FILE),HUSK_CELL)
	if not husk_cels.is_empty():flash_cel=bright_flash(husk_cels[7])
	cape_rig.setup(source(CAPE_FILE))
	omen=make_omen()
	opening_mark=make_omen(true)
	var scarf:=MeshInstance3D.new()
	scarf.name="SilkCape";scarf.mesh=cape_rig.mesh;scarf.material_override=cape_rig.mat
	scarf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(scarf)
	cape=scarf
	trail=MeshInstance3D.new()
	trail.name="CapeAfterimage";trail.mesh=cape_rig.mesh;trail.material_override=cape_rig.echo_mat
	trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(trail)
	trail.visible=false
	cape.visible=false
	body=sprite("Boy",2)
	if not hero_cels.is_empty():applied(body,hero_cels[0],HERO_ANCHOR,34.,.76)
	arc=sprite("BladeLight",3)
	arc.pixel_size=ARC_PIXEL
	arc.offset=Vector2(ARC_DIM.x*.5-ARC_FOOT.x,ARC_FOOT.y-ARC_DIM.y*.5)
	for i in 4:arcs.append(effect_cel(i))
	arc.visible=false
	contacts.name="ContactInk"
	add_child(contacts)
	contacts.setup()
	var puff:=particle_image()
	for j in 9:
		var dust_node:=sprite("Dust_%d"%j,0)
		dust_node.texture=puff;dust_node.pixel_size=UNIT*.185;dust_node.visible=false
		dust_nodes.append(dust_node)
		dust.append({"age":100,"x":0.,"y":0.,"vx":0.,"vy":0.,"spin":1.})
func paint_storm_bat(e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2,mode:String,flash:int)->void:
	if bat_cels.is_empty():
		bat_cels=atlas_cells(source(STORM_BAT_FILE),Vector2i(3,2))
		if not bat_cels.is_empty():bat_flash=bright_flash(bat_cels[5])
	cue.hide()
	if bat_cels.is_empty():e.hide();return
	var age:=int(m.get("age",0))
	var frame:int=[0,1,2,1][posmod(int(m.phase)/5,4)]
	match mode:
		"windup":frame=3
		"strike":frame=4
		"recover":frame=5 if age<16 else frame
		"stagger":frame=5
	var white:=mode=="stagger" and flash>3
	var tex:Texture2D=bat_flash if white else bat_cels[frame]
	if e.texture!=tex:applied(e,tex,STORM_BAT_PIN,49.,1.)
	e.show()
	var face:=1 if float(m.get("face",1))>=0. else -1
	# y is the dive collision baseline, not the animal's visual center.
	place(e,at-Vector2(0.,7.),.025,face,STORM_BAT_PIN)
	var motion:=sin(float(m.phase)*.27)
	e.scale=Vector3(1.+motion*.022,1.-motion*.019,1.)
	if mode=="strike":
		e.rotation.z=-float(face)*sin(clampf(float(age)/24.,0.,1.)*TAU)*.22
	e.modulate=Color(1.65,1.52,1.39) if white else Color.WHITE
	var vulnerable:bool=mode=="recover" and m.get("exposed",false) and age<16
	if mode=="windup" or vulnerable:
		cue.texture=opening_mark if vulnerable else omen
		cue.pixel_size=UNIT*.19;cue.offset=Vector2.ZERO
		cue.scale=Vector3.ONE
		cue.modulate=Color(1.0,.86,.69,.94 if vulnerable else .82+.17*sin(float(age)*.55))
		place(cue,at-Vector2(0.,30.),.052,1,Vector2(.5,.5))
		cue.show()

func place(n:Sprite3D,p:Vector2,z:float,d:int,anchor:Vector2)->void:
	n.flip_h=d<0
	n.position=Vector3(p.x*UNIT,-p.y*UNIT,z)
	n.rotation=Vector3.ZERO
	if d<0 and n.texture!=null:
		n.position.x+=(anchor.x*2.0-1.)*n.texture.get_width()*n.pixel_size
func show_dust(p:Vector2,d:int,offset:float=0.)->void:
	for bit in dust:
		if bit.age>17:
			bit.age=0;bit.x=p.x-offset-d*1.4;bit.y=p.y-.7;bit.vx=-d*(.38+offset*.04);bit.vy=-.33
			return
# The simulation provides a verified contact point, not a fighter foot position.
func impact(at:Vector2,face:int,kind:String)->void:
	if not is_instance_valid(body):setup()
	contacts.emit_contact(at,face,kind)
func damage_burst(at:Vector2,face:int,weight:float=1.0)->void:
	if not is_instance_valid(body):setup()
	contacts.emit_contact(at,face,"blood",1.05+.15*weight)
	contacts.emit_contact(at,face,"snap",weight)

func reset_impacts()->void:
	contacts.clear()
# A link owns its ending pose. The next move starts on that exact raster key
# and attack lean, whether poses are mirrored or not. A single hit relaxes
# back to guard; a late tap after that uses a compressed new windup instead.
func attack_pose(which:int,age:int,first:int,guard:int)->int:
	match which:
		1:
			# Rotate out from the back carry through a low intermediate key
			# before the sword comes in front of the knees.
			if age<2:return incoming_pose if incoming_pose>=0 else guard
			if age<first-1 and draw_cel!=null:return DRAW_MID
			if age<first:return LIFT_LOAD
			if age<first+2:return LIFT_HIT
			if age<first+5:return LIFT_END
			if relay_armed:return LIFT_END if age<first+7 else OVERHEAD
			if age<first+7:return LIFT_END
			if age<first+9:return LIFT_HIT
			if age<first+11:return LIFT_LOAD
			if age==first+11 and draw_cel!=null:return DRAW_MID
			return guard
		2:
			if age<first:
				if incoming_pose==OVERHEAD:return OVERHEAD
				if age==0:return incoming_pose if incoming_pose>=0 else guard
				if age==1:return LIFT_LOAD
				if age==2:return LIFT_HIT
				if age<4:return LIFT_END
				return OVERHEAD
			if age<first+3:return CHOP_HIT
			if age<first+9 or relay_armed:return CHOP_END
			var settle:=clampi(Fence.length(2)-first-15,0,1)
			if age<first+12+settle:return THRUST_LOW
			if age<Fence.length(2)-1 and draw_cel!=null:return DRAW_MID
			return guard
		3:
			if age<=1:return incoming_pose if incoming_pose>=0 else guard
			# A linked thrust is already low. Keep the wide stance from
			# the chop into the crouched drive, not an upright recovery.
			if age<first-3:return CHOP_END if incoming_pose==CHOP_END else THRUST_LOW
			var settle:=clampi(Fence.length(3)-first-18,0,1)
			if age<first+10+settle:return THRUST_HIT
			if age<first+13+settle:return THRUST_LOW
			if age<Fence.length(3)-1 and draw_cel!=null:return DRAW_MID
			return guard
	return guard

func weight_lean(which:int,age:int,first:int,pose:int)->float:
	# Shared endpoints use identical lean and foot pivot, with no mix that
	# could leave two visible swords during a frame.
	if pose==OVERHEAD:return .024
	if pose==CHOP_END:
		return lerpf(-.040,.028,smoothstep(1.,float(first-3),float(age))) if which==3 else -.040
	if pose>=0 and pose<=11:return 0.
	if pose==DRAW_MID:return -.020
	if which==1:
		if pose==LIFT_LOAD:return -.045
		if pose==LIFT_HIT:return .022
		return lerpf(.048,.024,smoothstep(float(first+2),float(first+7),float(age)))
	if which==2:
		if age==0 and incoming_pose>=0:return incoming_lean
		if pose==CHOP_HIT:return lerpf(.024,-.040,smoothstep(float(first-1),float(first+3),float(age)))
		if pose==LIFT_LOAD:return -.040
		return .018
	if which==3:
		if age<=1 and incoming_pose>=0:return incoming_lean
		if age<first:return lerpf(-.040,.055,smoothstep(1.,float(first-1),float(age)))
		if pose==THRUST_HIT:return drive_lean(age,first)
		return lerpf(-.064,0.,smoothstep(float(first+5),float(first+11),float(age)))
	return 0.

# Short render-only transition between a leaning gait and the upright
# grapple/bow sheets. All positions are in unmirrored, 256px art space.
# CPU bridge: identical on mobile, desktop and web. The original 256 and
# 416 layouts are kept separate so the longer return arc cannot be clipped.
const RECOVERY_ART:="res://minigames/dark_ruins/art/painted/stride_combat.res"
var recovery_art:Image
var recovery_pixels:Image
var recovery_texture:ImageTexture
var recovery_key:=Vector4i(-1,0,0,0)
func carry_recovery(pin:Vector2,shift:Vector2,point:bool,hot:bool)->Vector2:
	if recovery_art==null:
		if not ResourceLoader.exists(RECOVERY_ART):return pin
		recovery_art=load(RECOVERY_ART) as Image
	if recovery_art==null or recovery_art.get_size()!=Vector2i(928,832):return pin
	var n:=416 if point else 256
	var dx:=512 if point else (256 if shown_pose==THRUST_LOW else 0)
	var by:=416 if hot else 0
	var delta:=Vector2i(shift.round())
	var key:=Vector4i(dx,by,delta.x,delta.y)
	if recovery_key!=key:
		if recovery_pixels==null or recovery_pixels.get_width()!=n:
			recovery_pixels=Image.create(n,n,false,Image.FORMAT_RGBA8)
			recovery_texture=null
		var top:=242 if point else roundi(pin.y*n)
		var end:=308 if point else 154
		recovery_pixels.fill(Color.TRANSPARENT)
		recovery_pixels.blit_rect(recovery_art,Rect2i(dx,by,n,top),delta)
		for y in range(top+delta.y,end):
			var weight:=float(end-y)/(end-top-delta.y)
			var offset:=Vector2i((Vector2(delta)*weight).round())
			recovery_pixels.blit_rect(recovery_art,Rect2i(dx,by+y-offset.y,n,1),Vector2i(offset.x,y))
		recovery_pixels.blit_rect(recovery_art,Rect2i(dx,by+end,n,n-end),Vector2i(0,end))
		if recovery_texture==null:recovery_texture=ImageTexture.create_from_image(recovery_pixels)
		else:recovery_texture.update(recovery_pixels)
		recovery_key=key
	body.texture=recovery_texture
	return pin+Vector2(delta)/float(n)

var cast_prev:=Vector2.ZERO
var cast_tick:=-1
var cast_face:=0
var cast_prev_kind:=-1
var cast_delta:=Vector2.ZERO

# Shared bridge for switching gait or braking. Cache the nine 256px
# walk/run/idle cels once at load, never read the GPU during movement.
var gait_source:Array[Image]=[]
var gait_pixels:Image
var gait_bridge:ImageTexture
var gait_stamp:=Vector3i(-1,0,0)
var empowered_source:Array[Image]=[]

func prepare_gait()->void:
	if hero_cels.size()<9 or not gait_source.is_empty():return
	var sheet:=hero_cels[0].atlas.get_image()
	if sheet==null or sheet.get_size()!=Vector2i(1024,1024):return
	if sheet.is_compressed() and sheet.decompress()!=OK:return
	if sheet.get_format()!=Image.FORMAT_RGBA8:return
	for index in 9:
		if index==8 and not planted_cels.is_empty():
			gait_source.append(planted_cels[0].get_image())
		else:
			gait_source.append(sheet.get_region(Rect2i(hero_cels[index].region)))
	gait_pixels=Image.create(256,256,false,Image.FORMAT_RGBA8)

func bridge_gait(pin:Vector2)->Vector2:
	var i:=shown_pose
	if i<0 or i>=gait_source.size():return pin
	var pose:=planted_cels[0] if i==8 and not planted_cels.is_empty() else hero_cels[i]
	var hot:=body.texture!=pose
	if hot and (not body.texture is AtlasTexture or (body.texture as AtlasTexture).atlas.resource_path.get_file() not in ["hero_rage.png","hero_planted.png"]):return pin
	var drift:=Vector2i(cast_delta.round())
	if drift.length_squared()<9:return pin
	if hot and empowered_source.is_empty():
		var sheet:Image=(raging_texture(hero_cels[0]) as AtlasTexture).atlas.get_image()
		if sheet==null:return pin
		if sheet.is_compressed() and sheet.decompress()!=OK:return pin
		for j in 8:empowered_source.append(sheet.get_region(Rect2i(hero_cels[j].region)))
		empowered_source.append(planted_cels[1].get_image() if planted_cels.size()>1 else gait_source[8])
	var stamp:=Vector3i(i+9*int(hot),drift.x,drift.y)
	if gait_stamp!=stamp:
		var src:=empowered_source[i] if hot else gait_source[i]
		# Translate the crown rigidly. Let only the shirt relax toward
		# the fixed waist; keep all rows from 154 down bit-identical.
		var crease:=clampi(roundi(pin.y*256.)+drift.y,1,153)
		gait_pixels.fill(Color.TRANSPARENT)
		gait_pixels.blit_rect(src,Rect2i(0,154,256,102),Vector2i(0,154))
		gait_pixels.blit_rect(src,Rect2i(0,0,256,crease-drift.y),drift)
		for y in range(crease,154):
			var offset:=Vector2i((Vector2(drift)*float(154-y)/float(154-crease)).round())
			gait_pixels.blit_rect(src,Rect2i(0,y-offset.y,256,1),Vector2i(offset.x,y))
		if gait_bridge==null:gait_bridge=ImageTexture.create_from_image(gait_pixels)
		else:gait_bridge.update(gait_pixels)
		gait_stamp=stamp
	body.texture=gait_bridge
	return pin+Vector2(drift)/256.

func cast_settle(hero:Dictionary,frame:int,dir:int,tick:int,pin:Vector2,walking_reload:bool,buffered_link:bool=false,stride_cast:bool=false)->Vector2:
	var name_id:String=str(hero.get("skill_pose",{}).get("name","")) if frame>=0 else ""
	var c:=frame%SKILL_CELS
	var plain:=name_id=="" and flight_vis_frame<0
	var cast:=name_id in ["rope","crossbow"]
	var gliding:=flight_vis_frame>=0 and name_id==""
	var valid:bool=hero.get("state","idle") in ["idle","start","walk","run","land","takeoff","rise","fall"] and (plain or cast or gliding or stride_cast)
	var kind:=-1 if not valid else (1 if cast else (2 if gliding else (3 if stride_cast else 0)))
	# Seed the recoil collar for release; never filter the actual hit.
	if hero.get("state","idle")=="hurt":kind=0
	# The low guard on a single moving cut ends in the same pose as
	# landing. Seed the following walk from it; never ease an active hit.
	if plain and shown_swing>0 and shown_pose==9 and int(hero.get("attack",0))==1:kind=0
	var raw:=pin*256.
	var angled:=int(hero.get("bow_variant",-1))>=0
	var entry:=cast and c<=2 and not angled
	if tick!=cast_tick or kind!=cast_prev_kind or dir!=cast_face:
		var dt:=tick-cast_tick
		var passable:=dt>0 and dt<=3 and dir==cast_face and kind>=0 and cast_prev_kind>=0
		var changed:=kind!=cast_prev_kind
		var easing:=not cast_delta.is_zero_approx()
		# Large walk/run and run/idle posture changes need the same
		# collar settle. Preserve natural gait bob and all skill rows.
		if plain and cast_prev_kind==0 and not easing and not hero.has("skill_pose"):
			changed=cast_prev.distance_squared_to(raw)>18.*18.
		cast_delta=Vector2.ZERO
		if valid and passable and (plain or entry or stride_cast or gliding) and (changed or easing):
			var gap:=cast_prev-raw
			if plain and kind==0 and cast_prev_kind==1 and shown_pose==8 and gap.length()<20.:
				# A high reload collar must not stretch idle on the first held frame.
				cast_delta=Vector2.ZERO
			elif changed and gap.length()>13.:
				cast_delta=gap*.64
			elif easing:
				cast_delta=gap.move_toward(Vector2.ZERO,10.*dt)
			cast_delta=cast_delta.clamp(Vector2(-17,-20),Vector2(19,17))
		cast_prev=raw+cast_delta
		cast_tick=tick;cast_prev_kind=kind;cast_face=dir
	# Keep the shoulders and cloth together for the first few moving
	# casts. The game hand socket, projectile and actual stride never ease.
	if stride_cast or walking_reload:return pin
	if plain and hero.get("state","idle") in ["idle","walk","start","run"]:
		return bridge_gait(pin)
	if not plain or shown_swing==0 or shown_pose not in [DRAW_MID,THRUST_HIT,THRUST_LOW]:
		cast_prev=raw
		return pin
	var tex:=body.texture as AtlasTexture
	if tex==null:return pin
	# The first sword draw is painted upright. Carry the leaning stride
	# through those two cells instead of standing tall for 2/60 s.
	# Use the attack clock (not render deltas) so pauses and dropped
	# frames do not change the path. The grip, blade and soles stay put.
	var carry:=Vector2.ZERO
	if plain and shown_pose==DRAW_MID and shown_swing==1:
		var age:=Fence.length(1)-int(hero.get("attack",0))
		if age>=2 and age<Fence.first(1)-1:
			if incoming_pose in [4,5,6,7,9,10,11]:
				carry=Vector2(15.,16.) if age==2 else Vector2(18.,18.)
			else:
				carry=Vector2(3.,3.) if age==2 else Vector2(11.,11.)
		elif age==Fence.length(1)-2:
			carry=Vector2(14.,15.) if absf(float(hero.get("vx",0.)))>.1 else Vector2(10.,10.)
	# During thrust recovery the extended stance, half-retracted stance
	# and low guard are three separate paintings. Let the torso travel
	# back between those keys while the soles stay at the original pivot.
	var point_return:=false
	if plain and shown_swing==3:
		var release:=Fence.length(3)-int(hero.get("attack",0))-Fence.first(3)
		if shown_pose==THRUST_HIT and tex.region.size.x==POINT_CELL and release>=7 and release<=10:
			point_return=true
			carry=Vector2(20.,5.)+Vector2(-11.,-2.)*float(release-7)
		elif shown_pose==THRUST_LOW and release>=11:
			carry=Vector2(13.,8.) if release==11 else Vector2(10.,6.)
		elif shown_pose==DRAW_MID and release>=14 and buffered_link:
			carry=Vector2(3.,4.)*clampf(float(release-14),0.,3.)
	if carry.is_zero_approx():return pin
	return carry_recovery(pin,carry,point_return,bool(hero.get("rage_blade",false)))

func paint(hero:Dictionary,mobs:Array,tick:int,buffered_link:bool=false,combat_time:int=-1)->void:
	if not is_instance_valid(body):setup()
	contacts.advance(tick)
	var p:=Vector2(float(hero.get("x",0)),float(hero.get("y",0)))
	var vx:=float(hero.get("vx",0))
	var speed:=clampf(absf(vx)/1.95,0.,1.)
	var d:=1 if float(hero.get("face",1))>=0 else -1
	var st:=str(hero.get("state","idle"))
	var phase:=maxi(0,int(hero.get("phase",0)))
	var ground:=bool(hero.get("ground",true))
	var quiet_flight:=bool(hero.get("wing_relaxed",false)) and not ground and st not in ["attack","dead","hurt"]
	var tick_reset:=tick<last_tick
	var fresh:=tick!=last_tick
	var elapsed:=clampi(tick-last_tick,1,5) if fresh else 0
	var cam:=get_viewport().get_camera_3d()
	var orientation:=cam.global_basis.orthonormalized() if cam!=null else Basis.IDENTITY
	var travel:=float(hero.get("gait",gait_at+absf(vx)*elapsed))
	if fresh:
		if tick<last_tick or travel<gait_at:
			last_step=-1
			for bit in dust:bit.age=100
		gait_at=travel
		var step_id:=floori(travel/26.)
		if ground and speed>.68 and step_id!=last_step:
			show_dust(p,d);last_step=step_id
		if st=="land" and last_state!="land":
			show_dust(p,d);show_dust(p,-d,2.)
		last_tick=tick;last_state=st
	var cel:=8
	var chain_idx:=-1
	var pelvis:=p
	var swing:=int(hero.get("swing",1))
	var attack_age:=maxi(0,Fence.length(swing)-int(hero.get("attack",0))) if hero.has("swing") else phase
	var swing_first:=Fence.first(swing)
	var pose:int=8
	var lean:=0.
	var flow_swing:=swing if st=="attack" else 0
	if flow_swing!=shown_swing or tick_reset:
		var from_stride:=flow_swing==1 and shown_pose>=0 and shown_pose<=11
		incoming_pose=shown_pose if (flow_swing>1 or from_stride) and not tick_reset else -1
		incoming_lean=shown_lean if incoming_pose>=0 else 0.
		relay_armed=false
		shown_swing=flow_swing
	if not buffered_link:
		relay_armed=false
	elif flow_swing>0 and flow_swing<3 and attack_age<=swing_first+5:
		relay_armed=true
	match st:
		"walk","start","run":
			var fast:=bool(hero.get("stride_run",st=="run"))
			var stride:=float(hero.get("stride",travel/(13. if fast else 8.5)))
			cel=(4 if fast else 0)+posmod(floori(stride),4)
			# Stay compressed until the next foot crossing, rather than
			# flashing a full walking stride for one tick after landing.
			if st=="run" and not fast and shown_pose==9:cel=9
		"takeoff","land":cel=9
		"rise":cel=10
		"fall":cel=11
		"attack":
			var guard:=8 if ground else (10 if float(hero.get("vy",0.0))<0. else 11)
			if ground and (buffered_link if swing==3 else absf(vx)>.1):guard=9
			pose=attack_pose(swing,attack_age,swing_first,guard)
			if pose>=100 and chain_cels.size()==6:chain_idx=pose-100
			elif pose<hero_cels.size():cel=pose
			lean=weight_lean(swing,attack_age,swing_first,pose)
		"hurt","dead":cel=15
	# Preserve the planted low carry across the six-tick repeat cooldown.
	if st in ["idle","start","walk","run"] and hero.get("repeat_guard",false) and buffered_link:cel=9
	if tick_reset:
		quiet_flight_lean=0.
		airborne_age=0
		flight_mix=Vector2.ZERO
	flight_vis_frame=-1
	if bool(hero.get("wing_relaxed",false)) and not ground:
		if fresh:
			airborne_age+=elapsed
			var weight:=smoothstep(.23,1.65,absf(vx))*smoothstep(11.,24.,float(airborne_age))
			var descent:=smoothstep(.12,1.65,float(hero.get("vy",0.)))
			if bool(hero.get("wing_folding",false)):descent=maxf(descent,.72)
			var follow:=1.-pow(.82,float(elapsed))
			flight_mix=flight_mix.lerp(Vector2(weight,descent),follow)
			quiet_flight_lean=lerpf(quiet_flight_lean,clampf(-vx*.007,-.018,.018),follow)
		if quiet_flight:
			cel=8 # deterministic fallback before a texture has imported
			if airborne_age<FlightArt.LAUNCH_TICKS:
				flight_vis_frame=clampi(roundi(float(maxi(0,airborne_age-1))*float(FlightArt.ENTRY-1)/float(FlightArt.LAUNCH_TICKS-2)),0,FlightArt.ENTRY-1)
			else:
				var steps:=FlightArt.BLEND-1
				flight_vis_frame=FlightArt.ENTRY+clampi(roundi(flight_mix.y*steps),0,steps)*FlightArt.BLEND+clampi(roundi(flight_mix.x*steps),0,steps)
	elif fresh:
		airborne_age=0
		flight_mix=Vector2.ZERO
		quiet_flight_lean=0.
	shown_pose=pose if st=="attack" else cel
	shown_lean=lean
	var body_anchor:=HERO_ANCHOR
	var sheet_span:=256.0
	var pin:Vector2=CAPE_PINS[cel]/PIN_CELL
	var on_floor:=ground or bool(hero.get("collapse_grounded",false))
	var fall_pose:=st=="dead" and not on_floor and hero.has("collapse_drop")
	var down_age:=phase
	if fall_pose:
		# Advance only the artwork, not the hitbox, checkpoint or result timer.
		# No floor over a pit: fall out of view instead of landing on the rescue sensor.
		var drop:=float(hero.collapse_drop)
		var descent:=.234*float(phase)*float(phase)
		pelvis.y+=minf(descent,drop if drop>=0. else 300.)
		on_floor=drop>=0. and descent>=drop
		if on_floor:down_age=phase-maxi(0,ceili(sqrt(drop/.234))-5)
	var collapse:=st=="dead" and on_floor and down_age>=5 and collapse_cels.size()==2
	# The authored fall goes forward onto a knee at tick five. Do
	# not start the old backwards tumble before that forward cut.
	var fall_turn:=0.
	var fall_lift:=0.
	if st=="dead" and not collapse and not fall_pose:
		if collapse_cels.size()==2 and on_floor:
			fall_turn=-d*deg_to_rad(11.)*smoothstep(1.,4.,float(phase))
			fall_lift=absf(sin(fall_turn))*7.4 # pivot on the lead foot
		else:
			var q:=smoothstep(0.,24.,float(phase))
			fall_turn=d*PI*.5*q
			fall_lift=2.4*q
	if collapse:
		var j:=int(down_age>=14)
		body_anchor=COMBO_FOOT;sheet_span=320.
		pin=COLLAPSE_PINS[j]/sheet_span
		if body.texture!=collapse_cels[j]:applied(body,collapse_cels[j],body_anchor,34.*320./256.,.76)
	elif chain_idx>=0:
		body_anchor=COMBO_FOOT;sheet_span=320.
		pin=COMBO_PINS[chain_idx]/sheet_span
		if body.texture!=chain_cels[chain_idx]:applied(body,chain_cels[chain_idx],body_anchor,34.*320./256.,.76)
	elif pose==DRAW_MID and st=="attack" and draw_cel!=null:
		pin=DRAW_PIN
		if body.texture!=draw_cel:applied(body,draw_cel,HERO_ANCHOR,34.,.76)
	elif pose==THRUST_HIT and st=="attack" and swing==3 and point_cels.size()==2:
		var j:=1 if attack_age>=swing_first+2 and attack_age<swing_first+7 else 0
		var point:=point_cels[j]
		body_anchor=POINT_FEET[j]/POINT_CELL
		sheet_span=POINT_CELL
		pin=POINT_PINS[j]/POINT_CELL
		if body.texture!=point:applied(body,point,body_anchor,34.*POINT_CELL/256.,.76)
		if fresh and ground and attack_age==swing_first+2:
			show_dust(p-Vector2(d*5.,0.),d)
	elif not hero_cels.is_empty():
		var painting:=hero_cels[cel]
		if cel==8 and not planted_cels.is_empty():
			painting=planted_cels[int(bool(hero.get("rage_blade",false)))]
			pin=Vector2(111,84)/256.
		if body.texture!=painting:applied(body,painting,HERO_ANCHOR,34.,.76)
	if flight_vis_frame>=0:
		var airborne:=flight_texture(flight_vis_frame)
		if airborne!=null:
			pin=FlightArt.PINS[flight_vis_frame]/256.
			if body.texture!=airborne:applied(body,airborne,HERO_ANCHOR,34.,.76)
	var skill_frame:=skill_active_frame(hero)
	if skill_frame>=0 and st=="attack" and str(hero.skill_pose.name)=="rage":skill_frame=-1
	if st in ["hurt","dead"]:skill_frame=-1
	if skill_frame>=0 and st in ["idle","start","walk","run","takeoff","rise","fall","land"]:
		# Formal skill rows begin/end with a copy of idle. Keep locomotion
		# through those placeholder cels, especially between run and cast.
		var skill_name:=str(hero.skill_pose.name)
		var bookend:=skill_frame%SKILL_CELS in [0,SKILL_CELS-1]
		if bookend and int(hero.get("bow_variant",-1))<0 and skill_name in ["fireball","shield","crossbow","rope","rewind","roll"]:
			skill_frame=-1
	var skill_cel:=skill_frame%SKILL_CELS
	var walking:=ground and st in ["start","walk","run"] and skill_cel>0 and skill_cel<27
	var reloading:=walking and cel<8 and skill_cel>=16 and str(hero.skill_pose.name)=="crossbow" and not hero.has("bow_variant")
	if skill_frame>=0 and st!="dead" and st!="hurt":
		body_anchor=HERO_ANCHOR;sheet_span=256.;pin=Vector2(111,90)/256.
		var skill_tex:=lab_pose_cel(floori(float(skill_frame) / SKILL_CELS),skill_frame % SKILL_CELS)
		var bow_sample:=int(hero.get("bow_variant",-1))
		var art_pin:=SkillPose.socket("pins",skill_frame)
		if bow_sample>=0 and str(hero.skill_pose.name)=="crossbow":
			var angled:=bow_cel(bow_sample)
			if angled!=null:
				skill_tex=angled
				art_pin=SkillPose.bow_socket("pins",bow_sample)
		if art_pin!=Vector2.ZERO:pin=art_pin/256.
		var key:=str(hero.skill_pose.name)
		if key=="rage" and (skill_cel<=3 or skill_cel>=25):pin=Vector2(111,84)/256.
		if key=="crossbow" and bow_sample<0 and skill_cel>0 and skill_cel<27:
			pin.y+=(4.+2.*smoothstep(15.,18.,skill_cel)+smoothstep(23.,26.,skill_cel))/256.
		if skill_tex==null:skill_tex=hero_cels[cel]
		if bool(hero.get("rage_blade",false)):skill_tex=hot_motion(skill_frame,skill_tex)
		if body.texture!=skill_tex:applied(body,skill_tex,body_anchor,34.,.76)
	if bool(hero.get("rage_blade",false)) and body.texture!=null:body.texture=raging_texture(body.texture)
	place(body,pelvis,.024,d,body_anchor)
	if skill_frame>=0 and st!="dead" and st!="hurt":
		body.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	elif st=="dead" and not collapse and not fall_pose:
		var mirror_corr:=((HERO_ANCHOR.x*2.-1.)*body.texture.get_width()*body.pixel_size) if d<0 and body.texture!=null else 0.
		body.billboard=BaseMaterial3D.BILLBOARD_DISABLED
		body.basis=orientation*Basis(Vector3.BACK,fall_turn)
		# Rotate the facing adjustment too, around the authored physical soles.
		body.position=Vector3(pelvis.x*UNIT,-pelvis.y*UNIT,.024)+body.basis*Vector3(mirror_corr,fall_lift*UNIT,0.)
	elif quiet_flight:
		body.billboard=BaseMaterial3D.BILLBOARD_DISABLED
		body.basis=orientation*Basis(Vector3.BACK,quiet_flight_lean)
		if d<0:
			var mc:float=(body_anchor.x*2.0-1.)*body.texture.get_width()*body.pixel_size
			body.position=Vector3(pelvis.x*UNIT,-pelvis.y*UNIT,.024)+body.basis*Vector3(mc,0.,0.)
	elif st=="attack":
		# Blend body tilt through the authored windup, strike and follow-through.
		body.billboard=BaseMaterial3D.BILLBOARD_DISABLED
		body.basis=orientation*Basis(Vector3.BACK,d*lean)
		if d<0:
			var mc:float=(body_anchor.x*2.0-1.)*body.texture.get_width()*body.pixel_size
			body.position=Vector3(pelvis.x*UNIT,-pelvis.y*UNIT,.024)+body.basis*Vector3(mc,0.,0.)
	else:body.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	var iframe:=int(hero.get("iframe",0))
	body.modulate=Color(1,1,1,.72 if iframe>0 and posmod(iframe,8)<4 and st!="dead" else 1.)
	if st=="hurt" and iframe>=52:
		var light:=1.17+.20*float(iframe-52)/3.
		body.modulate=Color(light,light,light,1.)
	if body.material_override!=null:body.material_override=null
	var throwing:=walking and cel<8 and str(hero.skill_pose.name)=="fireball"
	var guarding:=walking and cel<8 and str(hero.skill_pose.name)=="shield"
	pin=cast_settle(hero,skill_frame,d,tick,pin,reloading,buffered_link,guarding or throwing)
	if guarding or reloading or throwing:
		pin=paint_stride(str(hero.skill_pose.name),skill_cel,cel,pin)
		cast_prev=pin*256.
	if skill_cel>0 and skill_cel<SKILL_CELS-1 and st not in ["hurt","dead"] and hero.skill_pose.name=="rewind":
		# The recoil shirt follows the corrected neck, not the original art.
		# Keep only the cloth mount tucked inside its painted back seam.
		pin=REWIND_MOUNTS[skill_cel]/256.
	var h:=34.0/.76*(sheet_span/256.)
	var shoulder:=Vector2((pin.x-body_anchor.x)*h*d,(body_anchor.y-pin.y)*h)
	var lift:=0.
	if quiet_flight:
		shoulder=shoulder.rotated(quiet_flight_lean)
	elif st=="attack" and skill_frame<0:
		shoulder=shoulder.rotated(d*lean)
	elif st=="dead" and not collapse and not fall_pose:
		shoulder=shoulder.rotated(fall_turn)
		lift=fall_lift
	var tuck:=0.
	if skill_frame>=0 and st not in ["dead","hurt"] and str(hero.skill_pose.name)=="roll":
		var roll_q:=float(hero.skill_pose.progress)
		tuck=smoothstep(.08,.33,roll_q)*(1.-smoothstep(.78,.98,roll_q))
	var cape_on_floor:=on_floor or collapse
	var limit:=maxf(.25,shoulder.y+lift-.30) if cape_on_floor else INF
	var cape_vx:=clampf(vx,-1.15,1.15) if quiet_flight else vx
	var aimed:=int(hero.get("bow_variant",-1))
	var seated:=skill_frame>=0 and st not in ["dead","hurt"] and BowStance.active(aimed)
	var drape:float=BowStance.pose(aimed).drape if seated else 0.
	cape_rig.paint(pelvis,cape_vx,d,"idle" if quiet_flight else st,phase,on_floor,tick,limit,tuck,collapse,drape)
	var base:=Vector3(pelvis.x*UNIT,-pelvis.y*UNIT,.012)+orientation*Vector3(shoulder.x*UNIT,(shoulder.y+lift)*UNIT,0.)
	cape.basis=orientation;cape.position=base
	cape.visible=cape_rig.texture!=null
	cape_rig.mat.albedo_color=Color(1.0,.92,.90,body.modulate.a)
	trail.visible=cape.visible and speed>.83 and st!="dead" and tuck<.2 and not quiet_flight
	if trail.visible:
		trail.basis=orientation
		trail.position=base+Vector3(-d*3.5*UNIT,-.2*UNIT,-.003)
	arc.visible=(skill_frame<0 and st=="attack" and Fence.reach(swing,attack_age)>0.)
	if arc.visible:
		var sf:=clampi(attack_age-swing_first,0,5)
		arc.scale=Vector3.ONE
		arc.pixel_size=ARC_PIXEL
		var tile_dim:=Vector2(POINT_TRAIL_DIM) if swing==3 else Vector2(TRAIL_DIM)
		arc.offset=Vector2(tile_dim.x*.5-TRAIL_FOOT.x,TRAIL_FOOT.y-tile_dim.y*.5)
		arc.texture=chain_trails[(clampi(swing,1,3)-1)*6+sf]
		arc.modulate=Color(1,1,1,1. if sf<4 else .68)
		place(arc,pelvis,.040,d,TRAIL_FOOT/tile_dim)
	arena_tick=tick
	var foes=arena if arena!=null else Roster
	var used:=0
	if not husk_cels.is_empty():
		for m in mobs:
			var flying:bool=m.get("kind","")==STORM_BAT.ID
			var hunter:bool=m.get("kind","")==Pursuer.ID
			var dead:bool=float(m.get("hp",0.0))<=0.
			var fade:=int(m.get("death_age",0))
			if dead and (not hunter or fade>=Pursuer.DEFEAT) and not foes.fading(m):continue
			var at:=Vector2(float(m.get("x",0)),float(m.get("y",0)))
			if absf(at.x-p.x)>325. or absf(at.y-p.y)>215.:continue
			if used>=husk_nodes.size():
				husk_nodes.append(sprite("Unfaced_%d"%used,1))
				var tell:=sprite("EnemyCue_%d"%used,4)
				tell.shaded=false
				omen_nodes.append(tell)
			var e:=husk_nodes[used]
			var cue:=omen_nodes[used]
			used+=1
			if foes.paint_member(self,e,cue,m,at):
				# Match the pursuit guard's amber response. Keep the active
				# attack cel, including the caller's whole casting sequence.
				if e.visible and not dead and Guard.active(m,tick if combat_time<0 else combat_time):
					var glow:=clampf(float(m.get("flash",0))/9.,0.,1.)
					e.modulate=Color(1.22,1.06,.78).lerp(Color(1.53,1.23,.89),glow)
				continue
			var dash:=absf(float(m.get("vx",0)))>.90
			var stride:=posmod(int(m.get("phase",tick))/(4 if dash else 6),6)
			var flash:=int(m.get("flash",0))
			var mode:=str(m.get("mode","patrol"))
			if flying:
				paint_storm_bat(e,cue,m,at,mode,flash)
				continue
			if hunter and pursuer_cels.is_empty():
				pursuer_cels=atlas_cells(source(PURSUER_FILE),Vector2i(4,4))
				if not pursuer_cels.is_empty():pursuer_flash=bright_flash(pursuer_cels[8])
			if hunter and not pursuer_cels.is_empty():
				var now:=tick if combat_time<0 else combat_time
				var armored:bool=not dead and Guard.active(m,now)
				var k:=12 if dead else Pursuer.cel(m)
				var white_flash:=mode=="stagger" and flash>3 and not dead and not armored
				var tex:Texture2D=pursuer_flash if white_flash else pursuer_cels[k]
				if tex!=e.texture:applied(e,tex,PURSUER_ANCHOR,44.0,.76)
				e.visible=true
				if armored:
					# Retain the moving cel on an armored hit instead of swapping to the flinch silhouette.
					var amount:=clampf(float(flash)/9.,0.,1.)
					e.modulate=Color(1.22,1.06,.78).lerp(Color(1.53,1.23,.89),amount)
				else:
					e.modulate=Color(1.68,1.54,1.29) if white_flash else Color(1,1,1,1.-smoothstep(5.,float(Pursuer.DEFEAT),float(fade)) if dead else 1.)
				var who:=1 if float(m.get("face",1))>=0. else -1
				e.scale=Vector3.ONE
				place(e,at,.020,who,PURSUER_ANCHOR)
				var age_h:=int(m.get("age",0))
				var tell_h:bool=not dead and mode=="windup"
				var swing_h:bool=not dead and mode=="strike" and age_h in range(2,7)
				cue.visible=tell_h or swing_h
				if tell_h:
					cue.texture=omen
					cue.pixel_size=UNIT*.19;cue.offset=Vector2.ZERO
					cue.modulate=Color(1.0,.82,.54,.70+.22*sin(age_h*.55))
					cue.scale=Vector3.ONE*(.90+float(age_h)*.008)
					place(cue,at-Vector2(0.,43.),.052,1,Vector2(.5,.5))
				elif swing_h:
					cue.texture=arcs[clampi(age_h/2,0,3)]
					cue.pixel_size=ARC_PIXEL
					cue.offset=Vector2(ARC_DIM.x*.5-ARC_FOOT.x,ARC_FOOT.y-ARC_DIM.y*.5)
					cue.modulate=Color(1.0,.86,.71,.76-float(age_h)*.077)
					cue.scale=Vector3(1.03,.79,1.0)
					place(cue,at+Vector2(2.*who,-1.),.050,who,ARC_FOOT/ARC_DIM)
				continue
			var open:bool=mode=="recover" and bool(m.get("exposed",false)) and int(m.get("age",0))<19
			var impact_kind:=str(m.get("impact",""))
			var age:=int(m.get("age",0))
			var white_flash:=mode=="stagger" and flash>3
			var idx:=7 if mode in ["stagger","recover"] else (6 if mode in ["windup","strike"] else stride)
			var t:Texture2D=flash_cel if white_flash else husk_cels[idx]
			if t!=e.texture:applied(e,t,HUSK_ANCHOR,33.5,.75)
			e.visible=true
			e.modulate=Color(2.,2.,2.,1.) if white_flash else Color.WHITE
			if white_flash and impact_kind=="counter":e.modulate=Color(2.,1.54,1.03)
			elif white_flash and impact_kind=="interrupt":e.modulate=Color(1.30,1.66,2.)
			if mode=="windup":
				e.modulate=Color(1.+.7*float(age)/24.,.84,.80)
			elif mode=="recover":
				e.modulate=Color(1.15,1.00,.75) if open else Color(.88,.95,1.03)
			var squash:float=[1.0,.995,1.010,1.0,.98,.99][stride]
			if mode=="stagger" and flash>0:squash=clampf(.941+(9.-flash)*.012,.939,1.02)
			place(e,at,.020,1 if float(m.get("face",1))>=0 else -1,HUSK_ANCHOR)
			e.scale=Vector3(1./squash,squash,1)
			var f:=int(m.get("face",1))
			cue.visible=mode in ["windup","strike"] or open
			if cue.visible and (mode=="windup" or open):
				cue.texture=opening_mark if open else omen;cue.pixel_size=UNIT*(.18 if open else .21);cue.offset=Vector2.ZERO
				cue.modulate=Color(1,1,1, .88 if open else .72+.28*sin(age*.45))
				cue.scale=Vector3.ONE*(1.+.22*float(age)/24.)
				place(cue,at-Vector2(0.,39.),.052,1,Vector2(.5,.5))
			elif cue.visible:
				cue.texture=arcs[clampi(age/2,0,3)];cue.pixel_size=ARC_PIXEL
				cue.offset=Vector2(ARC_DIM.x*.5-ARC_FOOT.x,ARC_FOOT.y-ARC_DIM.y*.5)
				cue.modulate=Color(1.,.38,.28,.94-float(age)*.075)
				cue.scale=Vector3(.90,.72,1.)
				place(cue,at,.050,f,ARC_FOOT/ARC_DIM)
	for j in range(used,husk_nodes.size()):
		husk_nodes[j].visible=false
		omen_nodes[j].visible=false
	for j in dust.size():
		var bit:=dust[j];var sp:=dust_nodes[j]
		if bit.age>16:sp.visible=false;continue
		if fresh:
			bit.age+=elapsed;bit.x+=bit.vx*elapsed;bit.y+=bit.vy*elapsed;bit.vy*=.86
		sp.visible=true
		var k:=float(bit.age)/17.
		sp.position=Vector3(bit.x*UNIT,-bit.y*UNIT,.016)
		sp.modulate=Color(1,1,1,clampf(.72*(1.-k),0.,1.))
		sp.scale=Vector3(1.+1.4*k,1.+.72*k,1.)
