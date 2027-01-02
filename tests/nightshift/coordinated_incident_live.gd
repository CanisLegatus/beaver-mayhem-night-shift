extends SceneTree
## Real mounted paid guard scene, same actors, radio prop, panel, power and
## flashlight as gameplay. Only time and the test camera are controlled.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Incident=preload("res://scripts/jobs/guard_coordinated_incident.gd")
const Director=preload("res://scripts/nightshift/enemy_director.gd")
const Profiles=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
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
var checks:=0
var fails:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL COORDINATED INCIDENT ",label)
func frames(k:=2)->void:
 for i in k:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func mount()->void:
 if is_instance_valid(t):
  t.get_parent().queue_free();await frames()
 # Choose a real quiet Day3 seed so the two reserved visits are still
 # available and the actual authored scene can be tested independently.
 var actual_seed:=0
 while Night.shift_budget(actual_seed).total!=2 or Night.shift_budget(actual_seed).radio!=0:actual_seed+=1
 var hand:=Night.create_shift(0,actual_seed);n=hand.night
 n[Campaign.KEY]=Campaign.create(3)
 var story:=DayDirector.ensure(n)
 var plan:Dictionary=n.get(Director.KEY,{})
 ck(DayDirector.valid(story) and plan.errors.is_empty() and Director.valid(plan),"actual Day3 director valid")
 ck(Director.events_of(n,"coordinator").size()==1 and Director.events_of(n,"observer").is_empty(),"one ordinary coordinator type, no scenic duplicate")
 n.radio={};n.chatter=[];n.raccoons=Raccoons.seed_state(n.seed,2,800.)
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.supply_stock.satiety=65.
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 ck(Context.checked_in(t),"physical check-in succeeds")
 # The configured timeline is consumed by the ordinary mounted tick.
 ck(t.enemy_director==Director and n.thief_group.scout_plan.is_empty(),"director bound to mounted scene")
 ck(is_instance_valid(t.supply.props.scout_voice) and not t.supply.props.scout_voice.playing,"radio cue voice pre-mounted but silent")
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 t.set_process(false);t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.weather.plan.kind="clear";t.power_grid.state.mask=511;t._sync_breaker_bank(true)
 t.weather.observe(n.seconds);t._refresh_environment()
 var due:float=Director.events_of(n,"coordinator")[0].at
 advance(due-1.)
 ck(not n.has(Incident.KEY),"guaranteed event not fired early")
 advance(1.)
 ck(n.has(Incident.KEY) and n.enemy_director.fired==["day3_neighbor_roof"] and Night.clock(n)=="02:30","configured event accepted by mounted scene at exact time")

func advance(dt:float)->void:
 t._flashlight_tick(dt)
 Night.tick(n,dt);Radio.step(n)
 t._coordinated_incident_tick()
 t._raid_events();t.yard.observe(n,dt);t.raid_cast.sync(n,dt)

func wait_phase(phase:String,limit:=700)->bool:
 for _i in range(limit):
  advance(.1)
  if n[Incident.KEY].phase==phase:return true
 return false

func _aim_at_scout()->bool:
 return _aim_at_roof(Incident._actor(n,Incident.SCOUT_ID))

func _aim_at_roof(row:Dictionary)->bool:
 if row.is_empty():return false
 var point:Dictionary=t.yard.cautious_route_sample(row.route,-1,float(row.watch.progress))
 var target:Vector3=t.yard.to_global(Vector3(point.position)+Vector3.UP*.90)
 # Choose an actual reachable outdoor view with a clear ray; no actor moves.
 var walk=t.head_look.walk;walk.active=true;walk.suspended=false;walk._set_outdoor(true);walk._supervise_view()
 t.supply.props._sync_rear_environment()
 var capsule:=CapsuleShape3D.new();capsule.radius=.16;capsule.height=1.30
 var shape_query:=PhysicsShapeQueryParameters3D.new();shape_query.shape=capsule;shape_query.collision_mask=1<<25
 if is_instance_valid(walk.body):shape_query.exclude=[walk.body.get_rid()]
 for p:Vector3 in [Vector3(0.,1.58,-15.9),Vector3(-1.,1.58,-15.5),Vector3(1.,1.58,-15.5),Vector3(0.,1.58,-14.),Vector3(-5.4,1.58,-12.),Vector3(0.,1.58,2.),Vector3(2.9,1.58,-.2),Vector3(-2.9,1.58,-.2),Vector3(0.,1.58,-6.),Vector3(3.2,1.58,2.),Vector3(-3.2,1.58,2.)]:
  shape_query.transform=Transform3D(Basis.IDENTITY,t.yard.to_global(Vector3(p.x,.72,p.z)))
  if not t.yard.get_world_3d().direct_space_state.intersect_shape(shape_query,1).is_empty():continue
  t.camera.global_position=t.yard.to_global(p);t.camera.look_at(target,Vector3.UP)
  if Incident._lit(t.yard,row,t.flashlight,true):return true
 return false

