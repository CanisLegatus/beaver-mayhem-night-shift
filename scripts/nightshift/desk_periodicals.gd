extends Node3D
## One newspaper and a colleague's notebook, on the two original prop sites.
## Decorative data is batched together with other cabin fittings. Remove
## just the triangles in those two desk-top prop envelopes; keep furniture.
const News=preload("res://scripts/nightshift/newspaper_issue.gd")
const Notes=preload("res://scripts/nightshift/handover_notes.gd")
const Model=preload("res://scripts/nightshift/newspaper_model.gd")
const NEWS_AT:=Vector3(.837,.8005,-3.645)
const NOTES_AT:=Vector3(-.837,.8005,-3.645)
var paper:Node3D
var notebook:Node3D
var editions:Dictionary={}
var removed_triangles:=0

static func _desk_piece(p:Vector3)->bool:
 return p.y>=.792 and p.y<=.892 and p.z>=-3.815 and p.z<=-3.48 and absf(p.x)>=.685 and absf(p.x)<=1.004

static func _filtered_mesh(node:MeshInstance3D)->int:
 if not node.mesh is ArrayMesh:return 0
 var original:=node.mesh as ArrayMesh
 var transform:=node.global_transform
 var bounds:=transform*original.get_aabb()
 if bounds.end.y<.792 or bounds.position.y>.892 or bounds.end.z< -3.815 or bounds.position.z> -3.48:return 0
 var result:=ArrayMesh.new()
 var removed:=0
 var materials:Array[Material]=[]
 for surface in original.get_surface_count():
  if original.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:return 0
  var arrays:=original.surface_get_arrays(surface)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
  if indices.is_empty():
   indices.resize(vertices.size())
   for i in indices.size():indices[i]=i
  var kept:=PackedInt32Array()
  for i in range(0,indices.size(),3):
   var a:=transform*vertices[indices[i]]
   var b:=transform*vertices[indices[i+1]]
   var c:=transform*vertices[indices[i+2]]
   if _desk_piece(a) and _desk_piece(b) and _desk_piece(c):removed+=1
   else:kept.append_array(PackedInt32Array([indices[i],indices[i+1],indices[i+2]]))
  if kept.is_empty():continue
  arrays[Mesh.ARRAY_INDEX]=kept
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  materials.append(node.get_active_material(surface))
 if removed>0:
  if result.get_surface_count()==0:node.hide()
  else:
   node.mesh=result
   for i in materials.size():node.set_surface_override_material(i,materials[i])
 return removed

func setup(table:Control,day:int,serial:int)->void:
 # Five small static batches can contain the old printed decorations, so
 # operate on their indexed triangles and leave the other props intact.
 if is_instance_valid(table.cozy.keeper_details):
  for part:MeshInstance3D in table.cozy.keeper_details.find_children("*","MeshInstance3D",true,false):
   removed_triangles+=_filtered_mesh(part)
 editions={"newspaper":News.issue(day,serial),"handover":Notes.issue(day,serial)}
 paper=Model.new();paper.name="GuardDailyNewspaper";add_child(paper)
 paper.position=NEWS_AT;paper.scale=Vector3.ONE*.65;paper.rotation.y=.035
 paper.setup(editions.newspaper)
 notebook=Model.new();notebook.name="GuardHandoverNotebook";add_child(notebook)
 notebook.position=NOTES_AT;notebook.scale=Vector3(.60,.82,.59);notebook.rotation.y=-.065
 notebook.setup(editions.handover)
 table.cozy.mark_room(self)

func target_rows()->Dictionary:
 return {"newspaper":[paper.global_position+Vector3.UP*.009,.13],"handover":[notebook.global_position+Vector3.UP*.010,.115]}

func edition(key:String)->Dictionary:
 return editions.get(key,{})

func set_held(key:String,held:bool)->void:
 var item:Node3D=paper if key=="newspaper" else notebook if key=="handover" else null
 if is_instance_valid(item):item.visible=not held
