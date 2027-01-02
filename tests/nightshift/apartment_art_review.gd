extends SceneTree
# Native screenshots of the actual application entry and physical room.
var game:Control
var room:Control
var failed=0
var out:String
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->bool:
 print("APT ART ", "PASS " if ok else "FAIL ",what)
 if not ok:failed+=1
 return ok
func frames(n:=4)->void:
 for i in range(n):
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func shot(name:String)->void:
 await frames(4)
 if DisplayServer.get_name()=="headless":return
 var img=root.get_texture().get_image()
 if not check(img!=null and not img.is_empty(),"root rendered frame "+name):return
 check(img.save_png(out.path_join(name+".png"))==OK,"saved actual frame "+name+" "+str(img.get_size()))
 print("APT ART metric ",name," draws=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
func click_button(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func touch_button(b:Button,index:=7)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=point;event.index=index;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func place(pos:Vector3,target:Vector3)->void:
 room.body.position=pos
 var eye=pos+Vector3.UP*room.EYE
 var d=(target-eye).normalized()
 room.yaw=atan2(-d.x,-d.z)
 room.pitch=asin(d.y)
 room._apply_look()
 await physics_frame
 await frames()
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://apartment-art"
 DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false
 root.add_child(game)
 await frames(6)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var new:Button=game.menu.find_child("NewShift",true,false)
 if not check(new!=null and not new.disabled,"real NewShift entry"):quit(1);return
 await click_button(new)
 var apartment_deadline:=Time.get_ticks_msec()+60000
 while game.mode!="apartment" and Time.get_ticks_msec()<apartment_deadline:await process_frame
 if not check(game.mode=="apartment" and is_instance_valid(game.home_room),"actual standalone apartment reached"):quit(1);return
 room=game.home_room
 check(room.art.find_children("*","StaticBody3D",true,false).size()==17,"all original physics proxies intact")
 check(room.art.door_pivot!=null and room.art.hour_hand!=null,"real door & clock")
 check(room.viewport.size.x>=1200 and room.viewport.size.y>=540,"20:9 wide render")
 check(room.art.street_lights.size()==3,"three physical street lights")
 check(not room.interact(),"door cannot trigger looking away")
 await shot("01_evening_arrival")
 room.configure(1,false,"day")
 await shot("02_day_arrival")
 if DisplayServer.get_name()!="headless":
  var atlas=room.art.printed_atlas.get_texture().get_image()
  check(atlas!=null and atlas.get_width()==1024 and atlas.get_pixel(240,48).a>.90,"physical ink atlas actually rendered")
  check(room.art.printed_atlas.render_target_update_mode==SubViewport.UPDATE_DISABLED,"printed atlas not redrawn in gameplay")
 # Reachable positions and normal first-person camera (no FOV override).
 await place(Vector3(.99,0.,-.88),Vector3(-.26,1.08,-1.30))
 await shot("03_desk_details")
 await place(Vector3(.02,0.,.70),Vector3(-1.68,1.0,-.52))
 await shot("04_bed_and_wall")
 await place(Vector3(-.69,0.,.20),Vector3(-2.218,1.81,-.65))
 await shot("11_calendar_close")
 await place(Vector3(1.09,0.,-.16),Vector3(1.71,1.35,-.84))
 await shot("12_books_close")
 await place(Vector3(.82,0.,-.30),Vector3(.56,1.50,1.82))
 await shot("05_door_wardrobe")
 await place(Vector3(.96,0.,-1.36),Vector3(.56,1.24,-2.05))
 await shot("06_street_day")
 room.configure(1,false,"evening")
 await shot("07_street_evening")
 room.configure(1,false,"night")
 await shot("08_street_night")
 await place(Vector3(0.,0.,1.33),Vector3(0.,1.31,-1.85))
 await shot("09_night_arrival")
 room.configure(1,false,"dawn")
 await shot("10_dawn_arrival")
 # Corresponding actual door route returns through actual application transition.
 await place(Vector3(-.84,0.,4.57),Vector3(-.84,1.55,5.46))

 # Final art + shared HUD must be visible together, from the exact gameplay
 # camera, not an isolated room or an image overlay.
 var hud:Control=game.pause_hud
 if not check(is_instance_valid(hud) and hud.watch==room and hud.pause_button.is_visible_in_tree() and room.action.is_visible_in_tree() and room.action.size==Vector2(86,86),"actual shared pause and guard radial visible"):quit(1);return
 await shot("13_shared_door_context")
 await touch_button(hud.pause_button)
 if not check(paused and hud.shade.visible and game.mode=="apartment","actual top-right touch pauses in final art room"):paused=false;quit(1);return
 await shot("14_shared_room_pause")
 await touch_button(hud.resume_button)
 if not check(not paused and room.action.visible,"same resume button returns to final 3D room"):paused=false;quit(1);return
 await touch_button(room.action)
 check(game.mode!="apartment" or (is_instance_valid(room) and room.exiting),"actual common context button opens physical door")
 var deadline:=Time.get_ticks_msec()+15000
 while game.mode=="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 check(game.mode!="apartment" and not is_instance_valid(game.pause_hud),"exit transitions from room, no stale pause HUD")
 game.queue_free()
 await frames(3)
 print("NIGHTSHIFT_APARTMENT_ART ", "OK" if failed==0 else "FAIL "+str(failed))
 quit(failed)
