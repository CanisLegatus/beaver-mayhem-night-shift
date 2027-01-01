extends SceneTree
# Real Guard Shift fixture. Native runs save matched before/after views by
# swapping only the source sill meshes back into the same gameplay scene.
# Headless runs inspect the mounted triangle/shape/material evidence instead.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Isolation=preload("res://scripts/jobs/guard_room_isolation.gd")
const Sill=preload("res://scripts/nightshift/art/environment/window_sill.gd")
const EnvironmentArt=preload("res://scripts/nightshift/art/environment/environment_art.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class SoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=SoundState.new()
class BoardContext extends RefCounted:
 var game:=GameContext.new()
class HostContext extends Control:
 var page:="shift"
 var board:=BoardContext.new()
var checks:=0
var failed:=0
var captures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1
 print("SILL ", "PASS " if ok else "FAIL ",label)
func frames(n:=2)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func sill_faces(m:MeshInstance3D)->Dictionary:
 var result={"count":0,"top":-INF,"bottom":INF,"near":-INF,"far":INF}
 if m.mesh==null:return result
 var a=m.mesh.surface_get_arrays(0)
 var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 for k in range(0,ix.size(),3):
  if not Sill._sill_triangle(v,ix,k,m.global_transform):continue
  result.count+=1
  for j in range(k,k+3):
   var p:Vector3=m.global_transform*v[ix[j]]
   result.top=maxf(result.top,p.y);result.bottom=minf(result.bottom,p.y)
   result.near=maxf(result.near,p.z);result.far=minf(result.far,p.z)
 return result
func count_faces(m:MeshInstance3D)->int:
 return m.mesh.surface_get_array_index_len(0)/3 if m.mesh else 0
func collision_faces(m:MeshInstance3D)->PackedVector3Array:
 var body=m.get_node_or_null("WalkCollision")
 if body==null:return PackedVector3Array()
 return body.get_child(0).shape.get_faces()
func shot(t,label:String,outside:bool,open:bool)->void:
 t.head_look.walk._set_outdoor(outside)
 var p=t.cozy.portals
 for key in ["window_left","window_right"]:
  p.opened[key]=open
  p.windows[key].rotation.y=deg_to_rad(p.OPEN_DEG)*(1. if key=="window_left" else -1.) if open else 0.
 t.camera.global_position=Vector3(.32,1.66,-5.36) if outside else Vector3(.20,1.67,-3.48)
 t.camera.look_at(Vector3(0.,1.22,-4.42))
 t.camera.fov=55.;t._refresh_environment()
 if DisplayServer.get_name()=="headless" or out.is_empty():
  await process_frame;return
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 check(img!=null and not img.is_empty(),label+" native frame")
 if img!=null and not img.is_empty():
  check(img.save_png(out.path_join(label+".png"))==OK,label+" saved")
  captures+=1
func run()->void:
 root.size=Vector2i(960,432) if OS.get_environment("NS_WINDOW_CAPTURE_FAST")=="1" else Vector2i(1280,576)
 out=OS.get_environment("NS_WINDOW_CAPTURE_DIR")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 # Build exactly the same scene without redundant software-rendered loading
 # frames; this is the same opaque-loading staging that gameplay uses.
 var native:=DisplayServer.get_name()!="headless"
 if native:RenderingServer.render_loop_enabled=false
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh()
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(Watch.create_shift(0,13),func(_action):pass,false)
 await process_frame;t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await process_frame
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED;t.head_look.set_process(false);t.head_look.walk.set_physics_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 var outer=t.booth.find_child("keeper-shell-r11 · Hand-oiled furniture",true,false) as MeshInstance3D
 var inner=outer.find_child("RoomFaceOnly",false,false) as MeshInstance3D
 var original:=load("res://assets/jobs/guard/keeper-shell-r11.glb").instantiate() as Node3D
 root.add_child(original);original.hide();Isolation.split(original)
 var old_outer=original.find_child("keeper-shell-r11 · Hand-oiled furniture",true,false) as MeshInstance3D
 var old_inner=old_outer.find_child("RoomFaceOnly",false,false) as MeshInstance3D
 var before_out:=sill_faces(old_outer);var before_in:=sill_faces(old_inner)
 var after_out:=sill_faces(outer);var after_in:=sill_faces(inner)
 check(before_out.count==14 and before_in.count==14,"baseline sill was split between exposed/sheltered layers")
 check(absf(float(before_in.top)-1.2)<.00003,"baseline sill top lies within 30 micrometres of timber cap")
 check(outer.has_meta("coherent_window_sill") and after_out.count>0 and after_in.count>0 and after_out.near<=Sill.SASH_PLANE+.00005 and after_in.far>=Sill.SASH_PLANE-.00005,"all sill triangles split at actual sash plane, no diagonal")
 check(absf(float(after_in.top)-float(before_in.top)-Sill.CLEARANCE)<.00005 and after_in.top>1.2029,"3 mm visual depth clearance from timber cap")
 check(is_equal_approx(float(after_in.bottom),float(before_in.bottom)),"original lower board envelope unchanged")
 check(count_faces(old_outer)+count_faces(old_inner)-28==count_faces(outer)+count_faces(inner)-int(after_out.count)-int(after_in.count),"all nonsill furniture triangles unchanged")
 check(after_out.count+after_in.count<=56,"small bounded silhouette-preserving split")
 check(inner.layers==Isolation.ROOM_LAYER and outer.layers==1 and inner.get_active_material(0).resource_name.contains("sheltered") and outer.get_active_material(0).resource_name.contains("exposed"),"proper cabin and exterior material/light assignments")
 check(collision_faces(outer)==old_outer.mesh.create_trimesh_shape().get_faces() and collision_faces(inner)==old_inner.mesh.create_trimesh_shape().get_faces(),"old walk collision triangles preserved exactly")
 print("SILL_GEOMETRY before=",before_out," + ",before_in," after=",after_out," + ",after_in)
 # Captures use actual wall/lighting/camera; just the original two mesh
 # buffers are temporarily reinserted into the same mounted scene.
 var corrected_out:Mesh=outer.mesh;var corrected_in:Mesh=inner.mesh
 if not Context.checked_in(t):check(false,"real terminal check-in");quit(2);return
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.night.seconds=Watch.active_seconds_at_minutes(240.,Watch.duration(t.night),int(t.night.get("clock_profile",0)))
 t.power_grid.state.mask=511;t._sync_breaker_bank(true);t.weather.plan.kind="clear";t.weather.observe(t.night.seconds);t._refresh_environment()
 if native:RenderingServer.render_loop_enabled=true
 var views:Array=[["inside-open",false,true],["outside-closed",true,false]]
 if OS.get_environment("NS_WINDOW_CAPTURE_FAST")!="1":
  views.append_array([["inside-closed",false,false],["outside-open",true,true]])
 for view in views:
  for baseline in ([false] if OS.get_environment("NS_WINDOW_CAPTURE_AFTER_ONLY")=="1" else [true,false]):
   outer.mesh=old_outer.mesh if baseline else corrected_out
   inner.mesh=old_inner.mesh if baseline else corrected_in
   if baseline:EnvironmentArt._existing(t.booth,null)
   var prefix:="before" if baseline else "after"
   await shot(t,prefix+"-"+view[0],view[1],view[2])
 if DisplayServer.get_name()=="headless":check(captures==0,"headless inspection does not pretend to capture GPU images")
 t.cozy.portals.opened.window_left=false;t.cozy.portals.windows.window_left.rotation.y=0.
 check(t.cozy.portals.toggle("window_left",Vector3(10.,1.,10.)),"unchanged physical window toggle")
 t.cozy.portals.tweens.window_left.custom_step(.7)
 check(absf(t.cozy.portals.windows.window_left.rotation.y-deg_to_rad(t.cozy.portals.OPEN_DEG))<.001,"unchanged sash hinge angle")
 original.queue_free();host.queue_free();await frames()
 print("SILL_REVIEW ",checks-failed,"/",checks," checks, ",captures," native frames")
 quit(0 if failed==0 else 1)
