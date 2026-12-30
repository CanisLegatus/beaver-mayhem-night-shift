extends RefCounted
## Shared first-person interaction core. This is the guard's established
## logical-canvas input convention, not a second touch controller.
## Scene adapters own collision/input availability and can suspend this core
## when a physical object or a 3D minigame temporarily owns the camera.
const Stick=preload("res://scripts/jobs/guard_walk_stick.gd")
const Radial=preload("res://scripts/jobs/guard_radial_hud.gd")
const NONE:=-2
const MOUSE_POINTER:=-1
const MOVEMENT_WIDTH:=.42
const STICK_RANGE:=52.
const STICK_DEAD_ZONE:=5.
const LOOK_DEAD_ZONE:=8.
const STANDING_LOOK:=.005
const SEATED_LOOK:=.0065
const MIN_PITCH:=-1.30
const MAX_PITCH:=1.10
const WALK_SPEED:=2.05
const EYE_HEIGHT:=1.56
const WALK_FOV:=65.
const STEP_DISTANCE:=.88
const RETICLE_TEXT:="·"
const RETICLE_SIZE:=Vector2(20,20)
const RETICLE_OFFSET:=Vector2(10,11)
const FOOT_BANKS={
 "wood":[preload("res://assets/audio/jobs/guard/foley/step_wood_1.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_2.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_3.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_4.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_5.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_6.ogg")],
 "stone":[preload("res://assets/audio/street/step_stone_a.ogg"),preload("res://assets/audio/street/step_stone_b.ogg"),preload("res://assets/audio/street/step_stone_c.ogg"),preload("res://assets/audio/street/step_stone_d.ogg"),preload("res://assets/audio/street/step_stone_e.ogg"),preload("res://assets/audio/street/step_stone_f.ogg")],
 "earth":[preload("res://assets/audio/street/step_grass_a.ogg"),preload("res://assets/audio/street/step_grass_b.ogg"),preload("res://assets/audio/street/step_grass_c.ogg"),preload("res://assets/audio/street/step_grass_d.ogg"),preload("res://assets/audio/street/step_grass_e.ogg"),preload("res://assets/audio/street/step_grass_f.ogg")]}

var move_pointer:=NONE
var move_origin:=Vector2.ZERO
var move_axis:=Vector2.ZERO
# Reserve every touch which started in the left zone until its release.
# An extra left finger or a left finger crossing the midpoint never becomes
# a right-thumb look gesture, even if the primary movement touch is released.
var move_contacts:Dictionary={}
var look_pointer:=NONE
var look_origin:=Vector2.ZERO
var look_last:=Vector2.ZERO
var look_moved:=false
var look_mouse_button:=MOUSE_BUTTON_NONE

func reset_move(clear_contacts:bool=true)->void:
 move_pointer=NONE
 move_axis=Vector2.ZERO
 if clear_contacts:move_contacts.clear()

func reset_look()->void:
 look_pointer=NONE
 look_mouse_button=MOUSE_BUTTON_NONE
 look_moved=false

func reset_all()->void:
 reset_move()
 reset_look()

func move_input(event:InputEvent,width:float,enabled:bool=true)->bool:
 if event is InputEventScreenTouch:
  if not event.pressed or event.canceled:
   var claimed:bool=move_contacts.has(event.index) or event.index==move_pointer
   if event.index==move_pointer:reset_move(false)
   move_contacts.erase(event.index)
   return claimed
  if move_contacts.has(event.index):return true
  if event.position.x>=width*MOVEMENT_WIDTH:return false
  move_contacts[event.index]=true
  if not enabled or move_pointer!=NONE:return true
  move_pointer=event.index
  move_origin=event.position
  move_axis=Vector2.ZERO
  return true
 if event is InputEventScreenDrag and (move_contacts.has(event.index) or event.index==move_pointer):
  if event.index==move_pointer:
   if not enabled:reset_move(false)
   else:
    var offset:Vector2=event.position-move_origin
    var strength:=clampf((offset.length()-STICK_DEAD_ZONE)/(STICK_RANGE-STICK_DEAD_ZONE),0.,1.)
    move_axis=offset.normalized()*strength
  return true
 return false

