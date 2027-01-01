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
