extends SceneTree
const P=preload("res://scripts/intellectual/logic/provider.gd")
const L=preload("res://scripts/intellectual/logic/lights_out.gd")
var total:=0
var fail:=0
func ck(ok:bool,label:String)->void:
 total+=1
 if not ok:fail+=1;printerr("FAIL ",label)
func _initialize()->void:
 for variant:String in ["code4","code5","code6","setter","setter5","setter6"]:
  var state:=P.new_game("mastermind",variant,74)
  var n:int=4 if variant in ["code4","setter"] else (5 if variant in ["code5","setter5"] else 6)
  ck(P.validate(state) and state.n==n and state.colors==n+2,"variant "+variant)
  ck(P.view(state,1).secret.is_empty() and P.view(state,0).secret.is_empty(),"hidden code "+variant)
  var guess:Array=[]
  if variant.begins_with("setter"):
   for i in n:guess.append(i%2)
  else:guess=state.secret.duplicate()
  for c in guess:
   var r:=P.apply_action(state,{"type":"peg","color":c})
   ck(r.ok and P.validate(r.state),"legal peg "+variant)
   state=r.state
  var restored:Dictionary=bytes_to_var(var_to_bytes(state))
  ck(P.validate(restored) and restored==state,"draft restore "+variant)
  state=P.apply_action(restored,{"type":"submit"}).state
  if variant.begins_with("setter"):
   ck(state.turn==1 and P.view(state,1).secret.is_empty(),"honest guesser "+variant)
   var r:=P.apply_action(state,{"type":"guess","code":guess})
   ck(r.ok and r.state.status=="lost","guesser wins correct secret "+variant)
  else:ck(state.status=="won" and state.history[0].exact==n,"exact code win "+variant)
 for n:int in [4,5,6,7]:
  for level:int in [1,2,3]:
   var variant:="%dx%d"%[n,n]
   var state:=P.new_game("lights_out",variant,74,{"difficulty":level})
   var proof:=L.solve(n,int(state.board))
   ck(state.level==level and state.n==n and P.validate(state) and proof.solvable and proof.minimum==state.optimal,"solvable variant "+variant)
   var restored:Dictionary=bytes_to_var(var_to_bytes(state))
   ck(P.validate(restored) and restored==state,"board restore "+variant)
   for cell in proof.solution:
    var r:=P.apply_action(restored,{"type":"press","cell":cell})
    ck(r.ok and P.validate(r.state),"legal press "+variant)
    restored=r.state
   ck(restored.status=="won" and restored.board==0,"all off "+variant)
 print("DAY_PUZZLE_VARIANTS ",total-fail,"/",total)
 quit(0 if fail==0 else 1)
