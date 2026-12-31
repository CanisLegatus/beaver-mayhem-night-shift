extends SceneTree
## Actual Yard/Cast & radio actors with the watched, deterministic shift clock.
const N=preload("res://scripts/jobs/guard_night.gd")
const Yard=preload("res://scripts/jobs/guard_yard.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const RadioActors=preload("res://scripts/jobs/guard_radio_actors.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
var checks:=0
var fails:=0
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL ",what)
func _initialize()->void:_test.call_deferred()
func fixture(seed:int=42)->Dictionary:
 var n:=N.create(seed);n.raids=[[32,12,10,0,1,-60,30],[100,8,7,3,2,20,-40]]
 return n
func advance(n:Dictionary,dt:float,y:Node3D=null)->Array:
 var events:=N.tick(n,dt)
 if y:y.observe(n,dt)
 return events
func _test()->void:
 var yard:=Yard.new();root.add_child(yard);yard.setup(false)
 # Waiting is only on the paved inside part of the authored route, not on
 # the fence: verify all six entrances/bag positions and extreme bends.
 for gate in range(6):
  for id in range(6):
   var facing:float=yard._sack_yaw(id)
   var grip:Vector3=yard.sack_spots[id]+Basis(Vector3.UP,facing)*yard.cast.ground_sack_grip_local()
   var target:=grip-Basis(Vector3.UP,facing)*yard.cast.pickup_grasp_local()
   target.y=yard.HEAP_FLOOR
   for bend in [-1.,0.,1.]:
    var route:Dictionary=yard.visitor_route_sample(yard.visitor_entrance(gate),target,.4,bend,yard.PICKUP_ALIGNMENT if id<3 else -yard.PICKUP_ALIGNMENT)
    ck(float(route.climb)<0.,"retreat wait stays off fence, authored exact route")
 var n:=fixture()
 advance(n,39.,yard)
 ck(n.stage=="approach" and yard.thief.visible and n.index==0,"actual skinned visitor visible before the guard exits")
 var pos:=yard.thief.position
 var orig:float=n.progress
 n.front_guard=true
 advance(n,.20,yard)
 ck(n.has("presence_at") and N.presence_motion(n)=="retreat" and n.progress<orig and yard.thief.visible,"visible visitor responds by reversing the existing route")
 ck(yard.thief.position.distance_to(pos)>.02 and yard.thief.position.distance_to(pos)<1.9,"physical retreat moves, without teleport or hide")
 var reaction_start:float=n.presence_at
 var delay:float=n.presence_delay
 var wait_at:=reaction_start+delay*.45
 advance(n,wait_at-n.seconds,yard)
 var waiting:=yard.thief.position
 ck(N.presence_motion(n)=="wait" and n.index==0 and n.lost==0 and yard.thief.visible,"same appointment waits, still no loss")
 advance(n,.1,yard)
 ck(yard.thief.position.distance_to(waiting)<.001,"wait is stationary")
 var copy:Dictionary=bytes_to_var(var_to_bytes(n))
 ck(N.valid(copy),"mid-wait save validates")
 n.front_guard=false;copy.front_guard=false
 advance(n,reaction_start+delay-n.seconds,yard)
 advance(copy,reaction_start+delay-copy.seconds)
 ck(n==copy and absf(n.progress-orig)<.0001 and yard.thief.position.distance_to(pos)<.001,"resume at original physical point, save parity")
 advance(n,.3,yard)
 ck(n.progress>orig and yard.thief.visible,"same visitor continues toward bag")
 # Actual gameplay dog command still accepts and returns the original bag.
 n.outside=true
 ck(N.intercept(n,"dogs") and n.stage=="flee","dog command remains legal during recovered approach")
 advance(n,3.01,yard)
 ck(n.index==1 and n.lost==0 and yard.bags[0].visible and N.valid(n),"dog protects bag; no phantom second visit")
 advance(n,100.-n.seconds,yard)
 ck(n.index==1 and n.stage=="approach" and not n.has("presence_at"),"next scheduled appointment unchanged")
 var parked:=fixture()
 parked.front_guard=true
 var events:=advance(parked,80.,yard)
 ck(parked.lost==1 and parked.index==1 and events.count("loss")==1 and N.valid(parked),"camping without dog or other action permits one real bag loss")
 # Late presence during carrying must not grant free automatic sack recovery.
 var carrying:=fixture();advance(carrying,45.3,yard)
 carrying.front_guard=true;advance(carrying,.3,yard)
 ck(carrying.stage=="carry" and not carrying.has("presence_at") and not yard.bags[0].visible,"mere presence does not break an existing bag carry")
 advance(carrying,11.,yard)
 ck(carrying.lost==1,"carrying actor can complete its normal exit")
 # Radio schedule cannot be silently discarded by camping. Individual delays
 # are bounded by the actual window/gap already reserved by the scheduler.
 var radio:=fixture();radio.raids=[];radio.radio=Radio.plan(42,[],true,3);radio.radio.begin=84.;radio.radio.warn_at=64.;radio.front_guard=true
 advance(radio,84.);Radio.step(radio)
 var actors:=RadioActors.new();actors.setup(yard);actors.sync(radio,0.)
 ck(Radio.active(radio) and radio.radio.actors.size()==3,"occupied yard still instantiates all radio visitors")
 for row:Dictionary in radio.radio.actors:
  ck(row.watch.stage=="approach" and row.watch.index==0 and is_instance_valid(actors.body(row.id)) and actors.body(row.id).visible,"each original route has a visible skinned visitor")
 advance(radio,9.);Radio.step(radio);actors.sync(radio,9.)
 ck(Radio.active(radio) and radio.radio.actors.any(func(a):return a.watch.has("presence_at")),"radio actors react independently and remain active")
 radio.outside=true
 var stock:=Supply.fresh();stock.satiety=95.
 ck(Radio.send_dog(radio,stock,false)>0,"dog can intercept a radio visitor without ammunition")
 advance(radio,26.);Radio.step(radio);actors.sync(radio,26.)
 ck(radio.radio.done and radio.lost==0 and Radio.valid(radio.radio,radio.seconds),"radio dog protects original bags; no lost appointment or stale wave")
 # Deterministic varied delays and exact final shift boundary for max crowd.
 var timings:={}
 for seed in range(25):
  var x:=fixture(seed);x.front_guard=true;advance(x,39.)
  timings[x.presence_delay]=true
  ck(x.presence_delay<=N.PRESENCE_MAX_DELAY+.00001 and N.valid(x),"bounded deterministic presence delay")
 ck(timings.size()>=4,"individual variation")
 print("THIEF_PRESENCE ",checks-fails,"/",checks)
 yard.free();quit(int(fails>0))
