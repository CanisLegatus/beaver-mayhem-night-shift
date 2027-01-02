extends SceneTree
# Native screenshots of the actual application entry and physical room.
var game:Control
var room:Control
var failed=0
var out:String
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->bool:
 print("APT ART ", "PASS " if ok else "FAIL ",what)
 if not ok:failed+=1
 return ok
func frames(n:=4)->void:
 for i in range(n):
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func shot(name:String)->void:
 await frames(2)
 if DisplayServer.get_name()=="headless":return
 var img=root.get_texture().get_image()
 if not check(img!=null and not img.is_empty(),"root rendered frame "+name):return
 check(img.save_png(out.path_join(name+".png"))==OK,"saved actual frame "+name+" "+str(img.get_size()))
 print("APT ART metric ",name," draws=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," primitives=",room.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)," vram=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
func click_button(b:Button)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.position=point;event.global_position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func touch_button(b:Button,index:=7)->void:
 var point:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=point;event.index=index;event.pressed=pressed
  root.push_input(event,true)
  await process_frame
func place(pos:Vector3,target:Vector3)->void:
 room.body.position=pos
 var eye=pos+Vector3.UP*room.EYE
 var d=(target-eye).normalized()
 room.yaw=atan2(-d.x,-d.z)
 room.pitch=asin(d.y)
 room._apply_look()
 await physics_frame
 await frames(2)
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://apartment-art"
 DirAccess.make_dir_recursive_absolute(out)
 game=load("res://scenes/main.tscn").instantiate()
 game.saving_allowed=false
 root.add_child(game)
 await frames(6)
 # This regression starts an established profile; Day 0 has its own live route.
 game.profile_started=true
 var new:Button=game.menu.find_child("NewShift",true,false)
 if not check(new!=null and not new.disabled,"real NewShift entry"):quit(1);return
 await click_button(new)
 var apartment_deadline:=Time.get_ticks_msec()+60000
 while game.mode!="apartment" and Time.get_ticks_msec()<apartment_deadline:await process_frame
 if not check(game.mode=="apartment" and is_instance_valid(game.home_room),"actual standalone apartment reached"):quit(1);return
 room=game.home_room
 # Same camera and time on both revisions. Only scope bedroom objects.
 room.configure(1,false,"day")
 await place(Vector3(0.,0.,1.33),Vector3(0.,1.24,-1.85))
 await shot("01_room_day")
 await place(Vector3(.99,0.,-.88),Vector3(-.26,1.08,-1.30))
 await shot("02_desk_day")
 await place(Vector3(.02,0.,.70),Vector3(-1.68,.74,-.45))
 await shot("03_bed_day")
 await place(Vector3(1.09,0.,-.16),Vector3(1.71,1.35,-.84))
 await shot("04_books_day")
 await place(Vector3(-.69,0.,.20),Vector3(-1.46,1.86,-1.825))
 await shot("05_clock_day")
 await place(Vector3(.02,0.,.70),Vector3(1.75,1.05,1.13))
 await shot("06_wardrobe_day")
 room.configure(1,false,"night")
 await place(Vector3(0.,0.,1.33),Vector3(0.,1.24,-1.85))
 await shot("07_room_night")
 await place(Vector3(.99,0.,-.88),Vector3(-.26,1.08,-1.30))
 await shot("08_desk_night")
 # Preserve exact bedroom collision envelopes and actual gameplay state.
 var wanted=[Vector3(-1.65,.46,-.21),Vector3(.02,.40,-1.42),Vector3(.18,.42,-.64),Vector3(1.956,1.08,-.84),Vector3(1.75,1.,1.22),Vector3(-1.75,.27,1.25)]
 var old_shapes=[Vector3(1.18,.92,2.18),Vector3(1.44,.81,.70),Vector3(.46,.84,.48),Vector3(.48,2.16,1.08),Vector3(1.06,2.00,.82),Vector3(.69,.56,.64)]
 for i in wanted.size():
  var found:=false
  for b in room.art.find_children("*","StaticBody3D",false,false):
   if b.position.distance_to(wanted[i])<.001:
    var sh=b.get_child(0).shape
    if sh is BoxShape3D and sh.size.distance_to(old_shapes[i])<.001:found=true
  check(found,"exact original furniture proxy "+str(i))
 for id in ["BedroomBedAuthored","BedroomWorkstationAuthored","BedroomClockAuthored"]:
  var model=room.art.find_child(id,false,false)
  check(is_instance_valid(model),"actual authored model "+id)
  if not model:continue
  var normals=0;var textured=0
  for m in model.find_children("*","MeshInstance3D",true,false):
   for j in m.mesh.get_surface_count():
    var material=m.get_active_material(j)
    if material is StandardMaterial3D:
     if material.albedo_texture:textured+=1
     if material.normal_enabled and material.roughness_texture and material.ao_enabled:normals+=1
  check(normals>=1 and textured>=2,"real imported PBR textures and AO "+id+" "+str(normals)+"/"+str(textured))
 var angle_before:float=room.art.hour_hand.rotation.z
 room.art.update_clock(3.25,123.)
 check(not is_equal_approx(room.art.hour_hand.rotation.z,angle_before),"existing clock hands rotate on actual time updates")
 await place(Vector3(-.72,0.,.86),room.newspaper_model.global_position+Vector3.UP*.012)
 check(room._context_target(room.surface.size*.5)=="newspaper","real newspaper ray after furniture remodel")
 check(room.interact() and room.has_open_newspaper(),"actual physical newspaper still opens")
 await frames(3)
 room.close_newspaper();await frames(3)
 check(not room.has_open_newspaper() and room.newspaper_model.visible,"newspaper stays on original bedside surface")
 print("BEDROOM_REVIEW_DONE ",failed)
 quit(failed)
