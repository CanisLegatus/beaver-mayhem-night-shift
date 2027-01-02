extends Control
## Standalone first-person room: actual 3D geometry, collision-backed walking,
## swipe look, physical door tap / E. Own viewport and sound lifetime.
signal exit_requested()
signal fixtures_changed(state:Dictionary)
signal prologue_changed(state:Dictionary)
var prologue_state:Dictionary={}
var story:Node
var fixture_state:Dictionary={}
# Root sets this before mounting. Standalone previews keep their old lifecycle.
var preparing:=false
var warmup_report:Dictionary={}
var newspaper_reader_script:Script
const PrologueRoom=preload("res://scripts/nightshift/apartment_prologue.gd")
const ApartmentTime=preload("res://scripts/nightshift/apartment_time.gd")
const Art=preload("res://scripts/nightshift/apartment_geometry.gd")
const News=preload("res://scripts/nightshift/newspaper_issue.gd")
const NewspaperModel=preload("res://scripts/nightshift/newspaper_model.gd")
const ContextTargets=preload("res://scripts/systems/context_target_resolver.gd")
const FPS=preload("res://scripts/systems/first_person_input.gd")
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const ENTRANCE_CLIP=preload("res://assets/nightshift/apartment/entrance_open.ogg")
const ENTRANCE_UNLOCK_SECONDS:=.23
const ENTRANCE_SWING_SECONDS:=.54
const ENTRANCE_AIR_FADE_SECONDS:=.12
const SOUND_DIR="res://assets/nightshift/apartment/"
const WALK_SPEED=FPS.WALK_SPEED
const EYE=FPS.EYE_HEIGHT
var day=1
var issue_serial:=1
var newspaper_issue:Dictionary={}
var newspaper_model:Node3D
var newspaper_reader:Control
var newspaper_progress:Dictionary={}
var newspaper_mark:=0
var phase="evening"
var low_quality=false
var viewport:SubViewport
var space:Node3D
var art:Node3D
var body:CharacterBody3D
var camera:Camera3D
var surface:TextureRect
var hud:Control
var reticle:Label
var pad:Control
var action:Button
var action_caption:Label
var controls=FPS.new()
var steps=FPS.Steps.new()
var yaw=0.
var pitch=-.07
var pointer_move:int:
 get:return controls.move_pointer
var pointer_look:int:
 get:return controls.look_pointer
var stick_origin:Vector2:
 get:return controls.move_origin
var stick_axis:Vector2:
 get:return controls.move_axis
var previous_position:=Vector3.ZERO
var current_position:=Vector3.ZERO
var foot_bob:=0.
var input_paused:=false
var elapsed=0.
var start_hour:=18.0
var clock_tick=-1
var step_distance:float:
 get:return steps.pace
var physical_steps:int:
 get:return steps.physical_steps
var step_player:AudioStreamPlayer3D
var clock_audio:AudioStreamPlayer3D
var room_audio:AudioStreamPlayer
var outside_audio:AudioStreamPlayer3D
var kitchen_outside_audio:AudioStreamPlayer3D
var outside_spare:AudioStreamPlayer3D
var kitchen_outside_spare:AudioStreamPlayer3D
var outdoor_recordings:Dictionary={}
var outdoor_key:=""
var outdoor_fade:= -1.0
const OUTDOOR_FADE_SECONDS:=3.0
var exiting=false
var door_tween:Tween
var door_voice:AudioStreamPlayer3D
var entrance_air:AudioStreamPlayer3D
var departure_emitted:=false
var enabled:=true:
 set(value):
  enabled=value
  if not value:reset_input()

func configure(value:int,low:bool=false,time_of_day:String="evening",publication:int=0)->void:
 day=maxi(1,value)
 issue_serial=maxi(1,publication if publication>0 else day)
 var previous_issue:=str(newspaper_issue.get("id",""))
 newspaper_issue=News.issue(day,issue_serial)
 if previous_issue!=str(newspaper_issue.id):newspaper_mark=0
 if is_instance_valid(newspaper_model):newspaper_model.setup(newspaper_issue)
 low_quality=low
 var requested:=time_of_day if time_of_day in ["day","evening","night","dawn"] else "evening"
 start_hour=ApartmentTime.start_hour(requested)
 elapsed=0.;clock_tick=-1
 phase=ApartmentTime.phase(start_hour)
 if is_instance_valid(art):_sync_apartment_time(true)

