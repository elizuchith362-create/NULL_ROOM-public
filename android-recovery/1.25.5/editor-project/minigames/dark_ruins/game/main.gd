extends Node
signal dark_ruins_result(result: String, level: int)
signal return_to_room
const Loading=preload("res://native_loading.gd")
const WATCHER_MAP=preload("res://minigames/dark_ruins/game/map_watcher.gd")
const IRON=preload("res://minigames/dark_ruins/game/iron_oath.gd")
const WATCH_ROUTE=preload("res://minigames/dark_ruins/game/watcher_route.gd")
var watcher:IRON
var watcher_route:WATCH_ROUTE=WATCH_ROUTE.new()
const STORM_MAP=preload("res://minigames/dark_ruins/game/map_storm.gd")
const WIND_MAP=preload("res://minigames/dark_ruins/game/map_wind.gd")
const ASH_MAP=preload("res://minigames/dark_ruins/game/map_ash.gd")
const DEEP_MAP=preload("res://minigames/dark_ruins/game/map_deep.gd")
const MAP=preload("res://minigames/dark_ruins/game/map.gd")
const RUN=preload("res://minigames/dark_ruins/game/run.gd")
const HUD=preload("res://minigames/dark_ruins/game/hud.gd")
const SCORE=preload("res://minigames/dark_ruins/game/music_director.gd")
const SOUND=preload("res://minigames/dark_ruins/game/sound.gd")
# Immutable PCM rendered by Sound.make itself, with the same loop points.
# The players, running state and gain still belong to this launch only.
class EntrySound extends SOUND:
	const BED := "res://minigames/dark_ruins/audio/entry_bed.res"

	func make(setup: Array, key: String) -> AudioStreamWAV:
		if key == "bed" and setup == [8.0, 55.0, 1.0, 0.0] and ResourceLoader.exists(BED):
			var prepared := load(BED) as AudioStreamWAV
			if prepared != null: return prepared
		return super.make(setup, key)

const STONE_FOLEY=preload("res://minigames/dark_ruins/game/stone_foley.gd")
const FENCE=preload("res://minigames/dark_ruins/game/fencing.gd")
const PURSUER=preload("res://minigames/dark_ruins/game/blade_pursuer.gd")
# Remove this preload and its guarded entry in a non-QA build.
const PRACTICE=preload("res://minigames/dark_ruins/game/practice_console.gd")
var practice:PRACTICE
var practice_live:=false
var practice_in_progress:=false
var practice_restore:Dictionary={}
var practice_save_enabled:=false
var practice_point:=100
var practice_invincible:=false
var practice_speed:=1.
var practice_budget:=0.
var practice_skill:=""
var practice_chapters:Dictionary={}
const NativeStore := preload("res://native_persistence.gd")
var authored:=preload("res://minigames/dark_ruins/game/story_runtime.gd").new()
const NATIVE_SAVE = NativeStore.SAVE
const SLOT = NativeStore.SLOT
const SCALE:=0.035
const MAGIC=preload("res://minigames/dark_ruins/game/campaign_magic.gd")
const MAGIC_FX=preload("res://minigames/dark_ruins/game/skill_lab_overlay.gd")
const MAGIC_GEAR=preload("res://minigames/dark_ruins/game/pilgrim_guard.gd")
var magic_fx:Control
var magic_gear:Node3D
var run=RUN.new()
var patrol:=RUN.Roster.new()
var map:Dictionary
var world:Node3D
var scenics:Node3D
var waystones
var actors:Node3D
var stun_halo:=preload("res://minigames/dark_ruins/game/stun_halo.gd").new()
var eye:Camera3D
var hud:Control
var sfx:Node
var music:SCORE
var keys:Dictionary={}
var taps:Dictionary={}
var active:=true
var manual:=false
var chapter_loading:=false
# Only settled, ordinary pause frames may skip the expensive world paint.
var _paused_visual_key:Array=[]
var _paused_visual_age:=0.0
var _paused_visual_frames:=0
var _owns_android_back:=false
var _original_quit_on_back:=true
var controls:Dictionary={}
var saved:Dictionary={}
# A selected chapter uses a scratch slot for deaths, dialogue and skill stock.
# Only the next unfinished chapter can advance the original campaign.
var selected_chapter:=0
var selected_cleared:=false
var selection_promoted:=false
var campaign_snapshot:Dictionary={}
var lessons:=preload("res://minigames/dark_ruins/game/lesson_policy.gd").new()
var seen_section:=-1
var section_clock:=0
var notice:=0
var notice_healed:=false
var last_result:=""
# A completed native chapter is not handed to the room until the save is durable.
var win_save_pending:=false
var step_time:=0
var camx:=0.0
var camy:=0.0
const FOLLOW_TURN_DISTANCE:=7.0
const FOLLOW_GROUND_SLACK:=7.0
const FOLLOW_AIR_UP:=27.0
const FOLLOW_AIR_DOWN:=18.0
var follow_dir:=1.0
var follow_lead:=15.0
var follow_reverse:=0.0
var follow_sample_x:=0.0
var follow_ground_y:=0.0
const IMPACT_SETTLE:=.158
var contact_impulse:=Vector2.ZERO
var rendered_contact_offset:=Vector2.ZERO
var contact_age:=IMPACT_SETTLE
var callback:JavaScriptObject
var fx_snd:=true
var embedded:=false
# 0: normal, 1: room thought owns input, 2: only close is allowed.
var story_handoff:=0
var level_id:=1
var level2_room_ready:=false
var journey:Dictionary={"met":false,"ending":false,"slain":{}}
var conversation:Dictionary={}
var conversation_index:=0
var exit_ack:=false
var mage_sprite:Sprite3D
var mage_seal:MeshInstance3D
var mage_departure:=-1.0
var mage_departure_origin:=Vector3.ZERO
const MAGE_DEPARTURE_TIME:=.72
func _ready() -> void:
	if OS.has_feature("android"):
		_owns_android_back=true
		_original_quit_on_back=get_tree().quit_on_go_back
		get_tree().quit_on_go_back=false
	var viewport:=get_viewport()
	viewport.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.msaa_2d=Viewport.MSAA_DISABLED
	viewport.msaa_3d=Viewport.MSAA_DISABLED
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa=false
	map=MAP.new().build()
	run.setup(map)
	run.state="title"
	make_scene()
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud=HUD.new()
	hud.embedded=embedded
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)
	hud.command.connect(_player_command)
	practice=PRACTICE.new()
	practice.install(self,layer)
	hud.practice_console=practice
	sfx=SOUND.new() if OS.has_feature("web") else EntrySound.new()
	add_child(sfx)
	STONE_FOLEY.install(sfx)
	music=SCORE.new()
	add_child(music)
	load_save()
	sync_audio()
	if OS.has_feature("web"): connect_web()
	reset_camera()
	hud_view()
	visual(0.0)
	var perf_script = preload("res://diagnostics/nullroom_perf_probe.gd")
	if perf_script.enabled():
		var probe = perf_script.new()
		probe.scope_label = "DARK RUINS"
		add_child(probe)
	var args:=OS.get_cmdline_user_args()
	if args.has("--touch"): hud.touch=true
	if args.has("--preview"):
		command("start")
		manual=true
		var index:=args.find("--preview")
		if index+1<args.size():
			var coords:=args[index+1].split(",")
			if coords.size()>=2:
				run.p.x=float(coords[0]); run.p.y=float(coords[1]); run.p.lane=0
			if coords.size()>2:
				if coords[2]=="run":
					run.p.vx=RUN.SPEED; run.p.state="run"
				elif coords[2]=="attack":
					run.p.attack=8; run.p.state="attack"
			reset_camera()
func make_scene() -> void:
	world=Node3D.new()
	add_child(world)
	eye=Camera3D.new()
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.keep_aspect=Camera3D.KEEP_WIDTH
	eye.size=345*SCALE
	eye.near=0.12
	eye.far=105
	world.add_child(eye)
	world.add_child(stun_halo)
	eye.make_current()
	make_scenics()
	if ResourceLoader.exists("res://minigames/dark_ruins/game/sprites.gd"):
		actors=load("res://minigames/dark_ruins/game/sprites.gd").new()
		world.add_child(actors)
		if actors.has_method("setup"): actors.call("setup")
func _process(dt:float) -> void:
	update_music(dt)
	if authored.blocked:return
	if not _skip_settled_pause_visual(dt):
		visual(dt)
	hud_view()

func _skip_settled_pause_visual(dt:float) -> bool:
	# Never throttle active play, dialogue, death, story, manual QA or practice.
	if run.state!="pause" or not active or manual or practice_live or chapter_loading or _practice_modal() or not conversation.is_empty() or story_handoff!=0 or mage_departure>=0.0:
		_paused_visual_key.clear()
		_paused_visual_age=0.0
		_paused_visual_frames=0
		return false
	var key:Array=[level_id,run.clock,run.elapsed,run.p.x,run.p.y,run.p.face,get_viewport().get_visible_rect().size,get_window().size]
	if key!=_paused_visual_key:
		_paused_visual_key=key
		_paused_visual_age=0.0
		_paused_visual_frames=0
		return false
	_paused_visual_age+=maxf(0.0,dt)
	_paused_visual_frames+=1
	# Give camera smoothing, gate interpolation and other presentation ample settling time.
	return _paused_visual_age>=1.25 and _paused_visual_frames>=30

func visual(dt:float) -> void:
	if not eye: return
	# An opaque painting covers the title. Keep the level ready but skip its
	# meshes and per-frame forest/character updates until the first playable frame.
	var title:bool=run.state=="title"
	if world.visible==title:world.visible=not title
	if title:return
	advance_mage_departure(dt)
	var smoothing:=update_follow_camera(dt)
	rendered_contact_offset=impact_nudge(dt)
	var at:=Vector3((camx+rendered_contact_offset.x)*SCALE,-(camy+rendered_contact_offset.y)*SCALE,0)
	eye.position=at+Vector3(0,1.85,12.0)
	eye.look_at(at)
	var portrait:=get_viewport().get_visible_rect().size.aspect()<1.45
	eye.size=lerpf(eye.size,( (300.0 if portrait else 340.0)+8.0*absf(run.p.vx)/RUN.SPEED)*SCALE,smoothing)
	if actors:
		var pose:Dictionary=run.p
		if run.skills is MAGIC and run.skills.rope_lift!=0.:
			pose=run.p.duplicate()
			pose.y-=run.skills.rope_lift
		# Preview the next link while held without queuing a strike on release.
		actors.call("paint",pose,run.mobs,run.clock,run.attack_held or not run.follow.is_empty(),run.elapsed)
		run.foes.paint_extras(actors,run)
		actors.paint_coin_drops(run.coins.drops,float(run.p.x),int(run.p.lane),run.clock)
		if run.skills is MAGIC:
			magic_fx.queue_redraw()
			if run.skills.equipped=="shield":magic_gear.update_gear(run,run.skills,eye,actors.cape.position)
	if scenics:
		if level_id==6 and watcher!=null:
			scenics.paint_boss(watcher)
			scenics.paint_gates(watcher_route)
		if level_id==5:
			scenics.set("door_open",run.storm_door)
		if waystones:waystones.set_checkpoint(run.checkpoint)
		scenics.call("paint",camx,camy,run.clock,run.platforms,run.p.lane)
	stun_halo.paint(run,watcher,eye)
