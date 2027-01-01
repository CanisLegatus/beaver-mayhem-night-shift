extends RefCounted
## Pure physical-candidate ranking shared by walkable rooms. Location adapters
## own their geometry, eligibility/reach, collision ray and special surfaces.
## Dictionary insertion order is intentional: equal scores keep the first item.
enum Ranking { ANGULAR_ERROR, NEAREST_DEPTH }

# Candidate rows may be [world_position, radius] or a dictionary with anchor.
# For anchor dictionaries the caller supplies the common radius. Depth mode
# uses an inclusive minimum; angular mode excludes the camera's near cutoff.
static func choose(rows:Dictionary,eye:Vector3,aim:Vector3,rank:Ranking,
  anchor_radius:float,min_depth:float,max_depth:float,blocker_depth:float,
  reachable:Callable=Callable(),alternate_error:Callable=Callable())->String:
 var best:=""
 var best_score:=1.0 if rank==Ranking.ANGULAR_ERROR else max_depth+1.
 for key:String in rows:
  var row:Variant=rows[key]
  var pos:Vector3=row[0] if row is Array else row.anchor
  var radius:float=row[1] if row is Array else anchor_radius
  if reachable.is_valid() and not reachable.call(key,pos):continue
  var toward:=pos-eye
  var depth:=toward.dot(aim)
  if (depth<=min_depth if rank==Ranking.ANGULAR_ERROR else depth<min_depth) or depth>max_depth or depth>blocker_depth:continue
  var score:float
  if rank==Ranking.ANGULAR_ERROR:
   score=toward.cross(aim).length()/radius
   # Physical leaf planes may supplement a tiny handle/center target.
   if alternate_error.is_valid():score=minf(score,float(alternate_error.call(key)))
  else:
   if (eye+aim*depth).distance_to(pos)>=radius:continue
   score=depth
  if score<best_score:
   best=key;best_score=score
 return best

## Physical target volumes are authored/local or cached from actual geometry.
## The margin is in world metres, even for scaled props, and remains small.
static func box(pose:Transform3D,bounds:AABB,margin:float=.035)->Dictionary:
 return {"pose":pose,"bounds":bounds,"margin":margin}

static func mesh_box(node:Node3D,margin:float=.035)->Dictionary:
 if not is_instance_valid(node) or not node.is_inside_tree():return {}
 var bounds:AABB
 if node.has_meta("context_local_bounds"):
  bounds=node.get_meta("context_local_bounds")
 else:
  var all:Array=node.find_children("*","MeshInstance3D",true,false)
  if node is MeshInstance3D:all.push_front(node)
  var inverse:=node.global_transform.affine_inverse()
  var found:=false
  for mesh:MeshInstance3D in all:
   if mesh.mesh==null or not mesh.visible:continue
   var part:AABB=(inverse*mesh.global_transform)*mesh.get_aabb()
   bounds=bounds.merge(part) if found else part
   found=true
  if not found:return {}
  node.set_meta("context_local_bounds",bounds)
 return box(node.global_transform,bounds,margin)

static func closest(shape:Dictionary,point:Vector3)->Vector3:
 var pose:Transform3D=shape.pose
 var bounds:AABB=shape.bounds
 var local:=pose.affine_inverse()*point
 return pose*(local.clamp(bounds.position,bounds.end))

static func ray_box(shape:Dictionary,eye:Vector3,aim:Vector3,forgiving:=false)->float:
 if shape.is_empty():return INF
 var pose:Transform3D=shape.pose
 var inverse:=pose.affine_inverse()
 var bounds:AABB=shape.bounds
 if forgiving:
  var gain:=pose.basis.get_scale().abs().max(Vector3.ONE*.0001)
  var pad:=Vector3.ONE*float(shape.margin)/gain
  bounds=AABB(bounds.position-pad,bounds.size+pad*2.)
 var hit:Variant=bounds.intersects_ray(inverse*eye,inverse.basis*aim)
 if hit==null:return INF
 var depth:float=(pose*Vector3(hit)-eye).dot(aim)
 return depth if depth>=.035 else INF

static func blocker_depth(camera:Camera3D,eye:Vector3,aim:Vector3,mask:int,limit:float)->float:
 if not is_instance_valid(camera) or not camera.is_inside_tree():return limit
 var world:=camera.get_world_3d()
 if world==null:return limit
 var query:=PhysicsRayQueryParameters3D.create(eye,eye+aim*limit,mask)
 var hit:=world.direct_space_state.intersect_ray(query)
 return limit if hit.is_empty() else eye.distance_to(hit.position)

## One ray for physical visibility, small tolerance around each real object's
## own volume, nearest visible hit wins. Soft edge hits lose a modest depth
## penalty so a directly aimed neighbor remains easy to select.
static func choose_physical(rows:Dictionary,eye:Vector3,aim:Vector3,maximum:float,blocker:float,
  shapes:Callable,reachable:Callable=Callable(),point_priority:Callable=Callable())->String:
 var best:=""
 var best_score:=INF
 for key:String in rows:
  var row:Array=rows[key]
  var at:Vector3=row[0]
  if reachable.is_valid() and not reachable.call(key,at):continue
  var volumes:Array=shapes.call(key)
  var score:=INF
  for shape:Dictionary in volumes:
   if shape.is_empty():continue
   var depth:=ray_box(shape,eye,aim)
   var penalty:=0.
   if not is_finite(depth):
    depth=ray_box(shape,eye,aim,true);penalty=.08
   if depth<=maximum and depth<=blocker+.075:
    score=minf(score,depth+penalty)
  var toward:=at-eye
  var projected:=toward.dot(aim)
  var radius:float=row[1]
  var perpendicular:=toward.cross(aim).length()
  var error:=perpendicular/maxf(.001,radius)
  var point_first:bool=point_priority.is_valid() and bool(point_priority.call(key))
  if projected>.035 and projected<=maximum and error<1.:
   # The precise authored control center wins over a nearby broad bounding
   # box only when it is itself visible. Tight switch banks use normalized
   # center error to distinguish adjacent tips at oblique angles.
   var visible_center:=projected<=blocker+.08
   if volumes.is_empty():
    var depth:=projected-sqrt(maxf(0.,radius*radius-perpendicular*perpendicular))
    if depth<=blocker+.055:
     score=maxf(.035,depth)+.10*error
     if point_first and visible_center:score=-1.+error+.025*projected
   if point_first and not volumes.is_empty() and visible_center and (is_finite(score) or error<.55):
    # A small reachable device should not lose to a nearby cabinet/table
    # bounding volume. Require a visible center and a tight edge/shape hit.
    score=minf(score,-1.+error+.025*projected)
   if error<.19 and visible_center:
    # Preserve a directly aimed physical handle even if its body or thin
    # edge falls just outside the conservative mesh volume.
    score=minf(score,-1.2+error+.025*projected)
  if score<best_score:
   best=key;best_score=score
 return best
