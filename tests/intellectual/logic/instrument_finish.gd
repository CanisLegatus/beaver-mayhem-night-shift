extends SceneTree
## All user-accessible variants retain their original rule states and targets.
## Check printed albedo, mechanical clearances and camera target projection,
## not just the two fixed campaign variants.
const P=preload("res://scripts/intellectual/logic/provider.gd")
const S=preload("res://scripts/intellectual/logic/surface.gd")
const Stamp=preload("res://scripts/nightshift/evocorp_print.gd")
var passed:=0
var failed:=0
var world:Node3D
var cam:Camera3D
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL instrument finish: ",label)
func _visible_bounds(s)->void:
 var footprint:=AABB(Vector3(-s.extent.x*.5-.001,-.001,-s.extent.y*.5-.001),Vector3(s.extent.x+.002,.12,s.extent.y+.002))
 for item:Node3D in s.find_children("*","VisualInstance3D",true,false):
  if not item.is_visible_in_tree() or not item.has_method("get_aabb"):continue
  var box:AABB=item.get_aabb()
  if box.size.length_squared()<.000001:continue
  var local:Transform3D=s.global_transform.affine_inverse()*item.global_transform
  var transformed:=local*box
  # Surface text is also checked: no hidden overflowing labels.
  ck(footprint.encloses(transformed),"physical visual in board footprint "+s.variant+" "+str(item.name)+" "+str(transformed))
func _printed(s)->void:
 var panel:=s.find_child("EvoCorpFactoryPrintedFace",true,false) as MeshInstance3D
 ck(is_instance_valid(panel) and panel.get_meta("factory_ink",false),"real UV-backed factory face "+s.variant)
 if not is_instance_valid(panel):return
 var img:Image=panel.material_override.albedo_texture.get_image()
 ck(img!=null and not img.is_empty() and img.get_width()==512,"bounded printed albedo "+s.variant)
 if img==null or img.is_empty():return
 var changes:=0;var word_changes:=0;var base:=img.get_pixel(20,20)
 for y in range(3,img.get_height()-3):
  for x in range(258,img.get_width()-4):
   if img.get_pixel(x,y).is_equal_approx(base):continue
   changes+=1
   if x>img.get_width()*.84:word_changes+=1
 ck(changes>240 and word_changes>75,"actual nonflat owner symbol+word ink coverage "+s.variant)
func _front_winding(s)->void:
 # Godot front faces are clockwise. A cull-disabled back face flips its
 # otherwise correct normal; check the actual vertices/normals of the
 # instrument meshes, not the color of a screenshot.
 for key:String in s.meshes:
  if not (key.begins_with("frame:") or key.begins_with("bore:") or key.begins_with("light_bezel:") or key.begins_with("light_lens:")):continue
  var mesh:Mesh=s.meshes[key]
  var correct:=true
  for surface in mesh.get_surface_count():
   var arr:=mesh.surface_get_arrays(surface)
   var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
   var indices:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var count:=indices.size() if not indices.is_empty() else verts.size()
   for tri in range(0,count,3):
    var a:=indices[tri] if not indices.is_empty() else tri
    var b:=indices[tri+1] if not indices.is_empty() else tri+1
    var c:=indices[tri+2] if not indices.is_empty() else tri+2
    var cross:Vector3=(verts[b]-verts[a]).cross(verts[c]-verts[a])
    if cross.length_squared()<1e-16:continue
    if cross.dot(normals[a]+normals[b]+normals[c])>1e-8:correct=false;break
  ck(correct,"clockwise actual physical instrument face "+key)
func _targets(s)->void:
 for i in s.targets.size():
  var r:Rect2=s.targets[i].rect
  ck(Rect2(Vector2.ZERO,Vector2.ONE).encloses(r),"target contained "+s.variant)
  for j in range(i):
   var overlap:=r.intersection(s.targets[j].rect)
   ck(overlap.size.x<.00001 or overlap.size.y<.00001,"separate exact legal controls "+s.variant)
  var point:=cam.unproject_position(s.to_global(s._pos(r.get_center(),s.board_height)))
  var projected:Vector2=s._point(point)
  ck(projected.distance_to(r.get_center())<.002,"same physical ray center "+s.variant)
func _apply(s,st:Dictionary,a:Dictionary)->Dictionary:
 var reply:=P.apply_action(st,a)
 ck(reply.ok,"rule still accepts legal action "+str(a)+" "+s.variant)
 if not reply.ok:return st
 s.show_view(P.view(reply.state,0),true)
 return reply.state
