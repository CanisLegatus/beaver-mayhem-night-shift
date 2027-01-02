extends Control
const AtomicVariant=preload("res://scripts/systems/atomic_variant_file.gd")
## Standalone Night Shift entry: the world and faction systems are not loaded.
const Night=preload("res://scripts/jobs/guard_night.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Prologue=preload("res://scripts/nightshift/prologue.gd")
const DayConfig=preload("res://scripts/nightshift/day_config.gd")
const DayDirector=preload("res://scripts/nightshift/day_director.gd")
const CampaignLoan=preload("res://scripts/nightshift/campaign_loan.gd")
const DayTitle=preload("res://scripts/nightshift/day_title.gd")
const GuardSupply=preload("res://scripts/jobs/guard_supply.gd")
const GuardPayroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const Freecell=preload("res://scripts/jobs/freecell.gd")
const CardStore=preload("res://scripts/cards/shared/store.gd")
const Books=preload("res://scripts/books/catalog.gd")
const PuzzleStore=preload("res://scripts/intellectual/shared/store.gd")
const Inventory=preload("res://scripts/nightshift/local_inventory.gd")
const LocalSound=preload("res://scripts/nightshift/local_sound.gd")
const Charge=preload("res://scripts/jigota/charge.gd")
const Loader=preload("res://scripts/systems/activity_loader.gd")
const SAVE:="user://night-shift-v1.dat"
const ROOMS={"chess":"res://scripts/chess/room.gd","go":"res://scripts/go/room.gd","billiards":"res://scripts/billiards/room.gd","twenty_one":"res://scripts/twenty_one/room.gd","kitchen":"res://scripts/kitchen/room.gd","jigota":"res://scripts/jigota/trial.gd","backgammon":"res://scripts/backgammon/room.gd"}
var mode:="menu"
var money:=250
var serial:=0
var completed:=0
var campaign_day:=1
# Day 0 is a home chapter, not a paid watch; existing campaign IDs stay 1–3.
var prologue_state:Dictionary={}
var profile_started:=false
var safe_repeat_serial:=0
var safe_digits:=""
var safe_display:Label
var shift:Dictionary={}
var guard_stock:Dictionary=GuardSupply.fresh()
var card_games:Dictionary=CardStore.fresh()
var inventory=Inventory.new()
var jigota_charge=Charge.new()
var jigota_previous_maze:=""
var sound:Node
var menu:Control
var home_room:Control
var apartment_fixtures:Dictionary={}
var table:Control
var activity:Control
var library:Control
var kitchen_sim
var low_quality:=false
var save_elapsed:=0.
var save_worker:Thread
var save_serial:=0
var active_loader:Control
var current_request:=0
var save_path:=SAVE
# Empty id keeps legacy leisure-room saves compatible. A fresh game receives
# its own namespace so an old independent backgammon match cannot reappear.
var profile_id:=""
var saving_allowed:=true
# Normal profile objects are held intact while a disposable technical shift
# uses an independent in-memory account. No technical session writes a save.
var _technical_return:Dictionary={}
var technical_day:=0
var guard_manual:Control
var pause_hud:Control
var campaign_hud:Control
var day_intro:Control
# A newly created watch is not entered until its actual render warmup and
# chapter card have finished. Persist this so an interrupted arrival can
# continue the same chapter without creating or charging another watch.
var chapter_pending:=false
var chapter_view_update:=SubViewport.UPDATE_WHEN_VISIBLE
var manually_paused_audio:Array[Node]=[]
var manual_bookmark:=0
class LocalVenue extends Control:
 func chess_room_title()->String:return "КЛУБ НОЧНОЙ СМЕНЫ"
 func twenty_one_room_title()->String:return "КЛУБ НОЧНОЙ СМЕНЫ"
 func set_suspended(_value:bool)->void:pass
func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 get_tree().quit_on_go_back=false
 resized.connect(_fit_shift_frame)
 sound=LocalSound.new();add_child(sound)
 if "--nightshift-test" in OS.get_cmdline_user_args():saving_allowed=false
 else:restore_local()
 jigota_charge.restore(jigota_charge.expires_at if jigota_charge.expires_at>0. else null)
 show_menu()
func _process(dt:float)->void:
 if mode=="shift" and not shift.is_empty():
  var mission_changed:=Campaign.advance(shift.night)
  var story_changed:=DayDirector.advance(shift.night)
  if mission_changed or story_changed:_autosave()
 if mode=="shift" or mode=="hub" or is_instance_valid(activity):
  save_elapsed+=dt
  if save_elapsed>=10.0:save_elapsed=0.;_autosave()
func _notification(what:int)->void:
 if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST:save_local()
 elif what==NOTIFICATION_WM_GO_BACK_REQUEST:_handle_back.call_deferred()
func _unhandled_key_input(event:InputEvent)->void:
 if mode!="menu" and event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled();_handle_back.call_deferred()
func _handle_back()->void:
 if is_instance_valid(pause_hud) and get_tree().paused:
  _resume_shift();return
 if is_instance_valid(active_loader):return
 if mode=="shift" and is_instance_valid(table):
  if table.has_meta("guard_warming"):return
  if is_instance_valid(guard_manual):guard_manual.close_reader();return
  _guard_action("back");return
 if mode=="apartment" and is_instance_valid(home_room) and home_room.has_method("has_open_computer") and home_room.has_open_computer():
  home_room.close_computer();return
 if mode=="apartment" and is_instance_valid(home_room) and home_room.has_method("has_open_newspaper") and bool(home_room.call("has_open_newspaper")):
  home_room.call("close_newspaper");return
 if mode in ["apartment","intro"]:
  _return_to_front();return
 if mode=="reading" and is_instance_valid(activity):activity.close_reader();return
 if mode=="library":_close_library();return
 if is_instance_valid(activity) and activity.has_method("cancel"):activity.cancel();return
 if mode=="menu" and is_instance_valid(menu) and menu.has_method("_show_exit"):
  if bool(menu.get("_detail_open")):menu._return_to_menu()
  else:menu._show_exit()
func _exit_tree()->void:
 if is_instance_valid(pause_hud) and get_tree().paused:_resume_shift()
 save_local()
 _finish_save_worker()
func update_hud()->void:
 pass
func _dispose(n:Node)->void:
 if not is_instance_valid(n):return
 if n.get_parent()!=null:n.get_parent().remove_child(n)
 n.queue_free()
func _clear_menu()->void:
 _dispose(menu);menu=null
func show_menu()->void:
 if is_instance_valid(activity):return
 _clear_pause_hud()
 _clear_campaign_hud()
 _dispose(guard_manual);guard_manual=null
 _dispose(day_intro);day_intro=null
 current_request+=1
 if is_instance_valid(active_loader):end_loading(active_loader)
 _capture_prologue_clock()
 _dispose(home_room);home_room=null;_dispose(library);library=null
 if is_instance_valid(table):
  if mode=="shift":_capture_shift()
  _dispose(table);table=null
 # All scratch scene exit callbacks run before reinstating normal data.
 _restore_technical_profile()
 _clear_menu();mode="menu";sound.set_menu(true)
 menu=load("res://scripts/nightshift/front_menu.gd").new()
 var at_home:=not prologue_state.is_empty() and shift.is_empty()
 var fresh_profile:=not profile_started and serial==0 and shift.is_empty() and not at_home
 var shown_day:=0 if Prologue.active(prologue_state) else campaign_day
 menu.configure(not shift.is_empty() or at_home,"Кошелёк $%d · Смен %d · День %d"%[money,completed,shown_day])
 menu.configure_home_story(at_home,fresh_profile)
 var games:Array=[{"id":"chess","label":"Шахматы"},{"id":"go","label":"Го"},{"id":"billiards","label":"Бильярд"},{"id":"twenty_one","label":"21 / Очко"},{"id":"jigota","label":"Джигота"},{"id":"kitchen","label":"Кухня"},{"id":"library","label":"Библиотека"}]
 if ResourceLoader.exists(ROOMS.backgammon):games.insert(4,{"id":"backgammon","label":"Нарды"})
 menu.configure_games(games)
 menu.start_requested.connect(start_shift)
 menu.new_game_requested.connect(start_new_game)
 menu.continue_requested.connect(continue_shift)
 menu.test_day_requested.connect(start_test_day)
 menu.quit_requested.connect(func():save_local();get_tree().quit())
 if menu.has_signal("game_requested"):menu.game_requested.connect(open_activity)
 if menu.has_signal("settings_changed"):menu.settings_changed.connect(_settings_changed)
 add_child(menu)
func _settings_changed(settings:Dictionary)->void:
 sound.muted=float(settings.get("master_volume",1.))<=0. or float(settings.get("sfx_volume",1.))<=0.
 sound.music_muted=float(settings.get("master_volume",1.))<=0. or float(settings.get("music_volume",1.))<=0.
 low_quality=bool(settings.get("low_quality",false))
 if mode=="menu":sound.set_menu(true)
# Explicit host contract shared by all watch foley, ambience and spatial cues.
func guard_audio_available(owner:Control)->bool:
 return mode=="shift" and is_instance_valid(table) and table==owner and is_instance_valid(sound) and not bool(sound.get("muted"))
func start_shift()->void:
 # The menu confirms discarding any saved watch before emitting start_requested.
 # Keep the independent account, stock, game/book data and campaign day.
 if mode!="menu" or is_instance_valid(table) or is_instance_valid(activity):return
 if not prologue_state.is_empty() and shift.is_empty():
  _show_apartment("day");return
 if not profile_started and serial==0 and shift.is_empty():
  profile_started=true;prologue_state=Prologue.fresh()
  if profile_id.is_empty():profile_id=Crypto.new().generate_random_bytes(16).hex_encode()
  save_local();_show_apartment("day");return
 profile_started=true
 if not shift.is_empty():CampaignLoan.withdraw(shift.night,inventory,card_games)
 shift={};chapter_pending=false;apartment_fixtures={}
 save_local();_show_apartment("evening")
func start_test_day(day:int)->void:
 if mode!="menu" or is_instance_valid(table) or is_instance_valid(activity) or is_instance_valid(active_loader):return
 if technical_day!=0 or (day!=0 and Campaign.day(day)!=day):return
 _finish_save_worker()
 # Preserve original object identity, including an unfinished real shift,
 # card sessions and the personal inventory. Don't clone through untrusted
 # save decoding or revoke the normal loan when starting the test.
 _technical_return={"money":money,"serial":serial,"completed":completed,"campaign_day":campaign_day,
  "shift":shift,"guard_stock":guard_stock,"card_games":card_games,"inventory":inventory,
  "jigota_charge":jigota_charge,"jigota_previous_maze":jigota_previous_maze,"apartment_fixtures":apartment_fixtures,
  "manual_bookmark":manual_bookmark,"kitchen_sim":kitchen_sim,"chapter_pending":chapter_pending,
  "profile_id":profile_id,"saving_allowed":saving_allowed,"save_elapsed":save_elapsed,
  "safe_repeat_serial":safe_repeat_serial,"safe_digits":safe_digits,"prologue_state":prologue_state,"profile_started":profile_started}
 technical_day=-1 if day==0 else day;saving_allowed=false
 money=250;serial=maxi(0,day-1);completed=0;campaign_day=maxi(1,day);shift={};chapter_pending=false
 profile_started=true;prologue_state=Prologue.fresh() if day==0 else {}
 guard_stock=GuardSupply.fresh();card_games=CardStore.fresh();inventory=Inventory.new()
 jigota_charge=Charge.new();jigota_charge.refill();jigota_previous_maze="";apartment_fixtures={}
 manual_bookmark=0;kitchen_sim=null;save_elapsed=0.;safe_repeat_serial=0;safe_digits=""
 profile_id=Crypto.new().generate_random_bytes(16).hex_encode()
 if day==0:
  _show_apartment("day");return
 # Testing enters the selected day at the same real first guard frame as
 # the normal apartment departure, complete with briefing, loan and intro.
 _begin_campaign_shift()

func _restore_technical_profile()->void:
 if _technical_return.is_empty():return
 var prior:=_technical_return
 money=prior.money;serial=prior.serial;completed=prior.completed;campaign_day=prior.campaign_day
 shift=prior.shift;guard_stock=prior.guard_stock;card_games=prior.card_games;inventory=prior.inventory
 jigota_charge=prior.jigota_charge;jigota_previous_maze=prior.jigota_previous_maze;apartment_fixtures=prior.apartment_fixtures
 manual_bookmark=prior.manual_bookmark;kitchen_sim=prior.kitchen_sim;chapter_pending=prior.chapter_pending
 profile_id=prior.profile_id;save_elapsed=prior.save_elapsed;safe_repeat_serial=prior.safe_repeat_serial;safe_digits=prior.safe_digits
 prologue_state=prior.prologue_state;profile_started=prior.profile_started
 saving_allowed=prior.saving_allowed;technical_day=0;_technical_return={}

func _return_to_front()->void:
 var discard_test:=technical_day!=0
 show_menu()
 if not discard_test:save_local()

func _show_apartment(phase:String)->void:
 _clear_pause_hud();_clear_campaign_hud();_clear_menu()
 _dispose(day_intro);day_intro=null
 _dispose(home_room);home_room=null;mode="apartment_warming";sound.set_menu(false)
 current_request+=1
 var request:=current_request
 var cover:=begin_loading("Подготовка квартиры")
 cover.begin(0,"Загрузка квартиры")
 cover.set_heading("Подготовка квартиры","Не удалось загрузить квартиру")
 # First paint the existing opaque loader, before any synchronous scene work.
 if DisplayServer.get_name()!="headless" and RenderingServer.render_loop_enabled:
  await get_tree().process_frame
  await RenderingServer.frame_post_draw
 if request!=current_request or not is_instance_valid(cover):return
 var source:=load("res://scripts/nightshift/apartment.gd") as Script
 var warm_script:=load("res://scripts/nightshift/apartment_warmup.gd") as Script
 if source==null or warm_script==null:
  cover.set_error("Не удалось загрузить квартиру")
  cover.acknowledged_error.connect(show_menu,CONNECT_ONE_SHOT)
  return
 home_room=source.new()
 home_room.preparing=true
 home_room.configure(campaign_day,low_quality,phase,maxi(1,serial+1))
 home_room.fixture_state=apartment_fixtures.duplicate(true)
 home_room.prologue_state=prologue_state.duplicate(true)
 home_room.prologue_changed.connect(_prologue_changed)
 home_room.fixtures_changed.connect(func(state:Dictionary):apartment_fixtures=state.duplicate(true))
 home_room.exit_requested.connect(_depart_apartment,CONNECT_DEFERRED|CONNECT_ONE_SHOT)
 add_child(home_room)
 var owner:=home_room
 var warm=warm_script.new()
 owner.add_child(warm)
 var result:Dictionary=await warm.run(owner,cover)
 if request!=current_request or not is_instance_valid(owner) or owner!=home_room or not is_instance_valid(cover):return
 warm.queue_free()
 if not bool(result.get("ready",false)):
  cover.set_error("Не удалось подготовить первый кадр квартиры")
  cover.acknowledged_error.connect(show_menu,CONNECT_ONE_SHOT)
  return
 owner.complete_warmup(result)
 mode="apartment"
 _install_pause_hud(owner,true)
 end_loading(cover)

# The view drives physical milestones; root owns the durable state.
func _prologue_changed(state:Dictionary)->void:
 if not Prologue.transition(prologue_state,state):return
 prologue_state=Prologue.restore(state)
 save_local()

func _depart_apartment()->void:
 if mode!="apartment" or not is_instance_valid(home_room) or Prologue.active(prologue_state):return
 _begin_campaign_shift()

func _begin_campaign_shift()->void:
 if Prologue.active(prologue_state):return
 prologue_state={};profile_started=true
 serial+=1
 var seed:=randi_range(1,0x7ffffffe)
 shift=Night.create_shift(posmod(seed,10000),seed,DayConfig.duration_seconds(campaign_day))
 shift.night[Campaign.KEY]=Campaign.create(campaign_day)
 DayDirector.ensure(shift.night)
 CampaignLoan.prepare(shift.night,inventory,card_games)
 chapter_pending=true
 save_local()
 _clear_pause_hud()
 _dispose(home_room);home_room=null
 # Mount exactly once. The existing real loading screen submits all guard
 # variants first. Only the completed, restored watch can introduce its day.
 _mount_shift(true)

func _show_warmed_day_intro(owner:Control)->void:
 if mode!="warming" or not is_instance_valid(table) or owner!=table or shift.is_empty():return
 mode="intro"
 table.process_mode=Node.PROCESS_MODE_DISABLED
 # The last real warmup pass has restored the physical arrival view. Keep
 # that framebuffer, but don't waste a GPU frame behind the black chapter.
 chapter_view_update=table.viewport.render_target_update_mode
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var day:=Campaign.day(int(Campaign.current(shift.night).get("day",campaign_day)))
 day_intro=DayTitle.new()
 day_intro.setup(day,Campaign.title(day))
 day_intro.finished.connect(_finish_day_intro,CONNECT_DEFERRED|CONNECT_ONE_SHOT)
 add_child(day_intro)

func _finish_day_intro()->void:
 if mode!="intro" or shift.is_empty() or not is_instance_valid(table):return
 _dispose(day_intro);day_intro=null
 table.viewport.render_target_update_mode=chapter_view_update
 table.process_mode=Node.PROCESS_MODE_INHERIT
 mode="shift";chapter_pending=false
 _install_shift_huds()
 # This is the first playable frame of the already prepared watch. Commit
 # the arrival flag asynchronously; no second loading screen or scene mount.
 _autosave()

# Public adapter used by the physical telephone, mission HUD and authentic
# game-completion signals. No direct cash is added here: the payroll ledger
# pays a single settlement at the terminal.
func campaign_status()->Dictionary:
 if mode!="shift" or shift.is_empty():return {}
 var status:=Campaign.status(shift.night)
 status["story_call"]=DayDirector.call_status(shift.night)
 var issue:=CampaignLoan.record(shift.night,inventory)
 var waiting:bool=not issue.is_empty() and issue.location=="company" and not CampaignLoan.taken(shift.night,inventory)
 status["loan_waiting"]=waiting
 status["safe_repeat"]=CampaignLoan.briefed(shift.night) and not CampaignLoan.unlocked(shift.night)
 var pending:=str(table.get_meta("campaign_phone_pending","")) if is_instance_valid(table) else ""
 if pending in ["answer","repeat"] and not campaign_phone_subtitle_allowed():
  status["subtitle"]=""
  return status
 if pending=="answer" and waiting:
  status["code_subtitle"]=true
  status["subtitle"]=str(status.get("subtitle",""))+" Комплект в сейфе. Код: "+CampaignLoan.code(shift.night)+"."
 elif pending=="repeat":
  status["code_subtitle"]=true
  status["subtitle"]="Повторяю код сейфа: "+CampaignLoan.code(shift.night)+"."
  status["subtitle_id"]="safe-repeat:%d"%safe_repeat_serial
 elif status.get("phase")=="assigned" and pending.is_empty():
  status["subtitle"]=""
 return status

func campaign_phone_subtitle_allowed()->bool:
 if mode!="shift" or not is_instance_valid(table) or table.guard_overlay_open():return false
 var head:Variant=table.get("head_look")
 return is_instance_valid(head) and head._campaign_phone_reachable()

func campaign_repeat_code()->bool:
 if mode!="shift" or shift.is_empty() or not CampaignLoan.briefed(shift.night) or CampaignLoan.unlocked(shift.night) or not campaign_phone_subtitle_allowed():return false
 safe_repeat_serial+=1
 return true

func campaign_safe_open()->bool:
 return not shift.is_empty() and CampaignLoan.opened(shift.night)

func campaign_safe_caption()->String:
 if shift.is_empty():return ""
 if not CampaignLoan.briefed(shift.night):return "Сейф закрыт"
 if not CampaignLoan.unlocked(shift.night):return "Ввести код"
 if not CampaignLoan.opened(shift.night):return "Открыть сейф"
 return "Закрыть сейф" if campaign_has_loan() or _safe_leaf_aimed() else "Взять футляр"

func _safe_leaf_aimed()->bool:
 if not is_instance_valid(table) or not is_instance_valid(table.head_look):return false
 var head=table.head_look
 return bool(head.company_aims_door())

func _safe_reachable(require_target:bool=true)->bool:
 if mode!="shift" or shift.is_empty() or not is_instance_valid(table) or shift.night.finished:return false
 var cell:Variant=table.get("company_cell")
 if not is_instance_valid(cell) or not is_instance_valid(table.head_look):return false
 var head=table.head_look;var walk=head.walk
 if (require_target and head.tool!="company_loan") or not is_instance_valid(walk) or not walk.active or walk.outdoor:return false
 return bool(head.company_reachable())

func campaign_safe_close()->void:
 if not _safe_reachable() or not campaign_safe_open():return
 if CampaignLoan.toggle(shift.night):
  table.company_cell.refresh();table._guard_interaction_audio("repair_close",table.company_cell.target_position(),-12.);_autosave()

func campaign_safe_action()->void:
 if not _safe_reachable():return
 if not CampaignLoan.briefed(shift.night):
  table._set_notice("Код сообщит начальство по телефону.",table.GOLD);return
 if CampaignLoan.unlocked(shift.night):
  if campaign_safe_open() and not campaign_has_loan() and not _safe_leaf_aimed():
   if campaign_pickup_loan():table._set_notice("Футляр получен. Положите его на стол.",table.AQUA)
   return
  if CampaignLoan.toggle(shift.night):
   table.company_cell.refresh();table._guard_interaction_audio("repair_open" if campaign_safe_open() else "repair_close",table.company_cell.target_position(),-12.);_autosave()
  return
 if table.guard_overlay_open():return
 safe_digits=""
 table._make_guard_overlay("safe_code",Rect2(338,90,284,390),table.GOLD)
 table._guard_overlay_label("КОДОВЫЙ ЗАМОК",Rect2(8,8,268,36),20,table.GOLD)
 safe_display=table._guard_overlay_label("– – – –",Rect2(12,44,260,50),25,table.PAPER)
 for r in 4:
  for c in 3:
   var key:String=["1","2","3","4","5","6","7","8","9","×","0","✓"][r*3+c]
   table._guard_overlay_button(key,Rect2(20+c*82,100+r*55,76,51),_safe_key.bind(key))
 table._guard_overlay_button("Отмена",Rect2(20,328,244,48),table.close_guard_overlay)
 table._refresh_watch()

func _safe_key(key:String)->void:
 if not _safe_reachable(false) or table.guard_overlay_kind!="safe_code" or not is_instance_valid(safe_display):return
 table._guard_interaction_audio("button",table.company_cell.target_position(),-15.)
 if key=="×":safe_digits=""
 elif key=="✓":
  if CampaignLoan.unlock(shift.night,safe_digits):
   safe_digits="";table.close_guard_overlay();table.company_cell.refresh()
   table._guard_interaction_audio("repair_open",table.company_cell.target_position(),-12.);_autosave()
   return
  safe_digits="";safe_display.text="НЕВЕРНЫЙ КОД";return
 elif safe_digits.length()<4:safe_digits+=key
 safe_display.text=safe_digits+"–".repeat(4-safe_digits.length())

func campaign_answer_phone()->bool:
 if mode!="shift" or shift.is_empty() or not Campaign.answer(shift.night):return false
 _autosave()
 return true

# Narrative calls use the identical physical handset adapter; a story answer
# can never absorb an assignment, safe-code repeat, or checkout transaction.
func campaign_story_answer()->bool:
 if mode!="shift" or shift.is_empty() or not campaign_phone_subtitle_allowed():return false
 if Campaign.advance(shift.night) or Campaign.current(shift.night).get("phase")=="ringing":return false
 if not DayDirector.answer(shift.night):return false
 _autosave();return true

# Physical phone and radio are adapters of the identical serialized graph.
# A stale UI button carries the event AND node IDs; it cannot select a later
# conversation's similarly named choice. No world time while paused.
func _story_phone_input_allowed()->bool:
 return mode=="shift" and not shift.is_empty() and not get_tree().paused and campaign_phone_subtitle_allowed()

func campaign_story_resume()->bool:
 if not _story_phone_input_allowed():return false
 if Campaign.advance(shift.night) or Campaign.current(shift.night).get("phase")=="ringing":return false
 DayDirector.advance(shift.night)
 var call:=DayDirector.call_status(shift.night);var view:=DayDirector.dialogue_view(call)
 return not view.is_empty() and not bool(view.finished)

func campaign_story_choose(event_id:String,node_id:String,choice_id:String)->bool:
 if not _story_phone_input_allowed() or not table.has_meta("campaign_phone_busy"):return false
 if not DayDirector.choose(shift.night,"phone",event_id,node_id,choice_id):return false
 _autosave();return true

func campaign_story_next(event_id:String,node_id:String)->bool:
 if not _story_phone_input_allowed() or not table.has_meta("campaign_phone_busy"):return false
 if not DayDirector.next(shift.night,"phone",event_id,node_id):return false
 _autosave();return true

func campaign_story_claim_line(event_id:String,node_id:String,serial:int)->bool:
 if not _story_phone_input_allowed() or not table.has_meta("campaign_phone_busy"):return false
 if not DayDirector.claim_line(shift.night,"phone",event_id,node_id,serial):return false
 _autosave();return true

func campaign_radio_choose(event_id:String,node_id:String,choice_id:String)->bool:
 if mode!="shift" or shift.is_empty() or get_tree().paused or not is_instance_valid(table) or table.guard_overlay_open():return false
 var look:Variant=table.get("head_look")
 if not is_instance_valid(look) or not look.has_method("_campaign_radio_reachable") or not bool(look.call("_campaign_radio_reachable")):return false
 if not table.has_method("radio_reply_available") or not table.radio_reply_available():return false
 if not DayDirector.choose(shift.night,"radio",event_id,node_id,choice_id):return false
 _autosave();return true

func campaign_radio_hangup(event_id:String)->bool:
 if mode!="shift" or shift.is_empty() or get_tree().paused or not is_instance_valid(table) or table.guard_overlay_open():return false
 var look:Variant=table.get("head_look")
 if not is_instance_valid(look) or not bool(look._campaign_radio_reachable()) or not table.radio_reply_available():return false
 if not DayDirector.end_radio(shift.night,event_id):return false
 _autosave();return true

func campaign_radio_changed()->void:
 if mode=="shift" and not shift.is_empty():_autosave()

func campaign_story_hangup()->bool:
 if not _story_phone_input_allowed() or not table.has_meta("campaign_phone_graph_live"):return false
 var call:=DayDirector.call_status(shift.night)
 if DayDirector.dialogue_view(call).is_empty() or not DayDirector.finish(shift.night):return false
 _autosave();return true

func campaign_story_finish()->void:
 if mode=="shift" and not shift.is_empty() and DayDirector.finish(shift.night):_autosave()

func campaign_story_changed()->void:
 if mode=="shift" and not shift.is_empty():_autosave()

func campaign_report()->bool:
 if mode!="shift" or shift.is_empty() or not Campaign.report(shift.night):return false
 _autosave()
 return true

# Physical company-issued kit adapter. The canonical item lives in the
# inventory store and belongs only to the current campaign watch.
func campaign_loan_id()->String:
 return CampaignLoan.loan_id(shift.night) if not shift.is_empty() else ""

func campaign_loan_record()->Dictionary:
 return CampaignLoan.record(shift.night,inventory) if not shift.is_empty() else {}

func campaign_has_loan()->bool:
 return not shift.is_empty() and CampaignLoan.taken(shift.night,inventory)

func campaign_pickup_loan()->bool:
 if mode!="shift" or shift.is_empty() or not is_instance_valid(table) or shift.night.finished:return false
 var cell:Variant=table.get("company_cell")
 if not is_instance_valid(cell) or not cell.available() or not is_instance_valid(table.head_look):return false
 var head=table.head_look;var walk=head.walk
 if head.tool!="company_loan" or not is_instance_valid(walk) or not walk.active or walk.outdoor:return false
 var at:Vector3=cell.target_position()
 if not bool(head.company_body_reachable()):return false
 if not CampaignLoan.pickup(shift.night,inventory):return false
 table._guard_interaction_audio("cloth",at,-14.)
 cell.refresh()
 _autosave()
 return true

func _mount_company_cell()->void:
 if not is_instance_valid(table) or campaign_loan_record().is_empty():return
 var script:=load("res://scripts/nightshift/company_cell.gd") as Script
 if script==null:return
 var cell:Node3D=script.new()
 table.space.add_child(cell)
 cell.setup(self)
 table.cozy.mark_room(cell)
 table.set("company_cell",cell)

func campaign_allows_game(game_id:String)->bool:
 return mode not in ["warming","intro","shift"] or shift.is_empty() or Campaign.allows_game(shift.night,game_id)

func campaign_allows_wagers()->bool:
 return mode not in ["warming","intro","shift"] or shift.is_empty() or Campaign.current(shift.night).is_empty()

func campaign_record_win(game_id:String,token:String,reward:int)->int:
 if mode!="shift" or shift.is_empty():return 0
 var amount:=Campaign.record_win(shift.night,game_id,token,reward)
 if amount>0:_autosave()
 return amount

func _clear_campaign_hud()->void:
 _dispose(campaign_hud);campaign_hud=null

func start_new_game()->void:
 # Only the confirmed menu action invokes this. Join any older autosave
 # before resetting, so a stale worker cannot overwrite the new profile.
 if mode!="menu" or is_instance_valid(table) or is_instance_valid(activity) or is_instance_valid(active_loader):return
 _finish_save_worker()
 money=250;serial=0;completed=0;campaign_day=1;shift={};chapter_pending=false
 profile_started=true;prologue_state=Prologue.fresh();apartment_fixtures={}
 guard_stock=GuardSupply.fresh();card_games=CardStore.fresh();inventory=Inventory.new()
 jigota_charge=Charge.new();jigota_charge.refill();jigota_previous_maze=""
 manual_bookmark=0;kitchen_sim=null;save_elapsed=0.
 profile_id=Crypto.new().generate_random_bytes(16).hex_encode()
 save_local();_show_apartment("day")

func backgammon_save_path()->String:
 if profile_id.is_empty():return "user://nightshift-backgammon-v1.dat"
 return "user://nightshift-backgammon-v1-"+profile_id+".dat"

func continue_shift()->void:
 if shift.is_empty():
  if not prologue_state.is_empty():_show_apartment("day")
  else:start_shift()
  return
 _mount_shift(chapter_pending)
func _mount_shift(chapter_intro:=false)->void:
 if is_instance_valid(table) or is_instance_valid(activity) or shift.is_empty():return
 CampaignLoan.prepare(shift.night,inventory,card_games)
 var show_chapter:bool=chapter_intro and not bool(shift.night.finished) and shift.night.get("checkin",{}).get("phase")=="waiting"
 _clear_pause_hud();_clear_campaign_hud()
 _clear_menu();_dispose(day_intro);day_intro=null;_dispose(home_room);home_room=null
 mode="warming" if show_chapter else "shift"
 if not show_chapter:chapter_pending=false
 sound.set_menu(false)
 var source:Script=load("res://scripts/jobs/freecell_table.gd")
 table=source.new()
 if show_chapter:table.process_mode=Node.PROCESS_MODE_DISABLED
 add_child(table)
 var exact_night:Dictionary=shift.night
 table.durak_wallet.assign([func()->int:return money,func(delta:int)->bool:
  if mode!="shift" or not is_instance_valid(table) or shift.is_empty() or not is_same(shift.night,exact_night) or exact_night.finished or money+delta<0:return false
  money+=delta;return true])
 table.supply_stock=guard_stock;table.card_games=card_games;table.bind_book_inventory(self)
 if table.has_signal("game_victory"):table.connect("game_victory",campaign_record_win)
 table.setup(shift,_guard_action,low_quality)
 _mount_company_cell()
 table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _fit_shift_frame()
 if not show_chapter:_install_shift_huds()
 if not shift.night.finished:
  var warm=load("res://scripts/jobs/guard_shift_warm.gd").new();table.add_child(warm)
  if show_chapter:warm.warming_finished.connect(_show_warmed_day_intro.bind(table),CONNECT_ONE_SHOT)
  warm.start(table,false,show_chapter)

func _install_shift_huds()->void:
 _install_pause_hud(table)
 if not Campaign.current(shift.night).is_empty():
  var hud_script:=load("res://scripts/nightshift/campaign_hud.gd") as Script
  if hud_script!=null:
   campaign_hud=hud_script.new();campaign_hud.setup(self,table);add_child(campaign_hud)

# One shared pause layer for any first-person scene. The apartment and the
# booth own their input/physics; the host freezes the actual SceneTree and
# only the active scene's recorded audio players.
func _install_pause_hud(owner:Control,apartment_mode:=false)->void:
 _clear_pause_hud()
 pause_hud=load("res://scripts/nightshift/pause_hud.gd").new()
 pause_hud.setup(owner,apartment_mode,technical_day)
 pause_hud.pause_requested.connect(_pause_shift)
 pause_hud.resume_requested.connect(_resume_shift)
 pause_hud.menu_requested.connect(_pause_to_menu)
 add_child(pause_hud)

func _pause_shift()->void:
 if not is_instance_valid(pause_hud) or get_tree().paused:return
 var owner:Control=null
 if mode=="shift" and is_instance_valid(table):
  if table.has_meta("guard_warming") or not table.is_visible_in_tree():return
  owner=table
  # No held movement/fire/look gesture should survive a touch-release on the modal.
  if is_instance_valid(table.head_look):
   table.head_look.pointer=-2
   table.head_look.fire_pointer=-2
   if is_instance_valid(table.head_look.walk):table.head_look.walk.reset_input()
  table.cancel_tabletop_input()
 elif mode=="apartment" and is_instance_valid(home_room):
  if not home_room.is_visible_in_tree() or home_room.get("exiting")==true:return
  owner=home_room
  # Clear held fingers, movement velocity and step state in the room's
  # shared FPS controller before entering the modal.
  if home_room.has_method("reset_input"):home_room.call("reset_input")
 else:return
 # The recorded ambience and tea players intentionally process even when
 # their parent is hidden. Suspend active streams explicitly, not their data.
 manually_paused_audio.clear()
 for type:String in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
  for p:Node in owner.find_children("*",type,true,false):
   if bool(p.get("playing")) and not bool(p.get("stream_paused")):
    p.set("stream_paused",true);manually_paused_audio.append(p)
 get_tree().set_meta("nightshift_manual_pause",true)
 get_tree().paused=true
 pause_hud.set_paused(true)

func _resume_shift()->void:
 if not is_instance_valid(pause_hud):return
 get_tree().paused=false
 if get_tree().has_meta("nightshift_manual_pause"):get_tree().remove_meta("nightshift_manual_pause")
 for p:Node in manually_paused_audio:
  if is_instance_valid(p):p.set("stream_paused",false)
 manually_paused_audio.clear()
 pause_hud.set_paused(false)

func _pause_to_menu()->void:
 if not is_instance_valid(pause_hud) or not get_tree().paused:return
 _resume_shift()
 _return_to_front()

func _clear_pause_hud()->void:
 if not is_instance_valid(pause_hud):return
 if get_tree().paused:_resume_shift()
 _dispose(pause_hud);pause_hud=null
 manually_paused_audio.clear()

func _fit_shift_frame()->void:
 if is_instance_valid(table) and size.x>0. and size.y>0.:
  table.fit_full_frame(Rect2(Vector2.ZERO,size))

func _capture_shift()->void:
 if not is_instance_valid(table):return
 if is_instance_valid(table.tea):table.tea.save_serving()
func _guard_action(command:String)->void:
 if mode!="shift" or shift.is_empty() or not is_instance_valid(table):return
 var n:Dictionary=shift.night
 match command:
  "checkout":_checkout()
  "exit_shift":
   if n[GuardPayroll.KEY].checkout!="receipt" or not table.can_leave_shift():return
   if not is_instance_valid(table.head_look.walk) or not table.head_look.walk.has_crossed_exit():return
   if technical_day!=0:_return_to_front();return
   _capture_shift();_clear_pause_hud();_clear_campaign_hud()
   CampaignLoan.withdraw(shift.night,inventory,card_games)
   shift={};chapter_pending=false;_dispose(table);table=null;save_local();_show_apartment("dawn")
  "back":
   if table.close_guard_overlay():return
   _capture_shift();_return_to_front()
  "manual":_open_guard_manual()
func _checkout()->void:
 var n:Dictionary=shift.night;var ledger:Dictionary=n[GuardPayroll.KEY]
 if not n.finished or ledger.checkout!="awaiting" or not Freecell.valid(shift) or not Night.valid(n,true) or not GuardPayroll.valid_deal(shift) or not table.guard_terminal_reached():return
 GuardSupply.settle_pest(n,guard_stock,func():return money,func(delta:int)->bool:money+=delta;return true)
 var payout:=Night.pay(shift);var pest:=mini(payout,int(guard_stock.get("pest_debt",0)));var debt:=mini(payout-pest,int(guard_stock.debt))
 if not CheckIn.finish(n.checkin):return
 ledger.withheld=debt+pest;ledger.pest_withheld=pest;guard_stock.pest_debt=int(guard_stock.get("pest_debt",0))-pest;guard_stock.debt-=debt
 ledger.checkout="dialing";ledger.delay=float(1+posmod(hash([n.seed,"guard-checkout-ring-v1"]),10))
 money+=Night.pay(shift);completed+=1;campaign_day=Campaign.next_day(n,campaign_day);_capture_shift();save_local()
func _open_guard_manual()->void:
 if not is_instance_valid(table) or is_instance_valid(guard_manual):return
 var pages:Array=load("res://scripts/jobs/guides/routes.gd").pages("guard").duplicate()
 pages.push_front("Тетрадь сторожа.\nНочная смена.\n\nЛистайте физическую книгу жестом. Пока книга открыта, работа ждёт.")
 guard_manual=load("res://scripts/books/portable_reader.gd").new()
 guard_manual.setup("job_guard","Тетрадь сторожа",pages,manual_bookmark,book_reading(),{"leather":"#623749","accent":"#f7d8ab","mark":"СОЛИТЕР","subtitle":"КПП • ДЕЖУРНЫЙ"})
 guard_manual.effects_muted=sound.muted
 guard_manual.progress_changed.connect(book_write_reading)
 guard_manual.closed.connect(func(page:int):
  manual_bookmark=page
  _dispose(guard_manual);guard_manual=null
  if is_instance_valid(table):table.show();table.process_mode=Node.PROCESS_MODE_INHERIT, CONNECT_DEFERRED)
 table.hide();table.process_mode=Node.PROCESS_MODE_DISABLED;add_child(guard_manual)
func open_activity(id:String)->void:
 if mode!="menu" or is_instance_valid(activity):return
 if id=="library":_open_library();return
 if not ROOMS.has(id) or not ResourceLoader.exists(ROOMS[id]):return
 current_request+=1;var lease:=current_request
 var cover:=begin_loading("Подготовка игрового стола")
 var script:GDScript=await Loader.load_script(self,ROOMS[id],func():return lease==current_request and mode=="menu")
 end_loading(cover)
 if script==null or mode!="menu" or lease!=current_request:return
 _clear_menu();sound.set_menu(false);home_room=LocalVenue.new();add_child(home_room)
 mode=id;activity=script.new()
 match id:
  "kitchen":activity.setup(self,Vector2(480,270),kitchen_sim);kitchen_sim=activity.sim
  "jigota":activity.setup(self,randi_range(1,0x7ffffffe),Vector2(480,270))
  _:activity.setup(self,Vector2(480,270))
 home_room.set_suspended(true)
 if id in ["billiards","kitchen"]:home_room.hide()
 if id=="jigota":
  activity.finished.connect(func(won:bool,_exhausted:bool):
   if won:jigota_charge.refill()
   _close_activity(),CONNECT_DEFERRED)
 else:activity.closed.connect(_close_activity,CONNECT_DEFERRED)
 add_child(activity)
 if id=="kitchen":
  activity.setup_intellectual(inventory.intellectual_games,"nightshift:kitchen",[func()->int:return money,func(delta:int)->bool:
   if money+delta<0:return false
   money+=delta;return true],inventory)
  if not inventory.intellectual_selected.is_empty():activity.select_intellectual_item(inventory.intellectual_selected)
func _close_activity()->void:
 _dispose(activity);activity=null;mode="menu"
 _dispose(home_room);home_room=null;save_local();show_menu()
func _open_library()->void:
 if is_instance_valid(library):return
 _clear_menu();mode="library";sound.set_menu(false)
 library=load("res://scripts/books/library.gd").new();library.setup(inventory,true)
 library.closed.connect(_close_library,CONNECT_DEFERRED);library.read_requested.connect(_open_book,CONNECT_DEFERRED);add_child(library)
func _close_library()->void:
 _dispose(library);library=null;mode="menu";save_local();show_menu()
func _open_book(id:String)->void:
 if not Books.ITEMS.has(id):return
 inventory.take_book(id);var pages:=Books.pages(id)
 if pages.is_empty():return
 _dispose(library);library=null;mode="reading"
 activity=load("res://scripts/books/portable_reader.gd").new()
 activity.setup(id,Books.ITEMS[id].title,pages,inventory.book_page(id),book_reading())
 activity.effects_muted=sound.muted
 activity.changed.connect(func(page:int):inventory.mark_book(id,page))
 activity.progress_changed.connect(book_write_reading)
 activity.exercise_requested.connect(_intellectual_exercise)
 activity.closed.connect(func(page:int):inventory.mark_book(id,page);_close_activity();_open_library(),CONNECT_DEFERRED)
 add_child(activity)
func _intellectual_exercise(exercise:Dictionary)->void:
 var registry=load("res://scripts/intellectual/shared/registry.gd");var game_id:=String(exercise.get("game",""));var row:Dictionary=registry.row(game_id)
 if row.is_empty() or not exercise.get("options",{}) is Dictionary:return
 # A reading link must not create a physical, transferable gameplay kit.
 # Opening the player's own kit preserves its existing saved position.
 if not is_instance_valid(activity):return
 var notice:=Label.new();notice.name="ExerciseNotice";notice.text="Для упражнения откройте свой комплект в сторожке. Позиция партии сохранена."
 notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;notice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 notice.add_theme_font_size_override("font_size",18);notice.add_theme_color_override("font_color",Color("#f5e6c6"));notice.add_theme_color_override("font_shadow_color",Color("#182823"));notice.add_theme_constant_override("shadow_offset_x",1);notice.add_theme_constant_override("shadow_offset_y",2)
 notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var prior:=activity.get_node_or_null("ExerciseNotice")
 if is_instance_valid(prior):prior.queue_free()
 activity.add_child(notice);notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);notice.offset_left=24;notice.offset_right=-24;notice.offset_top=-68;notice.offset_bottom=-12
 get_tree().create_timer(4.0).timeout.connect(func():if is_instance_valid(notice):notice.queue_free())
