extends SceneTree
const FPS=preload("res://scripts/systems/first_person_input.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var g
var room
var failed:=0
var checks:=0
var guard_only:=false
var apartment_reticle_signature:Dictionary={}

func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 print("FPS ", "PASS " if ok else "FAIL ",label)
 if not ok:failed+=1
func close(a:float,b:float,tol:=.002)->bool:return absf(a-b)<tol
func reticle_signature(label:Label)->Dictionary:
 return {"text":label.text,"size":label.size,"font":label.get_theme_font_size("font_size"),"color":label.get_theme_color("font_color"),"shadow":label.get_theme_color("font_shadow_color"),"offset":label.get_theme_constant("shadow_offset_y"),"horizontal":label.horizontal_alignment,"vertical":label.vertical_alignment}
func board_signature(state:Dictionary)->Dictionary:
 var result={}
 for key in ["cols","free","home","moves","undo","done","dealt"]:
  if state.has(key):result[key]=state[key].duplicate(true) if state[key] is Array or state[key] is Dictionary else state[key]
 return result
func drain(effect:AudioEffectCapture)->Vector2:
 var count:=effect.get_frames_available()
 var peak:=0.
 if count>0:
  for sample:Vector2 in effect.get_buffer(count):peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
 return Vector2(count,peak)
func frames(n:=2)->void:
 for i in n:await process_frame
func physics(n:=8)->void:
 for i in n:await physics_frame
 await process_frame
func wait(seconds:float)->void:
 await create_timer(seconds).timeout
func until(pred:Callable,ms:=120000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while not pred.call() and Time.get_ticks_msec()<deadline:await process_frame
 return pred.call()
func point(surface:Control,u:float,v:float)->Vector2:
 return surface.get_global_rect().position+surface.size*Vector2(u,v)
func touch(index:int,pos:Vector2,pressed:bool,canceled:=false)->void:
 var ev:=InputEventScreenTouch.new()
 ev.index=index;ev.position=pos;ev.pressed=pressed;ev.canceled=canceled
 root.push_input(ev,true)
 await process_frame
func drag(index:int,pos:Vector2,delta:Vector2)->void:
 var ev:=InputEventScreenDrag.new()
 ev.index=index;ev.position=pos;ev.relative=delta
 root.push_input(ev,true)
 await process_frame
func mouse_press(pos:Vector2,pressed:bool,device:=0,button:=MOUSE_BUTTON_LEFT)->void:
 var ev:=InputEventMouseButton.new()
 ev.position=pos;ev.global_position=pos;ev.button_index=button;ev.pressed=pressed;ev.device=device
 root.push_input(ev,true);await process_frame
func mouse_drag(pos:Vector2,delta:Vector2,device:=0,mask:=MOUSE_BUTTON_MASK_LEFT)->void:
 var ev:=InputEventMouseMotion.new()
 ev.position=pos;ev.global_position=pos;ev.relative=delta;ev.device=device;ev.button_mask=mask
 root.push_input(ev,true);await process_frame
func tap_button(button:Button,index:=39)->void:
 var p:=button.get_global_rect().get_center()
 await touch(index,p,true);await touch(index,p,false)
func pc_key(key:Key,pressed:bool)->void:
 var e:=InputEventKey.new()
 e.physical_keycode=key;e.pressed=pressed
 Input.parse_input_event(e);await process_frame
func position(at:Vector3,yaw:=0.,pitch:=0.)->void:
 room.reset_input()
 room.body.position=at;room.yaw=yaw;room.pitch=pitch;room._apply_look()
 await physics(2)
func capture(name:String)->void:
 if DisplayServer.get_name()=="headless":return
 await frames(2)
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 var folder:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if img!=null and not folder.is_empty():check(img.save_png(folder.path_join(name+".png"))==OK,"actual native "+name)

func _run()->void:
 Input.emulate_mouse_from_touch=false
 guard_only="guard" in OS.get_cmdline_user_args()
 root.size=Vector2i(1200,540)
 g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false;root.add_child(g);await frames(3)
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 var start:Button=g.menu.find_child("NewShift",true,false)
 if not is_instance_valid(start):check(false,"actual NewShift menu entry");quit(1);return
 await tap_button(start)
 if not await until(func():return g.mode=="apartment" and is_instance_valid(g.home_room),60000):
  check(false,"actual menu opens apartment");quit(1);return
 room=g.home_room
 await frames(4)
 check(room.surface is TextureRect and room.surface.mouse_filter==Control.MOUSE_FILTER_STOP,"guard TextureRect GUI input surface")
 check(room.viewport.audio_listener_enable_3d,"real apartment 3D audio listener enabled")
 check(room.camera.fov==FPS.WALK_FOV,"guard standing FOV 65")
 apartment_reticle_signature=reticle_signature(room.reticle)
 print("FPS apartment reticle actual ",apartment_reticle_signature)
 check(room.reticle.text==FPS.RETICLE_TEXT and room.reticle.get_theme_font_size("font_size")==26 and room.reticle.get_theme_color("font_color")==Color("#eee9cb"),"guard reticle text/font/color")
 check(room.reticle.position==room.surface.get_rect().get_center()-FPS.RETICLE_OFFSET,"reticle centered on actual surface")
 if not guard_only:await _apartment_checks()
 # Real door context button from actual room, not emitting its signal.
 await position(Vector3(-.84,0,4.57),PI,0.)
 await frames(2)
 check(room.action.visible and room.action_caption.visible and room.action.text=="Выйти на смену","guard-style real door action visible")
 check(room.action.size==Vector2(86,86) and room.action.get_node_or_null("GuardActionGlyph")!=null,"identical radial button artwork/size")
 await capture("02-apartment-context")
 await tap_button(room.action)
 check(await until(func():return g.mode in ["intro","shift"],6000),"real contextual touch opens door and starts next day")
 if not guard_only:
  print("SHARED_FPS_APARTMENT ", "OK" if failed==0 else "FAIL", " ",checks-failed,"/",checks)
  g.queue_free();await frames(2);quit(failed);return
 if not await until(func():return g.mode=="shift" and is_instance_valid(g.table),15000):
  check(false,"actual title mounts guard");quit(1);return
 var table:Control=g.table
 if not await until(func():return not table.has_meta("guard_warming"),120000):
  check(false,"guard warmup completes");quit(1);return
 await _guard_checks(table)
 print("SHARED_FPS_GUARD ", "OK" if failed==0 else "FAIL", " ",checks-failed,"/",checks)
 g.queue_free();await frames(2);quit(failed)

func _apartment_checks()->void:
 await position(Vector3(.77,0,1.10))
 var s:Control=room.surface
 var left:=point(s,.20,.25)
 var right:=point(s,.70,.34)
 var before:Vector3=room.body.position
 var yaw_before:float=room.yaw
 var p_before:float=room.pitch
 await touch(1,left,true)
 check(room.pointer_move==1 and room.pointer_look==FPS.NONE and room.pad.visible and room.pad.get_global_rect().get_center().distance_to(left)<1.,"upper-left touch only claims the guard floating stick")
 await drag(1,left+Vector2(2,2),Vector2(2,2));await physics(4)
 check(room.stick_axis.is_zero_approx() and room.body.position.distance_to(before)<.008,"5 px guard dead zone")
 await drag(1,left+Vector2(0,-52),Vector2(-2,-54));await physics(10)
 check(room.body.position.distance_to(before)>.18 and close(room.yaw,yaw_before) and close(room.pitch,p_before),"left drag moves without turning camera")
 var another:=point(s,.33,.31)
 await touch(7,another,true);await drag(7,right+Vector2(70,0),right+Vector2(70,0)-another)
 check(room.pointer_move==1 and room.pointer_look==FPS.NONE and close(room.yaw,yaw_before),"second left finger crossing midpoint never steals look")
 await mouse_press(left,true,InputEvent.DEVICE_ID_EMULATION)
 await mouse_drag(left+Vector2(80,0),Vector2(80,0),InputEvent.DEVICE_ID_EMULATION)
 await mouse_press(left+Vector2(80,0),false,InputEvent.DEVICE_ID_EMULATION)
 check(close(room.yaw,yaw_before) and room.pointer_look==FPS.NONE,"touch-emulated mouse cannot turn head")
 await touch(7,right,false)
 await touch(1,left,false,true)
 check(room.pointer_move==FPS.NONE and room.stick_axis.is_zero_approx() and not room.pad.visible,"cancel releases movement without stuck input")
 await position(Vector3(.77,0,1.1))
 before=room.body.position;yaw_before=room.yaw;p_before=room.pitch
 await touch(2,right,true);await drag(2,right+Vector2(40,-20),Vector2(40,-20));await physics(8)
 check(close(room.yaw-yaw_before,-.20) and close(room.pitch-p_before,.10) and room.body.position.distance_to(before)<.008,"right-only look: .005 rad/logical px, no movement")
 await touch(2,right+Vector2(40,-20),false,true)
 check(room.pointer_look==FPS.NONE,"right cancel releases look")
 await position(Vector3(.77,0,1.1))
 before=room.body.position;yaw_before=room.yaw
 await touch(3,left,true);await drag(3,left+Vector2(0,-52),Vector2(0,-52))
 await touch(4,right,true);await drag(4,right+Vector2(30,0),Vector2(30,0));await physics(10)
 check(room.pointer_move==3 and room.pointer_look==4 and room.body.position.distance_to(before)>.15 and close(room.yaw-yaw_before,-.15),"two thumbs independently drive actual walking and yaw")
 await touch(3,left,false);await touch(4,right+Vector2(30,0),false)
 check(room.pointer_move==FPS.NONE and room.pointer_look==FPS.NONE and room.stick_axis.is_zero_approx(),"both release cleanly")
 # Actual root window resizing, not a second scale formula.
 for resolution in [Vector2i(960,540),Vector2i(2160,1080),Vector2i(1200,540)]:
  root.size=resolution;await frames(4)
  await position(Vector3(.77,0,1.1))
  right=point(s,.69,.34)
  await touch(5,right,true);await drag(5,right+Vector2(40,0),Vector2(40,0));await touch(5,right+Vector2(40,0),false)
  check(close(room.yaw,-.20) and room.reticle.position.distance_to(s.get_rect().get_center()-FPS.RETICLE_OFFSET)<.2,"same logical look/reticle at "+str(resolution))
 await position(Vector3(.77,0,1.1));before=room.body.position
 await pc_key(KEY_W,true);await physics(12);await pc_key(KEY_W,false)
 check(room.body.position.distance_to(before)>.18,"actual desktop WASD moves same physical walker")
 await position(Vector3(.77,0,1.1));right=point(s,.70,.34)
 await mouse_press(right,true,0,MOUSE_BUTTON_RIGHT)
 await mouse_drag(right+Vector2(40,0),Vector2(40,0),0,MOUSE_BUTTON_MASK_RIGHT)
 await mouse_press(right+Vector2(40,0),false,0,MOUSE_BUTTON_RIGHT)
 check(close(room.yaw,-.20) and room.pointer_look==FPS.NONE,"physical PC mouse uses identical sensitivity")
 await position(Vector3(.77,0,1.1))
 left=point(s,.20,.75)
 await touch(6,left,true);await drag(6,left+Vector2(0,-52),Vector2(0,-52))
 room.set_input_enabled(false)
 check(room.pointer_move==FPS.NONE and room.pointer_look==FPS.NONE and room.body.velocity.is_zero_approx() and not room.reticle.visible,"capture/disable clears held controls and HUD")
 room.set_input_enabled(true)
 await touch(6,left,false)
 check(room.reticle.visible and room.pointer_move==FPS.NONE,"return from capture never resurrects old touch")
 await _step_output()
 await capture("01-apartment-fps")

func _step_output()->void:
 # Isolate real 3D footsteps on Master, without masking audibility by
 # raising bus levels or reusing the playback boolean as output proof.
 room.clock_audio.stop();room.outside_audio.stop();room.room_audio.stop()
 await position(Vector3(.82,0,1.02))
 await wait(.25)
 var bus:=AudioServer.get_bus_index("Master")
 var effect:=AudioEffectCapture.new();effect.buffer_length=4.
 AudioServer.add_bus_effect(bus,effect)
 effect.clear_buffer()
 room.steps.reset_stride()
 var step_before:int=room.steps.physical_steps
 var voiced_before:int=room.steps.audible_steps
 var left:=point(room.surface,.20,.68)
 await touch(8,left,true);await drag(8,left+Vector2(0,-52),Vector2(0,-52))
 var available:=0.
 var peak:=0.
 for i in 36:
  await physics_frame
  var sample:=drain(effect);available+=sample.x;peak=maxf(peak,sample.y)
 await touch(8,left,false)
 for i in 5:
  await wait(.055)
  var sample:=drain(effect);available+=sample.x;peak=maxf(peak,sample.y)
 print("FPS MASTER_STEP_CAPTURE frames=",available," peak=",peak," steps=",room.steps.physical_steps-step_before," voices=",room.steps.audible_steps-voiced_before," driver=",AudioServer.get_driver_name()," master mute=",AudioServer.is_bus_mute(bus)," SFX mute=",AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
 check(room.steps.physical_steps>step_before and room.steps.audible_steps>voiced_before and room.step_player.stream in FPS.FOOT_BANKS.wood,"real distance triggers shared recorded wood bank")
 check(available>0 and peak>.00015,"actual mixed master output from 3D step listener")
 if peak<=.00015 and room.step_player.stream!=null:
  # Diagnostic only, never a substitute for the real 3D assertion.
  var ref:=AudioStreamPlayer.new();ref.bus=&"SFX";ref.volume_db=-18.;ref.stream=room.step_player.stream;room.add_child(ref)
  effect.clear_buffer();ref.play()
  var reference_peak:=0.
  for i in 8:
   await wait(.055)
   var sample:=drain(effect);reference_peak=maxf(reference_peak,sample.y)
  print("FPS DIAGNOSTIC non-spatial same recording peak=",reference_peak)
  ref.queue_free()
 var stopped_count:int=room.steps.physical_steps
 await wait(.65)
 check(room.steps.physical_steps==stopped_count and not room.step_player.playing,"released movement emits no further step, short tail ends")
 await position(Vector3(-.86,0,.20))
 room.steps.reset_stride()
 stopped_count=room.steps.physical_steps
 left=point(room.surface,.20,.65)
 await touch(8,left,true);await drag(8,left+Vector2(-52,0),Vector2(-52,0))
 await physics(40)
 await touch(8,left,false)
 check(room.steps.physical_steps==stopped_count,"pressing into actual bed collision cannot emit phantom steps")
 room.reset_input();check(not room.step_player.playing,"reset/focus/pause stops recorded step voice")
 AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)

func _guard_checks(t:Control)->void:
 var head=t.head_look;var walk=head.walk
 check(head.controls==walk.controls and walk.controls!=null,"guard adapters actually share one touch controller")
 check(Context.checked_in(t),"existing physical check-in transaction remains valid")
 check(t.is_at_table() and close(head.look_sensitivity(),FPS.SEATED_LOOK),"seated game retains its distinct .0065 look and state")
 var cards:Dictionary=board_signature(t.state)
 # Deterministic collision-safe starting location; all motions below
 # enter the same production GUI surface as a player's gestures.
 walk._reset_motion(Vector3(.05,0.,-2.45))
 walk.active=true;walk.suspended=false;head.looking=true;head.peeking=false
 walk._set_outdoor(false)
 head.yaw=0.;head.pitch=0.;head._target();walk.render(.016);head.refresh()
 await frames(3)
 print("FPS guard reticle actual ",reticle_signature(head.reticle))
 check(reticle_signature(head.reticle)==apartment_reticle_signature and head.reticle.position.distance_to(t.table_hit.get_rect().get_center()-FPS.RETICLE_OFFSET)<.2,"guard and apartment actual reticle dimensions/font/color/shadow identical")
 check(close(head.look_sensitivity(),FPS.STANDING_LOOK) and close(t.camera.fov,FPS.WALK_FOV),"guard standing gain and FOV equal apartment")
 var s:Control=t.table_hit
 var left:=point(s,.18,.27);var right:=point(s,.66,.29)
 var before:Vector3=walk.body.position
 var y:float=head.yaw
 await touch(9,left,true);await drag(9,left+Vector2(0,-52),Vector2(0,-52));await physics(8)
 check(walk.pointer==9 and head.pointer==FPS.NONE and close(head.yaw,y) and walk.body.position.distance_to(before)>.10,"guard actual left movement only")
 await touch(10,right,true);await drag(10,right+Vector2(40,-20),Vector2(40,-20));await physics(5)
 check(close(head.yaw-y,-.20) and close(head.pitch,.10) and walk.pointer==9 and head.pointer==10,"guard actual right/left independence and identical gain")
 await touch(9,left,false,true);await touch(10,right+Vector2(40,-20),false,true)
 check(walk.pointer==FPS.NONE and head.pointer==FPS.NONE and walk.axis.is_zero_approx(),"guard releases/cancel reset")
 check(board_signature(t.state)==cards,"movement and camera never mutate physical card deal (ignores live night clock)")
 check(t.viewport.audio_listener_enable_3d and walk.step_audio.bus==&"SFX" and walk.FOOT_BANKS.wood==FPS.FOOT_BANKS.wood,"guard spatial foley listener and source bank preserved")
 await _guard_step_output(t,head,walk)

func _guard_step_output(t:Control,head,walk)->void:
 # Isolate all other SFX voices while retaining the actual step listener,
 # original bus, volume and source. Ambience lives on a separate bus.
 for klass in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
  for voice in t.find_children("*",klass,true,false):
   if voice!=walk.step_audio and voice.get("bus")==&"SFX":voice.stop()
 walk.step_audio.stop()
 walk._reset_motion(Vector3(.05,0.,-2.45))
 walk.active=true;walk.suspended=false;head.looking=true;head.peeking=false
 walk._set_outdoor(false)
 head.yaw=PI;head.pitch=0.;head._target();walk.render(.016);head.refresh()
 await wait(.12)
 var bus:=AudioServer.get_bus_index("SFX")
 var effect:=AudioEffectCapture.new();effect.buffer_length=4.
 AudioServer.add_bus_effect(bus,effect)
 effect.clear_buffer()
 var physical_before:int=walk.steps.physical_steps
 var voices_before:int=walk.steps.audible_steps
 var left:=point(t.table_hit,.18,.65)
 await touch(12,left,true);await drag(12,left+Vector2(0,-52),Vector2(0,-52))
 var n:=0.
 var peak:=0.
 for i in 36:
  await physics_frame
  var sample:=drain(effect);n+=sample.x;peak=maxf(peak,sample.y)
 await touch(12,left,false)
 for i in 5:
  await wait(.05)
  var sample:=drain(effect);n+=sample.x;peak=maxf(peak,sample.y)
 print("FPS GUARD_SFX_CAPTURE frames=",n," peak=",peak," physical steps=",walk.steps.physical_steps-physical_before," step voices=",walk.steps.audible_steps-voices_before)
 check(walk.steps.physical_steps>physical_before and walk.steps.audible_steps>voices_before and walk.step_audio.stream in FPS.FOOT_BANKS.wood,"guard keeps actual wood cadence and original recording")
 check(n>0 and peak>.00015,"guard actual SFX mix retains audible spatial output")
 AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
