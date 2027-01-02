extends SceneTree
# Real menu -> apartment loading route. All cameras are reachable player poses,
# using the usual shared FPS camera and unaltered field of view.
var game:Control
var room:Control
var checks:=0
var failed:=0
var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 print("ENTRY ART ","PASS " if ok else "FAIL ",msg)
 if not ok:failed+=1
func frames(n:=2)->void:
 for i in range(n):
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func touch(p:Vector2,index:=6)->void:
 for state in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.position=p;e.index=index;e.pressed=state
  root.push_input(e,true)
  await process_frame
func aim(pos:Vector3,target:Vector3)->void:
 room.body.position=pos
 var d:Vector3=target-(pos+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length())
 room._apply_look()
 await physics_frame
 await frames()
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await frames(3)
 var img:=root.get_texture().get_image()
 check(img!=null and not img.is_empty() and img.save_png(out.path_join(name+".png"))==OK,"actual native "+name)
 print("ENTRY METRIC ",name," draws=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game)
 await frames(4)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var b:Button=game.menu.find_child("NewShift",true,false)
 if not is_instance_valid(b):check(false,"new game button");quit(1);return
 await touch(b.get_global_rect().get_center())
 var deadline:=Time.get_ticks_msec()+90000
 while game.mode!="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 check(game.mode=="apartment","production NewShift route with prewarm")
 if game.mode!="apartment":quit(1);return
 room=game.home_room
 check(room.art.interior_doors.size()==2 and room.art.switches.size()==3,"all original doors and switches")
 check(room.art.switches.entry.anchor.is_equal_approx(Vector3(.014,1.27,3.70)),"exact original interaction anchor")
 check(room.art.entry_lights.size()==2,"original two local practicals")
 var baseline:=OS.get_environment("NS_ENTRY_BASELINE")=="1"
 for prop in ["TailoredWardrobeClothes","LeatherShoes","CastHallHardware"]:
  var n:Node=room.art.get_node_or_null(NodePath(prop))
  if baseline:check(n==null,"baseline "+prop);continue
  if n==null:check(false,"missing "+prop);continue
  check(n.find_children("*","MeshInstance3D",true,false).size()==1,"single batched mesh "+prop)
  check(n.find_children("*","CollisionObject3D",true,false).size()==0,"no hidden collision added "+prop)
  var mi:MeshInstance3D=n.find_children("*","MeshInstance3D",true,false)[0]
  check(mi.layers==4,"entry light layer "+prop)
 room.configure(1,false,"day")
 await aim(Vector3(.67,0.,4.60),Vector3(-1.48,1.36,4.77));await shot("01_wardrobe_day")
 await aim(Vector3(-.32,0.,4.73),Vector3(-1.55,1.26,4.77));await shot("02_clothes_close")
 await aim(Vector3(-.69,0.,4.72),Vector3(-1.50,.28,4.77));await shot("03_shoe_cabinet")
 await aim(Vector3(.85,0.,3.29),Vector3(.034,1.45,3.30));await shot("04_keys_switch")
 await aim(Vector3(.70,0.,3.20),Vector3(.014,1.27,3.70))
 check(room._context_target(room.surface.size*.5)=="light:entry","actual ray hits entry switch")
 await touch(room.surface.get_global_rect().get_center(),7);await frames(6)
 check(not room.art.light_is_on("entry") and room.art.entry_lights[0].light_energy==0.0,"actual touch switches entry off")
 check(room.art.light_is_on("bedroom") and room.art.light_is_on("kitchen"),"other rooms remain lit")
 room.configure(1,false,"night")
 await aim(Vector3(.67,0.,4.60),Vector3(-1.48,1.36,4.77));await shot("05_wardrobe_night_off")
 await aim(Vector3(.70,0.,3.20),Vector3(.014,1.27,3.70));await touch(room.surface.get_global_rect().get_center(),7);await frames(6)
 check(room.art.light_is_on("entry") and room.art.entry_lights[0].light_energy>0.0,"touch restores original light")
 await aim(Vector3(.67,0.,4.60),Vector3(-1.48,1.36,4.77));await shot("06_wardrobe_night_on")
 await aim(Vector3(.66,0.,3.11),Vector3(.80,2.52,2.99));await shot("07_plafon")
 await aim(Vector3(-.84,0.,4.57),Vector3(-.84,1.48,5.46))
 check(room._context_target(room.surface.size*.5)=="door","unchanged physical entrance target")
 await shot("08_entrance_unchanged")
 game.queue_free();await frames()
 print("NIGHTSHIFT_ENTRY_ART ",checks-failed,"/",checks)
 quit(failed)
