extends SceneTree
# Actual main-menu billiards room, fixed pad + aim capture. The production
# Android pad is also mounted in headless desktop QA if the device feature
# flag is absent; geometry, callbacks and event dispatch remain the same.
const Tabletop=preload("res://scripts/systems/tabletop_interaction.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL "+label)
 else:print("OK "+label)
func wait_for(pred:Callable,ms:=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func frames(n:=3)->void:
 for i in n:await process_frame
func touch(p:Vector2,pressed:bool,index:int,canceled:=false)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=pressed;ev.canceled=canceled
 root.push_input(ev,true);await process_frame
func drag(p:Vector2,delta:Vector2,index:int)->void:
 var ev:=InputEventScreenDrag.new()
 ev.position=p;ev.relative=delta;ev.index=index
 root.push_input(ev,true);await process_frame
func click(b:Button)->void:
 var at:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var ev:=InputEventMouseButton.new()
  ev.position=at;ev.global_position=at;ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=pressed
  root.push_input(ev,true);await process_frame
func aim_at(room,point:Vector2)->Vector2:
 var cam:Camera3D=room.stage.view_camera()
 return cam.unproject_position(Vector3(point.x,room.stage.CLOTH+room.stage.BALL,point.y))*room.size/Vector2(room.sub.size)
func choose_clear_aim(room,ball:Vector2)->Vector2:
 # A real point on the felt, offset from the cue ball. Avoid the HUD and
 # projected cue ball's dead distance; choose from available world targets.
 for p:Vector2 in [Vector2(0,0),Vector2(.3,0),Vector2(-.3,0),Vector2(.2,.3),Vector2(-.2,.3),Vector2(0,-.4)]:
  var screen:=aim_at(room,p)
  if p.distance_to(ball)<.15 or not Rect2(Vector2(200,150),room.size-Vector2(360,300)).has_point(screen):continue
  if room.stage.aim_point(room.tabletop.project(screen)).distance_to(p)<.005:return p
 return Vector2.INF
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();g.saving_allowed=false;root.add_child(g);current_scene=g
 if not await wait_for(func():return is_instance_valid(g.menu)):quit(1);return
 g.menu.game_requested.emit("billiards")
 if not await wait_for(func():return g.mode=="billiards" and is_instance_valid(g.activity)):quit(1);return
 var b=g.activity
 await frames(4)
 var mobile_buttons:bool=b.touch_ui
 if not is_instance_valid(b.move_pad):
  b._create_pad()
 await click(b.play)
 if not await wait_for(func():return b.active and not b.lobby.visible):ck(false,"actual lobby button starts billiards");quit(1);return
 ck(true,"actual lobby button starts billiards")
 for aspect:Vector2i in [Vector2i(960,540),Vector2i(1200,540)]:
  root.size=aspect;await frames(6);b._update_hud()
  var pad:Vector2=b.move_pad.get_global_rect().get_center()+Vector2(35,0)
  var look:=Vector2(float(aspect.x)*.5,245)
  var old:Basis=b.stage.camera.global_transform.basis
  await touch(pad,true,9)
  ck(b.pad_capture.pointer==9 and b.move_axis.x>.4,"actual fixed movement pad owns first thumb "+str(aspect))
  await touch(look,true,10)
  await drag(look+Vector2(45,0),Vector2(45,0),10)
  await physics_frame;await physics_frame
  ck(b.tabletop.pointer==10 and b.pad_capture.pointer==9 and b.move_axis.x>.4,"dual-thumb aim/physical movement captures independent "+str(aspect))
  ck(not b.stage.camera.global_transform.basis.is_equal_approx(old),"actual second-thumb look rotates camera "+str(aspect))
  await touch(look+Vector2(120,0),false,9)
  ck(b.pad_capture.pointer==Tabletop.NONE and b.move_axis==Vector2.ZERO and b.tabletop.pointer==10,"pad release outside clears movement but not aim "+str(aspect))
  await touch(look+Vector2(45,0),false,10,true)
  ck(b.tabletop.pointer==Tabletop.NONE,"cancelled look clears only its pointer "+str(aspect))
  # Approach the real cue ball (position fixture, not a bypass of address).
  var ball:Vector2=b.table.ball(b.cue).position
  b.stage.player.global_position=Vector3(ball.x-1.,b.stage.player.global_position.y,ball.y)
  await click(b.address_button)
  ck(b.addressed,"actual address button enters cue camera "+str(aspect))
  var target:=choose_clear_aim(b,ball)
  if not target.is_finite():ck(false,"visible physical aim target "+str(aspect));quit(1);return
  var hit:=aim_at(b,target)
  await touch(hit,true,4);await touch(hit,false,4)
  ck(b.aim.dot((target-ball).normalized())>.999,"board tap physically aims cue "+str(aspect))
  var initial:Vector2=b.aim
  await touch(hit,true,4)
  await drag(hit+Vector2(40,0),Vector2(40,0),4)
  ck(b.aim.distance_to(initial.rotated(-40.*.0022))<.0002,"raw swipe keeps original .0022 aim coefficient "+str(aspect))
  var after:Vector2=b.aim
  await touch(hit+Vector2(15,10),true,7);await touch(hit+Vector2(15,10),false,7)
  ck(b.tabletop.pointer==4 and b.aim==after,"second aim finger cannot select target "+str(aspect))
  await touch(hit+Vector2(40,0),false,4,true)
  ck(b.tabletop.pointer==Tabletop.NONE and b.aim==after and not b.timing,"cancelled aim never selects or charges strike "+str(aspect))
  await touch(hit,true,4);b.set_focused(false);b.set_focused(true)
  await touch(hit,false,4)
  ck(b.tabletop.pointer==Tabletop.NONE and b.aim==after,"stale release after focus loss cannot aim "+str(aspect))
  if aspect.x==960:
   await click(b.leave_address_button if is_instance_valid(b.leave_address_button) else b.address_button)
 # Physical meter button remains press-timed. Mouse works on either HUD
 # (mobile handler rejects emulated clicks); touch is also tested where the
 # actual exported-feature HUD provides it.
 if mobile_buttons:
  var shot:Vector2=b.shoot.get_global_rect().get_center()
  await touch(shot,true,5)
  ck(b.timing,"mobile physical strike button arms meter on press")
  await touch(shot,false,5)
  ck(b.timing,"release does not trigger a second strike")
  await touch(shot,true,5);await touch(shot,false,5)
 else:
  await click(b.shoot)
  ck(b.timing,"desktop actual strike button arms meter")
  await click(b.shoot)
 ck(not b.timing and (not b.pending_hit.is_empty() or b.shot_live),"second physical strike schedules actual cue impulse")
 ck(await wait_for(func():return b.shot_live and b.table.ball(b.cue).velocity.length()>.01,2500),"scheduled stroke physically imparts cue ball velocity")
 await create_timer(.4).timeout
 b._leave();await wait_for(func():return g.mode=="menu")
 if not is_instance_valid(g.menu):quit(1);return
 g.menu.game_requested.emit("twenty_one")
 if not await wait_for(func():return g.mode=="twenty_one" and is_instance_valid(g.activity)):quit(1);return
 ck(g.activity.find_children("*","MeshInstance3D",true,false).size()>20,"21 actual physical stage imports shared factory")
 g.activity.cancel();await wait_for(func():return g.mode=="menu")
 g.queue_free();await frames()
 print("BILLIARDS_TABLETOP_POINTER ",checks-failures,"/",checks)
 quit(int(failures>0))
