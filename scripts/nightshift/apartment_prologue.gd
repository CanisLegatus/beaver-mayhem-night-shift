extends Node
## Location adapter for the introductory day. All movement/look remains on
## the apartment's existing FPS rig; the only additional camera poses are
## physically anchored bed and CRT poses. The persistent phase lives in root.
const FPS=preload("res://scripts/systems/first_person_input.gd")
const Targets=preload("res://scripts/systems/context_target_resolver.gd")
const Dialogue=preload("res://scripts/systems/dialogue_graph.gd")
const StoryData=preload("res://scripts/nightshift/apartment_story_data.gd")
const CRT=preload("res://scripts/nightshift/apartment_crt.gd")
const PHONE=preload("res://assets/jobs/guard/supply/phone-r11.glb")
const CORD=preload("res://scripts/jobs/guard_phone_cord.gd")
const LID=preload("res://scripts/systems/eyelid.gdshader")
const BED_EYE:=Vector3(-1.65,.91,-.94)
const STAND:=Vector3(-.79,0.,-.25)
const BED_YAW:=PI
const BED_PITCH:=.92
const PHONE_AT:=Vector3(-1.46,.733,4.34)
const CRT_EYE:=Vector3(-.23,1.162,-.858)
const CRT_FOV:=52.
const LOCK_NOTICE:="Мне ещё есть чем здесь заняться"
var room:Control
var crt:Node
var phone:Node3D
var handset:Node3D
var cord:MeshInstance3D
var ring:AudioStreamPlayer3D
var pickup:AudioStreamPlayer3D
var hangup:AudioStreamPlayer3D
var voice:AudioStreamPlayer
var yawn:AudioStreamPlayer
var lid:ColorRect
var lid_mat:ShaderMaterial
var subtitle:Label
var notice:Label
var notice_left:=0.
var ring_left:=0.
var call_graph:Dictionary={}
var call_state:Dictionary={}
var calling:=false
var call_age:=0.
var in_bed:=false
var bed_turn:=0.
var bed_roll:=0.
var pose_mode:=""
var pose_age:=0.
var pose_from:=Transform3D.IDENTITY
var pose_to:=Transform3D.IDENTITY
var prior_fov:=FPS.WALK_FOV
var handset_tween:Tween

func setup(owner:Control)->void:
 room=owner
 # Only the existing model's actual screen gets the text material.
 var glass:=room.art.find_child("Convex phosphor screen",true,false) as MeshInstance3D
 if _phase().is_empty():pass # legacy apartment keeps its original screen
 elif glass==null:push_error("Day 0: existing CRT glass not found")
 else:
  crt=CRT.new();add_child(crt);crt.setup(glass,_phase() in ["bed","unread"],StoryData.MAIL)
  crt.read_complete.connect(_letter_read);crt.closed.connect(_computer_closed)
 # Period Bakelite phone, actual receiver/cord and existing recorded assets.
 phone=PHONE.instantiate() as Node3D;phone.name="HomeTelephone"
 room.space.add_child(phone);phone.position=PHONE_AT;phone.rotation.y=PI*.5
 for node:MeshInstance3D in phone.find_children("*","MeshInstance3D",true,false):node.layers=4
 handset=phone.find_child("Handset",true,false) as Node3D
 cord=CORD.new();phone.add_child(cord);cord.bind_receiver(handset);cord.layers=4
 ring=room._window_voice("HomeTelephoneRing",PHONE_AT,14.,-10.);ring.unit_size=3.0
 ring.stream=preload("res://assets/audio/jobs/guard/supply/checkout_phone_ring.ogg")
 pickup=room._window_voice("HomeTelephonePickup",PHONE_AT,4.,-10.)
 pickup.stream=preload("res://assets/audio/jobs/guard/supply/phone_pickup.ogg")
 hangup=room._window_voice("HomeTelephoneHangup",PHONE_AT,4.,-10.)
 hangup.stream=preload("res://assets/audio/jobs/guard/foley/phone_hangup.ogg")
 voice=AudioStreamPlayer.new();voice.name="HomeEvoCorpVoice";voice.bus=&"SFX";voice.volume_db=-5.;room.add_child(voice)
 voice.stream=preload("res://assets/audio/jobs/guard/supply/checkout_phone_voice.ogg")
 yawn=AudioStreamPlayer.new();yawn.name="HomeWakingYawn";yawn.bus=&"SFX";yawn.volume_db=-11.;room.add_child(yawn)
 yawn.stream=preload("res://assets/jobs/guard/guard_yawn.res")
 call_graph=Dialogue.compile(StoryData.CALL_GRAPH)
 lid=ColorRect.new();lid.name="HomeOpticalEyelids";lid.mouse_filter=Control.MOUSE_FILTER_IGNORE
 lid.color=Color(0,0,0,0);lid.z_index=50;room.add_child(lid);lid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 lid_mat=ShaderMaterial.new();lid_mat.shader=LID;lid.material=lid_mat
 subtitle=_caption("HomeCallSubtitle",66,12);subtitle.z_index=60
 notice=_caption("HomeStoryNotice",120,68);notice.z_index=55
 if _phase()=="bed":
  in_bed=true;room.body.position=STAND;room.yaw=BED_YAW;room.pitch=BED_PITCH
  room._apply_look();room.camera.transform=_bed_pose();_closure(1.)
  pose_mode="initial_wake";pose_age=0.
 elif _phase()=="ringing":ring_left=.45
 else:_closure(0.)

