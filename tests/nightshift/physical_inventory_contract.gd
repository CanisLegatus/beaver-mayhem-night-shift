extends SceneTree
const Item=preload("res://scripts/systems/physical_item.gd")
const Inventory=preload("res://scripts/nightshift/local_inventory.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
const Cards=preload("res://scripts/cards/shared/store.gd")
const Session=preload("res://scripts/cards/shared/session.gd")
const Stats=preload("res://scripts/cards/shared/stats.gd")
var passed:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL physical inventory: ",label)
func _test()->void:
 # Registry is cheap presentation metadata; validate its count against each
 # provider without forcing logic loads in the runtime kit chooser.
 var multi:=["shogi","dai_shogi","xiangqi","sprouts","domino"]
 for row:Dictionary in Registry.rows():
  var descriptor:=Registry.descriptor(row.id)
  ck(not descriptor.is_empty() and row.players==descriptor.players,"provider player parity "+row.id)
  var expected:="multi" if row.id in multi else "solo"
  ck(row.guard_table==expected and Inventory.compatible(row.id,expected) and not Inventory.compatible(row.id,"solo" if expected=="multi" else "multi"),"same pre-refactor guard placement "+row.id)
 for game in Item.DECK_SIZES:
  var size:=Item.deck_size(game)
  ck(Inventory.compatible(game,"multi") and Inventory.compatible(game,"solo")== (size>=52),"card sizes "+game)
 ck(not Inventory.compatible("mastermind","invalid") and not Inventory.compatible("","solo"),"unknown placement is not multiplayer")
 ck(Item.guard_anchor("solo")=="workbench" and Item.guard_anchor("multi")=="multi" and Item.guard_anchor("invalid").is_empty(),"stable guard anchors")
 ck(Item.session_slot("kitchen","solo")=="kitchen:solo" and Item.session_slot("home","multi","deck.4")=="home:kit:deck.4:multi","location adapter uses same scoped contract")
 var duplicate_a={"id":"deck.1","location":"guard","anchor":"workbench"}
 var duplicate_b={"id":"deck.1","location":"inventory","anchor":""}
 ck(not Item.move(duplicate_b,[duplicate_a,duplicate_b],"guard","workbench"),"different malformed records cannot overwrite by aliasing ID")
 ck(Item.move(duplicate_a,[duplicate_a],"guard","workbench"),"same physical record is allowed to remain at its anchor")
 ck(Item.guard_slot("solo")=="guard:solo" and Item.guard_slot("multi","deck.12")=="guard:kit:deck.12:multi" and Item.guard_slot("invalid","deck.12").is_empty(),"stable legacy and scoped session keys")

 var inv=Inventory.new()
 var deck:String=inv.grant_game_kit("cards52")
 var puzzle:String=inv.grant_game_kit("fifteen")
 var multi_puzzle:String=inv.grant_game_kit("domino")
 var multi_deck:String=inv.grant_game_kit("cards36")
 ck(deck=="deck.1" and puzzle=="int.1" and multi_puzzle=="int.2" and multi_deck=="deck.2","original independent namespaces and serials")
 var puzzle_record:Dictionary=inv.game_kit(puzzle)
 var deck_record:Dictionary=inv.game_kit(deck)
 puzzle_record.state={"example":[1,2],"status":"playing"};puzzle_record.revision=7
 deck_record.sessions={"legacy_extra":{"turn":4}}
 ck(inv.place_game_kit(deck,"solo") and is_same(inv.game_kit_at("solo"),deck_record),"same deck record after placing")
 ck(not inv.place_game_kit(puzzle,"solo") and puzzle_record.revision==7,"cross-domain occupancy blocks puzzle")
 ck(inv.place_game_kit(multi_puzzle,"multi") and not inv.place_game_kit(multi_deck,"multi") and inv.game_kit_at("invalid").is_empty(),"cross-domain occupancy blocks card")
 ck(inv.take_game_kit(deck) and not deck_record.has("revision") and deck_record.sessions.legacy_extra.turn==4,"deck movement does not create second revision or mutate saved data")
 ck(inv.place_game_kit(puzzle,"solo") and puzzle_record.revision==8 and is_same(inv.game_kit_at("solo"),puzzle_record),"puzzle movement preserves identity, increments existing revision")
 ck(inv.take_game_kit(puzzle) and puzzle_record.revision==9 and puzzle_record.state.example==[1,2],"puzzle state survives unplace")
 ck(inv.place_game_kit(deck,"solo") and inv.take_game_kit(multi_puzzle) and inv.place_game_kit(multi_deck,"multi"),"both guard anchors independently reused")

 # Original snapshot schema and IDs remain byte-compatible data. The old
 # card sessions field survives untouched even though scoped CardStore is
 # authoritative for current table sessions.
 var legacy:=inv.snapshot()
 var restored=Inventory.new();restored.restore(legacy)
 ck(restored.snapshot()==legacy,"legacy current schema roundtrip exact")
 ck(restored.game_kit_at("solo").id==deck and restored.game_kit_at("multi").id==multi_deck,"restored physical placements resolve same IDs")
 ck(restored.game_kit(puzzle).state.example==[1,2] and restored.game_kit(deck).sessions.legacy_extra.turn==4,"separate saved state formats preserved")
 ck(restored.grant_game_kit("cards")=="deck.3" and restored.grant_game_kit("mastermind")=="int.3","restore keeps independent serials")

 # A pre-kit save with the obsolete cabinet collection is repaired exactly
 # as before (not duplicated as new owned stock).
 var prekit:=Store.fresh();var cabinet:=Store.create(prekit,"guard","cabinet:rubik","rubik",42)
 var private_item:=Store.create(prekit,"home","table","hanoi",43)
 var old=Inventory.new();old.restore({"intellectual_games":prekit})
 ck(old.game_kit(cabinet.id).is_empty() and not old.game_kit(private_item.id).is_empty(),"old cabinet migration retains unrelated inventory")
 var allocation:=Item.allocate_id("deck",0,{"deck.1":{},"deck.2":{}})
 ck(allocation.id=="deck.3" and allocation.serial==3,"allocator avoids occupied legacy identity")

 # Actual campaign issue/unlock/pickup/place/revoke gates and scoped sessions.
 var n:Dictionary=Night.create_shift(0,77).night;n[Campaign.KEY]=Campaign.create(2);n.campaign.spec=Campaign.Config.legacy_mission(2)
 var cards:=Cards.fresh()
 var issued:String=Loan.prepare(n,restored,cards)
 ck(issued=="deck.4" and Loan.prepare(n,restored,cards)==issued and restored.game_kit(issued).location=="company","one company loan, stable on repeat")
 ck(not Loan.pickup(n,restored),"closed safe cannot transfer loan")
 ck(CheckIn.begin(n.checkin,func():return 250,func(_delta):return true),"normal check-in")
 n.seconds=Campaign.CALL_AFTER
 ck(Campaign.answer(n),"normal briefing")
 ck(Loan.unlock(n,Loan.code(n)) and Loan.pickup(n,restored),"actual briefing/unlock/pickup transfers same loan")
 ck(Loan.taken(n,restored) and restored.take_game_kit(deck) and restored.place_game_kit(issued,"solo"),"loan placed using shared anchor")
 var game:=Session.new()
 ck(game.start("freecell","classic",102,{"mode":"random"},Stats.allocate(cards.statistics)),"authentic card party")
 var scoped:=Item.guard_slot("solo",issued)
 cards.slots[scoped]={"session":game.data,"escrow":0,"settled":false}
 cards.slots[Item.guard_slot("multi",issued)]={"session":game.data,"escrow":0,"settled":false}
 cards.slots[Item.guard_slot("solo",deck)]={"session":game.data,"escrow":0,"settled":false}
 cards.slots[Item.guard_slot("solo")]={"session":game.data,"escrow":0,"settled":false}
 cards.reading={"keep":1}
 var snapshot:=restored.snapshot()
 var resumed=Inventory.new();resumed.restore(snapshot)
 var saved_cards:=Cards.restore(cards)
 ck(Loan.record(n,resumed).id==issued and resumed.game_kit_at("solo").id==issued and saved_cards.slots[scoped].session.state==game.data.state,"cold loan + scoped card state resume")
 ck(not resumed.revoke_game_kit(deck),"private deck cannot be revoked")
 ck(Loan.withdraw(n,resumed,saved_cards) and resumed.game_kit(issued).is_empty(),"withdraw actual company record")
 ck(not saved_cards.slots.has(scoped) and not saved_cards.slots.has(Item.guard_slot("multi",issued)),"only issued kit's solo/multi sessions removed")
 ck(saved_cards.slots.has(Item.guard_slot("solo",deck)) and saved_cards.slots.has(Item.guard_slot("solo")) and saved_cards.reading=={"keep":1} and not resumed.game_kit(deck).is_empty(),"private sessions/legacy namespace/readings survive")
 ck(Loan.withdraw(n,resumed,saved_cards),"missing issued loan cleanup idempotent")
 n.campaign.loan={"id":deck,"game":"cards"}
 ck(not Loan.withdraw(n,resumed,saved_cards) and saved_cards.slots.has(Item.guard_slot("solo",deck)),"malformed foreign loan reference not permission to erase")
 var malformed:Dictionary=resumed.game_kit(deck);malformed.loan="true"
 ck(not resumed.revoke_game_kit(deck) and not Loan.withdraw(n,resumed,saved_cards),"non-boolean ownership cannot authorize revoke")

 # Intellectual company record uses same movement and retains revision and
 # pre-existing player state model. A different day is not an alias.
 var n1:Dictionary=Night.create_shift(0,78).night;n1[Campaign.KEY]=Campaign.create(1)
 var loan_puzzle:=Loan.prepare(n1,resumed,saved_cards)
 ck(CheckIn.begin(n1.checkin,func():return 250,func(_delta):return true),"day one normal check-in")
 n1.seconds=Campaign.CALL_AFTER
 ck(Campaign.answer(n1),"day one actual briefing")
 ck(Loan.unlock(n1,Loan.code(n1)) and Loan.pickup(n1,resumed),"puzzle loan pickup")
 var pr:Dictionary=resumed.game_kit(loan_puzzle);ck(pr.revision==1,"puzzle loan pickup bumps revision")
 ck(resumed.place_game_kit(loan_puzzle,"solo") and pr.revision==2,"puzzle company kit shares placement")
 ck(Loan.withdraw(n1,resumed,saved_cards) and resumed.game_kit(loan_puzzle).is_empty(),"puzzle loan revoked independently")
 print("PHYSICAL_INVENTORY_CONTRACT ",passed," passed, ",failed," failed")
 quit(int(failed>0))