## Shared guard look gesture: raw logical coordinates, independent ownership,
## 8 px seated dead zone and immediate standing look. Adapters decide which
## press belongs to a physical game and what to do on an un-dragged tap.
func look_input(event:InputEvent,standing:bool,can_claim:Callable,on_drag:Callable,on_tap:Callable)->bool:
 var id:=NONE
 var at:=Vector2.ZERO
 var press:=false
 var drag:=false
 var canceled:=false
 if event is InputEventScreenTouch:
  if move_contacts.has(event.index):return true
  id=event.index;at=event.position;press=event.pressed;canceled=event.canceled
 elif event is InputEventScreenDrag:
  if move_contacts.has(event.index):return true
  id=event.index;at=event.position;drag=true
 elif event is InputEventMouseButton:
  if event.device==InputEvent.DEVICE_ID_EMULATION:return true
  if event.button_index!=MOUSE_BUTTON_LEFT and not (standing and event.button_index==MOUSE_BUTTON_RIGHT):return false
  if look_pointer==MOUSE_POINTER and event.button_index!=look_mouse_button:return false
  id=MOUSE_POINTER;at=event.position;press=event.pressed
  if press:look_mouse_button=event.button_index
 elif event is InputEventMouseMotion:
  if event.device==InputEvent.DEVICE_ID_EMULATION:return true
  if look_pointer!=MOUSE_POINTER:return false
  id=MOUSE_POINTER;at=event.position;drag=true
 else:return false
 if canceled:
  if id==look_pointer:reset_look()
  return true
 if press:
  if look_pointer!=NONE:return true
  if can_claim.is_valid() and not bool(can_claim.call(at)):return false
  look_pointer=id;look_origin=at;look_last=at;look_moved=false
  return true
 if id!=look_pointer:return false
 if drag:
  if standing or look_moved or at.distance_to(look_origin)>=LOOK_DEAD_ZONE:
   if not look_moved:look_last=look_origin
   look_moved=true
   if on_drag.is_valid():on_drag.call(at-look_last)
  look_last=at
 else:
  if not look_moved and at.distance_to(look_origin)>=LOOK_DEAD_ZONE:
   if on_drag.is_valid():on_drag.call(at-look_origin)
   look_moved=true
  # The guard's ordinary physical-card taps and the apartment's door tap
  # share the same ownership; right mouse is exclusively a camera gesture.
  var tapped:=not look_moved and (id!=MOUSE_POINTER or look_mouse_button==MOUSE_BUTTON_LEFT)
  reset_look()
  if tapped and on_tap.is_valid():on_tap.call(at)
 return true

static func angles_after_drag(yaw:float,pitch:float,delta:Vector2,gain:float=STANDING_LOOK)->Vector2:
 return Vector2(wrapf(yaw-delta.x*gain,-PI,PI),clampf(pitch-delta.y*gain,MIN_PITCH,MAX_PITCH))

static func keyboard_axis()->Vector2:
 # One direction remains one unit even when both equivalent desktop keys
 # are held. These are physical keys, independent of keyboard layout.
 var left:=Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
 var right:=Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
 var forward:=Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
 var back:=Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
 return Vector2(float(right)-float(left),float(back)-float(forward))

func movement_axis()->Vector2:
 return (move_axis+keyboard_axis()).limit_length()

static func horizontal_move(axis:Vector2,yaw:float)->Vector3:
 var basis:=Basis(Vector3.UP,yaw)
 return basis.x*axis.x+basis.z*axis.y

## Exact standing camera interpolation from guard_walk: orientation is
## unfiltered; position uses adjacent fixed physics samples and stride bob.
static func render_eye(previous:Vector3,current:Vector3,distance:float,old_bob:float,dt:float)->Vector4:
 var fraction:=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
 var eye:=previous.lerp(current,fraction)
 var traveled:=Vector2(previous.x-current.x,previous.z-current.z).length()
 var motion:=traveled*Engine.physics_ticks_per_second
 var stride_at_eye:=distance-traveled*(1.-fraction)
 var bob:=.010*sin(stride_at_eye/STEP_DISTANCE*TAU) if motion>.06 else 0.
 var smooth_bob:=lerpf(old_bob,bob,1.-exp(-dt*18.))
 return Vector4(eye.x,eye.y+EYE_HEIGHT+smooth_bob,eye.z,smooth_bob)

