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
 else:print("APT_ART actual native gameplay ",name," ",im.get_size()," draws=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," triangles=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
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
 var deadline:=Time.get_ticks_msec()+60000
 while g.mode!="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 await frames(3)
 if g.mode!="apartment":push_error("Actual menu failed");quit(1);return
 room=g.home_room
 room.configure(1,false,"day")
 # Same positions verified in full touch walkthrough: real table view.
 await pose(Vector3(2.899,0.,3.446),Vector3(2.23,.90,4.87));await shot("01-kitchen_dining_day")
 await pose(Vector3(2.892,0.,4.026),Vector3(4.20,1.30,4.60));await shot("02-kitchen_workspace_day")
 await pose(Vector3(3.35,0.,3.12),Vector3(4.44,1.10,2.59));await shot("08-fridge_close_day")
 await pose(Vector3(3.92,0.,4.22),Vector3(3.85,.99,5.30));await shot("09-sink_close_day")
 await pose(Vector3(3.62,0.,4.18),Vector3(4.65,.83,5.30));await shot("10-stove_close_day")
 await pose(Vector3(3.72,0.,3.50),Vector3(4.70,1.08,3.55));await shot("11-kettle_close_day")
 room.configure(1,false,"night")
 await pose(Vector3(2.892,0.,4.026),Vector3(3.40,2.25,3.85));await shot("03-kitchen_bulb_night_on")
 room.art.toggle_light("kitchen")
 await shot("04-kitchen_bulb_night_off")
 await pose(Vector3(2.892,0.,4.026),Vector3(4.20,1.30,4.60));await shot("05-kitchen_workspace_night_off")
 room.art.toggle_light("kitchen")
 await shot("06-kitchen_workspace_night_on")
 await pose(Vector3(0.,0.,1.33),Vector3(0.,1.31,-1.85));await shot("07-bedroom_night_control")
 print("APT_ART DONE failures=",fail)
 quit(fail)
