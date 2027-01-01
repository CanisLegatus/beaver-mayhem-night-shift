extends RefCounted
## Active shift duration contract. This is independent of the apartment clock.
## Never reinterpret a persisted duration or regenerate a stored schedule.
const DEFAULT_MINUTES:=14
const CURRENT:=DEFAULT_MINUTES*60.
const PREVIOUS_PAID:=1440.0
const LEGACY_STANDARD:=960.0 # older paid watch / quarry
const LEGACY_SHORT:=720.0
const MIN_MINUTES:=1
# The director's existing safety envelope is 86400 active seconds. It is
# not a set of preset durations; every whole minute through 24 real hours
# (including 1000) is supported.
const MAX_MINUTES:=1440
const LEGACY_TEST_SPANS:=[720.,780.,840.,900.,960.,1020.,1080.,1140.,1200.,1260.,1320.,1380.,1440.]
const AUTHORED_POLICY:=1
const POLICY_KEY:="duration_policy"

static func accepts(span:Variant)->bool:
 return (span is int or span is float) and is_finite(float(span)) and span>=MIN_MINUTES*60 and span<=MAX_MINUTES*60 and fmod(float(span),60.)==0.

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

static func authored(n:Dictionary)->bool:
 return n.get(POLICY_KEY,0)==AUTHORED_POLICY

static func scales_defaults(span:float,configured:=false)->bool:
 # v0.4.x 12/16-minute saves had historical absolute defaults. Their
 # already persisted schedules, and any lazy defaults, remain unchanged.
 return configured or span not in [LEGACY_SHORT,LEGACY_STANDARD,PREVIOUS_PAID]

static func default_event_time(seconds:float,span:float,configured:=false)->int:
 return scaled_paid_seconds(seconds,span) if scales_defaults(span,configured) else roundi(seconds)

static func fatigue_ratio(n:Dictionary)->float:
 var span:float=float(n.get("checkin",{}).get("duration",0.))
 if n.get("clock_profile",0)==FIXED_CLOCK_PROFILE:return CURRENT/LEGACY_STANDARD
 return span/LEGACY_STANDARD if authored(n) or span in [CURRENT,PREVIOUS_PAID] else 1.0

static func weather_ratio(span:float)->float:
 return span/LEGACY_SHORT

# Canonical civil clock and inverse. GuardNight retains compatibility wrappers.
const CLOCK_START:=20*60
const CLOCK_MINUTES:=13*60
const CLOCK_PROFILE:=1 # saved stretching-night profile, unchanged
const FIXED_CLOCK_PROFILE:=2
const DAY_SECONDS:=1440. # full 24h civil cycle = 24 real minutes
const DAYLIGHT_SECONDS:=DAY_SECONDS-CURRENT
const DAYLIGHT_MINUTES:=1440-CLOCK_MINUTES
const CLOCK_KNOTS=[Vector2(0.,0.),Vector2(.10,90.),Vector2(.18,180.),Vector2(.78,360.),Vector2(.90,480.),Vector2(1.,780.)]
static func civil_fraction(seconds:float,span:float,profile:int=0)->float:
 if profile==FIXED_CLOCK_PROFILE:
  var local:=fposmod(clampf(seconds,0.,span),DAY_SECONDS)
  if local<=CURRENT:return civil_fraction(local,CURRENT,CLOCK_PROFILE)
  return 1.+(local-CURRENT)/DAYLIGHT_SECONDS*DAYLIGHT_MINUTES/CLOCK_MINUTES
 var f:=clampf(seconds/span,0.,1.)
 if profile!=CLOCK_PROFILE:return f
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if f<=b.x:return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,f))/CLOCK_MINUTES
 return 1.
static func active_seconds_at_minutes(minutes:float,span:float,profile:int=0)->float:
 if profile==FIXED_CLOCK_PROFILE:
  var cycles:=maxi(0,floori(minutes/1440.))
  var local:=fposmod(maxf(0.,minutes),1440.)
  return cycles*DAY_SECONDS+(active_seconds_at_minutes(local,CURRENT,CLOCK_PROFILE) if local<=CLOCK_MINUTES else CURRENT+(local-CLOCK_MINUTES)/DAYLIGHT_MINUTES*DAYLIGHT_SECONDS)
 var m:=clampf(minutes,0.,CLOCK_MINUTES)
 if profile!=CLOCK_PROFILE:return m*span/CLOCK_MINUTES
 for i in range(1,CLOCK_KNOTS.size()):
  var a:Vector2=CLOCK_KNOTS[i-1];var b:Vector2=CLOCK_KNOTS[i]
  if m<=b.y:return lerpf(a.x,b.x,inverse_lerp(a.y,b.y,m))*span
 return span
# 20:00–09:00 inclusive; reject daytime outside the watch, malformed values.
static func at_clock(time:Variant,span:float,profile:int=CLOCK_PROFILE,cycle:int=0)->float:
 if not time is String or time.length()!=5 or time[2]!=":":return -1.
 var h:String=time.substr(0,2);var m:String=time.substr(3,2)
 if not h.is_valid_int() or not m.is_valid_int() or h!=str(int(h)).pad_zeros(2) or m!=str(int(m)).pad_zeros(2):return -1.
 if int(h)<0 or int(h)>23 or int(m)<0 or int(m)>59:return -1.
 var elapsed:=posmod(int(h)*60+int(m)-CLOCK_START,1440)
 if cycle<0 or cycle>MAX_MINUTES:return -1.
 if profile!=FIXED_CLOCK_PROFILE and (elapsed>CLOCK_MINUTES or cycle!=0):return -1.
 var at:=active_seconds_at_minutes(float(elapsed+cycle*1440),span,profile)
 return at if at<=span+.000001 else -1.

static func clock_at(seconds:float,span:float,profile:int)->String:
 var minutes:=posmod(CLOCK_START+floori(civil_fraction(seconds,span,profile)*CLOCK_MINUTES+.000001),1440)
 return "%02d:%02d"%[minutes/60,minutes%60]

static func cycle_index(seconds:float,profile:int)->int:
 return maxi(0,floori(seconds/DAY_SECONDS)) if profile==FIXED_CLOCK_PROFILE else 0
