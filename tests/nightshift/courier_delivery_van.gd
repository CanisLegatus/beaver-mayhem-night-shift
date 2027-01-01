extends SceneTree
# Real production guard supply ledger and props. Only time and the player's
# reachable camera pose are fixture-controlled; all route/appearance/audio
# use the same mounted game nodes and the real mobile renderer.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class SoundFixture extends RefCounted:
 var muted:=false
class GameFixture extends RefCounted:
 var mode:="jobs"
 var sound:=SoundFixture.new()
class BoardFixture extends RefCounted:
 var game:=GameFixture.new()
class PageFixture extends Control:
 var page:="shift"
 var board:=BoardFixture.new()
var checks:=0
var failed:=0
var capture:=""
var t:Control
var p
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL delivery van: ",label)
 else:print("PASS delivery van: ",label)
func at_tick(tick:float)->void:
 var phase:String=t.night.delivery.phase
 var span:float=t.night.delivery.until-t.night.delivery.phase_at
 t.night.seconds=t.night.delivery.phase_at+span*tick/(8. if phase=="approach" else 6.)
 t.supply.advance(0.,false);p._process(0.016)
func aim(pos:Vector3,target:Vector3)->void:
 var h=t.head_look;var w=h.walk
 w._reset_motion(pos);w.active=true;w.suspended=false;w._set_outdoor(true)
 var eye:Vector3=w.body.position+Vector3.UP*w.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;t.camera.fov=65.;h.looking=true;h.wanted=pose;h._angles(pose.basis);h.refresh()
