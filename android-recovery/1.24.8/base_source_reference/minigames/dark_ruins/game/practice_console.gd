extends Control
const Trial=preload("res://minigames/dark_ruins/game/ruin_arena.gd")
var trial_picker:OptionButton
var trial_pair:OptionButton
var trial_cue:OptionButton
var trial_gain:OptionButton
var trial_audio:AudioStreamPlayer
var trial_bank:Dictionary={}
var trial_start:Button
var trial_listen:Button
const PASSWORD_DIGEST := "384fde3636e6e01e0194d2976d8f26410af3e846e573379cb1a09e2f0752d8cc"
const TITLES := ["第 1 关 · 晨雾森林", "第 2 关 · 深林", "第 3 关 · 灰烬", "第 4 关 · 风林", "第 5 关 · 暴雨村镇", "第 6 关 · 守望者"]
const GOLD := Color("#e8c685")
const LIGHT := Color("#f8edd4")
const PALE := Color("#c3cbbe")
const NAME := "测试工具"
var game:Node
var mode:=""
var authenticated:=false
var press_count:=0
var last_press:=-10000
var mouse_held:=false
var finger:=-1
var stack:VBoxContainer
var card:PanelContainer
var secret_input:LineEdit
var error_label:Label
var level:OptionButton
var point:OptionButton
var skill:OptionButton
var speed:OptionButton
var shield:CheckButton
var life:OptionButton
var allow_save:CheckButton
var status:Label
var menu_button:Button
var enabled:=false

func install(g:Node, layer:Node)->void:
	game=g
	layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	menu_button=Button.new()
	menu_button.text=NAME
	style_button(menu_button)
	add_child(menu_button)
	menu_button.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	menu_button.offset_left=-174
	menu_button.offset_right=-64
	menu_button.offset_top=70
	menu_button.offset_bottom=106
	menu_button.pressed.connect(func():
		if enabled and authenticated and (game.run.state!="title" or not shown()): show_panel())
	menu_button.hide()
	set_process(true)

func _process(_dt:float)->void:
	if not is_instance_valid(game):return
	menu_button.visible=enabled and not shown() and game.active and game.conversation.is_empty() and game.story_handoff==0 and not game.chapter_loading
	if menu_button.visible:menu_button.text="测试 · 写档" if game.practice_save_enabled else NAME
	if menu_button.visible and game.run.arena!=null:menu_button.text="试炼 · "+game.run.arena.caption()
	if is_instance_valid(trial_audio) and (not game.fx_snd or not game.hud.dialogue_focused):trial_audio.stop()
	if shown() and (not game.active or game.story_handoff!=0):lock()

func shown()->bool:
	return not mode.is_empty()

# The logo sits over the title art, not over the campaign controls.
func logo_box(view:Vector2)->Rect2:
	var width:=minf(view.x*.41, view.y*.76)
	return Rect2(Vector2(view.x*.255-width*.5,view.y*.145),Vector2(width,view.y*.357))

func title_input(event:InputEvent,hud:Control)->bool:
	if shown():return false
	if hud.current_visual_state!="title" or hud.layout.editing or hud.folio.settings_open or hud.folio.chapters_open or game.story_handoff!=0:
		press_count=0; finger=-1; mouse_held=false
		return false
	var hit:=false
	if event is InputEventScreenTouch:
		if not event.pressed:
			if finger==event.index:finger=-1
			return false
		if event.canceled or finger!=-1:return false
		hit=logo_box(hud.size).has_point(event.position)
		if hit:finger=event.index
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
		if not event.pressed: mouse_held=false; return false
		if mouse_held:return false
		hit=logo_box(hud.size).has_point(event.position)
		mouse_held=hit
	else:
		return false
	if not hit:
		press_count=0
		return false
	var now:=Time.get_ticks_msec()
	if now-last_press>700:press_count=0
	press_count+=1
	last_press=now
	if press_count>=3:
		press_count=0
		if authenticated:show_panel()
		else:show_password()
	return true

func style_button(b:Button)->void:
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",LIGHT)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.custom_minimum_size.y=40
	b.focus_mode=Control.FOCUS_ALL
	for state in ["normal","hover","pressed","focus"]:
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color("#243137") if state!="hover" else Color("#374344")
		sb.border_color=Color("#ae925d") if state in ["hover","focus"] else Color("#536260")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.content_margin_left=10
		sb.content_margin_right=10
		b.add_theme_stylebox_override(state,sb)