func _ready()->void:
 if not prologue_state.is_empty():
  start_hour=float(prologue_state.get("clock_hour",9.))
  elapsed=0.;clock_tick=-1;phase=ApartmentTime.phase(start_hour)
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 # Same texture surface and native logical/physical mapping as guard.
 # GUI-local coordinates are already correctly scaled by Godot; no second
 # global _input path and no extra emulated mouse gesture.
 viewport=SubViewport.new()
 viewport.own_world_3d=true
 viewport.audio_listener_enable_3d=true
 viewport.msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_2X
 viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED if preparing else SubViewport.UPDATE_WHEN_VISIBLE
 add_child(viewport)
 surface=SceneResolution.texture_surface(self,viewport)
 surface.name="ApartmentInputSurface"
 surface.mouse_filter=Control.MOUSE_FILTER_STOP
 surface.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 surface.gui_input.connect(_surface_input)
 space=Node3D.new();viewport.add_child(space)
 art=Art.new();art.name="SovietBedroom";space.add_child(art);art.setup(low_quality,phase)
 art.restore_layout(fixture_state)
 # The fresh folded issue lies on top of the existing bedside book stack,
 # leaving the PC desk, walking aisle, mug and all furniture untouched.
 newspaper_model=NewspaperModel.new();newspaper_model.name="DailyNewspaper"
 space.add_child(newspaper_model)
 newspaper_model.position=Vector3(-1.82,.544,1.34);newspaper_model.rotation.y=-.09
 if newspaper_issue.is_empty():newspaper_issue=News.issue(day,issue_serial)
 newspaper_model.setup(newspaper_issue)
 body=CharacterBody3D.new()
 body.name="ApartmentWalker"
 body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
 body.collision_layer=0
 body.collision_mask=Art.LAYER
 space.add_child(body)
 body.position=Vector3(.00,0.,1.33)
 var shape=CollisionShape3D.new()
 var capsule=CapsuleShape3D.new()
 capsule.radius=.16;capsule.height=1.36
 shape.shape=capsule;shape.position.y=.79
 body.add_child(shape)
 art.physical_walker=body
 camera=Camera3D.new();camera.fov=FPS.WALK_FOV
 camera.near=.04;camera.far=30.
 space.add_child(camera);camera.make_current()
 _apply_look()
 step_player=FPS.make_step_player(body)
 steps.rng.seed=hash([day,"apartment-walk-foley"])
 _setup_sound()
 _sync_apartment_time(true)
 hud=Control.new()
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 pad=FPS.make_stick(hud)
 reticle=FPS.make_reticle(hud)
 action=FPS.make_context_button(hud,func():interact())
 action.name="ApartmentContext"
 action_caption=FPS.make_context_caption(hud)
 action_caption.text="Выйти на смену"
 action.text=action_caption.text;action.tooltip_text=action.text
 story=PrologueRoom.new();add_child(story);story.setup(self)
 if preparing:enabled=false
 _fit_hud()
 resized.connect(_fit_hud)
 surface.resized.connect(_fit_hud)

## Complete only after the actual arrival viewport draw. No audio or game
## clock was started during construction and warmup.
func complete_warmup(report:Dictionary)->void:
 warmup_report=report.duplicate(true)
 if not preparing:return
 preparing=false
 viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 elapsed=0.;clock_tick=-1
 _sync_apartment_time(true)
 for player in [clock_audio,room_audio,outside_audio,kitchen_outside_audio]:
  if is_instance_valid(player) and player.stream!=null and not player.playing:player.play()
 reset_input()
 enabled=true
 _refresh_context()

func _recording(path:String,looped:bool)->AudioStream:
 if not ResourceLoader.exists(path):return null
 var stream:AudioStream=load(path)
 if stream is AudioStreamOggVorbis:
  stream=stream.duplicate()
  stream.loop=looped
 return stream

