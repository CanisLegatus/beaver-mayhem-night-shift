extends SceneTree
# Production menu -> apartment -> technical watch. Verify existing record
# identity, emitter/pan/attenuation settings and bounded first/repeated use.
const Warm=preload("res://scripts/systems/audio_predecode.gd")
const Pool=preload("res://scripts/systems/positional_one_shots.gd")
var passed:=0
var failed:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
 if ok:passed+=1;print("PASS shared audio: ",label)
 else:failed+=1;printerr("FAIL shared audio: ",label)
func wait_for(pred:Callable,ms:=45000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func tap(button:Control)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=button.get_global_rect().get_center();event.index=0;event.pressed=pressed
  root.push_input(event,true);await process_frame
func run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 var game=load("res://scenes/main.tscn").instantiate()
 root.add_child(game)
 await process_frame
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 await tap(game.menu.find_child("NewShift",true,false))
 if not await wait_for(func():return game.mode=="apartment"):
  check(false,"real apartment opened");quit(1);return
 var room=game.home_room
 var art=room.art
 var report:Dictionary=room.warmup_report
 check(report.audio_decodes==report.audio_streams and report.audio_streams>=29,"all collected apartment recording resources decoded silently")
 var original:Array[int]=[]
 for voice in art.foley.voices:original.append(voice.get_instance_id())
 var initial_nodes:int=art.find_children("*","AudioStreamPlayer3D",true,false).size()
 var id:String=art.switches.keys()[0]
 var start:=Time.get_ticks_usec()
 check(art.toggle_light(id),"first physical light toggle")
 var first:=Time.get_ticks_usec()-start
 var voice:AudioStreamPlayer3D=art.foley.voices[0]
 check(voice.stream==art.switch_off and voice.get_parent()==art and voice.position==art.switches[id].anchor and voice.bus==&"SFX" and voice.volume_db==-26.,"same physical switch recording, gain, anchor and bus")
 start=Time.get_ticks_usec()
 for i in 64:art.toggle_light(id)
 var repeated:=Time.get_ticks_usec()-start
 var after:Array[int]=[]
 for p in art.foley.voices:after.append(p.get_instance_id())
 check(original==after and initial_nodes==art.find_children("*","AudioStreamPlayer3D",true,false).size(),"64 repeated toggles allocate no new positional player nodes")
 var door:String=art.interior_doors.keys()[0]
 var pivot:Node3D=art.interior_doors[door].pivot
 check(art.toggle_interior_door(door,Vector3(100.,1.,100.)),"first door toggle")
 var door_voice:AudioStreamPlayer3D=null
 for v in art.foley.voices:
  if v.get_parent()==pivot and v.stream==art.close_stream:door_voice=v
 check(is_instance_valid(door_voice) and door_voice.position==Vector3.ZERO and door_voice.volume_db==-17.,"door source follows same rotating physical leaf")
 check(initial_nodes==art.find_children("*","AudioStreamPlayer3D",true,false).size(),"door reuses positional player")
 print("APARTMENT_FOLEY_CALL_US first=",first," repeated_mean=",float(repeated)/64.," pool=",original.size())
 game.show_menu();await process_frame
 await tap(game.menu.find_child("TechnicalMenu",true,false))
 await tap(game.menu.find_child("TestDay1",true,false))
 if not await wait_for(func():return game.mode=="shift"):
  check(false,"real guard started");quit(1);return
 var watch=game.table
 var prepared:Dictionary=watch.get_meta("guard_audio_predecode",{})
 check(int(prepared.get("streams",0))>60 and prepared.completed==prepared.streams and prepared.decoded==prepared.streams,"guard cached recordings all decoded prior to control unlock")
 print("GUARD_AUDIO_REPORT ",JSON.stringify(prepared))
 var props=watch.supply.props
 var pool:Array=props.speakers.duplicate()
 var at:=Vector3(.1,.2,.3)
 # Existing delivery call uses its original pool and exterior acoustic bus.
 props._sound("knock",at,-11.)
 var active:AudioStreamPlayer3D=pool[0]
 check(active.stream==props.sound_cache.knock and active.position==at and active.bus==props.outside_audio_bus and active.unit_size==1.5 and active.max_distance==12. and active.volume_db==-11.,"guard delivery cue unchanged")
 for i in 16:props._sound("knock",at,-11.)
 check(props.speakers==pool and pool.size()==3,"bounded guard delivery preserves 3-player reuse")
 check(props.hinge_voices.values().all(func(v):return not pool.has(v)) and props.interaction_voices.values().all(func(v):return not pool.has(v)),"hinge/interaction never stolen by delivery pool")
 var example:Variant=art if is_instance_valid(art) else null
 check(example==null,"apartment voice owners released on exit")
 # The real guard-specific matrix can be exercised without GPU submission.
 # This proves the pass count and restoration, not native shader prewarming.
 if "--audio-matrix" in OS.get_cmdline_user_args():
  for v in pool:v.stop()
  var matrix=load("res://scripts/jobs/guard_shift_warm.gd").new()
  watch.add_child(matrix)
  var passes:Array[Vector2i]=[]
  var arrival:Transform3D=watch.camera.transform
  var seconds:float=watch.night.seconds
  matrix.pass_completed.connect(func(done:int,total:int):passes.append(Vector2i(done,total)))
  matrix.start(watch,true)
  var planned:int=matrix.planned_passes
  check(await wait_for(func():return not watch.has_meta("guard_warming"),120000),"complete guard render-state matrix")
  check(passes.size()==planned and not passes.is_empty() and passes.back()==Vector2i(planned,planned),"exact progress for every specialized pass")
  check(passes.size()==planned and watch.camera.transform.is_equal_approx(arrival) and absf(watch.night.seconds-seconds)<.1,"camera and clock restored after warm matrix")
  print("GUARD_WARM_MATRIX ",passes.size(),"/",planned," (headless state-only)")
 game.saving_allowed=false;game.queue_free();await process_frame
 print("SHARED_AUDIO_WARMUP ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
