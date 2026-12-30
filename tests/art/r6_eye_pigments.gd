extends SceneTree
# Confirm actual imported standard materials use existing vertex iris rather
# than returning to the former almost-black default/pure-white blob.
var bad:=0
func _initialize()->void:_run.call_deferred()
func _run()->void:
 for f in ["supply/courier_rebound","raccoon/raccoon","raccoon/raccoon-low","yard-raincoat"]:
  var model:Node3D=load("res://assets/jobs/guard/"+f+".glb").instantiate()
  root.add_child(model);await process_frame
  var count:=0
  for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
   for j in mesh.mesh.get_surface_count():
    var m:=mesh.get_active_material(j) as StandardMaterial3D
    if not m or not ("cornea" in m.resource_name or "Pupil" in m.resource_name):continue
    count+=1
    var colors:PackedColorArray=mesh.mesh.surface_get_arrays(j)[Mesh.ARRAY_COLOR]
    var lo:=1.;var hi:=0.
    for c in colors:lo=minf(lo,c.get_luminance());hi=maxf(hi,c.get_luminance())
    print("R6 IMPORTED IRIS ",f," ",m.resource_name," vertex ",m.vertex_color_use_as_albedo," luma_range ",lo,",",hi)
    if not m.vertex_color_use_as_albedo or hi-lo<.15 or not m.albedo_color.is_equal_approx(Color.WHITE) or m.roughness<.18 or m.roughness>.29:
     bad+=1;printerr("FAIL eye material")
  if count<1:bad+=1;printerr("FAIL no existing ocular surface")
  model.queue_free();await process_frame
 quit(int(bad>0))