func _setup_sound()->void:
 clock_audio=AudioStreamPlayer3D.new()
 clock_audio.name="RecordingClock"
 clock_audio.position=Vector3(-1.46,1.86,-1.80)
 clock_audio.bus=&"SFX";clock_audio.volume_db=-25.;clock_audio.unit_size=1.4
 clock_audio.max_distance=5.;space.add_child(clock_audio)
 clock_audio.stream=_recording(SOUND_DIR+"clock.ogg",true)
 if clock_audio.stream!=null and not preparing:clock_audio.play()
 room_audio=AudioStreamPlayer.new();room_audio.name="RecordedRoomTone"
 room_audio.bus=&"SFX";room_audio.volume_db=-30.;add_child(room_audio)
 room_audio.stream=_recording(SOUND_DIR+"room.ogg",true)
 if room_audio.stream!=null and not preparing:room_audio.play()
 # Both banks are prepared at entry: no node creation or disk load when
 # the phase changes. Outgoing voices keep playing during the crossfade.
 for key in ["dawn","evening","night"]:
  outdoor_recordings[key]=_recording("res://assets/audio/jobs/guard/"+key+".ogg",true)
 outside_audio=_window_voice("RecordedCourtyard",Vector3(0,1.55,-1.80),6.,-25.)
 outside_spare=_window_voice("RecordedCourtyardSpare",Vector3(0,1.55,-1.80),6.,-80.)
 kitchen_outside_audio=_window_voice("KitchenCourtyardRecording",Vector3(3.82,1.55,2.1),4.2,-28.)
 kitchen_outside_spare=_window_voice("KitchenCourtyardSpare",Vector3(3.82,1.55,2.1),4.2,-80.)
 # Prepared while the apartment loads: no stream/node creation on the tap.
 door_voice=_window_voice("EntranceHeavyDoorFoley",Art.DOOR_CENTER,4.5,-3.5)
 door_voice.stream=ENTRANCE_CLIP
 door_voice.unit_size=1.4;door_voice.max_db=-1.5
 entrance_air=_window_voice("EntranceAcousticLeak",Art.DOOR_CENTER+Vector3(0.,0.,.58),3.2,-80.)
 entrance_air.unit_size=.85;entrance_air.max_db=-3.
 entrance_air.attenuation_filter_cutoff_hz=2600.
 entrance_air.attenuation_filter_db=-15.
 _outside()

func _window_voice(label:String,at:Vector3,reach:float,db:float)->AudioStreamPlayer3D:
 var player=AudioStreamPlayer3D.new()
 player.name=label;player.bus=&"SFX";player.volume_db=db
 player.unit_size=1.4;player.max_distance=reach;player.position=at
 space.add_child(player)
 return player

func _outside()->void:
 var key:=ApartmentTime.recording(_clock_hour())
 if key==outdoor_key or not is_instance_valid(outside_audio):return
 var clip:=outdoor_recordings.get(key) as AudioStream
 if clip==null:return
 if outdoor_key.is_empty():
  outdoor_key=key
  outside_audio.stream=clip;kitchen_outside_audio.stream=clip
  if not preparing:outside_audio.play();kitchen_outside_audio.play()
  return
 outdoor_key=key
 outside_spare.stop();kitchen_outside_spare.stop()
 var old:=outside_audio;outside_audio=outside_spare;outside_spare=old
 old=kitchen_outside_audio;kitchen_outside_audio=kitchen_outside_spare;kitchen_outside_spare=old
 outside_audio.stream=clip;kitchen_outside_audio.stream=clip
 outside_audio.volume_db=-80.;kitchen_outside_audio.volume_db=-80.
 outside_audio.play();kitchen_outside_audio.play()
 outdoor_fade=0.

func _fade_outside(dt:float)->void:
 if outdoor_fade<0.:return
 outdoor_fade=minf(OUTDOOR_FADE_SECONDS,outdoor_fade+dt)
 var t:=outdoor_fade/OUTDOOR_FADE_SECONDS
 var incoming:=sin(t*PI*.5)
 var outgoing:=cos(t*PI*.5)
 outside_audio.volume_db=-25.+linear_to_db(maxf(incoming,.001))
 kitchen_outside_audio.volume_db=-28.+linear_to_db(maxf(incoming,.001))
 outside_spare.volume_db=-25.+linear_to_db(maxf(outgoing,.001))
 kitchen_outside_spare.volume_db=-28.+linear_to_db(maxf(outgoing,.001))
 if t>=1.:
  outside_spare.stop();kitchen_outside_spare.stop()
  outdoor_fade=-1.

