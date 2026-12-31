extends SceneTree
const Night=preload("res://scripts/jobs/guard_night.gd")
const Group=preload("res://scripts/jobs/guard_raid_group.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Yard=preload("res://scripts/jobs/guard_yard.gd")
const Cast=preload("res://scripts/jobs/guard_raid_cast.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1;if not ok:failures+=1;printerr("FAIL ",label)
func _initialize()->void:_test.call_deferred()
func step(n:Dictionary,yard:Node3D,cast:Node3D,dt:float,outdoors:=false,pos:=Vector3.INF)->void:
 n.front_guard=outdoors;n.outside=outdoors
 Night.tick(n,dt);Radio.step(n);Group.step(n,yard,outdoors,pos,cast.released);yard.observe(n,dt);cast.sync(n,dt)
func fixture(seed:int)->Dictionary:
 var n:=Night.create(seed);n.raids=[[32,12,10,0,1,-60,30],[70,13,9,1,1,20,-40],[108,8,7,2,3,100,60],[146,10,8,3,2,-100,-80],[184,12,13,4,0,80,40],[222,16,7,5,4,-40,30]];Group.attach(n);return n
func _test()->void:
 var yard:=Yard.new();root.add_child(yard);yard.setup(false)
 var cast:=Cast.new();cast.setup(yard)
 ck(yard.cautious_route_count()==25,"25 authored route entries available")
 # Every authored route can address each of the six actually modeled sacks;
 # all samples and wait anchors remain finite on the shared route geometry.
 var roof:=-1
 for route in yard.cautious_route_count():
  for bag in Night.LOT:
   var shape:Dictionary=yard.cautious_shape(route,bag)
   ck(not shape.is_empty() and not shape.hides.is_empty() and shape.points.size()>=4,"route + physical bag tail")
   ck(shape.hides.all(func(h):return h>0. and h<1.),"all hiding checkpoints within authored route")
   for i in range(33):
    var sample:Dictionary=yard.cautious_route_sample(route,bag,float(i)/32.)
    ck(sample.position.is_finite(),"all route samples finite")
   if not shape.jump_ends.is_empty():roof=route
 ck(roof>=0,"exact authored roof jump included")
 var roof_shape:Dictionary=yard.cautious_shape(roof,0)
 var end_jump:float=roof_shape.jump_ends[0]
 var roof_origin:=minf(.999,end_jump+.02)
 for i in range(33):
  var retreat:Dictionary=yard.cautious_escape_sample(roof,0,roof_origin,float(i)/32.)
  ck(retreat.position.is_finite() and retreat.position.y<2.,"roof terminal departure uses separate ground/fence exit, never reverse jump")
 ck(yard._cautious_shapes.size()<=16 and yard._roof_escape_cache.size()<=4,"runtime route cache bounded")
 var n:=fixture(42)
 # Ensure one real cautious actor; choose a legal seed rather than patching
 # the runtime's archetype selection. The fixture then uses actual geometry.
 for seed in range(100):
  if Group.route_choice(fixture(seed),0,25)>=0:n=fixture(seed);break
 step(n,yard,cast,32.,true)
 ck(n.index==1 and n.thief_group.actors.size()==1,"exact first scheduled appointment dispatched")
 var row:Dictionary=n.thief_group.actors[0]
 ck(row.route>=0 and cast.body(row.id).visible,"real cautious physical actor")
 var rig:Skeleton3D=cast.active_nodes[row.id].cast.thief_skin
 var head:=rig.find_bone("head")
 var head_before:=rig.get_bone_global_pose(head).origin.y
 for i in range(400):
  if row.mode=="hide":break
  step(n,yard,cast,.1,true)
 ck(row.mode=="hide" and row.watch.stage=="approach" and cast.body(row.id).visible,"outdoor player causes physical hiding, no despawn")
 var hidden_pos:=cast.body(row.id).position
 var hidden_progress:float=row.watch.progress
 ck(rig.get_bone_global_pose(head).origin.y<head_before-.12,"actual skinned visitor crouches instead of remaining standing")
 var audio_before:int=cast.contact_events
 var hide_before:int=cast.hide_events
 for i in range(20):step(n,yard,cast,.1,true)
 ck(cast.body(row.id).position.distance_to(hidden_pos)<.001 and row.watch.progress==hidden_progress,"stationary hidden actor waits while player remains")
 ck(cast.contact_events==audio_before and cast.hide_events==hide_before,"hidden actor emits no repeated walking or cover contact audio")
 var restored:Dictionary=bytes_to_var(var_to_bytes(n))
 ck(Night.valid(restored),"hidden state survives serialization")
 Group.attach(restored)
 cast.sync(restored,0.)
 var saved_row:Dictionary=restored.thief_group.actors[0]
 ck(saved_row.mode=="hide" and saved_row.watch.progress==hidden_progress and cast.body(saved_row.id).position.distance_to(hidden_pos)<.001,"restore keeps hidden pose, exact waypoint and existing appointment")
 # A second appointment is accepted while the first is still hidden.
 while n.seconds<70.:step(n,yard,cast,minf(.25,70.-n.seconds),true)
 ck(n.index==2 and n.thief_group.actors.size()>=2,"concurrent appointment, no canceled actor")
 ck(n.thief_group.actors[0].bag!=n.thief_group.actors[1].bag,"exclusive bag reservations")
 for i in range(50):
  step(n,yard,cast,.1,false)
  if row.watch.progress>hidden_progress+.01:break
 ck(row.watch.progress>hidden_progress+.01,"player returns inside: actor resumes same route")
 var old_progress:float=row.watch.progress
 var close:=cast.body(row.id).position
 step(n,yard,cast,.1,true,close)
 if row.mode!="retreat":step(n,yard,cast,.1,true,close)
 ck(row.mode in ["retreat","hide"] and row.watch.progress<=old_progress+.02 and row.watch.index==0,"nearby player causes temporary retreat, remains appointment")
 n.outside=true;var stock:=Supply.fresh();stock.satiety=95.
 ck(Group.send_dog(n,stock,false)>0,"dog usable against actual independent visitor")
 for i in range(100):step(n,yard,cast,.1,false)
 ck(Night.valid(n),"watch remains valid after group dog outcome")
 # Feature re-entry does not alter the original direct path. Check a
 # deterministic direct actor against its old standalone watch timeline.
 var direct:=fixture(1)
 for seed in range(100):
  if Group.route_choice(fixture(seed),0,25)<0:direct=fixture(seed);break
 step(direct,yard,cast,32.,false)
 var base:Dictionary=direct.thief_group.actors[0].watch.duplicate(true)
 ck(direct.thief_group.actors[0].route<0,"classic direct archetype remains")
 for i in range(20):
  Night.tick(base,.1);step(direct,yard,cast,.1,false)
  var actual:Dictionary=direct.thief_group.actors[0].watch
  ck(actual.stage==base.stage and actual.index==base.index and actual.lost==base.lost and is_equal_approx(float(actual.seconds),float(base.seconds)) and is_equal_approx(float(actual.progress),float(base.progress)),"unchanged direct route/timing parity")
 # With a prolonged outdoor guard, cautious rows stay bounded and queued
 # appointments still arrive; the reserved classic slot remains available.
 var camp:=fixture(0)
 for i in range(1000):step(camp,yard,cast,.25,true,Vector3(0.,0.,-7.))
 ck(camp.index==6 and camp.thief_group.actors.size()<=5,"all six appointments dispatched and bounded physical pool")
 ck(camp.thief_group.actors.filter(func(a):return a.route>=0).size()<=4,"one direct slot remains available; camping not a free global win")
 ck(camp.lost>0 and Night.valid(camp),"classic actor can still steal if player simply camps")
 # Radio warning and full quota migrate to the same pool, not a second
 # unbounded cast. Simultaneous rows reserve distinct physical bags.
 var wave:=fixture(84);wave.raids=[];wave.radio=Radio.plan(84,[],true,5);wave.radio.begin=84.;wave.radio.warn_at=64.
 step(wave,yard,cast,84.,true)
 ck(wave.radio.group_managed and wave.radio.started and wave.thief_group.actors.size()+wave.thief_group.queue.size()==5,"radio creates exact approved quota in shared cast")
 var bags:={}
 for visitor:Dictionary in wave.thief_group.actors:
  ck(not bags.has(visitor.bag) and cast.body(visitor.id).visible,"simultaneous live actor owns unique visible route and bag");bags[visitor.bag]=true
 ck(Radio.valid(wave.radio,wave.seconds) and Night.valid(wave),"radio and watch save validation with independent actors")
 # Wake every queued actor by leaving the yard; active count bounded and
 # no actor can charge more than one real bag.
 for i in range(450):step(wave,yard,cast,.25,false)
 ck(wave.radio.done and wave.lost<=5 and wave.lost==wave.radio.lost and Night.valid(wave),"radio returns/finishes, exact aggregate ledger")
 # Actual rooftop visitor, no model reposition. Let normal path progress
 # through the authored jump, contact cue and carried-sack exit.
 var roof_watch:=fixture(0)
 for seed in range(500):
  if Group.route_choice(fixture(seed),0,25)==roof:roof_watch=fixture(seed);break
 step(roof_watch,yard,cast,32.,false)
 var roof_row:Dictionary=roof_watch.thief_group.actors[0]
 ck(roof_row.route==roof,"seed selects the real roof archetype")
 var saw_jump:=false;var landings_before:int=cast.landing_events
 for i in range(400):
  step(roof_watch,yard,cast,.1,false)
  if roof_row.watch.stage=="approach" and float(yard.cautious_route_sample(roof,roof_row.bag,roof_row.watch.progress).jump)>=0.:saw_jump=true
  if roof_row.watch.stage=="carry" and Night.pickup_phase(roof_row.watch).get("has_contact",false):break
 ck(saw_jump and roof_row.landings==1 and cast.landing_events==landings_before+1,"actual rooftop visitor jumps/lands once, recorded landing event once")
 ck(cast.LAND.resource_path.ends_with("visitor_land.ogg") and cast.accent_voice.stream==cast.LAND,"roof uses dedicated human feet landing recording")
 ck(cast.fence_events>0,"physical fence climb emits recorded metal rattle")
 ck(roof_row.watch.stage=="carry" and not yard.bags[roof_row.bag].visible,"roof visitor actually owns original ground sack")
 for i in range(100):
  step(roof_watch,yard,cast,.1,true,Vector3(0.,0.,-7.))
  if roof_row.watch.index!=0:break
 ck(roof_watch.lost==1 and roof_row.watch.index==1 and not yard.bags[roof_row.bag].visible,"roof carrier escapes through alternate original fence, never reverses jump or returns bag")
 # Appointment count and archetype spread are independent of pause/movement.
 var seen:={}
 for seed in range(128):
  var watch:Dictionary=Night.create_shift(0,seed).night;watch.checkin.phase="active";Group.attach(watch)
  var original:int=watch.raids.size();Night.tick(watch,Night.SHIFT_DURATION)
  ck(watch.thief_group.queue.size()==original and watch.index==original,"exact original appointment count across seeded shift")
  var d:=false
  for entry:Dictionary in watch.thief_group.queue:
   var r:=Group.route_choice(watch,entry.id,25);seen[r]=true;if r<0:d=true
  ck(d,"at least one classic path in every generated roster")
 ck(seen.size()==26,"all 25 authored paths plus classic route selected by actual seeded roster")
 print("THIEF_ROUTE_RUNTIME ",checks-failures,"/",checks)
 yard.free();quit(int(failures>0))
