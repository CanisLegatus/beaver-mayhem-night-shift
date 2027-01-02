extends SceneTree
const Fix=preload("res://scripts/jobs/guard_yard_prop_fix.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var failures:=0
class GameSoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL YARD PROP ",label)

func _points(root:Node3D,label:String,box:AABB)->PackedVector3Array:
 var part:=root.find_child(label,true,false) as MeshInstance3D
 var a:=part.mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var points:=PackedVector3Array()
 for k in range(0,indices.size(),3):
  var v:=vertices[indices[k]];var w:=vertices[indices[k+1]];var u:=vertices[indices[k+2]]
  if box.has_point(v) and box.has_point(w) and box.has_point(u):
   points.append(v);points.append(w);points.append(u)
 return points

func _test()->void:
 var a=load("res://assets/jobs/guard/keeper-shell-r11.glb").instantiate()
 var b=load("res://assets/jobs/guard/waste-yard.glb").instantiate()
 var old_steel:Mesh=a.find_child("keeper-shell-r11 · Blackened steel",true,false).mesh
 var old_pole_count:=_points(b,"Front station · steel",AABB(Vector3(5.415,.055,-18.485),Vector3(.11,1.9,.11))).size()
 var jamb_counts:=[]
 for x:float in [4.54,5.76]:jamb_counts.append(_points(b,"Front station · steel",AABB(Vector3(x-.052,.115,-18.735),Vector3(.104,1.83,.11))).size())
 var old_rust:Mesh=b.find_child("Front station · rust",true,false).mesh
 var start:=Time.get_ticks_usec()
 Fix.shell(a);Fix.yard(b)
 print("YARD_PROP_FIX cold_ms=",float(Time.get_ticks_usec()-start)/1000.)
 ck(Fix._cache.size()==6,"six validated repaired surfaces")
 for x:float in [.8063,1.1937]:
  var points:=_points(a,"keeper-shell-r11 · Blackened steel",AABB(Vector3(x-.02,1.64,-.862),Vector3(.04,.12,.17)))
  ck(points.size()==132,"all 44 triangles retained in each new support")
  var lo:=Vector3.INF;var hi:=-Vector3.INF
  for v in points:lo=lo.min(v);hi=hi.max(v)
  ck(lo.z<-.85 and hi.z>-.731 and lo.y<1.65 and hi.y>1.75,"support meets wall and shelf")
 ck(a.find_child("keeper-shell-r11 · Blackened steel",true,false).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]==old_steel.surface_get_arrays(0)[Mesh.ARRAY_INDEX],"support winding unchanged")
 ck(_points(b,"Front station · steel",AABB(Vector3(5.415,.055,-18.485),Vector3(.11,1.9,.11))).is_empty(),"old post envelope clear")
 ck(_points(b,"Front station · steel",AABB(Vector3(6.315,.055,-18.485),Vector3(.11,1.9,.11))).size()==old_pole_count and old_pole_count>=44*3,"same pole relocated")
 ck(_points(b,"Front station · concrete",AABB(Vector3(6.24,-.001,-18.56),Vector3(.26,.17,.26))).size()==60*3,"concrete base moved")
 for j in 2:
  var x:float=[4.54,5.76][j]
  ck(_points(b,"Front station · steel",AABB(Vector3(x-.052,.115,-18.735),Vector3(.104,1.83,.11))).size()==jamb_counts[j] and jamb_counts[j]>=28*3,"real jamb retained")
 ck(_points(b,"Fixture Glass · lampglass",AABB(Vector3(5.90,2.29,-18.61),Vector3(.36,.06,.36))).size()==64*3,"real lamp glass follows post")
 var rust:Mesh=b.find_child("Front station · rust",true,false).mesh
 ck(old_rust.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()-rust.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==4*24*3,"only four levitating rust objects removed")
 for z:float in [-13.59,-13.31,-13.03]:
  var points:=_points(b,"Front station · wood",AABB(Vector3(3.2,.216,z-.09),Vector3(1.,.112,.18)))
  var lo:=INF;var hi:=-INF
  for p in points:lo=minf(lo,p.y);hi=maxf(hi,p.y)
  ck(points.size()==72 and absf(lo-.218)<.0002 and hi<.327,"original timber flat on real skip floor")
 var old_cache:=Fix._cache.duplicate()
 var t0:=Time.get_ticks_usec()
 Fix.shell(a);Fix.yard(b)
 print("YARD_PROP_FIX cached_ms=",float(Time.get_ticks_usec()-t0)/1000.)
 ck(old_cache==Fix._cache,"no rebuilding on repeated mount")
 a.free();b.free()
 # Mount the actual guard scene and verify the walking collision follows
 # the same repaired mesh, gate physics and lighting remain operational.
 root.size=Vector2i(960,540)
 var hand:=Watch.create_shift(0,13);var n:Dictionary=hand.night
 n.raids=[];n.radio={};n.chatter=[]
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh()
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false);await process_frame
 ck(Context.checked_in(t),"actual fixture check-in")
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 var gate=t.head_look.walk.gate
 ck(is_instance_valid(gate) and gate.get_child_count()>=4,"real hinged gate still mounted")
 ck(t.yard.yard_spots[1].position.is_equal_approx(Vector3(6.08,2.31,-18.43)),"real spot follows new lens")
 var capture_dir:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
  t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  n.seconds=10.;t.weather.plan.kind="clear";t.weather.observe(n.seconds)
  var poses:=[
   ["flower",Vector3(1.95,1.48,.35),Vector3(1.,1.76,-.73)],
   ["gate",Vector3(5.30,1.56,-19.35),Vector3(5.67,1.,-18.42)],
   ["skip",Vector3(3.94,1.58,-12.16),Vector3(3.94,.23,-13.30)]]
  gate.rotation.y=1.48
  for pose:Array in poses:
   t.camera.global_position=pose[1];t.camera.look_at(pose[2],Vector3.UP);t.camera.fov=65.
   t._refresh_environment();await process_frame;await RenderingServer.frame_post_draw
   await process_frame;await RenderingServer.frame_post_draw
   t.viewport.get_texture().get_image().save_png(capture_dir.path_join(pose[0]+".png"))
 print("YARD_PROP_GEOMETRY ",checks-failures,"/",checks)
 host.queue_free();await process_frame;quit(int(failures>0))