func _clock_hour()->float:
 return ApartmentTime.hour(start_hour,elapsed)

func _sync_apartment_time(force:bool=false)->void:
 if not is_instance_valid(art):return
 var hour:=_clock_hour()
 phase=ApartmentTime.phase(hour)
 art.update_clock(hour,hour*3600.)
 # Clock hands update during ordinary simulation. Lighting/sky updates are
 # sampled once per real second and skipped entirely on held palettes.
 if force or int(elapsed)!=clock_tick:
  clock_tick=int(elapsed)
  art.set_time(hour,force)
  _outside()

func _physics_process(dt:float)->void:
 if not is_instance_valid(body) or preparing:return
 if not enabled or exiting or input_paused:
  previous_position=current_position
  if has_open_newspaper() and not input_paused and not exiting:_advance_clock(dt)
  return
 if is_instance_valid(story) and story.blocks_walk():
  previous_position=current_position
  if story.pose_mode not in ["initial_wake","sleep","morning_wake"]:_advance_clock(dt)
  return
 previous_position=body.position
 var axis:Vector2=controls.movement_axis()
 body.velocity=FPS.horizontal_move(axis,yaw)*WALK_SPEED
 if not axis.is_zero_approx():body.move_and_slide()
 current_position=body.position
 var distance:=Vector2(previous_position.x-current_position.x,previous_position.z-current_position.z).length()
 if steps.advance(distance):
  steps.play_recorded(step_player,FPS.FOOT_BANKS.stone if body.position.z>4.05 or (body.position.z>2.03 and body.position.x>1.68) else FPS.FOOT_BANKS.wood,not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")))
 _advance_clock(dt)

func _advance_clock(dt:float)->void:
 if preparing or get_tree().paused or input_paused or exiting:return
 elapsed+=maxf(0.,dt)
 _fade_outside(dt)
 _sync_apartment_time()

func _process(dt:float)->void:
 if not is_instance_valid(camera) or not is_instance_valid(body):return
 if is_instance_valid(story):
  story.tick(dt)
  if story.camera_owned():_refresh_context();return
 if not body.position.is_equal_approx(current_position):
  # Explicit scene anchor placement (arrival, or test/interaction focus)
  # starts a fresh adjacent interpolation pair, never a camera teleport lag.
  previous_position=body.position;current_position=body.position
 var eye:=FPS.render_eye(previous_position,current_position,steps.total_distance,foot_bob,dt)
 foot_bob=eye.w
 var target:=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),Vector3(eye.x,eye.y,eye.z))
 if not camera.transform.is_equal_approx(target):camera.transform=target
 _refresh_context()

func _apply_look()->void:
 body.rotation.y=yaw
 previous_position=body.position
 current_position=body.position
 camera.transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),body.position+Vector3.UP*(EYE+foot_bob))

func _look(delta:Vector2)->void:
 var angles:=FPS.angles_after_drag(yaw,pitch,delta)
 yaw=angles.x;pitch=angles.y
 body.rotation.y=yaw
 camera.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func _surface_input(event:InputEvent)->void:
 if not is_instance_valid(camera) or exiting or not enabled or input_paused:return
 if is_instance_valid(story) and story.camera_owned():
  # The same FPS pointer ownership distinguishes a deliberate tap from a
  # swipe to turn on the pillow or manipulate the terminal.
  var consumed:=false
  if story.is_computer_open():consumed=controls.look_input(event,false,Callable(),Callable(),_computer_tap)
  elif story.in_bed and story.pose_mode.is_empty():consumed=controls.look_input(event,true,Callable(),story.bed_look,Callable())
  else:consumed=true
  if consumed:surface.accept_event()
  _refresh_context();return
 var consumed:bool=controls.move_input(event,surface.size.x,true)
 controls.sync_stick(pad,surface.position)
 if not consumed:
  consumed=controls.look_input(event,true,Callable(),_look,_door_tap)
 if consumed:surface.accept_event()
 _refresh_context()

