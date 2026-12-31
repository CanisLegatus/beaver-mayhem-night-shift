extends SceneTree
const Cast=preload("res://scripts/jobs/guard_chase_cast.gd")
var checks:=0
var fails:=0
func ck(ok:bool,label:String)->void:
 checks+=1;if not ok:fails+=1;printerr("FAIL VISITOR MESH FIT ",label)
func _initialize()->void:_test.call_deferred()
func vertices_world(cast:RefCounted,actor:Node3D)->PackedVector3Array:
 var rig:Skeleton3D=cast.thief_skin;var mi:MeshInstance3D=actor.find_child("RaincoatMesh",true,false);var skin:Skin=mi.skin
 var arr:=mi.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var bones:PackedInt32Array=arr[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS];var k:=bones.size()/vertices.size()
 var matrix:Array[Transform3D]=[]
 for b in skin.get_bind_count():
  var i:=skin.get_bind_bone(b);if i<0:i=rig.find_bone(skin.get_bind_name(b))
  matrix.append(mi.global_transform*rig.get_bone_global_pose(i)*skin.get_bind_pose(b))
 var result:=PackedVector3Array()
 for j in vertices.size():
  var v:=Vector3.ZERO
  for w in k:
   var b:int=bones[j*k+w];var wt:float=weights[j*k+w]
   if wt>.00001:v+=(matrix[b]*vertices[j])*wt
  result.append(v)
 return result
func _test()->void:
 var holder:=Node3D.new();root.add_child(holder);var cast:=Cast.new();var actor:=cast.make_thief(holder);actor.show()
 # Measured actual open red skip interior: inner walls incline outward,
 # bottom y=.21. Check weighted visible coat/body vertices, not a capsule.
 actor.position=Vector3(4.32,.21,-13.4);actor.rotation.y=PI*.5;cast.pose_bin()
 var points:=vertices_world(cast,actor);var bad:=0
 for v:Vector3 in points:
  var h:=maxf(0.,v.y-.26)
  var error:=maxf(0.,.21-v.y)
  if v.y<1.10:error+=maxf(0.,3.227-.26*h-v.x)+maxf(0.,v.x-(4.653+.26*h))+maxf(0.,-13.780-.205*h-v.z)+maxf(0.,v.z-(-12.820+.205*h))
  if error>.005:bad+=1
 ck(points.size()>100 and bad==0,"entire weighted coat/body inside actual sloping walls and above floor")
 # The upper fascia ends at the exterior plane, except the planted boot
 # contact. Hanging torso/arms and muzzle must be on the exterior side.
 actor.position=Vector3(-.8,3.357,-4.77)
 actor.basis=Basis(Vector3(0.,0.,1.),.10)*Basis(Vector3.UP,.306)*Basis(Vector3.RIGHT,-(PI-.30));cast.pose_peek(1.)
 points=vertices_world(cast,actor);bad=0
 for v:Vector3 in points:
  if v.y<2.8 and v.z> -4.70:bad+=1
 ck(bad==0,"inverted weighted torso/arms/head completely exterior to front fascia")
 actor.position=Vector3(-7.8,3.417,1.635);actor.rotation=Vector3.ZERO;cast.pose_stand()
 points=vertices_world(cast,actor);var sole:=INF
 for v:Vector3 in points:sole=minf(sole,v.y)
 ck(absf(sole-3.417)<.012,"standing skinned sole at actual measured roof support, not airborne walk pose")
 print("VISITOR_MESH_FIT ",checks-fails,"/",checks," vertices=",points.size())
 holder.free();quit(int(fails>0))