func campaign_slot()->Dictionary:
	return campaign_snapshot if selected_chapter!=0 else saved


func cleared_through()->int:
	return _slot_cleared(campaign_slot())


func _slot_cleared(slot:Dictionary)->int:
	if slot.has("cleared_through"):return clampi(int(slot.cleared_through),0,6)
	# Legacy "complete" usually describes the previous chapter, even after
	# playing the next one. Never infer a last-chapter victory from it alone.
	var current:=int(slot.get("level",1))
	if current>=5:return 4
	if current==4:return 3
	if current==3 or (current==2 and int(slot.get("cp",-1))>=7 and bool(slot.get("complete",false))):return 2
	if current==2 or (not slot.has("level") and bool(slot.get("complete",false))):return 1
	return 0


func pending_level()->int:
	# A deliberately written test jump is already a valid chapter, even
	# before the enclosing room has reloaded its mirror-event state.
	if embedded and not level2_room_ready and not _tester_slot(campaign_slot()):return 1
	return mini(6,cleared_through()+1)


func _tester_slot(slot:Dictionary)->bool:
	var chapter:Variant=slot.get("tester_chapter",0)
	return NativeStore.whole(chapter) and int(chapter) in [1,2,3,4,5,6] and int(chapter)==int(slot.get("level",0)) and mini(6,_slot_cleared(slot)+1)==int(chapter)


# Rewinding Continue deliberately is not a request to relock the replay
# library. A replay above the new cursor must not promote itself on win.
func _tester_best(slot:Dictionary)->int:
	var best:Variant=slot.get("tester_best",0)
	return clampi(int(best),0,6) if NativeStore.whole(best) else 0


func _replay_limit()->int:
	return maxi(pending_level(),mini(6,_tester_best(campaign_slot())+1))


func begin_selection(chapter:int)->void:
	selection_promoted=false
	selected_cleared=chapter<=cleared_through() or chapter>pending_level()
	campaign_snapshot=saved
	selected_chapter=chapter
	saved=campaign_snapshot.duplicate(true)
	if selected_cleared:saved.erase("coin_claims")
	saved.erase("ash_mage_spoken")
	if chapter<=2:saved.erase("mage_journey")
	# Explicit progress disambiguates "just unlocked" from "already won".
	saved.cleared_through=chapter-1
	enter_chapter(chapter,-1,true)


func end_selection(commit:bool=false)->void:
	if selected_chapter==0:return
	if not commit:saved=campaign_snapshot
	campaign_snapshot={}
	selected_chapter=0
	selected_cleared=false


func has_journey()->bool:
	var slot:=campaign_slot()
	# A genuine pickup may precede the very first lamp.
	var loot:Variant=slot.get("coin_claims",{})
	return _tester_slot(slot) or slot.has("chapter_lives") or int(slot.get("cp",-1))>=0 or pending_level()>=2 or bool(slot.get("complete",false)) or (loot is Dictionary and not loot.is_empty())


# A lamp records where to resume, not whether Iron Oath was defeated.
# An old save may have reached the tower over the sleeping guardian.
func _oath_recorded(slot:Dictionary)->bool:
	var mark:Variant=slot.get("watcher_defeated",false)
	return mark is bool and mark and int(slot.get("level",0))==6 and int(slot.get("cp",-1))>=int(map.checks.back().save_id)


func _restore_oath()->void:
	watcher=IRON.new()
	if run.checkpoint==map.checks.size()-1 and _oath_recorded(saved):
		watcher.hp=0.
		watcher.set_phase("fallen",0)
		run.exit_locked=false
	else:
		saved.erase("watcher_defeated")


func _seal_court()->void:
	# The east grille is already down before the approach. Neither an
	# overhead swing nor the last frames of the collapse may skip it.
	var hero:Dictionary=run.p
	if hero.x>WATCHER_MAP.ARENA_RIGHT:
		hero.x=WATCHER_MAP.ARENA_RIGHT
		hero.vx=minf(hero.vx,0.)
	elif watcher.phase!="dormant" and hero.x<WATCHER_MAP.ARENA_LEFT:
		hero.x=WATCHER_MAP.ARENA_LEFT
		hero.vx=maxf(hero.vx,0.)
	# A rewind to a lower street must not put the hero under the court.
	if hero.x>=WATCHER_MAP.ARENA_LEFT and hero.y>WATCHER_MAP.ARENA_Y:
		hero.y=WATCHER_MAP.ARENA_Y
		hero.vy=0.
		hero.lane=0
		hero.ground=true
		run.support=-1


func _release_court()->void:
	run.exit_locked=false
	if fx_snd:sfx.cue("gate")
	saved.erase("tester_point")
	# Credit the existing approach lantern even if the player leapt
	# over it. This is progress without a second heal or a new lamp.
	run.checkpoint=map.checks.size()-1
	saved.cp=run.checkpoint_id()
	saved.watcher_defeated=true
	if run.skills is MAGIC:saved.ash_stock=run.skills.stock_left()
	_save_event("oath")


func enter_chapter(id:int,checkpoint:int,fresh:bool)->void:
	music.reset_encounter(fresh)
	var next:=clampi(id,1,6)
	clear_mage_departure()
	conversation={}
	conversation_index=0
	exit_ack=false
	if next!=level_id:
		level_id=next
		match level_id:
			6:map=WATCHER_MAP.new().build()
			5:map=STORM_MAP.new().build()
			4:map=WIND_MAP.new().build()
			3:map=ASH_MAP.new().build()
			2:map=DEEP_MAP.new().build()
			_:map=MAP.new().build()
		if is_instance_valid(scenics):
			world.remove_child(scenics)
			scenics.queue_free()
		make_scenics()
	watcher=null
	if fresh or level_id!=6:saved.erase("watcher_defeated")
	if level_id==6:
		if not fresh and not practice_live and int(saved.get("watcher_map_revision",1))<WATCHER_MAP.REVISION and checkpoint>=0:
			checkpoint=int([0,2,4,6][clampi(checkpoint,0,3)])
		checkpoint=clampi(checkpoint,-1,int(map.checks.back().save_id))
		if fresh:saved.erase("watcher_gates")
		saved.watcher_map_revision=WATCHER_MAP.REVISION
		watcher_route.reset(map,saved.get("watcher_gates",{}))
	lessons.begin(level_id,map)
	run.data=map
	run.reset(run.checkpoint_index(checkpoint))
	if fresh or int(saved.get("level",1))!=next:
		saved.erase("chapter_lives")
	elif saved.has("chapter_lives"):
		var count:Variant=saved.chapter_lives
		if NativeStore.whole(count) and int(count)>=1 and int(count)<=RUN.CHAPTER_LIVES:
			run.lives=int(count)
		else:
			# Ignore invalid extension data without discarding a valid legacy slot.
			saved.erase("chapter_lives")
	# Migrate before validating Iron Oath: the revision 1 court lamp was 3,
	# the current one is 6. Removed lamps fall back to the preceding stop.
	saved.cp=run.checkpoint_id()
	if not fresh and checkpoint>=0 and run.checkpoint<0:saved.chapter_lives=run.lives
	if not (practice_live and practice_point==PRACTICE.Trial.POINT):patrol.open_field(sfx,actors,map)
	if level_id==6:_restore_oath()
	run.coins.claimed=coin_claims().duplicate()
	reset_camera()
	var raw:Variant=saved.get("mage_journey",{})
	journey={"met":false,"ending":false,"slain":{}} if fresh or not raw is Dictionary else raw.duplicate(true)
	if not journey.has("slain") or not journey.slain is Dictionary:journey.slain={}
	restore_chapter_mobs()
	saved.level=next
	if fresh:
		saved.erase("tester_point")
		saved.erase("tester_chapter")
		saved.complete=false
		if next==1:
			saved.erase("mage_journey")
			saved.erase("ash_mage_spoken")
	if not fresh and not practice_live and _tester_slot(saved):
		var marker:Variant=saved.get("tester_point",0)
		var last_lamp:int=-1 if map.checks.is_empty() else int(map.checks.back().get("save_id",map.checks.size()-1))
		if NativeStore.whole(marker) and run.checkpoint_id()==last_lamp:
			_place_test_jump(level_id,int(marker))
	refresh_mage()
	prepare_magic(fresh)


func clear_magic()->void:
	run.skills=null
	hud.magic=null
	hud.magic_offers=[]
	hud.magic_preview=-1
	if is_instance_valid(magic_fx):
		magic_fx.bank=null
		magic_fx.hide()
	if is_instance_valid(magic_gear):magic_gear.reset()


func prepare_magic(fresh:bool)->void:
	clear_magic()
	keys.clear();taps.clear();controls.clear();hud.clear_touches()
	if level_id<3 or (fresh and level_id==3):saved.erase("ash_magic")
	if fresh or level_id<3:saved.erase("ash_stock")
	if level_id<3:return
	var key:=str(saved.get("ash_magic",""))
	if key in MAGIC.POOL:
		equip_magic(key)
		return
	# This is a level-entry choice, independent of the optional mage dialogue.
	# Older saves without a gift resume at their stone after choosing.
	run.state="magic_select"
	hud.magic_offers=MAGIC.offer()


func equip_magic(key:String)->void:
	var ability=preload("res://minigames/dark_ruins/game/skyline_tether.gd") if key=="rope" else MAGIC
	run.skills=ability.new(key,int(saved.get("ash_stock",-1)))
	hud.magic=run.skills
	if not is_instance_valid(magic_fx):
		magic_fx=MAGIC_FX.new()
		magic_fx.draw.connect(preload("res://minigames/dark_ruins/game/ward_halo.gd").paint.bind(magic_fx,self))
		magic_fx.mouse_filter=Control.MOUSE_FILTER_IGNORE
		magic_fx.run=run
		magic_fx.view=eye
		hud.get_parent().add_child(magic_fx)
		hud.get_parent().move_child(magic_fx,0)
		magic_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	magic_fx.bank=run.skills
	magic_fx.show()
	if key=="shield" and not is_instance_valid(magic_gear):
		magic_gear=MAGIC_GEAR.new()
		world.add_child(magic_gear)


