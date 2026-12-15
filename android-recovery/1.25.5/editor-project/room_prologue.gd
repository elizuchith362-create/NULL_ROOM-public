extends RefCounted

const ENTRY_MARKER: StringName = &"null_room_native_new_game"
const ID: = "native_prologue"
const TISSUE_CUE_NODE: = "1"
const LINES: = [
	["你", "Uh......小睡了一会儿，真是选了不少游戏啊，都梦到了。"], 
	["你", "嗯，啊？好清晰，原来戴着眼镜睡的吗，还有，这种感觉......难道我刚才流口水了？唉，我纸巾呢 ？！"], 
	["", "（你稍微打理了一下自己）"], 
	["你", "好，差不多精神了，那就该玩游戏！就它吧，那个什么遗迹什么的。"], 
]


static func dialogue() -> Dictionary:
	var characters: Dictionary = {}
	var nodes: Dictionary = {}
	for i in range(LINES.size()):
		var key: = str(i)
		characters[key] = {"display_name": LINES[i][0], "accent_color": "#AAC0C9", "blip_sound": "res://assets/audio/dialogue/blip_default.wav", "base_pitch": 0.95, "pitch_jitter": 0.03}
		var page: Dictionary = {"speaker": key, "text": LINES[i][1]}
		if i + 1 < LINES.size(): page.next = str(i + 1)
		nodes[key] = page
	return {"id": ID, "characters": characters, "nodes": nodes}
