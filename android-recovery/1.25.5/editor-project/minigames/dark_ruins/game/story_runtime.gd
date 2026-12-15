extends RefCounted
## Declarative dialogue router. Narrative content can only choose a page, an
## existing cue or a branch. Gameplay effects remain in the original host.
const Store := preload("res://native_persistence.gd")
const DIR := "res://minigames/dark_ruins/game/"
const CONTENT := DIR+"story_graph.json"
const INTRO := DIR+"story_intro.json"
const FORMAT := "nullroom.story/1"
const HOOKS := {
	"mini":["mini_intro","mini_mage_first","mini_mage_ending","mini_mage_ash","mini_exit"],
	"room":["room_clock","room_books","room_window","room_drawer_open","room_drawer_close","room_desk","room_bed","room_door","room_lamp_on","room_lamp_off","room_wardrobe_open","room_wardrobe_close","room_curtain_up","room_curtain_down","room_mirror"]
}
const CONDITIONS := {"room":["mirror_broken","lamp_on","curtain_up","wardrobe_open"],"mini":["level","has_skill","mage_met","all_slain"]}
const CUES := {"mini":["","mark","step","jump","land","gate","omen"],"room":["","clock","drawer","door_lock","lamp_switch","wardrobe","wardrobe_close","curtain_raise","curtain_lower","mirror"]}
const PORTRAITS := preload("res://minigames/dark_ruins/game/story_portraits.gd").GRAPH_IDS
const MAX_BYTES := 8388608
var intro_indexed:=false
var indexed := false
var by_hook := {}
var host:Node
var layer:CanvasLayer
var backdrop:Control
var folio:Control
var event := {}
var pages := {}
var current := {}
var blocked := false
var last_scene := ""
var _stepping := false

static func _number(v:Variant,cap:float)->bool:
	return (v is float or v is int) and is_finite(v) and v>=0.0 and v<=cap

static func _text(v:Variant,cap:int,nonempty:=false)->bool:
	return v is String and v.length()<=cap and (not nonempty or not v.strip_edges().is_empty())

static func validate_graph(doc:Variant)->String:
	if not doc is Dictionary or doc.get("format")!=FORMAT or not doc.get("events") is Array or doc.events.size()>256:return "format/events"
	var ids:={}
	for e:Variant in doc.events:
		if not e is Dictionary or not _text(e.get("id"),64,true) or ids.has(e.id):return "event id"
		ids[e.id]=true
		var problem:=_validate_event(e)
		if not problem.is_empty():return str(e.id)+": "+problem
	return ""

static func _validate_event(e:Dictionary)->String:
	if not _text(e.get("title"),64,true) or not e.get("scope") in ["room","mini"] or not e.get("trigger") is Dictionary:return "scope/title/trigger"
	var t:Dictionary=e.trigger
	if not t.get("hook") in HOOKS[e.scope] or not t.get("once") is bool or not t.get("conditions") is Array:return "hook"
	for c:Variant in t.conditions:
		if not c is Dictionary or not c.get("key") in CONDITIONS[e.scope] or not c.get("op") in ["eq","neq"]:return "condition"
		if c.key=="level":
			if not _number(c.get("value"),6.) or c.value<1 or int(c.value)!=c.value:return "level"
		elif not c.get("value") is bool:return "condition value"
	if not e.get("presentation") in ["story","dialogue","toast"] or (e.scope=="mini" and e.presentation=="toast"):return "presentation"
	if t.hook=="mini_intro" and (e.presentation!="story" or not t.once):return "intro"
	if not e.get("nodes") is Array or e.nodes.is_empty() or e.nodes.size()>256:return "nodes"
	var links:={}
	for n:Variant in e.nodes:
		if not n is Dictionary or not _text(n.get("id"),64,true) or links.has(n.id):return "node id"
		if not _text(n.get("speaker"),24) or not _text(n.get("body"),800,true):return str(n.id)+" speaker/body"
		if not _number(n.get("typeMs"),250.) or int(n.typeMs)!=n.typeMs or not _number(n.get("wait"),60.):return str(n.id)+" timing"
		if not n.get("portrait") in PORTRAITS or not n.get("sfx") in CUES[e.scope]:return str(n.id)+" cue/portrait"
		var scene:Variant=n.get("scene","")
		if scene!="" and (e.scope!="mini" or not scene in ["town","forest"]):return str(n.id)+" scene"
		if not n.get("choices") is Array or n.choices.size()>3 or (e.presentation=="toast" and not n.choices.is_empty()):return "choices"
		links[n.id]=[]
		for ch:Variant in n.choices:
			if not ch is Dictionary or not _text(ch.get("label"),60,true) or not ch.has("next"):return "choice"
			if ch.next!=null:links[n.id].append(ch.next)
		if n.choices.is_empty():
			if not n.has("next"):return str(n.id)+" next"
			if n.next!=null:links[n.id].append(n.next)
	if not _text(e.get("entry"),64,true) or not links.has(e.entry):return "entry"
	# A bounded, iterative traversal also rejects cyclic or unreachable pages.
	var incoming:={}
	for key in links:incoming[key]=0
	for edges:Array in links.values():
		for dest in edges:
			if not _text(dest,64,true) or not links.has(dest):return "missing target"
			incoming[dest]+=1
	var queue:Array=[e.entry]
	if incoming[e.entry]!=0:return "cycle through entry"
	var visited:=0
	while not queue.is_empty():
		var at:String=queue.pop_back()
		visited+=1
		for dest in links[at]:
			incoming[dest]-=1
			if incoming[dest]==0:queue.append(dest)
	return "" if visited==links.size() else "cycle or orphan"

