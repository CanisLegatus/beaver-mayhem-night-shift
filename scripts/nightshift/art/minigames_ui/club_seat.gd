extends RefCounted
## Remount the existing wooden bench, with individually upholstered rounded
## cushions. Original wood/brass, transforms and room collision remain intact.
const Craft=preload("res://scripts/visual/interior_craft.gd")
const Paint=preload("res://scripts/nightshift/art/materials/paint.gd")
static var _frame:Mesh
static var _pads:Dictionary={}
static var _leather:StandardMaterial3D

static func mount(parent:Node3D,p:Vector3,scale_:Vector3=Vector3.ONE,yaw:=0.)->Node3D:
 var n:=Craft.mount(parent,"club_bench",p,scale_,yaw)
 if not n:return n
 var original:=n.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
 if _frame==null:
  var kept:=ArrayMesh.new()
  for i in original.mesh.get_surface_count():
   var mat:=original.mesh.surface_get_material(i)
   if mat and mat.resource_name=="leather":continue
   kept.add_surface_from_arrays(original.mesh.surface_get_primitive_type(i),original.mesh.surface_get_arrays(i))
   kept.surface_set_material(kept.get_surface_count()-1,mat)
  _frame=kept
 original.mesh=_frame
 if _leather==null:
  _leather=Paint.get_material(&"leather").duplicate() as StandardMaterial3D
  _leather.albedo_color=Color("#b2d8d0");_leather.normal_scale=.10;_leather.roughness=.91
 for x:float in [-.382,.382]:
  _pad(n,Vector3(x,.494,.00),Vector3(.745,.142,.535),0.)
  _pad(n,Vector3(x,.838,-.220),Vector3(.742,.175,.55),-PI*.43)
 return n

static func _pad(n:Node3D,at:Vector3,size_:Vector3,angle:float)->void:
 var m:=MeshInstance3D.new();m.name="Upholstered club cushion %d"%n.get_child_count();m.mesh=_mesh(size_)
 m.material_override=_leather;n.add_child(m);m.position=at;m.rotation.x=angle

static func _mesh(size_:Vector3)->Mesh:
 if _pads.has(size_):return _pads[size_]
 var half:=size_*.5
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rows:Array=[]
 var rise:=half.y
 # soft top and bottom lips with visibly round corners
 for profile:Vector2 in [Vector2(-rise,.065),Vector2(-rise*.68,.024),Vector2(-rise*.2,0),Vector2(rise*.42,0),Vector2(rise*.86,.027),Vector2(rise,.062)]:
  var ring:Array[Vector3]=[]
  var w:=half.x-profile.y;var h:=half.z-profile.y
  var r:=maxf(.036,.105-profile.y)
  for corner in 4:
   var theta:=float(corner)*PI*.5
   var pivot:=Vector2(signf(cos(theta+PI*.25))*(w-r),signf(sin(theta+PI*.25))*(h-r))
   for j in 5:
    var a:=theta+float(j)*PI/8.
    var pt:=pivot+Vector2(cos(a),sin(a))*r
    ring.append(Vector3(pt.x,profile.x,pt.y))
  rows.append(ring)
 for k in 20:
  var j:=(k+1)%20
  for i in 5:
   _triangle(st,rows[i][k],rows[i][j],rows[i+1][j],size_)
   _triangle(st,rows[i][k],rows[i+1][j],rows[i+1][k],size_)
  _triangle(st,Vector3.UP*rise,rows[5][k],rows[5][j],size_)
  _triangle(st,Vector3.DOWN*rise,rows[0][j],rows[0][k],size_)
 st.index();var mesh:=st.commit();_pads[size_]=mesh;return mesh
static func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,size_:Vector3)->void:
 var normal:=(c-a).cross(b-a).normalized()
 for p:Vector3 in [a,b,c]:
  st.set_normal(normal);st.set_uv(Vector2(p.x/size_.x+.5,p.z/size_.z+.5));st.add_vertex(p)
