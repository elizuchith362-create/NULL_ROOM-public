extends RefCounted
## Chapter patrols use the reviewed actors directly. This module has no console
## privilege, camera override, alternate save slot, or private physics clock.
const Archer = preload("res://minigames/dark_ruins/game/ruin_archer.gd")
const Ram = preload("res://minigames/dark_ruins/game/ruin_ram.gd")
const Leaper = preload("res://minigames/dark_ruins/game/ruin_leaper.gd")
const Caller = preload("res://minigames/dark_ruins/game/ruin_caller.gd")
const TYPES := {Archer.ID:Archer, Ram.ID:Ram, Leaper.ID:Leaper, Caller.ID:Caller}
const LAST := {Archer.ID:Archer.DEFEAT, Ram.ID:Ram.DEFEAT, Leaper.ID:Leaper.DEFEAT, Caller.ID:Caller.DEFEAT}

# [source slot (-1 appends), actor, foot X, Y, patrol left, right, facing, optional local unfaced HP].
# Keep replacements at the original slot and retain their 's' even if moved:
# loot uses mob_N while the second chapter records kills by 's'. Never sort.
const POSTS := {
	1: [
		[2, Ram.ID, 2660, 0, 2628, 2692, -1],
		[7, Archer.ID, 6060, 0, 5994, 6130, -1, 3.0],
	],
	2: [
		[0, Archer.ID, 697, -14, 622, 772, -1, 3.0],
		[4, Ram.ID, 2522, 0, 2492, 2552, -1],
		[5, Archer.ID, 4062, -26, 3990, 4134, -1, 3.0],
		[9, Ram.ID, 6054, 0, 6030, 6078, -1],
		[12, Archer.ID, 8758.075, -84, 8694.075, 8838.075, -1, 4.0],
		[16, Ram.ID, 11296.075, 0, 11270.075, 11322.075, -1],
	],
	3: [
		[1, Archer.ID, 846, 0, 694, 926, -1, 4.5],
		[-1, Ram.ID, 2188, 0, 2114, 2244, -1],
		[-1, Leaper.ID, 4926, -29, 4789, 4994, 1],
		[4, Archer.ID, 5654, -34, 5464, 5750, -1, 4.5],
		[6, Ram.ID, 7864, -37, 7692, 7940, -1],
		[-1, Archer.ID, 10277, -29, 10194, 10312, -1, 4.5],
		[10, Ram.ID, 13024, -29, 12848, 13056, -1],
	],
	4: [
		[-1, Ram.ID, 556, 0, 526, 597, 1],
		[0, Archer.ID, 1374, 0, 1268, 1472, -1, 4.0],
		[-1, Leaper.ID, 2864, -116, 2810, 2900, 1],
		[-1, Ram.ID, 4156, -2, 4136, 4214, 1],
		[-1, Archer.ID, 5172, -2, 5064, 5192, 1, 4.0],
	],
	5: [
		[-1, Leaper.ID, 975, 30, 885, 1028, 1],
		[1, Archer.ID, 1858, -16, 1787, 1889, -1, 4.0],
		[2, Ram.ID, 2936, 0, 2866, 2960, -1],
		[4, Ram.ID, 5353, -68, 5218, 5394, -1],
		[5, Leaper.ID, 5620, -78, 5513, 5678, 1],
		[7, Archer.ID, 6689, 0, 6593, 6716, -1, 4.0],
	],
	6: [
		[0, Archer.ID, 721, 0, 579, 823, -1, 3.0],
		[2, Ram.ID, 3597, 0, 3513, 3645, -1],
		[-1, Caller.ID, 4577, 0, 4563, 4591, -1],
		[37, Leaper.ID, 5935, 0, 5854, 5989, -1],
		[6, Archer.ID, 8523, 39, 8408, 8636, -1, 4.0],
		[9, Ram.ID, 11440, -126, 11348, 11501, -1],
		[11, Leaper.ID, 13131, -81, 13043, 13193, -1],
		[14, Archer.ID, 16325, -165, 16190, 16431, -1, 3.5],
		[16, Ram.ID, 18049, -123, 17930, 18107, -1],
		[18, Leaper.ID, 20843, -166, 20759, 20902, -1],
		[21, Archer.ID, 23718, -246, 23614, 23816, -1, 4.0],
		[24, Ram.ID, 26760, -251, 26683, 26818, -1],
		[25, Leaper.ID, 27868, -294, 27774, 27931, -1],
		[27, Archer.ID, 30461, -338, 30298, 30582, -1, 4.0],
		[30, Leaper.ID, 33799, -382, 33699, 33866, -1],
		[-1, Caller.ID, 35395, -425, 35381, 35409, -1],
		[35, Ram.ID, 37871, -468, 37760, 37927, -1],
		[44, Archer.ID, 39538, -513, 39393, 39643, -1, 3.5],

		# Append only: the 47 existing map slots, including both callers,
		# keep their coin/snapshot identities. These reserves answer in their
		# actual attack roles, not as new faceless infantry.
		# Lamp street: split the reserve across the flat road and its curb.
		[-1, Leaper.ID, 4742, 0, 4725, 4759, -1],
		[-1, Ram.ID, 4871, 0, 4861, 4886, -1],
		[-1, Archer.ID, 4937, -44, 4921, 4956, -1, 4.0],
		# Wind bridge: ground troops rally on the abutment, before the gap.
		[-1, Archer.ID, 35423, -425, 35416, 35431, -1, 4.0],
		[-1, Leaper.ID, 35555, -425, 35542, 35569, -1],
		[-1, Ram.ID, 35664, -425, 35655, 35678, -1],
		# A few separate encounters between the lifts, ravines and boss gate.
		[-1, Archer.ID, 11019, -81, 10968, 11071, -1, 4.0],
		[-1, Ram.ID, 16019, -165, 15956, 16082, -1],
		[-1, Leaper.ID, 24255, -207, 24190, 24312, -1],
		[-1, Archer.ID, 38246, -468, 38174, 38305, -1, 4.0],
	],
}

