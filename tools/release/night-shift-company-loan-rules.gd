extends SceneTree
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const Loan=preload("res://scripts/nightshift/campaign_loan.gd")
const Inventory=preload("res://scripts/nightshift/local_inventory.gd")
const CardStore=preload("res://scripts/cards/shared/store.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var passed:=0
var failed:=0
func _initialize()->void:
 call_deferred("_probe")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL company loan rules: ",label)
func watch(day:int)->Dictionary:
 var d:Dictionary=Night.create_shift(0,77+day).night
 d[Campaign.KEY]=Campaign.create(day);return d
func brief(n:Dictionary)->void:
 n.checkin.phase="active";n.seconds=4.
 Campaign.advance(n);Campaign.answer(n)
func _probe()->void:
 var inv:=Inventory.new();var cards:=CardStore.fresh()
 var own_fifteen:String=inv.grant_game_kit("fifteen",false)
 var own_cards:String=inv.grant_game_kit("cards",false)
 cards.slots["guard:kit:%s:solo"%own_cards]={"personal":true}
 cards.slots["guard:multi"]={"legacy":true}
 var d1:=watch(1)
 var id1:=Loan.prepare(d1,inv,cards)
 check(not id1.is_empty() and id1!=own_fifteen,"separate own and company fifteen")
 check(Loan.record(d1,inv).get("location")=="company" and not Loan.taken(d1,inv),"issued on shelf not bag")
 check(inv.game_kit_ids("fifteen").size()==2,"one personal and one loan fifteens")
 check(Loan.prepare(d1,inv,cards)==id1 and inv.game_kit_ids("fifteen").size()==2,"idempotent mounting")
 var code1:=Loan.code(d1)
 check(code1.length()==4 and not Loan.unlock(d1,code1) and not Loan.pickup(d1,inv),"locked before briefing")
 var locked:Dictionary=bytes_to_var(var_to_bytes(d1))
 check(Loan.prepare(locked,inv,cards)==id1 and Loan.code(locked)==code1 and not Loan.opened(locked),"locked cold state")
 brief(d1)
 check(not Loan.unlock(d1,"0000") and not Loan.opened(d1),"incorrect code stays locked")
 check(Loan.unlock(d1,code1) and Loan.opened(d1),"correct code opens safe")
 var unlocked:Dictionary=bytes_to_var(var_to_bytes(d1))
 check(Loan.prepare(unlocked,inv,cards)==id1 and Loan.opened(unlocked) and Loan.code(unlocked)==code1,"unlocked cold state")
 check(Loan.pickup(d1,inv) and Loan.taken(d1,inv),"actual inventory move")
 check(Loan.toggle(d1) and not Loan.opened(d1),"close safe after pickup")
 check(not Loan.pickup(d1,inv) and Loan.record(d1,inv).get("location")=="inventory","duplicate pickup rejected")
 check(inv.place_game_kit(id1,"solo") and Loan.record(d1,inv).get("anchor")=="workbench","issued physical puzzle placed")
 var restored:=Inventory.new();restored.restore(inv.snapshot())
 var night_copy:Dictionary=bytes_to_var(var_to_bytes(d1))
 check(Loan.prepare(night_copy,restored,cards)==id1 and Loan.record(night_copy,restored).get("location")=="guard","cold restore exact id and board location")
 check(restored.game_kit_ids("fifteen").size()==2,"restore doesn't issue duplicate")
 d1.finished=true
 check(not Loan.pickup(d1,inv) and not Loan.record(d1,inv).is_empty(),"finished shift preserves kit until exit")
 check(Loan.withdraw(d1,inv,cards) and inv.game_kit(id1).is_empty(),"withdraw laid loan")
 check(not inv.game_kit(own_fifteen).is_empty() and not inv.game_kit(own_cards).is_empty(),"owned copies preserved")
 check(cards.slots.has("guard:kit:%s:solo"%own_cards) and cards.slots.has("guard:multi"),"personal and legacy sessions retained")
 var d2:=watch(2);var id2:=Loan.prepare(d2,inv,cards)
 check(id2!=own_cards and Loan.record(d2,inv).get("deck_size")==104,"one two-deck issue for every solitaire")
 brief(d2)
 check(Loan.unlock(d2,Loan.code(d2)) and Loan.pickup(d2,inv) and inv.place_game_kit(id2,"solo"),"company cards unlocked and placed")
 cards.slots["guard:kit:%s:solo"%id2]={"loan":true}
 cards.slots["guard:kit:%s:multi"%id2]={"loan":true}
 check(Loan.withdraw(d2,inv,cards) and inv.game_kit(id2).is_empty(),"withdraw card kit")
 check(not cards.slots.has("guard:kit:%s:solo"%id2) and not cards.slots.has("guard:kit:%s:multi"%id2),"only loan session namespaces removed")
 check(cards.slots.has("guard:kit:%s:solo"%own_cards) and cards.slots.has("guard:multi"),"other parties intact")
 var repeat:=watch(2);var id3:=Loan.prepare(repeat,inv,cards)
 check(id3!=id2 and Loan.code(repeat)!=Loan.code(d2) and Loan.record(repeat,inv).get("location")=="company","repeat gives new unique kit/code")
 check(Loan.withdraw(repeat,inv,cards) and inv.game_kit(id3).is_empty(),"untouched shelf loan withdrawn")
 var corrupt:=watch(2)
 corrupt.campaign.loan={"id":own_cards,"game":"cards"}
 check(not Loan.withdraw(corrupt,inv,cards) and not inv.game_kit(own_cards).is_empty() and cards.slots.has("guard:kit:%s:solo"%own_cards),"foreign reference never deletes private kit")
 var legacy:Dictionary=Night.create_shift(0,88).night
 check(Loan.prepare(legacy,inv,cards).is_empty(),"legacy watch no forced issue")
 var late:=watch(1);late.finished=true
 check(Loan.prepare(late,inv,cards).is_empty(),"finished pre-loan old watch does not issue")
 var full:=Inventory.new()
 for i in 254:full.grant_game_kit("fifteen",false)
 var reserve:=watch(1)
 check(not Loan.prepare(reserve,full,CardStore.fresh()).is_empty(),"one reserved issue remains at personal capacity")
 print("NIGHT_SHIFT_COMPANY_LOAN_RULES ",passed," passed, ",failed," failed")
 if failed==0:print("NIGHT_SHIFT_COMPANY_LOAN_RULES_OK")
 quit(0 if failed==0 else 1)
