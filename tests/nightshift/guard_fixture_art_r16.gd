extends SceneTree
# Controlled A/B visual regression in the real mounted standalone game.
# Same seed, time, cameras and actual breaker/flashlight controls on both
# revisions. Software GL rendering evidence, not physical Android FPS.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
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
var checks=0
var failed=0
var metrics={}
var candidate:=false
var enhanced_west:=false
var midnight:=0.
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failed+=1;printerr("FAIL WET_NIGHT: ",label)
 else:print("WET_NIGHT PASS ",label)
 return ok
func frames(k:=2)->void:
 for i in range(k):
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func wait_for(pred:Callable,ms:=100000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func click(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var ev:=InputEventMouseButton.new()
  ev.position=point;ev.global_position=point;ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=pressed
  root.push_input(ev,true)
  await process_frame
func light(mask:int,seconds:float,raining:bool)->void:
 n.seconds=seconds;t.attention.state.energy=1.
 if raining:
  t.weather.plan.kind="storm";t.weather.plan.start=seconds-58.;t.weather.plan.end=seconds+100.;t.weather.plan.strikes=[]
 else:t.weather.plan.kind="clear"
 for i in range(9):
  var bit:=1<<i
  if ((t.power_grid.mask()&bit)!=0)!=((mask&bit)!=0):
   expect(t.toggle_guard_breaker("breaker_"+str(i)),"actual breaker toggle "+str(i))
 expect(t.power_grid.mask()==mask,"actual independent breaker mask "+str(mask))
 t.weather.observe(seconds);t._refresh_environment()
 if raining:
  expect(t.weather.rain>.92 and t.weather.last_surface_damp>.95,"mature real rain")
  expect(int(t.weather.film_mat.get_shader_parameter("lamp_mask"))==(mask&127),"no painted light independent of breakers")
func pose(eye:Vector3,target:Vector3,outside:bool)->void:
 var walk=t.head_look.walk
 # Use the same walking supervision and portal visibility as live play.
 # Merely setting night.outside would leave actual rear fixture parents hidden.
 walk.active=true;walk.suspended=false
 walk._reset_motion(Vector3(eye.x,0.,eye.z));walk._set_outdoor(outside);walk._supervise_view()
 t.supply.props._sync_rear_environment()
 if outside:expect(t.supply.props.rear_extensions.is_visible_in_tree(),"actual outdoor walking state exposes real rear district")
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.camera.projection=Camera3D.PROJECTION_PERSPECTIVE;t.camera.fov=65.
 t._refresh_environment()
func luma(img:Image,box:Rect2)->Dictionary:
 var x0=int(box.position.x*img.get_width())
 var y0=int(box.position.y*img.get_height())
 var x1=int(box.end.x*img.get_width())
 var y1=int(box.end.y*img.get_height())
 var samples:Array[float]=[]
 var total:=0.
 for y in range(y0,y1,4):
  for x in range(x0,x1,4):
   var c=img.get_pixel(x,y)
   var v=.2126*c.r+.7152*c.g+.0722*c.b
   samples.append(v);total+=v
 samples.sort()
 if samples.is_empty():return {}
 var k=samples.size()
 return {"mean":total/k,"p50":samples[int(k*.5)],"p90":samples[int(k*.90)],"p10":samples[int(k*.10)],"contrast":samples[int(k*.90)]-samples[int(k*.10)]}
func shot(label:String)->void:
 var started:=Time.get_ticks_msec()
 await frames(3)
 var settle_ms:=Time.get_ticks_msec()-started
 if DisplayServer.get_name()=="headless":return
 var v:SubViewport=t.viewport
 var img:=v.get_texture().get_image()
 if not expect(img!=null and not img.is_empty(),"actual rendered "+label):return
 expect(img.save_png(out.path_join(label+".png"))==OK,"saved PNG "+label)
 # Ground and object ROIs exclude sky, UI and hand model at the lower right.
 var object_roi=Rect2(.20,.24,.52,.53)
 var ground_roi=Rect2(.23,.64,.48,.28)
 var beam_roi=Rect2(.38,.38,.24,.27)
 var data={"object":luma(img,object_roi),"ground":luma(img,ground_roi),"beam":luma(img,beam_roi),
  "settle_ms":settle_ms,"draws":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
  "triangles":v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
  "vram":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}
 metrics[label]=data
 print("WET_NIGHT FRAME ",label," ",JSON.stringify(data))
func workshop()->void:
 pose(Vector3(-3.3,1.58,2.185),Vector3(-5.3,.32,.50),true)
func front()->void:
 pose(Vector3(4.,1.62,-15.9),Vector3(2.7,.1,-11.5),true)
func interior()->void:
 pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2),false)
