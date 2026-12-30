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
 t.power_grid.state.mask=mask;t._sync_breaker_bank(true)
 t.weather.observe(seconds);t._refresh_environment()
 if raining and is_instance_valid(t.weather.wet):
  ck(t.weather.last_surface_damp>.80,"rain matured on real pavement")
  ck(int(t.weather.wet_mat.get_shader_parameter("lamp_mask"))==(mask&127),"rain reflection follows actual breaker bank")
func pose(eye:Vector3,target:Vector3,outside:bool,fov:=65.)->void:
 t.head_look.walk._set_outdoor(outside)
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.camera.projection=Camera3D.PROJECTION_PERSPECTIVE;t.camera.fov=fov
 t._refresh_environment()
func actor_pose(label:String,unit:Node3D,front:Vector3,distance:float,height:float,outside:bool)->void:
 var skels=unit.find_children("*","Skeleton3D",true,false)
 if skels.is_empty():ck(false,"missing rig "+label);return
 var rig:Skeleton3D=skels[0];var i:=rig.find_bone("head")
 if i<0:ck(false,"missing rig head "+label);return
 var center:Vector3=rig.to_global(rig.get_bone_global_pose(i).origin)+Vector3.UP*height
 var head_pose:Transform3D=rig.global_transform*rig.get_bone_global_pose(i)*rig.get_bone_global_rest(i).affine_inverse()
 var nose_bind:=Vector3(.299,1.49,0.) if label.begins_with("14") else Vector3(.202,1.54,0.) if label=="13-thief" else Vector3(0.,.273,-.478) if label.begins_with("12") else Vector3(.382,.515,-.026)
 var nose:Vector3=head_pose*nose_bind
 var facing:Vector3=head_pose.basis*front;facing.y=0.;facing=facing.normalized()
 if label.begins_with("12"):
  # R4 was verified to show the tail from the prior sign; capture both face
  # and side from the opposing azimuth on this live actor.
  facing=-facing
  nose=center+facing*.12
 center=center.lerp(nose,.38)
 var eye:Vector3=center+facing.rotated(Vector3.UP,.20)*distance+Vector3.UP*distance*.13
 if label=="11-zhuchka":eye=Vector3(1.40,.83,-1.79)
 if label=="12b-raccoon-side":eye=center+facing.rotated(Vector3.UP,1.10)*distance+Vector3.UP*.13
 if label=="14b-courier-side":eye=center+facing.rotated(Vector3.UP,.96)*distance+Vector3.UP*.13
 ck((eye-nose).dot(facing)>.05 and unit.is_visible_in_tree(),"visible front face "+label)
 pose(eye,center,outside,44. if label=="11-zhuchka" or label.begins_with("12") else 48.)
func wet_mirror(label:String,fixture:Light3D,surface_y:float,require_visible:bool)->void:
 var eye:Vector3=t.camera.global_position;var source:Vector3=fixture.global_position
 var fraction:float=(eye.y-surface_y)/maxf(.001,eye.y+source.y-2.*surface_y)
 var point:=eye.lerp(source,fraction);point.y=surface_y
 var px:Vector2=t.camera.unproject_position(point)
 var rect:=Rect2(Vector2.ZERO,Vector2(t.viewport.size))
 var visible:bool=not t.camera.is_position_behind(point) and rect.has_point(px)
 print("WET_MIRROR ",label," source=",source," hit=",point," viewport=",t.viewport.size," pixel=",px," visible=",visible)
 if require_visible:ck(visible,"real mirror point lies in "+label+" viewport")
