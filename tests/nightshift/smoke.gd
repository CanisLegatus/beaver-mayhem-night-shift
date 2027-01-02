extends SceneTree
const Game=preload("res://scripts/nightshift/root.gd")
const Cards=preload("res://scripts/cards/shared/registry.gd")
const Puzzles=preload("res://scripts/intellectual/shared/registry.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Books=preload("res://scripts/books/catalog.gd")
const Config=preload("res://scripts/nightshift/day_config.gd")
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Dialogue=preload("res://scripts/systems/dialogue_graph.gd")
const Tabletop=preload("res://scripts/systems/tabletop_interaction.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL NIGHTSHIFT: ",label)
func frames(n:=2)->void:
 for i in n:await process_frame
func wait_for(pred:Callable,ms:=20000)->bool:
 var start:=Time.get_ticks_msec()
 while not pred.call() and Time.get_ticks_msec()-start<ms:await process_frame
 return pred.call()
func _test()->void:
 root.size=Vector2i(960,540)
 # Fast authoring gate: all actual chapters compile before expensive export.
 expect(Config.DAYS.size()==Config.last_day(),"campaign day IDs contiguous")
 var graph:=Dialogue.compile({"start":"hello","nodes":{"hello":{"text":"Связь?","choices":[{"id":"yes","text":"Да","next":"bye"}]},"bye":{"text":"До связи.","end":"remote"}}})
 var graph_state:=Dialogue.create(graph) if not graph.is_empty() else {}
 expect(Dialogue.valid(graph) and Dialogue.choose(graph,graph_state,"hello","yes") and Dialogue.valid_state(graph,graph_state),"branching dialogue graph authoring smoke")
 expect(is_equal_approx(Tabletop.SEAT_SPEED_SCALE,1.5),"shared 50% faster physical seating")
 for day:int in Config.DAYS:
  expect(Config.valid_mission(Config.mission(day)),"valid mission config day %d"%day)
  var n:Dictionary=Watch.create_shift(0,1701).night;n.campaign=Campaign.create(day)
  expect(DayDirector.valid(DayDirector.ensure(n)) and Watch.valid(n),"valid compiled persistent day %d"%day)
 var g=Game.new();g.saving_allowed=false;root.add_child(g);await frames()
 expect(g.mode=="menu" and is_instance_valid(g.menu),"direct title menu without world")
 expect(not ResourceLoader.exists("res://scripts/game.gd") and not ResourceLoader.exists("res://scripts/world/world_runtime.gd"),"world and faction engine absent")
 expect(Cards.descriptors().size()==17 and Puzzles.rows().size()==21,"38 games")
 expect(Books.CARD_IDS.size()==18 and Books.INTELLECTUAL_IDS.size()==21,"39 guides")
 # Existing watch integration; Day 0 is covered by the new physical and packed routes.
 g.profile_started=true
 g.menu.start_requested.emit()
 expect(await wait_for(func():return g.mode=="apartment" and is_instance_valid(g.home_room),60000),"new watch opens warmed playable apartment")
 if not is_instance_valid(g.home_room):quit(1);return
 var room=g.home_room
 room.body.position=Vector3(-.84,0.,4.57);room.yaw=PI;room.pitch=0.;room._apply_look()
 await physics_frame;await physics_frame
 expect(room.interact(),"real apartment door interaction")
 expect(await wait_for(func():return g.mode=="intro",8000),"departure opens day title")
 expect(await wait_for(func():return g.mode=="shift" and is_instance_valid(g.table),30000),"apartment door and title mount guard")
 expect(g.shift.night.get("campaign",{}).get("day")==1,"new watch owns campaign day")
 if not is_instance_valid(g.table):quit(1);return
 expect(g.table.checkin_waiting(),"starts outside awaiting real checkin")
 expect(Context.checked_in(g.table),"original physical check-in")
 expect(g.table.is_at_table(),"physical desk seated")
 var original_seed:int=g.shift.night.seed
 var original_cols:Array=g.shift.cols.duplicate(true)
 var original_wallet:int=g.money
 expect(is_same(g.table.card_games,g.card_games) and is_same(g.table.supply_stock,g.guard_stock),"shared account and supplies")
 # No free cabinet collection: only today’s physical issue is created.
 expect(g.intellectual_store().instances.size()==1 and g.campaign_loan_record().get("game")=="fifteen" and g.campaign_loan_record().get("location")=="company" and not is_instance_valid(g.table.intellectual_venue.cabinet),"only the issued daily kit exists, no free cabinet")
 var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true;root.push_input(esc,true)
 await frames();esc=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=false;root.push_input(esc,true);await frames()
 expect(g.mode=="menu" and not g.shift.is_empty(),"actual Esc pause to menu retains shift")
 g.menu.continue_requested.emit();await frames()
 expect(g.mode=="shift" and g.shift.night.seed==original_seed and g.shift.cols==original_cols and g.money==original_wallet,"same deal/wallet across continue")
 g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await frames()
 expect(g.mode=="menu" and not g.shift.is_empty(),"Android back notification saves shift and returns")
 var games:Array=["chess","go","billiards","twenty_one","kitchen","jigota"]
 if ResourceLoader.exists("res://scripts/backgammon/room.gd"):games.append("backgammon")
 for id:String in games:
  g.menu.game_requested.emit(id)
  expect(await wait_for(func():return g.mode==id and is_instance_valid(g.activity)),"menu mounts actual 3D "+id)
  if g.mode!=id or not is_instance_valid(g.activity):quit(1);return
  await frames(4)
  expect(g.activity.find_children("*","SubViewport",true,false).size()>0 or g.activity.find_children("*","Node3D",true,false).size()>0,"actual visual 3D surface "+id)
  g.activity.cancel();await frames(4)
  expect(g.mode=="menu" and is_instance_valid(g.menu),"close returns to main menu "+id)
  if g.mode!="menu":quit(1);return
 expect(g.shift.night.seed==original_seed and g.shift.cols==original_cols,"other games do not reset saved watch")
 g.menu.game_requested.emit("library");await frames()
 expect(g.mode=="library" and is_instance_valid(g.library),"real existing library available from menu")
 g._close_library();await frames()
 var data:=g.snapshot();expect(data.schema==1 and data.shift.night.seed==original_seed and data.money==original_wallet,"local snapshot has all independent state")
 g.queue_free();await frames(12);await create_timer(.2).timeout
 print("NIGHTSHIFT_SMOKE ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
