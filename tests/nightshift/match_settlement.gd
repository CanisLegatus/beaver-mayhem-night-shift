extends SceneTree
# Exercise the exact public menu rooms. Rules and native handshake are not
# substituted; fixture-held chess/Go stakes represent an accepted engine start.
const Terms=preload("res://scripts/chess/table_terms.gd")
class StakeFixture extends RefCounted:
 var held:=0
class WalletFixture extends RefCounted:
 var paid:=0
 var money:=100:
  set(value):
   paid+=1;money=value
var checks:=0
var failures:=0
func ck(value:bool,message:String)->void:
 checks+=1
 if not value:
  failures+=1
  printerr("FAIL SETTLEMENT ",message)
func _initialize()->void:_test.call_deferred()
func _frames(n:=6)->void:
 for i in n:await process_frame
func _room(game,id:String)->Node:
 game.open_activity(id)
 var deadline:=Time.get_ticks_msec()+20000
 while not is_instance_valid(game.activity) and Time.get_ticks_msec()<deadline:await process_frame
 ck(is_instance_valid(game.activity) and game.mode==id,"real menu opens "+id)
 await _frames()
 return game.activity
func _leave(game)->void:
 game._close_activity()
 await _frames()
 ck(game.mode=="menu","return to real menu")
func _test()->void:
 for result in ["win","draw","void","loss","invalid"]:
  var held=StakeFixture.new();var wallet=WalletFixture.new()
  held.held=20
  var expected:=40 if result=="win" else (20 if result in ["draw","void"] else 0)
  ck(Terms.settle_held(held,&"held",wallet,result)==expected,"payout "+result)
  ck(held.held==0 and wallet.money==100+expected,"consumed held "+result)
  var calls:int=wallet.paid
  ck(Terms.settle_held(held,&"held",wallet,"win")==0 and wallet.paid==calls,"double terminal callback "+result)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var game=main.instantiate();game.saving_allowed=false;root.add_child(game);current_scene=game
 await _frames(12)
 for id in ["chess","go"]:
  var room=await _room(game,id)
  if not is_instance_valid(room):quit(1);return
  # Models a successfully accepted 20-unit stake; no native engine launch
  # is needed to exercise finalization. Every balance branch is verified.
  for result in ["win","draw","void","loss"]:
   game.money=80
   if id=="chess":room.held_stake=20;room.pending_stake=20
   else:room.held=20;room.asked=20
   room._settle(result)
   var expected:=120 if result=="win" else (100 if result in ["draw","void"] else 80)
   ck(game.money==expected,id+" "+result)
   ck((room.held_stake==0 and room.pending_stake==0) if id=="chess" else (room.held==0 and room.asked==0),id+" cleared held & pending")
   room._settle("win")
   ck(game.money==expected,id+" idempotent terminal callback")
  await _leave(game)
 var twenty=await _room(game,"twenty_one")
 if not is_instance_valid(twenty):quit(1);return
 await create_timer(1.2).timeout
 for result in ["win","draw","void","loss"]:
  game.money=100
  twenty.phase="lobby"
  twenty.stake.value=20
  twenty.start()
  var deadline:=Time.get_ticks_msec()+5000
  while twenty.phase=="dealing" and Time.get_ticks_msec()<deadline:await process_frame
  ck(twenty.held==20 and game.money==80 and twenty.phase=="player","21 real stake debit "+result)
  twenty._settle(result)
  var expected:=120 if result=="win" else (100 if result in ["draw","void"] else 80)
  ck(twenty.held==0 and game.money==expected and twenty.result==result,"21 "+result)
  twenty._settle("win")
  ck(game.money==expected,"21 idempotent terminal callback")
  twenty._return_to_lobby()
 await _leave(game)
 var billiards=await _room(game,"billiards")
 if not is_instance_valid(billiards):quit(1);return
 for winner in [0,1]:
  game.money=100
  billiards.wager.value=20
  billiards._start()
  ck(billiards.held==20 and game.money==80 and billiards.active,"billiards real debit")
  billiards.rules.winner=winner
  billiards._finish_if_won()
  var expected:=120 if winner==0 else 80
  ck(billiards.held==0 and game.money==expected and billiards.done,"billiards terminal "+str(winner))
  billiards._finish_if_won()
  ck(game.money==expected,"billiards idempotent terminal callback")
 await _leave(game)
 game.queue_free();current_scene=null;await _frames()
 print("MATCH_SETTLEMENT ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