func begin_loading(detail:String)->Control:
 if is_instance_valid(active_loader):return active_loader
 active_loader=load("res://scripts/nightshift/loading_screen.gd").new();add_child(active_loader);active_loader.begin(1,detail);return active_loader
func end_loading(screen:Control)->void:
 if not is_instance_valid(screen):return
 if active_loader==screen:active_loader=null
 _dispose(screen)
func _capture_prologue_clock()->void:
 if mode!="apartment" or prologue_state.is_empty() or not is_instance_valid(home_room):return
 var hour:float=home_room._clock_hour()
 if is_finite(hour) and hour>=0.0 and hour<24.0:prologue_state.clock_hour=hour

func snapshot()->Dictionary:
 _capture_prologue_clock()
 var data:Dictionary={"schema":1,"profile_id":profile_id,"money":money,"serial":serial,"completed":completed,"campaign_day":campaign_day,"chapter_pending":chapter_pending,"apartment_fixtures":apartment_fixtures.duplicate(true),"shift":shift.duplicate(true),"guard_stock":guard_stock.duplicate(true),"card_games":card_games.duplicate(true),"inventory":inventory.snapshot(),"jigota_charge":jigota_charge.expires_at,"jigota_previous_maze":jigota_previous_maze,"manual_bookmark":manual_bookmark,"kitchen":kitchen_sim.save_snapshot() if kitchen_sim!=null else {}}
 if not prologue_state.is_empty():data["prologue"]=prologue_state.duplicate(true)
 # Do not silently skip the new chapter just because the user closed a fresh
 # title screen. Legacy profile files (without this flag) remain unchanged.
 if not profile_started and serial==0 and shift.is_empty() and profile_id.is_empty():data["unstarted"]=true
 return data
