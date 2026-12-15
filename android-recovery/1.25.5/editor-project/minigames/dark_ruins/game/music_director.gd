extends Node
## One score per DARK RUINS instance. Never mute or adjust the shared Master:
## the bedroom and the mirror cutscene also use it.
const DIR := "res://minigames/dark_ruins/audio/music/"
const THEMES := {1:"forest", 2:"deep", 3:"ash", 4:"wind", 5:"storm"}
# New performances are premixed offline. A transition uses two Ogg decoders
# at most; there is no parallel stem player, DSP bus or permanent room loop.
const EDITS := ["title","forest","deep","mage","danger","lamp","nave","rampart","oath","ascent","summit"]
const GAINS := {
	"title":-4.5, "forest":-6., "deep":-6.25, "mage":-5., "ash":-6., "wind":-5.5,
	"storm":-6., "village":-5.75, "danger":-4.75, "lamp":-5.75, "nave":-6.,
	"rampart":-5.75, "oath":-4.25, "ascent":-6., "summit":-6.75,
	"victory":-5.5, "defeat":-6.
}
const ENDINGS := ["victory", "defeat"]
# Fixed 60 Hz simulation ticks. Ordinary encounters need a sustained exchange;
# a real pursuit (including the forest-door ambush) should register sooner.
const EXCHANGE := 74
const CHASE := 16
const RECOVERY_GAP := 34
const RELEASE := 156
const VILLAGE_SECTION := 5 # Storm route, sixth region (rainy village entrance).
const HALL := 2
const BRIDGE := 4
const TOWER := 6
const RETREAT := 54.
const TOP_REACH := 184.

var current := ""
var closed := false
var _players: Array[AudioStreamPlayer] = []
var _names := ["", ""]
var _gain := [0., 0.]
var _positions: Dictionary = {}
var _restarting := false
var _missing: Dictionary = {}
var _fade := .8
var _duck := 0.
var _in_village := false
var _town := 0.
var _engaged := 0
var _pursued := 0
var _quiet := 0
var _danger := 0
var _district := 0
var _summit := false
var _hit_hold := 0.
var _hit_duck := 0.
var _recent: Dictionary = {}

func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "Deck%d" % (i+1)
		player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		player.volume_db = -80.
		add_child(player)
		_players.append(player)

func reset_encounter(fresh := false) -> void:
	closed = false
	# A new chapter or an explicit replay starts on bar one. Continue,
	# checkpoint retries and temporary combat/dialogue cues keep the phrase.
	if fresh:
		_positions.clear()
		_restarting = true
		if current != "title": current = ""
	_in_village = false
	_town = 0.
	_district = 0
	_summit = false
	_hit_hold = 0.
	_hit_duck = 0.
	_positions.erase("oath")
	_positions.erase("danger")
	_clear_combat()

func _clear_combat() -> void:
	_engaged = 0
	_pursued = 0
	_quiet = 0
	_danger = 0

func close() -> void:
	closed = true
	_restarting = false
	for i in _players.size():
		if not is_instance_valid(_players[i]): continue
		_players[i].stop()
		_players[i].stream = null
		_names[i] = ""
		_gain[i] = 0.
	_positions.clear()
	_recent.clear()
	current = ""
	_duck = 0.

func _exit_tree() -> void:
	close()

func _pressure(run) -> int:
	# A hit without a living nearby adversary (e.g. a ranged kill) is not
	# enough to begin a battle. Trap damage and empty swings never qualify.
	var contact := false
	for hit: Dictionary in run.damage_events:
		if hit.source == "melee" or (hit.target == "enemy" and absf(hit.at.x-run.p.x) < 68.):
			contact = true
			break
	var trading := false
	for m: Dictionary in run.mobs:
		if m.hp <= 0 or m.lane != run.p.lane or absf(m.y-run.p.y) > 80.: continue
		var dx: float = run.p.x-m.x
		if absf(dx) > 192.: continue
		var attacking: bool = m.mode in ["windup", "strike"]
		# hunter_alert remains set behind pits; require motion toward the hero
		# or a committed strike, not just an old flag or a recoil velocity.
		if m.get("hunter_alert", false):
			if attacking or (m.mode in ["patrol","leap"] and m.vx*signf(dx) > .72): return 2
		if (attacking and absf(dx) <= 84.) or (contact and absf(dx) <= 70.): trading = true
	return 1 if trading else 0

