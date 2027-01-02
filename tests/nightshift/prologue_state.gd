extends SceneTree
const P=preload("res://scripts/nightshift/prologue.gd")
const G=preload("res://scripts/nightshift/root.gd")
const Atomic=preload("res://scripts/systems/atomic_variant_file.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
var passed:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 if ok:passed+=1;print("PASS PROLOGUE_STATE ",label)
 else:failed+=1;printerr("FAIL PROLOGUE_STATE ",label)
func _test()->void:
 var path:="user://prologue-proof-%d.dat"%Time.get_ticks_usec()
 var g=G.new();g.save_path=path
 ck(P.valid(P.fresh()) and P.active(P.fresh()),"fresh Day 0 bed")
 ck(not P.valid({"schema":1,"phase":"hired","clock_hour":INF}),"reject nonfinite clock")
 ck(not P.valid({"schema":1,"phase":"invalid","clock_hour":9.}),"reject invalid chapter stage")
 ck(not P.transition(P.fresh(),{"schema":1,"phase":"hired","clock_hour":9.}),"cannot jump over letter or call")
 ck(Campaign.day(0)==1,"paid-watch chapter 1 unchanged")
 ck(g.snapshot().get("unstarted")==true,"unstarted title save distinguishable")
 g.save_local()
 var cold=G.new();cold.save_path=path;cold.restore_local()
 ck(not cold.profile_started and cold.prologue_state.is_empty(),"cold empty title still fresh")
 g.profile_started=true;g.prologue_state=P.fresh()
 g.save_local();cold.restore_local()
 ck(cold.profile_started and cold.prologue_state==P.fresh(),"cold bed persistence")
 for stage:String in ["unread","ringing","hired","complete"]:
  g._prologue_changed({"schema":1,"phase":stage,"clock_hour":9.})
  cold.restore_local()
  ck(cold.prologue_state==g.prologue_state and cold.prologue_state.phase==stage,"durable "+stage)
 ck(not P.active(g.prologue_state),"complete unlocks first watch")
 g._prologue_changed(P.fresh())
 ck(g.prologue_state.phase=="complete","cannot replay old milestone")
 var legacy:=g.snapshot();legacy.erase("prologue")
 Atomic.write(path,legacy,path+".tmp");cold.restore_local()
 ck(cold.prologue_state.is_empty() and cold.profile_started and cold.campaign_day==1,"old save does not silently restart Day 0")
 legacy["prologue"]={"schema":1,"phase":"bad"}
 Atomic.write(path,legacy,path+".tmp");cold.restore_local()
 ck(cold.prologue_state==P.fresh(),"corrupt new prologue recovers before unlock")
 g.saving_allowed=false;cold.saving_allowed=false;g.free();cold.free()
 DirAccess.remove_absolute(path)
 print("PROLOGUE_STATE ",passed," passed, ",failed," failed")
 quit(0 if failed==0 else 1)