# Autosave does not perform I/O in the active shift. The main thread takes a
# pure Variant snapshot; the worker owns only immutable data and path strings.
# At explicit checkpoints join the worker before writing the newest version.
static func _write_save(path:String,data:Dictionary,serial_no:int)->bool:
 return AtomicVariant.write(path,data,path+".%d.tmp"%serial_no)
func _finish_save_worker()->void:
 if save_worker==null:return
 if save_worker.is_started():
  var success:Variant=save_worker.wait_to_finish()
  if success!=true:push_warning("Night Shift autosave did not complete")
 save_worker=null
func _autosave()->void:
 if not saving_allowed or technical_day!=0:return
 if save_worker!=null and save_worker.is_alive():return
 _finish_save_worker()
 if mode=="shift":_capture_shift()
 save_serial+=1
 var data:Dictionary=snapshot()
 save_worker=Thread.new()
 if save_worker.start(_write_save.bind(save_path,data,save_serial))!=OK:
  save_worker=null;push_warning("Night Shift autosave worker could not start")
func save_local()->void:
 _finish_save_worker()
 if not saving_allowed or technical_day!=0:return
 if mode=="shift":_capture_shift()
 save_serial+=1
 if not _write_save(save_path,snapshot(),save_serial):push_warning("Night Shift local save failed")