func preview_magic(index:int)->void:
	if run.state!="magic_select" or not active or chapter_loading:return
	if index>=0 and index<hud.magic_offers.size():
		hud.magic_preview=index
		hud.queue_redraw()


func confirm_magic()->void:
	if run.state!="magic_select" or not active or chapter_loading:return
	var i:int=hud.magic_preview
	if i<0 or i>=hud.magic_offers.size():return
	var key:String=hud.magic_offers[i]
	if not key in MAGIC.POOL:return
	saved.ash_magic=key
	saved.erase("ash_stock")
	equip_magic(key)
	hud.magic_offers=[]
	hud.magic_preview=-1
	keys.clear();taps.clear();controls.clear();hud.clear_touches()
	run.state="play"
	_save_event("skill")
	hud_view()
	sync_audio()
	if fx_snd:sfx.cue("mark")


func chapter_art(id:int)->String:
	return ["forest_art","estuary_art","ash_trail_art","wind_trail_art","storm_mill_art","watcher_art"][clampi(id,1,6)-1]


func make_scenics()->void:
	var art:=chapter_art(level_id)
	scenics=load("res://minigames/dark_ruins/game/%s.gd"%art).new()
	world.add_child(scenics)
	scenics.call("setup",map)
	if level_id>=1 and level_id<=5:
		var woodland:=load("res://minigames/dark_ruins/game/woodland_%d.scn"%level_id) as PackedScene
		if woodland!=null:scenics.add_child(woodland.instantiate())
		preload("res://minigames/dark_ruins/game/trail_surfaces.gd").install(scenics,map)
	waystones=preload("res://minigames/dark_ruins/game/trail_surfaces.gd").install_waystones(scenics,map)
	if level_id in [3,4,5]:scenics.set("spent_arrows",run.trap_spent)
	if level_id in [4,5]:scenics.set("rocks_started",run.trap_started)


func mage_spot()->Dictionary:
	if level_id==3:return {} if bool(saved.get("ash_mage_spoken",false)) else map.mage_end
	if level_id!=2 or bool(journey.get("ending",false)):return {}
	return map.mage_end if bool(journey.get("met",false)) else map.mage_start


func refresh_mage()->void:
	var spot:=mage_spot()
	if spot.is_empty():
		if is_instance_valid(mage_sprite):mage_sprite.hide()
		return
	if not is_instance_valid(mage_sprite):
		const IMAGE="res://minigames/dark_ruins/art/painted/mage.png"
		if not ResourceLoader.exists(IMAGE):return
		mage_sprite=Sprite3D.new()
		mage_sprite.name="HoodedSorcerer"
		mage_sprite.texture=load(IMAGE)
		mage_sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		mage_sprite.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mage_sprite.shaded=false
		mage_sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mage_sprite.render_priority=1
		mage_sprite.pixel_size=48.*SCALE/float(mage_sprite.texture.get_height())
		mage_sprite.offset.y=float(mage_sprite.texture.get_height())*.482
		world.add_child(mage_sprite)
	mage_sprite.show()
	mage_sprite.position=Vector3(float(spot.x)*SCALE,-float(spot.y)*SCALE,.06)


func depart_mage()->void:
	if not is_instance_valid(mage_sprite) or not mage_sprite.visible:
		refresh_mage()
		return
	if not is_instance_valid(mage_seal):
		mage_seal=MeshInstance3D.new()
		mage_seal.name="MageDepartureSeal"
		var quad:=QuadMesh.new()
		quad.size=Vector2(2.66,2.66)
		mage_seal.mesh=quad
		var ink:=ShaderMaterial.new()
		ink.shader=preload("res://minigames/dark_ruins/game/mage_vanish.gdshader")
		ink.render_priority=3
		mage_seal.material_override=ink
		mage_seal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mage_seal)
	mage_departure_origin=mage_sprite.position
	mage_departure=0.0
	mage_seal.position=mage_departure_origin+Vector3(0.,.69,.12)
	mage_seal.show()
	advance_mage_departure(0.0)


func advance_mage_departure(dt:float)->void:
	if mage_departure<0.0:return
	mage_departure+=dt
	var t:=clampf(mage_departure/MAGE_DEPARTURE_TIME,0.,1.)
	(mage_seal.material_override as ShaderMaterial).set_shader_parameter("progress",t)
	mage_sprite.position=mage_departure_origin+Vector3(0.,.19*t*t,0.)
	var alpha:=1.0-smoothstep(.16,.67,t)
	mage_sprite.modulate=Color(lerpf(1.0,.70,t),lerpf(1.0,.65,t),1.0,alpha)
	if t>=1.0:
		clear_mage_departure()
		refresh_mage()


func clear_mage_departure()->void:
	mage_departure=-1.0
	if is_instance_valid(mage_seal):mage_seal.hide()
	if is_instance_valid(mage_sprite):mage_sprite.modulate=Color.WHITE


func near_mage(spot:Dictionary)->bool:
	return not spot.is_empty() and absf(float(run.p.x)-float(spot.x))<34. and absf(float(run.p.y)-float(spot.y))<22.


func restore_chapter_mobs()->void:
	if level_id!=2:return
	var records:Dictionary=journey.get("slain",{})
	for m in run.mobs:
		if records.has(str(int(m.get("s",-1)))) or bool(journey.get("ending",false)):
			RUN.Roster.dismiss(m)


func record_chapter_mobs()->void:
	if level_id!=2 or run.impact_events.is_empty():return
	for m in run.mobs:
		if m.hp<=0:journey.slain[str(int(m.get("s",-1)))]=true
	saved.mage_journey=journey


func speech(who:String,words:String,next:String="继续",expression:String="neutral")->Dictionary:
	return {"speaker":who,"text":words,"next":next,"hero_expression":expression}


const Choices := preload("res://minigames/dark_ruins/game/dialogue_choices.gd")

func _story_cue(key:String)->void:
	if fx_snd and active and hud.dialogue_focused:sfx.cue(key)

func _start_story(hook:String)->bool:
	if hook.is_empty() or manual or practice_live or selected_chapter!=0 or OS.has_feature("web"):return false
	var first:=hook=="mini_intro"
	var context:={"level":1 if first else level_id,
		"has_skill":not first and run.skills is MAGIC and not run.skills.equipped.is_empty(),
		"mage_met":not first and bool(journey.get("met",false)),
		"all_slain":not first and run.mobs.all(func(m)->bool:return float(m.hp)<=0.)}
	if not authored.start(self,hook,context):return false
	clear_attack_input()
	keys.clear();taps.clear();hud.clear_touches()
	hud.set_process_input(false)
	hud.set_process(false)
	hud.get_parent().hide()
	return true

func _story_closed(hook:String,marked:=true)->void:
	hud.set_process_input(true)
	hud.set_process(true)
	hud.get_parent().show()
	keys.clear();taps.clear();hud.clear_touches()
	if hook=="mini_intro":
		# The first Start is chapter 1. Tutorial, checkpoint and music setup
		# happen in the same implementation as an unmodified campaign.
		if marked:saved.erase("intro_retry")
		else:saved.intro_retry=true
		command("start")
	elif not conversation.is_empty():
		# Never copy story actions into editor data: execute the native ending
		# (mage flags, gate, save, room handoff) exactly once, on graph end.
		conversation_index=conversation.lines.size()-1
		advance_conversation()

func start_conversation(kind:String,lines:Array)->void:
	clear_attack_input()
	var valid_kind:=kind in ["first","second","ash_mage"]
	conversation={"kind":kind,"lines":Choices.apply_overrides(kind,lines) if valid_kind else lines}
	conversation_index=0
	keys.clear(); taps.clear(); hud.clear_touches()
	var hook:String={"first":"mini_mage_first","second":"mini_mage_ending","ash_mage":"mini_mage_ash","exit":"mini_exit"}.get(kind,"")
	if _start_story(hook):return
	hud_view()


func address_mage()->void:
	if level_id==3:
		start_conversation("ash_mage",[
			speech("魔法师","怎么样，我的力量好用吗？","能不能给我更多。"),
			speech("主角","能不能给我更多。","继续","resolve"),
			speech("魔法师","呵呵呵，当然可以了，每走一段路我都会给你的！不过……要除恶务尽啊。","除恶务尽？","wary"),
			speech("主角","除恶务尽？","继续","surprise"),
			speech("魔法师","打住，就说到这。"),
			speech("魔法师","接下来继续走吧，勇者？","离开")])
		return
	if not bool(journey.get("met",false)):
		start_conversation("first",[
			speech("魔法师","小孩最好别在这附近转悠。不过，你应该不是一般的孩子吧？","我是勇者……！","wary"),
			speech("主角","我是勇者……！","继续","resolve"),
			speech("魔法师","勇者？哈哈……好，我就信你。","继续","smile"),
			speech("魔法师","我会在前面等你。这段路就当是我的一个小考验。再见时，我会给你一些力量。","出发")])
		return
	var all_slain:bool=run.mobs.all(func(m):return float(m.hp)<=0.)
	start_conversation("second",[speech("魔法师","你把那些……怪物，全杀了。看来是我小看你了。" if all_slain else "还算不错。不过要除恶务尽。剩下的，我已经替你处理了。","继续")])
	conversation.all_slain=all_slain


func address_gate()->void:
	if level_id==6:
		if watcher.defeated():start_conversation("exit",[speech(map.exit_title,"从塔顶望下去，镇上的灯火只剩下几个小点。钟没有再响。","结束本关")])
		return
	if level_id==5:
		start_conversation("exit",[speech("暴雨林","雨声渐远，林间的白光终于不再晃动。","结束本关")])
		return
	if level_id==4:
		start_conversation("exit",[speech("折枝林","这次的行程很短，但或许只是暴风雨前的宁静。","结束本关")])
		return
	if level_id==3:
		start_conversation("exit",[speech("杉门遗址","再往前，连脚步声也听不见了。","结束本关","wary")])
		return
	var met:=bool(journey.get("met",false))
	start_conversation("exit",[speech("遗迹深处","魔法师与我同行。他说前面更危险，也说会守约，给我一些特殊的力量。" if met else "有个拿着法杖的怪人一直尾随着我。他说，他能给我一些特殊的力量。","结束本关")])


