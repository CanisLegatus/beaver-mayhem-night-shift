extends SceneTree
const Room=preload("res://scripts/nightshift/apartment.gd")
const Story=preload("res://scripts/nightshift/apartment_prologue.gd")
const CRT=preload("res://scripts/nightshift/apartment_crt.gd")
var room:Control
var checks:=0
var failed:=0
var phases:Array[String]=[]
var exit_count:=0
var fast_capture:=false
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,what:String)->void:
 checks+=1;print("PROLOGUE ","PASS " if ok else "FAIL ",what)
 if not ok:failed+=1
func frames(n:=3)->void:
 for i in n:await physics_frame
 await process_frame
func wait_pose()->void:
 for n in 600:
  if room.story.pose_mode.is_empty():return
  await process_frame
func aim(from:Vector3,at:Vector3)->void:
 room.body.position=from
 var d:Vector3=at-(from+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length());room._apply_look()
func screen(at:Vector3)->Vector2:
 return room.camera.unproject_position(at)*room.surface.size/Vector2(room.viewport.size)
func tap(at:Vector2,index:=7)->void:
 for pressed in [true,false]:
  var ev:=InputEventScreenTouch.new();ev.index=index;ev.position=at;ev.pressed=pressed
  root.push_input(ev,true);await process_frame
func crt_press(id:String)->void:
 var rect:Rect2=room.story.crt.buttons.get(id,Rect2())
 var uv:=rect.get_center()/Vector2(CRT.SIZE)
 var point:=CRT.SCREEN_CENTER+Vector3((uv.x-.5)*CRT.SCREEN_SIZE.x,(.5-uv.y)*CRT.SCREEN_SIZE.y,0.)
 var at:=screen(point)
 # Actual FPS gesture and ray mapping, not a direct simulated select.
 await tap(at)
