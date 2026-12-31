extends SceneTree
# Diagnostic route checks on actual fictional guard scene geometry.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Routes=preload("res://scripts/jobs/guard_thief_routes.gd")
var total:=0
var bad:=0
var space:PhysicsDirectSpaceState3D
var query:=PhysicsShapeQueryParameters3D.new()
var capsule:=CapsuleShape3D.new()
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL SCENARIO ",msg)
func fit(p:Vector3,compact:bool,bin_pose:bool)->bool:
 capsule.radius=.18 if bin_pose and compact else .26
 capsule.height=.70 if bin_pose and compact else .95 if compact else 1.5
 query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(.39 if bin_pose and compact else .535 if compact else .82))
 return space.intersect_shape(query,1).is_empty()
func path_check(id:String,points:PackedVector3Array,ranges:Array,compacts:PackedInt32Array,jumps:PackedInt32Array,lift:float,roof:bool)->void:
 for j in range(1,points.size()):
  var a:=points[j-1];var b:=points[j]
  if ranges.any(func(r):return j>r.x and j<=r.y):continue # real climb pose has different raised leg envelope
  var jump:bool=j in jumps
  var n:=maxi(1,ceili(a.distance_to(b)/.065));var hits:=0;var first:=Vector3.ZERO
  for k in range(n+1):
   var f:=float(k)/n
   var p:=a.lerp(b,f);if jump:p.y+=4.*lift*f*(1.-f)
   var compact:bool=j in compacts
   if not fit(p,compact,id.contains("red_open_skip")):
    if hits==0:first=p
    hits+=1
  ck(hits==0,"%s segment %d (%d collisions; first %s) %s -> %s"%[id,j,hits,str(first),str(a),str(b)])
func roof_support(root:Node3D,p:Vector3)->float:
 var best:=-INF
 for node:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var title:=String(node.name).to_lower()
  if not ("roof" in title or "metal roof" in title or "metal_roof" in title):continue
  if node.mesh==null:continue
  var xf:=node.global_transform
  var local:=xf.affine_inverse()*p
  if not node.mesh.get_aabb().grow(.22).has_point(local):continue
  var faces:=node.mesh.get_faces()
  for i in range(0,faces.size(),3):
   var a:=xf*faces[i];var b:=xf*faces[i+1];var c:=xf*faces[i+2]
   var hit=Geometry3D.ray_intersects_triangle(p+Vector3.UP*.36,Vector3.DOWN,a,b,c)
   if hit is Vector3 and absf(hit.y-p.y)<.36:best=maxf(best,hit.y)
 return best
