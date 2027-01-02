extends SceneTree
const Roof=preload("res://scripts/jobs/guard_roof_eaves.gd")
const Urban=preload("res://scripts/jobs/guard_urban_finish_r13.gd")
var checks:=0
var failures:=0
func ck(value:bool,label:String)->void:
 checks+=1
 if not value:
  failures+=1
  printerr("FAIL roof eaves "+label)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 for case:Array in [
  ["res://assets/jobs/guard/r13/keeper-neighborhood-r13.glb",Roof.DISTRICT],
  ["res://assets/jobs/guard/supply/court_backdrop.glb",Roof.BACKDROP],
  ["res://assets/jobs/guard/r13/street-tenement-r13-a.glb",Roof.NEAR_A]]:
  var model:=load(case[0]) as PackedScene
  ck(model!=null,"real imported asset")
  var n:=model.instantiate() as Node3D
  root.add_child(n)
  var before:=n.find_children("*","MeshInstance3D",true,false).size()
  Urban.apply(n)
  var cap:=n.get_node_or_null("ClosedRoofSoffits") as MeshInstance3D
  ck(is_instance_valid(cap),"render-only closure "+str(case[0]))
  if not is_instance_valid(cap):continue
  ck(cap.has_meta("guard_walk_collider") and cap.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and cap.get_child_count()==0,"no shadows or colliders")
  ck(cap.material_override!=null and cap.mesh.get_surface_count()==1,"existing roof material, one surface")
  var a:=cap.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  ck(indices.size()==case[1].size()*36,"12 triangles per closed soffit")
  for r:Array in case[1]:
   # An upward ray from directly below the overhang must hit the new
   # underside, at a point inside the original eave rectangle.
   var mid:=Vector3((r[0]+r[2])*.5,r[4]-1.,(r[1]+r[3])*.5)
   var hit:=false
   for i in range(0,indices.size(),3):
    var point:Variant=Geometry3D.ray_intersects_triangle(mid,Vector3.UP,vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
    if point is Vector3 and absf(point.y-(float(r[4])-Roof.THICKNESS+.002))<.001:hit=true;break
   ck(hit,"closed eave plane "+str(r))
  Urban.apply(n)
  ck(n.find_children("*","MeshInstance3D",true,false).size()==before+1,"idempotent one additional batch")
  n.free()
 print("GUARD_ROOF_EAVES ",checks-failures,"/",checks)
 quit(int(failures>0))