func watch(run) -> void:
	if run.state != "play": return
	# A small, short instrumental dip leaves the hit transient and telegraphs
	# readable without changing any SFX level or pausing the actual score.
	if not run.damage_events.is_empty(): _hit_hold = .095
	var pressure := _pressure(run)
	if pressure == 0:
		_pursued = 0
		_danger = maxi(0, _danger - 1)
		if _engaged > 0:
			_quiet += 1
			if _quiet > RECOVERY_GAP:
				_quiet = 0
				_engaged = 0
		return
	# Recovery counts only when the exchange actually resumes, never after
	# the last strike. This keeps a single ordinary enemy from hijacking a song.
	_engaged = mini(EXCHANGE, _engaged + 1 + _quiet)
	_quiet = 0
	_pursued = mini(CHASE, _pursued + 1) if pressure == 2 else 0
	if _danger > 0 or _engaged >= EXCHANGE or _pursued >= CHASE: _danger = RELEASE

func _district_score(run, watcher) -> String:
	# The boss proxy is removed from mobs before watch(). Listen to its
	# actual state, never to a position-only arena rectangle.
	var phase: String = watcher.phase if watcher != null else "dormant"
	if phase not in ["dormant", "fallen"]:
		_clear_combat()
		return "oath"
	var sections: Array = run.data.get("sections", [])
	if sections.size() > TOWER:
		for idx: int in [TOWER, BRIDGE, HALL, 0]:
			if idx == 0 or run.p.x >= sections[idx].x - (RETREAT if _district >= idx else 0.):
				_district = idx
				break
	if _district == TOWER or (phase == "fallen" and sections.size() > 5 and run.p.x >= sections[5].x - RETREAT):
		_clear_combat()
		# The shaft doubles back horizontally; its final four landings are
		# defined by HEIGHT. Allow one missed step before backing out.
		_summit = _district == TOWER and run.p.y <= run.data.exit.y + TOP_REACH + (55. if _summit else 0.)
		return "summit" if _summit else "ascent"
	_summit = false
	if _danger > 0: return "danger"
	if _district == BRIDGE: return "rampart"
	if _district == HALL: return "nave"
	return "lamp"

func _cue(run, chapter: int, mage := false, watcher = null) -> String:
	match run.state:
		"title": return "title"
		"won": return "victory"
		"dead": return "defeat"
	if mage: return "mage"
	if chapter == 5 and run.data.get("sections", []).size() > VILLAGE_SECTION:
		# From the first glimpse of roofs in 林外旧路 until 雨中村口.
		# The existing weather/effects belong to the level, not these decks.
		var edge: float = run.data.sections[VILLAGE_SECTION].x
		var road: float = run.data.sections[VILLAGE_SECTION-1].x
		_town = smoothstep(lerpf(road, edge, .38), edge, run.p.x)
		_in_village = _town >= (.40 if _in_village else .60)
	else:
		_town = 0.
		_in_village = false
	if chapter == 6: return _district_score(run, watcher)
	if _danger > 0: return "danger"
	if _in_village: return "village"
	return THEMES.get(chapter, "forest")

func _volume(key: String) -> float:
	return GAINS.get(key, -6.)

func _clip(path: String) -> AudioStreamOggVorbis:
	if _recent.has(path): return _recent[path]
	var clip: AudioStreamOggVorbis
	# Both editor reimports and a raw overlay in the signed mobile pack.
	if FileAccess.file_exists(path+".import") and ResourceLoader.exists(path):
		clip = load(path) as AudioStreamOggVorbis
	elif FileAccess.file_exists(path):
		clip = AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(path))
	elif ResourceLoader.exists(path):
		clip = load(path) as AudioStreamOggVorbis
	if clip != null:
		if _recent.size() >= 4: _recent.erase(_recent.keys()[0])
		_recent[path] = clip
	return clip

func _start(i: int, key: String) -> bool:
	var path := DIR + ("score2/" if key in EDITS else "") + key + ".ogg"
	var clip := _clip(path)
	if clip == null:
		_missing[key] = true
		push_warning("Missing DARK RUINS music: "+path)
		return false
	clip.loop = key not in ENDINGS
	var deck := _players[i]
	deck.stream = clip
	deck.volume_db = -80.
	_names[i] = key
	_gain[i] = 0.
	# Continue the exploration phrase rather than replay its first bar
	# whenever the player defeats another enemy.
	deck.play(fposmod(float(_positions.get(key, 0.)), maxf(.01, clip.get_length())))
	return true