func advance_conversation()->void:
	if conversation.is_empty():return
	conversation_index+=1
	if conversation_index<conversation.lines.size():
		hud_view()
		return
	var kind:String=conversation.kind
	conversation={}
	conversation_index=0
	keys.clear(); taps.clear(); hud.clear_touches()
	match kind:
		"first":
			journey.met=true
		"second":
			journey.ending=true
			for m in run.mobs:RUN.Roster.dismiss(m)
			RUN.Roster.reset_events(run)
		"ash_mage":
			saved.ash_mage_spoken=true
		"exit":
			exit_ack=true
			tick({"interact":true})
	if kind!="exit":
		if level_id==2:saved.mage_journey=journey
		_save_event(kind)
		depart_mage()
	hud_view()


func hud_view() -> void:
	if authored.blocked:return
	var view_state:String="story_hold" if story_handoff==1 else run.state
	if not conversation.is_empty():view_state="dialogue"
	elif not active and view_state=="play": view_state="pause"
	var talk_spot:=mage_spot()
	hud.info={"state":view_state,"hp":run.p.hp,"section":run.section_index,"sections_total":map.sections.size(),"progress":run.distance()/map.route,"has_save":has_journey(),"resume_level":pending_level(),"level":level_id,"near_exit":run.near_exit() or near_mage(talk_spot),"elapsed":run.elapsed}
	var route_tip:Dictionary=watcher_route.closest(run.p.x,run.p.y) if watcher!=null and view_state=="play" else {}
	if route_tip.has("crank"):hud.info.near_exit=true
	hud.info.coins=coin_total()
	if run.arena==null:
		hud.info.lives=run.lives
		hud.info.has_lamp=run.checkpoint>=0
	hud.info.win_save_pending=win_save_pending
	if watcher!=null and not watcher.phase=="dormant":
		hud.info.boss={"hp":watcher.hp,"max":IRON.MAX_HP,"phase":watcher.phase,"blood":watcher.blood_left,"paired":watcher.combo_charge,"feedback":watcher.feedback_text if watcher.feedback>0 else ""}
	hud.info.selected_chapter=level_id if practice_live else selected_chapter
	hud.info.active=active
	if view_state=="title":
		hud.info.cleared=mini(cleared_through(),pending_level())
		if hud.folio.chapters_open:
			hud.info.resume_level=_replay_limit()
			hud.info.cleared=maxi(hud.info.cleared,_tester_best(campaign_slot()))
		hud.info.in_progress=int(saved.get("level",1))==int(hud.info.resume_level) and (int(saved.get("cp",-1))>=0 or saved.has("chapter_lives"))
	hud.section={}
	hud.tutorial={}
	hud.dialogue_line={}
	if not conversation.is_empty():
		hud.dialogue_line=conversation.lines[conversation_index].duplicate()
		hud.dialogue_line.with_mage=conversation.kind in ["first","second","ash_mage"]
		hud.dialogue_line.page=conversation_index
		hud.dialogue_line.count=conversation.lines.size()
		hud.dialogue_folio.sync(hud.dialogue_line)
		return
	hud.dialogue_folio.sync({})
	if view_state!="play": return
	if run.arena!=null:return
	if section_clock>0:
		hud.section=map.sections[run.section_index].duplicate()
		lessons.filter_section(level_id,run.section_index,hud.section)
		hud.section.alpha=minf(1.0,section_clock/38.0)
	if run.recovery>0:
		hud.tutorial={"text":"跌落 · 体力 -1","key":""}
		return
	if notice>0:
		var tip:="石灯已点亮 · 回复 1 点体力" if notice_healed else "石灯已点亮"
		hud.tutorial={"text":tip,"key":"✦"}
	if near_mage(talk_spot):
		hud.tutorial={"text":"与魔法师交谈","key":"E / 交互"}
	elif not route_tip.is_empty():hud.tutorial=route_tip
	elif run.near_exit():
		hud.tutorial={"text":"调查遗迹出口" if level_id>=3 else ("进入遗迹深处" if level_id==2 else "进入遗迹"),"key":"E / 交互"}
	else:
		var guide:Dictionary=lessons.guide(level_id,map.signs,run.p,run.clock,notice)
		if not guide.is_empty():hud.tutorial=guide
# Pure presentation. The camera follows the same stable base (including
# parallax); the overlay decays even while combat simulation is in hit-stop.
func impact_nudge(dt:float) -> Vector2:
	var t:=clampf(contact_age/IMPACT_SETTLE,0.,1.)
	if not active or not conversation.is_empty() or run.state not in ["play","dead"]:return Vector2.ZERO
	contact_age=minf(IMPACT_SETTLE,contact_age+dt)
	return contact_impulse*(cos(t*TAU*.76)*pow(1.-t,2.))


func update_follow_camera(dt:float) -> float:
	# Frame the whole sparring lane, including both flanks and the comparison actor.
	if run.arena!=null:
		camx=clampf(float(run.p.x)+15.,165.,445.) if run.arena.ridge else 165.
		camy=-50. if run.arena.ridge else -30.
		return 1.
	var x:=float(run.p.x)
	var y:=float(run.p.y)
	var vx:=float(run.p.vx)
	var dx:=x-follow_sample_x
	follow_sample_x=x
	# Actual travel establishes a new look direction, not a tap of the
	# opposite key, character facing, sword lunge, or knockback.
	var travelling:bool=absf(vx)>.15 and run.knock==0 and run.p.attack==0
	if not travelling or vx*follow_dir>0.:
		follow_reverse=0.
	elif dx*vx>0.:
		follow_reverse+=absf(dx)
		if follow_reverse>=FOLLOW_TURN_DISTANCE:
			follow_dir=signf(vx)
			follow_reverse=0.
	var speed_ahead:=clampf(vx*follow_dir/RUN.SPEED,0.,1.) if travelling else 0.
	var smoothing:=1.0-exp(-dt*8.6) if dt>0. else 1.
	follow_lead=lerpf(follow_lead,follow_dir*(15.+9.*speed_ahead),1.-exp(-dt*13.) if dt>0. else 1.)
	camx=lerpf(camx,x+follow_lead,1.-exp(-dt*11.8) if dt>0. else 1.)

	# Work from the most recent ground band. Only excursions beyond it
	# move the frame, so a hop, attack lift or step doesn't bob the floor.
	if run.p.ground:
		follow_ground_y=clampf(follow_ground_y,y-FOLLOW_GROUND_SLACK,y+FOLLOW_GROUND_SLACK)
	var drift:=0.
	if not run.p.ground:
		var gap:=y-follow_ground_y
		drift=minf(0.,gap+FOLLOW_AIR_UP)*.77+maxf(0.,gap-FOLLOW_AIR_DOWN)*.87
		drift+=clampf((float(run.p.vy)-2.5)*1.5,0.,9.)*smoothstep(FOLLOW_AIR_DOWN,FOLLOW_AIR_DOWN+16.,gap)
	camy=lerpf(camy,follow_ground_y-30.+drift,smoothing)
	return smoothing


func reset_camera() -> void:
	contact_age=IMPACT_SETTLE
	follow_dir=float(run.p.face)
	follow_lead=follow_dir*15.
	follow_reverse=0.
	follow_sample_x=float(run.p.x)
	follow_ground_y=float(run.p.y)
	camx=follow_sample_x+follow_lead
	camy=follow_ground_y-30.
func _physics_process(_dt:float) -> void:
	if authored.blocked:return
	if not active or manual or chapter_loading or run.state=="pause" or _practice_modal(): return
	var steps:=1
	if practice_live and conversation.is_empty() and run.state=="play":
		practice_budget+=practice_speed
		steps=floori(practice_budget)
		if steps==0:return
		practice_budget-=float(steps)
	var h:float=float(keys.has(KEY_D) or keys.has(KEY_RIGHT))-float(keys.has(KEY_A) or keys.has(KEY_LEFT))
	if absf(hud.touch_axis)>0.01: h=hud.touch_axis
	var act:Dictionary={"axis":h,"walk":keys.has(KEY_SHIFT),"jump":taps.has(KEY_K) or taps.has(KEY_SPACE) or hud.jump_tap,"hold":keys.has(KEY_K) or keys.has(KEY_SPACE) or hud.hold,"attack_pulse":taps.has(KEY_J) or hud.attack_tap,"down":keys.has(KEY_S) or keys.has(KEY_DOWN) or hud.drop_tap or hud.down_hold,"interact":taps.has(KEY_E) or hud.enter_tap}
	if can_attack_input():
		act.attack=keys.has(KEY_J) or hud.thumb.has("attack")
	else:
		act.attack_pulse=false
	if run.skills is MAGIC:
		var held:bool=keys.has(KEY_F) or hud.thumb.has("magic")
		act.skill_hold=held
		act.rope_hold=held
		if taps.has(KEY_F) or hud.magic_tap:act.skill=run.skills.equipped
		if run.skills.aiming:
			act.aim=Vector2(h,float(keys.has(KEY_S) or keys.has(KEY_DOWN))-float(keys.has(KEY_W) or keys.has(KEY_UP)))
			if hud.thumb.has("aim") and hud.slots.has("aim"):
				var stick:Vector2=hud.thumb.aim.pos-hud.slots.aim
				act.aim=stick.normalized() if stick.length()>5.*hud.layout.ratio(hud.scheme,"aim") else Vector2.ZERO
			if act.interact or taps.has(KEY_Q):
				act.skill="cancel";act.interact=false
	hud.magic_tap=false
	taps={}
	hud.jump_tap=false; hud.attack_tap=false; hud.drop_tap=false; hud.enter_tap=false
	tick(act)
	if steps==2 and run.state=="play" and conversation.is_empty():
		for k in ["jump","attack_pulse","interact","skill"]:act.erase(k)
		tick(act)
func rope_view_top() -> float:
	if not is_instance_valid(eye):return INF
	var player:Vector3=Vector3(float(run.p.x)*SCALE,-float(run.p.y)*SCALE,.31)
	var screen:=eye.unproject_position(player)
	var top:=Vector2(screen.x, get_viewport().get_visible_rect().position.y+8.)
	var origin:=eye.project_ray_origin(top)
	var dir:=eye.project_ray_normal(top)
	if absf(dir.z)<.0001:return INF
	var travel:float=(player.z-origin.z)/dir.z
	return -(origin+dir*travel).y/SCALE-rendered_contact_offset.y


