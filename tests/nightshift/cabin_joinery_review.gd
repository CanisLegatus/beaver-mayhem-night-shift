extends SceneTree
## Matched real Guard Shift camera/time captures. Run the exact same fixture
## on published v0.4.3 and the corrected candidate. Native renderer only
## writes images; headless mode verifies scene mount, material and lamp states.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class SoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=SoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class HostContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var t:Control
var n:Dictionary
var out:String
var captured:=0
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL CABIN ",label)
func frames(k:int=2)->void:
 for i in k:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func light(mask:int,seconds:float)->void:
 n.seconds=seconds;t.attention.state.energy=1.;t.weather.plan.kind="clear"
 t.power_grid.state.mask=mask;t._sync_breaker_bank(true)
 t.weather.observe(seconds);t._refresh_environment()
func pose(eye:Vector3,target:Vector3,fov:=75.)->void:
 t.head_look.walk._set_outdoor(false)
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.camera.projection=Camera3D.PROJECTION_PERSPECTIVE;t.camera.fov=fov
 t._refresh_environment()
func ceiling_pose()->void:pose(Vector3(.75,1.58,-2.36),Vector3(-1.85,2.95,-3.02))
func shot(label:String)->void:
 await frames(2)
 if DisplayServer.get_name()!="headless" and not out.is_empty():
  var im:=root.get_texture().get_image()
  ck(im!=null and not im.is_empty(),"real rendered "+label)
  if im!=null and not im.is_empty():ck(im.save_png(out.path_join(label+".png"))==OK,"save "+label)
  captured+=1
 var v:SubViewport=t.viewport
 print("CABIN_FRAME ",label," visible_draws=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," triangles=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," video_mem=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
func _test()->void:
 root.size=Vector2i(1280,576)
 out=OS.get_environment("NIGHTSHIFT_ART_CAPTURE_DIR")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 var hand:=Watch.create_shift(0,13);n=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),25,250.)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,OS.get_environment("NIGHTSHIFT_ART_CAPTURE_LOW")=="1")
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(2)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 Engine.time_scale=.00001
 ck(t.checkin_waiting(),"actual pre-checkin scene mounted")
 if OS.get_environment("NIGHTSHIFT_ART_EXPECT_JOINERY")=="1":
  var mounted:Dictionary={}
  for mesh:MeshInstance3D in t.space.find_children("*","MeshInstance3D",true,false):
   if mesh.mesh==null:continue
   for i in mesh.mesh.get_surface_count():
    var material:=mesh.get_active_material(i)
    if material and material.resource_name.begins_with("NS/cabin_joinery/"):
     var kind:=material.resource_name.get_slice("/",2)
     mounted[kind]=int(mounted.get(kind,0))+1
  ck(mounted=={"wall":6,"ceiling":6,"beam":1},"actual mounted role surfaces after all art passes")
  print("CABIN_MOUNT ",mounted)
 light(0,0.);ceiling_pose();await shot("01-precheck-ceiling")
 pose(Vector3(.55,1.58,-2.40),Vector3(-1.95,2.25,-3.07));await shot("02-precheck-overview")
 ck(not t.cozy.ceiling_fill.visible and not t.shed_light.visible,"precheck lamps remain off")
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 light(0,35.);ceiling_pose();await shot("03-day-ceiling")
 light(511,350.);ceiling_pose();await shot("04-night-ceiling-lit")
 ck(t.cozy.ceiling_fill.visible and t.cozy.ceiling_fill.light_energy>0.,"room circuit powers actual ceiling fixture")
 pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2));await shot("05-night-desk-lit")
 light(128,350.);await shot("06-night-desk-only")
 ck(not t.cozy.ceiling_fill.visible and t.shed_light.visible,"independent desk circuit")
 light(0,350.);await shot("07-night-blackout")
 ck(not t.cozy.ceiling_fill.visible and not t.shed_light.visible,"blackout still extinguishes lights")
 Engine.time_scale=1.
 t.sound.set_focused(false);host.queue_free();await frames(4)
 print("CABIN_CAPTURE_DONE ",captured," native shots; ",checks-failures,"/",checks," checks")
 quit(0 if failures==0 else 1)
