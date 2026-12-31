extends SceneTree
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Yard=preload("res://scripts/jobs/guard_yard.gd")
const Cast=preload("res://scripts/jobs/guard_raid_cast.gd")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1;if not ok:failures+=1;printerr("FAIL SCENARIO ",label)
func _initialize()->void:_test.call_deferred()
func fixture(seed:int,scout:bool)->Dictionary:
 var n:Dictionary=Night.create_shift(0,seed).night;n.checkin.phase="active";n.campaign={}
 n.raids=[] if scout else [[32,12,10,0,1,-60,30],[980,13,9,1,1,20,-40]]
 n.radio={};Group.attach(n);n.thief_group.scout_plan=[32] if scout else []
 return n
func step(n:Dictionary,yard:Node3D,cast:Node3D,dt:float,outdoors:=false)->void:
 n.front_guard=outdoors;n.outside=outdoors
 Night.tick(n,dt);Group.step(n,yard,outdoors,Vector3.INF,cast.released);yard.observe(n,dt);cast.sync(n,dt)
func _test()->void:
 var yard:=Yard.new();root.add_child(yard);yard.setup(false)
 var cast:=Cast.new();cast.setup(yard)
 var attempts:Array[int]=yard.scenario_ids("steal");var scouts:Array[int]=yard.scenario_ids("observe_only")
 ck(attempts.size()+scouts.size()==25 and not attempts.is_empty() and not scouts.is_empty(),"25 new scenarios plus preserved previous catalog")
 var endpoints:={};var outcomes:={};var peek_seen:=false;var bin_seen:=false;var roof_seen:=false
 for route in attempts+scouts:
  var scout:bool=route in scouts
  var chosen:=-1
  for seed in range(5000):
   var fake:=fixture(seed,scout)
   var pick:int=scouts[posmod(hash([seed,0,"scout-route"]),scouts.size())] if scout else Group.route_choice(fake,0,25,attempts)
   if pick==route:chosen=seed;break
  ck(chosen>=0,"reachable deterministic seed for %d"%route)
  if chosen<0:continue
  var n:=fixture(chosen,scout);cast.sync(n,0.)
  step(n,yard,cast,32.)
  ck(n.thief_group.actors.size()==1,"one genuine appointment dispatched")
  if n.thief_group.actors.is_empty():continue
  var row:Dictionary=n.thief_group.actors[0]
  ck(row.route==route and Group.observer(row)==scout,"correct assigned role and route")
  var shape:Dictionary=yard.cautious_shape(route,row.bag)
  var label:String=shape.source.id
  endpoints[shape.source.points[-1]]=true
  if scout:
   ck(row.bag==-1 and Group.available_bags(n).size()==Night.LOT and not Group.active(n) and not Group.dog_eligible(n),label+" no bag/false threat")
   ck(not yard.scenario_exit_shape(route,-1).is_empty(),label+" authored departure")
  var saw_look:=false;var saw_depart:=false;var saw_bag:=false;var prior:=Vector3.INF
  var verified_save:=false
  for i in range(1300):
   step(n,yard,cast,.15)
   if row.watch.index!=0:break
   var actor:Node3D=cast.body(row.id)
   if actor==null:break
   if row.mode=="look":
    saw_look=true
    if not verified_save:
     verified_save=true
     var restored:Dictionary=bytes_to_var(var_to_bytes(n));Group.attach(restored)
     ck(Night.valid(restored) and restored.thief_group.actors[0].look_seen==row.look_seen and restored.thief_group.actors[0].ready_at==row.ready_at,label+" exact checkpoint survives save")
    if row.get("look_pose","")=="peek_upside_down" and Group.peek_fraction(row,float(n.seconds))>.98:
     var rig:Skeleton3D=cast.active_nodes[row.id].cast.thief_skin
     var head:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head")).origin)
     var anchor:Vector3=shape.source.peek_anchor
     if not peek_seen:
      ck(actor.position.distance_to(anchor)<.002 and head.y<anchor.y-1.1 and actor.basis.y.dot(Vector3.UP)<-.85,"actual inverted head below anchored roof edge")
      print("PEEK HEAD ",head," ANCHOR ",anchor);peek_seen=true
    if row.get("look_pose","")=="bin" and not bin_seen:
     var rig:Skeleton3D=cast.active_nodes[row.id].cast.thief_skin
     var head:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head")).origin)
     ck(head.y-actor.global_position.y<.85 and actor.global_position.y<.35,"actual curled skeletal pose within open skip")
     print("BIN HEAD ",head," ROOT ",actor.position);bin_seen=true
    if actor.global_position.y>3.:roof_seen=true
   if row.mode=="depart":saw_depart=true
   if not scout and row.watch.stage=="carry":saw_bag=true
   if prior.is_finite() and actor.global_position.distance_to(prior)>3.5:ck(false,label+" impossible world position discontinuity")
   prior=actor.global_position
  ck(saw_look==not shape.looks.is_empty(),label+" only explicit stationary actions occur; transit-only routes do not park")
  ck(row.watch.index==1,label+" finishes physical movement")
  if scout:ck(saw_depart and n.lost==0 and n.index==0,label+" leaves, zero phantom theft / appointment consumption")
  else:ck(saw_bag and n.lost==1 and n.index==1,label+" real sack and exactly one theft appointment")
  ck(Night.valid(n),label+" valid eventual state")
  outcomes[label]=[scout,saw_look,saw_depart,saw_bag]
 # Visible endpoint cannot teleport into/out of the player's gaze. The
 # callback is the actual camera-visibility seam in the mounted scene.
 var delayed:=fixture(81,true);cast.sync(delayed,0.)
 var visibility:Dictionary={"blocked":true}
 var probe:=func(_route:int,_bag:int,_departure:bool)->bool:return bool(visibility.blocked)
 Night.tick(delayed,32.);Group.step(delayed,yard,false,Vector3.INF,cast.released,probe)
 ck(delayed.thief_group.actors.is_empty() and delayed.thief_group.scout_index==0,"visible start defers without consuming observer plan")
 visibility.blocked=false;Night.tick(delayed,.15);Group.step(delayed,yard,false,Vector3.INF,cast.released,probe);cast.sync(delayed,.15)
 ck(delayed.thief_group.actors.size()==1 and delayed.thief_group.scout_index==1,"camera turns away: same observer spawns once")
 var delayed_row:Dictionary=delayed.thief_group.actors[0]
 for _i in range(1300):
  Night.tick(delayed,.15);Group.step(delayed,yard,false,Vector3.INF,cast.released,probe);cast.sync(delayed,.15)
  if delayed_row.mode=="depart":visibility.blocked=true
  if delayed_row.mode=="depart" and delayed_row.exit_progress>=1.:break
 ck(delayed_row.watch.index==0 and delayed_row.exit_progress==1. and cast.body(delayed_row.id).visible,"watched outside departure endpoint remains physically present")
 visibility.blocked=false;Night.tick(delayed,.15);Group.step(delayed,yard,false,Vector3.INF,cast.released,probe);cast.sync(delayed,.15)
 ck(delayed_row.watch.index==1 and delayed.lost==0,"observer safely removed after looking away; zero theft")
 # Ground-level observers also react to an actual close guard, but their
 # withdrawal remains a scenic exit and cannot invent a theft/cash result.
 var listener_id:=-1
 for route in scouts:
  if yard.cautious_shape(route,-1).source.id=="left_window_listener":listener_id=route;break
 var listener_seed:=0
 for seed in range(5000):
  if scouts[posmod(hash([seed,0,"scout-route"]),scouts.size())]==listener_id:listener_seed=seed;break
 var close_watch:=fixture(listener_seed,true);cast.sync(close_watch,0.);step(close_watch,yard,cast,32.)
 var listener:Dictionary=close_watch.thief_group.actors[0]
 for _i in range(500):
  step(close_watch,yard,cast,.15)
  if listener.mode=="look":break
 var where:Vector3=cast.body(listener.id).global_position
 Night.tick(close_watch,.15);Group.step(close_watch,yard,true,where+Vector3(.08,0.,0.),cast.released);cast.sync(close_watch,.15)
 ck(listener.mode=="depart" and listener.get("scared",false),"actual close guard frightens reachable ground lookout")
 for _i in range(500):
  step(close_watch,yard,cast,.15)
  if listener.watch.index!=0:break
 ck(listener.watch.index==1 and close_watch.lost==0 and Night.valid(close_watch),"frightened observer physically exits without fake theft")
 ck(endpoints.size()>=17,"meaningfully diverse authored scene destinations")
 ck(peek_seen and bin_seen and roof_seen,"distinct roof inversion, open bin, and roof lookout actually reached")
 print("SCENARIOS ",checks-failures,"/",checks," endpoints=",endpoints.size()," outcomes=",outcomes)
 yard.free();quit(int(failures>0))