func tick(input:Dictionary) -> void:
	if authored.blocked:return
	if win_save_pending:return
	if not active or run.state in ["magic_select","pause"]: return
	var interacts:=bool(input.get("interact",false))
	if not conversation.is_empty():
		if interacts:
			if manual:advance_conversation()
			else:command("say")
		return
	if watcher!=null and run.state=="play" and interacts:
		var crank:=int(watcher_route.closest(run.p.x,run.p.y).get("crank",-1))
		if crank>=0 and watcher_route.interact(run.p.x,run.p.y):
			saved.watcher_gates=watcher_route.open.duplicate()
			_save_event("gate",crank)
			if fx_snd:sfx.cue("gate")
			return
	if level_id in [2,3,4,5,6] and run.state=="play" and interacts:
		if run.near_exit() and not exit_ack:
			address_gate()
			return
		elif level_id in [2,3] and not exit_ack and near_mage(mage_spot()):
			address_mage()
			return
	if run.state=="title":
		run.clock+=1
		run.p.phase+=1
		return
	var was_ground:bool=run.p.ground
	var hp:int=run.p.hp
	var last_clock:int=run.clock
	var gait:float=run.p.gait
	var prior_hurt_serial:int=run.hurt_serial
	var use_magic:bool=run.skills is MAGIC and run.state=="play"
	# Capture the top edge at cast time; the latched point stays in world space.
	if use_magic and input.get("skill","")=="rope":run.skills.screen_ceiling_y=rope_view_top()
	var iron_active:bool=watcher!=null and run.state=="play"
	var ox:float=run.p.x
	var oy:float=run.p.y
	if iron_active:watcher.spawn_for(run)
	if practice_live and practice_invincible and run.state=="play":
		var old_hp:int=run.p.hp
		var old_iframe:int=run.p.iframe
		run.p.hp=maxi(2,old_hp)
		run.p.iframe=maxi(2,old_iframe)
		run.step(input)
		run.p.hp=old_hp
		if old_iframe<=1:run.p.iframe=0
	else:run.step(input)
	if iron_active:
		watcher_route.block(run,ox,oy)
		if run.exit_locked and run.state=="play":_seal_court()
		watcher.resolve(run,practice_live and practice_invincible)
		if run.exit_locked and run.state=="play" and watcher.defeated():_release_court()
		watcher.flush_cues(sfx,fx_snd)
	if run.clock!=last_clock and hp>0:run.foes.flush(sfx,run,fx_snd)
	music.watch(run)
	if not run.coins.picked.is_empty():
		var claims:=coin_claims()
		for id:String in run.coins.picked:claims[id]=true
		saved.coin_claims=claims
		if fx_snd:sfx.cue("coin_pickup",1.,1.)
		_save_event("coins")
	if use_magic and fx_snd:
		for cue in run.skills.sounds:sfx.skill_cue(cue)
	var got_hurt:bool=run.hurt_serial!=prior_hurt_serial
	record_chapter_mobs()
	if fx_snd:
		for event in run.trap_events:
			var dx:=absf(float(event.x)-float(run.p.x))
			if dx<132. and not STONE_FOLEY.emit_if_stone(sfx,run,event,dx):
				sfx.cue(event.cue,1.,-9.*dx/132.)
	var impact:Dictionary={}
	var impact_weight:=-1
	var kick_score:=0.
	for damage:Dictionary in run.damage_events:
		var source:=str(damage.get("source","skill"))
		if source=="pit":
			reset_camera() # Reposition at the safe return, never pan through the void.
			continue
		var power:=float(damage.weight)
		actors.damage_burst(damage.at,damage.face,power)
		var to_hero:bool=damage.target=="hero"
		# A trade keeps both local bursts but picks one camera impulse, never stacking.
		var score:=power+(1. if to_hero else 0.)
		if score>kick_score:
			kick_score=score
			contact_impulse=Vector2(float(damage.face)*power*(1.90 if to_hero else 1.20),-power*(.46 if to_hero else .27))
			contact_age=0.
	for event:Dictionary in run.impact_events:
		if event.get("stagger",false) and event.kind!="hit":
			actors.impact(event.at,event.face,event.kind)
		var weight:=2 if event.kind=="counter" else (1 if event.kind=="interrupt" else 0)
		if weight>impact_weight:impact=event;impact_weight=weight
	if not impact.is_empty() and fx_snd:
		var swing:=int(impact.get("swing",0))
		var impact_sound:="monster_hit_%d"%swing if swing in [1,2,3] else ("counter" if impact.kind=="counter" else "hit")
		var impact_pitch:=1.065 if impact.kind=="interrupt" else 1.0
		var impact_gain:=(float([.7,1.45,2.,2.45][clampi(swing,0,3)])+(0.9 if swing>0 and impact.kind=="counter" else 0.))-(3.0 if got_hurt else 0.)
		if swing==3:impact_pitch*=.965
		sfx.cue(impact_sound,impact_pitch,impact_gain)
	if section_clock>0: section_clock-=1
	if notice>0: notice-=1
	if run.section_index!=seen_section:
		seen_section=run.section_index
		section_clock=172
	if run.checkpoint_changed:
		saved.erase("tester_point")
		saved.cp=run.checkpoint_id()
		if run.skills is MAGIC:saved.ash_stock=run.skills.stock_left()
		_save_event("lamp")
		notice_healed=run.p.hp>hp
		notice=126
		if fx_snd: sfx.cue("mark")
	if run.recovery>0: notice=0
	if run.state=="play":
		if was_ground and not run.p.ground and run.p.vy<-3.0 and fx_snd: sfx.cue("jump")
		if not was_ground and run.p.ground and not got_hurt:
			if fx_snd: sfx.cue("land")
		# One footfall per two new distance-linked pose cels, not per visual cel.
		var step_spacing:=26.0 if run.p.state=="run" else 17.0
		if run.p.state in ["run","walk"] and absf(run.p.vx)>.4 and run.p.ground and floori(gait/step_spacing)!=floori(run.p.gait/step_spacing):
			if fx_snd: sfx.cue("step",.91+.08*absf(run.p.vx)/RUN.SPEED)
		if run.clock!=last_clock and run.p.swing>0 and fx_snd:
			var swing:int=run.p.swing
			var age:int=FENCE.length(swing)-run.p.attack
			if age==FENCE.first(swing)-1:sfx.cue(["","slash","chop","thrust"][swing])
		if run.clock!=last_clock and fx_snd:
			for m in run.mobs:
				if m.hp<=0 or m.lane!=run.p.lane or absf(m.x-run.p.x)>112.: continue
				if run.foes.owns(m):continue
				var attenuation:float=-8.*clampf((absf(m.x-run.p.x)-22.)/90.,0.,1.)
				var hunter:bool=m.get("kind","")==PURSUER.ID
				if m.mode=="windup" and m.age==0: sfx.cue("omen")
				elif m.mode=="strike" and m.age==0:
					if hunter:sfx.cue("hunter_swing",1.,attenuation)
					else:sfx.cue("foe_slash",.91,attenuation)
				if hunter and int(m.get("hunter_step_clock",-1))==run.clock:
					var variant:=posmod(int(m.hunter_step_serial)-1,3)
					var distance:float=Vector2(m.x-run.p.x,(m.y-run.p.y)*.65).length()
					var foot_gain:float=-11.*clampf((distance-19.)/102.,0.,1.)
					sfx.cue("hunter_step_%d"%(variant+1),[1.,.972,1.023][variant],foot_gain)
	if got_hurt and fx_snd:
		var direct_hit:bool=run.damage_events.any(func(e:Dictionary)->bool:return e.target=="hero" and e.source=="melee")
		sfx.cue("hurt",.975 if direct_hit else 1.,1.5 if direct_hit else .7)
		if direct_hit:sfx.cue("hit",.86,-5.)
	if not run.result.is_empty() and run.result!=last_result:
		last_result=run.result
		sfx.set_ambience(false)
		# Settle once, at death rather than on the retry button. A cold
		# Continue from the death screen must give the same next attempt.
		if last_result=="dead" and run.arena==null:
			run.lives=maxi(0,run.lives-1)
			saved.erase("tester_point")
			saved.chapter_lives=run.lives
			if run.lives==0:_restart_slot(saved)
			if practice_live:
				_practice_commit()
			elif not _persist_lives():
				win_save_pending=true
				hud.clear_touches()
				hud_view()
				return
		if practice_live:
			# Only a real, opted-in completion of the active chapter should
			# use the ordinary win path (including the first mirror event).
			if not _practice_won(interacts):
				if last_result=="won" and fx_snd:sfx.cue("gate")
				hud.clear_touches()
				return
			_practice_exit(false)
		if selected_cleared:
			# Neither native nor web parents should receive replay results.
			if last_result=="won" and fx_snd:sfx.cue("gate")
			hud.clear_touches()
			return
		if last_result=="won":
			end_selection(true)
			var test_jump:=_tester_slot(saved)
			saved.erase("tester_point")
			saved.erase("tester_chapter")
			saved.erase("chapter_lives")
			saved.cleared_through=level_id
			saved.complete=true
			if level_id==1:
				saved.level=2
				saved.cp=-1
				if not embedded:level2_room_ready=true
			elif level_id==2:
				saved.level=3
				saved.cp=-1
				saved.mage_journey=journey
			elif level_id==3:
				saved.level=4
				saved.cp=-1
				saved.erase("ash_stock")
			elif level_id==4:
				saved.level=5
				saved.cp=-1
				saved.erase("ash_stock")
			elif level_id==5:
				saved.level=6
				saved.cp=-1
				saved.erase("ash_stock")
			else:
				saved.level=6
			if test_jump and level_id>=2:saved.tester_chapter=mini(6,level_id+1)
			if not store_save():
				win_save_pending=true
				hud.clear_touches()
				hud_view()
				return
		_publish_result()

func _restart_slot(slot:Dictionary)->void:
	# Only the failed chapter is rewound. Retain unlocks, claimed coins,
	# previous story, preferences and the skill carried into later chapters.
	slot.chapter_lives=RUN.CHAPTER_LIVES
	slot.cp=-1
	for k in ["tester_point","watcher_defeated","watcher_gates","ash_stock"]:
		slot.erase(k)
	if level_id==2:slot.erase("mage_journey")
	if level_id==3:
		slot.erase("ash_mage_spoken")
		slot.erase("ash_magic")


func _persist_lives()->bool:
	if selected_chapter!=0:
		# Keep a replay isolated until it earns a farther campaign lamp.
		# Once promoted, an exhausted run must be able to move back to -1.
		if selected_cleared or not selection_promoted:return true
		campaign_snapshot=saved.duplicate(true)
	return manual or _write_slot(campaign_slot(),true,false)


