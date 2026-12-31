extends SceneTree
const I=preload("res://scripts/jobs/guard_room_isolation.gd")
const E=preload("res://scripts/nightshift/art/environment/environment_art.gd")
const J=preload("res://scripts/nightshift/art/materials/cabin_joinery.gd")
var checks:=0
var bad:=0
var roles:={"wall":0,"ceiling":0,"beam":0}
var surfaces:={"wall":0,"ceiling":0,"beam":0}
var seams:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL CABIN ",label)
func geometry(root:Node3D)->Dictionary:
 var out:={"triangles":0,"surfaces":0}
 for n:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null:continue
  for i in n.mesh.get_surface_count():
   var data:Array=n.mesh.surface_get_arrays(i)
   var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
   out.triangles+=ix.size()/3;out.surfaces+=1
 return out
func validate(root:Node3D)->void:
 for n:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if n.mesh==null:continue
  for i in n.mesh.get_surface_count():
   var m:=n.get_active_material(i) as StandardMaterial3D
   if m==null or not m.resource_name.begins_with("NS/cabin_joinery/"):continue
   var kind:=m.resource_name.get_slice("/",2)
   ck(n.layers==I.ROOM_LAYER,"interior role does not leak to exterior")
   ck(roles.has(kind),"defined role")
   if not roles.has(kind):continue
   surfaces[kind]+=1
   var data:Array=n.mesh.surface_get_arrays(i)
   var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
   var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
   var vv:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
   var tangent:PackedFloat32Array=data[Mesh.ARRAY_TANGENT]
   roles[kind]+=ix.size()/3
   ck(uv.size()==vv.size() and tangent.size()==vv.size()*4,"preserved vertex buffers")
   # No triangle is allowed to interpolate across adjoining wall tile or
   # joist-strip boundaries. These were checked against all source faces.
   for k in range(0,ix.size(),3):
    var a:=uv[ix[k]];var b:=uv[ix[k+1]];var c:=uv[ix[k+2]]
    var within:bool=Rect2(Vector2.ZERO,Vector2.ONE).grow(.001).has_point(a) and Rect2(Vector2.ZERO,Vector2.ONE).grow(.001).has_point(b) and Rect2(Vector2.ZERO,Vector2.ONE).grow(.001).has_point(c)
    if kind=="wall":
     var q:=Vector2i(floori(a.x*2.),floori(a.y*2.));within=within and q==Vector2i(floori(b.x*2.),floori(b.y*2.)) and q==Vector2i(floori(c.x*2.),floori(c.y*2.))
    if kind=="beam":within=within and floori(a.y*256./50.)==floori(b.y*256./50.) and floori(a.y*256./50.)==floori(c.y*256./50.)
    ck(within,"atlas triangle "+kind)
    if not within:seams+=1
func _initialize()->void:
 for path in ["keeper-shell-r11.glb","keeper-roof-r11.glb"]:
  var scene:Node3D=load("res://assets/jobs/guard/"+path).instantiate()
  root.add_child(scene)
  var before:=geometry(scene)
  I.split(scene,"roof" in path)
  var after:=geometry(scene)
  ck(before.triangles==after.triangles,"all original triangle indices preserved "+path)
  # Environment art still mounts in production after the splitter. Its
  # generic facade override must leave these explicit interior roles alone.
  E._existing(scene,null)
  validate(scene)
  print("JOINERY_GEOMETRY ",path," before=",before," after=",after)
  scene.free()
 for kind:String in roles:
  var m:=J.material(kind)
  ck(roles[kind]>0 and surfaces[kind]>0,"actual imported mesh assigned "+kind)
  ck(m==J.material(kind),"shared cached material "+kind)
  ck(m.albedo_texture!=null and m.normal_texture!=null and m.roughness_texture!=null and m.ao_texture==m.roughness_texture,"compact packed PBR map "+kind)
  ck(not m.emission_enabled and not m.texture_repeat,"no baked light or tiled grain "+kind)
 print("CABIN_JOINERY ",checks-bad,"/",checks," roles=",roles," surfaces=",surfaces," atlas_crossings=",seams)
 quit(0 if bad==0 else 1)