func _run()->void:
 root.size=Vector2i(1200,540)
 world=Node3D.new();root.add_child(world)
 cam=Camera3D.new();world.add_child(cam);cam.position=Vector3(0,.86,.13);cam.look_at(Vector3.ZERO);cam.current=true
 for variant in ["code4","code5","code6","setter","setter5","setter6"]:
  var st:=P.new_game("mastermind",variant,27)
  var surf:=S.new();world.add_child(surf);surf.setup("mastermind",variant,Vector2(.48,.66),cam);surf.show_view(P.view(st,0))
  await process_frame
  _printed(surf);_targets(surf);_visible_bounds(surf);_front_winding(surf)
  var old_pegs=surf.mastermind_pegs.duplicate();var made=surf.created_parts
  ck(surf.mastermind_cover.visible and absf(surf.mastermind_lid_pivot.rotation.x)<.001 and surf.mastermind_secret.all(func(x):return not x.visible),"secret physically covered "+variant)
  ck(surf.board_height>=.055,"substantial recessed wooden chassis")
  ck(surf.mastermind_pegs[0].mesh.get_aabb().size.y>.026,"real vertical turned peg")
  var bore_batches:=0
  for part:Node in surf.pieces.get_children():
   if part is MultiMeshInstance3D and is_instance_valid(part.multimesh) and part.multimesh.mesh.get_surface_count()==3:
    ck(part.multimesh.mesh.get_aabb().position.y<-.003,"machined well is a true depth")
    bore_batches+=1
  ck(bore_batches>=4,"actual open perforations batched for all four zones")
  ck(surf.mastermind_feedback.all(func(x):return not x.visible),"unused feedback sockets don't misstate hits "+variant)
  ck(surf.mastermind_pegs.size()==int(st.limit)*int(st.n),"all guesses have physical peg locations "+variant)
  for i in int(st.n):st=_apply(surf,st,{"type":"peg","color":i})
  st=_apply(surf,st,{"type":"submit"})
  for i in old_pegs.size():ck(surf.mastermind_pegs[i]==old_pegs[i],"peg identity stable "+variant)
  ck(surf.created_parts==made,"no allocations after action "+variant)
  if variant.begins_with("setter"):
   var deadline:=Time.get_ticks_msec()+1000
   while surf.mastermind_lid_pivot.rotation.x>-.95 and Time.get_ticks_msec()<deadline:await process_frame
   ck(surf.mastermind_cover.visible and surf.mastermind_lid_pivot.rotation.x<-.95 and surf.mastermind_secret.all(func(x):return x.visible),"setter sees own code under opened intact hinged lid "+variant)
   st=_apply(surf,st,{"type":"guess","code":st.secret.duplicate()})
  else:
   ck(surf.mastermind_feedback.count(null)==0,"feedback mesh instances retained "+variant)
   for j in int(st.n):
    var c:String=surf._mm_indicator(P.view(st,0),0,j)
    ck(surf.mastermind_feedback[j].visible==not c.is_empty(),"exact/colour physically represented "+variant)
  _visible_bounds(surf)
  world.remove_child(surf);surf.queue_free();await process_frame
 for variant in ["4x4","5x5","6x6","7x7"]:
  var st:=P.new_game("lights_out",variant,61,{"difficulty":2})
  var surf:=S.new();world.add_child(surf);surf.setup("lights_out",variant,Vector2(.50,.50),cam);surf.show_view(P.view(st,0))
  await process_frame
  _printed(surf);_targets(surf);_visible_bounds(surf);_front_winding(surf)
  var count:=int(st.n)*int(st.n);var caps=surf.light_caps.duplicate();var made=surf.created_parts
  ck(caps.size()==count and surf.targets.size()==count,"one physical button per legal cell "+variant)
  ck(surf.board_height>=.065 and caps[0].mesh.get_aabb().size.y>.010,"cast enclosure and substantial domed lenses")
  ck(surf._light_material(true).albedo_texture.get_width()==96 and surf._light_material(true).emission_texture.get_width()==96,"single cached diffused amber material")
  var active_mat:StandardMaterial3D=surf._light_material(true);var dark_mat:StandardMaterial3D=surf._light_material(false)
  ck(active_mat.emission_enabled and active_mat.emission_energy_multiplier>=.70 and not dark_mat.emission_enabled,"bright readable on, completely non-emissive off")
  var ink:Image=active_mat.emission_texture.get_image()
  ck(ink.get_pixel(48,48).g>ink.get_pixel(0,48).g*1.6,"physical centre-edge diffusion, no flat emission")
  var bezel_count:=0
  for part:Node in surf.pieces.get_children():
   if part is MultiMeshInstance3D and is_instance_valid(part.multimesh) and part.multimesh.instance_count==count:bezel_count+=1
  ck(bezel_count>=2,"shared separate physical bezels and recessed seats")
  var r:Rect2=surf.targets[0].rect
  var point:=cam.unproject_position(surf.to_global(surf._pos(r.get_center(),surf.board_height)))
  var actions:Array=[]
  surf.action_requested.connect(func(a):actions.append(a))
  ck(surf.pointer_press(point),"real ray touches lamp "+variant)
  # Wait for the actual tween state, not a timer that can expire before
  # the tween's first process tick on busy software-rendering hosts.
  var deadline:=Time.get_ticks_msec()+1000
  while is_instance_valid(surf.held_cap) and surf.held_cap.position.y>=surf.held_cap_y-.001 and Time.get_ticks_msec()<deadline:
   await process_frame
  ck(is_instance_valid(surf.held_cap) and surf.held_cap.position.y<surf.held_cap_y-.001,"cap physically depresses "+variant)
  ck(surf.pointer_release(point,80) and actions.size()==1 and actions[0].cell==0,"physical press releases exact cell "+variant)
  st=_apply(surf,st,actions[0])
  for i in count:
   ck(surf.light_caps[i]==caps[i],"cap stable identity "+variant)
   ck(caps[i].material_override==surf._light_material(((int(st.board)>>i)&1)!=0),"cap material matches authoritative on/off "+variant)
  ck(surf.created_parts==made and not surf.light_counter.text.contains("МИНИМУМ"),"no rebuilt cap or exposed solve hints "+variant)
  world.remove_child(surf);surf.queue_free();await process_frame
 print("INSTRUMENT FINISH ",passed,"/",passed+failed)
 quit(int(failed>0))