func restore_local()->void:
 var data:Variant=AtomicVariant.read(save_path,16*1024*1024)
 if not data is Dictionary or data.get("schema")!=1:return
 var saved_profile:=str(data.get("profile_id",""))
 profile_id=saved_profile if saved_profile.length()==32 and saved_profile.is_valid_hex_number(false) else ""
 money=clampi(int(data.get("money",250)),0,100000000);serial=maxi(0,int(data.get("serial",0)));completed=clampi(int(data.get("completed",0)),0,serial)
 campaign_day=Campaign.day(int(data.get("campaign_day",1)))
 profile_started=data.get("unstarted",false)!=true
 prologue_state=Prologue.restore(data.get("prologue",{})) if serial==0 and campaign_day==1 else {}
 if serial==0 and campaign_day==1 and data.has("prologue") and prologue_state.is_empty():prologue_state=Prologue.fresh()
 apartment_fixtures=data.get("apartment_fixtures",{}).duplicate(true) if data.get("apartment_fixtures",{}) is Dictionary else {}
 guard_stock=GuardSupply.restore(data.get("guard_stock"));card_games=CardStore.restore(data.get("card_games"));inventory.restore(data.get("inventory",{}) if data.get("inventory") is Dictionary else {})
 jigota_charge.restore(data.get("jigota_charge"));jigota_previous_maze=str(data.get("jigota_previous_maze",""));manual_bookmark=maxi(0,int(data.get("manual_bookmark",0)))
 if data.get("kitchen") is Dictionary and not data.kitchen.is_empty():
  kitchen_sim=load("res://scripts/kitchen/simulation.gd").new();kitchen_sim.restore_save(data.kitchen)
 var saved:Variant=data.get("shift")
 if saved is Dictionary and not saved.is_empty() and Freecell.valid(saved) and Night.valid(saved.get("night"),true) and GuardPayroll.valid_deal(saved):
  if saved.night.has(Campaign.KEY):
   if not Campaign.valid(saved.night[Campaign.KEY]):saved.night.erase(Campaign.KEY)
   else:Campaign.upgrade(saved.night)
  saved.night.delivery=GuardSupply.restore_order(saved.night.get("delivery"),guard_stock,float(saved.night.seconds));shift=saved
  prologue_state={};profile_started=true
  chapter_pending=data.get("chapter_pending",false)==true and not bool(saved.night.finished) and saved.night.get("checkin",{}).get("phase")=="waiting"
func book_take(id:String)->bool:return inventory.take_card_book(id)
func book_owned(id:String)->bool:return inventory.owns_card_book(id)
func book_reading()->Dictionary:return inventory.card_book_progress()
func book_write_reading(value:Dictionary)->void:inventory.set_card_book_progress(value);card_games.reading=inventory.card_book_progress()
func intellectual_store()->Dictionary:return inventory.intellectual_games
func intellectual_selected()->String:return inventory.intellectual_selected
func intellectual_select(id:String)->void:inventory.intellectual_selected=id
func intellectual_book_take(id:String)->bool:return inventory.take_book(id)
func intellectual_book_mark(id:String,page:int)->void:inventory.mark_book(id,page)
