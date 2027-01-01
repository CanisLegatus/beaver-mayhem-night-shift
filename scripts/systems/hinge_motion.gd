extends RefCounted
## Existing physical hinge/slide adapters give the authoritative target and
## own state/collision/audio. Only the finite motion and cancellation live here.
## One active tween per key, replacement starts at the actual current pose.
static func running(tracks:Dictionary,key:String)->bool:
 var tween:Tween=tracks.get(key)
 return is_instance_valid(tween) and tween.is_running()

static func cancel(tracks:Dictionary,key:String)->void:
 var old:Tween=tracks.get(key)
 if is_instance_valid(old):
  var ticket:Variant=old.get_meta("motion_ticket") if old.has_meta("motion_ticket") else null
  if ticket is Dictionary:ticket.cancelled=true
  old.kill()
 tracks.erase(key)

static func begin(tracks:Dictionary,key:String,owner:Node,trans:int=Tween.TRANS_SINE,ease:int=Tween.EASE_IN_OUT,mode:int=Tween.TWEEN_PROCESS_IDLE)->Tween:
 cancel(tracks,key)
 var tween:=owner.create_tween().set_trans(trans).set_ease(ease).set_process_mode(mode)
 tracks[key]=tween
 return tween

static func travel(tracks:Dictionary,key:String,owner:Node,part:Object,axis:NodePath,goal:Variant,seconds:float,trans:int=Tween.TRANS_SINE,ease:int=Tween.EASE_IN_OUT,mode:int=Tween.TWEEN_PROCESS_IDLE,arrived:Callable=Callable())->Tween:
 var tween:=begin(tracks,key,owner,trans,ease,mode)
 tween.tween_property(part,axis,goal,seconds)
 # Each command owns a version ticket. Cancellation invalidates it even if
 # a later command returns to the same target. No tween/refcount cycle.
 if arrived.is_valid():
  var ticket:Dictionary={"cancelled":false}
  tween.set_meta("motion_ticket",ticket)
  tween.tween_callback(func():
   if not bool(ticket.cancelled) and arrived.is_valid():arrived.call())
 return tween

static func snap(tracks:Dictionary,key:String,part:Object,axis:NodePath,goal:Variant)->void:
 cancel(tracks,key)
 if is_instance_valid(part):part.set_indexed(axis,goal)
