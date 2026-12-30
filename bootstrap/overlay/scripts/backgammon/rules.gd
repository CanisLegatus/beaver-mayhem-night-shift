extends RefCounted
## Pure short backgammon, 0..23 points, positive player toward point 0.
const BAR := 24
const OFF := 25
const HUMAN := 1
const CPU := -1

static func fresh() -> Dictionary:
 var points: Array[int]=[]
 points.resize(24);points.fill(0)
 for pair in [[23,2],[12,5],[7,3],[5,5],[0,-2],[11,-5],[16,-3],[18,-5]]:
  points[pair[0]]=pair[1]
 return {"points":points,"bar":[0,0],"off":[0,0]}

static func side(p:int)->int:
 return 0 if p==1 else 1

static func valid(s:Variant)->bool:
 if not s is Dictionary:return false
 for field in ["points","bar","off"]:
  if not s.has(field) or not s[field] is Array:return false
 if s.points.size()!=24 or s.bar.size()!=2 or s.off.size()!=2:return false
 var totals=[0,0]
 for x in s.points:
  if not x is int or absi(x)>15:return false
  if x>0:totals[0]+=x
  elif x<0:totals[1]-=x
 for i in 2:
  if not s.bar[i] is int or not s.off[i] is int or s.bar[i]<0 or s.off[i]<0:return false
  totals[i]+=s.bar[i]+s.off[i]
 return totals==[15,15]

static func home(s:Dictionary,p:int)->bool:
 if s.bar[side(p)]>0:return false
 for j in 24:
  if s.points[j]*p>0 and (j>=6 if p>0 else j<18):return false
 return true

static func single(s:Dictionary,p:int,die:int)->Array:
 var out:Array=[]
 if die<1 or die>6:return out
 if s.bar[side(p)]>0:
  var target:=24-die if p>0 else die-1
  if s.points[target]*p>=-1:out.append([BAR,target,die])
  return out
 var bearing:=home(s,p)
 for i in 24:
  if s.points[i]*p<=0:continue
  var j:=i-p*die
  if j>=0 and j<24:
   if s.points[j]*p>=-1:out.append([i,j,die])
  elif bearing:
   var need:=i+1 if p>0 else 24-i
   var allowed:=need==die
   if die>need:
    allowed=true
    for k in 24:
     if s.points[k]*p>0 and (k>i if p>0 else k<i):
      allowed=false;break
   if allowed:out.append([i,OFF,die])
 return out

static func apply(s:Dictionary,p:int,m:Array)->Dictionary:
 var n:Dictionary=s.duplicate(true)
 var source:int=m[0];var dest:int=m[1]
 if source==BAR:n.bar[side(p)]-=1
 else:n.points[source]-=p
 if dest==OFF:n.off[side(p)]+=1
 else:
  if n.points[dest]==-p:
   n.points[dest]=0;n.bar[side(-p)]+=1
  n.points[dest]+=p
 return n

# Maximal-use search: all branches are explored, not merely first-die legality.
# Memoization avoids repeated die-order/state permutations.
static func _key(s:Dictionary,dice:Array)->String:
 var sorted:Array=dice.duplicate();sorted.sort()
 return str(s.points)+"/"+str(s.bar)+"/"+str(s.off)+"/"+str(sorted)

static func _depth(s:Dictionary,p:int,dice:Array,cache:Dictionary)->int:
 if dice.is_empty() or s.off[side(p)]==15:return 0
 var key:=_key(s,dice)
 if cache.has(key):return int(cache[key])
 var best:=0;var seen:Dictionary={}
 for d in dice:
  if seen.has(d):continue
  seen[d]=true
  var rest:Array=dice.duplicate();rest.erase(d)
  for m in single(s,p,d):
   best=maxi(best,1+_depth(apply(s,p,m),p,rest,cache))
   if best==dice.size():cache[key]=best;return best
 cache[key]=best
 return best

static func legal(s:Dictionary,p:int,dice:Array)->Array:
 if dice.is_empty() or s.off[side(p)]==15:return []
 var cache:Dictionary={};var best:=_depth(s,p,dice,cache)
 if best==0:return []
 var result:Array=[];var seen:Dictionary={}
 for d in dice:
  if seen.has(d):continue
  seen[d]=true
  var rest:Array=dice.duplicate();rest.erase(d)
  for m in single(s,p,d):
   if 1+_depth(apply(s,p,m),p,rest,cache)==best:result.append(m)
 # When only one die can be used, use the larger one if possible.
 if best==1 and dice.size()==2 and dice[0]!=dice[1]:
  var high:=maxi(dice[0],dice[1])
  var hi:Array=result.filter(func(m):return m[2]==high)
  if not hi.is_empty():return hi
 return result

static func next(s:Dictionary,p:int,dice:Array,m:Array)->Dictionary:
 if not legal(s,p,dice).has(m):return {}
 var rest:=dice.duplicate();rest.erase(m[2])
 return {"state":apply(s,p,m),"dice":rest}

static func pip(s:Dictionary,p:int)->int:
 var count:int=25*s.bar[side(p)]
 for i in 24:
  if s.points[i]*p>0:count+=absi(s.points[i])*(i+1 if p>0 else 24-i)
 return count

static func win_points(s:Dictionary,p:int)->int:
 if s.off[side(p)]!=15:return 0
 if s.off[side(-p)]>0:return 1
 if s.bar[side(-p)]>0:return 3
 for i in 24:
  if s.points[i]*p<0 and (i<6 if p>0 else i>=18):return 3
 return 2

static func _evaluate(s:Dictionary,p:int)->float:
 var score:=float(pip(s,-p)-pip(s,p))*.19+float(s.off[side(p)]-s.off[side(-p)])*2.7
 score+=float(s.bar[side(-p)]-s.bar[side(p)])*2.7
 for i in 24:
  var own:int=s.points[i]*p
  if own>=2:score+=1.35+(0.75 if (i<6 if p>0 else i>=18) else 0.0)
  if own==1:score-=1.1 if (i<12 if p>0 else i>=12) else .55
  if own<0 and own==-1:score+=.16
 return score

# Fair deterministic positional heuristic. All legal actions pass exact rules.
static func choose(s:Dictionary,p:int,dice:Array)->Array:
 var moves:=legal(s,p,dice)
 var selected:Array=[];var highest:float=-INF
 for m in moves:
  var n:=apply(s,p,m)
  var value:=_evaluate(n,p)+100000.0*float(win_points(n,p)>0)
  if value>highest:
   highest=value;selected=m
 return selected
