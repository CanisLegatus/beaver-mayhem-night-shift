extends SceneTree
## Capture the actual application scene as launched by the production project.
## Menu choices are delivered through actual visible buttons and input events.
## Rendering evidence is desktop software GL, not physical Android performance.
var game:Control
var out:String
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,what:String)->bool:
 checks+=1
 if not ok:
  failed+=1
  printerr("FAIL NIGHTSHIFT CAPTURE: ",what)
 return ok
func frames(n:=2)->void:
 for i in n:await process_frame
func wait_for(pred:Callable,ms:=120000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func named_button(parent:Node,key:String)->Button:
 if not is_instance_valid(parent):return null
 for node in parent.find_children(key,"Button",true,false):
  if node is Button and node.is_visible_in_tree() and not node.disabled:return node
 return null
func click(key:String)->bool:
 var b:=named_button(game.menu,key)
 if not expect(b!=null,"visible enabled "+key):return false
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
 return true
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await frames(2)
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if not expect(image!=null and not image.is_empty(),"root rendered frame "+name):return
 expect(image.save_png(out.path_join(name+".png"))==OK,"saved actual frame "+name)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1280,720)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://nightshift-preview"
 DirAccess.make_dir_recursive_absolute(out)
 var main_path:=str(ProjectSettings.get_setting("application/run/main_scene"))
 if not expect(main_path=="res://scenes/main.tscn","production application scene"):quit(1);return
 game=load(main_path).instantiate()
 game.saving_allowed=false
 root.add_child(game)
 await frames(4)
 if not expect(game.mode=="menu" and is_instance_valid(game.menu),"production title menu mounted"):quit(1);return
 await shot("01-nightshift-title")
 if not await click("Games"):quit(1);return
 await frames(3)
 await shot("02-nightshift-games")
 var ids:=["chess","go","billiards","twenty_one","jigota","kitchen"]
 if ResourceLoader.exists("res://scripts/backgammon/room.gd"):ids.append("backgammon")
 for index in ids.size():
  var id:String=ids[index]
  if index>0:
   if not await click("Games"):quit(1);return
   await frames(3)
  if not await click("Game_"+id):quit(1);return
  if not expect(await wait_for(func():return game.mode==id and is_instance_valid(game.activity)),id+" actual activity opened"):quit(1);return
  await create_timer(.8).timeout
  var actual:Control=game.activity
  expect(actual.find_children("*","SubViewport",true,false).size()>0 or actual.find_children("*","Node3D",true,false).size()>0,id+" physical 3D stage")
  await shot("03-"+id)
  actual.cancel()
  if not expect(await wait_for(func():return game.mode=="menu" and is_instance_valid(game.menu)),id+" closes to public title"):quit(1);return
  await frames(4)
 # Established profile for ordinary-watch captures; prologue has its own fixture.
 game.profile_started=true
 if not await click("NewShift"):quit(1);return
 if not expect(await wait_for(func():return game.mode=="apartment" and is_instance_valid(game.home_room),60000),"actual apartment before shift"):quit(1);return
 var apt=game.home_room
 await shot("04-apartment")
 apt.body.position=Vector3(-.84,0.,4.57);apt.yaw=PI;apt.pitch=0.;apt._apply_look()
 await physics_frame
 if not expect(apt.interact(),"physical apartment door dispatch"):quit(1);return
 if not expect(await wait_for(func():return is_instance_valid(game.table),60000),"actual watch mounted for warmup"):quit(1);return
 var table:Control=game.table
 # This public screenshot fixture skips costly software 3D draws during the
 # real warm-state sequence only. Final chapter QA renders every pass.
 if DisplayServer.get_name()!="headless" and table.has_meta("guard_warming"):
  await shot("04-guard-loading")
  table.viewport.disable_3d=true
 if not expect(await wait_for(func():return game.mode=="shift" and not table.has_meta("guard_warming"),240000),"shift warmup and title finished"):quit(1);return
 table.viewport.disable_3d=false
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 expect(table.checkin_waiting(),"actual arrival (before checkin)")
 await frames(6)
 await shot("05-guard-arrival")
 # This deterministic fixture triggers the real physical checkin transaction
 # then seats at the desk. Physical walking/input path is separately tested by
 # tests/guard_checkin_runtime.gd (headless/native).
 var context=load("res://tests/guard_context_fixture.gd")
 expect(context.checked_in(table),"physical check-in at terminal and desk")
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 await create_timer(.5).timeout
 await shot("06-guard-desk")
 expect(game.intellectual_store().instances.size()==1 and game.campaign_loan_record().get("location")=="company" and not is_instance_valid(table.intellectual_venue.cabinet),"only actual daily issue exists; no free cabinet")
 game.queue_free()
 await frames(10)
 await create_timer(.2).timeout
 print("NIGHTSHIFT_PUBLIC_CAPTURE ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
