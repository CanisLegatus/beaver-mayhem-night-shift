extends SceneTree
## Actual public menu → apartment shared FPS touch path. Native captures are
## ordinary gameplay frames from reachable walk positions, with unchanged FOV.
var room
var game
var failed:=0
var checks:=0
var exits:=0
const OUT="NIGHTSHIFT_CAPTURE_DIR"

func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 print("APT_EXT ","PASS " if ok else "FAIL ",msg)
 if not ok:failed+=1
func physics(n:=2)->void:
 for i in range(n):await physics_frame
 await process_frame
func capture(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 await process_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 var folder:=OS.get_environment(OUT)
 check(img!=null and not folder.is_empty() and img.save_png(folder.path_join(name+".png"))==OK,"actual gameplay frame "+name)
func aim(target:Vector3)->void:
 var d:Vector3=target-(room.body.position+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length())
 room._apply_look()
 await physics()
func touch(index:int,p:Vector2,pressed:bool)->void:
 var e:=InputEventScreenTouch.new()
 e.index=index;e.position=p;e.pressed=pressed
 root.push_input(e,true)
 await process_frame
func drag(index:int,p:Vector2,delta:Vector2)->void:
 var e:=InputEventScreenDrag.new()
 e.index=index;e.position=p;e.relative=delta
 root.push_input(e,true)
 await process_frame
func center_tap()->void:
 var pos:Vector2=room.surface.get_global_rect().get_center()
 await touch(7,pos,true);await touch(7,pos,false)
func walk(goal:Vector3,limit:=180)->bool:
 await aim(goal+Vector3.UP*room.EYE)
 var p:Vector2=room.surface.get_global_rect().position+Vector2(130.,330.)
 await touch(1,p,true)
 await drag(1,p+Vector2(0,-65),Vector2(0,-65))
 var success:=false
 for i in range(limit):
  await physics_frame
  if room.body.position.distance_to(goal)<.085:
   success=true;break
 await touch(1,p+Vector2(0,-65),false)
 await physics()
 print("APT WALK ",goal," -> ",room.body.position)
 return success
func action(expected:String,point:Vector3)->void:
 await aim(point)
 check(room._context_target(room.surface.size*.5)==expected,"physical ray on "+expected+" got "+room._context_target(room.surface.size*.5))
 await center_tap()
 await create_timer(.65).timeout
 await physics(2)
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false;root.add_child(game)
 await physics(4)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var start:Button=game.menu.find_child("NewShift",true,false)
 if not is_instance_valid(start):check(false,"new game button");quit(1);return
 var p:=start.get_global_rect().get_center()
 await touch(6,p,true);await touch(6,p,false)
 var deadline:=Time.get_ticks_msec()+60000
 while game.mode!="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 check(game.mode=="apartment","actual menu opens apartment")
 if game.mode!="apartment":quit(1);return
 room=game.home_room
 room.exit_requested.connect(func():exits+=1)
 await physics(4)
 check(room.art.interior_doors.size()==2 and room.art.switches.size()==3,"two inner leaves and three independent real switches")
 check(room.art.door_is_open("bedroom") and room.art.door_is_open("kitchen"),"default passable open interior doors")
 check(room.art.light_is_on("bedroom") and room.art.light_is_on("entry") and room.art.light_is_on("kitchen"),"new game resets fixture states")
 await action("light:bedroom",Vector3(-.04,1.23,1.810))
 check(not room.art.light_is_on("bedroom") and room.art.lamp.light_energy==0. and room.art.entry_lights[0].light_energy>0.,"bedroom switch independent of entry")
 check(room.art.mats.diffuser.emission_energy_multiplier==0. and room.art.mats.kitchen_diffuser.emission_energy_multiplier>0.,"bedroom bulb alone goes dark")
 await action("light:bedroom",Vector3(-.04,1.23,1.810))
 check(room.art.light_is_on("bedroom"),"bedroom light restored")
 # Real locomotion across the original bedroom and open inner door.
 check(await walk(Vector3(.56,0.,1.34)),"walk across existing bedroom")
 await aim(Vector3(.58,1.40,3.10));await capture("01-bedroom_to_hall")
 check(await walk(Vector3(.56,0.,2.91)),"walk through original bedroom jamb into corridor")
 check(room.physical_steps>0,"recorded footsteps while crossing transition")
 await aim(Vector3(.70,1.35,5.30));await capture("02-corridor_evening")
 check(await walk(Vector3(.79,0.,3.18)),"reach corridor central aisle")
 # Door leaf ray on open leaf; toggle from outside sweep, close collision.
 await action("door:bedroom",Vector3(.13,1.50,2.34))
 check(not room.art.door_is_open("bedroom") and absf(room.art.interior_doors.bedroom.pivot.rotation.y)<.02,"bedroom closes with physical leaf")
 check(not await walk(Vector3(.57,0.,1.58),100),"closed leaf blocks movement")
 check(room.body.position.z>2.05,"closed collision stops before threshold")
 check(await walk(Vector3(.79,0.,3.18)),"back away from sweep")
 await action("door:bedroom",Vector3(.56,1.49,1.91))
 check(room.art.door_is_open("bedroom") and absf(room.art.interior_doors.bedroom.pivot.rotation.y+PI*.5)<.02,"bedroom opens")
 await action("light:entry",Vector3(.014,1.27,3.70))
 check(not room.art.light_is_on("entry") and room.art.entry_lights[0].light_energy==0. and room.art.lamp.light_energy>0.,"entry switch extinguishes only local lights")
 check(room.art.mats.entry_diffuser.emission_energy_multiplier==0. and room.art.mats.diffuser.emission_energy_multiplier>0.,"entry milkglass alone goes dark")
 check(not game.snapshot().apartment_fixtures.lights.entry,"disabled switch saved in profile snapshot")
 await aim(Vector3(.60,1.45,5.30));await capture("03-entry_light_off")
 await action("light:entry",Vector3(.014,1.27,3.70))
 check(room.art.light_is_on("entry"),"entry light restored")
 check(await walk(Vector3(.83,0.,3.38)),"position in open kitchen passage")
 await action("door:kitchen",Vector3(2.06,1.50,2.89))
 check(not room.art.door_is_open("kitchen"),"kitchen leaf closes")
 check(not await walk(Vector3(2.10,0.,3.38),100),"closed kitchen collision blocks passage")
 check(await walk(Vector3(.83,0.,3.38)),"reposition to kitchen hinge clearance")
 await action("door:kitchen",Vector3(1.63,1.50,3.35))
 check(room.art.door_is_open("kitchen"),"kitchen leaf opens with real touch")
 await aim(Vector3(3.95,1.37,3.80));await capture("04-kitchen_from_corridor")
 check(await walk(Vector3(2.27,0.,3.38)),"walk into kitchen through real west doorway")
 await aim(Vector3(3.82,1.32,2.10));await capture("05-kitchen_window_evening")
 check(await walk(Vector3(2.90,0.,3.38)),"walk past dining stool")
 check(await walk(Vector3(2.90,0.,4.11)),"walk along kitchen interior aisle")
 await action("light:kitchen",Vector3(1.739,1.30,4.13))
 var lamp:OmniLight3D=room.art.get_node("KitchenCeilingLight")
 check(not room.art.light_is_on("kitchen") and not lamp.visible and room.art.entry_lights[0].light_energy>0.,"kitchen switch independent of entry")
 check(room.art.mats.kitchen_diffuser.emission_energy_multiplier==0. and room.art.mats.diffuser.emission_energy_multiplier>0.,"kitchen bulb alone goes dark")
 room.configure(1,false,"night")
 await aim(Vector3(4.20,1.30,4.6));await capture("06-kitchen_night_off")
 await action("light:kitchen",Vector3(1.739,1.30,4.13))
 await aim(Vector3(4.20,1.30,4.6));await capture("07-kitchen_night_on")
 check(lamp.visible and room.art.mats.kitchen_diffuser.emission_energy_multiplier>0.,"kitchen ceiling and physical bulb restored after night switch")
 room.configure(1,false,"day")
 await aim(Vector3(4.20,1.30,4.6));await capture("08-kitchen_day")
 await aim(Vector3(3.82,1.48,2.0));await capture("09-kitchen_window_day")
 # Return to corridor and enter the widened vestibule without clipping.
 check(await walk(Vector3(2.90,0.,3.38)),"return along kitchen aisle")
 check(await walk(Vector3(2.27,0.,3.38)),"return to kitchen doorway")
 check(await walk(Vector3(.83,0.,3.38)),"return to corridor")
 check(await walk(Vector3(.83,0.,4.60)),"walk to entrance hall")
 await aim(Vector3(-1.07,1.43,4.60));await capture("10-vestibule_day")
 room.configure(1,false,"evening")
 await aim(Vector3(-1.07,1.43,4.60));await capture("11-vestibule_evening")
 check(await walk(Vector3(-.84,0.,4.60)),"walk to actual entrance door")
 await aim(Vector3(-.84,1.49,5.46));await capture("12-shift_entrance_door")
 check(room._context_target(room.surface.size*.5)=="door" and room.action.text=="Выйти на смену","new physical entrance door alone starts shift")
 var state:Dictionary=game.snapshot()
 check(state.has("apartment_fixtures") and state.apartment_fixtures.lights.entry and state.apartment_fixtures.lights.kitchen,"profile snapshot preserves fixture states")
 # Real pause button and same native touch context route.
 var pause:Control=game.pause_hud
 var b:Button=pause.pause_button
 var q:=b.get_global_rect().get_center()
 await touch(9,q,true);await touch(9,q,false)
 check(paused and pause.shade.visible,"same pause HUD in expanded apartment")
 q=pause.resume_button.get_global_rect().get_center()
 await touch(9,q,true);await touch(9,q,false)
 check(not paused and room.action.visible,"same resume and context action")
 q=room.action.get_global_rect().get_center()
 await touch(9,q,true);await touch(9,q,false)
 deadline=Time.get_ticks_msec()+12000
 while game.mode=="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 check(exits==1 and game.mode!="apartment","entrance door opens and exits exactly once")
 print("APT_EXT ", "OK" if failed==0 else "FAIL"," ",checks-failed,"/",checks)
 game.queue_free();await process_frame
 quit(failed)

