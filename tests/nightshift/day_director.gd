extends SceneTree
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const D=preload("res://scripts/nightshift/day_director.gd")
const E=preload("res://scripts/nightshift/enemy_director.gd")
const P=preload("res://scripts/nightshift/enemy_director_profiles.gd")
const Radio=preload("res://scripts/jobs/guard_radio_wave.gd")
const Chatter=preload("res://scripts/jobs/guard_radio_chatter.gd")
const WeatherPlan=preload("res://scripts/jobs/guard_weather_script.gd")
var checks:=0
var fails:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:fails+=1;printerr("FAIL day director: ",label)
func sample(seed_value:int=1337)->Dictionary:
 var n:Dictionary=Watch.create_shift(0,seed_value).night
 n.campaign=Campaign.create(1)
 return n
func start(n:Dictionary)->void:
 CheckIn.begin(n.checkin,func():return 250,func(_delta):return false)
func _initialize()->void:
 check(Config.last_day()==3 and Config.day(4)==3,"third chapter is final; future day clamps")
 check(Config.valid_mission(Config.mission(1)) and Config.valid_mission(Config.mission(2)),"current day configs valid")
 for day:int in [1,2]:
  check((day==2 or Config.mission(day)==Config.legacy_mission(day)) and Config.for_day(day).calls.is_empty() and Config.for_day(day).radio.is_empty() and Config.for_day(day).enemies.is_empty(),"day %d untouched"%day)
 check(Config.valid_mission(Config.mission(3)) and Config.mission(3).required==1 and Config.mission(3).loan=="lights_out" and Config.mission(3).rewards==[15] and Config.mission(3).games==["lights_out"] and Config.mission(3).variant=="4x4","day 3 assigned 4x4 Lights Out independently")
 check(Config.mission(2).loan=="mastermind" and Config.mission(2).games==["mastermind"] and Config.mission(2).variant=="code4","day 2 Mastermind fixed classic variant")
 var registry:=Config.DAYS.duplicate(true)
 registry[3]={"title":"Наблюдатель","mission_from":2,"mission":{"required":2}}
 var inherited:=Config.mission_for(registry,3)
 check(Config.valid_mission(inherited) and inherited.games==["mastermind"] and inherited.required==2 and inherited.title=="Наблюдатель","short new day inherits mission only")
 var bad_loan:=inherited.duplicate(true);bad_loan.loan="fifteeen"
 check(not Config.valid_mission(bad_loan),"unknown physical case rejected")
 bad_loan.loan="fifteen";check(not Config.valid_mission(bad_loan),"mismatched loan and game rejected")
 var poker:=Config.legacy_mission(2);poker.games=["holdem"]
 check(not Config.valid_mission(poker),"unpriced game requires explicit reward policy")
 poker.reward_unpriced_win=true
 check(Config.valid_mission(poker),"known card game can use actual deck and explicit default reward")
 var poker_n:=sample();poker_n.campaign.spec=poker;poker_n.campaign.required=poker.required;start(poker_n)
 check(Campaign.record_win(poker_n,"holdem","fixture:authentic",0)==15,"explicit unpriced victory earns configured reward only")
 registry[3].mission_from=3
 check(Config.mission_for(registry,3).is_empty(),"cyclic mission inheritance rejected")
 for span:float in Clock.LEGACY_TEST_SPANS:
  for profile:int in [0,1]:
   for stamp:String in ["20:00","21:15","23:59","00:00","01:00","02:00","02:30","08:59","09:00"]:
    var s:=Clock.at_clock(stamp,span,profile)
    var n:Dictionary={"seconds":s,"span":span,"clock_profile":profile}
    check(s>=0. and Watch.clock(n)==stamp,"clock inverse %s %s %s actual %s"%[span,profile,stamp,Watch.clock(n)])
 for bad:String in ["2:30","02:60","24:00","18:00","09:01","ab:cd","+2:00"," 2:00"]:
  check(Clock.at_clock(bad,840.)<0.,"reject invalid clock "+bad)
 for seed_value:int in range(128):
  var old:=sample(seed_value);var fresh:=sample(seed_value)
  var old_plan:=E.ensure(old);D.ensure(fresh)
  check(old_plan==fresh.enemy_director and old.raids==fresh.raids and old.radio_quota==fresh.radio_quota,"legacy seed fingerprint %d"%seed_value)
  check(fresh.day_director.events.is_empty() and not fresh.has("weather_script"),"no production test stories or forced weather")
 for seed_value:int in range(128):
  var day2:=sample(seed_value);day2.campaign=Campaign.create(2)
  var day2_old:=sample(seed_value);day2_old.campaign=Campaign.create(2)
  var old_plan:=E.ensure(day2_old);D.ensure(day2)
  check(day2.enemy_director==old_plan and day2.raids==day2_old.raids and day2.radio_quota==day2_old.radio_quota and day2.day_director.events.is_empty() and not day2.has("weather_script"),"Day2 unchanged seed %d"%seed_value)
  var day3:=sample(seed_value);day3.campaign=Campaign.create(3)
  var story:=D.ensure(day3)
  check(D.valid(story) and Watch.valid(day3) and story.events.size()==2 and day3.raids.size()==day2.raids.size() and day3.radio_quota==day2.radio_quota,"Day3 genuine profile and unchanged theft budget seed %d"%seed_value)
  var actors:=E.events_of(day3,"coordinator")
  check(actors.size()==1 and actors[0].id=="day3_neighbor_roof" and actors[0].guaranteed and actors[0].options.reserved_visits.size()==2 and E.events_of(day3,"observer").is_empty() and Watch.clock({"seconds":actors[0].at,"span":Clock.duration(day3),"clock_profile":day3.clock_profile})=="02:30","authorial roof appointment civil time seed %d"%seed_value)
  var same_rows:=true
  for i in day3.raids.size():same_rows=same_rows and day3.raids[i].slice(1)==day2.raids[i].slice(1)
  check(same_rows and actors.size()==1 and day3.raids[actors[0].options.reserved_visits[0]][0]>actors[0].at+60,"only necessary appointment times move, same actors and budget")
  check(story.events[0].id=="palych_hello" and story.events[1].id=="palych_warning" and Watch.clock({"seconds":story.events[1].at,"span":Clock.duration(day3),"clock_profile":day3.clock_profile})=="02:00","actual warning civil time seed %d"%seed_value)
  start(day3)
  Watch.tick(day3,story.events[0].at-day3.seconds)
  D.advance(day3)
  check(D.call_status(day3).id=="palych_hello" and D.answer(day3) and D.choose(day3,"phone","palych_hello","hello","ask_cards"),"Palych greeting branch")
  check(D.dialogue_view(D.call_status(day3)).node=="cards","correct branch committed")
  day3=bytes_to_var(var_to_bytes(day3))
  check(Watch.valid(day3) and D.dialogue_view(D.call_status(day3)).node=="cards","mid-call save preserves branch")
  check(D.next(day3,"phone","palych_hello","cards"),"non-choice continues to remote ending")
  Watch.tick(day3,7.)
  D.advance(day3)
  check(D.call_status(day3).is_empty(),"remote greeting ends automatically")
  Watch.tick(day3,story.events[1].at-day3.seconds)
  D.advance(day3)
  check(D.answer(day3) and D.choose(day3,"phone","palych_warning","warning","ask_roof"),"02:00 warning branch")
  Watch.tick(day3,7.)
  D.advance(day3)
  check(D.call_status(day3).is_empty() and Watch.valid(day3),"warning remote close valid")
 # The 02:30 guarantee must not silently disappear on quiet seeds,
 # on a previously early final pair, or when the ordinary radio wave exists.
 for seed_value:int in range(1024):
  var day3:=sample(seed_value);day3.campaign=Campaign.create(3)
  var before:Dictionary=Watch.shift_budget(seed_value)
  var plan:=D.ensure(day3)
  var appointments:=E.events_of(day3,"coordinator")
  Radio.attach(day3)
  check(D.valid(plan) and Watch.valid(day3) and appointments.size()==1 and appointments[0].guaranteed and day3.raids.size()+day3.radio_quota==before.total and (day3.radio_quota==0 or (not day3.radio.is_empty() and day3.radio.wanted==day3.radio_quota)),"guaranteed Day3 seeded schedule and ordinary headcount")
 var missed3:=sample(123);missed3.campaign=Campaign.create(3);D.ensure(missed3);start(missed3)
 Watch.tick(missed3,Clock.at_clock("02:30",Clock.duration(missed3))+.01);D.advance(missed3)
 check(missed3.day_director.events.all(func(e):return e.result=="missed"),"missed greetings do not invent replies")
 check(E.events_of(missed3,"coordinator").size()==1 and E.events_of(missed3,"coordinator")[0].id=="day3_neighbor_roof","missed warning does not cancel unconditional coordinator")
 var rollover:=sample();rollover.campaign=Campaign.create(2);start(rollover);rollover.seconds=4.
 Campaign.answer(rollover);Campaign.record_win(rollover,"mastermind","real:day2",0);Campaign.report(rollover)
 check(Campaign.next_day(rollover,2)==3,"successful Day2 advances to Day3")
 rollover.campaign=Campaign.create(3);Campaign.answer(rollover);Campaign.record_win(rollover,"lights_out","real:day3",0);Campaign.report(rollover)
 check(Campaign.next_day(rollover,3)==3,"successful final Day3 repeats")
 var cfg:={"calls":[{"id":"warning","time":"02:00","caller":"Начальство","text":"Будьте внимательнее.","answer":"Принято.","until":"02:25"},{"id":"followup","time":"02:02","caller":"Палыч","text":"Доброе утро.","expires_after":15.}],"radio":[{"id":"notice","time":"02:15","text":"Контрольная связь","condition":{"event":"warning","result":"answered"}},{"id":"miss","time":"02:20","text":"Пропущен вызов","condition":{"event":"warning","result":"missed"}}],"enemies":{"timeline":[{"id":"roof_story","kind":"observer","time":"02:30","route_id":"north_tenement_rooftop_silhouette"}]},"weather":{"mode":"scripted","initial":"clear","changes":[{"time":"00:00","state":"rain"},{"time":"02:30","state":"storm"}]}}
 var n:=sample();var duration:=Clock.duration(n)
 var plan:=D.ensure(n,cfg)
 check(D.valid(plan) and Watch.valid(n),"frozen production watch validates")
 check(n.enemy_director.modes.thief=="legacy" and n.raids==sample().raids,"authored roof leaves ordinary visits unchanged")
 var roof:=E.events_of(n,"observer")
 check(roof.size()==1 and int(roof[0].at)==ceili(Clock.at_clock("02:30",duration)-.00001),"guaranteed roof at actual 02:30")
 check(WeatherPlan.valid(n.weather_script,duration) and n.weather_script.changes[0].seconds==Clock.at_clock("00:00",duration),"weather using same inverse clock")
 var genuine:=sample(123)
 var genuine_cfg:={"enemies":{"policies":{"thief":{"mode":"directed","chance":0.}},"timeline":[{"id":"lookout","kind":"coordinator","time":"02:30"},{"id":"reserved_one","kind":"thief","time":"03:45"},{"id":"reserved_two","kind":"thief","time":"06:00"}]}}
 check(D.valid(D.ensure(genuine,genuine_cfg)),"true dangerous rooftop scene at authored civil time compiles with explicit reserved wave")
 var coordinated:=E.events_of(genuine,"coordinator")
 check(coordinated.size()==1 and int(coordinated[0].at)==ceili(Clock.at_clock("02:30",duration)-.00001) and coordinated[0].options.reserved_visits==[0,1],"real coordinator preserves two existing visit reservations")
 var short:=P.compile_day(1,duration,{"timeline":[{"id":"simple_roof","kind":"observer","time":"02:30"}]})
 check(short.timeline[0].route_id=="north_tenement_rooftop_silhouette","unspecified scenic observer never wanders in the yard")
 var random_roof:=P.compile_day(1,duration,{"policies":{"observer":{"enabled":true,"mode":"directed","chance":1.,"min_count":1,"max_count":1}}})
 check(random_roof.policies.observer.route_id=="north_tenement_rooftop_silhouette","authored observer policy defaults to neighboring roof")
 var impossible:=sample(123);var unchanged:=impossible.duplicate(true)
 var invalid_profile:={"enemies":{"policies":{"thief":{"mode":"directed","chance":0.}},"timeline":[{"id":"no_wave_budget","kind":"coordinator","time":"02:30"}]}}
 check(D.ensure(impossible,invalid_profile).is_empty() and impossible==unchanged,"reject impossible guarantee atomically, no partial erasure of ordinary visits")
 check(not D.advance(n) and D.call_status(n).is_empty(),"no call before check-in")
 start(n)
 n.seconds=Clock.at_clock("02:00",duration)-.001
 check(not D.advance(n) and D.call_status(n).is_empty(),"no early ring")
 n.seconds=Clock.at_clock("02:00",duration)
 check(D.advance(n) and D.call_status(n).id=="warning","first ring on displayed time")
 check(D.answer(n) and not D.answer(n) and D.call_status(n).status=="answered","answer once")
 n.seconds=Clock.at_clock("02:02",duration)
 D.advance(n)
 check(D.call_status(n).id=="warning","busy handset holds queue")
 var restored:Dictionary=bytes_to_var(var_to_bytes(n))
 check(D.valid(restored.day_director) and D.call_status(restored).id=="warning","mid-call restore preserves accepted call")
 check(D.finish(restored) and D.call_status(restored).id=="followup","queued call next after hangup")
 restored.seconds=Clock.at_clock("02:15",duration)
 D.advance(restored)
 var tx:=D.start_radio(restored)
 check(tx.id=="notice" and tx.status=="broadcast","answered branch broadcast")
 check(D.start_radio(restored).is_empty(),"no double transmission")
 var chatter_n:Dictionary={"seconds":100.,"finished":false,"chatter":[[100,0,false]],"radio":{}}
 check(Chatter.sample(chatter_n,true).is_empty() and chatter_n.chatter_suppressed==[100],"story dispatch consumes overlapping ambient exchange")
 chatter_n.seconds=103.;check(Chatter.sample(chatter_n).is_empty(),"no silent ambient caption after story audio")
 var preempt:=restored.duplicate(true);check(D.interrupt_radio(preempt) and D.radio_status(preempt).is_empty() and preempt.day_director.events.any(func(e):return e.id=="notice" and e.status=="done"),"real urgent dispatch consumes interrupted story caption")
 restored.seconds+=8.1;D.advance(restored)
 check(D.radio_status(restored).is_empty(),"message caption expires")
 restored.seconds=Clock.at_clock("02:20",duration);D.advance(restored)
 check(D.start_radio(restored).is_empty(),"alternative missed-call branch skipped")
 var missed:=sample(55);D.ensure(missed,cfg);start(missed)
 missed.seconds=Clock.at_clock("02:25",duration)+.01;D.advance(missed)
 check(missed.day_director.events[0].result=="missed","unanswered deadline persists")
 check(D.start_radio(missed).id=="miss","missed-call branch")
 check(D.valid(missed.day_director),"valid terminal statuses")
 var old:=sample();old.seconds=80.;check(D.ensure(old,cfg).is_empty() and not old.has(D.KEY),"no retroactive insertion on old watch")
 var bad:=D.compile({"calls":[{"id":"same","time":"02:00","text":"x"},{"id":"same","time":"02:01","text":"y"}]},840.,1)
 check(not D.valid(bad) and not bad.errors.is_empty(),"duplicate rejects")
 var cycle:=D.compile({"calls":[{"id":"a","time":"02:00","text":"x","condition":{"event":"b","result":"answered"}},{"id":"b","time":"02:00","text":"x","condition":{"event":"a","result":"answered"}}]},840.,1)
 check(not D.valid(cycle),"dependency cycles rejected")
 var typo:=D.compile({"calls":[{"id":"bad","time":"02:00","text":"x","anser":"y"}]},840.,1)
 check(not D.valid(typo),"unknown author field rejected")
 var wild:=D.weather_config({"mode":"scripted","initial":"snow"},840.,1)
 check(wild.has("error"),"bad weather rejected")
 for d:int in [1,2]:
  var state:=Campaign.create(d);state.erase("spec")
  check(Campaign.valid(state),"legacy campaign save still valid")
  var old_n:={"campaign":state};Campaign.upgrade(old_n)
  check(state.has("spec") and state.spec==Config.legacy_mission(d),"legacy immutable spec snapshotted on restore")
 print("DAY_DIRECTOR %d/%d"%[checks-fails,checks]);quit(0 if fails==0 else 1)