func _caption(id:String,top:float,bottom:float)->Label:
 var label:=Label.new();label.name=id;label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 label.add_theme_font_override("font",preload("res://assets/ui/front_menu/menu-text.ttf"))
 label.add_theme_font_size_override("font_size",20)
 label.add_theme_color_override("font_color",Color("#f1dfb6"));label.add_theme_color_override("font_outline_color",Color("#132023"));label.add_theme_constant_override("outline_size",6)
 room.add_child(label);label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
 label.offset_left=54.;label.offset_right=-54.;label.offset_top=-top;label.offset_bottom=-bottom;label.hide()
 return label

func _phase()->String:return str(room.prologue_state.get("phase",""))

func _change(value:String)->void:
 room.prologue_state={"schema":1,"phase":value,"clock_hour":room._clock_hour()}
 room.prologue_changed.emit(room.prologue_state.duplicate(true))

func can_leave()->bool:return _phase() in ["","complete"]
func locked_door()->void:show_notice(LOCK_NOTICE)
func show_notice(value:String)->void:
 notice.text=value;notice.show();notice_left=3.0

func camera_owned()->bool:return in_bed or not pose_mode.is_empty() or is_computer_open() or calling
func blocks_walk()->bool:return camera_owned()
func controls_available()->bool:return pose_mode.is_empty() and not calling and not is_computer_open()
func is_computer_open()->bool:return is_instance_valid(crt) and crt.active

func _closure(value:float)->void:
 lid_mat.set_shader_parameter("closure",clampf(value,0.,1.));lid.color.a=value

func _bed_pose()->Transform3D:
 var basis:=Basis(Vector3.UP,room.yaw)*Basis(Vector3.RIGHT,room.pitch)*Basis(Vector3.BACK,bed_roll)
 return Transform3D(basis,BED_EYE+Vector3(sin(bed_turn)*.075,0.,0.))

func bed_look(delta:Vector2)->void:
 var angles:=FPS.angles_after_drag(room.yaw,room.pitch,delta)
 # Rolling alters both the eye location and the actual camera roll. The
 # limited offset keeps eyes within the pillow and out of the side wall.
 room.yaw=BED_YAW+clampf(wrapf(angles.x-BED_YAW,-PI,PI),-1.10,1.10)
 room.pitch=clampf(angles.y,-.32,1.10)
 bed_turn=clampf(bed_turn-delta.x*.01,-1.,1.)

