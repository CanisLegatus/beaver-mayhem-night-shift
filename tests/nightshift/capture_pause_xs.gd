extends SceneTree
# Actual root/shift scene, no rendering effects changed during captures.
var out:String
var game:Control
var failed:=0
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->bool:
 if not ok:failed+=1;printerr("FAIL PAUSE XS: ",label)
 return ok
func frames(n:=2)->void:
 for i in n:await process_frame
func click_button(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func wait_for(pred:Callable,ms:=180000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func shot(name:String)->void:
 await frames(3)
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 expect(image!=null and not image.is_empty(),"root rendered frame")
 if image!=null:expect(image.save_png(out.path_join(name+".png"))==OK,"saved frame "+name)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://pause-xs"
 DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false
 root.add_child(game)
 await frames(4)
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not expect(b!=null and not b.disabled,"menu NewShift"):quit(1);return
 await click_button(b)
 if not expect(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table)),"actual shift mounted"):quit(1);return
 var table:Control=game.table
 # Suppress only desktop GL draw during prewarm (restored before capturing).
 if DisplayServer.get_name()!="headless" and table.has_meta("guard_warming"):table.viewport.disable_3d=true
 if not expect(await wait_for(func():return not table.has_meta("guard_warming"),240000),"shift warmup finished"):quit(1);return
 table.viewport.disable_3d=false
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if not expect(await wait_for(func():return game.pause_hud.pause_button.visible),"pause button visible"):quit(1);return
 var pause:Button=game.pause_hud.pause_button
 var rect:=pause.get_global_rect()
 expect(rect.size.x>=44. and rect.size.y>=44.,"extra-small visual but adequate touch field")
 expect(rect.end.x<=game.size.x and rect.position.x>=game.size.x-56.,"top-right")

 var context=load("res://tests/guard_context_fixture.gd")
 expect(context.checked_in(table),"physical check-in and seated")
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 await create_timer(.5).timeout
 await shot("01_play")
 await click_button(pause)
 if not expect(paused and game.pause_hud.shade.visible,"clicked real compact pause button"):quit(1);return
 await shot("02_paused")
 await click_button(game.pause_hud.resume_button)
 expect(not paused and pause.visible,"clicked real resume button")
 await frames(5)
 game.queue_free()
 await frames(4)
 print("PAUSE_XS_RUNTIME ", "OK" if failed==0 else "FAIL", " touch=",rect)
 quit(0 if failed==0 else 1)
