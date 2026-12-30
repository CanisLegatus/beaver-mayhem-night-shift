extends SceneTree
## Deterministic visual QA, in the real shift scene; pose requests only affect this test instance.
## godot --rendering-method gl_compatibility -s res://tests/art/capture_night_cast.gd -- capture=/tmp/frames
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
var dir:=""
var failures:=0
func _initialize()->void:_run.call_deferred()

func take(t,label:String,unit:Node3D,front:Vector3,distance:float,height:float)->void:
 var skels=unit.find_children("*","Skeleton3D",true,false)
 if skels.is_empty():push_error("No rig: "+label);failures+=1;return
 var rig:Skeleton3D=skels[0];var i:=rig.find_bone("head")
 if i<0:push_error("No head bone: "+label);failures+=1;return
 var center:Vector3=rig.to_global(rig.get_bone_global_pose(i).origin)+Vector3.UP*height
 var pose:Transform3D=rig.global_transform*rig.get_bone_global_pose(i)*rig.get_bone_global_rest(i).affine_inverse()
 # The bind-space nose landmark is on actual original skin, not an
 # inferred actor root axis. Pose it using the head bone (skin transform).
 var nose_bind:=Vector3(.299,1.49,0.) if label=="14-courier" else Vector3(.202,1.54,0.) if label=="13-thief" else Vector3(0.,.273,-.478) if label=="12-raccoon" else Vector3(.382,.515,-.026)
 var nose:Vector3=pose*nose_bind
 var facing:Vector3=pose.basis*front;facing.y=0.;facing=facing.normalized()
 center=center.lerp(nose,.38)
 print("VISIBLE_NOSE ",label," ",nose," facing ",facing)
 print("HEAD AXIS ",label," center ",center," front ",facing," pose ",pose.origin)
 var eye:Vector3=center+facing.rotated(Vector3.UP,.20)*distance+Vector3.UP*distance*.13
 if label=="11-zhuchka":
  eye=Vector3(1.34,.98,-1.94)
 if (eye-nose).dot(facing)<=.05:push_error("Behind head: "+label);failures+=1;return
 if not unit.is_visible_in_tree():push_error("Actor hidden: "+label);failures+=1;return
 t.camera.global_position=eye;t.camera.look_at(center,Vector3.UP);t.camera.fov=52.
 if DisplayServer.get_name()=="headless":print("POSE ONLY ",label," center ",center," eye ",eye);return
 await process_frame;await RenderingServer.frame_post_draw;await process_frame;await RenderingServer.frame_post_draw
 if t.camera.global_position.distance_to(eye)>.001:push_error("Camera overridden: "+label);failures+=1;return
 var image:Image=t.viewport.get_texture().get_image()
 if not image or image.is_empty() or image.save_png(dir.path_join(label+".png"))!=OK:
  push_error("Could not save framebuffer: "+label);failures+=1
 else:print("GAME VIEWPORT ",label," ",image.get_size())

func _run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):dir=arg.trim_prefix("capture=")
 if not dir.is_empty():DirAccess.make_dir_recursive_absolute(dir)
 if DisplayServer.get_name()!="headless" and dir.is_empty():quit(2);return
 root.size=Vector2i(1280,720)
 var hand:=Watch.create_shift(0,23);hand.night.raids=[];hand.night.radio={};hand.night.chatter=[];hand.night.raccoons=R.seed_state(int(hand.night.seed),8,2.)
 var t:=Table.new();root.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_cmd):pass,false);await process_frame
 if not Context.checked_in(t):quit(2);return
 t.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 if is_instance_valid(t.head_look):
  t.head_look.set_process(false)
  if is_instance_valid(t.head_look.walk):t.head_look.walk.set_physics_process(false)
 t.power_grid.state.mask=511;t._sync_breaker_bank(true);t._refresh_environment()
 hand.night.seconds=35.;t.weather.observe(hand.night.seconds);t._refresh_environment()
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 var dog:Node3D=t.cozy.dog
 await take(t,"11-zhuchka",dog,Vector3.RIGHT,.63,.035)
 var c=t.raccoons;c.state.phase="active";c.state.last=float(hand.night.seconds)
 for a in c.state.actors:a.phase="yard";a.pos=Vector3(float(a.side)*(1.8+float(a.id%6)*.6),.04,-6.8-float(a.id%5)*1.1);a.next=0.
 c.advance(.02)
 await take(t,"12-raccoon",c.actors[0].node,Vector3.FORWARD,.73,.02)
 var thief:Node3D=t.yard.thief;thief.show();thief.global_position=Vector3(.4,.02,-9.)
 await take(t,"13-thief",thief,Vector3.RIGHT,1.30,.06);thief.hide()
 var courier:Node3D=t.supply.props.courier;courier.show();courier.global_position=Vector3(1.,.04,-8.5)
 await take(t,"14-courier",courier,Vector3.RIGHT,1.16,.11);courier.hide()
 t.queue_free();await process_frame;quit(failures)
