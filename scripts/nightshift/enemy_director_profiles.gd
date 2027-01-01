extends RefCounted
const ShiftPolicy=preload("res://scripts/jobs/guard_shift_policy.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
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

static func named(name:String,span:float=ShiftPolicy.CURRENT,configured:=false)->Dictionary:
 var selected:=name if PRESETS.has(name) else "classic"
 var base:=CLASSIC.duplicate(true)
 # Default windows are proportional; explicitly authored overrides remain
 # exact active seconds. In-progress 24-minute plans remain authoritative.
 if ShiftPolicy.scales_defaults(span,configured):
  for kind in KINDS:
   base.policies[kind].earliest=maxi(32,ShiftPolicy.default_event_time(base.policies[kind].earliest,span,configured))
   base.policies[kind].latest=maxi(base.policies[kind].earliest,ShiftPolicy.default_event_time(base.policies[kind].latest,span,configured))
 var result:=_merge(base,PRESETS.get(selected,{}));result.id=selected
 return result

static func for_day(day:int,span:float=ShiftPolicy.CURRENT,configured:=false,profile:int=ShiftPolicy.CLOCK_PROFILE)->Dictionary:
 return compile_day(day,span,Config.for_day(day).enemies,profile,configured)

# Human-facing time values are compiled into the established enemy appointment
# format. No second NPC scheduler is necessary. A specific observer/raccoon
# appointment opts that kind into directed mode; thief overrides require an
# explicit policy because they replace the ordinary headcount.
static func compile_day(day:int,span:float,authored:Dictionary,clock_profile:int=ShiftPolicy.CLOCK_PROFILE,configured:=false)->Dictionary:
 var result:=named(String(DAY_PROFILE.get(day,"classic")),span,configured)
 result=_merge(result,DAY_OVERRIDES.get(day,{}))
 result=_merge(result,authored)
 if not result.get("policies") is Dictionary or not result.get("timeline") is Array:return result
 for kind:Variant in result.policies:
  var policy:Variant=result.policies[kind]
  if not policy is Dictionary:continue
  for edge:String in ["earliest","latest"]:
   var clock_key:=edge+"_time"
   if policy.has(clock_key):
    var cycle:Variant=policy.get(edge+"_cycle",0)
    var at:=ShiftPolicy.at_clock(policy[clock_key],span,clock_profile,cycle) if cycle is int else -1.
    policy.erase(edge+"_cycle")
    policy[edge]=ceili(at-.00001) if at>=0. else -1
    policy.erase(clock_key)
 if authored.get("policies",{}) is Dictionary and authored.get("policies",{}).has("observer") and result.policies.get("observer") is Dictionary:
  if String(result.policies.observer.get("route_id","" )).is_empty():result.policies.observer.route_id="north_tenement_rooftop_silhouette"
 for event:Variant in result.timeline:
  if not event is Dictionary:continue
  var kind:String=str(event.get("kind",""))
  if event.has("time"):
   var cycle:Variant=event.get("cycle",0)
   var at:=ShiftPolicy.at_clock(event.time,span,clock_profile,cycle) if cycle is int else -1.
   event.erase("cycle")
   event.at=ceili(at-.00001) if at>=0. and not event.has("at") else -1
   event.erase("time")
  if not event.has("count"):event.count=1
  # The new day authoring interface never sends an unspecified scenic
  # lookout down a random ground path. Old stored scene-route IDs remain
  # readable in the legacy enemy scheduler. Full threat uses coordinator.
  if kind=="observer" and authored.has("timeline") and not event.has("route_id"):
   event.route_id="north_tenement_rooftop_silhouette"
  if kind in ["observer","raccoons","coordinator"] and authored.get("policies",{}) is Dictionary and not authored.get("policies",{}).has(kind):
   result.policies[kind].enabled=true
   result.policies[kind].mode="directed"
 return result
