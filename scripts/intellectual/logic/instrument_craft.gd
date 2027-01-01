extends RefCounted
## Small reusable physical meshes for the two instruments. The frames have
## open centres and real inner walls. Perforated face tiles have a real
## conical bore and bottom; no dark "hole" decal above an uncut slab.
## All meshes stay immutable after mounting; moving caps/pegs reuse them.

static func rounded_frame(w:float,d:float,iw:float,id:float,h:float,bevel:float,corner:float=.006)->ArrayMesh:
 var b:=minf(bevel,minf((w-iw)*.18,(d-id)*.18))
 b=minf(b,h*.25)
 var ir:=minf(corner*.76,minf(iw,id)*.18)
 var rows:=[
  [w-b*2,d-b*2,maxf(.001,corner-b*.55),0.],
  [w,d,corner,b],
  [w,d,corner,h-b],
  [w-b*2,d-b*2,maxf(.001,corner-b*.55),h],
  [iw+b*2,id+b*2,ir+b*.4,h],
  [iw,id,ir,h-b],
  [iw,id,ir,b],
  [iw+b*2,id+b*2,ir+b*.4,0.]
 ]
 return _profile(rows,w,d,false,false)

static func diffuser(w:float,d:float,h:float)->ArrayMesh:
 # Tapered injection-moulded lens, broad but genuinely domed top, polished
 # rim and softly rounded corners. UVs retain the centre-to-edge diffusion.
 var r:=minf(w,d)*.12
 var rows:=[
  [w*.88,d*.88,r*.82,0.],
  [w,d,r,h*.15],
  [w,d,r,h*.42],
  [w*.97,d*.97,r*.99,h*.66],
  [w*.88,d*.88,r*.91,h*.88],
  [w*.62,d*.62,r*.74,h],
  [w*.001,d*.001,minf(w,d)*.0002,h*1.025]
 ]
 return _profile(rows,w,d,true,true)

static func _rounded(w:float,d:float,r:float,y:float)->PackedVector3Array:
 var result:=PackedVector3Array()
 r=clampf(r,.00001,minf(w,d)*.45)
 for corner in 4:
  var c:=Vector2((w*.5-r)*(1. if corner in [0,3] else -1.),(d*.5-r)*(1. if corner in [0,1] else -1.))
  for j in 6:
   var p:=c+Vector2.from_angle(PI*.5*(corner+float(j)/5.))*r
   result.append(Vector3(p.x,y,p.y))
 return result

static func _profile(rows:Array,w:float,d:float,closed_caps:bool,smooth:bool)->ArrayMesh:
 var rings:Array[PackedVector3Array]=[]
 for a:Array in rows:rings.append(_rounded(a[0],a[1],a[2],a[3]))
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var count:=rings[0].size()
 var n_rows:=rings.size()
 for k in n_rows if not closed_caps else n_rows-1:
  var l:=(k+1)%n_rows
  for i in count:
   var j:=(i+1)%count
   var a:Vector3=rings[k][i];var b:Vector3=rings[l][i];var c:Vector3=rings[k][j];var q:Vector3=rings[l][j]
   if smooth:
    var na:=_soft_normal(rings,k,i);var nb:=_soft_normal(rings,l,i)
    var nc:=_soft_normal(rings,k,j);var nd:=_soft_normal(rings,l,j)
    _smooth_triangle(st,a,b,c,na,nb,nc,w,d)
    _smooth_triangle(st,c,b,q,nc,nb,nd,w,d)
   else:
    _triangle(st,a,b,c,w,d);_triangle(st,c,b,q,w,d)
 if closed_caps:
  for i in count:
   var j:=(i+1)%count
   _triangle(st,Vector3.ZERO,rings[0][j],rings[0][i],w,d,Vector3.DOWN)
   _triangle(st,Vector3(0,rows[-1][3],0),rings[-1][i],rings[-1][j],w,d,Vector3.UP)
 return st.commit()