func _publish_result()->void:
	dark_ruins_result.emit(last_result,level_id)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("parent.postMessage({type:'dark-ruins-result',result:"+JSON.stringify(last_result)+",level:"+str(level_id)+"},'*')",true)
	if last_result=="won" and fx_snd and story_handoff==0:sfx.cue("gate")
	hud.clear_touches()

func _retry_win_save()->void:
	if not win_save_pending or not active or manual:return
	if last_result=="dead":
		if not _persist_lives():return
	elif not store_save():return
	win_save_pending=false
	_publish_result()
	hud_view()
func can_attack_input()->bool:
	return active and run.state=="play" and not chapter_loading and story_handoff==0 and conversation.is_empty()

func clear_attack_input()->void:
	# Let the current animation finish, but discard pending attacks at a UI boundary.
	keys.erase(KEY_J); taps.erase(KEY_J)
	controls.erase("attack"); controls.erase("attack_pulse")
	run.attack_held=false; run.attack_wait=0; run.follow.clear()

func _input(ev:InputEvent) -> void:
	if authored.blocked:return
	if not active or _practice_modal():return
	if not OS.has_feature("web") and get_tree().root.has_node(Loading.NODE_NAME):return
	if story_handoff==1:return
	if win_save_pending:
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var retry_key:Key = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
			if retry_key in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:command("retry_save")
		return
	if not conversation.is_empty():
		if ev is InputEventKey and ev.pressed and not ev.echo:
			var k:Key=ev.physical_keycode if ev.physical_keycode!=0 else ev.keycode
			match k:
				KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:command("say")
				KEY_H:command("dialogue_history")
				KEY_1,KEY_2,KEY_3:command("dialogue_pick_%d"%(k-KEY_1))
				KEY_ESCAPE:command("dialogue_close")
				KEY_LEFT, KEY_UP:
					if hud.dialogue_folio.viewing_history:command("dialogue_prev")
					else:command("dialogue_choice_up")
				KEY_RIGHT, KEY_DOWN:
					if hud.dialogue_folio.viewing_history:command("dialogue_next")
					else:command("dialogue_choice_down")
		elif ev is InputEventJoypadButton and ev.pressed:
			if ev.is_action_pressed("ui_accept"):command("say")
			elif ev.is_action_pressed("ui_up"):command("dialogue_choice_up")
			elif ev.is_action_pressed("ui_down"):command("dialogue_choice_down")
		return
	# The HUD's pause stack owns all navigation, including returning to a
	# suspended replay. Never let Escape fall through to a title/reset path.
	if run.state=="pause":return
	if ev is InputEventKey and not ev.echo:
		var k:Key=ev.physical_keycode if ev.physical_keycode!=0 else ev.keycode
		if run.state=="magic_select":
			if ev.pressed:
				if k in [KEY_1,KEY_2,KEY_3]:preview_magic(k-KEY_1)
				elif k in [KEY_D,KEY_RIGHT]:preview_magic(posmod(hud.magic_preview+1,3))
				elif k in [KEY_A,KEY_LEFT]:preview_magic(2 if hud.magic_preview<0 else posmod(hud.magic_preview-1,3))
				elif k in [KEY_ENTER,KEY_E,KEY_KP_ENTER]:confirm_magic()
				elif k==KEY_ESCAPE:command("room" if embedded else "title")
			return
		if ev.pressed:
			if k==KEY_J and not can_attack_input():return
			if run.state=="play":
				keys[k]=true
				taps[k]=true
			if k==KEY_ESCAPE:
				if selected_chapter!=0 and run.state in ["won","dead"]:command("title")
				elif embedded and run.state in ["title","won","dead"]:command("room")
				else:command("pause")
			if k in [KEY_ENTER,KEY_E]:
				if run.state=="title": _player_command("continue" if has_journey() else "start")
				elif run.state=="dead": command("retry")
				elif run.state=="won": command("room")
		else:
			keys.erase(k)
func _exit_tree() -> void:
	if _owns_android_back:get_tree().quit_on_go_back=_original_quit_on_back


func _android_back() -> void:
	if authored.blocked:return
	if _practice_modal():
		practice.close_panel()
		return
	if story_handoff==1 or win_save_pending:return
	if story_handoff==2:
		command("room")
	elif not conversation.is_empty():
		command("dialogue_close")
	elif run.state=="pause":
		command("pause_back")
	elif run.state=="play":
		command("pause")
	elif run.state=="magic_select":
		command("room" if embedded else "title")
	elif run.state=="title":
		if hud.layout.editing:hud.layout.close(hud,false)
		elif hud.folio.settings_open:hud.folio.set_page(hud,"settings_back")
		elif hud.folio.chapters_open:hud.folio.set_page(hud,"chapters_back")
		elif embedded:command("room")
	elif run.state in ["won","dead"]:
		command("room" if embedded and selected_chapter==0 else "title")


func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(hud):
		if active and not chapter_loading and not get_tree().root.has_node(Loading.NODE_NAME):_android_back()
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and hud:
		hud.dialogue_focused=false
		clear_attack_input()
		keys={}; taps={}
		hud.clear_touches()
		# A conversation already suspends the simulation. Pausing underneath
		# it silently discards the pending gate interaction on return.
		if run.state=="play" and conversation.is_empty():
			hud.set_pause_page("menu")
			run.state="pause"
		hud_view()
		if is_instance_valid(sfx):sfx.set_running(false)
		update_music(0.)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED] and hud:
		hud.dialogue_focused=true
		sync_audio()
func set_story_handoff(stage:int) -> void:
	clear_attack_input()
	story_handoff=stage
	if stage>0:music.close()
	hud.story_exit_only=stage>0
	hud.clear_touches()
	keys={};taps={}
	hud_view()


func _player_command(cmd: String) -> void:
	if authored.blocked:return
	if _practice_modal():return
	if not OS.has_feature("web") and get_tree().root.get_node_or_null(Loading.NODE_NAME) != null:
		return
	if run.state=="title" and cmd=="touch_layout" and hud.folio.settings_open:
		keys={}; taps={}
		hud.layout.begin(hud)
		if fx_snd:sfx.cue("mark",1.06,-5.)
		return
	if run.state=="title" and cmd in ["settings","settings_back","chapters","chapters_back"]:
		hud.folio.set_page(hud,cmd)
		if fx_snd:sfx.cue("mark",.92 if cmd.ends_with("_back") else 1.06,-5.)
		return
	# Only the real first Start opens the prologue. Continue, chapter select,
	# practice and scripted simulation keep their original entry points.
	if cmd=="start" and active and run.state=="title" and not manual and not practice_live and selected_chapter==0 and story_handoff==0 and not has_journey():
		# A migrated level-one save may predate both the first lamp and
		# the story flag. Never interrupt it with a newly added cinematic.
		if not saved.has("level") or saved.get("intro_retry")==true:
			if _start_story("mini_intro"):return
	var chapter:=chapter_choice(cmd)
	if cmd.begins_with("replay_") and chapter==0:return
	if run.state=="title" and (cmd in ["start","continue","scheme"] or chapter!=0) and fx_snd:
		sfx.cue("mark",1.22 if cmd=="scheme" else .78,-4. if cmd=="scheme" else -1.)
	var target:=chapter if chapter!=0 else (pending_level() if cmd=="continue" else 1)
	var changing_chapter := (cmd in ["start","continue"] or chapter!=0) and target!=level_id
	if OS.has_feature("web") or not changing_chapter or not conversation.is_empty() or story_handoff!=0:
		command(cmd)
		return
	var transition = Loading.begin(get_tree().root, "进入关卡")
	if transition == null:
		return
	chapter_loading=true
	hud.clear_touches()
	keys={}; taps={}
	var art_path := "res://minigames/dark_ruins/game/%s.gd" % chapter_art(target)
	await transition.stage("构建关卡与场景", [art_path])
	command(cmd)
	await transition.finish()
	chapter_loading=false


func chapter_choice(cmd:String)->int:
	if run.state!="title" or not hud.folio.chapters_open or not cmd in ["replay_1","replay_2","replay_3","replay_4","replay_5","replay_6"]:return 0
	var id:=int(cmd.right(1))
	return id if id<=_replay_limit() else 0


func _handle_pause_command(cmd:String) -> bool:
	if run.state!="pause" or not active or story_handoff!=0 or not conversation.is_empty():return false
	var page:String=hud.pause_page
	if cmd=="pause_back":
		if hud.layout.editing:
			hud.layout.close(hud,false)
			hud.clear_touches()
		elif page=="menu":
			command("pause")
			return true
		else:hud.set_pause_page("menu")
	elif cmd=="pause_settings" and page=="menu" and not hud.layout.editing:
		hud.set_pause_page("settings")
	elif cmd=="pause_ask_exit" and page=="menu" and not hud.layout.editing:
		hud.set_pause_page("exit")
	elif cmd=="pause_exit" and page=="exit" and not hud.layout.editing:
		hud.set_pause_page("menu")
		command("title")
		return true
	elif cmd=="touch_layout" and page=="settings" and not hud.layout.editing:
		hud.clear_touches()
		hud.buttons.clear()
		hud.layout.begin(hud)
	elif cmd in ["pause_scheme","scheme"] and page=="settings":
		_apply_paused_scheme()
	else:return false
	keys.clear()
	taps.clear()
	if fx_snd:sfx.cue("mark",.92 if cmd=="pause_back" else 1.06,-5.)
	hud_view()
	hud.queue_redraw()
	return true


func _apply_paused_scheme() -> void:
	hud.pause_setting_error=false
	var prior:String=hud.scheme
	var next:="buttons" if prior=="stick" else "stick"
	if embedded and not OS.has_feature("web"):
		# The room reloads this preference on launch. Do not touch the
		# campaign JSON, backup, progress fields, or replay snapshot.
		if not NativeStore.set_preference("controls","game_move_mode","joystick" if next=="stick" else "dpad"):
			hud.pause_setting_error=true
			return
	hud.scheme=next
	if not manual and (not embedded or OS.has_feature("web")):
		# Standalone/Web reads the same user setting from a top-level metadata
		# key. A settings-only write must not serialize the active chapter.
		if not _write_slot({},false,true):
			hud.scheme=prior
			hud.pause_setting_error=true
			return
	hud.clear_touches()
	hud.queue_redraw()


