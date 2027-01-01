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
