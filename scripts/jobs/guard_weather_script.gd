extends RefCounted
## Pure frozen per-shift weather schedule. No render resources, timers, or
## new gameplay RNG in the live observation path. State is seekable by clock.
const KINDS:=["clear","rain","storm"]
const MAX_CHANGES:=64
const RAIN_RAMP:=12.
const WET_RAMP:=30.
const DRY_RAMP:=40.

static func valid(raw:Variant,span:float)->bool:
 if not is_finite(span) or span<=0. or not raw is Dictionary:return false
 if raw.get("mode")!="scripted" or raw.get("initial") not in KINDS:return false
 var changes:Variant=raw.get("changes")
 if not changes is Array or changes.size()>MAX_CHANGES:return false
 var previous:float=-1.
 for row in changes:
  if not row is Dictionary or row.get("state") not in KINDS:return false
  var value:Variant=row.get("seconds")
  if not (value is float or value is int):return false
  var seconds:=float(value)
  if not is_finite(seconds) or seconds<=previous or seconds<0. or seconds>=span:return false
  previous=seconds
 return true

static func intensity(kind:String)->float:
 return 0. if kind=="clear" else (.71 if kind=="rain" else 1.)

static func _transition(from:float,to:float,start:float,seconds:float,duration:float)->float:
 return lerpf(from,to,smoothstep(start,start+duration,seconds))

static func rain_in(segment:Dictionary,seconds:float)->float:
 return _transition(segment.from_rain,intensity(segment.kind),segment.start,seconds,RAIN_RAMP)

static func wet_in(segment:Dictionary,seconds:float)->float:
 var target:=0. if segment.kind=="clear" else 1.
 return _transition(segment.from_wet,target,segment.start,seconds,DRY_RAMP if target==0. else WET_RAMP)

static func compile(raw:Dictionary,span:float,seed_value:int,stretch:float)->Dictionary:
 assert(valid(raw,span))
 var initial:String=raw.initial
 var segments:Array[Dictionary]=[{"start":0.,"kind":initial,"from_rain":intensity(initial),"from_wet":0. if initial=="clear" else 1.}]
 for row:Dictionary in raw.changes:
  var seconds:=float(row.seconds)
  var kind:String=row.state
  var previous:Dictionary=segments[-1]
  # A repeated state is a no-op, not an abrupt restart of the fade or RNG.
  if previous.kind==kind:continue
  var next:Dictionary={"start":seconds,"kind":kind,"from_rain":rain_in(previous,seconds),"from_wet":wet_in(previous,seconds)}
  if seconds==0.:segments[0]=next
  else:segments.append(next)
 var strongest:String=initial
 var strikes:Array[float]=[]
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["guard/weather/scripted/v1",seed_value])
 for i in segments.size():
  var segment:Dictionary=segments[i]
  var end:float=segments[i+1].start if i+1<segments.size() else span
  segment.end=end
  if KINDS.find(segment.kind)>KINDS.find(strongest):strongest=segment.kind
  if segment.kind!="storm":continue
  var t:float=float(segment.start)+rng.randf_range(12.,27.)*stretch
  while t<end-10.*stretch:
   strikes.append(t);t+=rng.randf_range(29.,61.)*stretch
 # The specialized prewarm matrix uses kind to select the strongest possible
 # graphical variant. Its interval is the shift envelope, never a short
 # event that inverts the warmup sample's start/end clamp.
 return {"kind":strongest,"start":0.,"end":span,"strikes":strikes,"scripted":true,"segments":segments}

static func at(plan:Dictionary,seconds:float)->Dictionary:
 var segments:Array=plan.segments
 # Small immutable sorted array, upper-bound lookup. Handles jumps and resume.
 var lo:=0;var hi:=segments.size()
 while lo+1<hi:
  var middle:=(lo+hi)/2
  if float(segments[middle].start)<=seconds:lo=middle
  else:hi=middle
 return segments[lo]

static func rain(plan:Dictionary,seconds:float)->float:
 return rain_in(at(plan,seconds),seconds)

static func wet(plan:Dictionary,seconds:float)->float:
 return wet_in(at(plan,seconds),seconds)

static func kind(plan:Dictionary,seconds:float)->String:
 return String(at(plan,seconds).kind)
