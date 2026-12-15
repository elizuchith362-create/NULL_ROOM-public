extends "res://minigames/dark_ruins/game/skill_gear.gd"

## A raised, four-rayed star recalling the skill icon. The original gear
## controller still owns the hand socket, turn, raise, recoil and lowering.
const SIZE := .845
const OUTLINE := [
	Vector2(0.,.98), Vector2(.33,.86), Vector2(.73,.80), Vector2(.92,.65),
	Vector2(.83,-.05), Vector2(.68,-.42), Vector2(.42,-.72), Vector2(0.,-1.04),
	Vector2(-.42,-.72), Vector2(-.68,-.42), Vector2(-.83,-.05), Vector2(-.92,.65),
	Vector2(-.73,.80), Vector2(-.33,.86)]
const RAYS := [
	Vector2(0.,.61), Vector2(.105,.14), Vector2(.536,.04), Vector2(.101,-.063),
	Vector2(0.,-.682), Vector2(-.101,-.063), Vector2(-.536,.04), Vector2(-.105,.14)]
const CORE := Vector3(0.,.04,.32)

# Rings share their vertices in model space: a closed back, a deep side
# wall, a two-tone bevel, an inset channel and a convex steel face.
func rim(i:int, ratio:float, z:float) -> Vector3:
	var p:Vector2=OUTLINE[i]
	return Vector3(p.x*ratio,p.y*ratio,z)*SIZE

func boss(s:SurfaceTool, mid:Vector3, rx:float, ry:float, height:float, palette:Array) -> void:
	var axes:=[Vector3(0.,ry,0.),Vector3(rx,0.,0.),Vector3(0.,-ry,0.),Vector3(-rx,0.,0.)]
	for i in 4:
		face_tri(s,mid+axes[i]*SIZE,mid+axes[(i+1)%4]*SIZE,mid+Vector3(0.,0.,height)*SIZE,palette[i])

var _guard_metal: StandardMaterial3D


func update_gear(run, bank, eye: Camera3D, pack: Vector3) -> void:
	super.update_gear(run, bank, eye, pack)
	# Light only this shield. Leave the socket, pose, tint and hit reaction
	# to the gear controller and never dither or hide the defending silhouette.
	if _guard_metal != null:
		_guard_metal.emission_energy_multiplier = 0.65 * bank.shield_warning() if bank != null else 0.0


func make_shield() -> MeshInstance3D:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var facets:=[Color("ebf2db"), Color("bea678"), Color("f1ce8d"), Color("fff6d5")]
	var gem:=[Color("fead76"),Color("9e3135"),Color("cc4344"),Color("ffe1a1")]
	var count:=OUTLINE.size()
	for i in count:
		var j:=(i+1)%count
		var a:=rim(i,1.,.02)
		var b:=rim(j,1.,.02)
		var base_a:=rim(i,.95,-.272)
		var base_b:=rim(j,.95,-.272)
		var lip_a:=rim(i,.954,.107)
		var lip_b:=rim(j,.954,.107)
		var bevel_a:=rim(i,.84,.142)
		var bevel_b:=rim(j,.84,.142)
		var inset_a:=rim(i,.81,.105)
		var inset_b:=rim(j,.81,.105)
		var field_a:=rim(i,.75,.123)
		var field_b:=rim(j,.75,.123)
		var n:=Vector2(-(b-a).y,(b-a).x).normalized()
		var sun:=clampf(.47+.49*n.dot(Vector2(-.6,.8)),0.,1.)
		var brass:=Color("b98c55").lerp(Color("fff4c8"),sun)
		var blue:=Color("496579").lerp(Color("b8d7d6"),sun)
		face_tri(s,base_b,base_a,Vector3(0.,0.,-.301)*SIZE,Color("493b3b"))
		quad(s,b,a,base_a,base_b,Color("473839").lerp(Color("a77d50"),sun))
		quad(s,a,b,lip_b,lip_a,Color("514541").lerp(Color("eed2a0"),sun))
		quad(s,lip_a,lip_b,bevel_b,bevel_a,brass)
		quad(s,bevel_a,bevel_b,inset_b,inset_a,Color("634d3b"))
		quad(s,inset_a,inset_b,field_b,field_a,Color("293948"))
		face_tri(s,field_a,field_b,CORE*SIZE,blue)
		if i in [1,3,5,8,10,12]:
			var pin:=(lip_a+lip_b+bevel_a+bevel_b)*.25
			boss(s,pin,.045,.029,.068,facets)
	# Tapered ridges in front of the convex panel, not a decal.
	for i in RAYS.size():
		var j:=(i+1)%RAYS.size()
		var a:Vector2=RAYS[i]
		var b:Vector2=RAYS[j]
		var x:=Vector3(a.x,a.y,.354 if i%2 else .215)
		var y:=Vector3(b.x,b.y,.354 if j%2 else .215)
		quad(s,x*SIZE,y*SIZE,(y-Vector3(0.,0.,.07))*SIZE,(x-Vector3(0.,0.,.07))*SIZE,Color("694431"))
		face_tri(s,x*SIZE,y*SIZE,Vector3(0.,.04,.458)*SIZE,facets[[0,3,1,2,3,1,2,3][i]])
	boss(s,Vector3(0.,.04,.441)*SIZE,.127,.115,.098,gem)
	var model:= build(s,.63)
	var metal:= model.get_active_material(0) as StandardMaterial3D
	if metal != null:
		_guard_metal = metal.duplicate() as StandardMaterial3D
		_guard_metal.emission_enabled = true
		_guard_metal.emission = Color("bf8f58")
		_guard_metal.emission_energy_multiplier = 0.0
		model.material_override = _guard_metal
	return model
