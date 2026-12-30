extends RefCounted
const R=preload("res://scripts/backgammon/rules.gd")
var state:Dictionary
var player:=1
var dice:Array=[]
var rolled:Array=[]
var opening:=true
var victor:=0
var result_points:=0
var seed_value:int
var rng:=RandomNumberGenerator.new()
var turn_no:=0

func reset(seed_int:int)->void:
 seed_value=seed_int;rng.seed=seed_int
 state=R.fresh();player=1;dice=[];rolled=[];opening=true;victor=0;result_points=0;turn_no=0

func roll()->void:
 if victor!=0 or not dice.is_empty() or not rolled.is_empty():return
 var a:=rng.randi_range(1,6);var b:=rng.randi_range(1,6)
 if opening:
  while a==b:a=rng.randi_range(1,6);b=rng.randi_range(1,6)
  player=1 if a>b else -1
  opening=false
 rolled=[a,b];dice=[a,b,a,b] if a==b else [a,b]
 turn_no+=1

func play(m:Array)->bool:
 if victor!=0:return false
 var n:=R.next(state,player,dice,m)
 if n.is_empty():return false
 state=n.state;dice=n.dice
 if state.off[R.side(player)]==15:
  victor=player;result_points=R.win_points(state,player);dice=[]
 return true

func end_turn()->void:
 if victor==0 and not opening and not rolled.is_empty() and R.legal(state,player,dice).is_empty():
  player=-player;dice=[];rolled=[]

func data()->Dictionary:
 return {"schema":1,"state":state,"player":player,"dice":dice,"rolled":rolled,"opening":opening,"victor":victor,"result_points":result_points,"seed":seed_value,"rng_state":rng.state,"turn_no":turn_no}

func restore(raw:Variant)->bool:
 if not raw is Dictionary or raw.get("schema")!=1 or not R.valid(raw.get("state")):return false
 for k in ["player","victor","result_points","seed","rng_state","turn_no"]:
  if not raw.get(k) is int:return false
 if raw.player not in [-1,1] or raw.victor not in [-1,0,1] or raw.turn_no<0 or not raw.get("opening") is bool:return false
 for k in ["dice","rolled"]:
  if not raw.get(k) is Array:return false
  for die in raw[k]:
   if not die is int or die<1 or die>6:return false
 if raw.dice.size()>4 or raw.rolled.size() not in [0,2]:return false
 var bag:Array=raw.rolled.duplicate()
 if bag.size()==2 and bag[0]==bag[1]:bag.append_array(raw.rolled)
 for die in raw.dice:
  if not bag.has(die):return false
  bag.erase(die)
 if raw.opening and (not raw.rolled.is_empty() or raw.turn_no!=0):return false
 var expected:=R.win_points(raw.state,raw.victor) if raw.victor!=0 else 0
 if raw.result_points!=expected or (raw.victor!=0 and expected==0):return false
 if raw.victor==0 and (raw.state.off[0]==15 or raw.state.off[1]==15):return false
 seed_value=raw.seed;rng.seed=seed_value;rng.state=raw.rng_state
 state=raw.state.duplicate(true);player=raw.player;dice=raw.dice.duplicate();rolled=raw.rolled.duplicate();opening=raw.opening;victor=raw.victor;result_points=raw.result_points;turn_no=raw.turn_no
 return true
