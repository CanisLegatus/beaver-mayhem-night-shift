extends SceneTree
func _initialize()->void:
 var r=(load("res://assets/nightshift/art/environment/district_roofline.glb") as PackedScene).instantiate()
 root.add_child(r)
 var vertices:=PackedVector3Array()
 for n:MeshInstance3D in r.find_children("*","MeshInstance3D",true,false):
  for i in n.mesh.get_surface_count():
   var a=n.mesh.surface_get_arrays(i)
   var vv:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   for j in range(0,indices.size(),3):
    var p:=vv[indices[j]]
    var q:=vv[indices[j+1]]
    var v:=vv[indices[j+2]]
    assert((q-p).cross(v-p).length_squared()>1e-14)
    vertices.append(p);vertices.append(q);vertices.append(v)
 var rows=JSON.parse_string(FileAccess.get_file_as_string("res://tools/nightshift/district_window_survey.json"))
 var clear:=0
 var mullions:=0
 for row in rows:
  var axis:int=row[0]
  var sg:float=row[1]
  var center:=Vector3(row[2],row[3],row[4])
  var w:float=row[5]
  var h:float=row[6]
  var nrm:=Vector3.ZERO;nrm[axis]=sg
  var hdir:=Vector3.FORWARD if axis==0 else Vector3.RIGHT
  for su in [-1,1]:
   for sy in [-1,1]:
    var sample:Vector3=center+hdir*(w*.25*float(su))+Vector3.UP*(h*.25*float(sy))
    assert(not hit(vertices,sample+nrm*.003,sample+nrm*.24))
    clear+=1
  assert(hit(vertices,center+nrm*.003,center+nrm*.24))
  mullions+=1
 print("DISTRICT_R8 triangles=",vertices.size()/3," original panes=",rows.size()," clear glass quadrants=",clear," visible mullions=",mullions)
 r.queue_free();quit()
func hit(v:PackedVector3Array,a:Vector3,b:Vector3)->bool:
 for i in range(0,v.size(),3):
  var minv:=v[i].min(v[i+1]).min(v[i+2])
  var maxv:=v[i].max(v[i+1]).max(v[i+2])
  if minv.x>maxf(a.x,b.x) or maxv.x<minf(a.x,b.x) or minv.y>maxf(a.y,b.y) or maxv.y<minf(a.y,b.y) or minv.z>maxf(a.z,b.z) or maxv.z<minf(a.z,b.z):continue
  if Geometry3D.segment_intersects_triangle(a,b,v[i],v[i+1],v[i+2])!=null:return true
 return false
