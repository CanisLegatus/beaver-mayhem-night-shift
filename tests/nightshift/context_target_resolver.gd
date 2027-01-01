extends SceneTree
const Pick=preload("res://scripts/systems/context_target_resolver.gd")
var checks:=0
var failures:=0
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL CONTEXT TARGET ",label)
func angular(rows:Dictionary,eligible:Callable=Callable(),special:Callable=Callable())->String:
 return Pick.choose(rows,Vector3.ZERO,Vector3.FORWARD,Pick.Ranking.ANGULAR_ERROR,0.,.05,INF,INF,eligible,special)
func depth(rows:Dictionary,blocker:float=2.)->String:
 return Pick.choose(rows,Vector3.ZERO,Vector3.FORWARD,Pick.Ranking.NEAREST_DEPTH,.1,0.,1.75,blocker+.1)
func _initialize()->void:
 ck(angular({"one":[Vector3(.1,0.,-1.),.2],"two":[Vector3(.05,0.,-1.6),.2]})=="two","angular error independent of depth")
 ck(angular({"first":[Vector3(.1,0.,-2.),.2],"second":[Vector3(.1,0.,-.5),.2]})=="first","equal score preserves authored insertion order")
 ck(angular({"behind":[Vector3(0.,0.,1.),.2],"near":[Vector3(0.,0.,-.049),.2]})=="","discard behind and camera cutoff")
 ck(angular({"edge":[Vector3(.2,0.,-1.),.2]})=="","angular tolerance is strict")
 ck(angular({"door":[Vector3(2.,0.,-1.),.1]},Callable(),func(_key):return .5)=="door","alternate physical door plane can win")
 ck(angular({"door":[Vector3(2.,0.,-1.),.1]},func(_key,_point):return false,func(_key):return .5)=="","alternate leaf cannot bypass reach")
 ck(angular({"behind":[Vector3(2.,0.,1.),.1]},Callable(),func(_key):return 0.)=="","alternate leaf cannot bypass forward projection")
 ck(depth({"far":{"anchor":Vector3(0.,0.,-1.5)},"near":{"anchor":Vector3(.09,0.,-.5)}})=="near","switch selection nearest depth, not angular error")
 ck(depth({"wall":{"anchor":Vector3(0.,0.,-1.3)}} ,1.)=="","switch behind next wall excluded")
 ck(depth({"switch":{"anchor":Vector3(.09,0.,-1.04)}} ,1.)=="switch","existing tolerance for shallow wall inset")
 ck(depth({"outside":{"anchor":Vector3(.1,0.,-1.)}})=="","switch edge strict")
 ck(depth({"on_limit":{"anchor":Vector3(0.,0.,-1.75)}})=="on_limit","reach limit inclusive")
 ck(depth({"out_of_reach":{"anchor":Vector3(0.,0.,-1.751)}})=="","switch reach limit")
 print("CONTEXT_TARGET_RESOLVER ",checks-failures,"/",checks)
 quit(int(failures>0))