func shot(label:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 for i in 2:await process_frame
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(capture.path_join(label+".png"))==OK,"actual native Godot screenshot "+label)
func triangle_stats(node:Node3D)->Dictionary:
 var tris:=0;var surfaces:=0;var meshes:=0
 for n:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null:continue
  meshes+=1
  for i in n.mesh.get_surface_count():
   var ar:=n.mesh.surface_get_arrays(i)
   if ar[Mesh.ARRAY_VERTEX] is PackedVector3Array:
    var indices:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
    tris+=(indices.size() if not indices.is_empty() else ar[Mesh.ARRAY_VERTEX].size())/3
   surfaces+=1
 return {"triangles":tris,"surfaces":surfaces,"meshes":meshes}
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=");DirAccess.make_dir_recursive_absolute(capture)
 var host:=PageFixture.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var state:=Watch.create_shift(0,13)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 250,func(_delta):return true])
 t.setup(state,func(_action):pass,false);await process_frame
 p=t.supply.props
 ck(Context.checked_in(t),"actual production guard check-in")
 ck(is_instance_valid(p.car) and p.car_wheels.size()==4 and is_instance_valid(p.car_door),"actual courier-only GLB with four historic wheel pivots and hinged door")
 var metrics:=triangle_stats(p.car)
 print("COURIER_VAN_GEOMETRY ",JSON.stringify(metrics))
 ck(metrics.triangles<24000 and metrics.surfaces<=34,"bounded new vehicle geometry")
 ck(p.car.scene_file_path.ends_with("delivery_van_r1.glb"),"courier uses new model")
 ck(is_instance_valid(p.vehicle_voice) and p.vehicle_voice.get_parent()==p.car and p.vehicle_voice.position==Vector3(1.13,.53,0.) and p.speakers.size()==3,"separate engine emitter physically follows car; existing pool unchanged")
 ck(not p.vehicle_voice.playing and not p.car.visible,"silent idle and hidden car")
 ck(p.sound_cache.vehicle_approach.resource_path.ends_with("road_car_1.ogg") and p.sound_cache.vehicle_departure.resource_path.ends_with("road_car_2.ogg"),"both actual credited OGG recordings preloaded")
 for key:String in ["vehicle_approach","vehicle_departure"]:
  var play:AudioStreamPlayback=p.sound_cache[key].instantiate_playback()
  play.start(.9 if key=="vehicle_approach" else 2.0)
  var samples:PackedVector2Array=play.call("mix_audio",1.0,512);play.stop()
  var energy:=0.
  for sample:Vector2 in samples:energy+=sample.length_squared()
  ck(not samples.is_empty() and energy>0.001,"real decoded nonzero field recording "+key)
 var items:=Stock.make_counts(t.supply_stock);items.tea=1
 ck(Stock.place(t.supply_stock,t.night,items,true,func():return 250,func(_d):return true)==Stock.EXPRESS_SECONDS,"actual supply ledger order unchanged")
 t.night.seconds=t.night.delivery.until;t.supply.advance(0.,false)
 ck(t.night.delivery.phase=="approach" and p.car.visible and t.night.delivery.until-t.night.delivery.phase_at==8.,"original transit/approach timing")
 at_tick(.25)
 ck(p.vehicle_voice.playing and p.vehicle_audio_phase=="approach" and p.vehicle_voice.bus==p.outside_audio_bus,"approach begins actual 3D voice on exterior bus")
 var source_start:Vector3=p.vehicle_voice.global_position
 var rot:float=p.car_wheels[0].rotation.z
 var starts:int=p.vehicle_audio_starts
 at_tick(1.7)
 ck(p.car.position.x<p._car_entry().x and p.car.position.x>p.CAR_STOP.x and p.vehicle_voice.global_position.distance_to(source_start)>.7,"emitter translates with approaching vehicle")
 ck(not is_equal_approx(rot,p.car_wheels[0].rotation.z) and p.vehicle_audio_starts==starts,"original rolling wheel animation; no retrigger during approach")
 host.board.game.sound.muted=true;p._process(.016)
 ck(not p.vehicle_voice.playing,"mute stops active moving engine")
 host.board.game.sound.muted=false;at_tick(1.9)
 ck(p.vehicle_voice.playing and p.vehicle_audio_starts==starts+1,"unmute resumes remaining drive without new player")
 if not capture.is_empty() and "--capture-approach" in OS.get_cmdline_user_args():
  aim(Vector3(.10,.032,5.05),p.car.global_position+Vector3.UP*1.1)
  await shot("01_approach")
 at_tick(3.2)
 ck(p.car.position.is_equal_approx(p.CAR_STOP) and not p.vehicle_voice.playing and p.courier.visible,"engine quiet at physical stop, real courier dismounts")
 ck(absf(p.car_door.rotation.y)>.10,"existing real driver door opens")
 at_tick(7.84)
 ck(absf(p.car_door.rotation.y)<.001,"original approach finishes with fully closed hinged door")
 t.night.seconds=t.night.delivery.until;t.supply.advance(0.,false);p._process(.016)
 ck(t.night.delivery.phase=="knock" and p.car.position.is_equal_approx(p.CAR_STOP) and not p.vehicle_voice.playing,"doorstep phase unchanged, no engine loop")
 if not capture.is_empty():
  aim(Vector3(-.25,.032,2.52),p.car.global_position+Vector3.UP*1.02)
  await shot("02_actual_delivery_front")
  aim(Vector3(5.04,.032,2.1),p.car.global_position+Vector3.UP*1.12)
  await shot("03_actual_delivery_rear")
 ck(Stock.open_door(t.night) and Stock.accept(t.supply_stock,t.night),"original actual delivery acceptance")
 t.supply.advance(0.,false);p._process(.016)
 at_tick(3.75)
 ck(not p.vehicle_voice.playing,"courier walking to car remains silent motor")
 at_tick(4.65)
 var away_start:Vector3=p.vehicle_voice.global_position
 var depart_count:int=p.vehicle_audio_starts
 ck(p.vehicle_voice.playing and p.vehicle_audio_phase=="departure" and p.vehicle_voice.stream==p.sound_cache.vehicle_departure,"recorded departure starts only near drive-off")
 at_tick(5.3)
 ck(p.car.position.x>p.CAR_STOP.x and p.vehicle_voice.global_position.distance_to(away_start)>.7 and p.vehicle_audio_starts==depart_count,"departing engine follows original route without repeats")
 at_tick(5.92)
 ck(not p.vehicle_voice.playing,"engine fades away outside perimeter")
 t.night.seconds=t.night.delivery.until;t.supply.advance(0.,false);p._process(.016)
 ck(t.night.delivery.is_empty() and not p.car.visible and not p.vehicle_voice.playing,"idle cleanup retains no active sound")
 host.queue_free();await process_frame;await process_frame
 print("COURIER_DELIVERY_VAN ",checks-failed,"/",checks)
 quit(int(failed>0))