func get_up()->bool:
 if not in_bed or not pose_mode.is_empty():return false
 room.reset_input();pose_from=room.camera.transform
 room.body.position=STAND;room.yaw=-PI*.5;room.pitch=-.10
 room._apply_look();pose_to=room.camera.transform;room.camera.transform=pose_from
 pose_mode="stand";pose_age=0.;return true

func sleep_in_bed()->bool:
 if in_bed or not pose_mode.is_empty() or calling or is_computer_open():return false
 if _phase()!="hired":
  show_notice("Не до сна пока.");return false
 room.reset_input();pose_from=room.camera.transform
 room.yaw=BED_YAW;room.pitch=BED_PITCH;bed_turn=0.;bed_roll=0.
 pose_to=_bed_pose();pose_mode="sleep";pose_age=0.;return true

func _reset_morning()->void:
 room.start_hour=9.;room.elapsed=0.;room.clock_tick=-1;room._sync_apartment_time(true)
 room.body.position=STAND;room.yaw=BED_YAW;room.pitch=BED_PITCH
 room._apply_look();in_bed=true;room.camera.transform=_bed_pose()

func open_computer()->bool:
 if not is_instance_valid(crt) or in_bed or calling or is_computer_open() or not pose_mode.is_empty():return false
 notice.hide();notice_left=0.
 room.reset_input();crt.open()
 pose_from=room.camera.transform;prior_fov=room.camera.fov
 pose_to=Transform3D(Basis.IDENTITY,CRT_EYE)
 pose_mode="computer_in";pose_age=0.;return true

func close_computer()->void:
 if is_instance_valid(crt):crt.close()

func _computer_closed()->void:
 room.reset_input();pose_from=room.camera.transform
 room._apply_look();pose_to=room.camera.transform;room.camera.transform=pose_from
 pose_mode="computer_out";pose_age=0.

func computer_tap(at:Vector2)->void:
 if not is_computer_open() or not pose_mode.is_empty():return
 var p:Vector2=room._viewport_point(at)
 crt.tap_at(room.camera.project_ray_origin(p),room.camera.project_ray_normal(p))

func computer_key(key:int)->bool:
 if not is_computer_open():return false
 return crt.key_pressed(key) if pose_mode.is_empty() else true

func _letter_read()->void:
 if _phase() not in ["bed","unread"]:return
 _change("ringing");ring_left=StoryData.LETTER_CALL_DELAY

func answer_phone()->bool:
 if _phase()!="ringing" or calling or in_bed or is_computer_open() or not pose_mode.is_empty():return false
 notice.hide();notice_left=0.
 room.reset_input();ring.stop();calling=true;call_age=0.;call_state=Dialogue.create(call_graph)
 if is_instance_valid(handset):
  pickup.play();handset_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
  handset_tween.tween_property(handset,"position",Vector3(-.034,.201,.015),.37)
  handset_tween.parallel().tween_property(handset,"rotation:z",-.44,.37)
 # Look at the actual phone on the shoe cabinet rather than a modal panel.
 pose_from=room.camera.transform
 var target:Vector3=phone.global_position+Vector3.UP*.11
 var eye:Vector3=pose_from.origin
 pose_to=Transform3D(Basis.looking_at(target-eye),eye)
 pose_mode="phone_in";pose_age=0.;return true

func _finish_call()->void:
 if not calling:return
 var view:=Dialogue.view(call_graph,call_state)
 if not Dialogue.advance(call_graph,call_state,str(view.node)):return
 calling=false;subtitle.hide();voice.stop();hangup.play()
 if is_instance_valid(handset):
  if is_instance_valid(handset_tween):handset_tween.kill()
  handset_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
  handset_tween.tween_property(handset,"position",Vector3(0,.114,-.048),.32)
  handset_tween.parallel().tween_property(handset,"rotation:z",0.,.32)
 _change("hired");pose_from=room.camera.transform;room._apply_look();pose_to=room.camera.transform;room.camera.transform=pose_from
 pose_mode="phone_out";pose_age=0.

