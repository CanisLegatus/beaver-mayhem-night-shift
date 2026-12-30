extends SceneTree
# Deterministic capture camera/time fixtures in the real running guard scene.
# Full player-input/shift lifecycle separately covered by production QA.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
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
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 if not ok:failures+=1;printerr("FAIL ART_CAPTURE ",label)
func frames(k:int=2)->void:
 for i in k:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func light(mask:int,seconds:float,raining:=false)->void:
 n.seconds=seconds;t.attention.state.energy=1.
 if raining:
  t.weather.plan.kind="storm";t.weather.plan.start=seconds-24.;t.weather.plan.end=seconds+100.
 else:t.weather.plan.kind="clear"
 t.weather.observe(seconds)
 t.power_grid.state.mask=mask;t._sync_breaker_bank(true);t._refresh_environment()
func pose(eye:Vector3,target:Vector3,outside:bool,fov:=65.)->void:
 t.head_look.walk._set_outdoor(outside)
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.camera.projection=Camera3D.PROJECTION_PERSPECTIVE;t.camera.fov=fov
 t._refresh_environment()
func shot(label:String)->void:
 await frames(1)
 var v:SubViewport=t.viewport
 if DisplayServer.get_name()!="headless" and not out.is_empty():
  var im:=v.get_texture().get_image();ck(im!=null and not im.is_empty(),"real rendered "+label)
  if im!=null and not im.is_empty():ck(im.save_png(out.path_join(label+".png"))==OK,"save "+label)
 captured+=1
 print("ART_FRAME ",label," visible_draws=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," triangles=",v.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," video_mem=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
func _test()->void:
 root.size=Vector2i(1280,720)
 if OS.get_environment("NIGHTSHIFT_ART_CAPTURE_SMALL")=="1":root.size=Vector2i(960,540)
 out=OS.get_environment("NIGHTSHIFT_ART_CAPTURE_DIR")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 var hand:=Watch.create_shift(0,13);n=hand.night
 n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),25,250.)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 if not Context.checked_in(t):printerr("FAIL check-in fixture");quit(2);return
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
 t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 Engine.time_scale=.00001
 # Permanent scene, same poses for baseline/after, no decorative photograph.
 light(511,350.,true)
 pose(Props.COURT_AT+Vector3(-3.3,1.58,2.95),Props.COURT_AT+Vector3(-5.66,.86,1.24),true,73.)
 await shot("01-workshop-rain")
 light(511,35.);await shot("01b-workshop-day")
 light(511,35.)
 pose(Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.),true,75.);await shot("02-front-day")
 light(511,350.);await shot("03-front-night")
 light(0,350.);await shot("03b-front-blackout")
 light(511,350.,true);await shot("04-front-rain")
 pose(Vector3(1.7,1.62,2.4),Vector3(0.,1.4,-1.0),true,75.);await shot("05-rear-yard")
 pose(Vector3(3.35,1.62,-1.22),Vector3(-.4,.95,-3.3),true,65.);await shot("06-booth-exterior")
 light(511,350.)
 pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2),false,75.);await shot("07-interior-lit")
 light(128,350.);await shot("07b-interior-desk-only")
 light(0,350.);await shot("08-interior-blackout")
 t.toggle_flashlight();ck(t.flashlight_on,"real flashlight activated in blackout");pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2),false,75.);await shot("08b-interior-flashlight");t.release_flashlight()
 light(511,350.)
 pose(Vector3(.54,1.38,-3.18),Vector3(.30,.96,-3.98),false,62.);await shot("07c-interior-props")
 light(511,350.)
 pose(Vector3(0,1.447,-3.420),Vector3(0,.808,-3.808),false,65.);await shot("09-desk-solitaire")
 light(511,35.)
 var dog:Node3D=t.cozy.dog
 pose(Vector3(1.34,.98,-1.94),Vector3(1.907,.635,-1.326),false,54.);await shot("11-zhuchka")
 var c=t.raccoons;c.state.phase="active";c.state.last=float(n.seconds)
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*(1.8+float(a.id%6)*.6),.04,-6.8-float(a.id%5)*1.1);a.next=0.
 c.advance(.02)
 if not c.actors.is_empty():
  var p:Vector3=c.actors[0].node.global_position+Vector3.UP*.32
  pose(p+Vector3(.28,.12,.68),p,true,50.);await shot("12-raccoon")
 n.stage="approach";n.progress=.5;t.yard.observe(n,.02)
 if t.yard.thief.visible:
  var p:Vector3=t.yard.thief.global_position+Vector3.UP*.80
  pose(p+Vector3(1.6,.6,1.6),p,true,53.);await shot("13-thief")
 t.supply.props.show_delivery("knock",{},1.)
 var q:Vector3=t.supply.props.courier.global_position+Vector3.UP*.85
 pose(q+Vector3(1.4,.6,1.85),q,true,55.);await shot("14-courier")
 light(511,350.)
 pose(Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.),true,75.)
 c.state.service_due=float(n.seconds)-14.;c.state.service_at=c.state.service_due;c.state.service_end=float(n.seconds)+52.;c.state.phase="service";c.state.service_started=true;c.state.service_failure_selected=false
 for a:Dictionary in c.state.actors:a.panic_at=float(n.seconds)
 c.advance(.02);await shot("15-pest")
 pose(Vector3(.1,1.62,-2.4),Vector3(.2,1.05,-4.2),false,65.)
 t.salt.switch_aim();t.salt.animator.advance(.65)
 for i in 45:t.salt._process(.02)
 await shot("16-first-person-rifle")
 t.toggle_flashlight();await shot("17-first-person-flashlight")
 Engine.time_scale=1.
 t.sound.set_focused(false);host.queue_free();await frames(4)
 print("ART_CAPTURE_DONE ",captured," shots; failures=",failures)
 quit(0 if failures==0 else 1)
