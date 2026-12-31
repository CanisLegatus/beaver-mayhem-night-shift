extends MeshInstance3D
## Elastic coiled receiver cord; one small retained mesh, rebuild only when
## handset genuinely moves. Anchors are the physical grommet ends in phone-r11.
const BODY_JACK:=Vector3(-.108,.035,-.036)
const HANDSET_JACK:=Vector3(-.117,-.006,.010)
const SEGMENTS:=80
const SIDES:=6
var receiver:Node3D
var last_end:=Vector3.INF
var rebuilds:=0

func bind_receiver(value:Node3D)->void:
 name="ConnectedHandsetCord"
 receiver=value
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color("#302d29");m.roughness=.63;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 material_override=m;cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 layers|=1<<17
 refresh()

func _axis(t:float,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->Vector3:
 var q:=1.0-t
 return q*q*q*a+3.0*q*q*t*b+3.0*q*t*t*c+t*t*t*d

func refresh()->void:
 if not is_instance_valid(receiver):return
 var last:=receiver.transform*HANDSET_JACK
 if last.distance_squared_to(last_end)<.00000016:return
 last_end=last;rebuilds+=1
 var a:=BODY_JACK
 var b:=Vector3(-.183,.010,-.014)
 var c:=Vector3(-.188,maxf(.021,last.y*.46),last.z+.045)
 var d:=last
 var path:=PackedVector3Array()
 for i in range(SEGMENTS+1):
  var t:=float(i)/SEGMENTS
  var p:=_axis(t,a,b,c,d)
  var direction:=(_axis(minf(1.,t+.001),a,b,c,d)-_axis(maxf(0.,t-.001),a,b,c,d)).normalized()
  var u:=direction.cross(Vector3.UP).normalized()
  if u.length_squared()<.001:u=Vector3.RIGHT
  var v:=direction.cross(u).normalized()
  var envelope:=smoothstep(0.,.09,t)*(1.-smoothstep(.91,1.,t))
  var radius:=.0065*envelope
  var alpha:=TAU*10.*t
  path.append(p+radius*(u*cos(alpha)+v*sin(alpha)))
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var indices:=PackedInt32Array()
 for i in path.size():
  var tangent:=(path[mini(i+1,SEGMENTS)]-path[maxi(0,i-1)]).normalized()
  var x:=tangent.cross(Vector3.UP).normalized()
  if x.length_squared()<.001:x=Vector3.RIGHT
  var y:=tangent.cross(x).normalized()
  for j in SIDES:
   var theta:=TAU*float(j)/SIDES
   var normal:=x*cos(theta)+y*sin(theta)
   vertices.append(path[i]+normal*.0019);normals.append(normal)
   if i<SEGMENTS:
    var k:=i*SIDES+j
    var next:=i*SIDES+(j+1)%SIDES
    indices.append_array(PackedInt32Array([k,k+SIDES,next+SIDES,k,next+SIDES,next]))
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=indices
 var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh=result
