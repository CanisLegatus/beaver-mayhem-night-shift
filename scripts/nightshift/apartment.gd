extends Control
## Standalone first-person room: actual 3D geometry, collision-backed walking,
## swipe look, physical door tap / E. Own viewport and sound lifetime.
signal exit_requested()
const Art=preload("res://scripts/nightshift/apartment_geometry.gd")
const FOOT=[
 preload("res://assets/audio/jobs/guard/foley/step_wood_1.ogg"),
 preload("res://assets/audio/jobs/guard/foley/step_wood_2.ogg"),
 preload("res://assets/audio/jobs/guard/foley/step_wood_3.ogg"),
 preload("res://assets/audio/jobs/guard/foley/step_wood_4.ogg")]
const DOOR=preload("res://assets/audio/jobs/guard/foley/front_open.ogg")
const SOUND_DIR="res://assets/nightshift/apartment/"
const WALK_SPEED=1.85
const EYE=1.55
var day=1
var phase="evening"
var low_quality=false
var viewport:SubViewport
var space:Node3D
var art:Node3D
var body:CharacterBody3D
var camera:Camera3D
var hud:Control
var yaw=0.
var pitch=-.07
var pointer_move=-1
var pointer_look=-1
var stick_origin=Vector2.ZERO
var stick_axis=Vector2.ZERO
var look_origin=Vector2.ZERO
var look_drift=0.
var mouse_look=false
var mouse_origin=Vector2.ZERO
var mouse_drift=0.
var elapsed=0.
var clock_tick=-1
var step_distance=0.
var step_serial=0
var step_player:AudioStreamPlayer3D
var clock_audio:AudioStreamPlayer3D
var room_audio:AudioStreamPlayer
var outside_audio:AudioStreamPlayer3D
var exiting=false
var door_tween:Tween
var enabled=true

func configure(value:int,low:bool=false,time_of_day:String="evening")->void:
 day=maxi(1,value)
 low_quality=low
 phase=time_of_day if time_of_day in ["day","evening","night","dawn"] else "evening"
 if is_instance_valid(art):
  art.set_phase(phase)
  if is_instance_valid(outside_audio):_outside()

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 var holder=SubViewportContainer.new()
 holder.stretch=true
 holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(holder)
 holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 viewport=SubViewport.new()
 viewport.own_world_3d=true
 viewport.msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_2X
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 holder.add_child(viewport)
 space=Node3D.new();viewport.add_child(space)
 art=Art.new();art.name="SovietBedroom";space.add_child(art);art.setup(low_quality,phase)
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
 camera=Camera3D.new();camera.position.y=EYE;camera.fov=61.
 camera.near=.04;camera.far=30.
 body.add_child(camera);camera.make_current()
 _apply_look()
 step_player=AudioStreamPlayer3D.new();step_player.bus=&"SFX";step_player.volume_db=-20.
 step_player.unit_size=1.2;body.add_child(step_player)
 _setup_sound()
 hud=Control.new()
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(hud);hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hud.draw.connect(_draw_hud)
 hud.queue_redraw()
 resized.connect(func():hud.queue_redraw())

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
 if clock_audio.stream!=null:clock_audio.play()
 room_audio=AudioStreamPlayer.new();room_audio.name="RecordedRoomTone"
 room_audio.bus=&"SFX";room_audio.volume_db=-30.;add_child(room_audio)
 room_audio.stream=_recording(SOUND_DIR+"room.ogg",true)
 if room_audio.stream!=null:room_audio.play()
 outside_audio=AudioStreamPlayer3D.new();outside_audio.name="RecordedCourtyard"
 outside_audio.bus=&"SFX";outside_audio.volume_db=-25.
 outside_audio.unit_size=1.4;outside_audio.max_distance=6.
 outside_audio.position=Vector3(0,1.55,-1.80);space.add_child(outside_audio)
 _outside()

func _outside()->void:
 var filename="evening.ogg"
 if phase=="night":filename="night.ogg"
 elif phase in ["dawn","day"]:filename="dawn.ogg"
 outside_audio.stream=_recording("res://assets/audio/jobs/guard/"+filename,true)
 if outside_audio.stream!=null:outside_audio.play()

func _clock_hour()->float:
 var start=18.0
 match phase:
  "dawn":start=6.0
  "day":start=12.0
  "night":start=1.0
 return start+elapsed/3600.

func _physics_process(dt:float)->void:
 if not is_instance_valid(body):return
 if not enabled or exiting:return
 var axis=stick_axis
 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):axis.y-=1.
 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):axis.y+=1.
 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):axis.x-=1.
 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):axis.x+=1.
 if axis.length()>1.:axis=axis.normalized()
 var movement=body.basis*Vector3(axis.x,0,axis.y)
 body.velocity=movement*WALK_SPEED
 var prev=body.position
 body.move_and_slide()
 var distance=body.position.distance_to(prev)
 step_distance+=distance
 if step_distance>=.80:
  step_distance=fmod(step_distance,.80)
  step_player.stream=FOOT[step_serial%FOOT.size()]
  step_serial+=1
  step_player.play()
 # A few millimetres of gentle stride bob, never changes collision height.
 var target=EYE+.010*sin(step_distance*TAU/.8) if distance>.001 else EYE
 camera.position.y=lerpf(camera.position.y,target,minf(dt*12.,1.))
 elapsed+=dt
 if int(elapsed)!=clock_tick:
  clock_tick=int(elapsed)
  art.update_clock(_clock_hour(),elapsed)
 hud.queue_redraw()