func _mix(step: float, landscape := false) -> void:
	for i in 2:
		var deck := _players[i]
		if deck.stream == null or (_restarting and _names[i] == "title"): continue
		var incoming: bool = _names[i] == current
		var target := 1. if incoming else 0.
		if landscape: target = _town if _names[i] == "village" else 1.-_town
		_gain[i] = move_toward(_gain[i], target, step)
		if target == 0. and _gain[i] == 0.:
			if not _restarting and _names[i] not in ENDINGS and _names[i] not in ["oath","title"]:
				_positions[_names[i]] = deck.get_playback_position()
			deck.stop()
			deck.stream = null
			_names[i] = ""
			continue
		# Sine/cosine gains keep the perceived level stable over the blend.
		var volume := _volume(_names[i]) + _duck + _hit_duck + linear_to_db(maxf(.0001, sin(_gain[i]*PI*.5)))
		if not is_equal_approx(volume, deck.volume_db): deck.volume_db = volume

func update_score(run, chapter: int, audible: bool, talking: bool, delta: float) -> void:
	if closed: return
	var pause: bool = not audible or run.state == "pause"
	for deck in _players:
		if deck.stream != null and deck.stream_paused != pause: deck.stream_paused = pause
	if pause: return
	var dt := clampf(delta, 0., .1)
	if _restarting:
		# A fast title → replay can leave the previous performance on a
		# fading deck. Retire it without saving its time or cutting the title.
		_mix(dt/.09)
		_restarting = _names[0] not in ["", "title"] or _names[1] not in ["", "title"]
		if _restarting: return
	# The simulation freezes during a conversation. Do not freeze *battle*
	# there too: clear its grace period and let the location speak underneath.
	if talking or run.state == "magic_select": _clear_combat()
	var host := get_parent()
	var mage: bool = talking and host != null and "conversation" in host and host.conversation.get("kind","") in ["first","second","ash_mage"]
	var watcher = host.watcher if chapter == 6 and host != null and "watcher" in host else null
	var key := _cue(run, chapter, mage, watcher)
	var duck := -7.5 if talking else (-5. if run.state == "magic_select" else 0.)
	if watcher != null and run.state == "play" and not talking:
		if watcher.phase == "intro": duck = -3.
		elif watcher.phase == "fallen" and watcher.frames > 0: duck = -4.
	if run.state != "play" or talking: _hit_hold = 0.
	_hit_duck = move_toward(_hit_duck, -1.8 if _hit_hold > 0. else 0., dt*(60. if _hit_hold > 0. else 8.))
	_hit_hold = maxf(0., _hit_hold-dt)
	var rate := 35. if run.state in ["won","dead"] else (22. if duck < _duck else 9.)
	_duck = move_toward(_duck, duck, dt * rate)
	# The stretch from the last gap to the eaves is a continuous spatial
	# blend. Stop walking and the mix stays there; retreat and it reverses.
	if _town > 0. and _town < 1. and key in ["storm","village"] and current in ["storm","village"]:
		var other := "village" if current == "storm" else "storm"
		var free := _names.find("")
		if free >= 0 and not _missing.has(other): _start(free, other)
		if _names.has(other):
			current = key
			_fade = 1.05
			_mix(dt/_fade, true)
			return
	if key != current and not _missing.has(key):
		if not _names.has(key):
			var free := _names.find("")
			if free < 0:
				# Three rapid changes (e.g. a lethal hit while entering a fight):
				# finish the previous blend quickly, never cut a sounding deck.
				_mix(dt/.09)
				return
			if not _start(free, key): return
		_fade = 1.28
		if key in ENDINGS: _fade = .24
		elif current in ENDINGS or current == "": _fade = .6
		elif talking and current in ["danger","oath"]: _fade = .45
		elif key == "oath": _fade = .75
		elif current == "oath": _fade = .95
		elif key == "mage": _fade = .85
		elif current == "mage": _fade = 1.45
		elif key in ["nave","rampart","ascent","summit"] and current != "danger": _fade = 2.35
		elif key == "danger": _fade = .95
		elif current == "danger" or key == "village" or current == "village": _fade = 2.2
		current = key
	_mix(dt/_fade)
