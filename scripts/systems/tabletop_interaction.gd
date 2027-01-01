extends RefCounted
## Location-agnostic tabletop interaction. Owns one finger/mouse, projection,
## gesture arbitration and gaze return. The venue supplies physical camera
## poses and callbacks; the game supplies hit/manipulation, never camera rules.
const NONE:=-2
const DEAD_ZONE:=14.
const RETURN_ANGLE:=PI*14./180.
## Shared physical seating rate; board movement and free-look remain unchanged.
const SEAT_SPEED_SCALE:=1.5
var pointer:=NONE
var start:=Vector2.ZERO
var last:=Vector2.ZERO
var started:=0
var claimed:=false
var looking_drag:=false
var glancing:=false
var home:=Transform3D.IDENTITY
var glance:=Transform3D.IDENTITY
var focus_pose:=Transform3D.IDENTITY
var home_fov:=56.
var focus_fov:=51.
var _yaw:=0.
var _pitch:=0.
var _home_angles:=Vector2.ZERO
var _camera:Camera3D
var _size:Callable
var _viewport_size:Callable
var _gain:Callable
var _pose_changed:Callable
var _animate:Callable
var _stop_motion:Callable
var _focus_changed:Callable
var _cancel:Callable

func configure(camera:Camera3D,control_size:Callable,viewport_size:Callable,gain:Callable,pose_changed:Callable,animate:Callable,stop_motion:Callable)->void:
 _camera=camera;_size=control_size;_viewport_size=viewport_size;_gain=gain;_pose_changed=pose_changed;_animate=animate;_stop_motion=stop_motion

## Fixed board rooms reuse gesture identity/projection without opting into
## the first-person gaze/pose callbacks.
func configure_projection(control_size:Callable,viewport_size:Callable)->void:
 _size=control_size;_viewport_size=viewport_size

func begin(normal:Transform3D,normal_fov:float,target:Transform3D,target_fov:float,focus_changed:Callable)->void:
 cancel()
 home=normal;glance=normal;home_fov=normal_fov;focus_pose=target;focus_fov=target_fov
 _home_angles=_angles(home.basis);_yaw=_home_angles.x;_pitch=_home_angles.y
 glancing=false;_focus_changed=focus_changed

func reframe(target:Transform3D,lens:float,seconds:=.27)->void:
 cancel()
 focus_pose=target;focus_fov=lens
 if not glancing and _animate.is_valid():_animate.call(target,lens,seconds)

## End the mounted session without modifying its game state. The venue
## parks its surface and passes a callback for the game-specific finalization.
## The common controller restores the correct gaze/pose/lens and kills any
## unfinished tabletop tween so an old transition cannot steal the camera.
func end(return_pose:Transform3D,return_fov:float,return_offset:=0.,park:=Callable())->Dictionary:
 cancel()
 if _stop_motion.is_valid():_stop_motion.call()
 var away:=glancing
 if park.is_valid():park.call()
 var pose:=glance if away else return_pose
 _camera.transform=pose
 _camera.fov=home_fov if away else return_fov
 _camera.h_offset=0. if away else return_offset
 if _pose_changed.is_valid():_pose_changed.call(pose)
 glancing=false;_focus_changed=Callable()
 return {"away":away,"pose":pose}

func _angles(basis:Basis)->Vector2:
 var f:Vector3=-basis.z
 return Vector2(atan2(-f.x,-f.z),asin(clampf(f.y,-1.,1.)))

func _look(delta:Vector2)->void:
 if not glancing:
  glancing=true;glance=home
  _yaw=_home_angles.x;_pitch=_home_angles.y
  if _focus_changed.is_valid():_focus_changed.call(false)
 var gain:float=_gain.call()
 _yaw=wrapf(_yaw-delta.x*gain,-PI,PI)
 _pitch=clampf(_pitch-delta.y*gain,-1.30,1.10)
 glance.basis=Basis(Vector3.UP,_yaw)*Basis(Vector3.RIGHT,_pitch)
 _camera.transform=glance;_camera.fov=home_fov;_camera.h_offset=0.
 if _pose_changed.is_valid():_pose_changed.call(glance)

func gaze_delta()->float:
 return maxf(absf(wrapf(_yaw-_home_angles.x,-PI,PI)),absf(_pitch-_home_angles.y))

func _return_if_aligned(force:=false)->void:
 # No "departed" prerequisite: a small glance returns on release too.
 # Compare independent angular deltas, avoiding near-vertical dot ambiguity.
 if not glancing or (not force and gaze_delta()>RETURN_ANGLE):return
 glancing=false;glance=home
 if _focus_changed.is_valid():_focus_changed.call(true)
 if _animate.is_valid():_animate.call(focus_pose,focus_fov,.27)

## Pure screen/physical geometry shared by all board surfaces. The hit's
## parameter remains in world ray units even when the object is scaled.
static func viewport_pixel(at:Vector2,control_size:Vector2,render_size:Vector2)->Vector2:
 return at/control_size*render_size if control_size.x>0. and control_size.y>0. else Vector2.INF