func _apply_look()->void:
 body.rotation.y=yaw
 camera.rotation.x=pitch

func _look(delta:Vector2)->void:
 var sens=2.25/maxf(340.,size.y)
 yaw-=delta.x*sens
 pitch=clampf(pitch-delta.y*sens,-1.15,1.05)
 _apply_look()

func _local_point(p:Vector2)->Vector2:
 return get_global_transform_with_canvas().affine_inverse()*p

func _input(event:InputEvent)->void:
 if not is_instance_valid(camera) or exiting or not enabled:return
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:
  interact()
  return
 if event is InputEventScreenTouch:
  var p=_local_point(event.position)
  if event.pressed:
   if p.x<size.x*.42 and p.y>size.y*.48 and pointer_move==-1:
    pointer_move=event.index;stick_origin=p;stick_axis=Vector2.ZERO
   elif pointer_look==-1:
    pointer_look=event.index;look_origin=p;look_drift=0.
  else:
   if event.index==pointer_move:pointer_move=-1;stick_axis=Vector2.ZERO
   elif event.index==pointer_look:
    pointer_look=-1
    if look_drift<9. and _door_hit(p):_leave()
  hud.queue_redraw()
  get_viewport().set_input_as_handled()
 elif event is InputEventScreenDrag:
  if event.index==pointer_move:
   stick_axis=(_local_point(event.position)-stick_origin)/maxf(43.,size.y*.105)
   if stick_axis.length()>1.:stick_axis=stick_axis.normalized()
  elif event.index==pointer_look:
   look_drift+=event.relative.length()
   _look(event.relative)
  get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
  var p=_local_point(event.position)
  if event.pressed:
   mouse_look=true;mouse_origin=p;mouse_drift=0.
  elif mouse_look:
   mouse_look=false
   if event.button_index==MOUSE_BUTTON_LEFT and mouse_drift<8. and _door_hit(p):_leave()
 elif event is InputEventMouseMotion and mouse_look:
  mouse_drift+=event.relative.length()
  _look(event.relative)

func _door_hit(screen:Vector2)->bool:
 if not is_instance_valid(camera) or not is_instance_valid(body):return false
 if body.position.distance_to(Vector3(Art.DOOR_CENTER.x,0,Art.DOOR_CENTER.z))>1.75:return false
 # The door is a real opening and this plane is its front interaction face.
 var p=screen*Vector2(viewport.size)/Vector2(maxf(size.x,1.),maxf(size.y,1.))
 var origin=camera.project_ray_origin(p)
 var ray=camera.project_ray_normal(p)
 if ray.z<=.02:return false
 var t=(Art.DOOR_CENTER.z-origin.z)/ray.z
 if t<0. or t>2.0:return false
 var hit=origin+ray*t
 return absf(hit.x-Art.DOOR_CENTER.x)<.49 and hit.y>.04 and hit.y<2.17

## Called by E and integration tests; exactly the same physical ray/door path.
func interact()->bool:
 if exiting or not enabled or not _door_hit(size*.5):return false
 _leave()
 return true

func _leave()->void:
 if exiting:return
 exiting=true
 stick_axis=Vector2.ZERO
 body.velocity=Vector3.ZERO
 var p=AudioStreamPlayer3D.new()
 p.bus=&"SFX";p.stream=DOOR;p.volume_db=-14.
 p.position=Art.DOOR_CENTER;space.add_child(p);p.play()
 door_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
 door_tween.tween_property(art.door_pivot,"rotation:y",-1.32,.56)
 door_tween.tween_interval(.12)
 door_tween.tween_callback(func():exit_requested.emit())

func _draw_hud()->void:
 var c=hud.size*.5
 var color=Color(.95,.90,.76,.66)
 hud.draw_line(c-Vector2(4,0),c+Vector2(4,0),Color(.15,.16,.12,.65),2.4,true)
 hud.draw_line(c-Vector2(0,4),c+Vector2(0,4),Color(.15,.16,.12,.65),2.4,true)
 hud.draw_line(c-Vector2(3,0),c+Vector2(3,0),color,1.2,true)
 hud.draw_line(c-Vector2(0,3),c+Vector2(0,3),color,1.2,true)
 if pointer_move!=-1:
  var r=maxf(43.,size.y*.105)
  hud.draw_circle(stick_origin,r,Color(.08,.11,.08,.28))
  hud.draw_arc(stick_origin,r,0.,TAU,40,color,1.3,true)
  hud.draw_circle(stick_origin+stick_axis*r*.70,r*.28,Color(.92,.9,.76,.39))
 if _door_hit(c):
  var caption="Выйти на смену"
  var font=ThemeDB.fallback_font
  var fs=19
  var pos=c+Vector2(-font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x*.5,37)
  hud.draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,4,Color(.12,.10,.08,.87))
  hud.draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("f2dfb6"))
