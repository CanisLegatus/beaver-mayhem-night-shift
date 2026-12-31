extends RefCounted
## Interior-only authored atlas. Coordinates come from the original cabin
## geometry; no extra geometry, lights, collision or per-frame updates.
## Original exterior and articulated fixtures keep their source materials.
const PATH:="res://assets/nightshift/art/guard_joinery/"
const WALL_X:=2.70
const Z0:=-4.49
const Z1:=-.85
const PAD:=8.0
const BEAM_Z:=[-4.325,-3.47,-2.55,-1.62,-1.015]
static var _cache:Dictionary={}

static func role(mesh_name:String,source:Material,roof:bool)->String:
 if source==null:return ""
 var n:=source.resource_name.to_lower()
 var label:=mesh_name.to_lower()
 if "cabin floor" in n or "cabin_floor" in n:return ""
 if "cabin pine" in n or "cabin pine" in label:
  return "ceiling" if roof else "wall"
 if roof and ("dark old wood" in n or "dark old wood" in label):return "beam"
 return ""

static func material(kind:String)->StandardMaterial3D:
 if _cache.has(kind):return _cache[kind]
 var m:=StandardMaterial3D.new()
 m.resource_name="NS/cabin_joinery/"+kind
 m.albedo_texture=load(PATH+kind+"_color.png") as Texture2D
 m.normal_enabled=true
 m.normal_scale=.58 if kind!="beam" else .42
 m.normal_texture=load(PATH+kind+"_normal.png") as Texture2D
 var orm:=load(PATH+kind+"_orm.png") as Texture2D
 m.roughness=1.
 m.roughness_texture=orm
 m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.metallic=0.
 m.ao_enabled=true
 m.ao_texture=orm
 m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.ao_light_affect=0.
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 m.texture_repeat=false
 _cache[kind]=m
 return m

# Atlas quadrants: the same indices and order as the offline generator.
# Plane 0 front Z, 1 rear Z, 2 left X, 3 right X.
static func _wall_plane(p:Vector3,n:=Vector3.ZERO)->int:
 var distances:=[absf(p.z-Z0),absf(p.z-Z1),absf(p.x+WALL_X),absf(p.x-WALL_X)]
 if absf(n.z)>absf(n.x)+.05:return 0 if distances[0]<distances[1] else 1
 if absf(n.x)>absf(n.z)+.05:return 2 if distances[2]<distances[3] else 3
 return distances.find(distances.min())

static func wall_uv(p:Vector3,plane:int)->Vector2:
 var horizontal:float=clampf((p.x+WALL_X)/(2.*WALL_X),0.,1.) if plane<2 else clampf((p.z-Z0)/(Z1-Z0),0.,1.)
 var vertical:=clampf(1.-p.y/2.45,0.,1.)
 return Vector2((float(plane%2)*1024.+PAD+horizontal*(1024.-2.*PAD-1.))/2048.,(float(plane>>1)*512.+PAD+vertical*(512.-2.*PAD-1.))/1024.)

static func ceiling_uv(p:Vector3)->Vector2:
 # Individual authentic ceiling boards run along Z; U follows their grain.
 return Vector2(clampf((p.z+4.4)/3.46,0.,1.),clampf((p.x+2.65)/5.30,0.,1.))

static func beam_uv(p:Vector3,n:Vector3)->Vector2:
 var row:=0
 for i in range(1,BEAM_Z.size()):
  if absf(p.z-float(BEAM_Z[i]))<absf(p.z-float(BEAM_Z[row])):row=i
 var across:=clampf((p.z-float(BEAM_Z[row])+.056)/.112,0.,1.) if absf(n.y)>=absf(n.z) else clampf((p.y-2.37)/.09,0.,1.)
 return Vector2(clampf((p.x+2.63)/5.26,0.,1.),(float(row*50+4)+across*41.)/256.)

static func arrays(source:Array,xform:Transform3D,kind:String,indices:PackedInt32Array)->Array:
 var result:=source.duplicate()
 var vertices:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
 var normals:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
 var uv:=PackedVector2Array();uv.resize(vertices.size())
 var tangent:=PackedFloat32Array();tangent.resize(vertices.size()*4)
 var inv:=xform.basis.inverse()
 # Each source board is a separate geometric island. Give its bevel and
 # face triangles the same atlas quadrant even at cabin corners; per-vertex
 # nearest-wall tests would otherwise smear a long plane into the next tile.
 var planes:=PackedInt32Array();planes.resize(vertices.size());planes.fill(-1)
 if kind=="wall":
  for i in range(0,indices.size(),3):
   var a:=indices[i];var b:=indices[i+1];var c:=indices[i+2]
   var center:=xform*((vertices[a]+vertices[b]+vertices[c])/3.)
   var normal:=xform.basis*((normals[a]+normals[b]+normals[c])/3.)
   var plane:=_wall_plane(center,normal)
   planes[a]=plane;planes[b]=plane;planes[c]=plane
 for i in vertices.size():
  var p:=xform*vertices[i]
  var plane:=planes[i] if planes[i]>=0 else (_wall_plane(p) if kind=="wall" else 0)
  var n:Vector3=normals[i] if normals.size()>i else Vector3.UP
  var world_normal:=xform.basis*n
  uv[i]=wall_uv(p,plane) if kind=="wall" else (beam_uv(p,world_normal) if kind=="beam" else ceiling_uv(p))
  var u_dir:=inv*(Vector3.RIGHT if kind=="beam" or (kind=="wall" and plane<2) else Vector3.BACK)
  var v_axis:=Vector3.DOWN if kind=="wall" else Vector3.RIGHT
  if kind=="beam":v_axis=Vector3.BACK if absf(world_normal.y)>=absf(world_normal.z) else Vector3.UP
  var v_dir:=inv*v_axis
  var t:=u_dir-n*n.dot(u_dir)
  if t.length_squared()<.0001:t=v_dir-n*n.dot(v_dir)
  if t.length_squared()<.0001:t=n.cross(Vector3.RIGHT if absf(n.x)<.8 else Vector3.UP)
  t=t.normalized()
  tangent[i*4]=t.x;tangent[i*4+1]=t.y;tangent[i*4+2]=t.z
  tangent[i*4+3]=1. if n.cross(t).dot(v_dir)>=0. else -1.
 result[Mesh.ARRAY_TEX_UV]=uv
 result[Mesh.ARRAY_TANGENT]=tangent
 return result
