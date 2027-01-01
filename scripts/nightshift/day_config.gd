extends RefCounted
## Single authoring entry point. Register contiguous day IDs here; last day
## repeats until another is authored. No test story is shipped as a real day.
const Item=preload("res://scripts/systems/physical_item.gd")
const Cards=preload("res://scripts/cards/shared/registry.gd")
const Intellectual=preload("res://scripts/intellectual/shared/registry.gd")
const Clock=preload("res://scripts/jobs/guard_shift_policy.gd")
const SOLO_IDS:=["klondike","freecell","spider","yukon","pyramid","tripeaks","scorpion","forty_thieves","canfield","golf"]
# Immutable v0.4.x compatibility rules: pre-spec saves must not inherit
# future authored changes. New days can borrow/personalize the current DAYS.
const V1_MISSION_DEFAULT:={"required":1,"call_after":4.0,"failure_fraction":0.5,"report":"Доклад принят. Продолжайте смену.","reward_unpriced_win":false}
const V1_DAYS:={
 1:{"title":"Знакомство","mission":{"activity":"Пятнашки","games":["fifteen"],"loan":"fifteen","rewards":[15],"default_reward":15,"brief":"Добрый вечер. Ваша задача на сегодня — один раз собрать пятнашки. По выполнении доложить по телефону."}},
 2:{"title":"Проверка терпения","mission":{"activity":"Любой пасьянс","games":SOLO_IDS,"loan":"cards","rewards":[15,25,40],"default_reward":15,"brief":"Добрый вечер. Ваша задача на сегодня — один раз разложить любой пасьянс. По выполнении доложить по телефону."}}
}
const DEFAULT:={"duration_minutes":Clock.DEFAULT_MINUTES,"mission":V1_MISSION_DEFAULT,"calls":[],"radio":[],"enemies":{},"weather":{"mode":"random"}}
const DAYS:={
 1:V1_DAYS[1],
 2:{"title":"Проверка логики","mission":{"activity":"Mastermind","games":["mastermind"],"loan":"mastermind","variant":"code4","rewards":[15],"default_reward":15,"reward_unpriced_win":true,"brief":"Добрый вечер. Ваша задача — один раз раскрыть код в Mastermind: четыре позиции, шесть цветов, десять попыток. По выполнении доложить по телефону."}},
 3:{"title":"Контрольная связь",
  "mission":{"activity":"Lights Out","games":["lights_out"],"loan":"lights_out","variant":"4x4","rewards":[15],"default_reward":15,"reward_unpriced_win":true,"brief":"Добрый вечер. Сегодня контрольное упражнение Lights Out. Погасите все шестнадцать ламп на приборе один раз. По выполнении доложите. Записи о посторонних ведите отдельно от результатов упражнения."},
  "calls":[
   {"id":"palych_hello", "time":"21:30", "caller":"Палыч", "expires_after":65.,
    "dialogue":{"start":"hello","nodes":{
     "hello":{"text":"Алло, сменщик? Палыч это. Записки мои видел? Дай думаю хоть голосом поздороваюсь. Как обживаешься?","choices":[
      {"id":"doing_fine","text":"Потихоньку. Разбираюсь.","next":"warm"},
      {"id":"ask_cards","text":"А зачем здесь эти игры?","next":"cards"}]},
     "warm":{"text":"Вот и правильно. Чай завари, Жучку почеши. Не обязательно всю ночь изображать памятник трудолюбию.","next":"bye"},
     "cards":{"text":"А кто их знает, этих из конторы. Раньше велели только мешки считать. Теперь внимание измеряют. В чём измеряют, не сказали.","next":"bye"},
     "bye":{"text":"Ладно, до связи. Если что странное увидишь, запиши время. Всего доброго, коллега.","end":"remote","duration":6.2}
    }}},
   {"id":"palych_warning", "time":"02:00", "caller":"Палыч", "until":"02:30",
    "dialogue":{"start":"warning","nodes":{
     "warning":{"text":"Сменщик, не спишь? Мне тут велели ничего не передавать. Но ты погляди на крыши за воротами. Сегодня там кто-то задержался.","choices":[
      {"id":"ask_roof","text":"Что-то случилось?","next":"warn_detail"},
      {"id":"copy_roof","text":"Понял. Посмотрю.","next":"warn_quiet"}]},
     "warn_detail":{"text":"Не знаю. В рации сказали: внештатное наблюдение, в журнал не вносить. А я бы, на твоём месте, время запомнил. Не выходи зря.","end":"remote","duration":6.2},
     "warn_quiet":{"text":"Вот и ладно. Только не гадай раньше времени. Сиди в сторожке, смотри в окно. Утром поговорим.","end":"remote","duration":6.2}
    }}}
  ],
  "enemies":{"timeline":[{"id":"day3_neighbor_roof", "kind":"observer", "time":"02:30", "route_id":"north_tenement_rooftop_silhouette"}]}
 }
}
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
static func valid_duration(value:Variant)->bool:
 return value is int and value>=Clock.MIN_MINUTES and value<=Clock.MAX_MINUTES

static func duration_for(registry:Dictionary,id:int)->float:
 var config:Variant=registry.get(id)
 if not config is Dictionary:return -1.
 var minutes:Variant=config.get("duration_minutes",DEFAULT.duration_minutes)
 return float(minutes)*60. if valid_duration(minutes) else -1.

static func duration_seconds(value:int)->float:
 return duration_for(DAYS,day(value))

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
 if m.has("variant"):
  if kit!="puzzle" or not m.variant is String or m.variant.is_empty():return false
  var variants:Array=Intellectual.descriptor(m.loan).get("variants",[])
  if not variants.any(func(v):return v.get("id")==m.variant):return false
 if not m.get("required") is int or m.required<1 or m.required>100:return false
 if not m.get("rewards") is Array or m.rewards.is_empty() or m.rewards.size()>16:return false
 for r:Variant in m.rewards:
  if not r is int or r<1 or r>10000:return false
 if not m.get("default_reward") is int or not m.default_reward in m.rewards:return false
 if not m.get("call_after") is float and not m.get("call_after") is int:return false
 if not is_finite(float(m.call_after)) or m.call_after<0 or m.call_after>600:return false
 if not m.get("failure_fraction") is float and not m.get("failure_fraction") is int:return false
 return is_finite(float(m.failure_fraction)) and m.failure_fraction>=0. and m.failure_fraction<=1.