static func make_stick(parent:Control)->Control:
 var pad:=Stick.new()
 pad.size=Vector2(120,120)
 pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
 parent.add_child(pad)
 pad.hide()
 return pad

func sync_stick(pad:Control,surface_origin:Vector2)->void:
 if not is_instance_valid(pad):return
 if move_pointer==NONE:
  if pad.visible:pad.hide()
  return
 pad.set("axis",move_axis)
 pad.position=surface_origin+move_origin-pad.size*.5
 if not pad.visible:pad.show()

static func make_reticle(parent:Control)->Label:
 var label:=Label.new()
 label.name="FirstPersonReticle"
 label.clip_text=true
 label.text=RETICLE_TEXT
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.add_theme_font_size_override("font_size",26)
 label.add_theme_color_override("font_color",Color("#eee9cb"))
 label.add_theme_color_override("font_shadow_color",Color(0,0,0,.7))
 label.add_theme_constant_override("shadow_offset_y",1)
 parent.add_child(label)
 label.size=RETICLE_SIZE
 return label

static func position_reticle(reticle:Label,frame:Rect2)->void:
 reticle.position=frame.position+frame.size*.5-RETICLE_OFFSET

static func make_context_button(parent:Control,callback:Callable)->Button:
 var b:=Button.new()
 b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",Radial.PAPER)
 b.pressed.connect(callback)
 b.gui_input.connect(func(event:InputEvent):
  if event is InputEventScreenTouch and not Input.emulate_mouse_from_touch and not event.pressed and not event.canceled and not b.disabled:
   b.accept_event();callback.call())
 parent.add_child(b)
 Radial.circle(b,Radial.ACTION,"use",Color("#283d34"),Radial.GOLD)
 return b

static func make_context_caption(parent:Control)->Label:
 var label:=Label.new()
 label.clip_text=true
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 label.add_theme_font_size_override("font_size",15)
 label.add_theme_color_override("font_color",Radial.PAPER)
 label.add_theme_color_override("font_shadow_color",Color(0,0,0,.84))
 label.add_theme_constant_override("shadow_offset_y",1)
 parent.add_child(label)
 label.position=Radial.CAPTION.position;label.size=Radial.CAPTION.size
 return label

static func place_context(button:Button,caption:Label,frame:Rect2)->void:
 var offset:=frame.position+frame.size-Vector2(960.,540.)
 Radial.position_circle(button,Rect2(Radial.ACTION.position+offset,Radial.ACTION.size))
 caption.position=Radial.CAPTION.position+offset
 caption.size=Radial.CAPTION.size

static func make_step_player(body:Node3D)->AudioStreamPlayer3D:
 var player:=AudioStreamPlayer3D.new()
 player.name="RecordedWalkingSteps"
 player.unit_size=1.;player.max_distance=5.
 player.volume_db=-18.;player.bus=&"SFX"
 body.add_child(player)
 return player

class Steps extends RefCounted:
 var rng:=RandomNumberGenerator.new()
 var pace:=0.
 var total_distance:=0.
 var physical_steps:=0
 var last_index:=-1
 var audible_steps:=0
 func advance(distance:float)->bool:
  if distance<=.0001:return false
  pace+=distance;total_distance+=distance
  if pace<STEP_DISTANCE:return false
  pace=fposmod(pace,STEP_DISTANCE)
  physical_steps+=1
  return true
 func play_recorded(player:AudioStreamPlayer3D,bank:Array,available:bool=true)->bool:
  # No repeating or replacing an audible tail. Distance, not touch or
  # key-down, drives cadence, so colliding or idle bodies do not trigger it.
  if not available or not is_instance_valid(player) or player.playing or bank.is_empty():return false
  var previous:=last_index if last_index<bank.size() else -1
  var next:=rng.randi_range(0,bank.size()-2) if previous>=0 and bank.size()>1 else rng.randi_range(0,bank.size()-1)
  if previous>=0 and bank.size()>1 and next>=previous:next+=1
  last_index=next
  player.stream=bank[next];player.play();audible_steps+=1
  return true
 func reset_stride()->void:
  pace=0.