func _door_tap(at:Vector2)->void:
 # Shared world interaction: a direct tap and the contextual radial button
 # both use the same physical ray/target resolver.
 if exiting or not enabled:return
 match _context_target(at):
  "newspaper":_open_newspaper()
  "door":_leave()
  var target:_interact_local(target)

func _unhandled_key_input(event:InputEvent)->void:
 if not is_instance_valid(camera) or exiting or not enabled or input_paused:return
 if event is InputEventKey and event.pressed and not event.echo:
  if is_instance_valid(story) and story.computer_key(event.keycode):get_viewport().set_input_as_handled();return
  if event.keycode==KEY_E and interact():get_viewport().set_input_as_handled()

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  input_paused=true
  reset_input()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  input_paused=false

## The root pause HUD and future physical games use this same capture API.
func set_input_enabled(value:bool)->void:
 enabled=value
 _refresh_context()

func reset_input()->void:
 if is_instance_valid(newspaper_reader):newspaper_reader.cancel_gesture()
 controls.reset_all()
 controls.sync_stick(pad,Vector2.ZERO)
 if is_instance_valid(body):body.velocity=Vector3.ZERO
 if is_instance_valid(step_player):step_player.stop()

func _fit_hud()->void:
 if not is_instance_valid(surface) or not is_instance_valid(reticle):return
 FPS.position_reticle(reticle,surface.get_rect())
 FPS.place_context(action,action_caption,surface.get_rect())
 _refresh_context()

func _refresh_context()->void:
 if not is_instance_valid(action) or not is_instance_valid(surface):return
 var target:=_context_target(surface.size*.5) if enabled and not exiting and not input_paused else ""
 var available:=not target.is_empty()
 if action.visible!=available:action.visible=available
 if action_caption.visible!=available:action_caption.visible=available
 if available:
  var caption:="Читать газету" if target=="newspaper" else "Выйти на смену"
  if target=="bed":caption="Лечь спать"
  if target=="stand":caption="Встать"
  if target=="computer":caption="Компьютер"
  if target=="home_phone":caption="Ответить"
  if target=="door" and is_instance_valid(story) and not story.can_leave():caption="Выйти из квартиры"
  if target.begins_with("door:"):caption="Закрыть дверь" if art.door_is_open(target.trim_prefix("door:")) else "Открыть дверь"
  if target.begins_with("light:"):caption="Выключить свет" if art.light_is_on(target.trim_prefix("light:")) else "Включить свет"
  if action.text!=caption:action.text=caption;action.tooltip_text=caption;action_caption.text=caption
 var show_reticle:bool=enabled and not exiting and not input_paused and (not is_instance_valid(story) or not story.camera_owned())
 if reticle.visible!=show_reticle:reticle.visible=show_reticle

func _viewport_point(screen:Vector2)->Vector2:
 return screen*Vector2(viewport.size)/Vector2(maxf(surface.size.x,1.),maxf(surface.size.y,1.))

func _newspaper_hit(screen:Vector2)->bool:
 return _physical_context_target(screen,"newspaper")=="newspaper"

func _context_target(screen:Vector2)->String:
 if is_instance_valid(story) and story.camera_owned():
  return "stand" if story.in_bed and story.controls_available() else ""
 return _physical_context_target(screen)

func _physical_context_target(screen:Vector2,only:="")->String:
 if not is_instance_valid(camera) or not is_instance_valid(body):return ""
 var p:=_viewport_point(screen)
 var origin:=camera.project_ray_origin(p)
 var ray:=camera.project_ray_normal(p)
 var blocker:=ContextTargets.blocker_depth(camera,origin,ray,Art.LAYER,2.)
 var rows:Dictionary={}
 if only.is_empty() and is_instance_valid(story):rows.merge(story.candidate_rows())
 if only in ["","newspaper"] and is_instance_valid(newspaper_model) and newspaper_model.is_visible_in_tree() and not has_open_newspaper():
  var paper:Vector3=newspaper_model.global_position
  if Vector2(body.position.x-paper.x,body.position.z-paper.z).length()<=1.55:rows["newspaper"]=[paper,.16]
 if only in ["","door"] and is_instance_valid(art.door_pivot):
  var entry:=ContextTargets.box(art.door_pivot.global_transform,AABB(Vector3(-.03,.0,-.17),Vector3(.92,2.14,.29)),.055)
  var near:=ContextTargets.closest(entry,body.global_position)-body.global_position
  if Vector2(near.x,near.z).length()<=1.75:rows["door"]=[art.door_pivot.global_position,.5]
 if only in ["","local"]:
  for id:String in art.switches:
   rows["light:"+id]=[art.switches[id].anchor,.115]
  for id:String in art.interior_doors:
   var info:Dictionary=art.interior_doors[id]
   var leaf:=ContextTargets.box(info.pivot.global_transform,AABB(Vector3(-.015,.0,-.15),Vector3(float(info.width)+.03,2.095,.30)),.05)
   var near:=ContextTargets.closest(leaf,body.global_position)-body.global_position
   if Vector2(near.x,near.z).length()<=1.75:rows["door:"+id]=[info.pivot.global_position,.45]
 return ContextTargets.choose_physical(rows,origin,ray,1.85,blocker,_context_shapes,Callable(),func(key:String)->bool:return key.begins_with("light:"))