func fresh_panel(id:String)->void:
	close_panel()
	mode=id
	var veil:=ColorRect.new()
	veil.name="Curtain"
	veil.color=Color(0.01,.02,.025,.82)
	veil.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card=PanelContainer.new()
	center.add_child(card)
	card.custom_minimum_size=Vector2(clampf(size.x-36.,280.,520.),0.)
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#172225")
	box.border_color=Color("#b39664")
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	box.content_margin_left=17;box.content_margin_right=17
	box.content_margin_top=13;box.content_margin_bottom=13
	card.add_theme_stylebox_override("panel",box)
	var theme_ui:=Theme.new()
	theme_ui.default_font=game.hud.font
	theme_ui.default_font_size=18
	card.theme=theme_ui
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y=minf(maxf(size.y-48.,220.), (216. if id=="password" else 525.))
	card.add_child(scroll)
	stack=VBoxContainer.new()
	stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation",4 if id in ["panel","arena"] else 7)
	scroll.add_child(stack)
	game._practice_clear()

func heading(title:String,sub:String)->void:
	var l:=label(title,GOLD,25)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var hint:=label(sub,PALE,15)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(HSeparator.new())

func label(txt:String,col:Color=LIGHT,pt:int=16)->Label:
	var l:=Label.new()
	l.text=txt;l.add_theme_color_override("font_color",col);l.add_theme_font_size_override("font_size",pt)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(l)
	return l

func actions(names:Array,callbacks:Array)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	stack.add_child(row)
	for i in names.size():
		var b:=Button.new();b.text=names[i]
		style_button(b);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(b);b.pressed.connect(callbacks[i])

func show_password()->void:
	fresh_panel("password")
	heading("DARK RUINS · 测试入口","输入密码后才能进入")
	secret_input=LineEdit.new()
	secret_input.secret=true
	secret_input.max_length=12
	secret_input.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	secret_input.placeholder_text="输入数字密码"
	secret_input.custom_minimum_size.y=44
	secret_input.alignment=HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(secret_input)
	error_label=label("",Color("#ffac98"),15)
	secret_input.text_submitted.connect(_authenticate)
	actions(["取消","进入"],[close_panel,func():_authenticate(secret_input.text)])
	if not OS.has_feature("mobile"):secret_input.grab_focus()

func _authenticate(value:String)->void:
	if mode!="password":return
	if value.sha256_text()!=PASSWORD_DIGEST:
		error_label.text="密码不正确"
		secret_input.clear()
		return
	authenticated=true
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):DisplayServer.virtual_keyboard_hide()
	show_panel()

func row_input(name_:String,widget:Control)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	stack.add_child(row)
	var l:=Label.new()
	l.text=name_;l.custom_minimum_size.x=105
	row.add_child(l)
	row.add_child(widget)
	widget.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func opt(tag:String,values:Array)->OptionButton:
	var opts:=OptionButton.new()
	style_button(opts)
	opts.fit_to_longest_item=false
	opts.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for v in values:opts.add_item(str(v))
	row_input(tag,opts)
	return opts

func show_panel()->void:
	if not authenticated:return
	if game.run.arena!=null:
		show_arena()
		return
	fresh_panel("panel")
	heading("DARK RUINS · 测试工具","开关仅本次测试有效，生命、无敌、速度和技能不入档。")
	level=opt("关卡",TITLES)
	var frontier:int=game._practice_frontier()
	var initial:int=game.level_id if enabled or frontier==0 else frontier
	level.select(clampi(initial-1,0,5))
	point=opt("位置",[])
	level.item_selected.connect(func(_i:int):populate_points())
	populate_points()
	var names:Array=["按原流程选择","不使用技能"]
	for key in game.MAGIC.POOL:names.append(game.MAGIC.NAMES[key])
	skill=opt("技能",names)
	var chosen:String=game.practice_skill
	skill.select(maxi(0,game.MAGIC.POOL.find(chosen)+2) if chosen!="" and chosen!="none" else (1 if chosen=="none" else 0))
	speed=opt("游戏速度",["0.5× · 慢速", "1× · 正常","2× · 快速"])
	speed.select([.5,1.,2.].find(game.practice_speed))
	shield=CheckButton.new();shield.text="无敌（落坑仍复位）";shield.button_pressed=game.practice_invincible
	row_input("生存",shield)
	life=opt("生命值",["5 点","4 点","3 点","2 点","1 点"])
	life.select(5-clampi(game.run.p.hp,1,5) if enabled else 0)
	allow_save=CheckButton.new()
	allow_save.text="允许影响正常存档"
	allow_save.custom_minimum_size.y=40
	allow_save.button_pressed=enabled and game.practice_save_enabled
	row_input("存档",allow_save)
	status=label("",PALE,15)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	level.item_selected.connect(_save_hint)
	point.item_selected.connect(_save_hint)
	allow_save.toggled.connect(_save_hint)
	_save_hint()
	if enabled:
		actions(["继续并应用设置","重新进入所选位置"],[_resume,_launch])
		actions(["结束测试 · 返回标题"],[func():game._practice_exit()])
	else:
		actions(["返回标题","进入测试关卡"],[close_panel,_launch])
		if Trial.has_entries():actions(["怪物试炼 · 不写存档"],[show_arena])

