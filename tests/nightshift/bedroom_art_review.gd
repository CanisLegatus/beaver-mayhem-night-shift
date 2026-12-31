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
 await frames(2)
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
 await frames(2)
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
 var new:Button=game.menu.find_child("NewShift",true,false)
 if not check(new!=null and not new.disabled,"real NewShift entry"):quit(1);return
 await click_button(new)
 var apartment_deadline:=Time.get_ticks_msec()+60000
 while game.mode!="apartment" and Time.get_ticks_msec()<apartment_deadline:await process_frame
 if not check(game.mode=="apartment" and is_instance_valid(game.home_room),"actual standalone apartment reached"):quit(1);return
 room=game.home_room
 # Same camera and time on both revisions. Only scope bedroom objects.
 room.configure(1,false,"day")
 await place(Vector3(0.,0.,1.33),Vector3(0.,1.24,-1.85))
 await shot("01_room_day")
 await place(Vector3(.99,0.,-.88),Vector3(-.26,1.08,-1.30))
 await shot("02_desk_day")
 await place(Vector3(.02,0.,.70),Vector3(-1.68,.74,-.45))
 await shot("03_bed_day")
 await place(Vector3(1.09,0.,-.16),Vector3(1.71,1.35,-.84))
 await shot("04_books_day")
 await place(Vector3(-.69,0.,.20),Vector3(-1.46,1.86,-1.825))
 await shot("05_clock_day")
 await place(Vector3(.02,0.,.70),Vector3(1.75,1.05,1.13))
 await shot("06_wardrobe_day")
 room.configure(1,false,"night")
 await place(Vector3(0.,0.,1.33),Vector3(0.,1.24,-1.85))
 await shot("07_room_night")
 await place(Vector3(.99,0.,-.88),Vector3(-.26,1.08,-1.30))
 await shot("08_desk_night")
 print("BEDROOM_REVIEW_DONE ",failed)
 quit(failed)
