extends RefCounted
## Pure, serializable per-watch campaign accounting. A day advances only in
## the single physical checkout transaction after the player reports success.
const Config=preload("res://scripts/nightshift/day_config.gd")
const KEY:="campaign"
const SCHEMA:=1
const CALL_AFTER:=4.0
const DAY_ONE_GAME:="fifteen"
const SOLO_IDS=Config.SOLO_IDS
const MAX_WINS:=20000
const PHASES:=["awaiting","ringing","assigned","reported"]

static func day(value:int)->int:
 return Config.day(value)

static func title(value:int)->String:
 return str(Config.mission(value).title)

static func activity(value:int)->String:
 return str(Config.mission(value).activity)

static func create(value:int)->Dictionary:
 var spec:=Config.mission(value)
 return {"schema":SCHEMA,"day":day(value),"phase":"awaiting","required":int(spec.required),"spec":spec,
  "wins":0,"earned":0,"credited":{}}

static func valid(value:Variant)->bool:
 if not value is Dictionary or value.get("schema")!=SCHEMA:return false
 if not value.get("day") is int or day(value.day)!=value.day:return false
 var spec:Variant=value.spec if value.has("spec") else Config.legacy_mission(value.day)
 if not Config.valid_mission(spec):return false
 if value.get("phase") not in PHASES or value.get("required")!=spec.required:return false
 if not value.get("wins") is int or value.wins<0 or value.wins>MAX_WINS:return false
 if not value.get("earned") is int or value.earned<0 or value.earned>MAX_WINS*10000:return false
 if not value.get("credited") is Dictionary or value.credited.size()!=value.wins:return false
 var earned:=0
 for token:Variant in value.credited:
  if not token is String or token.is_empty() or token.length()>256:return false
  var amount:Variant=value.credited[token]
  if not amount is int or not amount in spec.rewards:return false
  earned+=amount
 return earned==value.earned and (value.phase!="reported" or value.wins>=value.required)

static func current(n:Dictionary)->Dictionary:
 var state:Variant=n.get(KEY,{})
 return state if state is Dictionary and not state.is_empty() else {}

static func mission(n:Dictionary)->Dictionary:
 var state:=current(n)
 if state.has("spec"):return state.spec
 return Config.legacy_mission(int(state.get("day",1)))

static func upgrade(n:Dictionary)->void:
 var state:=current(n)
 if not state.is_empty() and not state.has("spec") and valid(state):state.spec=Config.legacy_mission(int(state.day))

static func active(n:Dictionary)->bool:
 return not current(n).is_empty() and not n.get("finished",true) and n.get("checkin",{}).get("phase","")=="active"

static func advance(n:Dictionary)->bool:
 var state:=current(n)
 if state.is_empty() or not active(n) or state.phase!="awaiting" or float(n.seconds)<float(mission(n).call_after):return false
 state.phase="ringing"
 return true

static func allows_game(n:Dictionary,game_id:String)->bool:
 var state:=current(n)
 if state.is_empty():return true # Existing non-campaign watches retain their accounting.
 return game_id in mission(n).games

static func prize(n:Dictionary,game_id:String,requested:int)->int:
 if not active(n) or not allows_game(n,game_id):return 0
 var spec:=mission(n)
 if requested<0 or (requested==0 and not spec.get("reward_unpriced_win",false)):return 0
 return requested if requested in spec.rewards else int(spec.default_reward)

static func record_win(n:Dictionary,game_id:String,token:String,requested:int)->int:
 var state:=current(n)
 if state.is_empty() or token.is_empty() or token.length()>256:return 0
 if state.credited.has(token) or state.wins>=MAX_WINS:return 0
 var amount:=prize(n,game_id,requested)
 if amount<=0:return 0
 state.credited[token]=amount
 state.wins+=1
 state.earned+=amount
 return amount

static func answer(n:Dictionary)->bool:
 # Check the wall clock too, in case the phone is reached on the exact frame.
 advance(n)
 var state:=current(n)
 if state.is_empty() or not active(n) or state.phase!="ringing":return false
 state.phase="assigned"
 return true

static func report_ready(n:Dictionary)->bool:
 var state:=current(n)
 return not state.is_empty() and active(n) and state.phase=="assigned" and state.wins>=state.required

static func report(n:Dictionary)->bool:
 if not report_ready(n):return false
 current(n).phase="reported"
 return true

static func passed(n:Dictionary)->bool:
 var state:=current(n)
 return not state.is_empty() and state.phase=="reported" and state.wins>=state.required

static func next_day(n:Dictionary,previous:int)->int:
 var state:=current(n)
 if state.is_empty():return day(previous)
 return day(int(state.day)+1) if passed(n) else day(int(state.day))

static func penalty(n:Dictionary,remaining:int)->int:
 # This is an extra 50% of the earnings remaining after the ordinary sack
 # penalty, not a claw-back from the player's pre-existing savings.
 if current(n).is_empty() or not n.get("finished",false) or passed(n):return 0
 return roundi(float(maxi(0,remaining))*float(mission(n).failure_fraction))

static func status(n:Dictionary)->Dictionary:
 var state:=current(n)
 if state.is_empty():return {}
 var d:int=state.day
 var phase:String=state.phase
 var line:=""
 if phase=="assigned":
  line=str(mission(n).brief)
 elif phase=="reported":line=str(mission(n).report)
 return {"day":d,"title":mission(n).title,"activity":mission(n).activity,"required":int(state.required),
  "wins":int(state.wins),"earned":int(state.earned),"phase":phase,"active":active(n),
  "due_report":report_ready(n),"mission_passed":passed(n),"subtitle":line,
  "subtitle_id":("%s:%s"%[d,phase]) if not line.is_empty() else ""}
