extends RefCounted
## Repair measured authoring errors in the existing batched yard geometry.
## Rebuild only affected immutable surfaces once per process, before physics
## and material binding. Preserve vertex attributes and all untouched faces.
static var _cache:Dictionary={}
const MARGIN:=.001
const GATE_SHIFT:=Vector3(.90,0,0)

static func _edit(lo:Vector3,hi:Vector3,triangles:int,basis:=Basis.IDENTITY,offset:=Vector3.ZERO,remove:=false)->Dictionary:
 return {"bounds":AABB(lo-Vector3.ONE*MARGIN,hi-lo+Vector3.ONE*(2.*MARGIN)),"triangles":triangles,"basis":basis,"offset":offset,"remove":remove}

static func _rotate(lo:Vector3,hi:Vector3,triangles:int,pivot:Vector3,q:Quaternion,placement:Vector3)->Dictionary:
 var b:=Basis(q.normalized())
 return _edit(lo,hi,triangles,b,placement-b*pivot)

static func shell(root:Node3D)->void:
 var edits:Array=[]
 for x:float in [.8063,1.1937]:
  var pivot:=Vector3(x,0.,-.7225)
  edits.append(_rotate(Vector3(x-.011,1.6435,-.725),Vector3(x+.011,1.757,-.584),44,pivot,Quaternion(Vector3.UP,PI),pivot))
 _apply(root,"keeper-shell-r11 · Blackened steel",edits)

static func yard(root:Node3D)->void:
 # Real gate lamp was centred x=5.47, inside leaf sweep. Move the
 # entire assembly into the adjacent fence bay (not either gate jamb).
 _apply(root,"Front station · concrete",[_edit(Vector3(5.345,.001,-18.555),Vector3(5.595,.161,-18.305),60,Basis.IDENTITY,GATE_SHIFT)])
 _apply(root,"Front station · steel",[
  _edit(Vector3(4.985,.06,-18.625),Vector3(5.522,2.48,-18.235),388,Basis.IDENTITY,GATE_SHIFT)])
 _apply(root,"Fixture Glass · lampglass",[_edit(Vector3(5.003,2.298,-18.607),Vector3(5.357,2.335,-18.253),64,Basis.IDENTITY,GATE_SHIFT)])
 # The modern skip has a real floor at y=.218 and already-authored
 # reinforcement; discard four obsolete hovering iron scrap pieces.
 _apply(root,"Front station · rust",[
  _edit(Vector3(3.2737,.4339,-13.2345),Vector3(3.6031,.8561,-12.9255),24,Basis.IDENTITY,Vector3.ZERO,true),
  _edit(Vector3(3.5314,.3706,-13.4018),Vector3(3.7627,.8394,-13.1928),24,Basis.IDENTITY,Vector3.ZERO,true),
  _edit(Vector3(4.3539,.3315,-13.156),Vector3(4.5205,.8385,-12.8932),24,Basis.IDENTITY,Vector3.ZERO,true),
  _edit(Vector3(4.4114,.4133,-13.7713),Vector3(4.5684,.8367,-13.5517),24,Basis.IDENTITY,Vector3.ZERO,true)])
 # Lay all three original timber scraps flat, separated on the inner
 # floor, preserving each authored irregular silhouette and UVs.
 _apply(root,"Front station · wood",[
  _rotate(Vector3(3.4247,.4166,-13.3188),Vector3(3.7962,.8534,-13.153),24,Vector3(3.6104853,.635,-13.235899),Quaternion(.03492623,-.09759542,-.43657784,.89367504),Vector3(3.61,.27089187,-13.59)),
  _rotate(Vector3(3.8234,.3441,-13.6094),Vector3(4.0783,.8459,-13.3163),24,Vector3(3.9508042,.595,-13.4628105),Quaternion(-.04287749,-.21804827,-.53596869,.81446549),Vector3(3.72,.27354519,-13.31)),
  _rotate(Vector3(4.0347,.3829,-13.2712),Vector3(4.2217,.8471,-12.9517),24,Vector3(4.1281805,.615,-13.111469),Quaternion(.04427602,.29520436,-.5534502,.77755187),Vector3(3.83,.2677641,-13.03))])

static func _apply(root:Node3D,label:String,edits:Array)->void:
 var part:=root.find_child(label,true,false) as MeshInstance3D
 if not is_instance_valid(part) or part.mesh==null:
  push_error("Yard geometry source missing: "+label);return
 if _cache.has(label):
  part.mesh=_cache[label];return
 var source:=part.mesh
 if source.get_surface_count()!=1:
  push_error("Unexpected batched geometry: "+label);return
 var arrays:Array=source.surface_get_arrays(0)
 var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
 var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
 var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 var keep:=PackedInt32Array()
 var selection:Dictionary={}
 var removed:Dictionary={}
 var counts:=PackedInt32Array();counts.resize(edits.size())
 for k in range(0,indices.size(),3):
  var i:=indices[k];var j:=indices[k+1];var l:=indices[k+2]
  var op:=-1
  for e in edits.size():
   var bounds:AABB=edits[e].bounds
   if bounds.has_point(verts[i]) and bounds.has_point(verts[j]) and bounds.has_point(verts[l]):
    op=e;break
  if op>=0:
   counts[op]+=1
   if edits[op].remove:
    for v:int in [i,j,l]:removed[v]=true
    continue
   for v:int in [i,j,l]:selection[v]=op
  keep.append(i);keep.append(j);keep.append(l)
 for e in edits.size():
  if counts[e]!=edits[e].triangles:
   push_error("Yard geometry repair mismatch %s %d: %s vs %s"%[label,e,counts[e],edits[e].triangles]);return
 for v:int in selection:
  var e:Dictionary=edits[selection[v]]
  var b:Basis=e.basis
  verts[v]=b*verts[v]+Vector3(e.offset)
  if normals.size()>v:normals[v]=b*normals[v]
  if tangents.size()>=4*(v+1):
   var t:=b*Vector3(tangents[v*4],tangents[v*4+1],tangents[v*4+2])
   tangents[v*4]=t.x;tangents[v*4+1]=t.y;tangents[v*4+2]=t.z
 arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TANGENT]=tangents;arrays[Mesh.ARRAY_INDEX]=keep
 var repaired:=ArrayMesh.new();repaired.resource_name=label+" (geometry repaired)"
 repaired.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],_lods(source,verts.size(),removed))
 repaired.surface_set_material(0,source.surface_get_material(0))
 _cache[label]=repaired;part.mesh=repaired


# Godot's authored ArrayMesh stores the imported LOD index buffers as
# threshold/byte-array pairs. Keep them to avoid increasing distant cost.
static func _lods(source:ArrayMesh,count:int,removed:Dictionary)->Dictionary:
 var result:Dictionary={}
 var raw:Variant=source.get("_surfaces")
 if not raw is Array or raw.is_empty():return result
 var pairs:Array=raw[0].get("lods",[])
 var width:=2 if count<=65536 else 4
 for j in range(0,pairs.size(),2):
  var data:PackedByteArray=pairs[j+1]
  var indices:=PackedInt32Array()
  for k in range(0,data.size(),width*3):
   var a:=data.decode_u16(k) if width==2 else data.decode_u32(k)
   var b:=data.decode_u16(k+width) if width==2 else data.decode_u32(k+width)
   var c:=data.decode_u16(k+width*2) if width==2 else data.decode_u32(k+width*2)
   if not removed.has(a) and not removed.has(b) and not removed.has(c):
    indices.append(a);indices.append(b);indices.append(c)
  if not indices.is_empty():result[pairs[j]]=indices
 return result
