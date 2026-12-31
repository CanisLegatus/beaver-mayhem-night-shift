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
 candidate=false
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
 var props=t.supply.props
 expect(is_instance_valid(props.handset) and props.handset.position.distance_to(Vector3(0,.114,-.048))<.0005,"receiver retains actual historical rest pivot")
 expect(is_instance_valid(props.dial) and props.dial.position.distance_to(Vector3(0,.078,.024))<.0005,"finger wheel retains animation pivot")
 expect(is_instance_valid(props.phone_cord) and props.phone_cord.mesh.get_surface_count()==1,"physical connected receiver cable mounted")
 var count:int=props.phone_cord.rebuilds
 props.phone_cord.refresh();expect(props.phone_cord.rebuilds==count,"idle cable cannot churn resources")
 var p=preload("res://scripts/jobs/guard_supply_props.gd").POSE
 var row:Array=p.phone;pose(row[0],row[1],false);t.camera.fov=row[2];await shot("prop_phone")
 props.animate_action("phone")
 props.prop_tweens.phone.custom_step(.45)
 props.phone_cord.refresh()
 expect(props.handset.position.distance_to(Vector3(-.034,.201,.015))<.005,"production handset lift action moves correct pivot")
 expect(absf(props.dial.rotation.y)>.05,"real dial rotates independently during phone action")
 expect(props.phone_cord.last_end.distance_to(props.handset.transform*props.phone_cord.HANDSET_JACK)<.001 and props.phone_cord.rebuilds>count,"cord tracks moving terminal")
 await shot("prop_phone_lifted")
 props._lower_phone();props.prop_tweens.phone.custom_step(.35);props.phone_cord.refresh()
 expect(props.handset.position.distance_to(Vector3(0,.114,-.048))<.0005 and absf(props.dial.rotation.y)<.001,"actual hangup restores handset and dial")
 row=p.radio;pose(row[0],row[1],false);t.camera.fov=row[2]
 expect(is_instance_valid(props.radio_lamp),"physical pilot lamp bound")
 props.set_radio_active(true);expect(props.radio_lamp.emission_enabled,"existing radio signal activates actual jewel")
 await shot("prop_radio")
 props.set_radio_active(false);expect(not props.radio_lamp.emission_enabled,"radio jewel extinguished")
 expect(is_instance_valid(t.cozy.task_fixture.find_child("DeskGlassBulb",true,false)) and is_instance_valid(t.cozy.task_bulb),"lamp existing emissive fixture retained")
 expect(t.cozy.task_fixture.position.distance_to(Vector3(.50,.80,-4.22))<.001,"physical lamp clear of radio")
 expect(t.shed_light.global_position.distance_to(t.cozy.task_fixture.to_global(Vector3(0,.244,.105)))<.005,"actual light follows revised physical lamp")
 interior();await shot("prop_overview")
 light(0,midnight,false);expect(not t.shed_light.visible and t.cozy.task_bulb.emission_energy_multiplier==0.,"real breakers extinguish desk light and emissive bulb")
 light(128,midnight,false);expect(t.shed_light.visible and t.cozy.task_bulb.emission_energy_multiplier>0.,"real desk breaker restores actual lamp")
 pose(Vector3(.29,1.42,-3.39),Vector3(.48,1.,-4.1),false);t.camera.fov=52.;await shot("prop_lamp_night")
 Engine.time_scale=1.
 print("DESK_REVIEW_DONE ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