func _save_hint(_change:Variant=null)->void:
	var launch:bool=game._practice_eligible(level.selected+1,point.get_selected_id())
	var resume:bool=enabled and game._practice_eligible(game.level_id,game.practice_point)
	allow_save.disabled=not (launch or resume)
	if allow_save.disabled:allow_save.set_pressed_no_signal(false)
	var note:="只测试，不写入正常存档。"
	if allow_save.disabled:
		var frontier:int=game._practice_frontier()
		if point.get_selected_id()==50:note="出口预览不写入正常存档。"
		elif frontier>0:note="仅第 %d 关的新进度可以写入正常存档。" % frontier
		else:note="当前没有可保存进度的主线关卡。"
	elif allow_save.button_pressed:
		note="仅保存此后新取得的进度和金币。"
		if enabled and not launch:note="继续可保存新进度，重进所选位置仅测试。"
		elif enabled and not resume:note="继续仅测试，重进所选位置才保存新进度。"
	elif enabled and game.practice_save_enabled:
		note="应用后停止写入，已保存的进度不会撤回。"
	status.text=("第 %d 关 · %d HP  |  " % [game.level_id,game.run.p.hp] if enabled else "")+note
	status.add_theme_color_override("font_color",GOLD if allow_save.button_pressed else PALE)

func populate_points()->void:
	point.clear()
	point.add_item("关卡起点",100)
	for i in game._practice_checks(level.selected+1).size():
		point.add_item("检查点 %d"%(i+1),i)
	if level.selected==5:point.add_item("铁誓广场",51)
	point.add_item("出口附近",50)

func selected_skill()->String:
	if skill.selected==0:return ""
	if skill.selected==1:return "none"
	return game.MAGIC.POOL[skill.selected-2]

func selected_speed()->float:
	return [.5,1.,2.][speed.selected]

func _launch()->void:
	if not authenticated:return
	var l:=level.selected+1
	var p:=point.get_selected_id()
	var chosen:=selected_skill()
	var rate:=selected_speed()
	var protected:=shield.button_pressed
	var hp:=5-life.selected
	var write:=allow_save.button_pressed and not allow_save.disabled
	close_panel()
	game._practice_launch(l,p,chosen,rate,protected,hp,write)

func _resume()->void:
	if not authenticated or not enabled:return
	var chosen:=selected_skill()
	var rate:=selected_speed()
	var protected:=shield.button_pressed
	var hp:=5-life.selected
	var write:=allow_save.button_pressed and not allow_save.disabled
	close_panel()
	game._practice_adjust(chosen,rate,protected,hp,write)

func close_panel()->void:
	var listening:=mode=="arena"
	if is_instance_valid(trial_audio):trial_audio.stop()
	trial_audio=null
	trial_bank={}
	mode=""
	press_count=0
	last_press=-10000
	finger=-1
	mouse_held=false
	var veil:=get_node_or_null("Curtain")
	if veil!=null:
		remove_child(veil)
		veil.queue_free()
	if is_instance_valid(game):game._practice_clear()
	if listening and is_instance_valid(game):game.sync_audio()

func lock()->void:
	if shown():close_panel()
	authenticated=false
	press_count=0
	last_press=-10000
	finger=-1
	mouse_held=false