func shot(label:String)->void:
 var filter:=OS.get_environment("NIGHTSHIFT_ART_CAPTURE_FILTER")
 if not filter.is_empty() and not label in filter.split(","):return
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
 t.weather.plan.start=float(n.seconds)-55.;t.weather.observe(float(n.seconds));t._refresh_environment()
 pose(Props.COURT_AT+Vector3(-4.2,1.20,-.35),Props.COURT_AT+Vector3(-5.96,.97,.85),true,63.)
 wet_mirror("reference-camera",t.yard.workshop_spots[0],.07,false)
 await shot("01c-workshop-reference-angle")
 # Diagnostic A/B on identical real world/camera/time, no image processing:
 # remove ONLY the reflective film (keep rainfall, puddles and practicals).
 t.weather.film_mesh.hide();await shot("01d-workshop-no-film");t.weather.film_mesh.show()
 # Same wetness and camera, actual independent breaker transaction.
 t.power_grid.state.mask=0;t._sync_breaker_bank(true);t._refresh_environment()
 ck(int(t.weather.film_mat.get_shader_parameter("lamp_mask"))==0,"wet blackout has no powered reflection")
 await shot("01e-workshop-wet-blackout")
 t.power_grid.state.mask=511;t._sync_breaker_bank(true);t._refresh_environment()
 ck(int(t.weather.film_mat.get_shader_parameter("lamp_mask"))==127,"wet powered reflection restored")
 # Normal standing eye approximately 1.58 m, on the clear workshop approach.
 # This naturally looks down the wet pavement toward the lamp's real mirror
 # point, instead of the close reference camera whose exact hit is offscreen.
 pose(Vector3(-3.3,1.58,2.185),Vector3(-5.3,.32,.50),true,65.)
 wet_mirror("workshop-oblique",t.yard.workshop_spots[0],.07,true)
 await shot("01f-workshop-wet-standing")
 t.weather.film_mesh.hide();await shot("01g-workshop-standing-no-film");t.weather.film_mesh.show()
 t.power_grid.state.mask=0;t._sync_breaker_bank(true);t._refresh_environment()
 await shot("01h-workshop-standing-wet-blackout")
 t.power_grid.state.mask=511;t._sync_breaker_bank(true);t._refresh_environment()
 pose(Props.COURT_AT+Vector3(-3.3,1.58,2.95),Props.COURT_AT+Vector3(-5.66,.86,1.24),true,73.)
 light(511,35.);await shot("01b-workshop-day")
 light(511,35.)
 pose(Vector3(2.42,1.62,-8.2),Vector3(0.,1.4,-12.),true,75.);await shot("02-front-day")
 light(511,350.);await shot("03-front-night")
 light(0,350.);await shot("03b-front-blackout")
 light(511,350.,true);await shot("04-front-rain")
 t.weather.plan.start=float(n.seconds)-55.;t.weather.observe(float(n.seconds));t._refresh_environment()
 pose(Vector3(4.,1.62,-15.9),Vector3(2.7,.1,-11.5),true,65.)
 wet_mirror("front-oblique",t.yard.sack_spot,.04,true)
 await shot("04b-front-wet-standing")
 t.weather.film_mesh.hide();await shot("04c-front-standing-no-film");t.weather.film_mesh.show()
 pose(Vector3(1.7,1.62,2.4),Vector3(0.,1.4,-1.0),true,75.);await shot("05-rear-yard")
 pose(Vector3(4.9,1.72,-7.7),Vector3(0.,1.65,-2.7),true,64.);await shot("06-booth-exterior")
 light(511,350.)
 pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2),false,75.);await shot("07-interior-lit")
 light(128,350.);await shot("07b-interior-desk-only")
 light(0,350.);await shot("08-interior-blackout")
 t.toggle_flashlight();ck(t.flashlight_on,"real flashlight activated in blackout");pose(Vector3(.1,1.62,-2.4),Vector3(.2,.8,-4.2),false,75.);await shot("08b-interior-flashlight");t.release_flashlight()
 light(511,350.)
 pose(Vector3(.54,1.38,-3.18),Vector3(.30,.96,-3.98),false,62.);await shot("07c-interior-props")
 pose(Vector3(1.05,1.27,-3.12),Vector3(1.36,.91,-4.01),false,50.);await shot("07d-tea-closeup")
 light(511,350.)
 pose(Vector3(0,1.447,-3.420),Vector3(0,.808,-3.808),false,65.);await shot("09-desk-solitaire")
 light(511,35.)
 var dog:Node3D=t.cozy.dog
 actor_pose("11-zhuchka",dog,Vector3.RIGHT,.63,.035,false);await shot("11-zhuchka")
 var c=t.raccoons;c.state.phase="active";c.state.last=float(n.seconds)
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*(1.8+float(a.id%6)*.6),.04,-6.8-float(a.id%5)*1.1);a.next=0.
 c.advance(.02)
 if not c.actors.is_empty():
  actor_pose("12-raccoon",c.actors[0].node,Vector3.FORWARD,.57,.02,true);await shot("12-raccoon")
  actor_pose("12b-raccoon-side",c.actors[0].node,Vector3.FORWARD,.73,.02,true);await shot("12b-raccoon-side")
 n.stage="approach";n.progress=.5;t.yard.observe(n,.02)
 if t.yard.thief.visible:
  actor_pose("13-thief",t.yard.thief,Vector3.RIGHT,1.3,.06,true);await shot("13-thief")
 # Actual real approach sample on the walking segment before the door.
 t.supply.props.show_delivery("approach",{},.68)
 t.supply.props._process(.02)
 actor_pose("14-courier",t.supply.props.courier,Vector3.RIGHT,.87,.11,true);await shot("14-courier")
 actor_pose("14b-courier-side",t.supply.props.courier,Vector3.RIGHT,1.10,.11,true);await shot("14b-courier-side")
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
