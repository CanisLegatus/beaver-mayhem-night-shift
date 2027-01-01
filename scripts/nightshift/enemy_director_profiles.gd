extends RefCounted
const ShiftPolicy=preload("res://scripts/jobs/guard_shift_policy.gd")
## Editor-facing Night Shift encounter profiles. Numeric times are ACTIVE seconds,
## not the compressed clock printed at the desk. A day override changes enemies
## only; campaign task/earnings/checkout remain in campaign.gd.
##
## mode "legacy" delegates to the original seeded scheduler unchanged.
## mode "directed" replaces that kind's scheduler with the events below.
## enabled=false disables that kind, regardless of its chance.
const KINDS:=["thief","raccoons","observer","coordinator"]
const CLASSIC:={
 "id":"classic",
 "policies":{
  "thief":{"mode":"legacy","enabled":true,"chance":1.0,"min_count":0,"max_count":0,"earliest":32,"latest":1402},
  "raccoons":{"mode":"legacy","enabled":true,"chance":1.0,"min_count":0,"max_count":0,"earliest":65,"latest":480,"options":{"animals_min":2,"animals_max":8}},
  "observer":{"mode":"directed","enabled":false,"chance":0.0,"min_count":0,"max_count":0,"earliest":95,"latest":1300},
  "coordinator":{"mode":"directed","enabled":true,"chance":0.08,"min_count":1,"max_count":1,"earliest":180,"latest":960,
   "options":{"wave_count":2,"signal_window":22.0,"flashlight_hold":2.0}}
 },
 "timeline":[]
}
# Empty registries by design: the architecture is ready, but authored campaign
# encounter profiles are not being introduced by this change.
const PRESETS:={}
const DAY_PROFILE:={}
const DAY_OVERRIDES:={}

static func _merge(target:Dictionary,patch:Dictionary)->Dictionary:
 var result:=target.duplicate(true)
 for key in patch:
  if patch[key] is Dictionary and result.get(key) is Dictionary:
   result[key]=_merge(result[key],patch[key])
  else:result[key]=patch[key].duplicate(true) if patch[key] is Array or patch[key] is Dictionary else patch[key]
 return result

static func named(name:String,span:float=ShiftPolicy.CURRENT)->Dictionary:
 var selected:=name if PRESETS.has(name) else "classic"
 var base:=CLASSIC.duplicate(true)
 # Default windows are proportional; explicitly authored overrides remain
 # exact active seconds. In-progress 24-minute plans remain authoritative.
 if span==ShiftPolicy.CURRENT:
  for kind in KINDS:
   base.policies[kind].earliest=maxi(32,ShiftPolicy.default_event_time(base.policies[kind].earliest,span))
   base.policies[kind].latest=maxi(base.policies[kind].earliest,ShiftPolicy.default_event_time(base.policies[kind].latest,span))
 var result:=_merge(base,PRESETS.get(selected,{}));result.id=selected
 return result

static func for_day(day:int,span:float=ShiftPolicy.CURRENT)->Dictionary:
 var result:=named(String(DAY_PROFILE.get(day,"classic")),span)
 return _merge(result,DAY_OVERRIDES.get(day,{}))