static func _soft_normal(rings:Array[PackedVector3Array],row:int,i:int)->Vector3:
 var r:=rings[row];var m:=r.size()
 var tangent:Vector3=(r[(i+1)%m]-r[posmod(i-1,m)]).normalized()
 var side:Vector3=(rings[mini(row+1,rings.size()-1)][i]-rings[maxi(row-1,0)][i]).normalized()
 var norm:Vector3=side.cross(tangent).normalized()
 return norm if norm.length_squared()>.0001 else Vector3.UP

static func _vertex(st:SurfaceTool,v:Vector3,n:Vector3,w:float,d:float)->void:
 st.set_normal(n);st.set_uv(Vector2(v.x/w+.5,v.z/d+.5));st.add_vertex(v)

static func _smooth_triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,w:float,d:float)->void:
 # Godot's front winding is clockwise. Keep the authored outward normal
 # facing the actual visible side; cull-disabled materials otherwise flip
 # the normal in their back-face fragment, making a lamp dome look dark.
 _vertex(st,a,na,w,d)
 if (b-a).cross(c-a).dot(na+nb+nc)>0.:
  _vertex(st,c,nc,w,d);_vertex(st,b,nb,w,d)
 else:
  _vertex(st,b,nb,w,d);_vertex(st,c,nc,w,d)

static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,w:float,d:float,normal:=Vector3.ZERO)->void:
 var n:=normal if normal!=Vector3.ZERO else (b-a).cross(c-a).normalized()
 if (b-a).cross(c-a).dot(n)>0.:
  for p:Vector3 in [a,c,b]:_vertex(st,p,n,w,d)
 else:
  for p:Vector3 in [a,b,c]:_vertex(st,p,n,w,d)

static func bore_tile(w:float,d:float,r:float,depth:float,face:Material,edge:Material,well:Material)->ArrayMesh:
 # Radial tessellation meets the exact four corners of each rectangular
 # tile. Neighbor tiles share edges, producing a solid continuous face
 # with the wells genuinely removed. Three surfaces preserve material
 # identity through a single MultiMesh per repeated tile type.
 var angles:Array[float]=[]
 for i in 20:angles.append(TAU*i/20.)
 var q:=atan2(d,w)
 for a in [q,PI-q,PI+q,TAU-q]:
  if not angles.any(func(x):return absf(x-a)<.00001):angles.append(a)
 angles.sort()
 var rings:Array[PackedVector3Array]=[]
 var outer:=PackedVector3Array();var mouth:=PackedVector3Array();var throat:=PackedVector3Array();var bottom:=PackedVector3Array()
 for a:float in angles:
  var u:=Vector2.from_angle(a)
  var reach:=minf(w*.5/maxf(.000001,absf(u.x)),d*.5/maxf(.000001,absf(u.y)))
  outer.append(Vector3(u.x*reach,0.,u.y*reach))
  mouth.append(Vector3(u.x*r,0.,u.y*r))
  throat.append(Vector3(u.x*r*.77,-minf(depth*.35,.0025),u.y*r*.77))
  bottom.append(Vector3(u.x*r*.73,-depth,u.y*r*.73))
 rings=[outer,mouth,throat,bottom]
 var mesh:=ArrayMesh.new()
 for k in 3:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in angles.size():
   var j:=(i+1)%angles.size()
   var a:Vector3=rings[k][i];var b:Vector3=rings[k+1][i];var c:Vector3=rings[k][j];var t:Vector3=rings[k+1][j]
   _triangle(st,a,b,c,w,d,Vector3.UP if k==0 else Vector3.ZERO)
   _triangle(st,c,b,t,w,d,Vector3.UP if k==0 else Vector3.ZERO)
   if k==2:_triangle(st,Vector3(0,-depth,0),bottom[i],bottom[j],w,d,Vector3.UP)
  st.commit(mesh)
 mesh.surface_set_material(0,face);mesh.surface_set_material(1,edge);mesh.surface_set_material(2,well)
 return mesh
