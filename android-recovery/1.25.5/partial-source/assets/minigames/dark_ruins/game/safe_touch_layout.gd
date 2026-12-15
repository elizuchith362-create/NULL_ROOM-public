extends "res://minigames/dark_ruins/game/touch_layout.gd"
## Preserve the original position/scale editor and its independent v1 layouts.
func close(hud, commit: bool) -> void:
	if commit:
		var cfg := ConfigFile.new()
		if cfg.load(CONFIG) != OK and FileAccess.file_exists(CONFIG):
			save_failed = true
			return
		cfg.set_value("layout", "version", 1)
		for group in ["stick", "buttons"]:
			if cfg.has_section(group): cfg.erase_section(group)
			for id in draft[group]: cfg.set_value(group, id, draft[group][id])
		if cfg.has_section("tester"):cfg.erase_section("tester")
		for group in tester_draft:cfg.set_value("tester",group,tester_draft[group])
		if preload("res://native_persistence.gd").replace_text(CONFIG, cfg.encode_to_text()) != OK:
			save_failed = true
			return
		saved = draft.duplicate(true)
		tester_saved=tester_draft.duplicate()
		if hud.scheme != mode: hud.command.emit("scheme")
	super.close(hud, false)

# The v1 editor stores a finite set of keys. Keep this optional developer
# key in its own section, in the same atomic transaction as the two layouts.
const TEST_SIZE := Vector2(104,44)
var tester_saved := _tester_load()
var tester_draft:Dictionary={}
var tester_owner:=IDLE
var tester_offset:=Vector2.ZERO

func _tester_load()->Dictionary:
	var cfg:=ConfigFile.new()
	var result:Dictionary={}
	if cfg.load(CONFIG)==OK:
		for group in ["stick","buttons"]:
			if not cfg.has_section_key("tester",group):continue
			var v:Variant=cfg.get_value("tester",group,null)
			if v is Vector2 and v.is_finite():result[group]=v.clamp(Vector2.ZERO,Vector2.ONE)
	return result

func begin(hud)->void:
	tester_draft=tester_saved.duplicate()
	super.begin(hud)

func cancel_drag()->void:
	tester_owner=IDLE
	super.cancel_drag()

func extent(id:String,s:float)->Vector2:
	if id=="tester":return TEST_SIZE*.5
	return super.extent(id,s)

func tester_center(group:String,dim:Vector2)->Vector2:
	var config:=tester_draft if editing else tester_saved
	var center:Vector2=config[group]*dim if config.has(group) else Vector2(dim.x-106.,99.)
	return _fit(center,"tester",1.,dim,centers(group,dim),group)

func _tester_rect(dim:Vector2)->Rect2:
	var factor:=preview.size/dim
	return Rect2(preview.position+(tester_center(mode,dim)-TEST_SIZE*.5)*factor,TEST_SIZE*factor)

func paint(hud,dim:Vector2)->void:
	super.paint(hud,dim)
	if not is_instance_valid(hud.practice_console) or not hud.practice_console.authenticated:return
	var rect:=_tester_rect(dim)
	hud.plate(rect,hud.SHADOW,hud.GOLD if tester_owner!=IDLE else hud.BRONZE,5.,.25)
	var center:=rect.get_center()
	hud.title_text("拖动调试键",center.x,center.y+4.,clampi(int(rect.size.x/6.),10,16),hud.CREME,false)

func handle(hud,event:InputEvent)->void:
	if editing and is_instance_valid(hud.practice_console) and hud.practice_console.authenticated and preview.has_area() and owner==IDLE:
		var mobile:=event is InputEventScreenTouch or event is InputEventScreenDrag
		var mouse:bool=event is InputEventMouseMotion or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT)
		if mobile or (mouse and event.device!=InputEvent.DEVICE_ID_EMULATION):
			var who:int=event.index if mobile else -1
			var at:Vector2=event.position
			var button:=event is InputEventScreenTouch or event is InputEventMouseButton
			if tester_owner!=IDLE:
				if who==tester_owner:
					if button and not event.pressed:tester_owner=IDLE
					elif not button:
						var dim:Vector2=hud.size
						var world:Vector2=(at+tester_offset-preview.position)*dim/preview.size
						tester_draft[mode]=_fit(world,"tester",1.,dim,centers(mode,dim),mode)/dim
					hud.queue_redraw()
				return
			if button and event.pressed and not event.canceled:
				var rect:=_tester_rect(hud.size)
				if rect.has_point(at):
					tester_owner=who
					tester_offset=rect.get_center()-at
					hud.queue_redraw()
					return
				if tools.has("reset") and tools.reset.has_point(at):tester_draft.erase(mode)
	super.handle(hud,event)
