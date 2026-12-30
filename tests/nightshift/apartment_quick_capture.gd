extends SceneTree
# Minimal actual gameplay capture: same room and default mobile GL visuals.
const Room=preload("res://scripts/nightshift/apartment.gd")
var room
var out:String
func _initialize()->void:_run.call_deferred()
func frames(n:=2)->void:
 for i in n:await process_frame
func shot(name:String)->void:
 await frames(2)
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():
  print("APT SCREEN ",name," ",image.get_size()," ",image.save_png(out.path_join(name+".png")))
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 room=Room.new();room.configure(1,false,"evening");root.add_child(room)
 print("APARTMENT_RUNTIME_CREATED")
 await shot("01_evening_arrival")
 room.configure(1,false,"day")
 await shot("02_day_arrival")
 room.body.position=Vector3(.82,0.,-.30)
 room.yaw=PI;room.pitch=0.;room._apply_look()
 await shot("03_door_wardrobe")
 print("APT_QUICK_CAPTURE_OK")
 quit()
