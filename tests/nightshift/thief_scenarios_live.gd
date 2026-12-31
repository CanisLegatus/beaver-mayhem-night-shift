extends SceneTree
## Actual mounted Night Shift guard scene. Deterministic appointment seeds
## exercise the new catalog through the same game path, without repositioning
## actors or replacing meshes. Only the inspection camera is repositioned.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Raccoons=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Routes=preload("res://scripts/jobs/guard_thief_routes.gd")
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
var ids:Array[int]=[]
var scouts:Array[int]=[]
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1;printerr("FAIL LIVE SCENARIO ",label)
func frames(k:=2)->void:
 for i in k:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(label:String,eye:Vector3,target:Vector3,fov:=55.)->void:
 # The real game culls invisible rear extensions while indoors. Inspection
 # must use the actual outdoor visibility state, not move only the camera
 # while leaving the player indoor and accidentally hide physical roofs.
 var outside:=not label.begins_with("01")
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk._set_outdoor(outside);walk._supervise_view()
 t.supply.props._sync_rear_environment()
 if outside:ck(t.supply.props.rear_extensions.visible,"actual outdoor rear geometry is enabled")
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP);t.camera.fov=fov
 t._refresh_environment()
 await frames(2)
 if DisplayServer.get_name()!="headless" and not folder.is_empty():
  var im:Image=t.viewport.get_texture().get_image()
  ck(im!=null and not im.is_empty() and im.save_png(folder.path_join(label+".png"))==OK,"native actual viewport "+label)
 print("SCENARIO_FRAME ",label," calls=",t.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
func step(dt:float)->void:
 var walk=t.head_look.walk
 walk.active=false;walk.suspended=false;walk._reset_motion(Vector3(.4,0.,-2.7));walk._set_outdoor(false)
 n.front_guard=false
 Night.tick(n,dt);Radio.step(n);t._raid_events();t.yard.observe(n,dt);t.raid_cast.sync(n,dt)
func mount(route:int,scout:bool)->void:
 if is_instance_valid(t):
  t.get_parent().queue_free();await frames(2)
 var chosen:=-1
 for seed in range(5000):
  var fake:Dictionary=Night.create_shift(0,seed).night;fake.raids=[[32,12,10,0,1,-60,30],[980,13,9,1,1,20,-40]]
  var pick:int=scouts[posmod(hash([seed,0,"scout-route"]),scouts.size())] if scout else Group.route_choice(fake,0,25,ids)
  if pick==route:chosen=seed;break
 ck(chosen>=0,"reachable scenario seed")
 var hand:=Night.create_shift(0,chosen);n=hand.night
 n[Campaign.KEY]=Campaign.create(1)
 n.raids=[[980,13,9,1,1,20,-40]] if scout else [[32,12,10,0,1,-60,30],[980,13,9,1,1,20,-40]]
 n.radio={};n.chatter=[];n.raccoons=Raccoons.seed_state(chosen,2,1300.)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.supply_stock.satiety=65.
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 ck(Context.checked_in(t),"physical check-in succeeds")
 ck(n.thief_group.catalog==2,"new paid campaign automatically selects expanded catalog")
 n.thief_group.scout_plan=[32] if scout else []
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.weather.plan.kind="clear";t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 t.weather.observe(n.seconds);t._refresh_environment()
 step(32.)
 ck(n.thief_group.actors.size()==1 and n.thief_group.actors[0].route==route,"actual scene instantiated the named scenario")
func route_id(name:String)->int:
 var routes:=Routes.scenario_routes()
 for i in routes.size():
  if routes[i].id==name:return 25+i
 return -1
func _test()->void:
 root.size=Vector2i(960,450)
 folder=OS.get_environment("NIGHTSHIFT_SCENARIO_CAPTURE_DIR")
 if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
 var routes:=Routes.scenario_routes()
 for i in routes.size():
  if routes[i].role=="observe_only":scouts.append(25+i)
  else:ids.append(25+i)
 if OS.get_environment("NIGHTSHIFT_SCENARIO_ONLY")=="neighbor":
  await mount(route_id("north_tenement_rooftop_silhouette"),true)
  var neighbor:Dictionary=n.thief_group.actors[0]
  for _i in range(1100):
   step(.1)
   if neighbor.mode=="look":break
  var silhouette:Node3D=t.raid_cast.body(neighbor.id)
  ck(neighbor.mode=="look" and silhouette.global_position.y>6.9 and not Group.active(n),"real far neighboring roof observer without bag/false threat")
  await capture("08-neighbor-rooftop-player-eye",Vector3(0.,1.58,-16.5),silhouette.global_position+Vector3.UP*.8,55.)
  await capture("09-neighbor-rooftop-inspection",silhouette.global_position+Vector3(2.5,1.8,-3.4),silhouette.global_position+Vector3.UP*.8,55.)
  ck(Night.valid(n),"neighbor observer checkpoint persists")
  print("SCENARIO_NEIGHBOR_LIVE ",checks-fails,"/",checks);quit(int(fails>0));return
 if OS.get_environment("NIGHTSHIFT_SCENARIO_ONLY")=="garage":
  await mount(route_id("west_garage_roof_watch"),true)
  var watcher:Dictionary=n.thief_group.actors[0]
  for _i in range(900):
   step(.1)
   if watcher.mode=="look":break
  var silhouette:Node3D=t.raid_cast.body(watcher.id)
  ck(watcher.mode=="look" and silhouette.global_position.y>2.9,"actual garage roof watcher")
  await capture("05-garage-roof-lookout-player-eye",Vector3(-1.6,1.58,-.2),silhouette.global_position+Vector3.UP*.8,67.)
  await capture("06-garage-roof-lookout-inspection",silhouette.global_position+Vector3(2.2,1.5,-3.4),silhouette.global_position+Vector3.UP*.8,55.)
  print("SCENARIO_GARAGE_LIVE ",checks-fails,"/",checks);quit(int(fails>0));return
 var wanted:=route_id("booth_roof_window_inversion")
 await mount(wanted,true)
 var row:Dictionary=n.thief_group.actors[0]
 for _i in range(800):
  step(.10)
  if row.mode=="look" and Group.peek_fraction(row,float(n.seconds))>.98:break
 var actor:Node3D=t.raid_cast.body(row.id)
 var rig:Skeleton3D=t.raid_cast.active_nodes[row.id].cast.thief_skin
 var head:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head")).origin)
 ck(row.mode=="look" and actor.basis.y.dot(Vector3.UP)<-.85 and head.y<actor.global_position.y-1.1,"roof-anchored inverted visitor in actual booth")
 await capture("01-upside-down-window-player-eye",Vector3(-.43,1.57,-3.35),Vector3(-.68,1.78,-4.65),63.)
 ck(not t.camera.is_position_behind(head) and Rect2(Vector2.ZERO,t.viewport.get_visible_rect().size).has_point(t.camera.unproject_position(head)),"inverted head lies within player camera frustum")
 var portals=t.cozy.portals
 for key in ["window_left","window_right"]:
  if portals.opened[key]:
   portals.toggle(key,Vector3(-.43,0.,-3.35));portals.tweens[key].custom_step(.60)
 ck(not portals.opened.window_left and absf(portals.windows.window_left.rotation.y)<.001 and head.z< -4.51,"actual closed glass, hanging muzzle stays outside wall plane")
 await capture("01b-upside-down-window-closed",Vector3(-.43,1.57,-3.35),Vector3(-.68,1.78,-4.65),63.)
 await capture("02-upside-down-roof-inspection",Vector3(-3.2,2.7,-6.8),actor.global_position+Vector3.DOWN*.6,62.)
 for _i in range(120):
  step(.1)
  if row.mode=="depart":break
 ck(row.mode=="depart" and absf(actor.rotation.x)<.001 and n.lost==0,"inverted visitor retracts onto roof and departs without stealing")
 await mount(route_id("red_open_skip_inside"),false)
 row=n.thief_group.actors[0]
 for _i in range(700):
  step(.10)
  if row.mode=="look" and row.look_pose=="bin":break
 actor=t.raid_cast.body(row.id);rig=t.raid_cast.active_nodes[row.id].cast.thief_skin
 head=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head")).origin)
 ck(row.mode=="look" and row.look_pose=="bin" and actor.global_position.y<.35 and head.y-actor.global_position.y<.85,"actual compact actor within skip cavity")
 await capture("03-open-red-skip-player-eye",Vector3(4.4,1.6,-14.5),actor.global_position+Vector3.UP*.43,56.)
 await capture("04-open-red-skip-inspection",Vector3(4.2,2.7,-13.1),actor.global_position+Vector3.UP*.25,56.)
 await mount(route_id("west_garage_roof_watch"),true)
 row=n.thief_group.actors[0]
 for _i in range(800):
  step(.1)
  if row.mode=="look":break
 actor=t.raid_cast.body(row.id)
 ck(row.mode=="look" and actor.global_position.y>2.9 and not Group.active(n),"independent elevated roof lookout without theft target")
 await capture("05-garage-roof-lookout-player-eye",Vector3(-1.6,1.58,-.2),actor.global_position+Vector3.UP*.8,67.)
 await capture("06-garage-roof-lookout-inspection",actor.global_position+Vector3(2.2,1.5,-3.4),actor.global_position+Vector3.UP*.8,55.)
 await mount(route_id("left_window_listener"),true)
 row=n.thief_group.actors[0]
 for _i in range(700):
  step(.1)
  if row.mode=="look":break
 actor=t.raid_cast.body(row.id)
 ck(row.mode=="look" and actor.global_position.z> -6. and actor.global_position.z< -4.7,"actual listener directly beneath window")
 await capture("07-window-listener-inspection",Vector3(-2.2,1.65,-7.2),actor.global_position+Vector3.UP*.6,55.)
 ck(Night.valid(n),"real campaign checkpoint state serializes")
 print("SCENARIO_LIVE ",checks-fails,"/",checks)
 quit(int(fails>0))
