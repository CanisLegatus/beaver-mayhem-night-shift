extends RefCounted
## One company-issued physical kit belongs to one watch, not to the player's
## permanent collection. Its record and any laid-out card party carry the
## exact same kit ID through save/restore; cleanup never searches by game name.
const Item=preload("res://scripts/systems/physical_item.gd")
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const KEY:="loan"

static func game_for(n:Dictionary)->String:
 var state:=Campaign.current(n)
 if state.is_empty():return ""
 return str(Campaign.mission(n).loan)

static func loan_id(n:Dictionary)->String:
 var state:=Campaign.current(n)
 var entry:Variant=state.get(KEY,{})
 if not entry is Dictionary:return ""
 var value:Variant=entry.get("id","")
 return String(value) if value is String and value.length()<=80 else ""

static func record(n:Dictionary,inventory)->Dictionary:
 var id:=loan_id(n)
 if id.is_empty() or inventory==null or not inventory.has_method("game_kit"):return {}
 var kit:Variant=inventory.game_kit(id)
 if not kit is Dictionary or kit.is_empty() or not Item.is_loan(kit):return {}
 if String(kit.get("game",""))!=game_for(n):return {}
 return kit

static func prepare(n:Dictionary,inventory,card_games:Dictionary)->String:
 var mission:=Campaign.current(n)
 var game:=game_for(n)
 if mission.is_empty() or game.is_empty() or inventory==null or not inventory.has_method("grant_game_kit"):return ""
 var existing:=record(n,inventory)
 if not existing.is_empty():
  _ensure_safe(n)
  return loan_id(n)
 # A pre-loan finished legacy campaign can finish with its original receipt.
 # Never magically issue a second object after the terminal already closed.
 if n.get("finished",false):return ""
 var previous:=loan_id(n)
 if not previous.is_empty():
  var prior:Variant=inventory.game_kit(previous)
  # A malformed/foreign reference is not permission to erase a personal kit.
  if prior is Dictionary and prior.is_empty():_erase_card_slots(card_games,previous)
 # Repair only a missing loan reference from old saves; ordinary restore
 # preserves the canonical record and does not change item location/state.
 var id:String=inventory.grant_game_kit(game,true,"company")
 if id.is_empty():return ""
 # An authored variant applies only to the company-issued instance.
 var variant:=String(Campaign.mission(n).get("variant",""))
 if not variant.is_empty():
  var r:Dictionary=inventory.game_kit(id)
  r.initial_variant=variant;r.locked_variant=variant
 mission[KEY]={"id":id,"game":game}
 _ensure_safe(n)
 return id

static func taken(n:Dictionary,inventory)->bool:
 var kit:=record(n,inventory)
 return not kit.is_empty() and String(kit.get("location",""))!="company"

static func pickup(n:Dictionary,inventory)->bool:
 if n.get("finished",true) or not opened(n):return false
 var kit:=record(n,inventory)
 if kit.is_empty() or String(kit.get("location",""))!="company":return false
 return bool(inventory.take_game_kit(loan_id(n)))

static func withdraw(n:Dictionary,inventory,card_games:Dictionary)->bool:
 var id:=loan_id(n)
 if id.is_empty() or inventory==null or not inventory.has_method("game_kit"):return false
 var raw:Variant=inventory.game_kit(id)
 # Only the actual temporary record may be revoked. A missing loan allows
 # cleaning its orphaned session namespace, never another matching game.
 if raw is Dictionary and raw.is_empty():
  _erase_card_slots(card_games,id)
  return true
 if record(n,inventory).is_empty():return false
 if not bool(inventory.revoke_game_kit(id)):return false
 _erase_card_slots(card_games,id)
 return true

static func _erase_card_slots(card_games:Dictionary,id:String)->void:
 var slots:Variant=card_games.get("slots",{})
 if not slots is Dictionary:return
 # No broad guard:solo, guard:multi, reading or statistics deletion.
 for kind:String in Item.GUARD_TABLES:slots.erase(Item.guard_slot(kind,id))

static func _ensure_safe(n:Dictionary)->void:
 var state:=Campaign.current(n)
 var entry:Dictionary=state.get(KEY,{})
 if entry.is_empty():return
 var raw:Variant=entry.get("code","")
 if not raw is String or raw.length()!=4 or not raw.is_valid_int():
  entry.code="%04d"%(1000+posmod(hash([n.get("seed",0),entry.id,"issue-safe-v1"]),9000))
  entry.unlocked=false;entry.open=false
 entry.unlocked=bool(entry.get("unlocked",false))
 entry.open=entry.unlocked and bool(entry.get("open",false))

static func code(n:Dictionary)->String:
 return str(Campaign.current(n).get(KEY,{}).get("code",""))

static func unlocked(n:Dictionary)->bool:
 return bool(Campaign.current(n).get(KEY,{}).get("unlocked",false))

static func opened(n:Dictionary)->bool:
 return unlocked(n) and bool(Campaign.current(n).get(KEY,{}).get("open",false))

static func briefed(n:Dictionary)->bool:
 return Campaign.active(n) and Campaign.current(n).get("phase","") in ["assigned","reported"]

static func unlock(n:Dictionary,entered:String)->bool:
 if not briefed(n) or code(n).is_empty() or entered!=code(n):return false
 var state:=Campaign.current(n)
 state[KEY].unlocked=true;state[KEY].open=true
 return true

static func toggle(n:Dictionary)->bool:
 if not briefed(n) or not unlocked(n):return false
 Campaign.current(n)[KEY].open=not opened(n)
 return true
