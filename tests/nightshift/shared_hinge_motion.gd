extends SceneTree
# Exercise the common motion using real venue instances launched in the menus.
const Motion=preload("res://scripts/systems/hinge_motion.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 if ok:passed+=1;print("PASS shared motion: ",label)
 else:failed+=1;printerr("FAIL shared motion: ",label)
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func tap(button:Control)->void:
 if not is_instance_valid(button):return
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.index=0;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await frames()
func run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var part:=Node3D.new();root.add_child(part)
 var tracks:Dictionary={}
 var calls:Array[String]=[]
 var a=Motion.travel(tracks,"one",part,part,^"rotation:y",1.,.5,Tween.TRANS_LINEAR,Tween.EASE_IN_OUT,Tween.TWEEN_PROCESS_IDLE,func():calls.append("old"))
 a.custom_step(.2)
 var middle:float=part.rotation.y
 var b=Motion.travel(tracks,"one",part,part,^"rotation:y",-1.,.4,Tween.TRANS_LINEAR,Tween.EASE_IN_OUT,Tween.TWEEN_PROCESS_IDLE,func():calls.append("new"))
 check(absf(part.rotation.y-middle)<.00001,"replacement starts from current physical pose")
 b.custom_step(.6)
 check(is_equal_approx(part.rotation.y,-1.) and calls==["new"],"old command cannot emit its arrival")
 var c=Motion.travel(tracks,"one",part,part,^"rotation:y",1.,.5,Tween.TRANS_LINEAR,Tween.EASE_IN_OUT,Tween.TWEEN_PROCESS_IDLE,func():calls.append("snap"))
 c.custom_step(.15)
 Motion.snap(tracks,"one",part,^"rotation:y",.4)
 check(not Motion.running(tracks,"one") and is_equal_approx(part.rotation.y,.4) and calls==["new"],"silent restore cancels active callback")
 part.queue_free()
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await frames()
 await tap(game.menu.find_child("NewShift",true,false))
 if not await wait_for(func():return game.mode=="apartment"):
  check(false,"real apartment opened");quit(1);return
 var art=game.home_room.art
 var id:String=art.interior_doors.keys()[0]
 var info:Dictionary=art.interior_doors[id]
 var layout:Dictionary=art.snapshot_layout()
 check(not art.toggle_interior_door(id,info.pivot.global_position),"capsule sweep rejection unchanged")
 check(art.toggle_interior_door(id,Vector3(100.,1.,100.)),"first apartment door operation")
 check(not art.toggle_interior_door(id,Vector3(100.,1.,100.)) and info.moving,"apartment door remains movement-locked")
 var active:Tween=art.door_tweens[id]
 active.custom_step(.20)
 check(not is_equal_approx(info.pivot.rotation.y,float(info.closed)),"real leaf animates midway")
 art.restore_layout(layout)
 check(not info.moving and info.open==layout.doors[id] and is_equal_approx(info.pivot.rotation.y,float(info.opened)),"layout restore cancels old tween and clears movement lock")
 check(art.foley.voices.all(func(v):return v.stream!=art.latch_stream),"restore emits no latch sound")
 check(art.toggle_interior_door(id,Vector3(100.,1.,100.)),"door usable immediately after restore")
 art.door_tweens[id].custom_step(.60)
 check(not info.open and not info.moving and is_equal_approx(info.pivot.rotation.y,float(info.closed)),"closed physical leaf reaches correct angle")
 check(art.foley.voices.any(func(v):return v.stream==art.latch_stream and v.get_parent()==info.pivot),"actual closing latch follows leaf")
 game.show_menu();await frames()
 await tap(game.menu.find_child("TechnicalMenu",true,false))
 await tap(game.menu.find_child("TestDay1",true,false))
 if not await wait_for(func():return game.mode=="shift"):
  check(false,"real guard started");quit(1);return
 var watch=game.table
 var props=watch.supply.props
 var events:Array[String]=[]
 props.hinge_cue.connect(func(key:String,phase:String):events.append(key+":"+phase))
 var portals=watch.cozy.portals
 check(not portals.toggle("front_door",portals.front_door.global_position),"guard door player collision guard unchanged")
 check(portals.toggle("front_door",Vector3(100.,1.,100.)),"guard front door opens")
 check(not portals.toggle("front_door",Vector3(100.,1.,100.)),"guard portal rejects overlapping operation")
 portals.tweens.front_door.custom_step(.70)
 check(portals.front_open() and is_equal_approx(portals.front_door.rotation.y,1.65) and events.has("front_door:open"),"guard physical hinge and real recorded cue")
 check(portals.toggle("front_door",Vector3(100.,1.,100.)),"guard front closes")
 portals.tweens.front_door.custom_step(.70)
 check(not portals.front_open() and is_zero_approx(portals.front_door.rotation.y) and events.has("front_door:latch"),"guard latch fires on completed close")
 check(portals.toggle("window_left",Vector3(100.,1.,100.)),"window closes")
 portals.tweens.window_left.custom_step(.70)
 check(is_zero_approx(portals.windows.window_left.rotation.y) and events.has("window_left:latch"),"window physical angle and distinct recorded cue")
 props.set_walk_door(true);props.prop_tweens.door.custom_step(.75)
 props.set_dog_door(true);props.set_walk_door(false)
 check(is_equal_approx(props.door_goal,-1.73),"rear door remains open for dog after walker leaves")
 props.set_dog_door(false);props.prop_tweens.door.custom_step(.15)
 var stale_latches:=events.count("rear_door:latch")
 props.set_walk_door(true);props.prop_tweens.door.custom_step(.75)
 check(events.count("rear_door:latch")==stale_latches and is_equal_approx(props.door.rotation.y,-1.73),"interrupted rear close never emits stale latch")
 props.set_walk_door(false);props.prop_tweens.door.custom_step(.75)
 check(events.count("rear_door:latch")==stale_latches+1 and is_zero_approx(props.door.rotation.y),"one actual rear latch after real closure")
 # Real canonical safe record, only briefing/unlock preconditions are fixture.
 var mission:Dictionary=watch.night.campaign
 mission.phase="assigned";mission.loan.unlocked=true;mission.loan.open=true
 var cell=watch.company_cell
 cell.refresh()
 check(not cell.available(),"kit inaccessible while door is moving")
 cell.hinge.custom_step(.25);mission.loan.open=false;cell.refresh();cell.hinge.custom_step(.75)
 check(is_zero_approx(cell.door.rotation.y) and not cell.available(),"safe reversal closes actual physical leaf")
 mission.loan.open=true;cell.refresh();cell.hinge.custom_step(.75)
 check(is_equal_approx(cell.door.rotation.y,-1.72) and cell.available(),"safe accessible only after completed opening")
 game.show_menu();await frames()
 await tap(game.menu.find_child("Games",true,false))
 await tap(game.menu.find_child("Game_kitchen",true,false))
 if not await wait_for(func():return is_instance_valid(game.activity) and is_instance_valid(game.activity.get("stage"))):
  check(false,"real kitchen menu opened");quit(1);return
 var stage=game.activity.stage
 for key in ["fridge","drawer"]:
  var leaf:Node3D=stage.doors[key]
  var sliding:bool=leaf.get_meta("slide")
  var original:float=leaf.position.z if sliding else leaf.rotation.y
  stage.toggle_storage(key);stage.storage_tweens[key].custom_step(.10)
  stage.toggle_storage(key)
  stage.storage_tweens[key].custom_step(.40)
  check(not stage.opened[key] and is_equal_approx(leaf.position.z if sliding else leaf.rotation.y,original),"rapid reversal of actual %s returns to closed pose"%key)
  stage.toggle_storage(key);stage.storage_tweens[key].custom_step(.40)
  var goal:float=original+.29 if sliding else -1.56
  check(stage.opened[key] and is_equal_approx(leaf.position.z if sliding else leaf.rotation.y,goal),"actual %s opens to canonical endpoint"%key)
 game.saving_allowed=false;game.queue_free();await frames()
 print("SHARED_HINGE_MOTION ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
