extends RefCounted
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
  "observer":{"mode":"legacy","enabled":true,"chance":1.0,"min_count":0,"max_count":0,"earliest":95,"latest":1300},
  "coordinator":{"mode":"directed","enabled":true,"chance":0.08,"min_count":1,"max_count":1,"earliest":180,"latest":960,
   "options":{"wave_count":2,"signal_window":12.0,"flashlight_hold":2.0}}
 },
 "timeline":[]
}
# Completely optional templates. They are NOT selected by either current
# campaign day. Set DAY_PROFILE[day] to a name when the story calls for it.
const PRESETS:={
 "classic":{},
 "raccoon_day":{
  "policies":{"raccoons":{"mode":"directed","enabled":true,"chance":1.0,"min_count":1,"max_count":1,"earliest":150,"latest":300,"options":{"animals_min":8,"animals_max":15}},
   "coordinator":{"enabled":false}}
 },
 "scout_day":{
  "policies":{"thief":{"mode":"directed","enabled":true,"chance":1.0,"min_count":3,"max_count":6,"earliest":120,"latest":1250},"observer":{"mode":"directed","enabled":true,"chance":1.0,"min_count":3,"max_count":4,"earliest":90,"latest":1150},
   "coordinator":{"mode":"directed","enabled":true,"chance":0.0}},
  "timeline":[{"id":"scout_story_01","kind":"coordinator","at":420,"count":1,"options":{"wave_count":2}},
   {"id":"scout_followup_1","kind":"thief","at":600,"count":1},{"id":"scout_followup_2","kind":"thief","at":720,"count":1}]
 },
 "scripted_example":{
  "policies":{"thief":{"mode":"directed","enabled":true,"chance":1.0,"min_count":2,"max_count":4,"earliest":120,"latest":1100},
    "observer":{"mode":"directed","enabled":true,"chance":0.0},"raccoons":{"mode":"directed","enabled":true,"chance":0.0}},
  "timeline":[{"id":"front_opening","kind":"thief","at":90,"count":1,"route_id":"front_green_bin_attempt"},
   {"id":"classic_followup","kind":"thief","at":300,"count":1,"options":{"style":"direct"}},
   {"id":"roof_story","kind":"observer","at":510,"count":1,"route_id":"booth_roof_window_inversion"},
   {"id":"raccoon_story","kind":"raccoons","at":720,"count":8}]
 }
}
const DAY_PROFILE:={1:"classic",2:"classic"}
# An individual day can patch the selected named profile, including a complete
# replacement timeline. Empty by design for today's two released days.
const DAY_OVERRIDES:={}

static func _merge(target:Dictionary,patch:Dictionary)->Dictionary:
 var result:=target.duplicate(true)
 for key in patch:
  if patch[key] is Dictionary and result.get(key) is Dictionary:
   result[key]=_merge(result[key],patch[key])
  else:result[key]=patch[key].duplicate(true) if patch[key] is Array or patch[key] is Dictionary else patch[key]
 return result

static func named(name:String)->Dictionary:
 var selected:=name if PRESETS.has(name) else "classic"
 var result:=_merge(CLASSIC,PRESETS[selected]);result.id=selected
 return result

static func for_day(day:int)->Dictionary:
 var result:=named(String(DAY_PROFILE.get(day,"classic")))
 return _merge(result,DAY_OVERRIDES.get(day,{}))
