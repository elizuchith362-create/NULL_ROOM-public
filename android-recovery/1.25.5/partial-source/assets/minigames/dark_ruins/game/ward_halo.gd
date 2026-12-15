extends RefCounted

## In the same canvas as the other spells, below the HUD and the impact art.
## One cached two-dimensional mesh, no scene grabs or additional texture.
const STEPS := 96
const LAYERS := [
	# Radius, base opacity, highlight response. A soft rim either side of
	# the fine white line keeps the sphere legible on bright leaves too.
	Vector3(.00,.022,.000), Vector3(.56,.026,.004),
	Vector3(.75,.048,.040), Vector3(.82,.060,.095),
	Vector3(.88,.079,.060), Vector3(.92,.105,.130),
	Vector3(.968,.170,.210), Vector3(.982,.300,.300),
	Vector3(.991,.685,.265), Vector3(1.000,.575,.330),
	Vector3(1.010,.088,.155), Vector3(1.045,.000,.000)]
static var shell: ArrayMesh

static func make_shell() -> ArrayMesh:
	var xy := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	for i in STEPS:
		var n := Vector2.from_angle(TAU*float(i)/STEPS)
		var sky := maxf(n.dot(Vector2(-.60,-.80)),0.)
		var bounce := maxf(n.dot(Vector2(.80,.60)),0.)
		var light := pow(sky,10.) + .61*pow(bounce,18.)
		var glass := Color(.78,.92,1.).lerp(Color.WHITE,clampf(.24+light,0.,1.))
		for j in LAYERS.size():
			var layer: Vector3 = LAYERS[j]
			xy.append(n*layer.x)
			colors.append(Color(glass,layer.y + light*layer.z))
			if j == 0: continue
			var a := i*LAYERS.size()+j
			var b := ((i+1)%STEPS)*LAYERS.size()+j
			faces.append_array(PackedInt32Array([a-1,a,b]))
			if j > 1: faces.append_array(PackedInt32Array([a-1,b,b-1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = xy
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

static func paint(fx:Control, game:Node) -> void:
	var run = game.run
	var bank = fx.bank
	# Ward points absorb hits. The carried shield, i-frames and red blade
	# can all persist without any ward; none should start a bubble.
	if bank == null or bank != run.skills or int(bank.ward) <= 0: return
	if not game.active or game.chapter_loading or game.story_handoff != 0: return
	if run.state != "play" or int(run.p.hp) <= 0: return
	if shell == null: shell = make_shell()
	var anchor := Vector2(run.p.x,run.p.y-17.9)
	var center: Vector2 = fx.to_screen(anchor)
	var radius := center.distance_to(fx.to_screen(anchor+Vector2(20.3,0.)))
	if radius < 1.: return
	var pulse := sin(float(run.clock)*.067)
	var shine := 0.
	# Mirror the existing cast/absorb glint, without a second timer or a
	# lingering shield when the last point is spent.
	for e in bank.effects:
		if e.kind == "rage":
			shine = maxf(shine,1.-smoothstep(0.,9.,float(e.max-e.time)))
	var strength := (.93 if int(bank.ward)>1 else .80) + .045*pulse + .18*shine
	var scale := radius*(1.+.005*pulse+.022*shine)
	fx.draw_mesh(shell,null,Transform2D(Vector2(scale,0.),Vector2(0.,scale),center),Color(1.,1.,1.,minf(strength,1.)))