func _test()->void:
 var hand:=Watch.create_shift(0,23)
 var t:=Table.new();t.supply_stock=Stock.fresh()
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await process_frame;await physics_frame;await physics_frame
 space=t.space.get_world_3d().direct_space_state
 query.shape=capsule;query.collision_mask=1<<25;query.collide_with_areas=false
 var rows:=Routes.scenario_routes();var ids:Dictionary={};var starts:Dictionary={};var goals:Dictionary={};var observers:=0
 ck(Routes.routes().size()==25,"legacy route IDs retained");ck(rows.size()==25,"exact revised scenarios")
 for row:Dictionary in rows:
  ck(not ids.has(row.id),row.id+" unique identifier");ids[row.id]=true
  var points:PackedVector3Array=row.points;starts[points[0]]=true;goals[points[-1]]=true
  ck(row.role in ["steal","observe_only"],row.id+" known role")
  var ranges:Array=([Vector2i(row.climb_first,row.climb_last)] if row.climb_first>=0 else [])+row.climbs
  for i in row.look_seconds:
   ck(int(i)>0 and int(i)<points.size() and float(row.look_seconds[i])>0.,row.id+" valid timed checkpoint")
  if row.role=="observe_only":
   observers+=1
   var exit:PackedVector3Array=row.get("exit_points",PackedVector3Array())
   ck(exit.size()>1 and exit[0].is_equal_approx(points[-1]),row.id+" continuous explicit observer exit")
   path_check(row.id+" exit",exit,row.get("exit_climbs",[]),row.get("exit_compact_segments",PackedInt32Array()),PackedInt32Array(),0.,row.id.contains("roof"))
  if row.role=="steal" and row.has("exit_points"):
   var escape:PackedVector3Array=row.exit_points
   ck(escape.size()>1 and escape[0].is_equal_approx(points[-1]),row.id+" alternate escape begins at actual staging")
   path_check(row.id+" alternate exit",escape,row.exit_climbs,row.get("exit_compact_segments",PackedInt32Array()),PackedInt32Array(),0.,false)
  path_check(row.id,points,ranges,row.get("compact_segments",PackedInt32Array()),row.jumps,float(row.get("jump_lift",1.)),row.id.contains("roof"))
  if row.id=="red_open_skip_inside":
   var i:int=row.look_poses.keys().front();ck(row.look_poses[i]=="bin" and fit(points[i],true,true),"open red container compact interior, actual collider")
   ck(points[i].y<.85 and points[i].x>3.1 and points[i].x<4.8 and points[i].z< -12.7 and points[i].z> -13.9,"body is below rim within real open cavity")
   # More demanding oriented compact torso envelope for the real coat.
   var box:=BoxShape3D.new();box.size=Vector3(.44,.62,.20);query.shape=box
   for yaw:float in [0.,PI/4.,PI/2.,3.*PI/4.]:
    query.transform=Transform3D(Basis(Vector3.UP,yaw),points[i]+Vector3.UP*.35)
    ck(space.intersect_shape(query,1).is_empty(),"actual compact torso box fits open cavity yaw "+str(yaw))
   query.shape=capsule
  if row.id=="booth_roof_window_inversion":
   var i:int=row.look_poses.keys().front();ck(points[i].is_equal_approx(row.peek_anchor),"feet support is exact same eave waypoint")
   ck(row.peek_window.y>1.3 and row.peek_window.y<1.84 and row.peek_window.x<0.,"head target actually lies in left pane height")
  # Roof observers stand on actual rendered roof triangles, including models
  # intentionally outside the walkable world. Test all observation anchors.
  if row.id in ["west_garage_roof_watch","east_workshop_roof_watch","west_street_factory_roof_watch","north_tenement_rooftop_silhouette","booth_roof_window_inversion"]:
   var roof:Node3D=t.booth_roof if row.id=="booth_roof_window_inversion" else t.yard.residential_blocks[0] if row.id=="north_tenement_rooftop_silhouette" else t.yard.get_child(0) if row.id=="west_street_factory_roof_watch" else t.supply.props.rear_extensions
   for i in row.look_seconds:
    var support:=roof_support(roof,points[i])
    ck(is_finite(support) and absf(support-points[i].y)<.12,row.id+" actual rendered roof foot support "+str(i)+" sampled "+str(support))
  if row.id in ["west_garage_roof_watch","east_workshop_roof_watch","west_street_factory_roof_watch","north_tenement_rooftop_silhouette"]:
   # Default inspection eyes in actual playable yard; start is behind opaque
   # wall/roof on the far side, and visible pose walks onto the surveyed roof.
   var hidden:=0
   var eye_positions:Array[Vector3]=[Vector3(0,1.58,-6.),Vector3(0,1.58,-12.),Vector3(-3.3,1.58,-1.3),Vector3(3.3,1.58,-1.3)]
   for eye:Vector3 in eye_positions:
    var start_head:=points[0]+Vector3.UP*1.48
    var ray:=PhysicsRayQueryParameters3D.create(eye,start_head,1<<25)
    if not space.intersect_ray(ray).is_empty():hidden+=1
   print("SCENARIO_ROOF_HIDDEN ",row.id," ",hidden,"/",eye_positions.size())
   ck(hidden>=2,row.id+" initial far-side location occluded from at least two playable yard viewpoints")
  # Actual ground fence rail presence; distant roof-only backdrop intentionally
  # has no WalkCollision (only rendered support triangles).
  if not row.id.contains("roof"):
   for r in range(row.climb_rails.size()):
    var span:Vector2i=ranges[r];var d:=points[span.y]-points[span.x];d.y=0.;d=d.normalized()
    if d.length_squared()<.01:continue
    var rail:Vector3=row.climb_rails[r];rail.y-=.40
    var ray:=PhysicsRayQueryParameters3D.create(rail-d*.6,rail+d*.6,1<<25)
    ck(not space.intersect_ray(ray).is_empty(),row.id+" actual rail "+str(r))
 ck(observers>=8 and observers<25,"both supplemental non-theft and actual theft roles")
 ck(starts.size()>=17 and goals.size()>=14,"genuinely varied starts and terminal locations")
 var schematic:=OS.get_environment("NIGHTSHIFT_ROUTE_SCHEMATIC_JSON")
 if not schematic.is_empty():export_geometry(t,rows,schematic)
 var out:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if not out.is_empty() and DisplayServer.get_name()!="headless":
  DirAccess.make_dir_recursive_absolute(out)
  # Grouped, readable actual engine views rather than one spaghetti overlay.
  await capture_group(t,[rows[0],rows[2],rows[4],rows[7],rows[8]],out.path_join("01-front-thief-routes.png"),Vector3(0,23,-12),Vector3(0,0,-12.1),54.)
  await capture_group(t,[rows[1],rows[3],rows[5],rows[6],rows[9],rows[10],rows[11],rows[12]],out.path_join("02-front-observers-routes.png"),Vector3(0,24,-12),Vector3(0,0,-12.1),54.)
  await capture_group(t,rows.slice(13,19),out.path_join("03-rear-routes.png"),Vector3(0,24,1.3),Vector3(0,0,-1.7),54.)
  await capture_group(t,rows.slice(19,25),out.path_join("04-roof-routes.png"),Vector3(24,22,-4),Vector3(-1.,3.,-17.),66.)
  await capture_group(t,[rows[24]],out.path_join("05-roof-jump-overhead.png"),Vector3(0,25,-5),Vector3(0,0,-5.1),57.)
  await capture_group(t,[rows[23]],out.path_join("06-window-eave-anchor.png"),Vector3(-1.3,1.62,-3.15),Vector3(-.6,1.7,-4.75),55.)
 print("SCENARIO_GEOMETRY ",total-bad,"/",total," starts=",starts.size()," goals=",goals.size()," observers=",observers)
 t.queue_free();await process_frame;quit(int(bad>0))


