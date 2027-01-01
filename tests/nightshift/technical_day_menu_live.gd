extends SceneTree
# Real menu and pause controls, with a disposable user:// save.
const Night=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
var passed:=0
var failed:=0
var save_path:="user://technical-day-proof-%d.dat"%Time.get_ticks_usec()
func _initialize()->void:
 call_deferred("_probe")
func check(ok:bool,label:String)->bool:
 if ok:
  passed+=1;print("PASS technical menu: ",label)
 else:
  failed+=1;printerr("FAIL technical menu: ",label)
 return ok
func frames(n:int=3)->void:
 for i in n:await process_frame
func wait_for(predicate:Callable,ms:=30000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if predicate.call():return true
  await process_frame
 return bool(predicate.call())
func tap(c:Control)->void:
 if not is_instance_valid(c):return
 var p:=c.get_global_rect().get_center()
 for pressed in [true,false]:
  var ev:=InputEventScreenTouch.new()
  ev.position=p;ev.index=0;ev.pressed=pressed;root.push_input(ev,true)
  await process_frame
 await frames()
func fits(c:Control)->bool:
 return is_instance_valid(c) and c.is_visible_in_tree() and root.get_visible_rect().encloses(c.get_global_rect())
func _probe()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=true
 var game=load("res://scenes/main.tscn").instantiate()
 game.save_path=save_path
 root.add_child(game)
 await frames()
 game.saving_allowed=true
 game.money=987;game.serial=7;game.completed=3;game.campaign_day=2
 game.profile_id="0123456789abcdef0123456789abcdef"
 game.shift=Night.create_shift(0,1234)
 game.shift.night[Campaign.KEY]=Campaign.create(2)
 Loan.prepare(game.shift.night,game.inventory,game.card_games)
 game.inventory.grant_game_kit("fifteen",false,"inventory")
 game.manual_bookmark=23
 game.show_menu();game.save_local()
 var before:Dictionary=game.snapshot()
 var bytes:=FileAccess.get_file_as_bytes(save_path)
 if not check(not bytes.is_empty(),"real normal save exists on disk"):
  game.saving_allowed=false;game.queue_free();quit(1);return
 var original_inventory=game.inventory
 var original_shift:Dictionary=game.shift
 var original_cards:Dictionary=game.card_games
 for i in [1,2,3]:
  root.size=Vector2i(960,540) if i==1 else Vector2i(1200,540)
  await frames(5)
  var technical=game.menu.find_child("TechnicalMenu",true,false)
  if not check(fits(technical),"technical button fits %s"%root.size):break
  await tap(technical)
  if not check(is_instance_valid(game.menu.find_child("Details",true,false)),"touch opened technical menu"):break
  var day_button=game.menu.find_child("TestDay%d"%i,true,false)
  check(fits(game.menu.find_child("TestDay1",true,false)) and fits(game.menu.find_child("TestDay2",true,false)),"both canonical choices fit")
  check(is_instance_valid(game.menu.find_child("TestDay3",true,false)) and game.menu.find_child("TestDay4",true,false)==null,"third canonical choice, no fictitious fourth")
  if i==3:
   var scroll:=day_button.get_parent().get_parent() as ScrollContainer
   scroll.ensure_control_visible(day_button);await frames()
  if not check(fits(day_button),"day button visible"):break
  await tap(day_button)
  if not check(await wait_for(func():return game.mode=="shift" and is_instance_valid(game.pause_hud) and game.pause_hud.pause_button.visible),"day %d real guard entry after intro/warmup"%i):break
  check(game.technical_day==i and game.shift.night.campaign.day==i,"canonical actual day %d"%i)
  check(game.shift.night.checkin.phase=="waiting" and Campaign.current(game.shift.night).phase=="awaiting","ordinary check-in and briefing")
  check(Loan.game_for(game.shift.night)==(["fifteen","mastermind","lights_out"][i-1]) and not Loan.record(game.shift.night,game.inventory).is_empty(),"real safe issuance")
  check(Night.duration(game.shift.night)==Night.SHIFT_DURATION,"canonical shift duration")
  check(game.inventory!=original_inventory and not is_same(game.shift,original_shift) and not is_same(game.card_games,original_cards),"isolated scratch objects")
  check(fits(game.pause_hud.test_badge),"visible test day badge")
  game.money=22;game.completed=5;game.campaign_day=1;game.manual_bookmark=0
  game.shift.night.campaign.phase="assigned"
  game.inventory.grant_game_kit("fifteen",false,"inventory")
  game.save_local();game._autosave()
  check(FileAccess.get_file_as_bytes(save_path)==bytes,"test cannot overwrite save")
  await tap(game.pause_hud.pause_button)
  if not check(paused and game.pause_hud.shade.visible,"touch pauses real shift"):break
  await tap(game.pause_hud.menu_button)
  if not check(await wait_for(func():return game.mode=="menu" and not paused),"touch exits to normal menu"):break
  check(game.technical_day==0 and game.saving_allowed,"normal save mode restored")
  check(game.inventory==original_inventory and is_same(game.shift,original_shift) and is_same(game.card_games,original_cards),"normal object identities restored")
  check(game.snapshot()==before and FileAccess.get_file_as_bytes(save_path)==bytes,"normal snapshot and disk bytes identical")
  check(not game.menu.find_child("Continue",true,false).disabled,"normal Continue available")
 game.saving_allowed=false
 game.queue_free();await frames()
 DirAccess.remove_absolute(save_path)
 print("TECHNICAL_DAY_MENU_LIVE ",passed," passed; ",failed," failed")
 quit(0 if failed==0 else 1)
