extends SceneTree
const G=preload("res://scripts/systems/dialogue_graph.gd")
const D=preload("res://scripts/nightshift/day_director.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
const C=preload("res://scripts/nightshift/campaign.gd")
const Check=preload("res://scripts/jobs/shift_check_in.gd")
var checks:=0;var bad:=0
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL dialogue graph: ",label)
func sample()->Dictionary:
 return {"start":"hello","nodes":{
  "hello":{"speaker":"Палыч","text":"Ты на посту?","choices":[{"id":"yes","text":"Да","next":"details"},{"id":"no","text":"Нет","next":"later"}]},
  "details":{"text":"Слышал что-нибудь?","choices":[{"id":"heard","text":"Слышал","next":"end"},{"id":"quiet","text":"Тихо","next":"end"}]},
  "later":{"text":"Перезвоню.","next":"end"},"end":{"text":"Принято."}}}
func night()->Dictionary:
 var n:Dictionary=W.create_shift(0,777).night;n.campaign=C.create(1);return n
func begin(n:Dictionary)->void:Check.begin(n.checkin,func():return 250,func(_delta):return false)
func _initialize()->void:
 var graph:=G.compile(sample(),"Начальство")
 check(G.valid(graph),"valid branch/merge graph")
 var state:=G.create(graph)
 check(G.valid_state(graph,state),"initial state valid")
 check(not G.advance(graph,state,"hello") and not G.choose(graph,state,"old","yes") and not G.choose(graph,state,"hello","unknown"),"no invalid or stale input")
 check(G.claim_line(state,"hello",0) and not G.claim_line(state,"hello",0),"line playback claimed once")
 check(G.choose(graph,state,"hello","yes") and G.view(graph,state).node=="details" and G.view(graph,state).selected_text=="Да","yes branch and reply text")
 var saved:Dictionary=bytes_to_var(var_to_bytes(state));check(G.valid_state(graph,saved) and G.selected(saved,"yes") and not G.selected(saved,"no"),"exact branch and audio claim persistence")
 check(not G.claim_line(saved,"hello",0) and G.claim_line(saved,"details",1),"new node only audio")
 check(G.choose(graph,saved,"details","heard") and G.view(graph,saved).node=="end","second decision")
 check(G.advance(graph,saved,"end") and saved.finished and not G.advance(graph,saved,"end") and G.valid_state(graph,saved),"terminal and no repeat")
 var corrupt:=saved.duplicate(true);corrupt.history[0].next="later";check(not G.valid_state(graph,corrupt),"tampered path rejected")
 var other:=G.create(graph);G.choose(graph,other,"hello","no");G.advance(graph,other,"later");G.advance(graph,other,"end");check(G.valid_state(graph,other) and G.selected(other,"no") and not G.selected(other,"heard"),"different branch stays different")
 var malformed:=sample();malformed.nodes.end.next="hello";check(G.compile(malformed).is_empty(),"cycles rejected")
 malformed=sample();malformed.nodes.end.next="missing";check(G.compile(malformed).is_empty(),"dangling target rejected")
 malformed=sample();malformed.nodes.extra={"text":"unused"};check(G.compile(malformed).is_empty(),"unreachable node rejected")
 malformed=sample();malformed.nodes.details.choices[0].id="yes";check(G.compile(malformed).is_empty(),"choice IDs unique for conditions")
 var remote_raw:=sample();remote_raw.nodes.end.end="remote"
 var remote_graph:=G.compile(remote_raw);check(G.valid(remote_graph),"remote-party terminal node supported")
 var remote_state:=G.create(remote_graph);G.choose(remote_graph,remote_state,"hello","yes");G.choose(remote_graph,remote_state,"details","quiet")
 check(G.view(remote_graph,remote_state).end=="remote" and G.advance(remote_graph,remote_state,"end"),"remote terminal can close graph")
 remote_raw.nodes.hello.end="remote";check(G.compile(remote_raw).is_empty(),"remote end cannot also offer choices")
 var n:=night();var cfg:={"calls":[{"id":"caller","at":20.,"caller":"Палыч","dialogue":sample(),"expires_after":100.}],"radio":[
  {"id":"branch_yes","at":20.,"text":"Ответ да","condition":{"event":"caller","choice":"yes"}},
  {"id":"branch_no","at":20.,"text":"Ответ нет","condition":{"event":"caller","choice":"no"}},
  {"id":"radio_graph","at":60.,"caller":"Дежурный","duration":2.,"dialogue":sample(),"expires_after":30.}]}
 check(D.valid(D.ensure(n,cfg)),"frozen graph compiles in real day")
 begin(n);n.seconds=20.;D.advance(n)
 check(D.answer(n) and D.dialogue_view(D.call_status(n)).node=="hello","physical channel consumed pickup separately from actual choice")
 check(D.claim_line(n,"phone","caller","hello",0) and not D.claim_line(n,"phone","caller","hello",0),"phone line durable claim")
 check(D.choose(n,"phone","caller","hello","yes"),"phone choice accepted")
 var radio:=D.start_radio(n);check(radio.id=="branch_yes","only chosen branch trigger ready immediately")
 n.seconds=28.1;D.advance(n);check(D.radio_status(n).is_empty() and D.start_radio(n).is_empty(),"alternative not broadcast")
 var copy:Dictionary=bytes_to_var(var_to_bytes(n));check(W.valid(copy) and D.dialogue_view(D.call_status(copy)).node=="details","mid-dialogue saved watch accepted")
 check(D.choose(copy,"phone","caller","details","quiet") and D.next(copy,"phone","caller","end") and D.finish(copy),"second choice, terminal and hangup")
 check(copy.day_director.events.any(func(e):return e.id=="branch_no" and e.status=="skipped"),"opposite branch skipped on resolution")
 copy.seconds=60.;D.advance(copy);radio=D.start_radio(copy)
 check(radio.id=="radio_graph" and D.dialogue_view(radio).node=="hello","radio graph starts normally")
 check(D.claim_radio_line(copy,"radio_graph","hello",0) and not D.claim_radio_line(copy,"radio_graph","hello",0),"radio line claim once")
 copy.seconds=66.;D.advance(copy);check(D.dialogue_view(D.radio_status(copy)).node=="hello","radio waits on choice beyond ordinary duration")
 check(D.choose(copy,"radio","radio_graph","hello","no"),"radio choice")
 copy.seconds=68.01;D.advance(copy);check(D.dialogue_view(D.radio_status(copy)).node=="end","radio automatic next after authored line duration")
 copy.seconds=70.02;D.advance(copy);check(D.radio_status(copy).is_empty() and D.valid(copy.day_director),"automatic terminal finished")
 var expired:=night();D.ensure(expired,{"radio":[{"id":"short","at":20.,"expires_after":4.,"dialogue":sample()}]});begin(expired);expired.seconds=20.;D.advance(expired);D.start_radio(expired)
 expired.seconds=24.;D.advance(expired);check(D.radio_status(expired).is_empty() and expired.day_director.events[0].dialogue_state.aborted=="expired","radio deadline closes unfinished graph")
 var interrupted:=night();D.ensure(interrupted,{"radio":[{"id":"short","at":20.,"dialogue":sample()}]});begin(interrupted);interrupted.seconds=20.;D.advance(interrupted);D.start_radio(interrupted)
 check(D.interrupt_radio(interrupted) and interrupted.day_director.events[0].dialogue_state.aborted=="interrupted" and D.valid(interrupted.day_director),"urgent warning interrupts graph without fabricated answer")
 var terminated:=night();D.ensure(terminated,{"radio":[{"id":"talk","at":20.,"dialogue":sample()},{"id":"other_after_hangup","at":20.,"text":"Вы завершили связь.","condition":{"event":"talk","ended_by":"player"}}]});begin(terminated);terminated.seconds=20.;D.advance(terminated);D.start_radio(terminated)
 check(D.end_radio(terminated,"talk") and not D.end_radio(terminated,"talk"),"unilateral player end of radio without fake choice")
 check(D.start_radio(terminated).id=="other_after_hangup","ending side can trigger a later event")
 var remote_phone:=night();D.ensure(remote_phone,{"calls":[{"id":"remote","at":20.,"dialogue":{"start":"bye","nodes":{"bye":{"text":"До связи.","end":"remote","duration":1.}}}}],"radio":[{"id":"after_remote","at":20.,"text":"Сторона завершила.","condition":{"event":"remote","ended_by":"remote"}}]});begin(remote_phone);remote_phone.seconds=20.;D.advance(remote_phone);D.answer(remote_phone)
 check(not D.next(remote_phone,"phone","remote","bye") and D.call_status(remote_phone).status=="answered","remote terminal has no manual continue")
 remote_phone.seconds=21.01;D.advance(remote_phone)
 check(D.call_status(remote_phone).is_empty() and D.start_radio(remote_phone).id=="after_remote","remote side automatically ends on watch clock even if HUD absent")
 var old:=D.compile({"calls":[{"id":"old","at":33.,"text":"hello","answer":"ok"}]},840.,1);old.version=1
 check(D.valid(old),"old director schema fixed answer remains valid")
 var simple:=D.compile({"calls":[{"id":"simple","at":10.,"text":"Ответите?","choices":[{"id":"ok","text":"Да"},{"id":"no","text":"Нет"}]}]},840.,1)
 check(D.valid(simple) and simple.events[0].dialogue.nodes.root.choices.size()==2,"compact single-node shorthand")
 var invalid:=D.compile({"calls":[{"id":"c","at":20.,"dialogue":sample()}],"radio":[{"id":"r","at":20.,"text":"x","condition":{"event":"c","choice":"no_such"}}]},840.,1)
 check(not D.valid(invalid),"invalid branch reference rejected before runtime")
 var big_nodes:Dictionary={}
 for i:int in range(64):big_nodes["n%d"%i]={"text":"line","next":"n%d"%(i+1) if i<63 else ""}
 var big_calls:Array=[]
 for i:int in range(5):big_calls.append({"id":"b%d"%i,"at":10.+i,"dialogue":{"start":"n0","nodes":big_nodes}})
 check(not D.valid(D.compile({"calls":big_calls},840.,1)),"distributed graph budget rejects unbounded day payload")
 print("DIALOGUE_GRAPH %d/%d"%[checks-bad,checks]);quit(0 if bad==0 else 1)