# Test-only Godot overlay: cyan observer, amber theft; green/amber crosses
# are conditional cover anchors (depending on current player view), white
# is an explicit roof scene, red marks removed exposed holds. Magenta is
# the exact special peek head target. No overlay exists in normal gameplay.
func capture_group(t,rows:Array,file:String,eye:Vector3,target:Vector3,fov:float)->void:
 var group:=Node3D.new();t.yard.add_child(group)
 var mesh:=ImmediateMesh.new()
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.vertex_color_use_as_albedo=true;mat.no_depth_test=true
 mesh.surface_begin(Mesh.PRIMITIVE_LINES,mat)
 for i in rows.size():
  var row:Dictionary=rows[i]
  var color:=Color.from_hsv(.48+float(i%5)*.045,.90,1.) if row.role=="observe_only" else Color.from_hsv(.065+float(i%5)*.022,.95,1.)
  var p:PackedVector3Array=row.points
  for j in range(1,p.size()):
   var a:=p[j-1];var b:=p[j]
   var count:=22 if j in row.jumps else 1
   for k in count:
    for l in [k,k+1]:
     var f:=float(l)/count;var at:=a.lerp(b,f)
     if j in row.jumps:at.y+=4.*float(row.get("jump_lift",1.))*f*(1.-f)
     mesh.surface_set_color(color);mesh.surface_add_vertex(at+Vector3.UP*.13)
  if row.has("exit_points"):
   var exit:PackedVector3Array=row.exit_points
   for j in range(1,exit.size()):
    mesh.surface_set_color(color.darkened(.34));mesh.surface_add_vertex(exit[j-1]+Vector3.UP*.11)
    mesh.surface_set_color(color.darkened(.34));mesh.surface_add_vertex(exit[j]+Vector3.UP*.11)
  var label:=Label3D.new();label.text=str(t.yard.scenario_route_id(row.id));label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
  label.pixel_size=.018;label.font_size=28;label.modulate=color;label.outline_size=5;label.no_depth_test=true
  group.add_child(label);label.position=p[0]+Vector3.UP*.55
  for j:int in row.look_seconds:
   var at:=p[j]+Vector3.UP*.16
   var marker:=Color.WHITE if p[j].y>2.6 else Color("#49ffb5") if t.yard.visitor_covered(p[j],Vector3(0.,1.62,-8.)) else Color("#ffdb64")
   for d:Vector3 in [Vector3(.39,0.,0.),Vector3(0.,0.,.39)]:
    mesh.surface_set_color(marker);mesh.surface_add_vertex(at-d)
    mesh.surface_set_color(marker);mesh.surface_add_vertex(at+d)
  if row.id=="front_centre_stroll":
   for at:Vector3 in [p[9]+Vector3.UP*.2,p[10]+Vector3.UP*.2]:
    for d:Vector3 in [Vector3(.35,0.,.35),Vector3(.35,0.,-.35)]:
     mesh.surface_set_color(Color("#ff554d"));mesh.surface_add_vertex(at-d)
     mesh.surface_set_color(Color("#ff554d"));mesh.surface_add_vertex(at+d)
  if row.has("peek_anchor"):
   mesh.surface_set_color(Color.MAGENTA);mesh.surface_add_vertex(row.peek_anchor)
   mesh.surface_set_color(Color.MAGENTA);mesh.surface_add_vertex(row.peek_window)
 mesh.surface_end()
 var line:=MeshInstance3D.new();line.mesh=mesh;group.add_child(line)
 # Mount the production exterior visual extensions, even for an
 # inspection camera which floats above the playable yard.
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk._set_outdoor(true);walk._supervise_view()
 walk.set_physics_process(false);t.head_look.set_process(false)
 t.supply.props._sync_rear_environment()
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP);t.camera.fov=fov
 t._refresh_environment()
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for j in 3:
  await process_frame;await RenderingServer.frame_post_draw
 var img:Image=t.viewport.get_texture().get_image();ck(img.save_png(file)==OK,"native debug "+file)
 group.queue_free();t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 await process_frame