func cap(id:String)->void:
 if DisplayServer.get_name()=="headless":return
 var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():return
 var only:=OS.get_environment("NIGHTSHIFT_CAPTURE_ONLY")
 if not only.is_empty() and not id in only.split(","):return
 if fast_capture:RenderingServer.render_loop_enabled=true
 for i in 2:await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(out.path_join(id+".png"))==OK,"native screenshot "+id)
 if fast_capture:RenderingServer.render_loop_enabled=false
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,432) if OS.get_environment("NIGHTSHIFT_SMALL_SCREEN")=="1" else Vector2i(1200,540)
 fast_capture=DisplayServer.get_name()!="headless" and OS.get_environment("NIGHTSHIFT_FAST_CAPTURE")=="1"
 if fast_capture:RenderingServer.render_loop_enabled=false
 room=Room.new();room.configure(1,false,"day");room.prologue_state={"schema":1,"phase":"bed","clock_hour":9.}
 room.prologue_changed.connect(func(s:Dictionary):phases.append(s.phase))
 room.exit_requested.connect(func():exit_count+=1)
 root.add_child(room);await frames()
 ck(room.story.in_bed and absf(room.start_hour-9.)<.001,"wake on physical bed at nine")
 ck(room.story.crt!=null and room.story.phone!=null and room.story.ring.stream!=null and room.story.voice.stream!=null,"existing CRT glass, real phone and recorded streams loaded")
 await wait_pose();await cap("01_wake")
 ck(room.story.pose_mode.is_empty() and room.story.in_bed and room.camera.position.distance_to(Story.BED_EYE)<.04,"lying camera after optical animation")
 var from:Vector2=room.surface.size*Vector2(.67,.46)
 var ev:=InputEventScreenTouch.new();ev.index=12;ev.position=from;ev.pressed=true;root.push_input(ev,true)
 var drag:=InputEventScreenDrag.new();drag.index=12;drag.position=from+Vector2(80.,38.);drag.relative=Vector2(80.,38.);root.push_input(drag,true)
 ev.pressed=false;ev.position=drag.position;root.push_input(ev,true);await frames(5)
 ck(absf(room.story.bed_turn)>.1 and room.story.in_bed and room.body.position.is_equal_approx(Story.STAND),"bed swipe rolls view without walking")
 ck(room.interact(),"shared action gets up");await wait_pose()
 ck(room.prologue_state.phase=="unread" and not room.story.in_bed,"gets up then durable unread phase")
 aim(Vector3(-.84,0.,4.57),Vector3(-.84,1.08,5.46));await frames()
 ck(room._context_target(room.surface.size*.5)=="door","physical entrance target")
 ck(room.interact() and not room.exiting and room.story.notice.text==Story.LOCK_NOTICE and exit_count==0,"locked entrance shows literal notice without departure")
 await cap("02_locked_door")
 aim(Vector3(-.63,0.,-.42),CRT.SCREEN_CENTER);await frames()
 ck(room._context_target(room.surface.size*.5)=="computer","actual monitor physical target")
 ck(room.interact(),"shared interaction focuses CRT");await wait_pose();await cap("03_crt_menu")
 ck(room.has_open_computer() and room.story.crt.page=="menu" and not room.story.notice.visible,"CRT menu is on physical glass without stale notice")
 await crt_press("mail");ck(room.story.crt.page=="inbox","mobile mail tab hit")
 ck(room.story.crt.mail.sender=="Богдан" and str(room.story.crt.mail.pages[-1]).ends_with("Богдан."),"sender and signature are Bogdan")
 # Use the same embedded font, wrapping and baselines as the actual CRT.
 # Every authored line must fit before the physical page navigation.
 for i in room.story.crt.mail.pages.size():
  var rows:PackedStringArray=room.story.crt._wrap(room.story.crt.mail.pages[i],566.,22)
  var baseline:=128.
  var fits:=true
  for row:String in rows:
   if not row.is_empty():
    fits=fits and CRT.TEXT.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x<=566. and baseline+CRT.TEXT.get_descent(22)<362.
   baseline+=24.5 if not row.is_empty() else 13.
  ck(fits,"letter page %d fits actual font and footer"%[i+1])
 await crt_press("letter");ck(room.story.crt.page=="letter1" and room.prologue_state.phase=="unread","first page does not trigger call")
 await cap("04_letter_first")
 await crt_press("next");ck(room.story.crt.page=="letter2" and room.prologue_state.phase=="unread","second page must be read")
 await cap("05_letter_second")
 await crt_press("prev");ck(room.story.crt.page=="letter1" and room.prologue_state.phase=="unread" and room.story.crt.unread,"mobile previous page without premature call")
 await crt_press("next");ck(room.story.crt.page=="letter2" and room.prologue_state.phase=="unread","mobile next page after going back")
 await crt_press("done");ck(room.prologue_state.phase=="ringing" and not room.story.crt.unread,"read confirmation triggers pending call")
 await crt_press("menu");await crt_press("exit");await wait_pose()
 ck(not room.has_open_computer(),"physical CRT exits and restores walking")
 for n in 180:
  if room.story.ring.playing:break
  await process_frame
 ck(room.story.ring.playing,"recorded bell really starts after complete letter")
 aim(Vector3(-.78,0.,4.34),Story.PHONE_AT+Vector3.UP*.09);await frames()
 ck(room._context_target(room.surface.size*.5)=="home_phone","ringing telephone is ray reachable")
 ck(room.interact() and room.story.calling,"answer actual telephone through shared action")
 await wait_pose();await frames();await cap("06_phone_call")
 ck(room.story.calling and room.story.subtitle.visible and "двадцати" in room.story.subtitle.text,"real call subtitle and shared dialogue view")
 for n in 600:
  if room.prologue_state.phase=="hired":break
  await process_frame
 await wait_pose()
 ck(room.prologue_state.phase=="hired" and not room.story.calling,"remote call completes durable hired phase")
 aim(Vector3(-.79,0.,-.25),Vector3(-1.65,.70,-.21));await frames()
 ck(room._context_target(room.surface.size*.5)=="bed","physical bed target")
 ck(room.interact(),"bed action starts overnight sleep")
 await wait_pose();await cap("07_next_morning")
 ck(room.prologue_state.phase=="complete" and room.story.in_bed and absf(room.start_hour-9.)<.001,"wake next morning and unlock")
 ck(phases==["unread","ringing","hired","complete"],"each persistent milestone exactly once")
 ck(room.interact(),"get up second morning");await wait_pose()
 aim(Vector3(-.84,0.,4.57),Vector3(-.84,1.08,5.46));await frames()
 ck(room.interact() and room.exiting,"door now starts original physical hinge and recording")
 if fast_capture:RenderingServer.render_loop_enabled=true
 room.queue_free();await process_frame
 print("PROLOGUE ","OK" if failed==0 else "FAIL"," ",checks-failed,"/",checks);quit(failed)
