extends SceneTree
# Actual root/front-menu, apartment viewport and guard. Real ScreenTouch
# events use their first-person shared input path; no pause callbacks bypassed.
var game:Control
var failed:=0
var checks:=0
var out:String
func _initialize()->void:_test.call_deferred()

func expect(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failed+=1;printerr("FAIL APARTMENT PAUSE: ",label)
 return ok

func frames(n:=2)->void:
 for i in n:await process_frame
func physics_frames(n:=6)->void:
 for i in n:await physics_frame
func wait_for(pred:Callable,ms:=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func mouse_click(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func touch(index:int,point:Vector2,pressed:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.index=index;event.position=point;event.pressed=pressed
 root.push_input(event,true)
 await process_frame
func drag(index:int,point:Vector2,delta:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=index;event.position=point;event.relative=delta
 root.push_input(event,true)
 await process_frame
func touch_button(b:Button,index:=7)->void:
 var p:=b.get_global_rect().get_center()
 await touch(index,p,true)
 await touch(index,p,false)
func shot(key:String)->void:
 if DisplayServer.get_name()=="headless":return
 await frames(2)
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 expect(image!=null and not image.is_empty(),"real render")
 if image!=null:expect(image.save_png(out.path_join(key+".png"))==OK,"saved frame "+key)

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://apartment-pause"
 DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await frames(4)
 var isolated:="user://ns-apartment-pause-%d.dat"%Time.get_ticks_usec()
 game.save_path=isolated;game.saving_allowed=true
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not expect(b!=null and not b.disabled,"menu NewShift"):quit(1);return
 await mouse_click(b)
 if not expect(await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),60000),"actual apartment entry"):quit(1);return
 var room:Control=game.home_room
 var hud:Control=game.pause_hud
 if not expect(is_instance_valid(hud) and hud.watch==room and game.find_children("PauseShift","Button",true,false).size()==1,"exactly one shared real pause HUD for apartment"):quit(1);return
 if not expect(room.has_method("reset_input") and is_instance_valid(room.get("controls")),"shared FPS apartment input controller"):quit(1);return
 var rect:Rect2=hud.pause_button.get_global_rect()
 expect(hud.pause_button.visible and rect.end.x<=game.size.x and rect.position.x>=game.size.x-56. and rect.size.x==44.,"same top-right 44x44 pause affordance")
 expect(hud.resume_button.text=="Продолжить","room pause label appropriate")
 # An unrelated touch in the icon, dragged outside, neither turns the head
 # nor pauses; touching the regular left region still moves the player.
 var old_view:Transform3D=room.camera.global_transform
 var icon:=rect.get_center()
 await touch(8,icon,true);await drag(8,icon+Vector2(-70,80),Vector2(-70,80));await touch(8,icon+Vector2(-70,80),false)
 expect(not paused and room.camera.global_transform.is_equal_approx(old_view),"canceled pause tap does not leak into FPS look")
 var origin:=Vector2(130.,420.)
 var before_position:Vector3=room.body.position
 await touch(3,origin,true);await drag(3,origin+Vector2(0,-56),Vector2(0,-56))
 expect(room.controls.move_pointer==3 and room.controls.move_axis.length()>.3,"actual shared movement finger held")
 await physics_frames(6)
 expect(room.body.position.distance_to(before_position)>.002,"actual apartment movement prior to pause")
 var audio:Array[Node]=[]
 for kind:String in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
  for p:Node in room.find_children("*",kind,true,false):
   if bool(p.get("playing")) and p!=room.step_player:audio.append(p)
 expect(audio.size()>=2,"real recorded room ambience/clock active")
 await shot("01_room_live")
 # A separate finger clicks the same pause icon while the joystick finger
 # stays held. The scene tree and every room stream must freeze immediately.
 await touch_button(hud.pause_button,7)
 if not expect(paused and hud.shade.visible and game.mode=="apartment" and not room.can_process(),"actual ScreenTouch pauses room"):paused=false;quit(1);return
 expect(room.controls.move_pointer<0 and room.controls.look_pointer<0 and room.controls.move_axis==Vector2.ZERO and room.body.velocity==Vector3.ZERO,"pause resets shared FPS pointers and body velocity")
 expect(audio.all(func(p):return is_instance_valid(p) and bool(p.get("stream_paused"))),"all room recorded streams paused")
 var frozen_time:float=room.elapsed
 var frozen_transform:Transform3D=room.camera.global_transform
 var frozen_position:Vector3=room.body.position
 var saved_before:Dictionary=game.snapshot()
 await create_timer(.35,true).timeout
 expect(room.elapsed==frozen_time and room.body.position==frozen_position and room.camera.global_transform==frozen_transform and game.snapshot()==saved_before,"room clock, movement, camera and profile unchanged under modal")
 await shot("02_room_pause")
 await touch_button(hud.resume_button,7)
 if not expect(not paused and not hud.shade.visible and game.mode=="apartment" and game.home_room==room,"actual resume preserves same apartment"):paused=false;quit(1);return
 expect(audio.all(func(p):return is_instance_valid(p) and not bool(p.get("stream_paused"))),"room audio resumes")
 await touch(3,origin+Vector2(0,-56),false)
 await physics_frames(6)
 expect(room.elapsed>frozen_time and room.body.position.distance_to(frozen_position)<.005,"clock resumes without stuck movement")
 # Menus must unpause, free the owner and preserve the campaign profile,
 # without inventing a watch or mutating saved game statistics.
 await touch_button(hud.pause_button,7)
 expect(paused,"second actual room pause")
 var state_before_menu:Dictionary=game.snapshot()
 await touch_button(hud.menu_button,7)
 if not expect(not paused and game.mode=="menu" and not is_instance_valid(game.pause_hud) and not is_instance_valid(game.home_room),"actual save and menu disposes room HUD and unpauses"):paused=false;quit(1);return
 var file:=FileAccess.open(isolated,FileAccess.READ)
 expect(file!=null and file.get_var(false)==state_before_menu and state_before_menu.shift.is_empty(),"isolated saved profile identical, no fabricated watch")
 file=null
 await mouse_click(game.menu.find_child("NewShift",true,false))
 if not expect(await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),60000),"return via actual menu"):quit(1);return
 room=game.home_room
 # Existing production start path: put the deterministic QA walker in the
 # physical doorway and invoke its normal contextual action, never a fake scene.
 room.body.position=Vector3(-.84,0.,4.57);room.yaw=PI;room.pitch=0.;room._apply_look()
 await physics_frames(2)
 if not expect(room.interact(),"actual door ray/context"):quit(1);return
 if not expect(await wait_for(func():return game.mode=="intro",20000),"physical departure reaches chapter"):quit(1);return
 expect(not is_instance_valid(game.pause_hud) and not paused,"apartment HUD removed during chapter")
 if not expect(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table),30000),"chapter enters real guard"):quit(1);return
 var table:Control=game.table
 if DisplayServer.get_name()!="headless" and table.has_meta("guard_warming"):table.viewport.disable_3d=true
 if not expect(await wait_for(func():return not table.has_meta("guard_warming"),240000),"guard warmup completes"):quit(1);return
 table.viewport.disable_3d=false
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 hud=game.pause_hud
 expect(is_instance_valid(hud) and hud.watch==table and game.find_children("PauseShift","Button",true,false).size()==1,"one shared HUD in guard, no stale apartment HUD")
 expect(hud.resume_button.text=="Продолжить смену" and hud.pause_button.get_global_rect().is_equal_approx(rect),"same icon geometry and original watch pause caption")
 var context=load("res://tests/guard_context_fixture.gd")
 expect(context.checked_in(table),"actual guard check-in")
 await frames(3)
 var sound=table.sound
 sound._process(.5)
 var active_bed:AudioStreamPlayer=null
 for bed in sound.beds:
  if bed.playing:active_bed=bed;break
 expect(is_instance_valid(active_bed),"actual guard ambience active")
 await touch_button(hud.pause_button,7)
 if not expect(paused and not table.can_process() and is_instance_valid(active_bed) and active_bed.stream_paused,"actual ScreenTouch still pauses guard and ambience"):paused=false;quit(1);return
 var guard_frozen:Dictionary=table.night.duplicate(true)
 await create_timer(.35,true).timeout
 expect(table.night==guard_frozen,"guard time/events preserved")
 await shot("03_guard_pause")
 await touch_button(hud.resume_button,7)
 expect(not paused and not active_bed.stream_paused,"guard real resume unchanged")
 await physics_frames(4)
 expect(float(table.night.seconds)>float(guard_frozen.seconds),"guard clock resumes")
 await touch_button(hud.pause_button,7)
 var watch_saved:Dictionary=game.shift.duplicate(true)
 await touch_button(hud.menu_button,7)
 expect(not paused and game.mode=="menu" and float(game.shift.night.seconds)==float(watch_saved.night.seconds) and game.shift.night.campaign==watch_saved.night.campaign and not is_instance_valid(game.pause_hud),"guard save-and-menu regression")
 game.queue_free();await frames(4)
 DirAccess.remove_absolute(isolated)
 print("APARTMENT_PAUSE ", "OK" if failed==0 else "FAIL", " checks=",checks," failed=",failed)
 if paused:paused=false
 quit(0 if failed==0 else 1)
