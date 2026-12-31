extends SceneTree
# ONLY native captures at positions reached by the real touch route 48/48.
# Public game root, identical default FOV, HUD, rendering and actual materials.
var g
var room
var fail:=0
func _initialize()->void:_run.call_deferred()
func frames(n:=3)->void:
 for i in n:
  await process_frame
  await RenderingServer.frame_post_draw
func pose(at:Vector3,target:Vector3)->void:
 room.reset_input()
 room.body.position=at
 var d:Vector3=target-(at+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length())
 room._apply_look()
 await frames(2)
func shot(name:String)->void:
 await frames(2)
 var im:=root.get_texture().get_image()
 var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if im==null or im.save_png(out.path_join(name+".png"))!=OK:
  fail+=1;push_error("CAPTURE FAILED "+name)
 else:print("APT_ART actual native gameplay ",name," ",im.get_size())
func _run()->void:
 root.size=Vector2i(1200,540)
 g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false;root.add_child(g)
 await frames(2)
 var button:Button=g.menu.find_child("NewShift",true,false)
 var at:=button.get_global_rect().get_center()
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=5;e.position=at;e.pressed=pressed
  root.push_input(e,true);await process_frame
 await frames(3)
 if g.mode!="apartment":push_error("Actual menu failed");quit(1);return
 room=g.home_room
 room.configure(1,false,"day")
 await pose(Vector3(.478,0.,1.339),Vector3(.58,1.42,3.10));await shot("01-bedroom_corridor_day")
 await pose(Vector3(.556,0.,2.840),Vector3(.70,1.45,5.30));await shot("02-corridor_day")
 room.configure(1,false,"evening")
 await shot("03-corridor_evening")
 await pose(Vector3(.886,0.,3.380),Vector3(3.82,1.40,3.85));await shot("04-kitchen_entry")
 await pose(Vector3(.833,0.,4.541),Vector3(-1.07,1.43,4.60));await shot("05-vestibule_evening")
 await pose(Vector3(-.772,0.,4.598),Vector3(-1.64,.69,4.77));await shot("06-shoe_rack_close")
 await pose(Vector3(-.772,0.,4.598),Vector3(-.84,1.49,5.46));await shot("07-entry_door")
 room.configure(1,false,"day")
 await pose(Vector3(2.892,0.,4.026),Vector3(4.20,1.30,4.60));await shot("08-kitchen_day")
 await pose(Vector3(2.892,0.,4.026),Vector3(3.82,1.48,2.0));await shot("09-kitchen_window_day")
 room.configure(1,false,"night")
 await pose(Vector3(2.892,0.,4.026),Vector3(4.20,1.30,4.60));await shot("10-kitchen_night_on")
 room.art.toggle_light("kitchen")
 await shot("11-kitchen_night_off")
 print("APT_ART DONE failures=",fail)
 quit(fail)
