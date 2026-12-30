extends RefCounted
## Dimension-keyed hinge/rail/wood edging. Highlights come from the bevel geometry.
static var _mesh_cache:Dictionary={}
static func block(dim:Vector3)->Mesh:
 if _mesh_cache.has(dim):return _mesh_cache[dim]
 # Generated/adjustable objects may produce new dimensions. Live mesh references
 # remain valid after eviction; avoid retaining geometry across unrelated games.
 if _mesh_cache.size()>=256:_mesh_cache.erase(_mesh_cache.keys()[0])
 var narrow:=minf(dim.x,minf(dim.y,dim.z))
 if narrow<.009 or narrow<=0.:
  var plain:=BoxMesh.new();plain.size=dim;_mesh_cache[dim]=plain;return plain
 var hw:=dim*.5
 var r:=minf(.018,minf(narrow*.14,dim.length()*.011))
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var profiles:=[Vector2(-hw.y,r),Vector2(-hw.y+r,0.),Vector2(hw.y-r,0.),Vector2(hw.y,r)]
 var rows:Array=[]
 for pair:Vector2 in profiles:
  var h:=Vector2(hw.x,hw.z)-Vector2.ONE*pair.y
  var bevel:=r*.68
  var row:PackedVector3Array=[]
  for p:Vector2 in [Vector2(-h.x+bevel,-h.y),Vector2(h.x-bevel,-h.y),Vector2(h.x,-h.y+bevel),Vector2(h.x,h.y-bevel),Vector2(h.x-bevel,h.y),Vector2(-h.x+bevel,h.y),Vector2(-h.x,h.y-bevel),Vector2(-h.x,-h.y+bevel)]:
   row.append(Vector3(p.x,pair.x,p.y))
  rows.append(row)
 for i in 8:
  var j:=(i+1)%8
  _tri(st,Vector3(0,hw.y,0),rows[3][i],rows[3][j],dim)
  _tri(st,Vector3(0,-hw.y,0),rows[0][j],rows[0][i],dim)
  for k in 3:
   _tri(st,rows[k][i],rows[k][j],rows[k+1][j],dim)
   _tri(st,rows[k][i],rows[k+1][j],rows[k+1][i],dim)
 st.index();var mesh:=st.commit();_mesh_cache[dim]=mesh;return mesh
static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,dim:Vector3)->void:
 var normal:=(c-a).cross(b-a).normalized()
 for p:Vector3 in [a,b,c]:
  var t:=Vector2(p.x/dim.x,p.z/dim.z)
  if absf(normal.y)<.64:t=Vector2(p.x/dim.x if absf(normal.z)>absf(normal.x) else p.z/dim.z,-p.y/dim.y)
  st.set_uv(t+Vector2(.5,.5));st.set_normal(normal);st.add_vertex(p)

# Instance modifications are private to the visual family; never tint the shared library.
static func finish(kind:StringName,color:Color,rough:float=.7)->StandardMaterial3D:
 var source=preload("res://scripts/nightshift/art/materials/paint.gd").get_material(kind)
 var m=source.duplicate() as StandardMaterial3D
 m.albedo_color=color;m.roughness=rough
 return m
