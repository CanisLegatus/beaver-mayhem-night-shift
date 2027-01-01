extends RefCounted
## Active shift duration contract. This is independent of the apartment clock.
## Never reinterpret a persisted duration or regenerate a stored schedule.
const CURRENT:=840.0
const PREVIOUS_PAID:=1440.0
const LEGACY_STANDARD:=960.0 # older paid watch / quarry
const LEGACY_SHORT:=720.0
const SUPPORTED:=[LEGACY_SHORT,LEGACY_STANDARD,CURRENT,PREVIOUS_PAID]

static func accepts(span:Variant)->bool:
 return span in SUPPORTED

static func duration(n:Dictionary)->float:
 var gate:Variant=n.get("checkin",{})
 var span:Variant=gate.get("duration",n.get("span",LEGACY_STANDARD)) if gate is Dictionary else LEGACY_STANDARD
 return float(span) if accepts(span) else LEGACY_STANDARD

# The old 24-minute schedule defined the paid encounter budget. Keep RNG draws
# unchanged and scale counts/times only at the existing rounding boundary.
static func paid_ratio(span:float)->float:
 return span/PREVIOUS_PAID

# Legacy, already-saved schedules use their original absolute windows.
static func scaled_paid_seconds(seconds:float,span:float)->int:
 return roundi(seconds*span/PREVIOUS_PAID)

static func default_event_time(seconds:float,span:float)->int:
 return scaled_paid_seconds(seconds,span) if span==CURRENT else roundi(seconds)

static func fatigue_ratio(n:Dictionary)->float:
 var span:float=float(n.get("checkin",{}).get("duration",0.))
 return span/LEGACY_STANDARD if span in [CURRENT,PREVIOUS_PAID] else 1.0

static func weather_ratio(span:float)->float:
 return span/LEGACY_SHORT

# Canonical civil clock and inverse. GuardNight retains compatibility wrappers.
const CLOCK_START:=20*60
const CLOCK_MINUTES:=13*60
const CLOCK_PROFILE:=1
const CLOCK_KNOTS=[Vector2(0.,0.),Vector2(.10,90.),Vector2(.18,180.),Vector2(.78,360.),Vector2(.90,480.),Vector2(1.,780.)]
static func civil_fraction(seconds:float,span:float,profile:int=0)->float:
 var f:=clampf(seconds/span,0.,1.)
 if profile!=CLOCK_PROFILE:return f
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if f<=b.x:return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,f))/CLOCK_MINUTES
 return 1.
static func active_seconds_at_minutes(minutes:float,span:float,profile:int=0)->float:
 var m:=clampf(minutes,0.,CLOCK_MINUTES)
 if profile!=CLOCK_PROFILE:return m*span/CLOCK_MINUTES
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if m<=b.y:return lerpf(a.x,b.x,inverse_lerp(a.y,b.y,m))*span
 return span
# 20:00–09:00 inclusive; reject daytime outside the watch, malformed values.
static func at_clock(time:Variant,span:float,profile:int=CLOCK_PROFILE)->float:
 if not time is String or time.length()!=5 or time[2]!=":":return -1.
 var h:String=time.substr(0,2);var m:String=time.substr(3,2)
 if not h.is_valid_int() or not m.is_valid_int() or h!=str(int(h)).pad_zeros(2) or m!=str(int(m)).pad_zeros(2):return -1.
 if int(h)<0 or int(h)>23 or int(m)<0 or int(m)>59:return -1.
 var elapsed:=posmod(int(h)*60+int(m)-CLOCK_START,1440)
 if elapsed>CLOCK_MINUTES:return -1.
 return active_seconds_at_minutes(float(elapsed),span,profile)