func command(cmd:String) -> void:
	if authored.blocked:return
	if win_save_pending:
		if cmd=="retry_save":_retry_win_save()
		return
	if _handle_pause_command(cmd):return
	if cmd.begins_with("pause_"):return
	if run.arena!=null:
		if cmd=="retry":
			run.arena.launch(self,run.arena.plan)
			return
		if cmd not in ["pause","title","room"]:return
	if practice_live and cmd in ["title","room"]:
		_practice_exit()
		return
	if story_handoff==1 or (story_handoff==2 and cmd!="room"):
		return
	if not conversation.is_empty():
		if not active or not hud.dialogue_focused:return
		if hud.dialogue_folio.handle(cmd):
			var answer:String=hud.dialogue_folio.picked
			if not answer.is_empty() and bool(hud.dialogue_line.get("reply_echo",false)) and conversation_index+1<conversation.lines.size():
				conversation.lines[conversation_index+1].text=answer
			advance_conversation()
		return
	if run.state=="magic_select" and not cmd in ["title","room"]:
		if cmd=="magic_confirm":confirm_magic()
		elif cmd in ["magic_0","magic_1","magic_2"]:preview_magic(int(cmd.right(1)))
		return
	if selected_chapter!=0 and cmd=="room":cmd="title"
	match cmd:
		"start","continue","retry","replay_1","replay_2","replay_3","replay_4","replay_5","replay_6":
			if cmd.begins_with("replay_"):
				var chapter:=chapter_choice(cmd)
				if chapter==0:return
				begin_selection(chapter)
			elif cmd=="retry":
				if run.lives==0:
					enter_chapter(level_id,-1,false)
				else:
					music.reset_encounter()
					run.respawn()
					if level_id==6:_restore_oath()
					prepare_magic(false)
					restore_chapter_mobs()
					refresh_mage()
					exit_ack=false
				if practice_live:_practice_adjust(practice_skill,practice_speed,practice_invincible,5)
			elif cmd=="continue":
				end_selection()
				var target:=pending_level()
				saved.cleared_through=target-1 if target<3 else cleared_through()
				var same:=target==int(saved.get("level",1))
				enter_chapter(target,int(saved.get("cp",-1)) if same else -1,not same)
				store_save()
			else:
				end_selection()
				saved.cleared_through=0
				saved.erase("tester_best")
				saved.erase("coin_claims")
				enter_chapter(1,-1,true)
				store_save()
			last_result=""
			actors.reset_impacts()
			seen_section=-1
			notice=0
			hud.clear_touches()
			taps={}
			reset_camera()
			hud_view()
		"title","room":
			patrol.close_field(sfx,actors)
			end_selection()
			clear_magic()
			if cmd=="room":
				if embedded or OS.has_feature("web"):music.close()
				return_to_room.emit()
				if OS.has_feature("web"):
					JavaScriptBridge.eval("parent.postMessage({type:'nullroom-return-to-room'},'*')",true)
			run.reset()
			exit_ack=false
			run.state="title"
			hud_view()
			actors.reset_impacts()
			hud.clear_touches()
			reset_camera()
		"pause":
			if run.state=="pause" and (hud.pause_page!="menu" or hud.layout.editing):
				_handle_pause_command("pause_back")
				return
			clear_attack_input()
			if run.state=="play":
				hud.set_pause_page("menu")
				run.state="pause"
			elif run.state=="pause" and active:
				hud.set_pause_page("menu")
				run.state="play"
			# A held finger/attack cannot mutate the run when play resumes.
			hud.clear_touches()
			keys.clear()
			taps.clear()
			hud_view()
		"scheme":
			hud.scheme="buttons" if hud.scheme=="stick" else "stick"
			saved.mode=hud.scheme
			if selected_chapter!=0:campaign_snapshot.mode=hud.scheme
			if embedded and not OS.has_feature("web"):
				NativeStore.set_preference("controls","game_move_mode","joystick" if hud.scheme=="stick" else "dpad")
			hud.clear_touches()
			if practice_live:
				if not manual and (not embedded or OS.has_feature("web")):_write_slot({},false,true)
			else:store_save(true)
	sync_audio()
func update_music(dt:float)->void:
	if is_instance_valid(music) and story_handoff==0:
		if authored.blocked and run.state=="title" and authored.last_scene=="forest":
			if not music.closed:music.close()
			return
		music.update_score(run,level_id,active and fx_snd and hud.dialogue_focused and practice.mode!="arena",authored.blocked or not conversation.is_empty(),dt)

func sync_audio()->void:
	update_music(0.)
	if is_instance_valid(sfx):sfx.set_running(active and run.state in ["title","play"] and fx_snd and practice.mode!="arena")
func set_game_active(value:bool) -> void:
	if not value and practice_live:_practice_exit()
	if not value and is_instance_valid(practice):practice.lock()
	clear_attack_input()
	active=value
	if active and is_instance_valid(music) and music.closed and story_handoff==0:music.reset_encounter()
	if not active:contact_age=IMPACT_SETTLE
	if is_instance_valid(hud):
		hud.clear_touches()
		hud.info.active=value
	keys={}; taps={}
	sync_audio()
func local_json() -> Dictionary:
	if not OS.has_feature("web"):
		return NativeStore.campaign_bundle()
	var raw:Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem('nullroom_save_v1')}catch(e){return null}})()",true)
	var v:Variant=JSON.parse_string(raw) if raw is String else null
	if not v is Dictionary:return {}
	if not NativeStore.readable_slot(v):v.erase(SLOT)
	return v
func load_save() -> void:
	var all:=local_json()
	var field:Variant=all.get(SLOT,{})
	saved=field if field is Dictionary else {}
	var mode:Variant=all.get("nullroom_move_mode",saved.get("mode","buttons"))
	if OS.has_feature("web"):
		var raw:Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem('nullroom_move_mode')}catch(e){return null}})()",true)
		if raw is String: mode=raw
	if embedded and not OS.has_feature("web"):
		var settings:=ConfigFile.new()
		if settings.load("user://nullroom_settings.cfg")==OK:
			mode=settings.get_value("controls","game_move_mode",mode)
	hud.scheme="stick" if str(mode) in ["stick","joystick","analog","摇杆"] else "buttons"
func coin_claims()->Dictionary:
	var stored:Variant=saved.get("coin_claims",{})
	return stored if stored is Dictionary else {}


func coin_total()->int:
	return coin_claims().size()


func store_save(settings_only:=false,coins_only:=false) -> bool:
	if practice_live:return true
	if selected_chapter!=0 and not settings_only:
		if selected_cleared:return true
		if coins_only:
			# Loot survives leaving an unfinished replay without advancing its checkpoint.
			campaign_snapshot.coin_claims=coin_claims().duplicate()
		else:
			# Compare persisted lamp IDs, not the compressed runtime indexes.
			var previous:=int(campaign_snapshot.get("cp",-1)) if int(campaign_snapshot.get("level",1))==selected_chapter else -1
			# Winning the court advances an unfinished replay at the very
			# same lamp. Never overwrite a victory with an ordinary retry.
			var new_oath:=selected_chapter==6 and _oath_recorded(saved) and not _oath_recorded(campaign_snapshot)
			if int(saved.get("cp",-1))<=previous and not new_oath:return true
			if new_oath and campaign_snapshot.get("watcher_gates") is Dictionary:
				watcher_route.open.merge(campaign_snapshot.watcher_gates)
				saved.watcher_gates=watcher_route.open.duplicate()
			campaign_snapshot=saved.duplicate(true)
			selection_promoted=true
	if manual:return true # Input-only QA retains in-memory semantics.
	return _write_slot(campaign_slot(),not settings_only or selected_chapter==0,true)


func _write_slot(slot:Dictionary,write_slot:bool,write_controls:bool)->bool:
	var all:=local_json()
	if write_slot:all[SLOT]=slot
	if write_controls:all["nullroom_move_mode"]="joystick" if hud.scheme=="stick" else "buttons"
	var value:=JSON.stringify(all)
	if OS.has_feature("web"):
		var movement:="localStorage.setItem('nullroom_move_mode',"+JSON.stringify(all["nullroom_move_mode"])+");" if write_controls else ""
		return bool(JavaScriptBridge.eval("(()=>{try{localStorage.setItem('nullroom_save_v1',"+JSON.stringify(value)+");"+movement+"return true}catch(e){return false}})()",true))
	else:
		# Never truncate the live checkpoint. Keep the previous valid document
		# for devices recovering from a corrupt or interrupted older write.
		var path:=NativeStore.campaign_save_path()
		if path.is_empty() or NativeStore.replace_text(path,value,".tmp",true)!=OK:
			push_warning("DARK RUINS progress was not written; existing save preserved.")
			return false
		return true


func get_full_state() -> Dictionary:
	return {"lives":run.lives,"magic_offers":hud.magic_offers.duplicate(),"magic_preview":hud.magic_preview,"equipped":run.skills.equipped if run.skills is MAGIC else "","level":level_id,"state":"dialogue" if not conversation.is_empty() else run.state,"active":active,"frame":run.clock,"checkpoint":run.checkpoint,"coins":coin_total(),"coinDrops":run.coins.drops.duplicate(true),"player":run.p.duplicate(),"enemies":run.mobs.duplicate(true),"section":run.section_index+1,"mapWidth":map.length,"route":map.route,"elapsed":run.elapsed,"result":run.result}
func auto_input(data:Dictionary) -> void:
	manual=true
	if run.state=="magic_select":
		if data.has("magic_pick"):preview_magic(int(data.magic_pick))
		if data.get("magic_confirm",false):confirm_magic()
		return
	controls=data.duplicate()
	if controls.get("aim") is Array and controls.aim.size()==2:
		controls.aim=Vector2(controls.aim[0],controls.aim[1])
	# Existing autoInput({attack:true}) stays a single tap. Hold is opt-in.
	controls.attack_pulse=can_attack_input() and bool(data.get("attack",false))
	controls.attack=can_attack_input() and bool(data.get("attack_hold",false))
	if not controls.has("axis"):
		controls.axis=float(data.get("right",false))-float(data.get("left",false))
	if not controls.has("hold"): controls.hold=controls.get("jump",false)
func auto_step(frames:int=1) -> Dictionary:
	manual=true
	for _i in range(clampi(frames,0,10800)):
		tick(controls)
		controls.jump=false; controls.attack_pulse=false; controls.interact=false; controls.erase("skill")
	return get_full_state()
func auto_start_level(level:int=1) -> Dictionary:
	if run.arena!=null:return get_full_state()
	manual=true
	if story_handoff==0:
		end_selection()
		enter_chapter(level,-1,true)
		last_result=""
		actors.reset_impacts()
		seen_section=-1
		notice=0
		hud.clear_touches()
		reset_camera()
		sync_audio()
		hud_view()
	return get_full_state()
