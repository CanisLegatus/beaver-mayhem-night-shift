extends RefCounted
## Pure, reusable, bounded dialogue graph. No phone, radio, NPC, clock, scene
## or money dependency. Hosts own delivery, reach, audio and consequences.
const MAX_NODES:=64
const MAX_CHOICES:=6
const VERSION:=1
static func _string(v:Variant,limit:int,empty:=false)->bool:return v is String and v.length()<=limit and (empty or not v.is_empty())
static func _id(v:Variant)->bool:return _string(v,80) and not String(v).contains("\n")
static func _edges(node:Dictionary)->Array:
 var out:=[]
 if node.get("choices",[]) is Array and not node.choices.is_empty():
  for c:Dictionary in node.choices:
   if not c.next.is_empty():out.append(c.next)
 elif not str(node.get("next","")).is_empty():out.append(node.next)
 return out
static func _visit(nodes:Dictionary,id:String,visiting:Dictionary,visited:Dictionary)->bool:
 if visiting.has(id):return false
 if visited.has(id):return true
 visiting[id]=true
 for to:String in _edges(nodes[id]):
  if not nodes.has(to) or not _visit(nodes,to,visiting,visited):return false
 visiting.erase(id);visited[id]=true;return true
static func compile(raw:Variant,default_speaker:String="")->Dictionary:
 if not raw is Dictionary or not _id(raw.get("start")) or not raw.get("nodes") is Dictionary or raw.nodes.is_empty() or raw.nodes.size()>MAX_NODES:return {}
 for key:Variant in raw:
  if key not in ["start","nodes"]:return {}
 var nodes:Dictionary={};var choice_ids:Dictionary={}
 for key:Variant in raw.nodes:
  var source:Variant=raw.nodes[key]
  if not _id(key) or not source is Dictionary or not _string(source.get("text"),2048):return {}
  for field:Variant in source:
   if field not in ["speaker","text","choices","next","duration","end"]:return {}
  var speaker:Variant=source.get("speaker",default_speaker)
  if not _string(speaker,128,true):return {}
  var duration:Variant=source.get("duration",0.)
  if not (duration is int or duration is float) or not is_finite(float(duration)) or (duration!=0. and (duration<1. or duration>60.)):return {}
  var choices:Variant=source.get("choices",[]);var next:Variant=source.get("next","")
  if not choices is Array or choices.size()>MAX_CHOICES or not _string(next,80,true) or (not choices.is_empty() and not next.is_empty()):return {}
  var ending:Variant=source.get("end","")
  if ending not in ["","remote"] or (ending=="remote" and (not choices.is_empty() or not next.is_empty())):return {}
  var compiled_choices:Array=[]
  for c:Variant in choices:
   if not c is Dictionary or not _id(c.get("id")) or choice_ids.has(c.id) or not _string(c.get("text"),360) or not _string(c.get("next",""),80,true):return {}
   for field:Variant in c:
    if field not in ["id","text","next"]:return {}
   choice_ids[c.id]=true
   compiled_choices.append({"id":c.id,"text":c.text,"next":c.get("next","")})
  nodes[key]={"speaker":speaker,"text":source.text,"choices":compiled_choices,"next":next,"duration":float(duration)}
  if ending=="remote":nodes[key].end="remote"
 if not nodes.has(raw.start):return {}
 var visited:Dictionary={}
 # Reject cycles and unreachable typos at authoring time. Paths may merge.
 if not _visit(nodes,raw.start,{},visited) or visited.size()!=nodes.size():return {}
 return {"start":raw.start,"nodes":nodes}
static func valid(graph:Variant)->bool:
 if not graph is Dictionary:return false
 var checked:=compile(graph)
 return not checked.is_empty() and checked==graph
static func create(graph:Dictionary)->Dictionary:
 return {"version":VERSION,"node":str(graph.start),"serial":0,"history":[],"finished":false,"aborted":"","selected_text":"","presented":-1}
static func view(graph:Dictionary,state:Dictionary)->Dictionary:
 if graph.is_empty() or state.is_empty() or not graph.nodes.has(state.node):return {}
 var node:Dictionary=graph.nodes[state.node];var done:bool=state.finished
 var choices:Array=[]
 if not done:
  for c:Dictionary in node.choices:choices.append({"id":c.id,"text":c.text})
 return {"node":state.node,"serial":state.serial,"speaker":node.speaker,"text":node.text,"choices":choices,"can_advance":not done and choices.is_empty(),"finished":done,"selected_text":state.selected_text,"duration":node.duration,"presented":state.presented==state.serial,"end":node.get("end","")}
static func _move(graph:Dictionary,state:Dictionary,node_id:String,choice_id:String)->bool:
 if state.finished or state.node!=node_id or not graph.nodes.has(node_id) or state.history.size()>=MAX_NODES:return false
 var node:Dictionary=graph.nodes[node_id];var next:String="";var words:String=""
 if choice_id.is_empty():
  if not node.choices.is_empty():return false
  next=node.next
 else:
  var found:=false
  for choice:Dictionary in node.choices:
   if choice.id==choice_id:next=choice.next;words=choice.text;found=true;break
  if not found:return false
 state.history.append({"node":node_id,"choice":choice_id,"next":next})
 state.serial+=1;state.selected_text=words
 if next.is_empty():state.finished=true
 else:state.node=next
 return true
static func choose(graph:Dictionary,state:Dictionary,node_id:String,choice_id:String)->bool:
 return not choice_id.is_empty() and _move(graph,state,node_id,choice_id)
static func advance(graph:Dictionary,state:Dictionary,node_id:String)->bool:return _move(graph,state,node_id,"")
static func abort(state:Dictionary,reason:String)->bool:
 if state.finished or reason.is_empty() or reason.length()>64:return false
 state.finished=true;state.aborted=reason;return true
static func has_choice(graph:Dictionary,id:String)->bool:
 for node:Dictionary in graph.get("nodes",{}).values():
  for choice:Dictionary in node.choices:
   if choice.id==id:return true
 return false
static func selected(state:Dictionary,id:String)->bool:
 for entry:Dictionary in state.get("history",[]):
  if entry.choice==id:return true
 return false
static func claim_line(state:Dictionary,node_id:String,serial:int)->bool:
 if state.finished or state.node!=node_id or state.serial!=serial or state.presented==serial:return false
 state.presented=serial;return true
static func valid_state(graph:Dictionary,state:Variant)->bool:
 if not state is Dictionary or state.get("version")!=VERSION or not state.get("history") is Array or state.history.size()>MAX_NODES or not state.get("serial") is int or state.serial!=state.history.size():return false
 if not state.get("finished") is bool or not _string(state.get("aborted"),64,true) or not _string(state.get("selected_text"),360,true):return false
 if not state.get("presented") is int or state.presented< -1 or state.presented>state.serial:return false
 var expected:=create(graph)
 for entry:Variant in state.history:
  if not entry is Dictionary or not _id(entry.get("node")) or not _string(entry.get("choice"),80,true) or not _string(entry.get("next"),80,true):return false
  if not _move(graph,expected,entry.node,entry.choice) or expected.history.back()!=entry:return false
 if not state.aborted.is_empty() and not abort(expected,state.aborted):return false
 return expected.node==state.get("node") and expected.serial==state.serial and expected.finished==state.finished and expected.selected_text==state.selected_text
