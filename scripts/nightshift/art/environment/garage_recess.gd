extends RefCounted
## Remove the zero-depth overlap between the dummy shutter recess and the
## concrete plinth, without changing any source collision geometry. The west
## and east recesses were authored with their exposed faces in exactly the
## same plane as the plinth (-6.53 / +6.63). Their steel shutter leaves are
## another 5mm outward. Move only the closed decorative recess underneath
## each leaf by 3mm, retaining 2mm clearance to the leaf and all original UV,
## normal and index buffers. Run after the physical walk mesh has been built.
const CLEARANCE:=.003
const EPS:=.0001
const REPAIRED:=&"garage_recess_clearance"
const SIDES:=[["West garage and service lane · black",-6.65,-6.53,.465,2.835,1.],
 ["East workshop and service lane · black",6.63,6.75,-1.785,.585,-1.]]

static func selected(pos:Vector3,side:Array)->bool:
 return pos.x>=float(side[1])-EPS and pos.x<=float(side[2])+EPS and pos.y>=.115-EPS and pos.y<=2.295+EPS and pos.z>=float(side[3])-EPS and pos.z<=float(side[4])+EPS

static func repair(root:Node3D)->int:
 if not is_instance_valid(root):return 0
 var count:=0
 for side:Array in SIDES:
  var part:=root.find_child(side[0],true,false) as MeshInstance3D
  if not is_instance_valid(part) or not part.mesh is ArrayMesh:continue
  if part.has_meta(REPAIRED):count+=1;continue
  var source:=part.mesh as ArrayMesh
  if source.get_surface_count()!=1:continue
  var data:Array=source.surface_get_arrays(0)
  var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
  var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
  var chosen:=PackedByteArray();chosen.resize(verts.size())
  var found:=0
  var front:=float(side[2]) if float(side[5])>0. else float(side[1])
  var front_found:=false
  for i in verts.size():
   if not selected(verts[i],side):continue
   chosen[i]=1;found+=1
   if absf(verts[i].x-front)<EPS:front_found=true
  if found<24 or not front_found or ix.is_empty():continue
  # Refuse an unexpected version or accidental selection of a neighbouring
  # face: the shutter recess is a fully independent closed component.
  var crossed:=false
  var triangles:=0
  for i in range(0,ix.size(),3):
   var hits:int=chosen[ix[i]]+chosen[ix[i+1]]+chosen[ix[i+2]]
   if hits==3:triangles+=1
   elif hits!=0:crossed=true;break
  if crossed or triangles!=60:continue
  for i in verts.size():
   if chosen[i]:verts[i].x+=float(side[5])*CLEARANCE
  data[Mesh.ARRAY_VERTEX]=verts
  var fixed:=ArrayMesh.new()
  fixed.resource_name=source.resource_name
  # Imported ArrayMesh stores per-LOD index buffers as distance/bytes
  # pairs in its serialized surface. Preserve every original LOD index
  # exactly; the vertices have moved but their topology did not change.
  var lods:Dictionary={}
  var serialized:Array=source.get("_surfaces")
  var pairs:Array=serialized[0].get("lods",[])
  var stride:=2 if verts.size()<=65536 else 4
  for j in range(0,pairs.size(),2):
   var bytes:PackedByteArray=pairs[j+1]
   var lod_indices:=PackedInt32Array();lod_indices.resize(bytes.size()/stride)
   for k in lod_indices.size():
    lod_indices[k]=bytes.decode_u16(k*stride) if stride==2 else bytes.decode_u32(k*stride)
   lods[pairs[j]]=lod_indices
  fixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
  fixed.surface_set_name(0,source.surface_get_name(0))
  # These opaque recesses deliberately never cast shadows in the original
  # rear extension. Retain the imported shadow resource for other renderers.
  fixed.shadow_mesh=source.shadow_mesh
  fixed.surface_set_material(0,source.surface_get_material(0))
  part.mesh=fixed
  part.set_meta(REPAIRED,true)
  count+=1
 return count