# The sparring room is intentionally disjoint from the opt-in campaign writer.
func show_arena()->void:
	if not authenticated or not game.active or game.story_handoff!=0 or game.chapter_loading:return
	var live:bool=game.run.arena!=null
	if not live and (game.practice_live or game.run.state!="title"):return
	var plan:Dictionary=game.run.arena.plan if live else {}
	fresh_panel("arena")
	game.sync_audio()
	heading("怪物试炼","本场进度、技能与金币不写入存档。重置后从同一位置开始。")
	trial_picker=opt("对手",Trial.NAMES)
	var first:=-1
	for i in Trial.IDS.size():
		if Trial.resolve(Trial.IDS[i])==null:
			trial_picker.set_item_disabled(i,true)
			trial_picker.set_item_text(i,Trial.NAMES[i]+" · 未接入")
		elif first<0:first=i
	trial_picker.select(Trial.IDS.find(plan.id) if live else first)
	trial_pair=opt("场景",["单独对战","同屏加入普通怪"])
	_trial_scenario(trial_picker.selected)
	if live:trial_pair.select(2 if plan.get("ridge",false) else int(plan.get("pair",false)))
	var names:=["不使用技能"]
	for k in game.MAGIC.POOL:names.append(game.MAGIC.NAMES[k])
	skill=opt("技能",names)
	skill.select(game.MAGIC.POOL.find(plan.get("skill","none"))+1)
	speed=opt("对战速度",["0.5× · 慢速","1× · 正常","2× · 快速"])
	speed.select([.5,1.,2.].find(plan.get("rate",1.)))
	shield=CheckButton.new();shield.text="无敌"
	shield.custom_minimum_size.y=40
	shield.button_pressed=bool(plan.get("guard",false))
	row_input("生存",shield)
	stack.add_child(HSeparator.new())
	trial_cue=opt("独立试听",[])
	trial_gain=opt("试听音量",["25%","50%","75%","100%"])
	trial_gain.select(2)
	trial_audio=AudioStreamPlayer.new()
	stack.add_child(trial_audio)
	status=label("",PALE,15)
	actions(["播放音效","重置对战" if live else "开始对战"],[_trial_preview,_trial_launch])
	trial_listen=stack.get_child(-1).get_child(0)
	trial_start=stack.get_child(-1).get_child(1)
	if live:
		actions(["继续当前对战","结束试炼 · 返回标题"],[close_panel,func():game._practice_exit()])
	else:actions(["返回测试工具"],[show_panel])
	trial_picker.item_selected.connect(func(idx:int):
		_trial_scenario(idx)
		_trial_refresh())
	trial_gain.item_selected.connect(func(idx:int):trial_audio.volume_db=-9.+linear_to_db((idx+1)*.25))
	_trial_refresh()

func _trial_scenario(i:int)->void:
	var caller:bool=i>=0 and Trial.IDS[i]=="ruin_caller"
	var leaper:bool=i>=0 and Trial.IDS[i]=="ruin_leaper"
	var ram:bool=i>=0 and Trial.IDS[i]=="ruin_ram"
	if trial_pair.item_count>2:trial_pair.remove_item(2)
	if caller:trial_pair.add_item("高台集结 · 近两只，远一只")
	if leaper:trial_pair.add_item("越坎追击 · 追出巡逻范围")
	if ram:trial_pair.add_item("石壁前 · 跳过冲撞")
	trial_pair.select(2 if caller else 0)

func _trial_refresh()->void:
	if not authenticated or mode!="arena":return
	trial_audio.stop()
	trial_cue.clear()
	trial_bank={}
	var id:String=Trial.IDS[trial_picker.selected] if trial_picker.selected>=0 else ""
	var script:=Trial.resolve(id)
	if script!=null:
		trial_bank=Trial.samples(script)
		var labels:Dictionary=script.get_script_constant_map().get("CUE_LABELS",{})
		for key in trial_bank:
			trial_cue.add_item(str(labels.get(key,key)))
			trial_cue.set_item_metadata(trial_cue.item_count-1,key)
	trial_start.disabled=script==null or trial_bank.is_empty()
	trial_listen.disabled=trial_start.disabled or not game.fx_snd
	if trial_start.disabled:status.text="该对手的资源尚未就绪。"
	elif not game.fx_snd:status.text="游戏声音已关闭。"
	elif game.run.arena!=null:
		status.text="当前：%s  ·  第 %d 帧  ·  生命 %d  ·  重置后应用设置"%[game.run.arena.caption(),game.run.clock,game.run.p.hp]
	else:status.text="试听音量只影响本页，不改变对战音量。"

func _trial_preview()->void:
	if not authenticated or mode!="arena" or not game.fx_snd or not game.hud.dialogue_focused or trial_cue.selected<0:return
	trial_audio.stop()
	trial_audio.stream=trial_bank.get(trial_cue.get_item_metadata(trial_cue.selected))
	trial_audio.volume_db=-9.+linear_to_db((trial_gain.selected+1)*.25)
	if trial_audio.stream!=null:trial_audio.play()

func _trial_launch()->void:
	if not authenticated or mode!="arena" or trial_picker.selected<0 or trial_start.disabled:return
	var plan:={"id":Trial.IDS[trial_picker.selected],"pair":trial_pair.selected==1,"ridge":trial_pair.selected==2,
		"skill":"none" if skill.selected==0 else game.MAGIC.POOL[skill.selected-1],
		"rate":selected_speed(),"guard":shield.button_pressed,"health":5}
	if not Trial.new().launch(game,plan):status.text="资源未就绪，原对战已保留。"
