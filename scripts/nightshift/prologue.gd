extends RefCounted
## Home chapter only. Campaign.day() still addresses paid watches 1–3.
## Empty state denotes a pre-prologue/legacy profile or an already-entered shift.
const SCHEMA:=1
const PHASES:=["bed","unread","ringing","hired","complete"]

static func fresh()->Dictionary:
 return {"schema":SCHEMA,"phase":"bed","clock_hour":9.0}

static func valid(value:Variant)->bool:
 if not value is Dictionary or value.get("schema")!=SCHEMA:return false
 if value.get("phase") not in PHASES:return false
 var hour:Variant=value.get("clock_hour",9.0)
 return (hour is float or hour is int) and is_finite(float(hour)) and float(hour)>=0.0 and float(hour)<24.0

static func restore(value:Variant)->Dictionary:
 if not valid(value):return {}
 return {"schema":SCHEMA,"phase":str(value.phase),"clock_hour":float(value.get("clock_hour",9.0))}

static func active(value:Dictionary)->bool:
 return valid(value) and value.phase!="complete"

static func transition(old:Dictionary,next:Dictionary)->bool:
 if not valid(old) or not valid(next):return false
 var from:=PHASES.find(old.phase)
 var to:=PHASES.find(next.phase)
 return to==from or to==from+1
