extends RefCounted
## Pure presentation. No player, map, checkpoint or save data is mutated.
## Anchors use the authored route offset (s) instead of the editable copy.
const FIRST_MECHANICS := {
	3: {1680: "ceiling_arrow", 5310: "pursuer_armour"},
	4: {490: "staggered_pair", 1875: "crusher", 3380: "side_arrow"},
	5: {395: "diving_flyer"}
}
# One-based scene numbers, matching the editor's numbered section tags.
const HIDE_ROUTE_SUB := {2:[4], 3:[3,5], 5:[4]}
const READ_TICKS := 171
var candidates:Array[Dictionary]=[]
var shown:Dictionary={}
var current:Dictionary={}
var since:=0

func begin(chapter:int, data:Dictionary) -> void:
	candidates.clear()
	shown.clear()
	current={}
	if chapter==1:return
	var allowed:Dictionary=FIRST_MECHANICS.get(chapter,{})
	for sign:Dictionary in data.signs:
		var mark:=roundi(float(sign.s))
		if not allowed.has(mark):continue
		var lesson:String=allowed[mark]
		var anchor:Dictionary=sign.duplicate()
		if lesson=="side_arrow":
			# The old sign sits beyond the first hazard. Only move the HUD trigger.
			for trap:Dictionary in data.traps:
				if trap.get("axis","")=="x" and trap.lane==sign.lane:
					anchor.x=minf(float(anchor.x),float(trap.x)-191.)
		candidates.append({"name":lesson,"anchor":anchor})
	if chapter==4:
		# Previously a subtitle nearly a thousand units before the fragile plank.
		for plank:Dictionary in data.platforms:
			if plank.get("fragile",false):
				var cue:={"x":float(plank.x0)-117.,"y":plank.y,"lane":plank.lane,
					"text":data.sections[1].sub,"key":""}
				candidates.append({"name":"fragile_plank","anchor":cue})
				break

func filter_section(chapter:int, index:int, display:Dictionary) -> void:
	# This is the HUD's copy. Preserve the title, alpha and atmospheric subtitles.
	if index+1 in HIDE_ROUTE_SUB.get(chapter,[]) or (chapter==4 and index==1):
		display.sub=""

func guide(chapter:int, signs:Array, p:Dictionary, clock:int, notice:int) -> Dictionary:
	if chapter==1:
		# Keep the original proximity behaviour on every introductory sign.
		var result:Dictionary={}
		var dist:=125.
		for sign:Dictionary in signs:
			if sign.lane!=p.lane or absf(sign.y-p.y)>45.:continue
			var dx:=absf(sign.x-p.x)
			if dx<dist:
				dist=dx
				result=sign
		return result
	# Let the checkpoint flash first. A blocked hint isn't marked seen.
	if notice>90:return {}
	if not current.is_empty():
		var age:=clock-since
		if age>=0 and age<READ_TICKS and current.lane==p.lane and absf(current.x-p.x)<160.:
			return current
		current={}
	for lesson:Dictionary in candidates:
		if shown.has(lesson.name):continue
		var point:Dictionary=lesson.anchor
		if point.lane!=p.lane or absf(point.x-p.x)>=125. or absf(point.y-p.y)>75.:continue
		shown[lesson.name]=true
		since=clock
		current=point
		return point
	return {}
