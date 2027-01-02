extends SceneTree
const Art=preload("res://scripts/nightshift/apartment_geometry.gd")
var g
var room
var checks:=0
var failed:=0
var exits:=0
var ended:=false
var entry_audio_done:=false
var started_ms:=0
var elapsed_ms:=0
var captured:=PackedVector2Array()
var capture:AudioEffectCapture
var bus:=0
var effect_index:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 print("APT_DOOR_AUDIO ","PASS " if ok else "FAIL ",msg)
 if not ok:failed+=1
func frames(n:=3)->void:
 for i in n:await physics_frame
 await process_frame
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false;root.add_child(g);await frames()
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 var start:Button=g.menu.find_child("NewShift",true,false)
 if not is_instance_valid(start):ck(false,"actual NewShift");quit(1);return
 var p:=start.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new()
  t.index=7;t.position=p;t.pressed=pressed
  root.push_input(t,true);await process_frame
 await frames(4)
 ck(g.mode=="apartment","actual menu enters physical apartment")
 if g.mode!="apartment":quit(1);return
 room=g.home_room
 room.body.position=Vector3(-.40,0.,4.63)
 var target:=Vector3(-.52,1.40,5.46)
 var d:Vector3=target-(room.body.position+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length());room._apply_look()
 await frames()
 ck(room.door_voice.stream!=null and not room.door_voice.playing and room.door_voice.stream.get_length()>1.3,"recorded door preloaded but silent prior to interaction")
 ck(room.door_voice.bus==&"SFX" and room.entrance_air.bus==&"SFX" and room.door_voice.max_distance==4.5,"spatial SFX and near-door reach")
 bus=AudioServer.get_bus_index("SFX")
 capture=AudioEffectCapture.new();capture.buffer_length=4.0
 effect_index=AudioServer.get_bus_effect_count(bus)
 AudioServer.add_bus_effect(bus,capture)
 await create_timer(.15).timeout
 if capture.get_frames_available()>0:capture.get_buffer(capture.get_frames_available())
 room.door_voice.finished.connect(func():entry_audio_done=true)
 room.exit_requested.connect(func():
  exits+=1;ended=true;elapsed_ms=Time.get_ticks_msec()-started_ms
  captured=capture.get_buffer(capture.get_frames_available())
 )
 started_ms=Time.get_ticks_msec()
 ck(room._context_target(room.surface.size*.5)=="door" and room.interact(),"real physical entrance interaction")
 ck(room.door_voice.playing and absf(room.art.door_pivot.rotation.y)<.001 and room.entrance_air.playing,"lock cue starts before hinge")
 ck(not room.interact() and exits==0,"repeat interaction is blocked")
 await create_timer(.13).timeout
 ck(absf(room.art.door_pivot.rotation.y)<.005 and room.entrance_air.volume_db<-65.,"lock stage remains closed and acoustic leak silent")
 await create_timer(.39).timeout
 ck(room.art.door_pivot.rotation.y<-.01 and room.art.door_pivot.rotation.y>Art.EXIT_OPEN_ANGLE and room.entrance_air.volume_db>-65.,"hinge moves in sync with recording and crack grows subtle outdoor sound")
 await create_timer(.31).timeout
 ck(absf(room.art.door_pivot.rotation.y-Art.EXIT_OPEN_ANGLE)<.02 and exits==0 and room.door_voice.playing,"17-degree hold retains recording tail")
 var deadline:=Time.get_ticks_msec()+60000
 while not ended and Time.get_ticks_msec()<deadline:await process_frame
 ck(ended and exits==1 and entry_audio_done and elapsed_ms>=1300,"real recording finishes before single exit")
 print("APT_DOOR_AUDIO elapsed_ms=",elapsed_ms," captured_frames=",captured.size())
 var peak:=0.;var energy:=0.
 for sample in captured:
  peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
  energy+=sample.length_squared()*.5
 var rms:=sqrt(energy/maxi(1,captured.size()))
 ck(captured.size()>AudioServer.get_mix_rate() and peak>.035 and peak<1.,"actual non-clipped spatial SFX capture")
 print("APT_DOOR_AUDIO peak=",peak," rms=",rms)
 var dest:=OS.get_environment("NIGHTSHIFT_DOOR_AUDIO_CAPTURE")
 if not dest.is_empty() and not captured.is_empty():
  var wav=AudioStreamWAV.new()
  wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=AudioServer.get_mix_rate();wav.stereo=true
  var bytes=PackedByteArray();bytes.resize(captured.size()*4)
  for i in captured.size():
   bytes.encode_s16(i*4,int(clampf(captured[i].x,-.999,.999)*32767.))
   bytes.encode_s16(i*4+2,int(clampf(captured[i].y,-.999,.999)*32767.))
  wav.data=bytes
  ck(wav.save_to_wav(dest)==OK,"actual gameplay SFX WAV saved")
 AudioServer.remove_bus_effect(bus,effect_index)
 print("APT_DOOR_AUDIO ","OK" if failed==0 else "FAIL"," ",checks-failed,"/",checks)
 g.queue_free();await process_frame
 quit(failed)

