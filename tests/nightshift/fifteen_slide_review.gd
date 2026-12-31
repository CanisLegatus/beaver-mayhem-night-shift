extends SceneTree
# Actual asynchronous intellectual host, real 3D surface and InputEvent taps/drags.
# Capture the SFX mix, not just stream assignments, and projected board frames.
const Provider=preload("res://scripts/intellectual/mechanical/provider.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
var host
var surface
var camera:Camera3D
var region:Control
var captured:=PackedVector2Array()
var probe:AudioEffectCapture
var bus:=-1
var checks:=0
var active:=false
var capture_dir:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1;print("FIFTEEN_CHECK ",label," = ",ok)
 if not ok:printerr("FAIL FIFTEEN ",label);quit(1)
 return ok
func drain()->void:
 if is_instance_valid(probe):
  var n:=probe.get_frames_available()
  if n>0:captured.append_array(probe.get_buffer(n))
func frames(n:=2)->void:
 for i in n:await process_frame;drain()
func wait_idle()->void:
 var deadline:=Time.get_ticks_msec()+8000
 while (host.busy() or surface._fifteen_pending or surface._fifteen_animating or not surface._fifteen_queued.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame;drain()
 await frames(3)
func snap(name:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if not image.is_empty():image.save_png(capture_dir.path_join(name+".png"))
func on_input(e:InputEvent)->void:
 if e is InputEventScreenTouch:
  if e.pressed:active=host.pointer_press(e.position)
  elif active:host.pointer_release(e.position,90);active=false
 elif e is InputEventScreenDrag and active:host.pointer_drag(e.position,e.relative)
 region.accept_event()
func touch(p:Vector2,pressed:bool)->void:
 var ev:=InputEventScreenTouch.new();ev.index=12;ev.position=p;ev.pressed=pressed
 Input.parse_input_event(ev);Input.flush_buffered_events()
func drag(p:Vector2,relative:Vector2)->void:
 var ev:=InputEventScreenDrag.new();ev.index=12;ev.position=p;ev.relative=relative
 Input.parse_input_event(ev);Input.flush_buffered_events()
func plan_for(horizontal:bool,line:=false)->Dictionary:
 for a in Provider.legal_actions(host.record.state):
  var p:Dictionary=surface._fifteen_plan_for(int(a.args[0]))
  if not p.is_empty() and (absf(p.axis.x)>.5)==horizontal and (not line or p.ids.size()>1):return p
 return {}
func pos_of(plan:Dictionary,ratio:=0.,cross:=0.)->Vector2:
 var tile:Node3D=surface._moving_parts["tile:%d"%int(plan.action.args[0])]
 var cross_axis:=Vector3(-plan.axis.z,0,plan.axis.x)
 var at:Vector3=tile.position
 if ratio!=0. or cross!=0.:
  at=surface._destinations["tile:%d"%int(plan.action.args[0])]+(plan.axis*ratio+cross_axis*cross)*surface._board_cell
 return camera.unproject_position(surface.to_global(at+Vector3.UP*.009))
func same_goal()->bool:
 for id:String in surface._destinations:
  if surface._moving_parts[id].position.distance_to(surface._destinations[id])>.0002:return false
 return true
func move_drag(plan:Dictionary,ratio:float,cross:float=0.)->void:
 var a:=pos_of(plan);var b:=pos_of(plan,ratio,cross)
 touch(a,true)
 for i in range(1,5):
  drag(a+(b-a)*float(i)/4.,(b-a)/4.);await frames(1)
func valid_move(plan:Dictionary,label:String,frame_name:="")->bool:
 if not ck(not plan.is_empty(),label+" legal plan"):return false
 var before:int=host.record.state.moves;var id:String=plan.ids[0]
 var node:Node3D=surface._moving_parts[id];var origin:Vector3=surface._destinations[id]
 var finger_start:=pos_of(plan);var finger_end:=pos_of(plan,.66)
 var count:int=plan.ids.size()
 await move_drag(plan,.66)
 var preview:Vector3=node.position
 if not ck((preview-origin).dot(plan.axis)>surface._board_cell*.50 and absf(preview.y-origin.y)<.00001,label+" finger-following flat preview"):return false
 for other:String in plan.ids:
  if not ck((surface._moving_parts[other].position-surface._destinations[other]).is_equal_approx(preview-origin),label+" all row tiles move together"):return false
 if not frame_name.is_empty():await snap(frame_name+"-preview")
 touch(finger_end,false)
 if not ck(node.position.distance_to(preview)<.0002,label+" no snap on release"):return false
 var prior:float=(node.position-origin).dot(plan.axis)
 var deadline:=Time.get_ticks_msec()+8000
 while (host.busy() or surface._fifteen_pending or surface._fifteen_animating) and Time.get_ticks_msec()<deadline:
  await frames(1)
  var now:float=(node.position-origin).dot(plan.axis)
  if not ck(now+surface._board_cell*.025>=prior and now<=surface._board_cell*1.01 and absf(node.position.y-origin.y)<.00001,label+" no backwards jump or lift"):return false
  prior=now
 if not ck(host.record.state.moves==before+count and same_goal() and Provider.validate(host.record.state),label+" exact legal move count and committed target"):return false
 await frames(3)
 if not frame_name.is_empty():await snap(frame_name+"-settled")
 return true
func _test()->void:
 Input.emulate_mouse_from_touch=false
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
 root.size=Vector2i(1200,540)
 bus=AudioServer.get_bus_index("SFX")
 if bus<0:AudioServer.add_bus();bus=AudioServer.bus_count-1;AudioServer.set_bus_name(bus,"SFX")
 probe=AudioEffectCapture.new();probe.buffer_length=3.;AudioServer.add_bus_effect(bus,probe)
 var room:=Node3D.new();root.add_child(room)
 camera=Camera3D.new();room.add_child(camera);camera.position=Vector3(0,.66,.42);camera.look_at(Vector3(0,.015,0));camera.current=true;camera.fov=52.
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#282a25")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_energy=.75;room.add_child(env)
 var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-66,-30,0);key.light_energy=.78;room.add_child(key)
 var board:=MeshInstance3D.new();var mesh:=BoxMesh.new();mesh.size=Vector3(1.05,.08,.92);board.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#4a382c");mat.roughness=.91;board.material_override=mat;room.add_child(board);board.position.y=-.068
 var store:=Store.fresh();var record:=Store.create(store,"guard","workbench","fifteen",9027)
 record.state=Provider.new_game("fifteen","4x4",9027);record.variant="4x4"
 host=Host.new();host.setup(store,record.id,room,camera,Vector2(.74,.58));root.add_child(host)
 var deadline:=Time.get_ticks_msec()+10000
 while not host._ready_session and Time.get_ticks_msec()<deadline:await frames(1)
 if not ck(host._ready_session and is_instance_valid(host.surface),"actual async host and physical board"):return
 surface=host.surface
 region=Control.new();region.mouse_filter=Control.MOUSE_FILTER_STOP;root.add_child(region)
 region.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);region.gui_input.connect(on_input)
 await frames(5)
 if not ck(surface._fifteen_slide.stream!=null and surface._fifteen_contact.stream!=null and surface._fifteen_slide.bus=="SFX","recorded wooden slide and contact loaded, real SFX bus"):return
 var p:=plan_for(true)
 if not await valid_move(p,"horizontal","01-horizontal"):return
 p=plan_for(false)
 if not await valid_move(p,"vertical","02-vertical"):return
 var old:int=record.state.moves
 p=plan_for(true)
 var end:=pos_of(p,-.75);await move_drag(p,-.75);touch(end,false);await wait_idle()
 if not ck(record.state.moves==old and same_goal(),"opposite swipe rejected; no move"):return
 p=plan_for(false);end=pos_of(p,.65,.82);await move_drag(p,.65,.82);touch(end,false);await wait_idle()
 if not ck(record.state.moves==old and same_goal(),"diagonal swipe rejected; no move"):return
 # Short legal-direction drag must ease back, not snap to original.
 p=plan_for(true);end=pos_of(p,.18);await move_drag(p,.18)
 var first:String=p.ids[0];var preview:Vector3=surface._moving_parts[first].position
 touch(end,false)
 if not ck(surface._moving_parts[first].position.distance_to(preview)<.0002,"short swipe rollback begins from actual preview"):return
 await wait_idle()
 if not ck(record.state.moves==old and same_goal(),"short swipe rollback no count"):return
 # A multi-tile line remains a single user action with the original moved
 # tile count (each tile shifts one cell, not a jump across the whole row).
 p=plan_for(true,true)
 if p.is_empty():p=plan_for(false,true)
 if not await valid_move(p,"multi-tile line","03-line"):return
 # Tap then a rapid second tap while the accepted group is still sliding.
 p=plan_for(false);var first_at:=pos_of(p);old=record.state.moves
 var first_count:int=p.ids.size()
 touch(first_at,true);touch(first_at,false)
 deadline=Time.get_ticks_msec()+8000
 while record.state.moves==old and Time.get_ticks_msec()<deadline:await frames(1)
 if not ck(record.state.moves==old+first_count,"tap emitted exactly one move"):return
 if not ck(surface._fifteen_animating,"first tap still visually settling"):return
 p=plan_for(true);var queue_at:=pos_of(p);var queue_count:int=p.ids.size()
 touch(queue_at,true);touch(queue_at,false)
 if not ck(not surface._fifteen_queued.is_empty(),"rapid tap buffered without snapping in-flight piece"):return
 await wait_idle()
 if not ck(record.state.moves==old+first_count+queue_count and same_goal(),"rapid queue committed exactly once"):return
 # Host rejection adapter semantics: return from a preview, with no stale
 # move, no double action and no sudden restore. Same call is used on async reject.
 p=plan_for(false);end=pos_of(p,.60);await move_drag(p,.60)
 var rejected_before:int=record.state.moves;first=p.ids[0];preview=surface._moving_parts[first].position
 surface.cancel_move_preview()
 if not ck(surface._moving_parts[first].position.distance_to(preview)<.0002,"worker rejection callback does not snap"):return
 await wait_idle()
 if not ck(record.state.moves==rejected_before and same_goal(),"rejection rolls back without committing"):return
 if not ck(surface.fifteen_audio_moves==5,"one recorded stop per five accepted moves; no rejected gesture sound"):return
 var restored:Dictionary=Store.restore(store)
 if not ck(restored.instances[record.id].state==record.state and Provider.validate(restored.instances[record.id].state),"save restore exact board and moves"):return
 await create_timer(.4).timeout;drain()
 var peak:=0.;var power:=0.
 for sample in captured:peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)));power+=sample.length_squared()*.5
 var rms:=sqrt(power/maxf(1.,captured.size()))
 print("FIFTEEN_AUDIO frames=",captured.size()," peak=",peak," rms=",rms," rate=",AudioServer.get_mix_rate())
 if not ck(captured.size()>1000 and peak>.015 and rms>.0007,"real mixed audio output captured, non-silent"):return
 if not capture_dir.is_empty():
  var bytes:=PackedByteArray();bytes.resize(captured.size()*4)
  for i in captured.size():
   bytes.encode_s16(i*4,roundi(clampf(captured[i].x,-1.,1.)*32767.))
   bytes.encode_s16(i*4+2,roundi(clampf(captured[i].y,-1.,1.)*32767.))
  var wav:=AudioStreamWAV.new();wav.format=AudioStreamWAV.FORMAT_16_BITS;wav.mix_rate=int(AudioServer.get_mix_rate());wav.stereo=true;wav.data=bytes
  wav.save_to_wav(capture_dir.path_join("fifteen-live-sfx"))
 AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
 host.queue_free();region.queue_free();room.queue_free();await frames(6)
 print("NIGHT_SHIFT_FIFTEEN_PHYSICAL_AUDIO_OK ",checks)
 quit(0)