func _test()->void:
 root.size=Vector2i(960,450)
 await mount()
 ck(wait_phase("signal"),"real rooftop scout reaches signal pose")
 var roofs:Array=t.yard.coordinator_route_ids()
 var positions:={}
 for id:int in roofs:
  var shape:Dictionary=t.yard.cautious_shape(id,-1)
  var goal:Vector3=shape.points[-1]
  positions[goal]=true
  ck(goal.z< -25. and goal.y>3. and shape.looks[0].pose=="hide" and not t.yard.scenario_exit_shape(id,-1).is_empty(),"external roof geometry and crouched pose")
 ck(positions.size()==6 and roofs.size()==6,"six distinct surrounding-building lookout positions")
 var scout:=Incident._actor(n,Incident.SCOUT_ID)
 ck(scout.route in roofs and scout.look_pose=="hide" and Group.hidden(scout),"coordinator crouches at external location")
 var state:Dictionary=n[Incident.KEY]
 ck(t.supply.props.scout_cue_count==1 and state.radio_sent,"exactly one recorded radio cue")
 ck(is_equal_approx(float(state.deadline)-float(scout.look_started),22.),"22 second search window from recorded cue")
 ck(Incident.beam_contains(Vector3.ZERO,Vector3.FORWARD,18.,24.,Vector3(0,0,-12)),"aimed cone")
 ck(not Incident.beam_contains(Vector3.ZERO,Vector3.FORWARD,18.,24.,Vector3(10,0,-2)),"off-axis rejected")
 ck(not Incident.beam_contains(Vector3.ZERO,Vector3.FORWARD,18.,24.,Vector3(0,0,-19)),"out-of-range rejected")
 t.toggle_flashlight()
 for id:int in roofs:
  ck(_aim_at_roof({"route":id,"watch":{"progress":1.}}),"reachable real beam from collision-clear player location for roof "+str(id))
 ck(t.flashlight_on and _aim_at_scout(),"real charged flashlight illuminates visible rooftop")
 var snapshot:Dictionary=bytes_to_var(var_to_bytes(n))
 ck(Night.valid(snapshot,true) and snapshot[Incident.KEY].event_id==state.event_id,"in-flight incident and actor persisted")
 var malformed:=snapshot.duplicate(true);malformed[Incident.KEY].phase="bogus"
 ck(not Night.valid(malformed,true),"malformed incident state rejected")
 ck(wait_phase("averted",40),"continuous beam averts coordination")
 ck(t.power_available and n.index==0 and state.reserved_visits.is_empty(),"no outage, no extra raid")
 ck(t.supply.props.scout_cue_count==1,"cue not repeated")
 await mount()
 ck(wait_phase("signal"),"ignored scout starts signal")
 var original:Array=n.raids.duplicate(true);var before_faults:int=t.attention.state.faults
 ck(wait_phase("saboteur_pending",300),"ignored scout reserves ordinary visits")
 ck(n[Incident.KEY].reserved_visits==[0,1],"exact two existing raid slots reserved")
 ck(wait_phase("saboteur",800),"scripted panel actor actually materializes")
 ck(wait_phase("wave_wait",800),"panel actor triggers existing outage")
 ck(not t.power_available and t.attention.state.faults==before_faults+1 and t.power_grid.mask()==0,"ordinary trip and repair state")
 ck(n.raids==original and n.index==2,"ordinary schedule/count unchanged; reserved IDs consumed once")
 ck(wait_phase("done",100),"coordinated wave dispatches")
 var wave_ids:Array=[]
 for row:Dictionary in n.thief_group.actors:
  if row.id in [0,1] and not Group.observer(row):wave_ids.append(row.id)
 ck(wave_ids.size()==2,"two actual coordinated thieves coexist")
 t.attention.begin();t.attention.reading=false
 for i in t.attention.sequence.size():
  t.attention.pick=t.attention.sequence[i];t.attention.submit()
 t.set_guard_power_available(t.attention.state.power)
 ck(t.power_available,"original memory repair puzzle restores power")
 ck(Night.valid(bytes_to_var(var_to_bytes(n)),true),"post-wave save remains valid")
 for i in 50:advance(.1)
 ck(t.attention.state.faults==before_faults+1 and t.supply.props.scout_cue_count==1 and n.index==2,"no duplicate signal, trip or wave")
 print("COORDINATED_INCIDENT_LIVE ",checks-fails,"/",checks)
 quit(int(fails>0))
