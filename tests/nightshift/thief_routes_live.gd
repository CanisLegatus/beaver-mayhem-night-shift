extends SceneTree
## Actual mounted guard scene, real actor models/lighting, deterministic
## appointments and camera inspection. Native capture is optional; headless
## execution validates the same scene and gameplay state without fake images.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Raccoons=preload("res://scripts/jobs/guard_raccoon_state.gd")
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
var folder:=""
var checks:=0
var fails:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1;printerr("FAIL LIVE THIEVES ",label)
func frames(k:=2)->void:
 for i in k:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(label:String,eye:Vector3,target:Vector3,fov:=55.)->void:
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP);t.camera.fov=fov
 t._refresh_environment()
 await frames(2)
 if DisplayServer.get_name()!="headless" and not folder.is_empty():
  var im:Image=t.viewport.get_texture().get_image()
  ck(im!=null and not im.is_empty() and im.save_png(folder.path_join(label+".png"))==OK,"native actual viewport "+label)
 print("THIEF_FRAME ",label," draws=",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," tris=",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
func step(dt:float,outdoors:=false)->void:
 var walk=t.head_look.walk
 walk.active=outdoors;walk.suspended=false;walk._reset_motion(Vector3(0.,0.,-7.5) if outdoors else Vector3(.4,0.,-2.7));walk._set_outdoor(outdoors)
 n.front_guard=outdoors
 Night.tick(n,dt);Radio.step(n);t._raid_events();t.yard.observe(n,dt);t.raid_cast.sync(n,dt)
func mount(seed:int)->void:
 var hand:=Night.create_shift(0,seed);n=hand.night
 n[Campaign.KEY]=Campaign.create(1)
 n.raids=[[32,12,10,0,1,-60,30],[70,13,9,1,1,20,-40],[108,8,7,2,3,100,60]]
 n.radio={};n.chatter=[];n.raccoons=Raccoons.seed_state(seed,2,1300.)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.supply_stock.satiety=65.
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 ck(Context.checked_in(t),"physical check-in succeeds")
 ck(n.has(Group.KEY) and is_instance_valid(t.raid_cast),"campaign automatically mounts one bounded cast")
 # Simulate a shift saved by the previous catalog, exact old path indexes.
 n.thief_group.erase("catalog");n.thief_group.erase("scout_plan");n.thief_group.erase("scout_index")
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.weather.plan.kind="clear";t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 t.weather.observe(n.seconds);t._refresh_environment()
func _test()->void:
 root.size=Vector2i(960,450)
 folder=OS.get_environment("NIGHTSHIFT_THIEF_CAPTURE_DIR")
 if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
 var chosen:=0
 for seed in range(5000):
  var fake:Dictionary=Night.create_shift(0,seed).night
  fake.raids=[[32,12,10,0,1,-60,30],[70,13,9,1,1,20,-40],[108,8,7,2,3,100,60]]
  var a:=Group.route_choice(fake,0,25);var b:=Group.route_choice(fake,1,25)
  if a>=0 and a<=8 and b>=0 and b<=8 and a%2!=b%2:chosen=seed;break
 await mount(chosen)
 step(32.,true)
 var row:Dictionary=n.thief_group.actors[0]
 for i in range(180):
  if row.mode=="hide":break
  step(.1,true)
 var actor:Node3D=t.raid_cast.body(row.id)
 ck(row.mode=="hide" and actor.visible,"real visitor stationary behind authored cover")
 var hidden:=actor.global_position
 var rig:Skeleton3D=t.raid_cast.active_nodes[row.id].cast.thief_skin
 var head:=rig.find_bone("head")
 ck(rig.get_bone_global_pose(head).origin.y<1.43,"actual lowered skinned head")
 var eye:=hidden+Vector3(1.7 if hidden.x<0. else -1.7,1.55,3.8)
 await capture("01-crouched-cover-inspection",eye,hidden+Vector3.UP*.7,50.)
 while n.seconds<70.:step(minf(.25,70.-n.seconds),true)
 for i in range(180):
  if n.thief_group.actors.size()>=2 and n.thief_group.actors[1].mode=="hide":break
  step(.1,true)
 ck(n.thief_group.actors.size()>=2 and actor.global_position.distance_to(hidden)<.001,"second actor arrives while first remains physically hidden")
 await capture("02-independent-visitors-inspection",Vector3(0.,2.15,-11.8),Vector3(0.,.9,-16.),74.)
 var previous:float=row.watch.progress
 for i in range(60):
  step(.1,false)
  if row.watch.progress>previous+.03:break
 ck(row.watch.progress>previous+.03,"leaving the yard resumes actual appointment")
 await capture("03-resuming-visitor-inspection",actor.global_position+Vector3(2.1,1.58,3.2),actor.global_position+Vector3.UP*.8,52.)
 var old_host:=t.get_parent();old_host.queue_free();await frames(2)
 var roof_seed:=0
 for seed in range(1000):
  var fake:Dictionary=Night.create_shift(0,seed).night;fake.raids=[[32,12,10,0,1,-60,30],[70,13,9,1,1,20,-40],[108,8,7,2,3,100,60]]
  if Group.route_choice(fake,0,25)==24:roof_seed=seed;break
 await mount(roof_seed)
 step(32.,false)
 var jumper:Dictionary=n.thief_group.actors[0]
 ck(jumper.route==24,"seed selects authored rooftop route")
 var saw_jump:=false
 for i in range(400):
  step(.1,false)
  if jumper.watch.stage=="approach" and float(t.yard.cautious_route_sample(jumper.route,jumper.bag,float(jumper.watch.progress)).jump)>.22:
   saw_jump=true;break
 ck(saw_jump,"actual rooftop actor airborne on authored jump")
 actor=t.raid_cast.body(jumper.id)
 await capture("04-rooftop-jump-inspection",Vector3(4.,2.,-7.2),actor.global_position+Vector3.UP*.8,62.)
 for i in range(60):
  step(.1,false)
  if jumper.landings>0:break
 ck(jumper.landings==1,"one real landing contact")
 await capture("05-rooftop-landing-inspection",actor.global_position+Vector3(2.7,1.6,3.4),actor.global_position+Vector3.UP*.6,55.)
 ck(Night.valid(n),"actual campaign scene persists independent actors")
 print("THIEF_LIVE ",checks-fails,"/",checks)
 quit(int(fails>0))