func _test()->void:
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://wet-night"
 DirAccess.make_dir_recursive_absolute(out)
 candidate=OS.get_environment("AUDIT_GROUP")=="rain"
 enhanced_west=OS.get_environment("NIGHTSHIFT_WEST_BOUNCE")=="1"
 var hand:=Watch.create_shift(0,13);n=hand.night
 n.raids=[];n.radio={};n.chatter=[]
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if not expect(Context.checked_in(t),"actual check-in transaction"):quit(1);return
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.view_in_motion=false
 Engine.time_scale=.00001
 n.raids=[];n.radio={};n.chatter=[]
 var span=Watch.duration(n)
 midnight=Watch.active_seconds_at_minutes(285.,span,int(n.get("clock_profile",0)))
 var dark:float=t.yard.darkness(midnight)
 expect(dark>.96,"fixture civil time is real full night: "+str(Watch.clock({"seconds":midnight,"span":span,"clock_profile":1})))
 if candidate:
  expect(t.weather.has_method("sync_visual_exposure"),"new runtime actually mounted")
  expect(t.weather.film_sources>=4 and t.weather.film_vertices.size()>24,"real pavement surface")
  expect(t.weather.wet.multimesh.instance_count==21 and t.weather.wet.multimesh.visible_instance_count==0,"legacy overlapping puddle planes not rendered")
  expect(t.weather.splash.multimesh.visible_instance_count==0,"ripples use pavement not floating splashes")
  var pool_bound:Variant=t.weather.film_mat.get_shader_parameter("pool_map_bound")
  if not expect(typeof(pool_bound)==TYPE_BOOL and pool_bound==true,"authored organic wet-depth mask bound and shader compiled"):quit(1);return
 light(511,35.,false)
 if OS.get_environment("NS_TERMINAL_ONLY")=="1":
  var checkin:Node3D=t.checkin_terminal
  expect(is_instance_valid(checkin) and checkin.has_node("GuardTimeclockHousing"),"guard terminal mounted")
  expect(checkin.position.is_equal_approx(t.CHECKIN_ORIGIN),"visual and original collision share corrected anchor")
  expect(checkin.position.x-.092> -1.50 and checkin.position.x+.092< -1.187,"entire mounting plate on clear timber between door jamb and curtain")
  expect(absf(checkin.position.z-.081-(-4.408))<.002,"rear mounting plate flush to timber")
  var existing:=checkin.find_child("ShiftClock_body",true,false) as MeshInstance3D
  expect(is_instance_valid(existing) and existing.has_meta("guard_walk_collider"),"original physical check-in collision kept")
  pose(Vector3(-1.07,1.43,-3.69),checkin.position+Vector3(0,.115,.06),false);t.camera.fov=38.;await shot("terminal_close")
  pose(Vector3(-.75,1.56,-2.93),Vector3(-1.36,1.37,-4.30),false);t.camera.fov=60.;await shot("terminal_overview")
  Engine.time_scale=1.
  print("FIXTURE_DONE ",checks-failed,"/",checks)
  quit(0 if failed==0 else 1);return
 var cabinet=t.supply.props.cabinet
 var door=t.supply.props.cabinet_door
 expect(is_instance_valid(door),"actual cabinet hinge intact")
 pose(Vector3(1.46,1.62,-3.18),Vector3(2.05,1.56,-4.27),false);await shot("prop_cabinet")
 pose(Vector3(1.78,1.60,-3.60),Vector3(2.21,1.45,-4.14),false);t.camera.fov=43.;await shot("cabinet_hardware_close")
 var d:Node3D=t.diagnostic
 var x:Transform3D=d.look_pose();pose(x.origin,d.position,false);t.camera.fov=52.;await shot("prop_electrical")
 d._set_open_preview(true);d.set_lamps(5);await shot("diagnostic_open")
 d._set_open_preview(false)
 var terminal:Node3D=t.checkin_terminal
 expect(is_instance_valid(terminal) and terminal.has_node("GuardTimeclockHousing"),"new authored terminal mounted")
 var old:=terminal.find_child("ShiftClock_body",true,false) as MeshInstance3D
 expect(is_instance_valid(old) and not old.visible and old.has_meta("guard_walk_collider"),"old hidden collision geometry kept")
 pose(terminal.position+Vector3(.29,.27,.638),terminal.position+Vector3(0,.11,.06),false);t.camera.fov=38.;await shot("terminal_close")
 Engine.time_scale=1.
 print("FIXTURE_DONE ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
