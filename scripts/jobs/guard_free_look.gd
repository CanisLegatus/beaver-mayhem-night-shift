extends Node
## A seated head rig and a small set of contextual actions, using the existing
## live booth rather than switching scenes or restarting the activities.
const DurakTray=preload("res://scripts/jobs/guard_durak_tray.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Radial=preload("res://scripts/jobs/guard_radial_hud.gd")
const Tea=preload("res://scripts/jobs/guard_tea.gd")
const ContextTargets=preload("res://scripts/systems/context_target_resolver.gd")
const FPS=preload("res://scripts/systems/first_person_input.gd")
const DEAD_ZONE:=FPS.LOOK_DEAD_ZONE
const SENSITIVITY:=FPS.SEATED_LOOK
const STANDING_LOOK:=FPS.STANDING_LOOK
# The guard's body stays rooted at the existing interior viewpoint. At the
# side extremes only the camera/head extends through the open door, past the
# outside edge of its 0.744 m leaf. No exterior locomotion is introduced.
const PEEK_YAW_LIMIT:=1.52
const PEEK_HEAD_EXTENT:=.83
const PEEK_SIDE_EXTENT:=.095
var t
var reticle:Label
var primary:Button
var secondary:Button
var back:Button
var tool:=""
var looking:=false
var peeking:=false
var peek_yaw:=0.0
var peek_pitch:=0.0
var retracting_peek:=false
var wanted:=Transform3D.IDENTITY
var history:=Transform3D.IDENTITY
var has_history:=false
var history_dog:=false
var yaw:=0.0
var pitch:=0.0
var controls=FPS.new()
var pointer:int:
 get:return controls.look_pointer
 set(value):
  if value==FPS.NONE:controls.reset_look()
  else:controls.look_pointer=value
var action_caption:Label
var rifle_icon:TextureRect
var ammo_caption:Label
var walk
var dog_satiety:Label
var dog_status:Label
var durak_look_away:=false

func setup(table)->void:
 t=table
 primary=FPS.make_context_button(t,_activate)
 primary.name="GuardContext"
 secondary=t._button("",Radial.EXTRA,_alternate)
 secondary.name="GuardContextSecondary"
 Radial.circle(secondary,Radial.EXTRA,"alt",Radial.INK,Radial.TEAL)
 back=t._button("‹  Обзор",Radial.BACK,_leave_focus)
 back.name="GuardReturnLook"
 reticle=FPS.make_reticle(t)
 action_caption=FPS.make_context_caption(t)
 Radial.circle(t.dogs_button,Radial.DOG,"dog",Radial.INK,Radial.TEAL)
 t.dogs_button.name="GuardCallZhuchka"
 dog_status=t._label("",Rect2(Radial.DOG.position.x-32,Radial.DOG.end.y+2,122,19),13,Radial.PAPER)
 dog_status.name="GuardDogStatus";dog_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 dog_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
 dog_status.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
 dog_status.add_theme_constant_override("shadow_offset_y",1)
 # The stock button and its direct callback are replaced rather than rebound,
 # retaining the unified raw touch + mouse handling of the guard table.
 var original:Button=t.salt.toggle
 original.hide();original.queue_free()
 t.salt.toggle=t._button("Ружьё",Radial.RIFLE,_draw_virtual_prop)
 t.salt.toggle.name="GuardVirtualShotgun"
 rifle_icon=Radial.circle(t.salt.toggle,Radial.RIFLE,"rifle",Radial.INK,Radial.GOLD)
 Radial.circle(t.salt.fire,Radial.FIRE,"fire",Color("#6c362b"),Color("#ffe09c"))
 t.salt.fire.name="GuardBattleFire"
 t.salt.fire.gui_input.connect(_fire_look)
 ammo_caption=t._label("",Rect2(796,511,148,22),14,Radial.PAPER)
 ammo_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 ammo_caption.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
 ammo_caption.add_theme_constant_override("shadow_offset_y",1)
 t.undo_button.position=Vector2(298,486)
 t.stack_button.position=Vector2(444,486)
 t.title_label.add_theme_font_size_override("font_size",19)
 t.status.position.x=314
 t.status.size.x=113
 t.status.add_theme_font_size_override("font_size",13)
 t.notice.position=Vector2(16,54);t.notice.size=Vector2(630,32)
 t.notice.add_theme_font_size_override("font_size",15)
 t.notice.add_theme_color_override("font_shadow_color",Color(0,0,0,.9))
 t.notice.add_theme_constant_override("shadow_offset_y",1)
 if is_instance_valid(t.supply) and is_instance_valid(t.supply.props):
  walk=preload("res://scripts/jobs/guard_walk.gd").new();add_child(walk);walk.setup(t,self)
 if not t.supply_stock.is_empty():
  dog_satiety=t._label("",Rect2(431,10,101,25),13,Color("#eee9cb"))
  dog_satiety.name="GuardDogSatiety"
  dog_satiety.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  dog_satiety.mouse_filter=Control.MOUSE_FILTER_IGNORE
 t.shift_countdown.size.x=145
 t.shift_countdown.add_theme_font_size_override("font_size",13)
 refresh()

func fit_hud()->void:
 # The radial controls follow the real right edge, not the old 16:9 canvas.
 for entry:Array in [[secondary,Radial.EXTRA,1.],[back,Radial.BACK,0.],[t.dogs_button,Radial.DOG,1.],[t.salt.fire,Radial.FIRE,1.],[dog_status,Rect2(Radial.DOG.position.x-32,Radial.DOG.end.y+2,122,19),1.],[ammo_caption,Rect2(796,511,148,22),1.]]:
  var control:Control=entry[0]
  if is_instance_valid(control):control.position=t.hud_rect(entry[1],1.,entry[2]).position

func _angles(basis:Basis)->void:
 var forward:Vector3=-basis.z
 yaw=atan2(-forward.x,-forward.z)
 pitch=asin(clampf(forward.y,-1.,1.))

func _target()->void:
 wanted.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func look_sensitivity()->float:
 return STANDING_LOOK if is_instance_valid(walk) and walk.active else SENSITIVITY

func _on_drag(delta:Vector2)->void:
 if not looking and not peeking:_start_look()
 if peeking:
  peek_yaw=clampf(peek_yaw-delta.x*SENSITIVITY,-PEEK_YAW_LIMIT,PEEK_YAW_LIMIT)
  peek_pitch=clampf(peek_pitch-delta.y*SENSITIVITY,-.55,.46)
  var base:Transform3D=t.supply.pose()
  var lean:=smoothstep(.08,.78,absf(peek_yaw))
  # Extend forward before moving laterally. The head crosses the clear
  # aperture (not either jamb) and then bends towards the viewing direction.
  var side:=sin(peek_yaw)*PEEK_SIDE_EXTENT*smoothstep(.35,1.,lean)
  var eye:=base.origin+Vector3(side,-.075*lean,PEEK_HEAD_EXTENT*lean)
  wanted=Transform3D(Basis(Vector3.UP,peek_yaw)*base.basis*Basis(Vector3.RIGHT,peek_pitch),eye)
 else:
  var angles:=FPS.angles_after_drag(yaw,pitch,delta,look_sensitivity())
  yaw=angles.x;pitch=angles.y
  _target()
  _update_durak_gaze()

func _update_durak_gaze()->void:
 if not t.dog_view or not is_instance_valid(t.durak_panel) or t.night.finished or t._guard_asleep():
  durak_look_away=false;return
 if is_instance_valid(walk) and walk.active:return
 if not looking or t.view_in_motion or peeking:return
 if wanted.origin.distance_to(t.durak_transform.origin)>.025:return
 # Use the same independent head-turn angles as the physical puzzle rig.
 # A pitched-down view of the cards can rotate its yaw a full 55° while
 # the forward-vector dot product still looks close; that trapped Durak UI.
 var home_forward:Vector3=-t.durak_transform.basis.z
 var home_yaw:=atan2(-home_forward.x,-home_forward.z)
 var home_pitch:=asin(clampf(home_forward.y,-1.,1.))
 var gaze_delta:=maxf(absf(wrapf(yaw-home_yaw,-PI,PI)),absf(pitch-home_pitch))
 if t.durak_panel.visible and gaze_delta>deg_to_rad(38.):
  # close_game marks the real paid hand away, cancels pending dog work and
  # emits closed. Preserve the desired eye rotation through that callback.
  var goal:=wanted
  durak_look_away=true
  t.durak_panel.close_game()
  wanted=goal;_angles(goal.basis)
 elif durak_look_away and not t.durak_panel.visible and gaze_delta<deg_to_rad(26.):
  if t.guard_overlay_open() or t.salt.aimed or t.supply.open_now():return
  durak_look_away=false
  t.durak_panel.open_game()
  t._durak_sync_round()
  t._refresh_watch()

func retract_peek(after:Callable)->bool:
 if retracting_peek:return true
 if not peeking or not is_instance_valid(t.supply) or t.supply.mode!="peek":return false
 var base:Transform3D=t.supply.pose()
 if t.camera.position.z<=base.origin.z+.012:return false
 retracting_peek=true
 t.view_in_motion=true
 pointer=-2
 wanted=base
 # Keep the door open and the torso fixed until the eye has retreated.
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",base,.46)
 t.camera_tween.tween_callback(func():
  retracting_peek=false
  peek_yaw=0.;peek_pitch=0.
  t.view_in_motion=false
  after.call()
 )
 t._refresh_watch()
 return true

func _start_look()->void:
 # Look only rotates the seated head. A sustained look away hides the
 # card interface without changing the saved hand or moving this chair.
 var pose:Transform3D=t.camera.transform
 looking=true;peeking=false
 wanted=pose
 _angles(pose.basis)
 refresh()

func reset_for_view(view:String)->void:
 durak_look_away=false
 if view=="supply" and is_instance_valid(t.supply) and t.supply.mode=="peek":
  peeking=true
  peek_yaw=0.;peek_pitch=0.
  wanted=t.supply.pose()
 else:peeking=false
 looking=false

func input(e:InputEvent)->bool:
 if t.has_method("guard_overlay_open") and t.guard_overlay_open():return true
 var standing:bool=is_instance_valid(walk) and walk.active
 if standing and walk.input(e):return true
 if standing and walk.input_paused:return false
 if t._guard_asleep() or t.view_in_motion or t.coffee_view or t.coffee_discard_view or t.diagnostic_view:return false
 if is_instance_valid(t.supply) and t.supply.open_now() and not peeking:return false
 var claim:=func(at:Vector2)->bool:
  # Preserve the physical card pick and every seated/peeking gate.
  return looking or peeking or not t.is_at_table() or t._pick(at).x<0
 var tap:=func(at:Vector2)->void:
  if not looking and not peeking and t.is_at_table() and not t.salt.aimed:t._activate(t._pick(at))
 return controls.look_input(e,standing,claim,_on_drag,tap)

func _remember()->void:
 history=t.camera.transform
 history_dog=t.dog_view
 has_history=true

func _leave_focus()->void:
 if t.minigame_interactive():t.leave_minigame_focus();return
 if is_instance_valid(t.card_game_host):t.close_guard_overlay();return
 if t.view_in_motion or t._guard_asleep():return
 if t.dog_view and is_instance_valid(t.durak_panel) and (not is_instance_valid(t.supply) or not t.supply.open_now()):
  # Back leaves the card UI, never the physical chair.
  t.durak_panel.close_game()
  looking=true;peeking=false;wanted=t.camera.transform;_angles(wanted.basis)
  refresh();return
 if is_instance_valid(walk) and walk.suspended:
  walk.resume();return
 var pose:Transform3D=t.camera.transform
 var lens:float=t.camera.fov
 t._switch_guard_view("desk",false)
 t.camera.transform=pose;t.camera.fov=lens
 looking=true;peeking=false
 wanted=history if has_history else t.table_transform
 if has_history:t.dog_view=history_dog
 has_history=false
 _angles(wanted.basis)
 if pose.origin.z > -2.35 and pose.origin.distance_to(wanted.origin)>1.1:
  t._guard_walk_to(wanted,56.,t._refresh_watch)
 refresh()

func _draw_virtual_prop()->void:
 if t.tea.phase=="sip":return
 if t.salt.aimed:t.salt.leave();refresh();return
 if t._checkin_required() or t.night.finished or t._guard_asleep() or t.coffee_discard_view:return
 t._leave_legacy_tabletop()
 if t.minigame_interactive():
  # Park the current board/hand first. World draw keeps real chair and gaze.
  t.leave_minigame_focus()
 elif t.guard_overlay_open():return
 if retract_peek(_draw_virtual_prop):return
 if is_instance_valid(t.supply) and t.supply.open_now():t.supply.close()
 if t.view_in_motion:
  var tween:Tween=t.camera_tween
  if is_instance_valid(tween) and tween.is_running():tween.finished.connect(_draw_virtual_prop,CONNECT_ONE_SHOT)
  return
 # Keep the current position and free camera heading. Drawing from cards
 # does not pan to the window or move the player through the chair.
 if not looking and not (is_instance_valid(walk) and walk.active):
  var view:Transform3D=t.camera.transform
  var lens:float=t.camera.fov
  if t.night.outside:
   looking=true;peeking=false;wanted=view;_angles(view.basis)
  else:
   _start_look()
   t.camera.transform=view;t.camera.fov=lens
   wanted.origin=view.origin
 t.salt.switch_aim()
 refresh()

# Hold the actual combat button and steer with the same finger. The second
# finger remains owned by the independent left floating stick.
var fire_pointer:=-2

func _input(event:InputEvent)->void:
 if event is InputEventScreenTouch and event.index==fire_pointer and (not event.pressed or event.canceled):fire_pointer=-2
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and fire_pointer==-1 and not event.pressed:fire_pointer=-2

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:fire_pointer=-2

func _fire_look(event:InputEvent)->void:
 if not t.salt.aimed:return
 if event is InputEventScreenTouch and event.pressed and not event.canceled:fire_pointer=event.index
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION and event.pressed:fire_pointer=-1
 var delta:=Vector2.ZERO
 if event is InputEventScreenDrag and event.index==fire_pointer:delta=event.relative
 elif event is InputEventMouseMotion and fire_pointer==-1 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:delta=event.relative
 if not delta.is_zero_approx():_on_drag(delta)

func _held_fire()->void:
 if not t.salt.aimed or not t.salt.fire.visible or t.night.finished or t._guard_asleep():
  fire_pointer=-2;return
 if fire_pointer!=-2 and t.salt.ready_round() and not t.salt.fire.disabled:t.salt.shoot()

func restore_from_focus()->void:
 _leave_focus()

# Refresh a moving reticle at up to 30 Hz; when stationary, the watch's
# normal 11 Hz refresh handles changed state. Input handlers still refresh
# immediately. The actual camera interpolation remains full render rate.
var hud_refresh_age:=.1
var hud_pose:=Transform3D.IDENTITY
var hud_refresh_count:=0
static func settled_look_transform(current:Transform3D,target:Transform3D,dt:float)->Transform3D:
 if current.is_equal_approx(target):return target
 return current.interpolate_with(target,1.-exp(-dt*21.))

func step(dt:float)->void:
 # The shared spatial host owns the seated camera until dismissed.
 # Weather, night clock and NPC updates belong to the table and continue.
 if is_instance_valid(t.card_game_host):return
 _held_fire()
 if is_instance_valid(walk) and walk.active:walk.render(dt)
 elif (looking or peeking) and not t.view_in_motion and not t._guard_asleep():
  var current:Transform3D=t.camera.transform
  # The camera carries the real shadowed SpotLight3D and held model. A
  # no-op set_transform still propagates transform notifications to visible
  # children. Stop submitting them once the original interpolation settles,
  # using the same tolerance as the standing walk-camera path.
  var next:=settled_look_transform(current,wanted,dt)
  if current!=next:t.camera.transform=next
  _update_durak_gaze()
 hud_refresh_age+=dt
 var pose:Transform3D=t.camera.global_transform
 var moved:=hud_pose.origin.distance_squared_to(pose.origin)>.000009 or hud_pose.basis.z.dot(pose.basis.z)<.99999
 if hud_refresh_age>=.09 or (moved and hud_refresh_age>=.030):refresh()

const SUPPLY_TARGETS:={
 "door":[Props.DOOR_FACE,.46],
 "phone":[Props.PHONE_AT+Vector3.UP*.080,.117],
 "water":[Props.JUG_AT+Vector3.UP*.225,.135],
 "tea":[Props.CAB_AT+Vector3(.038,.27,.15),.175],
 "ammo":[Props.AMMO_AT+Vector3(0,.044,.138),.16],
 "food":[Props.FOOD_AT+Vector3(.07,.063,.065),.091],
 "radio":[Props.RADIO_FACE,.095],
 "battery":[Props.BATTERY_AT+Vector3.UP*.04,.12],
}

func _targets(picking:=false)->Dictionary:
 var moving:bool=is_instance_valid(walk) and walk.active
 var omit_interior:bool=picking and moving and walk.outdoor
 var result:Dictionary={}
 # The gameplay picker never selects interior props from the yard. Keep
 # the full geometry map available to inspection tools, and preserve
 # insertion order for overlapping targets (first equal score wins).
 if not omit_interior:
  if not t.dog_view or moving:result["desk" if not moving else "table_solo"]=[t.board_world(Vector3(0.,.85,0.)),.32]
  if is_instance_valid(t.company_cell) and is_instance_valid(t.card_book_board) and t.card_book_board.has_method("campaign_loan_record") :result["company_loan"]=[t.company_cell.target_position(),.24]
  if is_instance_valid(t.desk_periodicals):result.merge(t.desk_periodicals.target_rows())
  result["kettle"]=[Tea.KETTLE+Vector3.UP*.15,.095]
  result["cup"]=[Tea.CUP+Vector3.UP*.05,.075]
  result["dog_cards"]=[DurakTray.SURFACE,.175]
  if is_instance_valid(t.card_library):result["card_library"]=[t.CARD_LIBRARY_TARGET,.27]
  if is_instance_valid(t.intellectual_venue):result.merge(t.intellectual_venue.targets())
  result["dog"]=[t.cozy.dog.global_position+Vector3(0.,.29,-.10),.24]
  result["lever"]=[t.cozy.off_marker.global_position,.13]
  result["clock"]=[t.alarm_face.global_position,.065]
  if t.checkin_waiting() or (t.has_method("checkout_waiting") and t.checkout_waiting()):result["checkin"]=[t.CHECKIN_TARGET,.23]
 if moving:
  if walk.can_sit():result["chair"]=[walk.CHAIR+Vector3.UP*.15,.66]
  if walk.gate_action_visible():result["gate"]=[walk.GATE_TARGET,.68]
  if is_instance_valid(t.breaker_bank) and (not picking or walk.outdoor):t.breaker_bank.add_targets(result,walk.body.position)
  if is_instance_valid(t.cozy.portals):
   for key:String in ["front_door","window_left","window_right"]:
    if t.cozy.portals.near(key,walk.body.position):
     result[key]=[t.cozy.portals.target_point(key),.32 if key!="front_door" else .42]
 if not omit_interior and not t.power_available:result["diagnostic"]=[t.diagnostic.global_position,.125]
 if is_instance_valid(t.supply):
  if omit_interior:result["door"]=SUPPLY_TARGETS.door
  else:result.merge(SUPPLY_TARGETS)
 if not moving:result.erase("battery")
 return result

# Physical rectangle in the moving leaf's local coordinates. The extra margin
# covers frame/edge/knob, not the surrounding wall. Reach is checked separately.
func _door_face_score(leaf:Node3D,eye:Vector3,aim:Vector3,limit_x:float,limit_y:float)->float:
 if not is_instance_valid(leaf):return INF
 var local_eye:=leaf.to_local(eye)
 var local_dir:=leaf.global_transform.basis.inverse()*aim
 if absf(local_dir.z)<.001:return INF
 var depth:=-local_eye.z/local_dir.z
 if depth<.04 or depth>2.1:return INF
 var point:=local_eye+local_dir*depth
 if point.x<-.12 or point.x>limit_x+.12 or point.y<-.12 or point.y>limit_y+.12:return INF
 return .24+depth*.025

func _pick_reachable(key:String,point:Vector3,moving:bool,foot:Vector3,eye:Vector3)->bool:
 if moving:
  # These keys only enter the map after their exact per-target reach check.
  if key=="door":
   if not walk.near_door():return false
  elif key not in ["chair","gate","front_door","window_left","window_right"] and not key.begins_with("breaker_"):
   var delta:=point-foot
   if delta.x*delta.x+delta.z*delta.z>1.16*1.16 or (point-eye).length_squared()>1.9*1.9:return false
 # The table stays selectable when Zhuchka sits behind it or is in the yard.
 return not (key=="dog_cards" and walk and walk.outdoor)

func _pick_door_error(key:String,eye:Vector3,aim:Vector3)->float:
 if key=="front_door" and is_instance_valid(t.cozy.portals):
  return _door_face_score(t.cozy.portals.front_door,eye,aim,.78,2.06)
 if key=="door" and is_instance_valid(t.supply) and is_instance_valid(t.supply.props) and is_instance_valid(t.supply.props.door):
  return _door_face_score(t.supply.props.door,eye,aim,.75,1.90)
 return INF

func _pick_prop()->String:
 var eye:Vector3=t.camera.global_position
 var aim:Vector3=-t.camera.global_basis.z
 var moving:bool=is_instance_valid(walk) and walk.active
 var foot:Vector3=walk.body.position if moving else Vector3.ZERO
 # The booth filters interior/exterior geometry in _targets and uses its
 # established reach checks. It has no additional blocker ray at this seam.
 return ContextTargets.choose(_targets(true),eye,aim,ContextTargets.Ranking.ANGULAR_ERROR,
  0.,.05,INF,INF,_pick_reachable.bind(moving,foot,eye),_pick_door_error.bind(eye,aim))

# Campaign calls share the real rotary phone with the original supply and
# checkout calls. Never create an independent tap target or accept a remote call.
func _campaign_phone_status()->Dictionary:
 var host:Variant=t.get("card_book_board")
 if not is_instance_valid(host) or not host.has_method("campaign_status"):return {}
 var state:Variant=host.call("campaign_status")
 return state if state is Dictionary else {}

func _campaign_phone_reachable()->bool:
 if tool!="phone" or not is_instance_valid(t.supply) or not is_instance_valid(t.supply.props):return false
 var phone:Node3D=t.supply.props.phone
 if not is_instance_valid(phone) or not is_instance_valid(t.camera):return false
 if is_instance_valid(walk) and walk.active:
  if walk.outdoor:return false
  var offset:Vector3=phone.global_position-walk.body.global_position
  if Vector2(offset.x,offset.z).length_squared()>1.25*1.25:return false
 return t.camera.global_position.distance_squared_to(phone.global_position)<=4.

func _campaign_phone_action()->bool:
 var state:=_campaign_phone_status()
 if not bool(state.get("active",false)):return false
 # During a short phone conversation the receiver is already occupied.
 if t.has_meta("campaign_phone_busy"):return true
 var incoming:=str(state.get("phase",""))=="ringing"
 var reporting:=bool(state.get("due_report",false))
 var repeating:=bool(state.get("safe_repeat",false))
 if not incoming and not reporting and not repeating:return false
 if not _campaign_phone_reachable():return true
 var host:Variant=t.get("card_book_board")
 var action:="campaign_answer_phone" if incoming else ("campaign_report" if reporting else "campaign_repeat_code")
 if host.has_method(action) and bool(host.call(action)):
  # Lock the shared receiver immediately: a second tap between the HUD's
  # updates cannot skip the assignment and report on the same handset.
  t.set_meta("campaign_phone_pending","answer" if incoming else ("report" if reporting else "repeat"))
  t.set_meta("campaign_phone_busy",true)
  refresh()
 return true

func _activate()->void:
 if t.tea.phase=="sip":return
 if t.view_in_motion or t._guard_asleep():return
 if is_instance_valid(t.breaker_bank) and t.breaker_bank.valid_key(tool):
  if is_instance_valid(walk) and walk.active and walk.outdoor and t.breaker_bank.near(walk.body.position):t.toggle_guard_breaker(tool)
  return
 if tool=="checkin":
  if t.has_method("checkout_waiting") and t.checkout_waiting():t.check_out()
  else:t.check_in()
  return
 if tool=="gate":
  if is_instance_valid(walk):walk.toggle_gate()
  return
 if is_instance_valid(t.cozy.portals) and t.cozy.portals.valid_key(tool):
  if is_instance_valid(walk) and walk.active and t.cozy.portals.near(tool,walk.body.position):
   t.cozy.portals.toggle(tool,walk.body.position)
   refresh()
  return
 if tool=="company_loan":
  if is_instance_valid(t.company_cell) and is_instance_valid(t.card_book_board):
   t.card_book_board.campaign_safe_action();refresh()
  return
 if tool in ["newspaper","handover"]:
  t.open_desk_periodical(tool);return
 if tool=="table_solo":t.open_table_kit("solo");return
 if tool!="desk":t._leave_legacy_tabletop()
 if tool=="dog_cards":t.open_table_kit("multi");return
 if tool=="chair":
  if is_instance_valid(walk):walk.sit()
  return
 if tool=="stand":
  if t.minigame_interactive():t.leave_minigame_focus()
  if is_instance_valid(walk) and not walk.active:walk.stand_up()
  return
 if tool=="deal":
  if t.legacy_kit_ready():t._new_deal()
  else:t.open_table_kit("solo")
  return
 if tool.begins_with("int_slot_") and is_instance_valid(t.intellectual_venue):
  if t.checkin_waiting():t._checkin_required();return
  if t.intellectual_venue.has_carry() and t.intellectual_venue.can_return_at(tool):
   t.intellectual_venue.return_to_cabinet();refresh();return
  if not t.intellectual_venue.select_slot(tool):t._set_notice("Сначала уберите игру с рабочего стола.",t.GOLD)
  refresh();return
 if tool in ["int_workbench","int_place"] and is_instance_valid(t.intellectual_venue):
  t.intellectual_venue.open_carried();return
 if tool=="card_library":
  t.open_card_games("library");return
 if tool=="phone" and t.has_method("shift_phone_ringing") and t.shift_phone_ringing():
  t.answer_shift_phone();return
 if tool=="phone" and _campaign_phone_action():return
 if t.night.finished:
  if tool=="door" and is_instance_valid(walk) and walk.active:walk.toggle_door()
  return
 if t.checkin_waiting() and tool=="desk" and not (is_instance_valid(walk) and walk.active):
  t._checkin_required();return
 if t.checkin_waiting() and tool not in ["door","desk","lever","clock","dog","water","tea","ammo","battery","food","radio"]:
  t._checkin_required();return
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if is_instance_valid(walk) and walk.active:
  match tool:
   "door":walk.toggle_door();return
   "desk":walk.sit();return
   "dog":t._pet_zhuchka();return
   "dog_cards":walk.suspend()
   "phone","water","tea","ammo","battery","food","radio","diagnostic":walk.suspend()
 _remember()
 match tool:
  "desk":t._set_view(false)
  "dog","dog_cards":
   if tool=="dog_cards" and t.multi_parked():t.open_card_games("multi")
   else:t.open_durak_from_stand()
  "lever":t._lamp_action()
  "clock":t._alarm()
  "diagnostic":t._diagnostic_action()
  "kettle","cup":
   t._tea_action()
  "door":t.supply.show_mode("peek")
  "":return
  _:t.supply.show_mode(tool)

func _alternate()->void:
 if t.tea.phase=="sip":return
 if tool=="company_loan" and secondary.text=="Закрыть сейф":
  t.card_book_board.campaign_safe_close();refresh();return
 if secondary.text=="Забрать" and tool in ["table_solo","deal","desk","dog_cards"]:
  t.take_table_kit("multi" if tool=="dog_cards" else "solo");return
 if tool=="phone" and secondary.text=="Заказать":
  if t.view_in_motion or t._guard_asleep() or t.night.finished or t.has_meta("campaign_phone_busy") or not _campaign_phone_reachable():return
  if is_instance_valid(walk) and walk.active:walk.suspend()
  _remember();t.supply.show_mode("phone");return
 if tool.begins_with("int_slot_") and secondary.text=="Учебник" and is_instance_valid(t.intellectual_venue):
  t.intellectual_venue.open_slot_book(tool);return
 if secondary.text=="Разложить игру" and is_instance_valid(t.intellectual_venue):
  t.intellectual_venue.open_carried();return
 if tool=="dog_cards" and secondary.text=="Другие игры":
  t.open_card_games("multi");return
 if tool=="dog_cards" and secondary.text=="Дурак":
  t.open_durak_from_stand();return
 if is_instance_valid(walk) and not walk.active and secondary.text=="Встать":walk.stand_up();return
 if t.checkin_waiting():
  if tool=="dog":t._pet_zhuchka()
  else:t._checkin_required()
  return
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if is_instance_valid(walk) and walk.active and tool=="door":
  if walk.outdoor:return
  walk.suspend()
  _remember()
  if t.night.get("delivery",{}).get("phase")=="knock":t.supply.show_mode("door")
  else:t.supply.show_mode("peek")
  return
 if is_instance_valid(walk) and walk.active and tool=="tea":walk.suspend()
 match tool:
  "dog":t._pet_zhuchka()
  "cup","kettle":t._pick_drink()
  "tea":
   _remember()
   t.supply.show_mode("coffee")
  "door":
   _remember()
   t.supply.show_mode("door")

const CONTEXT_TEXT:Dictionary[String,String]={
 "chair":"Сесть","stand":"Встать","deal":"Новый расклад","desk":"К столу","table_solo":"Разложить игру","company_loan":"Взять задание","card_library":"Карточная библиотека",
 "newspaper":"Читать газету","handover":"Читать блокнот",
 "clock":"Посмотреть на часы","lever":"Освещение со щита","diagnostic":"Осмотреть щиток",
 "phone":"Заказать","water":"Проверить воду","tea":"Проверить чай","food":"Проверить корм",
 "ammo":"Проверить патроны","battery":"Аккумуляторы","radio":"Осмотреть рацию"
}
const PORTAL_CONTEXT:=["front_door","window_left","window_right"]
const NO_CHECKIN_CONTEXT:=["phone","diagnostic","cup","kettle","dog_cards","desk"]
const CHECKOUT_CONTEXT:=["checkin","gate","door","front_door","window_left","window_right","stand","chair"]

func flashlight_card_focus()->bool:
 if is_instance_valid(t.card_game_host):return true
 if is_instance_valid(t.intellectual_venue) and is_instance_valid(t.intellectual_venue.host):return true
 if is_instance_valid(t.durak_panel) and t.durak_panel.visible:return true
 # A running FreeCell deal uses the physical card surface. Leave the HUD
 # out of its touch region until the player turns their head away or stands.
 return t.is_at_table() and not looking and not t.salt.aimed and t.state.get("dealt",true) and not t.state.done

func refresh()->void:
 if not is_instance_valid(primary):return
 hud_refresh_age=0.;hud_pose=t.camera.global_transform;hud_refresh_count+=1
 var asleep:bool=t._guard_asleep()
 var waiting:bool=t.checkin_waiting()
 var active:bool=not asleep and not t.night.finished and not waiting
 var game_cards:bool=is_instance_valid(t.durak_panel) and t.durak_panel.visible
 var supply_focus:bool=is_instance_valid(t.supply) and t.supply.open_now()
 var modal:bool=t.has_method("guard_overlay_open") and t.guard_overlay_open()
 var game_focus:bool=t.minigame_interactive()
 var legacy_focus:bool=t.legacy_kit_ready() and t.is_at_table() and not looking and not t.salt.aimed and t.state.get("dealt",false) and not t.state.done and not t.solo_parked()
 var blocked:bool=t.coffee_view or t.coffee_discard_view or t.diagnostic_view or supply_focus or game_cards or modal
 var battle:bool=t.salt.aimed
 var moving:bool=is_instance_valid(walk) and walk.active
 t.view_button.hide();t.dog_button.hide();t.lamp_button.hide();t.durak_button.hide();t.zhuchka_pet_button.hide()
 t.tea_button.hide();t.drink_button.hide();t.clock_button.hide()
 t.reset_button.visible=not looking and not blocked and not battle and t.can_repeat_guard_deal()
 t.book_button.visible=not looking and not blocked and not battle and t.is_at_table()
 if is_instance_valid(t.hint_button):t.hint_button.hide()
 if not t.diagnostic_view:t.diagnostic_button.hide()
 # A rear-door peek remains a real free-look viewpoint. Its return and
 # delivery buttons are below the rifle chip, so the draw stays reachable.
 var peek_weapon:bool=supply_focus and peeking and not modal and not game_cards and not t.coffee_view and not t.coffee_discard_view and not t.diagnostic_view
 t.salt.toggle.visible=active and (not blocked or peek_weapon or game_focus)
 t.salt.toggle.disabled=t.view_in_motion or t.tea.phase=="sip"
 Radial.update_weapon_icon(rifle_icon,battle)
 # The shared close-up nearly fills the screen with the felt. Keep both
 # direct actions in the right gutter, clear of the rightmost card and
 # the footer. Glancing away restores the ordinary full radial layout.
 var solo_closeup:bool=active and not battle and (legacy_focus and not blocked or game_focus and t.minigame_focused())
 Radial.position_circle(primary,t.hud_rect(Rect2(887,414,68,68) if solo_closeup else Radial.BATTLE_ACTION if battle else Radial.ACTION,1.,1.))
 Radial.position_circle(t.salt.toggle,t.hud_rect(Rect2(897,326,58,58) if solo_closeup else Radial.RIFLE,1.,1.))
 var dog_rect:=Rect2(897,240,58,58) if solo_closeup else Radial.DOG
 Radial.position_circle(t.dogs_button,t.hud_rect(dog_rect,1.,1.))
 if is_instance_valid(dog_status):
  var status_rect:Rect2=t.hud_rect(Rect2(862,300,93,19) if solo_closeup else Rect2(dog_rect.position.x-32,dog_rect.end.y+2,122,19),1.,1.)
  if not dog_status.get_rect().is_equal_approx(status_rect):dog_status.position=status_rect.position;dog_status.size=status_rect.size
 var label_rect:Rect2=t.hud_rect(Rect2(878,389,77,22) if solo_closeup else Radial.BATTLE_CAPTION if battle else Radial.CAPTION,1.,1.)
 if not action_caption.get_rect().is_equal_approx(label_rect):
  action_caption.position=label_rect.position;action_caption.size=label_rect.size
 t.salt.fire.visible=battle and active and not blocked
 ammo_caption.visible=t.salt.fire.visible
 if ammo_caption.visible:
  var live:="Патроны: %d"%t.salt.rounds_left()
  if ammo_caption.text!=live:ammo_caption.text=live
 var can_look:bool=not asleep and not blocked and not t.view_in_motion
 var looking_now:bool=can_look and looking
 reticle.visible=looking_now
 FPS.position_reticle(reticle,t.table_hit.get_rect())
 tool=_pick_prop() if looking_now else ""
 if not looking and not blocked and can_look and t.dog_view:tool="dog_cards"
 if active and can_look and not moving and t.is_at_table() and not battle and (not looking or tool=="desk"):tool="table_solo"
 if can_look and not moving and not battle and t.dog_view and not game_cards:
  if tool=="" or tool=="desk":tool="stand"
 if can_look and not moving and not t.dog_view and not t.night.outside and not battle:
  if tool=="" or tool=="desk" and not active:
   tool="stand" if is_instance_valid(walk) and not walk.standing() else tool
  if active and t.is_at_table() and t.has_method("can_deal_guard") and t.can_deal_guard() and (not looking or (t.solo_parked() and wanted.basis.z.dot(t.table_transform.basis.z)>cos(deg_to_rad(26.)))):tool="deal"
 # Only the selected action can be displayed. Look up fixed captions and
 # resolve its live state rather than formatting every door and allocating
 # two complete per-refresh dictionaries on every camera drag.
 var caption:Variant=CONTEXT_TEXT.get(tool)
 if tool=="int_workbench":caption="Продолжить игру"
 if tool=="int_place":caption="Разложить игру"
 var alternate:Variant=null
 if tool=="company_loan" and is_instance_valid(t.card_book_board):
  caption=t.card_book_board.campaign_safe_caption()
  if t.card_book_board.campaign_safe_open() and not t.card_book_board.campaign_has_loan():alternate="Закрыть сейф"
 if tool.begins_with("int_slot_") and is_instance_valid(t.intellectual_venue):
  caption="Убрать игру" if t.intellectual_venue.can_return_at(tool) else "Взять: "+t.intellectual_venue.title_for(tool)
  if not t.intellectual_venue.title_for(tool).is_empty():alternate="Учебник"
 var breaker:bool=is_instance_valid(t.breaker_bank) and t.breaker_bank.valid_key(tool)
 if breaker:
  caption=t.breaker_bank.caption(tool)
 elif tool in PORTAL_CONTEXT:
  if is_instance_valid(t.cozy.portals):caption=t.cozy.portals.caption(tool)
 else:
  match tool:
   "checkin":caption="Завершить смену" if t.night.finished else "Начать смену"
   "gate":caption="Закрыть калитку" if moving and walk.gate_open else "Открыть калитку"
   "dog_cards":
    caption="Разложить игру" if t._table_kit("multi").is_empty() else "Продолжить игру"
    if not t._table_kit("multi").is_empty():alternate="Забрать"
   "dog":
    caption="Погладить" if tool=="dog" and moving else ("Продолжить партию" if t._has_live_deal() or (tool=="dog_cards" and t.multi_parked()) else "Играть с Жучкой")
    if not moving:
     if tool=="dog":alternate="Погладить"
     elif t.dog_view and not game_cards:alternate="Встать"
    if tool=="dog_cards" and moving and active:alternate="Дурак" if t.multi_parked() else "Другие игры"
   "cup","kettle":
    caption=t.tea.caption()
    alternate="Выбрать напиток"
   "tea":alternate="Проверить кофе"
   "table_solo":
    caption="Разложить игру" if t._table_kit("solo").is_empty() else "Продолжить игру"
    if not t._table_kit("solo").is_empty():alternate="Забрать"
   "deal":
    if t.card_games.slots.has(t._card_slot("solo")):caption="Продолжить пасьянс"
    alternate="Забрать" if not t._table_kit("solo").is_empty() else "Встать"
   "door":
    caption=("Закрыть дверь" if t.supply.props.walk_door_open else "Открыть дверь") if moving else "Выглянуть"
    var knocking:bool=t.night.get("delivery",{}).get("phase")=="knock"
    if moving and not walk.outdoor:alternate="Принять заказ" if knocking else "Выглянуть"
    elif not moving and is_instance_valid(t.supply) and knocking:alternate="Принять заказ"
 if tool in ["int_workbench","int_place"] and not moving:alternate="Встать"
 # Preserve seated stand fallback even when a wider door target swallowed
 # the empty part of the view. This is decided before check-in overrides.
 if can_look and not moving and not battle and is_instance_valid(walk) and not walk.standing() and alternate==null and caption!=null and tool!="stand":
  alternate="Встать"
 if active and tool=="phone":
  var state:=_campaign_phone_status()
  if t.has_meta("campaign_phone_busy"):
   caption="Телефон занят";alternate=null
  elif str(state.get("phase",""))=="ringing":
   caption="Снять трубку";alternate=null
  elif bool(state.get("due_report",false)):
   caption="Отзвониться";alternate="Заказать"
  elif bool(state.get("safe_repeat",false)):
   caption="Уточнить код";alternate="Заказать"
 if waiting:
  if not tool.begins_with("int_slot_"):alternate=null
  if tool in NO_CHECKIN_CONTEXT or (tool=="dog" and not moving):caption="Начните смену!"
 if t.night.finished:
  alternate=null
  var ringing:bool=t.has_method("shift_phone_ringing") and t.shift_phone_ringing()
  if ringing and tool=="phone":caption="Снять трубку"
  if tool not in CHECKOUT_CONTEXT and not (tool=="phone" and ringing) and not breaker:
   tool="";caption=null
 # The seated contextual action can point at a deck, phone, door, etc.
 # Reserve the second action for standing; while standing these props retain
 # their normal secondary actions (including picking up a physical kit).
 if can_look and not moving and not battle and is_instance_valid(walk) and not walk.standing():
  if caption==null:
   tool="stand";caption="Встать";alternate=null
  elif tool!="stand":alternate="Встать"
 primary.visible=not blocked and caption!=null and t.tea.phase!="sip"
 secondary.visible=not blocked and alternate!=null and t.tea.phase!="sip"
 if primary.visible:
  if primary.text!=caption:primary.text=caption
  if primary.tooltip_text!=caption:primary.tooltip_text=caption
 if secondary.visible and secondary.text!=alternate:
  secondary.text=alternate;secondary.tooltip_text=secondary.text
 action_caption.visible=primary.visible
 if primary.visible:
  var line:=primary.text+"   /   "+secondary.text if secondary.visible else primary.text
  if action_caption.text!=line:action_caption.text=line
 # Give the physical solo table the same direct exit controls as old FreeCell.
 # The radial button is not a request to discard/redeal; the deal remains on felt.
 if active and (game_focus or legacy_focus and not blocked) and not battle:
  var leave_caption:String="К смене" if t.minigame_was_standing() else "Встать"
  tool="stand";primary.text=leave_caption;primary.tooltip_text=leave_caption
  primary.visible=true;primary.disabled=t.view_in_motion or t.tea.phase=="sip"
  secondary.visible=false;action_caption.visible=true;action_caption.text=leave_caption
  t.salt.toggle.visible=true
 elif primary.disabled:primary.disabled=false
 var glancing:bool=(is_instance_valid(t.card_game_host) and not t.card_spatial_focused) or (game_focus and not t.minigame_focused())
 if glancing:back.text="К смене"
 elif back.text!="‹  Обзор":back.text="‹  Обзор"
 back.visible=glancing or (not asleep and not t.view_in_motion and not modal and not supply_focus and not t.coffee_view and not t.coffee_discard_view and (game_cards or not looking) and not battle and not moving and not t.is_at_table())
 t.dogs_button.visible=active and (not blocked or game_focus)
 var reason:String=t._guard_dog_block_reason()
 t.dogs_button.disabled=not reason.is_empty()
 if is_instance_valid(dog_status):
  var compact:=""
  if t.night.dogs>0.:compact="%d с"%ceili(t.night.dogs)
  elif "енотов" in reason:compact="Еноты"
  elif "возвращается" in reason:compact="Возвращается…"
  elif "во дворе" in reason:compact="Во дворе"
  elif "выходит" in reason:compact="Выходит…"
  elif float(t.supply_stock.get("satiety",100.))<20.:compact="Голодна"
  elif not reason.is_empty():compact="Недоступна"
  dog_status.visible=t.dogs_button.visible and not compact.is_empty()
  if dog_status.text!=compact:dog_status.text=compact
 t.new_button.hide()
 if looking or battle:
  for b:Button in [t.undo_button,t.stack_button,t.reset_button]:b.hide()
  if not moving and t.title_label.text!="СТОРОЖКА":t.title_label.text="СТОРОЖКА"
 if is_instance_valid(dog_satiety):
  dog_satiety.visible=active and (not blocked or game_focus)
  var percent:="Сытость %d%%"%floori(clampf(float(t.supply_stock.satiety),0.,100.))
  if dog_satiety.text!=percent:dog_satiety.text=percent
 if is_instance_valid(walk):walk.refresh(blocked,can_look)
 if game_focus:t.reserve_minigame_controls([primary,t.salt.toggle,t.dogs_button,action_caption,dog_status,back])
 t._refresh_flashlight_button()