func _context_shapes(key:String)->Array:
 if key in ["computer","bed","home_phone"] and is_instance_valid(story):return story.shapes(key)
 if key=="newspaper":
  return [ContextTargets.box(newspaper_model.global_transform,AABB(Vector3(-.147,-.008,-.2025),Vector3(.294,.03,.405)),.025)]
 if key=="door":
  return [ContextTargets.box(art.door_pivot.global_transform,AABB(Vector3(-.03,.0,-.17),Vector3(.92,2.14,.29)),.055)]
 if key.begins_with("door:"):
  var row:Dictionary=art.interior_doors[key.trim_prefix("door:")]
  return [ContextTargets.box(row.pivot.global_transform,AABB(Vector3(-.015,.0,-.15),Vector3(float(row.width)+.03,2.095,.30)),.05)]
 # Explicit switch plate tolerance; the real wall still blocks the ray.
 return []

func has_open_newspaper()->bool:
 return is_instance_valid(newspaper_reader)

func _open_newspaper()->bool:
 if has_open_newspaper() or exiting or newspaper_issue.is_empty():return false
 var reader_script:=newspaper_reader_script if newspaper_reader_script!=null else load("res://scripts/books/portable_reader.gd") as Script
 if reader_script==null:return false
 var host:=get_parent()
 var progress:Dictionary=newspaper_progress.duplicate(true)
 if is_instance_valid(host) and host.has_method("book_reading"):
  progress=host.book_reading()
 var item:=str(newspaper_issue.id)
 var record:Dictionary=progress.get("books",{}).get(item,{})
 var start_page:=int(record.get("page",newspaper_mark))
 newspaper_reader=reader_script.new()
 newspaper_reader.name="DailyNewspaperReader"
 newspaper_reader.z_index=120
 if is_instance_valid(host) and host.has_method("guard_audio_available"):
  var local_sound=host.get("sound")
  if is_instance_valid(local_sound):newspaper_reader.effects_muted=bool(local_sound.get("muted"))
 newspaper_reader.setup(item,str(newspaper_issue.title),newspaper_issue.pages,start_page,progress,newspaper_issue.style)
 newspaper_reader.progress_changed.connect(_newspaper_progress_changed)
 newspaper_reader.closed.connect(_newspaper_closed)
 set_input_enabled(false)
 newspaper_model.hide()
 add_child(newspaper_reader)
 return true

func _newspaper_progress_changed(progress:Dictionary)->void:
 newspaper_progress=progress.duplicate(true)
 var record:Dictionary=progress.get("books",{}).get(str(newspaper_issue.id),{})
 newspaper_mark=maxi(0,int(record.get("page",newspaper_mark)))
 var host:=get_parent()
 if is_instance_valid(host) and host.has_method("book_write_reading"):host.book_write_reading(progress)

func close_newspaper()->void:
 if has_open_newspaper():newspaper_reader.close_reader()

func _newspaper_closed(page:int)->void:
 newspaper_mark=maxi(0,page)
 var closing:=newspaper_reader
 newspaper_reader=null
 if is_instance_valid(closing):
  remove_child(closing);closing.queue_free()
 if is_instance_valid(newspaper_model):newspaper_model.show()
 set_input_enabled(true)
 var host:=get_parent()
 if is_instance_valid(host) and host.has_method("save_local"):host.save_local()