func connect_web() -> void:
	var window:JavaScriptObject=JavaScriptBridge.get_interface("window")
	callback=JavaScriptBridge.create_callback(web_message)
	window.addEventListener("message",callback)
	if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('autotest')==='1'",true)):
		var api:JavaScriptObject=JavaScriptBridge.create_object("Object")
		api.getFullState=keep_web_call(func(_a): web_reply(get_full_state()))
		api.autoInput=keep_web_call(func(a):
			if not a.is_empty():
				var obj:Variant=JSON.parse_string(str(a[0]))
				if obj is Dictionary: auto_input(obj)
			web_reply(get_full_state()))
		api.autoStep=keep_web_call(func(a): web_reply(auto_step(int(a[0]) if not a.is_empty() else 1)))
		api.autoStartLevel=keep_web_call(func(a): web_reply(auto_start_level(int(a[0]) if not a.is_empty() else 1)))
		window.__ruinsGodot=api
		JavaScriptBridge.eval("(()=>{const ask=(method,arg)=>{window.__ruinsGodot[method](arg);return JSON.parse(window.__ruinsAnswer)};window.__NULLROOM_TEST__={getFullState:()=>ask('getFullState',0),autoInput:(a)=>ask('autoInput',JSON.stringify(a||{})),autoStep:(n=1)=>ask('autoStep',n),autoStartLevel:(n=1)=>ask('autoStartLevel',n)};})()",true)
func web_reply(payload:Dictionary) -> void:
	var wt:JavaScriptObject=JavaScriptBridge.get_interface("window")
	wt.__ruinsAnswer=JSON.stringify(payload)
var web_calls:Array=[]
func keep_web_call(f:Callable) -> JavaScriptObject:
	var obj:=JavaScriptBridge.create_callback(f)
	web_calls.append(obj)
	return obj
func web_message(args:Array) -> void:
	if args.is_empty(): return
	var event:JavaScriptObject=args[0]
	var message:Variant=event.data
	if message is JavaScriptObject and message.type=="nullroom-game-active":
		var is_active:Variant=message.active
		if is_active==null: is_active=message.running
		if is_active==null: is_active=message.value
		if is_active!=null: set_game_active(bool(is_active))

func _practice_modal()->bool:
	return is_instance_valid(practice) and practice.shown()


func _practice_clear()->void:
	if not is_instance_valid(hud):return
	clear_attack_input()
	keys.clear();taps.clear();controls.clear();hud.clear_touches()


func _practice_checks(chapter:int)->Array:
	if not practice_chapters.has(chapter):
		var build_script:Script=[MAP,DEEP_MAP,ASH_MAP,WIND_MAP,STORM_MAP,WATCHER_MAP][clampi(chapter-1,0,5)]
		practice_chapters[chapter]=build_script.new().build().checks
	return practice_chapters[chapter]


# Used only for the initial picker selection, not as permission to write.
func _practice_frontier()->int:
	var slot:=practice_restore if practice_live else campaign_slot()
	return mini(6,_slot_cleared(slot)+1)


func _practice_eligible(chapter:int,point_id:int)->bool:
	if run.arena!=null or chapter<1 or chapter>6:return false
	return point_id in [100,50] or (chapter==6 and point_id==51) or (point_id>=0 and point_id<_practice_checks(chapter).size())


func _practice_writable()->bool:
	return practice_live and practice_save_enabled and practice.authenticated and not practice_in_progress and not manual and active and story_handoff==0 and _practice_eligible(level_id,practice_point)


func _practice_won(interacted:bool)->bool:
	if not _practice_writable() or not interacted or run.state!="won" or last_result!="won":return false
	if run.p.hp<=0 or not run.near_exit() or (level_id>1 and not exit_ack):return false
	return level_id!=6 or watcher.defeated()


# The panel's Apply / Re-enter is the explicit save boundary. All later
# ordinary progress uses the same snapshot; don't persist the simulated
# player (health, invincibility, speed, in-flight commands or arena state).
func _practice_commit()->void:
	if not _practice_writable():return
	var next:=saved.duplicate(true)
	next.level=level_id
	next.cp=run.checkpoint_id()
	next.cleared_through=level_id-1
	next.complete=false
	next.tester_chapter=level_id
	var previous_best:=maxi(_slot_cleared(practice_restore),_tester_best(practice_restore))
	if previous_best>level_id-1:next.tester_best=previous_best
	# A historical replay can have an empty wallet. Preserve already claimed
	# coins even when promoting such a replay or an isolated session.
	if practice_restore.get("coin_claims") is Dictionary:
		var claims:Dictionary=practice_restore.coin_claims.duplicate()
		claims.merge(coin_claims(),true)
		next.coin_claims=claims
	if level_id<3:
		next.erase("ash_magic")
		next.erase("ash_stock")
	elif run.skills is MAGIC:
		next.ash_magic=run.skills.equipped
		next.ash_stock=run.skills.stock_left()
	if level_id==2:next.mage_journey=journey.duplicate(true)
	if level_id==6:
		next.watcher_map_revision=WATCHER_MAP.REVISION
		next.watcher_gates=watcher_route.open.duplicate()
		if watcher.defeated():
			next.cp=int(map.checks.back().save_id)
			next.watcher_defeated=true
		else:next.erase("watcher_defeated")
	else:
		for field in ["watcher_map_revision","watcher_gates","watcher_defeated"]:next.erase(field)
	# Tester promotion normally re-samples the live checkpoint, skill and
	# boss. On the final death those objects still belong to the spent run.
	if run.lives==0:_restart_slot(next)
	if _write_slot(next,true,false):
		practice_restore=next
	else:
		practice_save_enabled=false
		if practice.has_method("report_failure"):practice.call("report_failure","写入失败，已停止写档。请检查剩余空间后重新应用。")


func _save_event(event:String,_crank:int=-1)->void:
	if not practice_live:
		store_save(false,event=="coins")
		return
	_practice_commit()


func _practice_launch(chapter:int,point_id:int,chosen:String,rate:float,guard:bool,health:int,allow_save:bool=false)->void:
	if run.arena!=null or chapter<1 or chapter>6:return
	if point_id!=PRACTICE.Trial.POINT and not _practice_eligible(chapter,point_id):return
	if not is_instance_valid(practice) or not practice.authenticated or practice_in_progress or not active or story_handoff!=0 or win_save_pending:return
	practice_in_progress=true
	if not practice_live:
		end_selection()
		practice_restore=saved
	practice_point=point_id
	practice_save_enabled=false
	practice_live=true
	practice.enabled=true
	saved={"cleared_through":chapter-1,"mode":hud.scheme,"level":chapter,"cp":-1}
	if allow_save and _practice_eligible(chapter,point_id) and practice_restore.get("coin_claims") is Dictionary:
		saved.coin_claims=practice_restore.coin_claims.duplicate()
	var check_id:=-1
	var checks:=_practice_checks(chapter)
	if point_id>=0 and point_id<checks.size():
		check_id=int(checks[point_id].get("save_id",point_id))
	if point_id in [50,51] and not checks.is_empty():
		check_id=int(checks.back().get("save_id",checks.size()-1))
	enter_chapter(chapter,check_id,true)
	_place_test_jump(chapter,point_id)
	last_result=""
	seen_section=-1
	notice=0
	hud.clear_touches()
	if is_instance_valid(actors):actors.reset_impacts()
	reset_camera()
	practice_in_progress=false
	_practice_adjust(chosen,rate,guard,health,allow_save)


func _place_test_jump(chapter:int,point_id:int)->void:
	if chapter==6 and point_id==51:
		saved.tester_point=51
		run.p.x=WATCHER_MAP.ARENA_LEFT+15.
		run.p.y=WATCHER_MAP.ARENA_Y
		run.p.lane=0
		run.p.ground=true
		run.support=-1
	if point_id==50:
		saved.tester_point=50
		if chapter==6:
			saved.watcher_defeated=true
			watcher.hp=0.
			watcher.set_phase("fallen",0)
			run.exit_locked=false
		var e:Dictionary=map.exit
		run.p.x=float(e.x)
		run.p.y=float(e.y)
		run.p.lane=int(e.lane)
		run.p.ground=true
		run.support=-1
		for i in range(run.platforms.size()):
			var tile:Dictionary=run.platforms[i]
			if int(tile.get("lane",0))==int(e.lane) and e.x>=tile.x0 and e.x<=tile.x1 and absf(float(e.y)-float(tile.y))<.01 and tile.kind=="floor":
				run.support=i
				break
		run.section_index=maxi(0,map.sections.size()-1)


func _practice_adjust(chosen:String,rate:float,guard:bool,health:int,allow_save:bool=practice_save_enabled)->void:
	if not practice.authenticated or not active or chapter_loading or story_handoff!=0 or win_save_pending:return
	if not practice_live:
		if run.state not in ["play","pause","magic_select"] or not conversation.is_empty():return
		# Preserve the actual campaign (not a selected replay). Break all
		# dictionary aliases before touching the current, still-running scene.
		practice_restore=campaign_slot().duplicate(true)
		saved=saved.duplicate(true)
		end_selection(true)
		practice_point=100
		practice_live=true
		practice.enabled=true
	practice_save_enabled=allow_save and _practice_eligible(level_id,practice_point)
	practice_speed=rate if rate in [.5,1.,2.] else 1.
	practice_budget=0.
	practice_invincible=guard
	practice_skill=chosen
	_practice_clear()
	if chosen=="none":
		saved.erase("ash_magic")
		saved.erase("ash_stock")
		clear_magic()
		if run.state=="magic_select":run.state="play"
	elif chosen in MAGIC.POOL and (not run.skills is MAGIC or run.skills.equipped!=chosen):
		saved.ash_magic=chosen
		saved.erase("ash_stock")
		clear_magic()
		equip_magic(chosen)
		if run.state=="magic_select":run.state="play"
	if run.state in ["play","pause"]:run.p.hp=clampi(health,1,5)
	_practice_commit()
	hud_view()
	sync_audio()


func _practice_exit(back_to_title:bool=true)->void:
	if not practice_live:return
	if run.arena!=null:
		run.arena.detach(self)
		run.data=map
		if not back_to_title:run.reset()
	practice_live=false
	practice_save_enabled=false
	practice_point=100
	practice.enabled=false
	practice.lock()
	saved=practice_restore
	practice_restore={}
	if level_id==2:
		journey=saved.mage_journey.duplicate(true) if saved.get("mage_journey") is Dictionary else {"met":false,"ending":false,"slain":{}}
	practice_invincible=false
	practice_speed=1.
	practice_budget=0.
	practice_skill=""
	if not conversation.is_empty():
		conversation={}
		conversation_index=0
		hud.dialogue_line={}
	_practice_clear()
	if back_to_title:command("title")
	else:clear_magic()
