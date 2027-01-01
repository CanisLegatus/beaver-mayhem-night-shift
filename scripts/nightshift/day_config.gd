extends RefCounted
## Single authoring entry point. Register contiguous day IDs here; last day
## repeats until another is authored. No test story is shipped as a real day.
const Item=preload("res://scripts/systems/physical_item.gd")
const Cards=preload("res://scripts/cards/shared/registry.gd")
const SOLO_IDS:=["klondike","freecell","spider","yukon","pyramid","tripeaks","scorpion","forty_thieves","canfield","golf"]
# Immutable v0.4.x compatibility rules: pre-spec saves must not inherit
# future authored changes. New days can borrow/personalize the current DAYS.
const V1_MISSION_DEFAULT:={"required":1,"call_after":4.0,"failure_fraction":0.5,"report":"Доклад принят. Продолжайте смену.","reward_unpriced_win":false}
const V1_DAYS:={
 1:{"title":"Знакомство","mission":{"activity":"Пятнашки","games":["fifteen"],"loan":"fifteen","rewards":[15],"default_reward":15,"brief":"Добрый вечер. Ваша задача на сегодня — один раз собрать пятнашки. По выполнении доложить по телефону."}},
 2:{"title":"Проверка терпения","mission":{"activity":"Любой пасьянс","games":SOLO_IDS,"loan":"cards","rewards":[15,25,40],"default_reward":15,"brief":"Добрый вечер. Ваша задача на сегодня — один раз разложить любой пасьянс. По выполнении доложить по телефону."}}
}
const DEFAULT:={"mission":V1_MISSION_DEFAULT,"calls":[],"radio":[],"enemies":{},"weather":{"mode":"random"}}
const DAYS:={1:V1_DAYS[1],2:V1_DAYS[2]}
static func merge(base:Dictionary,patch:Dictionary)->Dictionary:
 var result:=base.duplicate(true)
 for key:Variant in patch:
  var value:Variant=patch[key]
  if value is Dictionary and result.get(key) is Dictionary:result[key]=merge(result[key],value)
  else:result[key]=value.duplicate(true) if value is Dictionary or value is Array else value
 return result
static func last_day()->int:
 var last:=1
 while DAYS.has(last+1):last+=1
 return last
static func day(value:int)->int:return clampi(value,1,last_day())
static func for_day(value:int)->Dictionary:
 var id:=day(value)
 var result:=merge(DEFAULT,DAYS[id]);result.day=id;result.mission=mission(id)
 return result
# A new chapter can borrow only the last mission, not accidentally replay
# its authored calls/weather/enemies. A lower day index is required.
static func mission_for(registry:Dictionary,id:int)->Dictionary:
 var config:Variant=registry.get(id)
 if not config is Dictionary or not config.get("title") is String:return {}
 var base:Dictionary=DEFAULT.mission.duplicate(true)
 if config.has("mission_from"):
  var source:Variant=config.mission_from
  if not source is int or source<1 or source>=id or not registry.has(source):return {}
  base=mission_for(registry,source)
  if base.is_empty():return {}
 if not config.get("mission",{}) is Dictionary:return {}
 var result:=merge(base,config.get("mission",{}));result.title=config.title
 return result
static func mission(value:int)->Dictionary:
 return mission_for(DAYS,day(value))
static func legacy_mission(value:int)->Dictionary:
 if not V1_DAYS.has(value):return {}
 var config:Dictionary=V1_DAYS[value]
 var result:=merge(V1_MISSION_DEFAULT,config.mission);result.title=config.title
 return result
static func valid_mission(m:Variant)->bool:
 if not m is Dictionary:return false
 for key:String in ["title","activity","loan","brief","report"]:
  if not m.get(key) is String or m[key].is_empty() or m[key].length()>2048:return false
 if not m.get("games") is Array or m.games.is_empty() or m.games.size()>64:return false
 var kit:String=Item.COMPANY_CASES.get(m.loan,"")
 if kit.is_empty() or not m.get("reward_unpriced_win",false) is bool:return false
 for g:Variant in m.games:
  if not g is String or g.is_empty() or g.length()>64:return false
  if kit=="puzzle" and g!=m.loan:return false
  if kit=="deck" and (not Cards.PATHS.has(g) or (not g in SOLO_IDS and not m.get("reward_unpriced_win",false))):return false
 if not m.get("required") is int or m.required<1 or m.required>100:return false
 if not m.get("rewards") is Array or m.rewards.is_empty() or m.rewards.size()>16:return false
 for r:Variant in m.rewards:
  if not r is int or r<1 or r>10000:return false
 if not m.get("default_reward") is int or not m.default_reward in m.rewards:return false
 if not m.get("call_after") is float and not m.get("call_after") is int:return false
 if not is_finite(float(m.call_after)) or m.call_after<0 or m.call_after>600:return false
 if not m.get("failure_fraction") is float and not m.get("failure_fraction") is int:return false
 return is_finite(float(m.failure_fraction)) and m.failure_fraction>=0. and m.failure_fraction<=1.
