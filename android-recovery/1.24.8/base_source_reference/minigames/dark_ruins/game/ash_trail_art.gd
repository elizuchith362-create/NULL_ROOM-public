extends "res://minigames/dark_ruins/game/ash_gallery_art.gd"

# Only the camera-relative foreground generates unsupported floating ferns on
# raised walkways. Keep plants anchored to terrain and the rear forest intact.
var _foreground_chunk:=false

func _make_back_chunk(b,layer:int,id:int,r)->void:
	_foreground_chunk=layer==3
	super._make_back_chunk(b,layer,id,r)
	_foreground_chunk=false

func _fern(b,o:Vector3,sz:float,col:Color,variant:int)->void:
	if not _foreground_chunk:super._fern(b,o,sz,col,variant)
