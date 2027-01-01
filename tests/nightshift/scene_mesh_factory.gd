extends SceneTree
const Factory=preload("res://scripts/systems/scene_mesh_factory.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:
  failed+=1
  printerr("FAIL: ",label)
func _initialize()->void:
 call_deferred("_run")
func _run()->void:
 var parent:=Node3D.new();root.add_child(parent)
 parent.position=Vector3(3.,4.,5.)
 var color:=Color("2d4160")
 var m:=Factory.material(color,.73)
 var other:=Factory.material(color,.73)
 check(m.albedo_color==color,"same color")
 check(is_equal_approx(m.roughness,.73),"same roughness")
 check(m!=other,"fresh mutable material")
 m.emission_enabled=true
 check(not other.emission_enabled,"independent emission")
 var at:=Vector3(1.,2.,3.)
 var dim:=Vector3(.4,.8,1.2)
 var box:=Factory.box(parent,at,dim,m)
 check(box.get_parent()==parent,"owned mesh")
 check(box.position==at,"local position")
 check(box.global_position==parent.position+at,"global position")
 check(box.mesh is BoxMesh,"unchanged primitive")
 check(box.mesh.size==dim,"exact dimensions")
 check(box.material_override==m,"same material reference")
 var sphere:=SphereMesh.new()
 var instance:=Factory.mesh_instance(parent,sphere,Vector3.ZERO,other)
 check(instance.mesh==sphere,"preserve supplied geometry")
 check(parent.get_child_count()==2,"one node per instance")
 print("SCENE_MESH_FACTORY: ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
