extends RefCounted
## Pure, serializable per-watch campaign accounting. A day advances only in
## the single physical checkout transaction after the player reports success.
const KEY:="campaign"
const SCHEMA:=1
const CALL_AFTER:=4.0
const DAY_ONE_GAME:="fifteen"
const SOLO_IDS:=[
 "klondike","freecell","spider","yukon","pyramid","tripeaks","scorpion",
 "forty_thieves","canfield","golf"
]
const MAX_WINS:=20000
const PHASES:=["awaiting","ringing","assigned","reported"]

static func day(value:int)->int:
 return clampi(value,1,2)

static func title(value:int)->String:
 return "Знакомство" if day(value)==1 else "Проверка терпения"

static func activity(value:int)->String:
 return "Пятнашки" if day(value)==1 else "Любой пасьянс"

static func create(value:int)->Dictionary:
 return {"schema":SCHEMA,"day":day(value),"phase":"awaiting","required":1,
  "wins":0,"earned":0,"credited":{}}

static func valid(value:Variant)->bool:
 if not value is Dictionary or value.get("schema")!=SCHEMA:return false
 if not value.get("day") is int or value.day not in [1,2]:return false
 if value.get("phase") not in PHASES or value.get("required")!=1:return false
 if not value.get("wins") is int or value.wins<0 or value.wins>MAX_WINS:return false
 if not value.get("earned") is int or value.earned<0 or value.earned>MAX_WINS*40:return false
 if not value.get("credited") is Dictionary or value.credited.size()!=value.wins:return false
 var earned:=0
 for token:Variant in value.credited:
  if not token is String or token.is_empty() or token.length()>256:return false
  var amount:Variant=value.credited[token]
  if not amount is int or amount not in [15,25,40]:return false
  if value.day==1 and amount!=15:return false
  earned+=amount
 return earned==value.earned and (value.phase!="reported" or value.wins>=value.required)

static func current(n:Dictionary)->Dictionary:
 var state:Variant=n.get(KEY,{})
 return state if state is Dictionary and not state.is_empty() else {}

static func active(n:Dictionary)->bool:
 return not current(n).is_empty() and not n.get("finished",true) and n.get("checkin",{}).get("phase","")=="active"

static func advance(n:Dictionary)->bool:
 var state:=current(n)
 if state.is_empty() or not active(n) or state.phase!="awaiting" or float(n.seconds)<CALL_AFTER:return false
 state.phase="ringing"
 return true

static func allows_game(n:Dictionary,game_id:String)->bool:
 var state:=current(n)
 if state.is_empty():return true # Existing non-campaign watches retain their accounting.
 return game_id==DAY_ONE_GAME if int(state.day)==1 else game_id in SOLO_IDS

static func prize(n:Dictionary,game_id:String,requested:int)->int:
 if not active(n) or not allows_game(n,game_id):return 0
 if requested<=0:return 0
 if game_id==DAY_ONE_GAME:return 15
 # Legacy FreeCell retains its actual difficulty prize; expanded solo modes
 # all enter the same canonical fifteen-dollar award used by the prior ledger.
 return requested if requested in [15,25,40] else 15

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
 return roundi(float(maxi(0,remaining))/2.0)

static func status(n:Dictionary)->Dictionary:
 var state:=current(n)
 if state.is_empty():return {}
 var d:int=state.day
 var phase:String=state.phase
 var line:=""
 if phase=="assigned":
  line="Добрый вечер. Ваша задача на сегодня — один раз собрать пятнашки. По выполнении доложить по телефону." if d==1 else "Добрый вечер. Ваша задача на сегодня — один раз разложить любой пасьянс. По выполнении доложить по телефону."
 elif phase=="reported":line="Доклад принят. Продолжайте смену."
 return {"day":d,"title":title(d),"activity":activity(d),"required":int(state.required),
  "wins":int(state.wins),"earned":int(state.earned),"phase":phase,"active":active(n),
  "due_report":report_ready(n),"mission_passed":passed(n),"subtitle":line,
  "subtitle_id":("%s:%s"%[d,phase]) if not line.is_empty() else ""}
