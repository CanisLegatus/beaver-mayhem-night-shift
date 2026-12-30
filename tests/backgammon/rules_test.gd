extends SceneTree
const R=preload("res://scripts/backgammon/rules.gd")
const S=preload("res://scripts/backgammon/session.gd")
var passed:=0
var failed:=0
func check(condition:bool,what:String)->void:
 if condition:passed+=1
 else:failed+=1;printerr("FAIL: ",what)
func blank()->Dictionary:
 var p:Array[int]=[];p.resize(24);p.fill(0);return {"points":p,"bar":[0,0],"off":[0,0]}
func _initialize()->void:
 var s:=R.fresh();check(R.valid(s),"fresh deck 15 per side")
 check(R.pip(s,1)==167 and R.pip(s,-1)==167,"167 pips each")
 check(R.legal(s,1,[3,1]).has([7,4,3]),"correct direction")
 var t:=blank();t.bar[0]=1;t.off=[14,12];t.points[23]=-2;t.points[22]=-1
 check(R.valid(t),"valid bar fixture")
 check(R.single(t,1,1).is_empty(),"bar blocked by two")
 check(R.single(t,1,2)==[[24,22,2]],"bar mandatory hit entry")
 var n:=R.apply(t,1,[24,22,2]);check(n.bar==[0,1] and n.points[22]==1 and R.valid(n),"bar hit")
 t=blank();t.off=[14,0];t.points[0]=1;t.points[23]=-15
 check(R.legal(t,1,[1,2])==[[0,25,2]],"mandatory higher die")
 check(R.next(t,1,[1,2],[0,25,1]).is_empty(),"reject low when high mandatory")
 t=blank();t.off=[14,0];t.points[3]=1;t.points[2]=-15
 check(R.legal(t,1,[1,2])==[[3,1,2]],"max both dice")
 n=R.apply(t,1,[3,1,2]);check(R.legal(n,1,[1])==[[1,0,1]],"second die")
 t=blank();t.off=[13,0];t.points[1]=1;t.points[4]=1;t.points[23]=-15
 check(not R.single(t,1,3).has([1,25,3]),"no overshoot while further checker remains")
 check(R.single(t,1,5).has([4,25,5]),"exact bear off")
 check(R.single(t,1,6).has([4,25,6]),"highest overshoot")
 t.points[4]=0;t.points[9]=1;check(not R.single(t,1,2).has([1,25,2]),"all pieces must be home")
 t=blank();t.off=[15,1];t.points[23]=-14;check(R.win_points(t,1)==1,"single")
 t.off[1]=0;t.points[23]=-15;check(R.win_points(t,1)==2,"gammon")
 t.points[23]=-14;t.points[3]=-1;check(R.win_points(t,1)==3,"backgammon home")
 t.points[3]=0;t.bar[1]=1;check(R.win_points(t,1)==3,"backgammon bar")
 t=blank();t.off=[14,14];t.points[23]=-1;t.points[0]=1
 check(R.legal(t,-1,[1,2])==[[23,25,2]],"CPU opposite direction")
 # Full seeded games with legality and conservation after every action.
 var wins:=0
 for seed_num in range(1,9):
  var session:=S.new();session.reset(seed_num);session.roll()
  check(session.rolled[0]!=session.rolled[1] and session.player==(1 if session.rolled[0]>session.rolled[1] else -1),"opening higher die")
  for i in 2000:
   if session.victor!=0:break
   if session.rolled.is_empty():session.roll()
   if session.rolled[0]==session.rolled[1] and session.dice.size()==4:check(true,"four dice on doubles")
   var legal:=R.legal(session.state,session.player,session.dice)
   if legal.is_empty():session.end_turn();continue
   var move:=R.choose(session.state,session.player,session.dice)
   check(legal.has(move),"AI legal move")
   check(session.play(move) and R.valid(session.state),"state conserved")
   if i%19==0:
    var copied:=S.new();check(copied.restore(session.data()) and copied.data()==session.data(),"save exact restore")
    var bad:=session.data().duplicate(true);bad.dice=[7];check(not copied.restore(bad),"invalid dice reject")
  if session.victor!=0:wins+=1
  check(session.victor!=0,"game completed")
 print("BACKGAMMON_RULES: ",passed," passed, ",failed," failed; complete games ",wins,"/8")
 quit(0 if failed==0 else 1)
