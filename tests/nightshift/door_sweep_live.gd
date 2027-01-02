extends SceneTree
# Real menu -> apartment -> technical watch -> standalone kitchen.
# Position the actual walking capsule at representative swept/final volumes;
# trigger the same domain actions, verify physical collision recovery.
const Motion=preload("res://scripts/systems/hinge_motion.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 if ok:passed+=1;print("PASS door passage: ",label)
 else:failed+=1;printerr("FAIL door passage: ",label)
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func physics(n:=4)->void:
 for i in n:await physics_frame
func tap(button:Control)->void:
 if not is_instance_valid(button):return
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.index=0;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await frames()
func at_angle(leaf:Node3D,angle:float,x:float,z:=0.)->Vector3:
 return (leaf.get_parent() as Node3D).to_global(leaf.position+Basis(Vector3.UP,angle)*Vector3(x,0,z))
func passage(leaf:Node3D)->Node:
 return leaf.get_node_or_null("HingePassage")
func held(player:CharacterBody3D,leaf:Node3D)->bool:
 var p=passage(leaf)
 return is_instance_valid(p) and not p.ignored.is_empty() and p.ignored.all(func(b):return player.get_collision_exceptions().has(b))
func released(player:CharacterBody3D,leaf:Node3D)->bool:
 var p=passage(leaf)
 if not is_instance_valid(p) or not p.ignored.is_empty():return false
 for body:PhysicsBody3D in leaf.find_children("*","PhysicsBody3D",true,false):
  if player.get_collision_exceptions().has(body):return false
 return true
func blocks(player:CharacterBody3D,leaf:Node3D,from:Vector3,motion:Vector3)->bool:
 var hit:=KinematicCollision3D.new()
 var pose:=Transform3D(player.global_basis,from)
 if not player.test_move(pose,motion,hit,.001,false,8):return false
 for i in hit.get_collision_count():
  if leaf.is_ancestor_of(hit.get_collider(i)):return true
 return false
func run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 await frames();await tap(game.menu.find_child("NewShift",true,false))
 if not await wait_for(func():return game.mode=="apartment"):check(false,"real apartment opened");quit(1);return
 var room=game.home_room
 var art=room.art
 for id:String in art.interior_doors:
  var info:Dictionary=art.interior_doors[id]
  var leaf:Node3D=info.pivot
  var final:=at_angle(leaf,float(info.closed),float(info.width)*.55)
  var near:=at_angle(leaf,float(info.closed),float(info.width)*.55,.47)
  var across:=at_angle(leaf,float(info.closed),float(info.width)*.55,-.47)
  # Door starts open. Stand on the eventual closed panel.
  room.body.global_position=final;room.body.velocity=Vector3.ZERO
  await physics(2)
  check(room._interact_local("door:"+id),id+" actual close action in final volume")
  check(held(room.body,leaf),id+" ignores only its moving collider")
  check(room.body.global_position.is_equal_approx(final),id+" no push on command")
  art.door_tweens[id].custom_step(.60)
  await physics(4)
  check(not info.open and held(room.body,leaf),id+" collider remains excluded only while capsule overlaps closed leaf")
  check(room.body.global_position.is_equal_approx(final),id+" no teleport at closed endpoint")
  room.body.global_position=near
  await physics(4)
  check(released(room.body,leaf),id+" closed collision automatically restored after leaving endpoint")
  check(blocks(room.body,leaf,near,across-near),id+" actual closed leaf blocks crossing again")
  check(room._interact_local("door:"+id),id+" opens from first side without sweep refusal")
  art.door_tweens[id].custom_step(.60);room.body.global_position=across
  await physics(4)
  check(room._interact_local("door:"+id),id+" closes from other side")
  art.door_tweens[id].custom_step(.60);await physics(4)
  check(room._interact_local("door:"+id),id+" opens from other side")
  art.door_tweens[id].custom_step(.60);await physics(4)
  var snapshot:Dictionary=art.snapshot_layout()
  check(room._interact_local("door:"+id),id+" begins a motion before layout restore")
  art.door_tweens[id].custom_step(.15)
  art.restore_layout(snapshot)
  room.body.global_position=Vector3(.0,0.,1.33)
  await physics(5)
  check(info.open and not info.moving and released(room.body,leaf),id+" silent restore cancels and clears collision exception")
 game.show_menu();await frames();await tap(game.menu.find_child("TechnicalMenu",true,false));await tap(game.menu.find_child("TestDay1",true,false))
 if not await wait_for(func():return game.mode=="shift"):check(false,"real guard started");quit(1);return
 var watch=game.table;var walk=watch.head_look.walk
 walk.active=true;walk.suspended=false
 var portals=watch.cozy.portals
 var front:Node3D=portals.front_door
 var start:=at_angle(front,0.,.40,-.31)
 walk.body.global_position=start;walk.body.velocity=Vector3.ZERO;await physics(2)
 check(portals.near("front_door",start) and portals.toggle("front_door",start),"guard front door opens within actual outward sweep")
 check(held(walk.body,front),"front leaf exceptions applied")
 portals.tweens.front_door.custom_step(.70);await physics(4)
 check(walk.body.global_position.distance_to(start)<.03,"guard front opening doesn't push player")
 var final:=at_angle(front,0.,.40)
 walk.body.global_position=final;await physics(2)
 check(portals.toggle("front_door",final),"guard front closes inside endpoint")
 portals.tweens.front_door.custom_step(.70);await physics(4)
 check(held(walk.body,front),"front exception held while overlapping closed leaf")
 var near:=at_angle(front,0.,.40,.48);var across:=at_angle(front,0.,.40,-.48)
 walk.body.global_position=near;await physics(4)
 check(released(walk.body,front),"front leaf collisions restored")
 check(blocks(walk.body,front,near,across-near),"closed guard front leaf blocks crossing")
 check(portals.toggle("front_door",near),"front starts second motion")
 portals.tweens.front_door.custom_step(.15)
 Motion.snap(portals.tweens,"front_door",front,^"rotation:y",0.)
 portals.opened.front_door=false
 walk.body.global_position=near;await physics(6)
 check(released(walk.body,front) and not passage(front).moving,"cancelled tween watchdog restores front collision")
 var sash:Node3D=portals.windows.window_left
 var sash_pos:=at_angle(sash,sash.rotation.y,.55)
 sash_pos.y=0.
 walk.body.global_position=sash_pos;await physics(2)
 check(portals.near("window_left",sash_pos) and portals.toggle("window_left",sash_pos),"actual opened sash operable in its moving footprint")
 check(held(walk.body,sash),"moving sash collision exception is scoped to the sash")
 portals.tweens.window_left.custom_step(.7)
 walk.body.global_position=Vector3(1.,0.,-2.6);await physics(5)
 check(released(walk.body,sash),"sash collision restored")
 var props=watch.supply.props
 var rear:Node3D=props.door
 var rear_side:=at_angle(rear,0.,.37,.35)
 walk.body.global_position=rear_side;await physics(2)
 check(walk.near_door(),"rear current physical reach")
 walk.toggle_door()
 check(props.walk_door_open and held(walk.body,rear),"rear actual action opens in sweep")
 props.prop_tweens.door.custom_step(.75);await physics(4)
 var rear_final:=at_angle(rear,0.,.37)
 walk.body.global_position=rear_final;await physics(2)
 walk.toggle_door()
 check(not props.walk_door_open and held(walk.body,rear),"rear actual action closes in threshold instead of refusing")
 props.prop_tweens.door.custom_step(.75);await physics(4)
 check(held(walk.body,rear),"rear capsule protected at closure")
 walk.body.global_position=rear_side;await physics(4)
 check(released(walk.body,rear),"rear closed collision restored")
 props.set_walk_door(true);props.prop_tweens.door.custom_step(.15);props.set_walk_door(false)
 props.prop_tweens.door.custom_step(.75);await physics(5)
 check(is_zero_approx(rear.rotation.y) and released(walk.body,rear),"rapid rear reversal preserves only latest passage")
 walk.body.global_position=Vector3(1.,0.,-2.6);await physics(2)
 props.animate_action("tea")
 check(held(walk.body,props.cabinet_door),"guard cabinet opens with scoped leaf exception")
 props.prop_tweens.cab.custom_step(.75);await physics(5)
 check(is_equal_approx(props.cabinet_door.rotation.y,-1.60) and released(walk.body,props.cabinet_door),"guard cabinet reaches open angle and restores collision")
 props.animate_action("ammo")
 check(held(walk.body,props.drawer),"guard ammunition drawer uses same scoped collision lease")
 props.prop_tweens.drawer.custom_step(.75);await physics(5)
 check(is_equal_approx(props.drawer.position.z,Props.AMMO_AT.z+.404) and released(walk.body,props.drawer),"drawer opens and restores collision")
 props.animate_action("close")
 props.prop_tweens.cab.custom_step(.75);props.prop_tweens.drawer.custom_step(.75);await physics(5)
 check(is_zero_approx(props.cabinet_door.rotation.y) and props.drawer.position.is_equal_approx(Props.AMMO_AT) and released(walk.body,props.cabinet_door) and released(walk.body,props.drawer),"cabinet and drawer close independently with no persistent bypass")
 var gate:Node3D=walk.gate
 var gate_pos:=Vector3(5.35,0.,-18.33)
 walk._set_outdoor(true);walk.body.global_position=gate_pos;await physics(2)
 check(walk.gate_action_visible(),"first-arrival gate physically reachable")
 walk.toggle_gate()
 check(walk.gate_open and held(walk.body,gate),"gate opens with player on yard swing side")
 walk.gate_tween.custom_step(.8);await physics(4)
 check(walk.body.global_position.distance_to(gate_pos)<.04,"gate swing does not move capsule")
 var gate_final:=Vector3(5.35,0.,-18.64)
 walk.body.global_position=gate_final;await physics(2)
 walk.toggle_gate()
 check(not walk.gate_open,"gate close action also accepted in threshold")
 walk.gate_tween.custom_step(.8);await physics(4)
 check(absf(walk.body.position.z-gate_final.z)<.025,"closed perimeter clamp does not teleport threshold occupant")
 walk.body.global_position=Vector3(5.0,0.,-17.7);await physics(4)
 check(released(walk.body,gate),"gate collision restored outside swept volume")
 game.show_menu();await frames();await tap(game.menu.find_child("Games",true,false));await tap(game.menu.find_child("Game_kitchen",true,false))
 if not await wait_for(func():return is_instance_valid(game.activity) and is_instance_valid(game.activity.get("stage"))):check(false,"real kitchen menu opened");quit(1);return
 var stage=game.activity.stage
 var fridge:Node3D=stage.doors.fridge
 stage.player.global_position=at_angle(fridge,0.,.5,.25)
 await physics(2)
 stage.toggle_storage("fridge")
 check(stage.opened.fridge and held(stage.player,fridge),"kitchen fridge leaf uses same protected motion")
 stage.storage_tweens.fridge.custom_step(.4);await physics(4)
 stage.player.global_position=at_angle(fridge,0.,.5)
 await physics(2);stage.toggle_storage("fridge");stage.storage_tweens.fridge.custom_step(.4);await physics(4)
 check(held(stage.player,fridge),"kitchen fridge protects capsule at closed endpoint")
 stage.player.global_position=Vector3(0.,0.82,1.0);await physics(4)
 check(released(stage.player,fridge),"kitchen restored fridge collision")
 stage.toggle_storage("fridge");stage.storage_tweens.fridge.custom_step(.10);stage.toggle_storage("fridge")
 stage.storage_tweens.fridge.custom_step(.4);await physics(5)
 check(released(stage.player,fridge) and not stage.opened.fridge,"kitchen rapid reversal releases latest collision lease")
 game.saving_allowed=false;game.queue_free();await frames()
 print("DOOR_SWEEP_LIVE ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
