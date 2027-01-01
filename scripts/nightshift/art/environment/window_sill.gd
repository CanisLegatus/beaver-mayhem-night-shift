extends RefCounted
## Repair the actual authored wooden sill after collision construction.
## The source top (y=1.199980) nearly coincides with the 1.20 log/core cap.
## The original room splitter also assigned each whole top triangle to a
## different light/material layer, producing a diagonal seam. Use the actual
## sash plane for the split, not triangle centroids; the outside lip remains
## under the exterior luminaires.
const CLEARANCE:=.003
const SASH_PLANE:=-4.435

static func _sill_triangle(vertices:PackedVector3Array,indices:PackedInt32Array,at:int,xform:Transform3D)->bool:
 for k in range(at,at+3):
  var p:=xform*vertices[indices[k]]
  if absf(p.x)>.95 or p.y<1.13 or p.y>1.205 or p.z< -4.53 or p.z> -4.24:return false
 return true

# Clip one authored triangle against the true sash plane. Each output
# vertex references two source vertices and a linear interpolation factor.
static func _clip(triangle:PackedInt32Array,vertices:PackedVector3Array,xform:Transform3D,inside:bool)->Array[Vector3]:
 var result:Array[Vector3]=[]
 var a:int=triangle[-1]
 var az:float=(xform*vertices[a]).z
 var a_in:=az>=SASH_PLANE if inside else az<=SASH_PLANE
 for b in triangle:
  var bz:float=(xform*vertices[b]).z
  var b_in:=bz>=SASH_PLANE if inside else bz<=SASH_PLANE
  if a_in!=b_in:result.append(Vector3(a,b,clampf((SASH_PLANE-az)/(bz-az),0.,1.)))
  if b_in:result.append(Vector3(b,b,0.))
  a=b;az=bz;a_in=b_in
 return result

static func _raised(v:Vector3,xform:Transform3D,delta:Vector3)->Vector3:
 return v+delta if (xform*v).y>1.18 else v

static func _part(source:Array,others:PackedInt32Array,triangles:Array[PackedInt32Array],xform:Transform3D,inside:bool,material:Material)->ArrayMesh:
 var arrays:=source.duplicate(true)
 var source_v:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
 var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
 var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
 var tangent:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT]!=null else PackedFloat32Array()
 var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
 var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2] if arrays[Mesh.ARRAY_TEX_UV2]!=null else PackedVector2Array()
 var delta:Vector3=xform.basis.inverse()*Vector3.UP*CLEARANCE
 for triangle in triangles:
  var polygon:=_clip(triangle,source_v,xform,inside)
  if polygon.size()<3:continue
  var first:=verts.size()
  for point in polygon:
   var a:=int(point.x);var b:=int(point.y);var f:=point.z
   verts.append(_raised(source_v[a],xform,delta).lerp(_raised(source_v[b],xform,delta),f))
   normals.append(normals[a].lerp(normals[b],f).normalized())
   uv.append(uv[a].lerp(uv[b],f))
   if not tangent.is_empty():
    var u:=Vector3(tangent[a*4],tangent[a*4+1],tangent[a*4+2]).lerp(Vector3(tangent[b*4],tangent[b*4+1],tangent[b*4+2]),f).normalized()
    tangent.append_array([u.x,u.y,u.z,tangent[(a if f<.5 else b)*4+3]])
   if not colors.is_empty():colors.append(colors[a].lerp(colors[b],f))
   if not uv2.is_empty():uv2.append(uv2[a].lerp(uv2[b],f))
  for j in range(1,polygon.size()-1):
   if (verts[first+j]-verts[first]).cross(verts[first+j+1]-verts[first]).length_squared()<1.e-14:continue
   others.append_array([first,first+j,first+j+1])
 arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uv
 if not tangent.is_empty():arrays[Mesh.ARRAY_TANGENT]=tangent
 if not colors.is_empty():arrays[Mesh.ARRAY_COLOR]=colors
 if not uv2.is_empty():arrays[Mesh.ARRAY_TEX_UV2]=uv2
 arrays[Mesh.ARRAY_INDEX]=others
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.surface_set_material(0,material)
 return mesh

static func repair(shell:Node3D)->bool:
 if not is_instance_valid(shell):return false
 var outer:=shell.find_child("keeper-shell-r11 · Hand-oiled furniture",true,false) as MeshInstance3D
 if not is_instance_valid(outer):return false
 if outer.has_meta("coherent_window_sill"):return true
 var inner:=outer.find_child("RoomFaceOnly",false,false) as MeshInstance3D
 if not is_instance_valid(inner) or not outer.mesh is ArrayMesh or not inner.mesh is ArrayMesh:return false
 if outer.mesh.get_surface_count()!=1 or inner.mesh.get_surface_count()!=1:return false
 var a:Array=outer.mesh.surface_get_arrays(0);var b:Array=inner.mesh.surface_get_arrays(0)
 var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 if vertices!=b[Mesh.ARRAY_VERTEX] or not outer.global_transform.is_equal_approx(inner.global_transform):return false
 if a[Mesh.ARRAY_NORMAL]==null or a[Mesh.ARRAY_TEX_UV]==null:return false
 for channel in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
  if a[channel]!=null or b[channel]!=null:return false
 var triangles:Array[PackedInt32Array]=[]
 var outer_other:=PackedInt32Array();var inner_other:=PackedInt32Array()
 for part in [0,1]:
  var source:Array=a if part==0 else b
  var indices:PackedInt32Array=source[Mesh.ARRAY_INDEX]
  for k in range(0,indices.size(),3):
   var triangle:=PackedInt32Array([indices[k],indices[k+1],indices[k+2]])
   if _sill_triangle(vertices,indices,k,outer.global_transform):triangles.append(triangle)
   elif part==0:outer_other.append_array(triangle)
   else:inner_other.append_array(triangle)
 # Exact authored board; refuse an unexpected imported version.
 if triangles.size()!=28:return false
 var outside_mesh:=_part(a,outer_other,triangles,outer.global_transform,false,outer.get_active_material(0))
 var inside_mesh:=_part(b,inner_other,triangles,inner.global_transform,true,inner.get_active_material(0))
 outer.mesh=outside_mesh;inner.mesh=inside_mesh
 outer.set_meta("coherent_window_sill",true)
 return true
