extends SceneTree
const Game=preload("res://scripts/nightshift/root.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const CardStore=preload("res://scripts/cards/shared/store.gd")
const Payroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL COLD SAVE: ",label)
func frames(n:=2)->void:
 for i in n:await process_frame
func _test()->void:
 root.size=Vector2i(960,540)
 var save:="user://night-shift-test-%d.dat"%Time.get_ticks_usec()
 var g=Game.new();g.saving_allowed=false;root.add_child(g);await frames()
 g.save_path=save;g.saving_allowed=true
 # A saved original-era watch is a backward-compatible fixture for this
 # exact legacy FreeCell cold-save test; private deck is explicitly owned.
 g.serial=1;g.shift=Night.create_shift(13,13)
 var deck:String=g.inventory.grant_game_kit("cards52")
 expect(g.inventory.place_game_kit(deck,"solo"),"owned card pack placed in saved legacy watch")
 g.shift.night.legacy_kit_id=deck
 g.menu.continue_requested.emit();await frames()
 expect(is_instance_valid(g.table) and Context.checked_in(g.table),"live shift and physical check-in")
 var table=g.table
 expect(table._choose_guard_deal(0),"actual original ordinary deal")
 await create_timer(1.0).timeout
 var before:Array=table.state.cols.duplicate(true);var seed:int=g.shift.night.seed;var elapsed:float=g.shift.night.seconds
 expect(table.card_nodes.size()==52 and table.positions.size()==52,"actual 52 physical card instances")
 g.money=273;g.guard_stock.tea=2;g.book_take("klondike");g.inventory.mark_book("b.cards.klondike",4)
 var sample:String=g.inventory.grant_game_kit("fifteen");g.intellectual_select(sample)
 g.money=272;g._autosave();g.money=273;g.save_local();expect(FileAccess.file_exists(save),"atomic local save after joining background worker")
 g.saving_allowed=false;g.queue_free();g=null;await frames(8)
 var h=Game.new();h.saving_allowed=false;root.add_child(h);await frames()
 h.save_path=save;h.restore_local();h.show_menu();await frames()
 expect(h.money==273 and h.guard_stock.tea==2 and h.serial==1 and h.completed==0,"retained wallet and stock after cold root recreation")
 expect(h.inventory.owns_card_book("klondike") and h.inventory.book_page("b.cards.klondike")==4 and h.intellectual_selected()==sample and h.inventory.game_kit(sample).location=="inventory","book and private game kit state retained")
 expect(not h.shift.is_empty() and h.shift.night.seed==seed and h.shift.night.seconds>=elapsed and h.shift.cols==before,"same persisted unfinished physical deal and live clock")
 h.menu.continue_requested.emit();await frames()
 expect(is_instance_valid(h.table) and h.table.card_nodes.size()==52 and h.table.state.dealt and h.table.state.cols==before and h.inventory.game_kit_at("solo").id==deck,"cold continue rebuilds exact physical card meshes from owned deck")
 var night:Dictionary=h.shift.night
 var base_money:int=h.money
 Night.tick(night,Night.duration(night)-night.seconds-.35)
 await create_timer(.6).timeout
 expect(night.finished and h.money==base_money and not h.table.check_out(),"dawn does not pay or permit remote checkout")
 h.saving_allowed=true;h.save_local();h.saving_allowed=false;h.queue_free();h=null;await frames(8)
 var r=Game.new();r.saving_allowed=false;root.add_child(r);await frames();r.save_path=save;r.restore_local();r.show_menu();await frames()
 expect(not r.shift.is_empty() and r.shift.night.finished and r.shift.night[Payroll.KEY].checkout=="awaiting" and r.money==base_money,"finished but unpaid shift persists awaiting checkout")
 r.queue_free();r=null;await frames(8);await create_timer(.2).timeout
 DirAccess.remove_absolute(save)
 print("NIGHTSHIFT_COLD_SAVE ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