static func _read(path:String)->Variant:
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:return null
	var data:=JSON.new()
	if data.parse(f.get_as_text())!=OK:return null
	return data.data

func _index(path:String)->void:
	var doc:Variant=_read(path)
	var error:=validate_graph(doc)
	if not error.is_empty():
		push_warning("Story content rejected: "+path+" "+error)
		return
	for e:Dictionary in doc.events:
		var hook:String=e.trigger.hook
		if not by_hook.has(hook):by_hook[hook]=[]
		by_hook[hook].append(e)

static func _flag(item:Dictionary)->String:
	# Keep the intro a campaign-wide milestone even when its edit ID changes.
	return "mini_intro" if item.trigger.hook=="mini_intro" else ("event_"+str(item.id).sha256_text())

func find_event(hook:String,context:Dictionary)->Dictionary:
	if not indexed:
		indexed=true
		if FileAccess.file_exists(CONTENT):_index(CONTENT)
	if hook=="mini_intro" and not intro_indexed:
		intro_indexed=true
		_index(INTRO)
	if not by_hook.has(hook):return {}
	var cfg:ConfigFile
	for item:Dictionary in by_hook[hook]:
		var match_all:=true
		for condition:Dictionary in item.trigger.conditions:
			if not context.has(condition.key) or (context[condition.key]==condition.value)!=(condition.op=="eq"):
				match_all=false
				break
		if not match_all:continue
		if item.trigger.once:
			if not cfg:cfg=Store.read_room_state()
			if cfg.get_value("story_events",_flag(item),false)==true:continue
		return item
	return {}

func start(owner:Node,hook:String,context:Dictionary)->bool:
	if blocked:return false
	cancel_toast()
	var selected:=find_event(hook,context)
	if selected.is_empty():return false
	var ui_script:=load(DIR+"story_folio.gd") as Script
	if not ui_script or not ui_script.can_instantiate():return false
	var scene_script:Script
	var uses_scene:bool=selected.nodes.any(func(n:Dictionary)->bool:return n.get("scene","")!="")
	if uses_scene:
		scene_script=load(DIR+"story_intro_scene.gd") as Script
		if not scene_script or not scene_script.can_instantiate():return false
	host=owner
	event=selected
	for page:Dictionary in selected.nodes:pages[page.id]=page
	blocked=event.presentation!="toast"
	layer=CanvasLayer.new()
	layer.name="AuthoredStory"
	layer.layer=90 if blocked else 19
	owner.add_child(layer)
	if uses_scene:
		backdrop=scene_script.new()
		layer.add_child(backdrop)
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.install(owner)
	folio=ui_script.new()
	layer.add_child(folio)
	folio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	folio.install(owner)
	folio.advanced.connect(_advance)
	_show(event.entry)
	return true

func _show(id:String)->void:
	current=pages[id].duplicate(true)
	current.erase("_preface")
	current.erase("_portrait_theme")
	var scene:String=current.get("scene","")
	var is_opening:bool = event.id=="mini_intro" and event.scope=="mini" and event.trigger.hook=="mini_intro" and event.presentation=="story" and scene in ["town","forest"]
	if is_opening:current._portrait_theme="opening"
	if is_instance_valid(backdrop):
		backdrop.visible=scene!=""
		if backdrop.visible:
			if scene!=last_scene:current._preface=0.5
			backdrop.present(current)
			if is_opening and backdrop.has_method("preface_seconds"):
				current._preface=maxf(float(current.get("_preface",0.0)),backdrop.preface_seconds(current))
		last_scene=scene
	folio.show_line(current,event.presentation)
	if not current.sfx.is_empty():host._story_cue(current.sfx)

func _advance(index:int)->void:
	if _stepping or event.is_empty():return
	var dest:Variant=current.get("next")
	if not current.choices.is_empty():
		if index<0 or index>=current.choices.size():return
		dest=current.choices[index].next
	elif index!=-1:return
	_stepping=true
	if dest==null:
		_end(true)
	else:
		_show(dest)
	_stepping=false

func cancel_toast()->void:
	if not blocked and not event.is_empty():_end(false)

func _end(completed:bool)->void:
	var receiver:=host
	var previous:=event
	var modal:=blocked
	folio.dismiss()
	if is_instance_valid(backdrop):backdrop.finish()
	layer.hide()
	layer.queue_free()
	layer=null
	folio=null
	backdrop=null
	host=null
	event={}
	pages={}
	current={}
	last_scene=""
	blocked=false
	var marked:=true
	if completed and previous.trigger.once:
		if not Store.set_room_state("story_events",_flag(previous),true):
			marked=false
			push_warning("Story completion not saved. The event will remain eligible.")
	if modal:
		if previous.scope=="mini":receiver._story_closed(previous.trigger.hook,marked)
		else:receiver._story_closed(previous.trigger.hook)