func _step_pose(dt:float)->void:
 pose_age+=dt
 match pose_mode:
  "initial_wake":
   if pose_age<=dt+.00001:yawn.play()
   _closure(1.-smoothstep(.2,1.35,pose_age));room.camera.transform=_bed_pose()
   if pose_age>=1.55:pose_mode="";_closure(0.)
  "stand":
   room.camera.transform=pose_from.interpolate_with(pose_to,smoothstep(0.,.68,pose_age))
   if pose_age>=.68:
    in_bed=false;pose_mode="";room._apply_look()
    if _phase()=="bed":_change("unread")
  "sleep":
   room.camera.transform=pose_from.interpolate_with(pose_to,smoothstep(0.,.70,pose_age));_closure(smoothstep(.35,1.25,pose_age))
   if pose_age>=1.55:
    _reset_morning();pose_mode="morning_wake";pose_age=0.;yawn.play()
  "morning_wake":
   room.camera.transform=_bed_pose();_closure(1.-smoothstep(.25,1.50,pose_age))
   if pose_age>=1.55:
    _closure(0.);pose_mode="";_change("complete")
  "computer_in","computer_out","phone_in","phone_out":
   var t:=smoothstep(0.,.42,pose_age)
   room.camera.transform=pose_from.interpolate_with(pose_to,t)
   if pose_mode=="computer_in":room.camera.fov=lerpf(prior_fov,CRT_FOV,t)
   if pose_mode=="computer_out":room.camera.fov=lerpf(CRT_FOV,prior_fov,t)
   if pose_age>=.42:pose_mode=""

func tick(dt:float)->void:
 if room.preparing or room.input_paused or room.exiting:return
 if notice_left>0.:
  notice_left-=dt
  if notice_left<=0.:notice.hide()
 if not pose_mode.is_empty():_step_pose(dt)
 elif is_computer_open():room.camera.transform=pose_to
 elif in_bed:
  bed_roll=lerpf(bed_roll,bed_turn*.28,1.-exp(-dt*7.))
  room.camera.transform=_bed_pose()
 if is_instance_valid(cord):cord.refresh()
 if _phase()=="ringing" and not calling:
  ring_left-=dt
  if ring_left<=0.:
   ring.play();ring_left=ring.stream.get_length()+2.
 if calling and pose_mode.is_empty():
  var view:=Dialogue.view(call_graph,call_state)
  if not bool(view.presented):
   if Dialogue.claim_line(call_state,str(view.node),int(view.serial)):
    voice.play();subtitle.text="EvoCorp: "+str(view.text);subtitle.show()
  call_age+=dt
  if call_age>=float(view.duration):_finish_call()

func candidate_rows()->Dictionary:
 if not controls_available() or in_bed:return {}
 var rows:Dictionary={}
 if is_instance_valid(crt):rows["computer"]=[CRT.SCREEN_CENTER,.23]
 if _phase() in ["unread","ringing","hired"]:rows["bed"]=[Vector3(-1.65,.70,-.21),.55]
 if _phase()=="ringing" and is_instance_valid(phone):rows["home_phone"]=[phone.global_position+Vector3.UP*.08,.14]
 return rows

func shapes(key:String)->Array:
 match key:
  "computer":
   return [Targets.box(Transform3D(Basis.IDENTITY,Vector3.ZERO),AABB(Vector3(-.49,.97,-1.27),Vector3(.51,.40,.10)),.045)]
  "bed":return [Targets.box(Transform3D(Basis.IDENTITY,Vector3.ZERO),AABB(Vector3(-2.24,0.,-1.30),Vector3(1.18,.92,2.18)),.055)]
  "home_phone":return [Targets.mesh_box(phone,.045)]
 return []

func _exit_tree()->void:
 # The old recording may still be playing when the player parks the story in
 # the menu, so explicitly return all added players to the audio server.
 if is_instance_valid(handset_tween):handset_tween.kill()
 for player in [ring,pickup,hangup,voice,yawn]:
  if is_instance_valid(player):player.stop();player.stream=null
