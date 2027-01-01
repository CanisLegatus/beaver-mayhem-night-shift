extends SceneTree
const D=preload("res://scripts/nightshift/enemy_director.gd")
const P=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
const G=preload("res://scripts/jobs/guard_raid_group.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const C=preload("res://scripts/nightshift/campaign.gd")
# Synthetic fixtures exercise the architecture; these profiles are not part
# of the shipped campaign configuration or selected by any real game day.
const TEST_PROFILES:={
 "classic":{},
 "raccoon_day":{
  "policies":{"raccoons":{"mode":"directed","enabled":true,"chance":1.0,"min_count":1,"max_count":1,"earliest":150,"latest":300,"options":{"animals_min":8,"animals_max":15}},
   "coordinator":{"enabled":false}}
 },
 "scout_day":{
  "policies":{"thief":{"mode":"directed","enabled":true,"chance":1.0,"min_count":3,"max_count":6,"earliest":120,"latest":750},"observer":{"mode":"directed","enabled":true,"chance":1.0,"min_count":3,"max_count":4,"earliest":90,"latest":720},
   "coordinator":{"mode":"directed","enabled":true,"chance":0.0}},
  "timeline":[{"id":"scout_story_01","kind":"coordinator","at":420,"count":1,"options":{"wave_count":2}},
   {"id":"scout_followup_1","kind":"thief","at":600,"count":1},{"id":"scout_followup_2","kind":"thief","at":720,"count":1}]
 },
 "scripted_example":{
  "policies":{"thief":{"mode":"directed","enabled":true,"chance":1.0,"min_count":2,"max_count":4,"earliest":120,"latest":700},
    "observer":{"mode":"directed","enabled":true,"chance":0.0},"raccoons":{"mode":"directed","enabled":true,"chance":0.0}},
  "timeline":[{"id":"front_opening","kind":"thief","at":90,"count":1,"route_id":"front_green_bin_attempt"},
   {"id":"classic_followup","kind":"thief","at":300,"count":1,"options":{"style":"direct"}},
   {"id":"roof_story","kind":"observer","at":510,"count":1,"route_id":"booth_roof_window_inversion"},
   {"id":"raccoon_story","kind":"raccoons","at":720,"count":8}]
 }
}
func fixture_profile(name:String)->Dictionary:
 var result:=P._merge(P.named("classic"),TEST_PROFILES[name]);result.id=name
 return result
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+label)
func _initialize()->void:
 check(P.PRESETS.is_empty() and P.DAY_PROFILE.is_empty() and P.DAY_OVERRIDES.is_empty(),"no authored campaign profiles installed")
 var rare:=0
 var eligible:=0
 for seed_value in range(1000):
  var raw:=W.create_shift(0,seed_value)
  var night:Dictionary=raw.night
  night.campaign=C.create(1)
  var rows:Array=night.raids.duplicate(true)
  var radio:int=night.radio_quota
  var old_raccoons:=R.seed_state(seed_value,0,-1.,W.SHIFT_DURATION)
  var plan:=D.ensure(night)
  check(D.valid(plan) and plan.errors.is_empty(),"valid default plan")
  check(rows==night.raids and radio==night.radio_quota,"legacy budget identical")
  check(plan==D.build(1,seed_value,W.SHIFT_DURATION,rows.size(),{},rows),"deterministic generation")
  check(R.attach(night)==old_raccoons,"legacy infestation identical")
  G.attach(night)
  check(night.thief_group.scout_plan.is_empty(),"no automatic decorative observer appointments")
  var possible:=0
  for row in rows:
   if row[0]>165:possible+=1
  eligible+=int(possible>=2)
  for e in plan.events:
   if e.kind!="coordinator":continue
   rare+=1
   check(e.at>=105 and e.at<=560 and e.options.reserved_visits.size()==2,"rare event within calibrated bounds")
   for id in e.options.reserved_visits:check(rows[id][0]>e.at+60,"existing future budget")
 check(rare>0 and rare<=120 and rare<eligible,"rare observed event rate")
 # An already saved shift retains its pending former appointment list,
 # unlike a newly created shift. It is not migrated by changing route IDs.
 var previous:Dictionary=W.create_shift(0,123).night
 previous.campaign=C.create(1)
 D.ensure(previous);G.attach(previous)
 previous.thief_group.scout_plan=[170,550]
 var prior_copy:Dictionary=bytes_to_var(var_to_bytes(previous))
 G.attach(prior_copy)
 check(prior_copy.thief_group.scout_plan==[170,550] and W.valid(prior_copy),"previous saved appointments remain valid and unchanged")
 var p:=fixture_profile("scripted_example")
 var n:Dictionary=W.create_shift(0,123).night
 n.campaign=C.create(2)
 var plan:=D.ensure(n,p)
 check(plan.errors.is_empty() and D.valid(plan),"scripted plan valid")
 check(n.radio_quota==0 and n.raids[0][0]==90,"scripted guaranteed ordinary arrival")
 var found:=false
 for i in n.raids.size():
  if n.raids[i][0]==300:
   found=true
   check(G._route_for(n,{},i,25,[25,27],false)<0,"configured classic direct")
 check(found,"exact second guaranteed ordinary arrival")
 check(G._route_for(n,{"actors":[]},0,25,[25,27],false)==D.route_index("front_green_bin_attempt","thief"),"exact stable route override")
 G.attach(n)
 check(n.thief_group.scout_plan==[510],"exact configured observer time")
 var r:=R.attach(n)
 check(r.start==720.0 and r.count==8 and r.actors[0].at==720.0,"exact configured infestation")
 check(n.campaign.phase=="awaiting" and n.campaign.required==1,"campaign unchanged")
 check(W._valid_plan(n.raids,W.SHIFT_DURATION),"directed rows accepted by existing watch")
 var profile:=fixture_profile("scout_day")
 var m:Dictionary=W.create_shift(0,44).night
 m.campaign=C.create(2)
 var mp:=D.ensure(m,profile)
 check(mp.errors.is_empty() and D.valid(mp),"scout day valid")
 m.seconds=419.0
 check(D.pop_due(m,"coordinator").is_empty(),"not fired early")
 m.seconds=420.0
 var due:=D.pop_due(m,"coordinator")
 check(due.size()==1 and due[0].guaranteed and due[0].id=="scout_story_01","exact guaranteed coordinator arrival")
 var restored:Dictionary=bytes_to_var(var_to_bytes(m))
 check(D.valid(restored.enemy_director),"save roundtrip valid")
 check(D.pop_due(restored,"coordinator").is_empty(),"no duplicate after reload")
 var old:Dictionary=W.create_shift(0,22).night
 old.campaign=C.create(1);old.seconds=200.
 check(D.ensure(old).events.is_empty(),"old in-progress save preserved")
 var bad:=P.named("classic")
 bad.policies.coordinator.chance=1.1
 check(not D.validate_profile(bad).is_empty(),"reject bad probability")
 bad=fixture_profile("scripted_example")
 bad.timeline[0].route_id="left_window_listener"
 check(not D.validate_profile(bad).is_empty(),"reject observer route for thief")
 bad=fixture_profile("scripted_example")
 bad.timeline[1].at=100
 check(not D.validate_profile(bad).is_empty(),"reject incompatible exact thief timing")
 bad=P.named("classic")
 bad.policies.coordinator.options.wave_count=1
 check(not D.validate_profile(bad).is_empty(),"reject unsupported single-member coordination")
 bad=P.named("classic")
 bad.policies.coordinator.options.signal_window=60.
 check(not D.validate_profile(bad).is_empty(),"reject unsupported signal duration")
 bad=P.named("classic")
 bad.policies.coordinator.options.flashlight_hold=5.
 check(not D.validate_profile(bad).is_empty(),"reject unsupported flashlight hold")
 var disabled:=P.named("classic")
 for kind in D.KINDS:disabled.policies[kind].enabled=false
 var z:Dictionary=W.create_shift(0,22).night;z.campaign=C.create(1)
 D.ensure(z,disabled);G.attach(z)
 check(z.raids.is_empty() and z.thief_group.scout_plan.is_empty() and R.attach(z).count==0,"all enemies individually disable")
 check(D.pop_due(z,"coordinator").is_empty(),"disabled coordinator inert")
 print("ENEMY_DIRECTOR ",checks-failures,"/",checks," rare=",rare," eligible=",eligible)
 quit(0 if failures==0 else 1)
