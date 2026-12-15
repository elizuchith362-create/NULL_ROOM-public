class_name DialogueManager
extends Node


signal dialogue_started(dialogue_id: String)
signal node_entered(node_data: Dictionary)
signal dialogue_ended(dialogue_id: String)
signal flag_changed(flag_name: String, value: Variant)
signal custom_event(event_name: String, payload: Variant)

var flags: Dictionary = {}
var is_active: bool = false
var current_dialogue_id: String = ""
var current_node_id: String = ""

var _dialogue_data: Dictionary = {}
var _characters: Dictionary = {}
var _nodes: Dictionary = {}


static func load_from_json(json_path: String) -> Dictionary:
	if not FileAccess.file_exists(json_path):
		push_error("Dialogue JSON not found: " + json_path)
		return {}
	var raw: = FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid dialogue JSON format: " + json_path)
		return {}
	return parsed as Dictionary


func start(data: Dictionary, start_node: String = "start") -> bool:
	if data.is_empty():
		return false
	var nodes_val: Variant = data.get("nodes", {})
	if typeof(nodes_val) != TYPE_DICTIONARY or (nodes_val as Dictionary).is_empty():
		push_error("Dialogue data has no valid 'nodes' dictionary.")
		return false

	_dialogue_data = data.duplicate(true)
	_characters = (_dialogue_data.get("characters", {}) as Dictionary)
	_nodes = (_dialogue_data.get("nodes", {}) as Dictionary)
	current_dialogue_id = str(_dialogue_data.get("id", "dialogue"))

	var entry_id: = start_node
	if not _nodes.has(entry_id):
		entry_id = str(_dialogue_data.get("start_node", ""))
	if not _nodes.has(entry_id):
		push_error("Start node '%s' not found in dialogue '%s'." % [start_node, current_dialogue_id])
		return false

	is_active = true
	dialogue_started.emit(current_dialogue_id)
	_enter_node(entry_id)
	return true


func get_characters() -> Dictionary:
	return _characters


func get_character_info(character_id: String) -> Dictionary:
	return _characters.get(character_id, {}) as Dictionary


func get_current_node() -> Dictionary:
	if not is_active or current_node_id.is_empty():
		return {}
	return _build_resolved_node(current_node_id)


func has_choices() -> bool:
	var node: = get_current_node()
	var choices: = node.get("choices", []) as Array
	return not choices.is_empty()


func advance() -> Dictionary:
	if not is_active:
		return {}
	var node: = _nodes.get(current_node_id, {}) as Dictionary
	var choices: = _resolve_choices(node.get("choices", []) as Array)

	if not choices.is_empty():
		return get_current_node()

	var next_id: = str(node.get("next", ""))
	if next_id.is_empty() or not _nodes.has(next_id):
		end()
		return {}

	_enter_node(next_id)
	return get_current_node()


func select_choice(choice_index: int) -> Dictionary:
	if not is_active:
		return {}
	var node: = _nodes.get(current_node_id, {}) as Dictionary
	var choices: = _resolve_choices(node.get("choices", []) as Array)
	if choice_index < 0 or choice_index >= choices.size():
		return {}

	var chosen: = choices[choice_index] as Dictionary
	if bool(chosen.get("disabled", false)):
		return {}

	if chosen.has("set_flags") and typeof(chosen["set_flags"]) == TYPE_DICTIONARY:
		_apply_flags(chosen["set_flags"] as Dictionary)

	if chosen.has("emit_event"):
		custom_event.emit(str(chosen["emit_event"]), chosen.get("event_payload", null))

	var next_id: = str(chosen.get("next", ""))
	if next_id.is_empty() or not _nodes.has(next_id):
		end()
		return {}

	_enter_node(next_id)
	return get_current_node()


func end() -> void :
	if not is_active:
		return
	var ended_id: = current_dialogue_id
	is_active = false
	current_node_id = ""
	dialogue_ended.emit(ended_id)


func _enter_node(node_id: String) -> void :
	current_node_id = node_id
	var raw_node: = _nodes.get(node_id, {}) as Dictionary
	if raw_node.has("set_flags") and typeof(raw_node["set_flags"]) == TYPE_DICTIONARY:
		_apply_flags(raw_node["set_flags"] as Dictionary)
	if raw_node.has("emit_event"):
		custom_event.emit(str(raw_node["emit_event"]), raw_node.get("event_payload", null))

	var resolved: = _build_resolved_node(node_id)
	node_entered.emit(resolved)


func _build_resolved_node(node_id: String) -> Dictionary:
	var raw: = _nodes.get(node_id, {}) as Dictionary
	var speaker_id: = str(raw.get("speaker", ""))
	var char_info: = get_character_info(speaker_id)

	var resolved: = raw.duplicate(true)
	resolved["node_id"] = node_id
	resolved["speaker_id"] = speaker_id
	resolved["speaker_name"] = str(raw.get("speaker_name", char_info.get("display_name", speaker_id)))
	resolved["accent_color"] = str(raw.get("accent_color", char_info.get("accent_color", "#D8B989")))
	resolved["choices"] = _resolve_choices(raw.get("choices", []) as Array)
	return resolved


func _resolve_choices(raw_choices: Array) -> Array:
	var result: Array = []
	for item in raw_choices:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var choice: = (item as Dictionary).duplicate(true)
		var req_flag: = str(choice.get("condition_flag", ""))
		if not req_flag.is_empty() and not bool(flags.get(req_flag, false)):
			if bool(choice.get("hide_if_locked", false)):
				continue
			choice["disabled"] = true
		var forbid_flag: = str(choice.get("condition_not_flag", ""))
		if not forbid_flag.is_empty() and bool(flags.get(forbid_flag, false)):
			if bool(choice.get("hide_if_locked", false)):
				continue
			choice["disabled"] = true
		result.append(choice)
	return result


func _apply_flags(flag_dict: Dictionary) -> void :
	for k in flag_dict.keys():
		var key: = str(k)
		flags[key] = flag_dict[k]
		flag_changed.emit(key, flag_dict[k])
