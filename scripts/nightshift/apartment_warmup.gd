extends Node
## Schedules real draws of the actual apartment World3D under the opaque
## loading screen. Only a tiny shared staging viewport is allocated, never
## another apartment or a copy of the complete set of game resources.
const RenderWarm=preload("res://scripts/systems/scene_render_warmup.gd")
const FPS=preload("res://scripts/systems/first_person_input.gd")
var renderer=RenderWarm.new()
var room:Control
var saved_layout:Dictionary={}
var saved_hour:=18.
var saved_exit:=0.
var restored:=false
var audio_count:=0
var decoded_count:=0

func _fixture_variant(hour:float,lights_on:bool,doors_open:bool,exit_open:bool=false)->void:
 if not is_instance_valid(room) or not is_instance_valid(room.art):return
 var state:=saved_layout.duplicate(true)
 for id in state.get("lights",{}):state.lights[id]=lights_on
 for id in state.get("doors",{}):state.doors[id]=doors_open
 room.art.restore_layout(state)
 room.art.set_time(hour,true)
 room.art.door_pivot.rotation.y=room.art.EXIT_OPEN_ANGLE if exit_open else saved_exit
 restored=false

func _restore()->void:
 if restored or not is_instance_valid(room) or not is_instance_valid(room.art):return
 room.art.restore_layout(saved_layout)
 room.art.set_time(saved_hour,true)
 room.art.door_pivot.rotation.y=saved_exit
 restored=true

func _view(name:String,eye:Vector3,toward:Vector3,enter:Callable=Callable())->Dictionary:
 return {"name":name,"eye":eye,"toward":toward,"enter":enter,"restore":_restore if enter.is_valid() else Callable()}

func _views()->Array[Dictionary]:
 return [
  _view("Спальня и мебель",Vector3(.0,1.56,1.30),Vector3(-.2,1.06,-1.7)),
  _view("Обратный ракурс спальни",Vector3(.25,1.56,-.92),Vector3(-.45,1.2,1.85)),
  _view("Газета и печатные поверхности",Vector3(-1.24,1.56,1.21),Vector3(-1.82,.55,1.34)),
  _view("Прихожая",Vector3(.70,1.56,2.50),Vector3(-.65,1.0,4.90)),
  _view("Кухня",Vector3(2.36,1.56,3.54),Vector3(4.63,1.08,4.71)),
  _view("Дневной двор",Vector3(0,1.65,-1.52),Vector3(0,-.8,-8.),_fixture_variant.bind(12.,true,true,false)),
  _view("Ночной двор и фонари",Vector3(0,1.65,-1.52),Vector3(0,-.8,-8.),_fixture_variant.bind(23.,true,true,false)),
  _view("Ночная кухня без света",Vector3(4.30,1.56,4.64),Vector3(2.4,1.15,2.03),_fixture_variant.bind(23.,false,false,false)),
  _view("Ночная спальня без света",Vector3(.1,1.56,1.25),Vector3(-.4,.95,-1.8),_fixture_variant.bind(23.,false,false,false)),
  _view("Выключатели и входная дверь",Vector3(-.25,1.56,4.67),Vector3(-.9,1.06,5.60),_fixture_variant.bind(saved_hour,true,true,true)),
  {"name":"Первый кадр квартиры","presentation":true}
 ]

func _decode(stream:AudioStream,seen:Dictionary)->void:
 if stream==null or seen.has(stream.get_instance_id()):return
 seen[stream.get_instance_id()]=true
 audio_count+=1
 # Initial codec allocation and a tiny decode into a temporary buffer,
 # not audible playback and no changes to any game AudioStreamPlayer.
 var playback:=stream.instantiate_playback()
 if playback==null:return
 if playback.has_method("mix_audio"):
  playback.start(0.0)
  var samples:Variant=playback.call("mix_audio",1.0,512)
  playback.stop()
  if samples is PackedVector2Array and not samples.is_empty():decoded_count+=1

func _audio()->void:
 var seen:Dictionary={}
 for player in [room.clock_audio,room.room_audio,room.door_voice]:
  _decode(player.stream,seen)
 for clip in room.outdoor_recordings.values():_decode(clip,seen)
 for clip in FPS.FOOT_BANKS.wood:_decode(clip,seen)
 for clip in FPS.FOOT_BANKS.stone:_decode(clip,seen)
 for name in ["door_stream","close_stream","switch_on","switch_off"]:
  _decode(room.art.get(name) as AudioStream,seen)
 room.newspaper_reader_script=load("res://scripts/books/portable_reader.gd") as Script

func run(owner:Control,cover:Control)->Dictionary:
 room=owner
 saved_layout=room.art.snapshot_layout().duplicate(true)
 saved_hour=room.art.current_hour
 saved_exit=room.art.door_pivot.rotation.y
 restored=true
 var views:=_views()
 var graphical:=DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled
 var total:=2+views.size() if graphical else 2
 cover.set_progress(1,total,"Геометрия, материалы и атласы готовы")
 # Show actual completed construction before warming local audio resources.
 if graphical:await get_tree().process_frame
 _audio()
 cover.set_progress(2,total,"Звуки, газета и локальные ресурсы готовы")
 if not graphical:return {"ready":true,"headless":true,"drawn":0,"audio_streams":audio_count,"audio_decodes":decoded_count,"frames":[]}
 renderer.setup(self,room.viewport,room.camera,views.duplicate())
 while not renderer.step():
  if not is_instance_valid(room) or not is_instance_valid(cover):
   renderer.close();return {"ready":false,"cancelled":true}
  if renderer.drawn<views.size():
   cover.set_progress(2+renderer.drawn,total,str(views[renderer.drawn].name))
  await get_tree().process_frame
 _restore()
 var ready:bool=not renderer.timed_out and renderer.drawn==views.size()
 if ready:cover.set_progress(total,total,"Квартира готова")
 return {"ready":ready,"headless":false,"drawn":renderer.drawn,"audio_streams":audio_count,"audio_decodes":decoded_count,"frames":renderer.frames.duplicate(true),"timed_out":renderer.timed_out}

func _exit_tree()->void:
 renderer.close()
 _restore()
