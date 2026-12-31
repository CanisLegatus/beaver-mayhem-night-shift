extends SceneTree
# Real public NewShift, real apartment World3D, same reachable eye/camera
# anchors in both versions. No screenshot-specific graphics settings.
var game:Control
var room:Control
var checks:=0
var failed:=0
var native:=false
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failed+=1
 print("APT_EXT_ART ","PASS " if ok else "FAIL ",msg)
func frames(n:=2)->void:
 for i in n:await process_frame
func pose(at:Vector3,target:Vector3)->void:
 room.reset_input()
 room.body.position=at
 var d:Vector3=target-(at+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length())
 room._apply_look()
 await frames(2)
func shot(name:String)->void:
 if not native:return
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png("res://apartment-exterior-review/"+name+".png")==OK,"actual native "+name)
 var vp:SubViewport=room.viewport
 print("APT_EXT_METRIC ",name," ",JSON.stringify({"draws":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"triangles":vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"vram":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}))
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 native=DisplayServer.get_name()!="headless"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://apartment-exterior-review"))
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game);await frames(4)
 var b:Button=game.menu.find_child("NewShift",true,false)
 ck(is_instance_valid(b),"actual public start")
 if not is_instance_valid(b):quit(1);return
 var p:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.position=p;t.index=5;t.pressed=pressed;root.push_input(t,true);await process_frame
 var deadline:=Time.get_ticks_msec()+90000
 while game.mode!="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 ck(game.mode=="apartment" and is_instance_valid(game.home_room),"actual prepared playable apartment")
 if not is_instance_valid(game.home_room):quit(1);return
 room=game.home_room
 ck(room.art.street_lights.size()==3,"same three physical lantern sources")
 ck(room.art.sun.light_cull_mask==2,"exterior lighting isolated")
 var ok:=true;var exterior_count:=0;var wallpaper_count:=0
 for n:MeshInstance3D in room.art.find_children("*","MeshInstance3D",true,false):
  if n.material_override==room.art.mats.wall:
   wallpaper_count+=1;ok=ok and (n.layers&2)==0
  if n.material_override in [room.art.mats.apartment_facade,room.art.mats.apartment_band]:
   exterior_count+=1;ok=ok and n.layers==2
 ck(ok and exterior_count>=2 and wallpaper_count>=3,"exterior plaster only, wallpaper never outside")
 var saved:Dictionary=room.art.snapshot_layout().duplicate(true)
 room.configure(1,false,"day")
 await pose(Vector3(3.48,0.,2.55),Vector3(2.41,1.80,.30))
 await shot("01-kitchen_window_oblique_day")
 await pose(Vector3(.60,0.,-1.30),Vector3(-2.40,1.72,-3.10))
 await shot("02-bedroom_window_oblique_day")
 await pose(Vector3(.90,0.,-1.30),Vector3(-2.0,.6,-9.3))
 await shot("03-bedroom_street_day")
 await pose(Vector3(3.48,0.,2.55),Vector3(3.82,.20,-9.3))
 await shot("04-kitchen_street_day")
 room.configure(1,false,"night")
 await pose(Vector3(.60,0.,-1.30),Vector3(-2.40,1.72,-3.10))
 await shot("05-bedroom_window_oblique_night")
 await pose(Vector3(3.48,0.,2.55),Vector3(2.41,1.80,.30))
 await shot("06-kitchen_window_oblique_night")
 await pose(Vector3(.90,0.,-1.30),Vector3(-2.0,.6,-9.3))
 await shot("07-bedroom_street_night")
 await pose(Vector3(3.48,0.,2.55),Vector3(3.82,.20,-9.3))
 await shot("08-kitchen_street_night")
 ck(room.art.snapshot_layout()==saved and room.art.street_lights.size()==3,"same fixture data and lighting after phase changes")
 print("APT_EXT_ART_CHECKS ",checks," FAIL ",failed)
 game.queue_free();await frames(2)
 quit(0 if failed==0 else 1)
