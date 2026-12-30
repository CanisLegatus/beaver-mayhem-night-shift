extends SceneTree
# Campaign transaction tests independent of presentation. The integrated QA
# also exercises the physical apartment exit, title, check-in and telephone.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Ledger=preload("res://scripts/jobs/guard_shift_ledger.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
var passed:=0
var failed:=0

func _init()->void:
 call_deferred("_run")

func check(condition:bool,description:String)->void:
 if condition:passed+=1
 else:
  failed+=1
  printerr("FAIL campaign: ",description)

func watch(d:int)->Dictionary:
 var state:=Night.create_shift(0,1234567)
 var n:Dictionary=state.night
 n[Campaign.KEY]=Campaign.create(d)
 return n

func begin(n:Dictionary)->void:
 check(CheckIn.begin(n.checkin,func():return 250,func(_delta):return false),"actual check-in")

func _run()->void:
 var n:=watch(1)
 check(Campaign.valid(n.campaign),"fresh valid")
 check(Campaign.status(n).activity=="Пятнашки" and not Campaign.status(n).active,"pre-check-in hidden")
 check(Campaign.record_win(n,"fifteen","puzzle:before",15)==0,"no pre-shift award")
 check(not Campaign.answer(n) and not Campaign.report(n),"no premature phone")
 begin(n)
 check(Campaign.record_win(n,"freecell","legacy:wrong",40)==0,"day1 rejects solitaire")
 check(Campaign.record_win(n,"fifteen","puzzle:round-A",15)==15,"day1 real win counts before caller answered")
 check(Campaign.record_win(n,"fifteen","puzzle:round-A",15)==0,"dedupe first win")
 check(not Campaign.report(n),"report needs initial answer")
 n.seconds=3.9
 check(not Campaign.advance(n) and not Campaign.answer(n),"ring has real delay")
 n.seconds=4.0
 check(Campaign.advance(n) and Campaign.status(n).phase=="ringing","ring begins once")
 check(not Campaign.advance(n),"no duplicate ring transition")
 check(Campaign.answer(n) and not Campaign.answer(n),"single answer")
 check(Campaign.report_ready(n) and Campaign.status(n).due_report,"due report on win")
 check(Campaign.report(n) and not Campaign.report(n),"single report")
 check(Campaign.record_win(n,"fifteen","puzzle:round-B",15)==15,"wins still pay after report")
 check(Campaign.passed(n) and n.campaign.wins==2 and n.campaign.earned==30,"both wins accrued")
 check(Campaign.next_day(n,1)==2,"successful first day advances")
 n.payroll.deal=1
 check(Ledger.book_deal(n,2)==0 and n.payroll.wins[2]==1,"legacy bookkeeping retained but unpaid day1")
 Ledger.note_wallet(n,"extra_cards",1)
 Ledger.note_interception(n,"rifle")
 n.lost=1;n.finished=true
 var p:=Ledger.breakdown(n)
 check(p.gross==95 and p.cards==30 and p.penalty==16 and p.paid==79 and p.mission_penalty==0,"only designated pay, guard base/interception/loss preserved")
 check("ЗАЧТЕНО · доклад принят" in Ledger.receipt(n),"successful receipt")
 check(Campaign.record_win(n,"fifteen","late",15)==0,"post-shift cannot credit")
 check(Campaign.valid(n.campaign),"saved successful state valid")
 var serialized:Dictionary=bytes_to_var(var_to_bytes(n))
 check(Campaign.valid(serialized.campaign) and serialized.campaign.credited.has("puzzle:round-A"),"serialized campaign tokens")
 serialized.finished=false
 check(Campaign.record_win(serialized,"fifteen","puzzle:round-A",15)==0,"serialized round not credited twice")

 var failed_day:=watch(1);begin(failed_day)
 failed_day.seconds=4.;Campaign.advance(failed_day);Campaign.answer(failed_day)
 check(not Campaign.report(failed_day),"no victory cannot report")
 failed_day.lost=1;failed_day.finished=true
 var q:=Ledger.breakdown(failed_day)
 check(q.gross==50 and q.penalty==8 and q.mission_penalty==21 and q.paid==21,"failed mission deducts half after ordinary penalty")
 failed_day.payroll.withheld=5
 check(Ledger.breakdown(failed_day).paid==16,"separate standard withholding preserved")
 check(Campaign.next_day(failed_day,1)==1 and "Повтор дня 1" in Ledger.receipt(failed_day),"failed day repeats")

 var d2:=watch(2);begin(d2)
 check(Campaign.status(d2).title=="Проверка терпения","day two title")
 d2.seconds=4.;Campaign.advance(d2);Campaign.answer(d2)
 check(Campaign.record_win(d2,"fifteen","puzzle:wrong",15)==0 and Campaign.record_win(d2,"holdem","cards:wrong",40)==0,"day2 rejects unrelated games")
 d2.payroll.deal=1
 var prize:=Ledger.book_deal(d2,2)
 check(prize==40 and Campaign.record_win(d2,"freecell","legacy:1",prize)==40,"legacy expert win rate")
 for id:String in Campaign.SOLO_IDS:
  check(Campaign.record_win(d2,id,"cards:"+id,15)==15,"expanded solo eligible: "+id)
 check(Campaign.report_ready(d2),"all solitaire types count")
 d2.finished=true
 var r:=Ledger.breakdown(d2)
 check(r.cards==190 and r.gross==240 and r.mission_penalty==120 and r.paid==120,"no report loses half even after wins")
 check(Campaign.next_day(d2,2)==2 and "не было доклада" in Ledger.receipt(d2),"missed report repeats day2")
 d2.finished=false
 check(Campaign.report(d2),"can report only in active watch")
 d2.finished=true
 check(Campaign.next_day(d2,2)==2 and Ledger.breakdown(d2).paid==240,"completed day2 loops and full award")
 var invalid:Dictionary=d2.campaign.duplicate(true);invalid.earned+=1
 check(not Campaign.valid(invalid),"invalid award data rejected")

 var legacy:Dictionary=Night.create_shift(0,9).night
 begin(legacy);legacy.payroll.deal=1
 check(Ledger.book_deal(legacy,2)==40,"legacy shift retains prize")
 Ledger.note_wallet(legacy,"extra_cards",1);legacy.finished=true
 check(Ledger.breakdown(legacy).paid==105 and Ledger.breakdown(legacy).mission_penalty==0,"legacy no campaign penalty")

 var root_script:=load("res://scripts/nightshift/root.gd") as Script
 check(root_script!=null and root_script.can_instantiate(),"real standalone root compiles")
 if root_script!=null and root_script.can_instantiate():
  var root=root_script.new()
  root.saving_allowed=false;root.mode="shift";root.campaign_day=2
  root.shift=Night.create_shift(0,123)
  root.shift.night[Campaign.KEY]=Campaign.create(2)
  CheckIn.begin(root.shift.night.checkin,func():return 250,func(_d):return true)
  check(root.campaign_status().day==2 and not root.campaign_allows_wagers(),"root public adapter")
  check(root.campaign_record_win("spider","actual:root",15)==15 and root.money==250,"root credit not immediate wallet")
  var snap:Dictionary=root.snapshot()
  check(snap.campaign_day==2 and snap.shift.night.campaign.earned==15,"root snapshot contains campaign")
  root.mode="menu";root.free()
 print("NIGHT_SHIFT_CAMPAIGN_RULES ",passed," passed, ",failed," failed")
 if failed==0:print("NIGHT_SHIFT_CAMPAIGN_RULES_OK")
 quit(0 if failed==0 else 1)
