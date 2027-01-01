extends RefCounted
## Book gesture policy shared by all physical readers. World adapters own
## camera/projected coordinates, ownership and reading persistence; this owns
## gesture state only. The profiles retain the established thresholds of each
## entry point (logical pixels for world readers, viewport pixels for kitchen).
enum Profile { CARD, GUARD, VENUE, PORTABLE, FULLSCREEN }
const NONE:=-2
var profile:Profile
var active:=false
var pointer:=NONE
var origin:="outside"
var inspecting_at_press:=false
var total:=Vector2.ZERO
var travel:=0.
var max_distance:=0.
var dragged:=false
var orbit_sent:=false
var start:=Vector2.ZERO
var last:=Vector2.ZERO

func _init(kind:Profile=Profile.PORTABLE)->void:
 profile=kind

func begin(region:String,inspecting:bool)->bool:
 if active:return false
 active=true;origin=region;inspecting_at_press=inspecting
 total=Vector2.ZERO;travel=0.;max_distance=0.;dragged=false;orbit_sent=false
 return true

func _dismiss_region()->bool:
 return origin=="outside" or (profile!=Profile.VENUE and origin=="lower_edge")

## Returns the movement the model should receive; zero means no orbit.
func motion(delta:Vector2,inspecting:bool)->Vector2:
 if not active:return Vector2.ZERO
 total+=delta;travel+=delta.length();max_distance=maxf(max_distance,total.length())
 if profile==Profile.FULLSCREEN:return Vector2.ZERO
 var hit:=origin!="outside"
 var orbit:=Vector2.ZERO
 match profile:
  Profile.CARD:
   if inspecting_at_press and hit and travel>=16. and not (_dismiss_region() and total.y>absf(total.x)*1.5):
    orbit=delta if orbit_sent else total
  Profile.GUARD:
   if inspecting and origin=="body":orbit=delta
  Profile.VENUE:
   if inspecting and hit:orbit=delta
  Profile.PORTABLE:
   if total.length()>6.:dragged=true
   var dismiss_drag:=_dismiss_region() and total.y>8. and total.y>absf(total.x)*1.25
   if inspecting and hit and not dismiss_drag and dragged:orbit=delta
 if not orbit.is_zero_approx():orbit_sent=true
 return orbit

func needs_inspect_release(inspecting:bool)->bool:
 return active and (orbit_sent if profile==Profile.CARD else inspecting and profile!=Profile.FULLSCREEN)

## Returns a semantic action. Adapters keep their existing book/ownership APIs.
## 'dismiss' means put the physical book away; 'close' folds it to inspection.
func finish(delta:Vector2,duration_ms:int,inspecting:bool,transitioning:bool,release_hit:bool,height:float=540.)->String:
 if not active:return ""
 active=false;pointer=NONE
 if transitioning:return ""
 var hit:=origin!="outside"
 var was_inspecting:=inspecting_at_press if profile==Profile.CARD else inspecting
 var down_threshold:=45.
 var turn_threshold:=40.
 var down_ratio:=1.25
 var turn_ratio:=1.
 var inclusive:=false
 match profile:
  Profile.CARD:
   down_threshold=64.;turn_threshold=64.;down_ratio=1.5;turn_ratio=1.45
  Profile.PORTABLE:
   down_threshold=maxf(42.,minf(60.,height*.12));turn_threshold=down_threshold;turn_ratio=1.15;inclusive=true
  Profile.FULLSCREEN:
   down_threshold=maxf(24.,height*.08);turn_threshold=down_threshold;turn_ratio=1.15;inclusive=true
 var down:bool=(delta.y>=down_threshold if inclusive else delta.y>down_threshold) and delta.y>absf(delta.x)*down_ratio
 if down and _dismiss_region():
  return "dismiss" if was_inspecting or profile==Profile.VENUE else "close"
 var turn:bool=(absf(delta.x)>=turn_threshold if inclusive else absf(delta.x)>turn_threshold) and absf(delta.x)>absf(delta.y)*turn_ratio
 var tap:=false
 var can_turn:=true
 match profile:
  Profile.CARD:
   tap=maxf(travel,delta.length())<16.
   can_turn=not tap
   if not release_hit and tap:return ""
  Profile.PORTABLE:
   tap=not dragged
   can_turn=dragged
   if was_inspecting and not release_hit and tap:return ""
  Profile.FULLSCREEN:
   tap=maxf(max_distance,delta.length())<maxf(8.,height*.012)
  _:tap=delta.length()<12.
 if not was_inspecting and hit and turn and can_turn:return "next" if delta.x<0. else "prev"
 if hit and tap:
  if profile==Profile.CARD and was_inspecting and duration_ms>=600:return "take"
  return "tap"
 return ""

func cancel()->void:
 active=false;pointer=NONE;orbit_sent=false

## Raw touch/mouse identity only for stand-alone readers: world readers already
## use TabletopInteraction or the venue's input owner. No emulated duplicates.
func route(event:InputEvent,can_start:Callable,press:Callable,drag:Callable,release:Callable,cancelled:Callable,consume:Callable)->bool:
 var id:=NONE;var at:=Vector2.ZERO;var down:=false;var moving:=false;var stopped:=false
 if event is InputEventScreenTouch:
  id=event.index;at=event.position;down=event.pressed;stopped=event.canceled
 elif event is InputEventScreenDrag:id=event.index;at=event.position;moving=true
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;at=event.position;down=event.pressed
 elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;at=event.position;moving=true
 else:return false
 if consume.is_valid():consume.call()
 if stopped:
  if id==pointer:cancelled.call();cancel()
 elif down:
  if pointer==NONE and bool(can_start.call()):
   start=at;last=at
   if bool(press.call(at)):pointer=id
 elif pointer==id:
  if moving:
   drag.call(at-last);last=at
  else:
   pointer=NONE
   release.call(at,at-start)
 return true