# Bind by world surface, not by a fragile terrain index: a new decoration or
# an unrelated platform earlier in the route cannot move this patrol.
static func _ground(data:Dictionary, row:Array) -> Dictionary:
	for t:Dictionary in data.platforms:
		if t.kind not in ["floor","shelf"] or absf(t.y-row[3])>.01:continue
		if t.x0<=row[4]+.01 and t.x1>=row[5]-.01:return t
	return {}

static func populate(data:Dictionary) -> void:
	# The first map predates 'id'. Isolated trials and physics fixtures are
	# not chapter maps; probes must retain their exact supplied roster.
	if not data.has("seed") or not data.has("regions") or data.has("patrol_ids"):return
	var level:=int(data.get("id",1))
	if not POSTS.has(level) and not data.has("patrol_posts"):return
	# An authored chapter can move posts together with its floor geometry.
	# Missing overrides retain release defaults; [] explicitly posts no extras.
	var posts:Array=data.get("patrol_posts",POSTS.get(level,[]))
	var units:Array=data.enemies.duplicate()
	var kinds:Array[String]=[]
	for row:Array in posts:
		var slot:int=row[0]
		var kind:String=row[1]
		var tile:=_ground(data,row)
		if tile.is_empty() or slot>=data.enemies.size() or (slot>=0 and owns(units[slot])):
			push_error("Unbound patrol: chapter %d, %s at %s"%[level,kind,row[2]])
			return
		var fresh:Dictionary
		if kind==Archer.ID:
			fresh=Archer.spawn(row[2],tile.y,row[4],row[5],row[6],-1.,tile.lane,row[7])
		else:
			fresh=TYPES[kind].spawn(row[2],tile.y,row[4],row[5],row[6])
		fresh.lane=tile.lane
		if slot>=0:
			fresh.s=units[slot].s
			units[slot]=fresh
		else:
			fresh.s=100000.+units.size()
			units.append(fresh)
		if kind not in kinds:kinds.append(kind)
	data.enemies=units
	data.patrol_ids=kinds

static func owns(m:Dictionary) -> bool:
	return TYPES.has(m.get("kind",""))

static func awake(m:Dictionary) -> bool:
	return m.get("rally_active",false) or (m.get("hunter_alert",false) and owns(m))

static func fading(m:Dictionary) -> bool:
	return int(m.get("death_age",0))<int(LAST.get(m.get("kind",""),0))

# Restoring a recorded kill or clearing a post through the mage isn't a new
# kill: no re-playing the fall, dropping another coin, or sounding the ram.
static func dismiss(m:Dictionary) -> void:
	m.hp=0
	if owns(m):m.death_age=LAST[m.kind]

static func reset_events(r) -> void:
	r.archer_shots.clear()
	r.archer_cues.clear()
	if r.has_meta(Caller.QUEUE):r.remove_meta(Caller.QUEUE)
	if r.has_meta(Caller.RALLY.PENDING):r.remove_meta(Caller.RALLY.PENDING)

static func drive(r,m:Dictionary) -> bool:
	# The rally must see *all* eligible original actors, not just these four.
	if m.hp>0 and m.get("rally_active",false) and Caller.step_rally(r,m):return true
	var actor= TYPES.get(m.get("kind",""))
	if actor==null:return false
	actor.step(r,m)
	return true

static func advance(r) -> void:
	# Once per simulation tick, never once per archer/caller. In particular
	# a projectile already in flight outlives its original shooter.
	if not r.archer_shots.is_empty():Archer.advance(r)
	if r.has_meta(Caller.RALLY.PENDING):Caller.advance(r)

static func paint_member(host,e:Sprite3D,cue:Sprite3D,m:Dictionary,at:Vector2) -> bool:
	var actor=TYPES.get(m.get("kind",""))
	if actor==null:return false
	actor.paint(host,e,cue,m,at)
	return true

static func paint_extras(host,r) -> void:
	Archer.paint_shots(host,r)

static func flush(sfx,r,enabled:bool) -> void:
	for kind:String in r.data.get("patrol_ids",[]):
		TYPES[kind].flush(sfx,r,enabled)

# The optional trial borrows the same cue names while active. Lend them to
# normal chapters only during play. Release by stream identity on title;
# never overwrite or remove an unrelated bank entry.
var clips:Dictionary={}
func open_field(sfx,host,data:Dictionary) -> void:
	for kind:String in data.get("patrol_ids",[]):
		var actor=TYPES[kind]
		var labels:Dictionary=actor.CUE_LABELS
		if not clips.has(labels.keys()[0]):
			for key:String in labels:
				if sfx.bank.has(key):
					push_error("Duplicate campaign cue: "+key)
					return
			actor.install(sfx)
			for key:String in labels:
				if sfx.bank.has(key):clips[key]=sfx.bank[key]
				else:push_error("Missing campaign cue: "+key)
		# Prepare only this chapter's art before control returns to the player.
		if kind==Archer.ID:Archer._ink(host)._prepare(host)
		elif kind==Ram.ID:Ram.Art.prepare(host)
		else:actor.prepare(host)

func close_field(sfx,host) -> void:
	if clips.is_empty():return
	for player in sfx.get_children():
		if player is AudioStreamPlayer and player.stream!=null and clips.find_key(player.stream)!=null:
			player.stop()
			player.stream=null
	for key:String in clips:
		if sfx.bank.get(key)==clips[key]:sfx.bank.erase(key)
	clips.clear()
	Archer.reset(host)
