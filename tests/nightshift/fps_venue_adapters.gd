extends SceneTree
## Actual menu-to-venue input integration; desktop Godot can exercise touch
## controls by selecting kitchen's normal touch UI before its _ready.
const FPS=preload("res://scripts/systems/first_person_input.gd")
const Kitchen=preload("res://scripts/kitchen/room.gd")
const Game=preload("res://scripts/nightshift/root.gd")
var g
var force_touch:=true
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",label)
func frames(n:=3)->void:
 for i in n:await process_frame
func physics(n:=8)->void:
 for i in n:await physics_frame
 await process_frame
func until(pred:Callable,ms:=20000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func touch(id:int,at:Vector2,down:bool,canceled:=false)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id;e.position=at;e.pressed=down;e.canceled=canceled
 root.push_input(e,true);await process_frame
func drag(id:int,at:Vector2,delta:Vector2)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id;e.position=at;e.relative=delta
 root.push_input(e,true);await process_frame
func mouse(at:Vector2,button:int,down:bool,device:=0)->void:
 var e:=InputEventMouseButton.new()
 e.position=at;e.global_position=at;e.button_index=button;e.pressed=down;e.device=device
 root.push_input(e,true);await process_frame
func mouse_drag(at:Vector2,delta:Vector2,device:=0)->void:
 var e:=InputEventMouseMotion.new()
 e.position=at;e.global_position=at;e.relative=delta;e.device=device;e.button_mask=MOUSE_BUTTON_MASK_RIGHT
 root.push_input(e,true);await process_frame
func key(k:Key,down:bool)->void:
 var e:=InputEventKey.new()
 e.physical_keycode=k;e.pressed=down;Input.parse_input_event(e);await process_frame
func near(a:float,b:float,tol:=.015)->bool:return absf(a-b)<tol
func open(id:String)->bool:
 g.menu.game_requested.emit(id)
 var ok:=await until(func():return g.mode==id and is_instance_valid(g.activity) and g.activity.is_node_ready())
 check(ok,"real menu entry "+id)
 await frames(4)
 return ok
func close()->void:
 g.activity.cancel()
 check(await until(func():return g.mode=="menu"),"real menu return")
 await frames(4)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540) if "wide" in OS.get_cmdline_user_args() else Vector2i(960,540)
 node_added.connect(func(node:Node):
  if node is Kitchen:node.touch_controls=force_touch)
 g=Game.new();g.saving_allowed=false;root.add_child(g);await frames()
 if not await open("kitchen"):quit(1);return
 var k:Control=g.activity
 check(k.touch_controls and is_instance_valid(k.move_pad),"actual touch kitchen HUD built")
 if not is_instance_valid(k.move_pad):quit(1);return
 var pad:Vector2=k.move_pad.get_global_rect().get_center()
 var world:Vector2=k.get_global_rect().position+k.size*Vector2(.71,.34)
 var before:Vector3=k.stage.player.position
 var yaw:float=k.stage.yaw
 await touch(1,pad,true)
 check(k.fps.move_pointer==1 and k.fps.look_pointer==FPS.NONE,"pad exclusively owns finger")
 await drag(1,pad+Vector2(2,2),Vector2(2,2));await physics(3)
 check(k.fps.move_axis.is_zero_approx(),"shared movement dead zone")
 await drag(1,pad+Vector2(0,-52),Vector2(-2,-54));await physics(10)
 check(k.stage.player.position.distance_to(before)>.1 and near(k.stage.yaw,yaw),"left pad moves without look")
 await touch(7,pad+Vector2(5,5),true)
 await drag(7,world+Vector2(55,0),world+Vector2(55,0)-pad)
 check(k.fps.move_pointer==1 and k.fps.look_pointer==FPS.NONE and near(k.stage.yaw,yaw),"second pad finger crossing screen cannot become look")
 await touch(7,world,false,true)
 await touch(2,world,true)
 await drag(2,world+Vector2(40,0),Vector2(40,0));await physics()
 check(k.fps.move_pointer==1 and k.fps.look_pointer==2 and near(k.stage.yaw-yaw,-.16),"dual touch shared look while walking")
 await touch(1,world,false,true)
 await touch(2,world+Vector2(40,0),false,true)
 check(k.fps.move_pointer==FPS.NONE and k.fps.look_pointer==FPS.NONE and k.fps.move_axis.is_zero_approx(),"global release/cancel across other controls")
 yaw=k.stage.yaw
 await touch(3,world,true)
 await drag(3,world+Vector2(3,0),Vector2(3,0));await touch(3,world+Vector2(3,0),false,true)
 await physics()
 check(near(k.stage.yaw,yaw) and k.fps.look_pointer==FPS.NONE,"canceled tiny look does not move camera or leave pointer")
 await touch(4,pad,true);await drag(4,pad+Vector2(0,-45),Vector2(0,-45))
 k.set_focused(false)
 check(k.fps.move_pointer==FPS.NONE and k.fps.move_axis.is_zero_approx(),"focus loss cancels kitchen movement")
 await touch(4,pad,false);k.set_focused(true)
 # Physical knife work remains a separate intended tool gesture.
 k.sim.add("board","potato",120.)
 k._grab("knife")
 var board:Vector3=k.stage.position_of("board")
 k.stage.player.position=Vector3(board.x,.82,board.z+.7)
 k._begin_work("board")
 await physics(2)
 yaw=k.stage.yaw
 var work_before:Vector2=k.work_local
 var parts_before:int=k.sim.vessels.board.parts.size()
 var mass_before:float=k.sim.mass("board")
 await touch(5,world,true);await drag(5,world+Vector2(50,0),Vector2(50,0))
 check(k.work_id=="board" and k.work_local!=work_before and near(k.stage.yaw,yaw) and k.fps.look_pointer==FPS.NONE,"knife swipe remains a tool operation, not camera")
 check(k.sim.vessels.board.parts.size()>parts_before and near(k.sim.mass("board"),mass_before),"real swipe cuts potato into physical batches without losing mass")
 await touch(5,world+Vector2(50,0),false,true)
 check(k.work_index==-1,"knife cancel releases gesture")
 k.reset_controls()
 await close()
 force_touch=false
 if not await open("kitchen"):quit(1);return
 k=g.activity
 check(not k.touch_controls,"desktop kitchen preserves its desktop controls")
 world=k.get_global_rect().position+k.size*Vector2(.71,.34)
 yaw=k.stage.yaw
 await mouse(world,MOUSE_BUTTON_RIGHT,true)
 await mouse_drag(world+Vector2(40,0),Vector2(40,0));await physics()
 check(k.fps.look_pointer==FPS.MOUSE_POINTER and near(k.stage.yaw-yaw,-.16),"desktop RMB shared look")
 await mouse(world+Vector2(40,0),MOUSE_BUTTON_RIGHT,false)
 check(k.fps.look_pointer==FPS.NONE,"desktop RMB releases")
 yaw=k.stage.yaw
 await mouse(world,MOUSE_BUTTON_RIGHT,true,InputEvent.DEVICE_ID_EMULATION)
 await mouse_drag(world+Vector2(35,0),Vector2(35,0),InputEvent.DEVICE_ID_EMULATION)
 await mouse(world,MOUSE_BUTTON_RIGHT,false,InputEvent.DEVICE_ID_EMULATION);await physics(2)
 check(near(k.stage.yaw,yaw),"touch-emulated mouse cannot double-turn kitchen")
 before=k.stage.player.position
 await key(KEY_W,true);await physics(8);await key(KEY_W,false)
 check(k.stage.player.position.distance_to(before)>.1,"shared physical desktop WASD moves kitchen")
 await close()
 if not await open("jigota"):quit(1);return
 var m:Control=g.activity.maze
 check(await until(func():return m.input_enabled and m.visible),"Jigota entrance enables controls normally")
 var left:Vector2=m.get_global_rect().position+m.size*Vector2(.2,.48)
 var right:Vector2=m.get_global_rect().position+m.size*Vector2(.72,.40)
 before=m.avatar.position
 yaw=m.avatar.rotation.y
 await touch(11,left,true);await drag(11,left+Vector2(0,-52),Vector2(0,-52));await physics(10)
 check(m.fps.move_pointer==11 and m.avatar.position.distance_to(before)>.15 and near(m.avatar.rotation.y,yaw),"maze uses shared movement without turning")
 await touch(13,left+Vector2(45,0),true);await drag(13,right,right-left-Vector2(45,0))
 check(m.fps.look_pointer==FPS.NONE and near(m.avatar.rotation.y,yaw),"maze second left finger keeps movement ownership")
 await touch(13,right,false,true)
 await touch(12,right,true);await drag(12,right+Vector2(40,-20),Vector2(40,-20));await physics(3)
 check(m.fps.move_pointer==11 and m.fps.look_pointer==12 and near(m.avatar.rotation.y-yaw,-.184) and near(m.camera.rotation.x,.092),"maze simultaneous motion/look with authored gain")
 await touch(11,right,false,true);await touch(12,right+Vector2(40,-20),false,true)
 check(m.fps.move_pointer==FPS.NONE and m.fps.look_pointer==FPS.NONE and m.fps.move_axis.is_zero_approx(),"maze cancellation clears both pointers")
 await touch(14,left,true);await drag(14,left+Vector2(0,-52),Vector2(0,-52))
 m.input_enabled=false
 check(m.fps.move_pointer==FPS.NONE and m.fps.move_axis.is_zero_approx(),"maze input disable clears pointer")
 await touch(14,left,false);m.input_enabled=true
 # Isolate the keyboard assertion from the preceding free-look path: native
 # rendering can advance extra fixed steps and leave us facing a wall.
 m.avatar.position=m.entry_path[0]+Vector3.UP*.04;m.avatar.velocity=Vector3.ZERO
 m._face(m.entry_path[1]-m.entry_path[0],1.0);await physics(3)
 before=m.avatar.position
 await key(KEY_W,true);await physics(8);await key(KEY_W,false)
 check(m.avatar.position.distance_to(before)>.1,"desktop physical key drives maze")
 await mouse(right,MOUSE_BUTTON_LEFT,true);await mouse(right,MOUSE_BUTTON_LEFT,false)
 if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw=m.avatar.rotation.y
  await mouse_drag(right+Vector2(40,0),Vector2(40,0));await physics(2)
  check(near(m.avatar.rotation.y-yaw,-.184),"captured desktop maze mouse look")
  var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true;root.push_input(esc,true);await frames()
  check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not m._mouse_owned,"desktop escape releases capture")
 else:print("SKIP headless platform mouse capture")
 check(not m.navigation_path.is_empty() and not m.entry_path.is_empty(),"maze real navigation remains")
 await close()
 g.queue_free();await frames(12);await create_timer(.8).timeout
 print("FPS venue adapters ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
