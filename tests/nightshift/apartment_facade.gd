extends SceneTree
const Art=preload("res://scripts/nightshift/apartment_geometry.gd")
var g
var room
var checks:=0
var failed:=0
var exits:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 print("APT_FACADE ","PASS " if ok else "FAIL ",msg)
 if not ok:failed+=1
func frames(n:=2)->void:
 for i in n:await physics_frame
 await process_frame
func pose(at:Vector3,target:Vector3)->void:
 room.reset_input()
 room.body.position=at
 var d:Vector3=target-(at+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length())
 room._apply_look()
 await frames()
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var folder:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 var im:=root.get_texture().get_image()
 ck(im!=null and not folder.is_empty() and im.save_png(folder.path_join(name+".png"))==OK,"actual native "+name)
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false;root.add_child(g);await frames(3)
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 var start:Button=g.menu.find_child("NewShift",true,false)
 if not is_instance_valid(start):ck(false,"actual NewShift");quit(1);return
 var p:=start.get_global_rect().get_center()
 for pressed in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=5;e.position=p;e.pressed=pressed
  root.push_input(e,true);await process_frame
 await frames(3)
 ck(g.mode=="apartment" and is_instance_valid(g.home_room),"actual menu opens apartment")
 if g.mode!="apartment":quit(1);return
 room=g.home_room
 room.exit_requested.connect(func():exits+=1)
 var wall_count:=0;var facade_count:=0;var landing_count:=0;var correct:=true
 for n in room.art.find_children("*","MeshInstance3D",true,false):
  if n.material_override==room.art.mats.wall:
   wall_count+=1
   correct=correct and (n.layers&18)==0
  elif n.material_override in [room.art.mats.apartment_facade,room.art.mats.apartment_band]:
   facade_count+=1
   correct=correct and n.layers==2
  elif n.material_override in room.art.landing_materials:
   landing_count+=1
   correct=correct and n.layers==16
 ck(wall_count>=3 and facade_count>=2 and landing_count>=3 and correct,"wallpaper local room layers; plaster exterior; separate staircase")
 var light:OmniLight3D=room.art.get_node("StairwellPractical")
 ck(light.light_cull_mask==16 and light.light_energy>0. and light.light_energy<.4,"dim separate stairwell practical")
 ck(room.art.mats.entrance_upholstery!=room.art.mats.wood and room.art.door_pivot.name=="EntranceDoorHinge","distinct upholstered entrance leaf")
 var leaf:AnimatableBody3D=room.art.door_pivot.get_node("EntranceLeafCollision")
 ck(is_instance_valid(leaf) and leaf.collision_layer==Art.LAYER,"actual collision attached to hinged leaf")
 room.configure(1,false,"day")
 await pose(Vector3(3.48,0.,2.55),Vector3(2.41,1.80,.30))
 await shot("01-kitchen_window_oblique_day")
 await pose(Vector3(.60,0.,-1.30),Vector3(-2.40,1.72,-3.10))
 await shot("02-bedroom_window_oblique_day")
 room.configure(1,false,"evening")
 await pose(Vector3(.35,0.,4.52),Vector3(-.84,1.04,5.46))
 await shot("03-entrance_closed")
 await pose(Vector3(-.84,0.,4.60),Vector3(-.84,1.49,5.46))
 var collision:KinematicCollision3D=room.body.move_and_collide(Vector3(0,0,1.20))
 ck(collision!=null and collision.get_collider()==leaf and room.body.position.z<5.4,"closed entrance door physically blocks movement")
 await pose(Vector3(-.40,0.,4.63),Vector3(-.52,1.40,5.46))
 var prior:Vector3=leaf.global_position
 ck(room._context_target(room.surface.size*.5)=="door" and room.interact(),"actual entrance door context initiates departure")
 var deadline:=Time.get_ticks_msec()+60000
 while is_instance_valid(room) and not room.is_queued_for_deletion() and absf(room.art.door_pivot.rotation.y-Art.EXIT_OPEN_ANGLE)>.003 and Time.get_ticks_msec()<deadline:
  await process_frame
 ck(is_instance_valid(room) and not room.is_queued_for_deletion() and absf(room.art.door_pivot.rotation.y-Art.EXIT_OPEN_ANGLE)<.02,"entrance leaf opens only 17 degrees")
 if is_instance_valid(room) and not room.is_queued_for_deletion():
  ck(leaf.global_position.distance_to(prior)>.10,"collision moves with real hinge")
  ck(room.exiting and exits==0,"short opening hold before scene transition")
  await shot("04-entrance_ajar_real_landing")
 deadline=Time.get_ticks_msec()+12000
 while g.mode=="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 ck(exits==1 and g.mode!="apartment","exit transitions exactly once into the shift cycle")
 print("APT_FACADE ","OK" if failed==0 else "FAIL"," ",checks-failed,"/",checks)
 g.queue_free();await process_frame
 quit(failed)

