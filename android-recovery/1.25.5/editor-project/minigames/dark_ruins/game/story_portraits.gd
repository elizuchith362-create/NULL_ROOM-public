extends RefCounted
## Both portrait UIs share the same ID and source, independently of combat art.
const HERO_IDS := ["neutral", "wary", "surprise", "resolve", "smile",
	"tired", "thoughtful", "concerned", "relieved", "playful"]
const GRAPH_IDS := ["", "none", "mage"] + HERO_IDS
const ART := "res://minigames/dark_ruins/art/"
const RETOUCHED := ART+"dialogue_portraits/"
const OPENING_DIR := "res://minigames/dark_ruins/game/intro_portrait_"
const OPENING_IDS := ["smile","tired","resolve"]
const LEGACY_SHEET := ART+"hero_dialogue_expressions.png"
const LEGACY_ORDER := ["wary", "surprise", "resolve", "smile", "neutral"]
const LEGACY_NEUTRAL := ART+"hero_dialogue.png"
const MAX_PNG_BYTES := 8*1024*1024
# Share decoded PNGs while either portrait view is using them, without
# pinning every expression globally for the lifetime of the game.
static var _shared: Dictionary[String, WeakRef] = {}

var resolved_id := "neutral"
var _cache: Dictionary[String, Texture2D] = {}
var _sheet: Texture2D
var _read_sheet := false

func clear() -> void:
	_cache.clear()
	_sheet = null
	_read_sheet = false
	resolved_id = "neutral"

static func _texture(path:String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null

func for_graph(key:String, opening:=false) -> Texture2D:
	if key == "mage":
		if not _cache.has(key):
			_cache[key] = _texture(ART+"mage_dialogue.png")
		return _cache[key]
	if key not in HERO_IDS:
		return null
	if opening and key in OPENING_IDS:
		var special := "opening:"+key
		if not _cache.has(special):
			_cache[special] = _png(OPENING_DIR+key+".png")
		if _cache[special]:
			resolved_id = key
			return _cache[special]
	return for_hero(key)

func for_hero(key:String) -> Texture2D:
	if key not in HERO_IDS:
		key = "neutral"
	var image := _expression(key)
	resolved_id = key
	if not image and key != "neutral":
		resolved_id = "neutral"
		image = _expression("neutral")
	return image

func _expression(key:String) -> Texture2D:
	if not _cache.has(key):
		var image := _png(RETOUCHED+key+".png")
		# The historical export remains readable if a new portrait is missing.
		# IDs for new expressions intentionally do not alias different old faces.
		if not image:
			image = _legacy(key)
		_cache[key] = image
	return _cache[key]

static func _png(path:String) -> Texture2D:
	if _shared.has(path):
		var cached := _shared[path].get_ref() as Texture2D
		if cached:
			return cached
	# The Android sparse pack carries raw PNG files; no extra Godot
	# import table or generated UID is needed for the new portraits.
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() <= 0 or file.get_length() > MAX_PNG_BYTES:
		return null
	var pixels := Image.new()
	if pixels.load_png_from_buffer(file.get_buffer(file.get_length())) != OK:
		return null
	var texture := ImageTexture.create_from_image(pixels)
	if texture:
		_shared[path] = weakref(texture)
	return texture

func _legacy(key:String) -> Texture2D:
	var index := LEGACY_ORDER.find(key)
	if index < 0:
		return null
	if not _read_sheet:
		_sheet = _texture(LEGACY_SHEET)
		_read_sheet = true
	if _sheet:
		var size:Vector2 = _sheet.get_size()
		var rows := 3 if is_equal_approx(size.y,size.x*2.25) else 2
		if index < 2*rows:
			var cell := (size / Vector2(2,rows)).floor()
			var image := AtlasTexture.new()
			image.atlas = _sheet
			image.region = Rect2(Vector2(index%2,index>>1)*cell,cell)
			image.filter_clip = true
			return image
	return _texture(LEGACY_NEUTRAL) if key == "neutral" else null
