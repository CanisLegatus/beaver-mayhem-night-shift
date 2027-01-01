extends SceneTree
## Real menu -> technical day 2 -> mounted pre-checkin yard. Prove the repaired
## render mesh differs only in the two intentionally coplanar shutter
## recesses while live colliders still use original triangles.
const Fix=preload("res://scripts/nightshift/art/environment/garage_recess.gd")
const BASE=preload("res://assets/jobs/guard/supply/rear_yard_extensions.glb")
var checks:=0
var failed:=0
var out:=""
func _initialize()->void:run.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL garage recess: ",label)
 else:print("PASS garage recess: ",label)
func frames(n:=3)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func wait_for(pred:Callable,ms:=90000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return pred.call()
func tap(c:Control)->void:
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new();event.index=0;event.pressed=pressed
  event.position=c.get_global_rect().get_center();root.push_input(event,true)
  await process_frame
 await process_frame
func shot(t:Control,label:String)->void:
 await frames(3)
 if DisplayServer.get_name()=="headless" or out.is_empty():return
 var im:=root.get_texture().get_image()
 ck(im!=null and not im.is_empty() and im.save_png(out.path_join(label+".png"))==OK,"native screenshot "+label)
func front(verts:PackedVector3Array,side:Array)->float:
 var direction:=float(side[5]);var x:=-INF*direction
 for v in verts:
  if v.y<.10 or v.y>.41 or v.z<float(side[3]) or v.z>float(side[4]):continue
  if v.x*direction>x*direction:x=v.x
 return x
func run()->void:
 root.size=Vector2i(960,432)
 out=OS.get_environment("NS_GARAGE_CAPTURE_DIR")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 Input.emulate_mouse_from_touch=false
 var game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 if not await wait_for(func():return is_instance_valid(game.menu)):ck(false,"real front menu");quit(1);return
 await frames(3)
 await tap(game.menu.find_child("TechnicalMenu",true,false))
 await tap(game.menu.find_child("TestDay2",true,false))
 if not await wait_for(func():return game.mode=="shift" and is_instance_valid(game.table)):ck(false,"real test shift");quit(1);return
 var t:Control=game.table
 ck(t.checkin_waiting(),"pre-checkin Day 2 mounted")
 var props=t.supply.props
 var rear:Node3D=props.rear_extensions
 var original:=BASE.instantiate() as Node3D
 var total:=0
 var parts:Array[MeshInstance3D]=[]
 var new_meshes:Array[Mesh]=[]
 var old_meshes:Array[Mesh]=[]
 for side:Array in Fix.SIDES:
  var name_:String=side[0]
  var node:=rear.find_child(name_,true,false) as MeshInstance3D
  var old:=original.find_child(name_,true,false) as MeshInstance3D
  ck(is_instance_valid(node) and node.has_meta(Fix.REPAIRED),"repair mounted "+name_)
  if not is_instance_valid(node):continue
  parts.append(node);new_meshes.append(node.mesh);old_meshes.append(old.mesh)
  var a:=old.mesh.surface_get_arrays(0);var b:=node.mesh.surface_get_arrays(0)
  var va:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var vb:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
  var valid:=va.size()==vb.size();var changed:=0;var f:=0
  for i in va.size():
   var want:=Vector3(float(side[5])*Fix.CLEARANCE,0,0) if Fix.selected(va[i],side) else Vector3.ZERO
   if not want.is_zero_approx():changed+=1
   if not (vb[i]-va[i]).is_equal_approx(want) and (vb[i]-va[i]-want).length()>1.e-5:f+=1
  total+=changed
  ck(valid and f==0 and changed==112,"only exact 112 authored recess vertices moved "+name_)
  ck(a[Mesh.ARRAY_INDEX]==b[Mesh.ARRAY_INDEX],"all index topology unchanged "+name_)
  var na:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var nb:PackedVector3Array=b[Mesh.ARRAY_NORMAL]
  var ua:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var ub:PackedVector2Array=b[Mesh.ARRAY_TEX_UV]
  var normal_delta:=0.;var uv_delta:=0.
  for i in va.size():
   normal_delta=maxf(normal_delta,(na[i]-nb[i]).length())
   uv_delta=maxf(uv_delta,(ua[i]-ub[i]).length())
  ck(normal_delta<.0002 and uv_delta<.0002,"original normals and UVs intact "+name_)
  ck(old.mesh.get("_surfaces")[0].get("lods",[])==node.mesh.get("_surfaces")[0].get("lods",[]),"same LOD index buffers "+name_)
  ck(old.mesh.shadow_mesh==node.mesh.shadow_mesh,"same shadow mesh resource "+name_)
  var plinth_name:=name_.replace(" · black"," · darkcon")
  var plinth:=original.find_child(plinth_name,true,false) as MeshInstance3D
  var pv:PackedVector3Array=plinth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  var direction:=float(side[5])
  var old_x:=front(va,side);var new_x:=front(vb,side)
  var stone_x:=-INF*direction
  for v in pv:
   if v.x*direction>stone_x*direction:stone_x=v.x
  print("PLANES ",name_," old=",old_x," new=",new_x," plinth=",stone_x)
  ck(absf((old_x-stone_x))<.00015,"original zero depth overlap "+name_)
  ck(absf(direction*(new_x-stone_x)-Fix.CLEARANCE)<.00015,"3mm physical visual clearance "+name_)
  # Measure the actual shutter face, not just a nominal gap.
  var panel_name:=name_.replace(" · black"," · blue" if direction>0. else " · green")
  var panel:=original.find_child(panel_name,true,false) as MeshInstance3D
  var panel_vertices:PackedVector3Array=panel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  var panel_x:=front(panel_vertices,side)
  ck(absf(direction*(panel_x-old_x)-.005)<.00015,"source shutter face exactly 5mm past recess "+name_)
  ck(direction*(panel_x-new_x)>=.0019,"repaired recess remains >1.9mm behind leaf "+name_)
  var col:=node.get_node_or_null("WalkCollision") as PhysicsBody3D
  ck(is_instance_valid(col),"original walk collision present "+name_)
  if is_instance_valid(col):
   var shape:=col.get_child(0).shape as ConcavePolygonShape3D
   var original_shape:=old.mesh.create_trimesh_shape()
   ck(shape.get_faces()==original_shape.get_faces(),"authoritative collision triangle coordinates unchanged "+name_)
   ck(shape.backface_collision,"original solid collider behaviour unchanged "+name_)
 ck(total==224 and Fix.repair(rear)==2,"two isolated repairs, idempotent")
 for i in parts.size():ck(parts[i].mesh==new_meshes[i],"second repair preserves resource identity")
 if DisplayServer.get_name()!="headless" and not out.is_empty():
  t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED
  t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
  if is_instance_valid(t.camera_tween):t.camera_tween.kill()
  t.head_look.walk.active=true;t.head_look.walk.suspended=false;t.head_look.walk._set_outdoor(true)
  props.walk_present=true;props.walk_outside=true;props._sync_rear_environment()
  ck(rear.visible,"live outdoor geometry visible")
  t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  t.weather.plan.kind="clear";t.weather.observe(t.night.seconds)
  Engine.time_scale=.00001
  for side:int in [0,1]:
   var prefix:="west" if side==0 else "east"
   var target:=rear.to_global(Vector3(-6.535,.55,1.65) if side==0 else Vector3(6.63,.55,-.6))
   var eye:=rear.to_global(Vector3(-5.1,1.62,1.5) if side==0 else Vector3(5.1,1.62,-.76))
   t.head_look.walk.body.global_position=eye-Vector3.UP*1.62
   t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
   t.camera.fov=75.;t._refresh_environment()
   var material:=parts[side].get_active_material(0)
   parts[side].mesh=old_meshes[side];parts[side].set_surface_override_material(0,material)
   await shot(t,prefix+"_before")
   parts[side].mesh=new_meshes[side];parts[side].set_surface_override_material(0,material)
   await shot(t,prefix+"_after")
  Engine.time_scale=1.
 original.free()
 game.queue_free();await frames(4)
 print("GARAGE_RECESS_LIVE ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
