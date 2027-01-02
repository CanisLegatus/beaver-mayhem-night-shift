extends SceneTree
# Real production guard control path. Inject touch events through the root
# viewport; no pressed.emit shortcut for the world buttons under test.
const Legacy=preload("res://scripts/jobs/freecell.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL "+label);quit(1)
 else:print("OK "+label)
 return ok
func wait_for(pred:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return bool(pred.call())
func aim(t,target:Vector3,pos:Vector3)->void:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(pos);walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(target-eye,Vector3.UP),eye)
 t.camera.transform=pose;head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
func settle(t)->bool:
 return await wait_for(func():return not t.view_in_motion,10000)
func touch_at(at:Vector2)->void:
 var ev:=InputEventScreenTouch.new();ev.index=12;ev.position=at;ev.pressed=true
 root.push_input(ev,true);await process_frame
 var up:=InputEventScreenTouch.new();up.index=12;up.position=at;up.pressed=false
 root.push_input(up,true);await process_frame

func project(t,at:Vector3)->Vector2:
 return t.table_hit.get_global_rect().position+t.camera.unproject_position(at)*t.table_hit.size/Vector2(t.viewport.size)

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540) if OS.get_environment("NIGHTSHIFT_TEST_16_9")=="1" else Vector2i(1200,540)
 var g=load("res://scenes/main.tscn").instantiate();root.add_child(g);current_scene=g
 if not ck(await wait_for(func():return is_instance_valid(g.menu)),"actual front menu"):return
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 g.menu.start_requested.emit()
 var t=await preload("res://tests/nightshift/owned_guard_fixture.gd").enter(self,g,true)
 if not ck(is_instance_valid(t),"actual shift mounted and prewarmed"):return
 var head=t.head_look;var walk=head.walk
 aim(t,t.CHECKIN_TARGET,Vector3(-1.55,.032,-3.18))
 if not ck(head.tool=="checkin" and t.check_in(),"actual check-in"):return
 var kit:String=g.inventory.grant_game_kit("cards52")

 if not ck(g.inventory.place_game_kit(kit,"solo"),"owned physical pack placed"):return
 t.night.legacy_kit_id=kit
 # Actual certified original legacy deal, no fake card placement.
 var deal=Legacy.certified_deal(0,0,1)
 t.state.merge(deal.state,true);t._redraw_cards(false)
 walk._reset_motion(Vector3(.24,.032,-2.90));walk._set_outdoor(false);walk.active=true;walk.sit()
 if not ck(await settle(t),"legacy seat settles"):return
 head.refresh()
 var home_counts=[0,0,0,0]
 for mv in deal.solution:
  var source:int=mv[0];var index:int=mv[1];var home:int=mv[2]
  var cards=Legacy.selection(t.state,source,index)
  var card:int=cards[0]
  var n:MeshInstance3D=t.card_nodes[card]
  # Keep touches slightly away from the perfect center, while still
  # inside exposed printed rank bands and actual physical card bounds.
  var offset:=.10 if int(t.state.moves)%2==0 else -.10
  var from=project(t,n.to_global(Vector3(offset,.005,-.55 if cards.size()>1 else .09)))
  var aim_to=t.board_world(t.anchors[home])
  if home>=12 and t.state.home[home-12]>0:
   aim_to=t.card_nodes[(home-12)*13+t.state.home[home-12]-1].to_global(Vector3(0,.005,0))
  elif home<8 and not t.state.cols[home].is_empty():
   aim_to=t.card_nodes[t.state.cols[home].back()].to_global(Vector3(0,.005,0))
  await touch_at(from)
  if not ck(t.selected==Vector2i(source,index),"legacy selects "+Legacy.face(card)+" exact source "+str(mv)+" pick="+str(t.selected)+" screen="+str(from)+" manual_pick="+str(t._pick(from-t.table_hit.get_global_rect().position))+" head="+str(head.looking)+" visible="+str(n.visible)+" pose="+str(t.camera.transform)):return
  var dest=project(t,aim_to)
  var count:int=t.state.moves
  await touch_at(dest)
  if not ck(t.state.moves==count+1,"legacy accepted legal touch "+Legacy.face(card)+" to "+str(home)+" notice="+t.notice.text):return
  if home>=12:home_counts[home-12]+=1
  await create_timer(.2).timeout
  if t.state.done:break
 print("LEGACY_QA total=",t.state.moves," homes=",home_counts)
 if not ck(t.state.done,"legacy certified replay real touch wins"):return
 g.queue_free();await process_frame;await process_frame;quit(0)