func _door_hit(screen:Vector2)->bool:
 return _physical_context_target(screen,"door")=="door"

func _local_target(screen:Vector2)->String:
 return _physical_context_target(screen,"local")

func _interact_local(target:String)->bool:
 if is_instance_valid(story):
  match target:
   "computer":return _open_computer()
   "bed":return _sleep_in_bed()
   "stand":return _get_up()
   "home_phone":return _answer_home_phone()
 if target.begins_with("door:"):
  var changed:bool=art.toggle_interior_door(target.trim_prefix("door:"),body.position)
  if changed:
   fixture_state=art.snapshot_layout();fixtures_changed.emit(fixture_state)
  _refresh_context()
  return changed
 if target.begins_with("light:"):
  var changed:bool=art.toggle_light(target.trim_prefix("light:"))
  if changed:
   fixture_state=art.snapshot_layout();fixtures_changed.emit(fixture_state)
  _refresh_context()
  return changed
 return false

## Called by E, the shared radial action and integration tests.
func interact()->bool:
 if exiting or not enabled or input_paused:return false
 match _context_target(surface.size*.5):
  "newspaper":return _open_newspaper()
  "door":_leave();return true
  var target:return _interact_local(target)
 return false

func _entrance_aperture(amount:float)->void:
 # Small open crack, not the loudness of a fully open exterior door.
 if not is_instance_valid(entrance_air):return
 entrance_air.volume_db=-34.+linear_to_db(maxf(clampf(amount,0.,1.),.001))

func _leave()->void:
 if exiting:return
 if is_instance_valid(story) and not story.can_leave():story.locked_door();return
 exiting=true
 reset_input()
 _refresh_context()
 # Recorded lock/handle transient starts before the heavy leaf moves.
 door_voice.play()
 var clip:=outdoor_recordings.get(outdoor_key) as AudioStream
 if clip!=null:
  entrance_air.stream=clip
  _entrance_aperture(0.)
  entrance_air.play()
 door_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 door_tween.tween_interval(ENTRANCE_UNLOCK_SECONDS)
 door_tween.tween_property(art.door_pivot,"rotation:y",Art.EXIT_OPEN_ANGLE,ENTRANCE_SWING_SECONDS)
 door_tween.parallel().tween_method(_entrance_aperture,0.,1.,ENTRANCE_SWING_SECONDS)
 # Hold the actual 17-degree gap through the recorded grind and its tail.
 var hold:=maxf(.12,ENTRANCE_CLIP.get_length()-ENTRANCE_UNLOCK_SECONDS-ENTRANCE_SWING_SECONDS-ENTRANCE_AIR_FADE_SECONDS+.08)
 door_tween.tween_interval(hold)
 door_tween.tween_method(_entrance_aperture,1.,0.,ENTRANCE_AIR_FADE_SECONDS)
 door_tween.tween_callback(_finish_departure_with_audio)

func _finish_departure_with_audio()->void:
 if is_instance_valid(entrance_air):entrance_air.stop()
 # Audio can run on a different clock than rendering (especially slow
 # frames or fixed-FPS tests). The recording must actually finish.
 if is_instance_valid(door_voice) and door_voice.playing:
  if not door_voice.finished.is_connected(_commit_departure):
   door_voice.finished.connect(_commit_departure,CONNECT_ONE_SHOT)
 else:_commit_departure()

func _commit_departure()->void:
 if departure_emitted:return
 departure_emitted=true
 exit_requested.emit()

# Physical apartment story adapter entry points. Tests exercise the same ray
# resolver and input path as the normal shared action button and PC E key.
func has_open_computer()->bool:return is_instance_valid(story) and story.is_computer_open()
func close_computer()->void:
 if is_instance_valid(story):story.close_computer()
func _open_computer()->bool:return is_instance_valid(story) and story.open_computer()
func _computer_tap(at:Vector2)->void:
 if is_instance_valid(story):story.computer_tap(at)
func _answer_home_phone()->bool:return is_instance_valid(story) and story.answer_phone()
func _get_up()->bool:return is_instance_valid(story) and story.get_up()
func _sleep_in_bed()->bool:return is_instance_valid(story) and story.sleep_in_bed()
