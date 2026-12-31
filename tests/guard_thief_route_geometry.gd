extends SceneTree
# Fixtures inspect the actual production world collider. No navmesh proxy.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Routes=preload("res://scripts/jobs/guard_thief_routes.gd")
var total:=0
var bad:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL THIEF GEOMETRY ",msg)
func _test()->void:
 var hand:=Watch.create_shift(0,23)
 var t:=Table.new();t.supply_stock=Stock.fresh()
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await process_frame;await physics_frame;await physics_frame
 var space:=t.space.get_world_3d().direct_space_state
 var query:=PhysicsShapeQueryParameters3D.new();var shape:=CapsuleShape3D.new();shape.height=1.5;shape.radius=.26
 query.shape=shape;query.collision_mask=1<<25;query.collide_with_areas=false
 var routes:=Routes.routes();ck(routes.size()==25,"exact authored catalog")
 var unique:Dictionary={}
 for row:Dictionary in routes:
  var points:PackedVector3Array=row.points
  var ranges:Array=[Vector2i(row.climb_first,row.climb_last)]+row.climbs
  ck(not unique.has(row.id),str(row.id)+" distinct identifier");unique[row.id]=true
  ck(not row.hides.is_empty(),str(row.id)+" checkpoint")
  for i:int in row.hides:
   ck(i>0 and i<points.size()-1,str(row.id)+" valid checkpoint")
  for j in range(1,points.size()):
   var a:=points[j-1];var b:=points[j]
   var climb:=ranges.any(func(r):return j>r.x and j<=r.y)
   var jump:bool=j in row.jumps
   if climb:continue # actual rig changes posture on a proven fence rail
   var n:=maxi(1,ceili(a.distance_to(b)/.065))
   var hit_count:=0;var first:=Vector3.ZERO
   for k in range(n+1):
    var f:=float(k)/n
    var p:=a.lerp(b,f)
    if jump:p.y+=4.*1.0*f*(1.-f)
    query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.82)
    if not space.intersect_shape(query,1).is_empty():
     if hit_count==0:first=p
     hit_count+=1
   ck(hit_count==0,"%s segment %d (%d collisions; first %s) %s -> %s"%[row.id,j,hit_count,str(first),str(a),str(b)])
  if row.has("post_jump_escape"):
   var escape:PackedVector3Array=row.post_jump_escape
   ck(escape[0].is_equal_approx(points[row.jumps[0]]),"roof post-jump retreat begins at actual landing")
   for j in range(1,escape.size()):
    if row.post_jump_climbs.any(func(r):return j>r.x and j<=r.y):continue
    var a:=escape[j-1];var b:=escape[j];var n:=maxi(1,ceili(a.distance_to(b)/.065))
    var clear:=true
    for k in range(n+1):
     query.transform=Transform3D(Basis.IDENTITY,a.lerp(b,float(k)/n)+Vector3.UP*.82)
     if not space.intersect_shape(query,1).is_empty():clear=false
    ck(clear,"roof post-jump escape clear segment %d"%j)
  # Each designated fence crossing actually has physical geometry at the
  # rail's wall location (not an invisible gap). Roof second ascent is a
  # special visual mesh without collision because player can't access roof.
  for r in range(row.climb_rails.size()):
   if row.id=="booth_roof_jump" and r==1:continue
   var span:Vector2i=ranges[r]
   var d:=points[span.y]-points[span.x];d.y=0.;d=d.normalized()
   var rail:Vector3=row.climb_rails[r];rail.y-=.50
   var ray:=PhysicsRayQueryParameters3D.create(rail-d*.6,rail+d*.6,1<<25)
   ck(not space.intersect_ray(ray).is_empty(),row.id+" physical rail "+str(r))
 var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if not out.is_empty() and DisplayServer.get_name()!="headless":
  DirAccess.make_dir_recursive_absolute(out)
  await capture_group(t,routes.slice(0,9),out.path_join("front_routes.png"),Vector3(0,24,-10),Vector3(0,0,-12))
  await capture_group(t,routes.slice(9,24),out.path_join("rear_routes.png"),Vector3(0,29,1.2),Vector3(0,0,-1.7))
  await capture_group(t,[routes[24]],out.path_join("roof_route.png"),Vector3(12,9,-4.8),Vector3(-.2,.9,-6.8))
 print("THIEF GEOMETRY ",total-bad,"/",total)
 t.queue_free();await process_frame;quit(int(bad>0))


# Diagnostic scene overlays only, never included in a playing build.
func capture_group(t,rows:Array,file:String,eye:Vector3,target:Vector3)->void:
 var group:=Node3D.new();t.yard.add_child(group)
 var mesh:=ImmediateMesh.new()
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.vertex_color_use_as_albedo=true;mat.no_depth_test=true
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
 for i in rows.size():
  var row:Dictionary=rows[i]
  var color:=Color.from_hsv(float(i%15)/15.,.85,1.)
  var p:PackedVector3Array=row.points
  for j in range(1,p.size()):
   var a:=p[j-1];var b:=p[j]
   var count:=22 if j in row.jumps else 1
   for k in count:
    for l in [k,k+1]:
     var f:=float(l)/count
     var at:=a.lerp(b,f)
     if j in row.jumps:at.y+=4.*float(row.get("jump_lift",1.))*f*(1.-f)
     mesh.surface_set_color(color);mesh.surface_add_vertex(at+Vector3.UP*.14)
  for j:int in row.hides:
   var at:=p[j]+Vector3.UP*.16
   for d:Vector3 in [Vector3(.32,0.,0.),Vector3(0.,0.,.32)]:
    mesh.surface_set_color(Color.WHITE);mesh.surface_add_vertex(at-d)
    mesh.surface_set_color(Color.WHITE);mesh.surface_add_vertex(at+d)
 mesh.surface_end()
 var line:=MeshInstance3D.new();line.mesh=mesh;group.add_child(line)
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.camera.fov=52.
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for i in 3:
  await process_frame;await RenderingServer.frame_post_draw
 var img:Image=t.viewport.get_texture().get_image()
 ck(img.save_png(file)==OK,"native debug routes "+file)
 group.queue_free();t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 await process_frame
