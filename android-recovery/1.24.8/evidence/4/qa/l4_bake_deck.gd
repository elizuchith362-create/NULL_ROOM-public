extends SceneTree
const U=.035
const TILT=.154
const BOARD=Color("926c47")
const EDGE=Color("c8b686")
const BEAM=Color("503c31")
const IRON=Color("4d5350")
var st:SurfaceTool
func project(p:Vector3)->Vector3:
 return Vector3(p.x,p.y+p.z*TILT,p.z)
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color)->void:
 for vertex in [a,b,c,a,c,d]:
  st.set_color(color);st.add_vertex(project(vertex))
func box(lo:Vector3,hi:Vector3,c:Color)->void:
 var a=Vector3(lo.x,lo.y,lo.z);var b=Vector3(hi.x,lo.y,lo.z)
 var d=Vector3(lo.x,hi.y,lo.z);var e=Vector3(hi.x,hi.y,lo.z)
 var f=Vector3(lo.x,lo.y,hi.z);var g=Vector3(hi.x,lo.y,hi.z)
 var h=Vector3(lo.x,hi.y,hi.z);var i=Vector3(hi.x,hi.y,hi.z)
 quad(d,h,i,e,c.lightened(.13));quad(a,b,g,f,c.darkened(.25))
 quad(f,g,i,h,c);quad(a,d,e,b,c.darkened(.12))
 quad(a,f,h,d,c.darkened(.11));quad(b,e,i,g,c.darkened(.14))
func _initialize():
 var n=load("res://minigames/dark_ruins/game/woodland_4.scn").instantiate()
 var old=n.get_node_or_null("BorderDeck")
 if old:old.free()
 st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var w=120*U
 # Deck boards and a load-bearing beam; front lip exactly on the landing.
 box(Vector3(0,-.23,-1.38),Vector3(w,-.083,-.387),BEAM)
 for j in range(12):
  var l=w*j/12.;var r=w*(j+1)/12.
  box(Vector3(l,-.085,-1.39),Vector3(r-.012,0.,-.387),BOARD.lightened(.035*(j%4)))
  box(Vector3(l,-.038,-.392),Vector3(r-.012,0.,-.387),EDGE)
 # Braces below support the deck from the existing rack's posts, never
 # obscure player/enemy silhouettes on the lower route.
 for x in [.21,w-.21]:
  box(Vector3(x-.105,-1.54,-1.38),Vector3(x+.105,-.2,-1.13),BEAM)
  box(Vector3(x-.13,-.31,-1.4),Vector3(x+.13,-.21,-.388),IRON)
 # Press axle and bearing bracket below deck; animated stone is handled
 # by the native hazard visual and lowered head in map_wind.
 box(Vector3(1.38,-.28,-1.3),Vector3(1.90,-.16,-.46),IRON)
 st.generate_normals()
 var mesh=st.commit()
 mesh.surface_set_material(0,n.get_node("MillGantry").mesh.surface_get_material(0))
 var deck=MeshInstance3D.new()
 deck.name="BorderDeck";deck.position=Vector3(4605*U,78*U,0.)
 deck.mesh=mesh
 deck.set_meta("walk_span",Vector3(4605.,4725.,-78.))
 n.add_child(deck);deck.owner=n
 var packed=PackedScene.new()
 var packed_ok=packed.pack(n)
 var save_ok=ResourceSaver.save(packed,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS) if packed_ok==OK else packed_ok
 print("BorderDeck generated ",mesh.surface_get_array_len(0)," vertices; save=",save_ok)
 n.free();quit(0 if save_ok==OK else 1)
