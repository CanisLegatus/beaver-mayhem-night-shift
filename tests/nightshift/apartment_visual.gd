extends SceneTree
const Room=preload("res://scripts/nightshift/apartment.gd")
var room
var failed=0
var exits=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,what:String)->void:
 print("APT ", "PASS " if ok else "FAIL ",what)
 if not ok:failed+=1
func frames(n:int=4)->void:
 for i in range(n):
  await process_frame
func capture(name:String)->void:
 await frames(2)
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 if img==null or img.is_empty():check(false,"native frame "+name);return
 var folder=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 var result=img.save_png(folder.path_join(name+".png"))
 check(result==OK,"native frame "+name+" "+str(img.get_size()))
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 room=Room.new();room.configure(1,false,"evening")
 root.add_child(room)
 room.exit_requested.connect(func():exits+=1)
 await frames(3)
 if not is_instance_valid(room.art) or not is_instance_valid(room.art.door_pivot):check(false,"apartment setup");quit(1);return
 check(room.viewport.size.x>1000 and room.viewport.size.y>=530,"wide viewport full visible")
 check(room.art.door_pivot!=null and room.art.hour_hand!=null,"real door & clock")
 check(room.clock_audio.stream!=null and room.clock_audio.playing,"recorded clock playing")
 check(room.room_audio.stream!=null and room.room_audio.playing,"recorded room tone playing")
 check(room.outside_audio.stream!=null and room.outside_audio.playing,"recorded courtyard playing")
 check(not room.interact(),"exit cannot trigger looking away")
 await capture("01_evening_arrival")
 room.configure(1,false,"day")
 await capture("02_day_arrival")
 # Real locomotion from a reachable point, then collision against bed.
 room.body.position=Vector3(-.69,0.,.20)
 room.yaw=0.;room.pitch=0.;room._apply_look()
 await physics_frame
 var x_before=room.body.position.x
 var ev=InputEventScreenTouch.new()
 ev.index=1;ev.pressed=true;ev.position=Vector2(160,450)
 Input.parse_input_event(ev)
 var drag=InputEventScreenDrag.new()
 drag.index=1;drag.position=Vector2(60,450);drag.relative=Vector2(-100,0)
 Input.parse_input_event(drag)
 for i in range(25):await physics_frame
 check(room.body.position.x<x_before-.06,"real left-thumb movement")
 check(room.body.position.x>-.98,"bed collision blocks body")
 ev.pressed=false;ev.position=Vector2(60,450);Input.parse_input_event(ev)
 room.body.position=Vector3(.82,0.,-.30)
 room.yaw=PI;room.pitch=0.;room._apply_look()
 await capture("03_door_wardrobe")
 room.configure(1,false,"dawn")
 room.body.position=Vector3(.05,0.,1.33);room.yaw=0.;room.pitch=-.07;room._apply_look()
 await capture("04_dawn_home")
 room.configure(1,false,"night")
 await capture("05_night")
 room.body.position=Vector3(.56,0.,.85);room.yaw=PI;room.pitch=0.;room._apply_look()
 await physics_frame
 check(room._door_hit(room.size*.5),"standing near door targets physical leaf")
 check(room.interact(),"same E/ray interaction opens door")
 await create_timer(.9).timeout
 check(exits==1,"door animation then single exit signal")
 check(room.art.door_pivot.rotation.y<-.9,"physical hinge moved")
 room.queue_free()
 await frames(3)
 check(not is_instance_valid(room),"scene & audio lifetime teardown")
 print("NIGHTSHIFT_APARTMENT ", "OK" if failed==0 else "FAIL "+str(failed))
 quit(failed)