# Optional overhead diagnostic raster. This is measured production scene
# collision geometry, not an in-game screenshot (headless renderer).
func export_geometry(t:Control,rows:Array,path:String)->void:
 var xmin:=-13.;var xmax:=13.;var zmin:=-33.;var zmax:=8.;var cell:=.13
 var nx:=ceili((xmax-xmin)/cell);var nz:=ceili((zmax-zmin)/cell)
 var raster:Array=[]
 for iz in nz:
  var line:=[]
  for ix in nx:
   var x:=xmin+(float(ix)+.5)*cell;var z:=zmin+(float(iz)+.5)*cell
   var ray:=PhysicsRayQueryParameters3D.create(Vector3(x,9.,z),Vector3(x,.13,z),1<<25)
   var hit:=space.intersect_ray(ray)
   line.append(0. if hit.is_empty() else snappedf(float(hit.position.y),.05))
  raster.append(line)
 var output:=[]
 for i in rows.size():
  var r:Dictionary=rows[i]
  var points:=[];var exits:=[];var markers:=[]
  for v:Vector3 in r.points:points.append([v.x,v.y,v.z])
  for v:Vector3 in r.get("exit_points",PackedVector3Array()):exits.append([v.x,v.y,v.z])
  for k in r.look_seconds:
   var q:Vector3=r.points[int(k)]
   markers.append({"i":int(k),"pose":r.look_poses[k],"covered_from_sample":t.yard.visitor_covered(q,Vector3(0.,1.62,-8.))})
  output.append({"id":r.id,"role":r.role,"index":i+25,"points":points,"exits":exits,"stops":markers,"hides":Array(r.hides),"jumps":Array(r.jumps)})
 var file:=FileAccess.open(path,FileAccess.WRITE)
 if file:file.store_string(JSON.stringify({"bounds":[xmin,xmax,zmin,zmax],"cell":cell,"raster":raster,"routes":output}))
