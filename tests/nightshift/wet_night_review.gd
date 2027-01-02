extends SceneTree
# Controlled A/B visual regression in the real mounted standalone game.
# Same seed, time, cameras and actual breaker/flashlight controls on both
# revisions. Software GL rendering evidence, not physical Android FPS.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var game:Control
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
 candidate=OS.get_environment("NIGHTSHIFT_WET_CANDIDATE")=="1"
 enhanced_west=OS.get_environment("NIGHTSHIFT_WEST_BOUNCE")=="1"
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false
 root.add_child(game)
 await frames(4)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not expect(b!=null and not b.disabled,"real menu NewShift"):quit(1);return
 await click(b)
 if not expect(await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),60000),"real first-person apartment mounted"):quit(1);return
 var apt=game.home_room
 # This test is about the watch. Suppress only desktop software draw during
 # apartment transition/loading, then restore the actual watch renderer.
 apt.viewport.disable_3d=true
 apt.body.position=Vector3(-.84,0.,4.57);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await physics_frame
 if not expect(apt.interact(),"real physical door interaction"):quit(1);return
 if not expect(await wait_for(func():return game.mode=="intro",15000),"real day-title transition"):quit(1);return
 # Deterministic visual fixture: retain the real route with a known storm seed.
 game.shift=Watch.create_shift(0,13)
 game.shift.night[Campaign.KEY]=Campaign.create(1)
 if not expect(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table),30000),"real guard scene mounted"):quit(1);return
 t=game.table;n=t.night
 if t.has_meta("guard_warming"):t.viewport.disable_3d=true
 if not expect(await wait_for(func():return not t.has_meta("guard_warming"),240000),"actual guard prewarm finished"):quit(1);return
 t.viewport.disable_3d=false;t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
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
 light(0,35.,false);workshop();await shot("01_workshop_day")
 front();await shot("02_front_day")
 light(511,midnight,true);workshop();await shot("03_workshop_rain_on")
 expect(t.yard.workshop_spots[0].is_visible_in_tree(),"actual powered west fixture visible in tree, not mask-only reflection")
 if enhanced_west:
  expect(is_instance_valid(t.yard.get("west_apron_bounce")) and t.yard.get("west_apron_bounce").is_visible_in_tree(),"actual west local bounce linked to powered breaker")
 front();await shot("04_front_rain_on")
 light(0,midnight,true);workshop();await shot("05_workshop_rain_off")
 expect(not t.yard.workshop_spots[0].is_visible_in_tree() and is_zero_approx(t.yard.workshop_spots[0].light_energy),"actual west light off")
 if enhanced_west:
  expect(not t.yard.get("west_apron_bounce").is_visible_in_tree() and is_zero_approx(t.yard.get("west_apron_bounce").light_energy),"west local bounce blacked out with real breaker")
 front();await shot("06_front_rain_off")
 t.toggle_flashlight();expect(t.flashlight_on and t.flashlight.visible,"real flashlight activated")
 workshop();await shot("07_workshop_rain_flashlight")
 if candidate:
  var beam_on:Variant=t.weather.film_mat.get_shader_parameter("portable_beam")
  if not expect(typeof(beam_on)==TYPE_BOOL and beam_on==true,"wet optics react to actual flashlight"):quit(1);return
 front();await shot("08_front_rain_flashlight")
 t.release_flashlight();t._refresh_environment()
 if candidate:
  var beam_off:Variant=t.weather.film_mat.get_shader_parameter("portable_beam")
  if not expect(typeof(beam_off)==TYPE_BOOL and beam_off==false,"no phantom flashlight reflection"):quit(1);return
 light(511,midnight,true)
 pose(Vector3(-5.25,1.58,1.88),Vector3(-5.31,.07,1.08),true)
 await shot("09_ripple_ground")
 n.seconds=midnight+.29;t.weather.observe(n.seconds);t._refresh_environment()
 await shot("10_ripple_ground_next")
 light(511,midnight,false);interior();await shot("11_interior_on")
 light(0,midnight,false);interior();await shot("12_interior_off")
 t.toggle_flashlight();expect(t.flashlight_on,"interior real flashlight")
 interior();await shot("13_interior_flashlight")
 t.release_flashlight()
 light(16,midnight,true);workshop();await shot("14_workshop_west_only")
 expect(t.yard.workshop_spots[0].is_visible_in_tree() and not t.yard.workshop_spots[1].is_visible_in_tree(),"single west breaker controls physical fixture only")
 if enhanced_west:expect(t.yard.get("west_apron_bounce").is_visible_in_tree(),"single west breaker controls local optical return")
 var f=FileAccess.open(out.path_join("metrics.json"),FileAccess.WRITE)
 f.store_string(JSON.stringify(metrics,"  "));f.close()
 if candidate:
  for a in [["03_workshop_rain_on","05_workshop_rain_off","07_workshop_rain_flashlight"],["04_front_rain_on","06_front_rain_off","08_front_rain_flashlight"]]:
   var on:float=metrics[a[0]].object.mean
   var off:float=metrics[a[1]].object.mean
   var torch:float=metrics[a[2]].beam.mean
   expect(off<.12 and on>off+.055,"blackout loses actual object visibility and practical restores local area")
   expect(torch>metrics[a[1]].beam.mean+.055,"flashlight restores central ROI in blackout")
 Engine.time_scale=1.
 t.sound.set_focused(false);game.queue_free();await frames(2)
 print("WET_NIGHT_DONE ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