static func ray_plane(origin:Vector3,direction:Vector3,frame:Transform3D,height:=0.,extent:=Vector2(INF,INF),epsilon:=.00001,forward_only:=true)->Vector4:
 var inverse:=frame.affine_inverse()
 var from:=inverse*origin
 var dir:=inverse.basis*direction
 if absf(dir.y)<epsilon:return Vector4(INF,INF,INF,INF)
 var depth:=(height-from.y)/dir.y
 if forward_only and depth<0.:return Vector4(INF,INF,INF,INF)
 var point:=from+dir*depth
 if absf(point.x)>extent.x*.5 or absf(point.z)>extent.y*.5:return Vector4(INF,INF,INF,INF)
 return Vector4(point.x,point.y,point.z,depth)

static func plane_point(camera:Camera3D,px:Vector2,frame:=Transform3D.IDENTITY,height:=0.,extent:=Vector2(INF,INF),epsilon:=.00001,forward_only:=true)->Variant:
 if not is_instance_valid(camera):return null
 var hit:=ray_plane(camera.project_ray_origin(px),camera.project_ray_normal(px),frame,height,extent,epsilon,forward_only)
 return Vector3(hit.x,hit.y,hit.z) if is_finite(hit.w) else null

static func ray_aabb(origin:Vector3,direction:Vector3,frame:Transform3D,bounds:AABB,max_distance:=-1.)->Variant:
 var inverse:=frame.affine_inverse()
 var from:=inverse*origin
 var dir:=inverse.basis*direction
 var hit:Variant=bounds.intersects_segment(from,from+dir*max_distance) if max_distance>=0. else bounds.intersects_ray(from,dir)
 return frame*hit if hit!=null else null

func plane_hit(px:Vector2,plane:Transform3D,extent:Vector2)->bool:
 return plane_point(_camera,px,plane,0.,extent)!=null

func project(at:Vector2)->Vector2:
 return viewport_pixel(at,_size.call(),Vector2(_viewport_size.call()))

func cancel()->void:
 if pointer!=NONE and _cancel.is_valid():_cancel.call()
 pointer=NONE;claimed=false;looking_drag=false;_cancel=Callable()

func cancel_and_realign()->void:
 cancel();_return_if_aligned()

## Adapter press(px) -> bool claims a physical object. drag(px,delta_px)
## -> bool retains claim; false hands this gesture to gaze. release receives
## px, logical delta, elapsed ms, and physical claim. No game rules here.
func route(event:InputEvent,press_cb:Callable,drag_cb:Callable,release_cb:Callable,cancel_cb:Callable,allow_glance:=true,resume_hit:=Callable())->void:
 var id:=NONE;var at:=Vector2.ZERO;var pressing:=false;var moving:=false
 if event is InputEventScreenTouch:
  id=event.index;at=event.position;pressing=event.pressed
  if event.canceled:
   if id==pointer:
    cancel()
    if allow_glance:_return_if_aligned()
   return
 elif event is InputEventScreenDrag:id=event.index;at=event.position;moving=true
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:id=-1;at=event.position;pressing=event.pressed
 elif event is InputEventMouseMotion and pointer==-1:id=-1;at=event.position;moving=true
 else:return
 if pressing:
  if pointer!=NONE:return
  pointer=id;start=at;last=at;started=Time.get_ticks_msec();looking_drag=false;_cancel=cancel_cb
  var size:Vector2=_size.call()
  var edge:bool=at.x<24. or at.x>size.x-24. or at.y>size.y-18.
  claimed=not allow_glance or (not glancing and not edge and bool(press_cb.call(project(at))))
  if not allow_glance:press_cb.call(project(at))
  return
 if pointer!=id:return
 var distance:=start.distance_to(at)
 if moving:
  if claimed:
   var retained:bool=bool(drag_cb.call(project(at),project(at-last)))
   if not allow_glance or retained:
    last=at;return
   if distance<DEAD_ZONE:last=at;return
   claimed=false
   if _cancel.is_valid():_cancel.call()
  if allow_glance and (glancing or distance>=DEAD_ZONE):
   _look(at-(last if looking_drag else start));looking_drag=true
  last=at;return
 var was_claimed:=claimed
 var duration:=Time.get_ticks_msec()-started
 pointer=NONE;claimed=false;_cancel=Callable()
 if was_claimed:
  release_cb.call(project(at),at-start,duration,true)
 elif allow_glance:
  if not looking_drag and distance>=DEAD_ZONE:_look(at-start)
  elif not glancing and distance<DEAD_ZONE:release_cb.call(project(at),at-start,duration,false)
  # A deliberate tap on the real board is another explicit, natural way
  # to resume from an oblique gaze. It never also plays the tapped card.
  var hit:bool=glancing and distance<DEAD_ZONE and resume_hit.is_valid() and bool(resume_hit.call(project(at)))
  _return_if_aligned(hit)
 looking_drag=false
