extends SceneTree
const N=preload("res://scripts/jobs/guard_night.gd")
const R=preload("res://scripts/jobs/guard_radio_wave.gd")
const L=preload("res://scripts/jobs/guard_shift_ledger.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const A=preload("res://scripts/jobs/guard_attention.gd")
const Pest=preload("res://scripts/jobs/guard_raccoon_state.gd")
var checks:=0
var failures:=0
func ck(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL R34 ",what)
func _initialize()->void:
 var old:Dictionary=N.create_shift(0,123).night
 old.checkin.duration=960.;old.raids=[[100,4,8,0,0,0,0]]
 ck(N.valid(old) and N.duration(old)==960.,"old paid save retains 16 minutes")
 old.checkin.duration=720.
 ck(N.valid(old) and N.duration(old)==720.,"old 12-minute paid save retained")
 var quarry:=N.create(123)
 ck(N.duration(quarry)==960. and N.valid(quarry),"quarry unchanged")
 var n:=N.create_shift(0,123).night as Dictionary
 ck(N.duration(n)==840. and N.valid(n) and N.tick(n,12.).is_empty() and n.seconds==0.,"new guard 14 minutes, no clock before check-in")
 n.checkin.phase="active";n.raids=[];n.radio_quota=3
 n.radio=R.plan(n.seed,[],true,3,N.duration(n))
 n.radio.begin=660.;n.radio.warn_at=638.
 N.tick(n,638.)
 ck(R.step(n)==["radio"],"late wave warning after minute 10")
 N.tick(n,22.)
 ck(R.step(n)==["wave"] and n.radio.actors.size()==3 and R.valid(n.radio,n.seconds,N.duration(n)),"late wave casts and is valid")
 var copy:Dictionary=bytes_to_var(var_to_bytes(n))
 R.attach(copy)
 ck(copy.radio==n.radio and copy.radio.actors[0].watch.span==840.,"late live wave survives save")
 for i in 12:
  N.tick(n,4.);R.step(n)
 ck(n.radio.done and n.lost==3 and N.valid(n),"late wave finishes and losses persist")
 n=N.create_shift(0,123).night
 n.checkin.duration=N.PAID_24_DURATION
 n.checkin.phase="active";n.raids=[];n.radio_quota=0
 for i in 24:n.raids.append([45+i*40,3,4,0,0,0,0])
 for i in 24:
  N.tick(n,float(n.raids[i][0])-n.seconds)
  ck(N.free_shot(n,true),"one interception per visitor")
  N.tick(n,4.)
 ck(n.payroll.rifle==24 and N.valid(n),"valid save after 24 paid interceptions")
 N.tick(n,1439.5-n.seconds)
 ck(not n.finished and N.clock(n)=="08:58","old 24-minute night clock near end")
 var stock:=S.fresh();stock.coffee=0
 var items:=S.make_counts();items.coffee=1
 ck(S.place(stock,n,items,false,func():return 100,func(_delta):return true)>0 and S.restore_order(n.delivery,stock,n.seconds)==n.delivery,"late order retained after reload")
 N.tick(n,.5)
 ck(n.finished and n.seconds==1440. and N.clock(n)=="09:00" and N.valid(n,true),"old exact deadline, manual checkout pending")
 var fresh:Dictionary=N.create_shift(0,456).night
 fresh.checkin.phase="active";fresh.raids=[]
 N.tick(fresh,839.5)
 ck(not fresh.finished and N.clock(fresh)=="08:58","new night clock near end")
 N.tick(fresh,.5)
 ck(fresh.finished and fresh.seconds==840. and N.clock(fresh)=="09:00" and N.valid(fresh,true),"new exact deadline, manual checkout pending")
 var old24:Dictionary=N.create_shift(0,123).night
 old24.checkin.duration=N.PAID_24_DURATION
 old24.checkin.phase="active";old24.raids=[];old24.radio_quota=3
 old24.radio=R.plan(old24.seed,[],true,3,N.duration(old24))
 old24.radio.begin=1200.;old24.radio.warn_at=1178.
 N.tick(old24,1178.);R.step(old24)
 N.tick(old24,22.);R.step(old24)
 var old24_copy:Dictionary=bytes_to_var(var_to_bytes(old24))
 R.attach(old24_copy)
 ck(N.valid(old24_copy) and old24_copy.radio==old24.radio and old24_copy.radio.actors[0].watch.span==1440.,"old 24-minute radio wave and active actors retain saved duration")
 var incident:=Pest.seed_state(7,3,200.)
 incident.last=1439.;incident.service_due=1710.
 ck(Pest.valid(incident),"late infestation/service survives save")
 var attention:=A.new();attention.setup(N.create_shift(0,5).night)
 var first_yawn:=-1.
 for i in range(1,1226):
  attention.advance(.25)
  if attention.take_yawn() and first_yawn<0.:first_yawn=i*.25
 ck(absf(first_yawn-208.25)<.6 and attention.sleeping(),"new fatigue scaled proportionally")
 attention.setup(old24)
 ck(attention.awake_time==525.,"old 24-minute fatigue unchanged")
 attention.setup(old)
 ck(attention.awake_time==350.,"old fatigue unchanged")
 print("GUARD 14M R34 ",checks-failures,"/",checks)
 quit(int(failures>0))
