extends SceneTree
const D=preload("res://scripts/nightshift/enemy_director.gd")
const P=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
const G=preload("res://scripts/jobs/guard_raid_group.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const C=preload("res://scripts/nightshift/campaign.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+label)
func _initialize()->void:
 var rare:=0
 var eligible:=0
 for seed_value in range(1000):
  var raw:=W.create_shift(0,seed_value)
  var night:Dictionary=raw.night
  night.campaign=C.create(1)
  var rows:Array=night.raids.duplicate(true)
  var radio:int=night.radio_quota
  var old_raccoons:=R.seed_state(seed_value)
  var expected_observers:Array=[]
  var start:=95+posmod(hash([seed_value,"scout-first"]),136)
  var count:=2+posmod(hash([seed_value,"scout-count"]),2)
  for i in count:
   var at:=start+i*360+posmod(hash([seed_value,"scout-gap",i]),61)
   if at<1402:expected_observers.append(at)
  var plan:=D.ensure(night)
  check(D.valid(plan) and plan.errors.is_empty(),"valid default plan")
  check(rows==night.raids and radio==night.radio_quota,"legacy budget identical")
  check(plan==D.build(1,seed_value,1440.,rows.size(),{},rows),"deterministic generation")
  check(R.attach(night)==old_raccoons,"legacy infestation identical")
  G.attach(night)
  check(night.thief_group.scout_plan==expected_observers,"legacy observer timings identical")
  var possible:=0
  for row in rows:
   if row[0]>240:possible+=1
  eligible+=int(possible>=2)
  for e in plan.events:
   if e.kind!="coordinator":continue
   rare+=1
   check(e.at>=180 and e.at<=960 and e.options.reserved_visits.size()==2,"rare event within calibrated bounds")
   for id in e.options.reserved_visits:check(rows[id][0]>e.at+60,"existing future budget")
 check(rare>0 and rare<=120 and rare<eligible,"rare observed event rate")
 var p:=P.named("scripted_example")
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
 check(W._valid_plan(n.raids,1440.),"directed rows accepted by existing watch")
 var profile:=P.named("scout_day")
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
 bad=P.named("scripted_example")
 bad.timeline[0].route_id="left_window_listener"
 check(not D.validate_profile(bad).is_empty(),"reject observer route for thief")
 bad=P.named("scripted_example")
 bad.timeline[1].at=100
 check(not D.validate_profile(bad).is_empty(),"reject incompatible exact thief timing")
 var disabled:=P.named("classic")
 for kind in D.KINDS:disabled.policies[kind].enabled=false
 var z:Dictionary=W.create_shift(0,22).night;z.campaign=C.create(1)
 D.ensure(z,disabled);G.attach(z)
 check(z.raids.is_empty() and z.thief_group.scout_plan.is_empty() and R.attach(z).count==0,"all enemies individually disable")
 check(D.pop_due(z,"coordinator").is_empty(),"disabled coordinator inert")
 print("ENEMY_DIRECTOR ",checks-failures,"/",checks," rare=",rare," eligible=",eligible)
 quit(0 if failures==0 else 1)
