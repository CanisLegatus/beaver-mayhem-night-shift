extends RefCounted
## Low-level scene construction for existing procedural geometry. Authored
## meshes and cached Paint materials remain the preferred art path. Fresh
## materials are intentional for callers that mutate emissive/tint state.
static func material(color:Color,roughness:float=.88,metallic:float=0.)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=color;m.roughness=roughness;m.metallic=metallic
 return m

static func mesh_instance(parent:Node3D,mesh:Mesh,at:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=mesh;n.position=at;n.material_override=mat
 parent.add_child(n)
 return n

static func box(parent:Node3D,at:Vector3,dimensions:Vector3,mat:Material)->MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=dimensions
 return mesh_instance(parent,mesh,at,mat)
