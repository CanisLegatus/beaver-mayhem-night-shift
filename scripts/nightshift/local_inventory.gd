extends RefCounted
const Books=preload("res://scripts/books/catalog.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const NEWSPAPER_PREFIX="ns.newspaper."
const HANDOVER_PREFIX="ns.handover."
const NEWSPAPER_PROGRESS_LIMIT:=8
var book_marks:Dictionary={}
var intellectual_games:Dictionary=Store.fresh()
var intellectual_selected:=""
var reading:Dictionary={}
var card_kits:Dictionary={}
var game_serial:=0
const MULTI_GAMES=["shogi","dai_shogi","xiangqi","sprouts","domino"]
const CARD_SIZE={"cards":104,"cards52":52,"cards36":36,"cards32":32}
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
static func compatible(game:String,table:String)->bool:
 if CARD_SIZE.has(game):return table=="multi" or (table=="solo" and int(CARD_SIZE[game])>=52)
 if table not in ["solo","multi"] or Registry.row(game).is_empty():return false
 return (table=="multi")== (game in MULTI_GAMES)
func grant_game_kit(game:String,loan:=false,location:String="inventory")->String:
 if location not in ["inventory","company"]:return ""
 if CARD_SIZE.has(game):
  if card_kits.size()>=(256 if loan else 254):return ""
  game_serial+=1
  var id:="deck.%d"%game_serial
  while card_kits.has(id):
   game_serial+=1;id="deck.%d"%game_serial
  card_kits[id]={"id":id,"game":game,"location":location,"anchor":"loan" if location=="company" else "","loan":loan,"deck_size":CARD_SIZE[game],"sessions":{}}
  return id
 if intellectual_games.instances.size()>=(256 if loan else 254):return ""
 var record:=Store.create(intellectual_games,location,"new:%d"%int(intellectual_games.serial+1),game,randi())
 if record.is_empty():return ""
 record.anchor="loan" if location=="company" else "";record.loan=loan
 return String(record.id)
func game_kit(id:String)->Dictionary:
 return card_kits.get(id,intellectual_games.instances.get(id,{}))
func game_kit_ids(game:String="")->Array:
 var result:Array=[]
 for r:Dictionary in card_kits.values()+intellectual_games.instances.values():
  if not r.has("exercise_key") and (game.is_empty() or r.game==game):result.append(r.id)
 return result
func game_kit_at(table:String)->Dictionary:
 var anchor:="workbench" if table=="solo" else "multi"
 for r:Dictionary in card_kits.values()+intellectual_games.instances.values():
  if not r.has("exercise_key") and r.location=="guard" and r.anchor==anchor:return r
 return {}
func carried_game_kits(table:String)->Array:
 var result:Array=[]
 for id in game_kit_ids():
  var r:=game_kit(String(id))
  if r.location=="inventory" and compatible(r.game,table):result.append(r)
 return result
func place_game_kit(id:String,table:String)->bool:
 var r:=game_kit(id)
 if table not in ["solo","multi"] or r.is_empty() or r.location!="inventory" or r.has("exercise_key") or not compatible(r.game,table) or not game_kit_at(table).is_empty():return false
 var anchor:="workbench" if table=="solo" else "multi"
 if card_kits.has(id):r.location="guard";r.anchor=anchor;return true
 return Store.move(intellectual_games,id,"guard",anchor)
func take_game_kit(id:String)->bool:
 var r:=game_kit(id)
 if r.is_empty() or r.location not in ["guard","company"]:return false
 if card_kits.has(id):r.location="inventory";r.anchor="";return true
 return Store.move(intellectual_games,id,"inventory","")
func revoke_game_kit(id:String)->bool:
 var r:=game_kit(id)
 if r.is_empty() or not bool(r.get("loan",false)):return false
 if card_kits.has(id):return card_kits.erase(id)
 if intellectual_selected==id:intellectual_selected=""
 return intellectual_games.instances.erase(id)
func game_kit_title(r:Dictionary)->String:
 if CARD_SIZE.has(String(r.get("game",""))):return "Карты · %d"%int(r.deck_size)
 return String(Registry.row(String(r.get("game",""))).get("title","Игра"))

func take_book(id:String)->bool:
 if not Books.ITEMS.has(id) or book_marks.has(id):return false
 book_marks[id]=0;return true
func owns_book(id:String)->bool:return book_marks.has(id)
func book_page(id:String)->int:return int(book_marks.get(id,0))
func mark_book(id:String,page:int)->void:
 if owns_book(id):book_marks[id]=clampi(page,0,10000)
func take_card_book(id:String)->bool:return take_book(Books.item_for_card(id))
func owns_card_book(id:String)->bool:return owns_book(Books.item_for_card(id))
func card_book_progress()->Dictionary:return reading.duplicate(true)
static func _newspaper_id(id:Variant)->bool:
 if not id is String:return false
 var prefix:=NEWSPAPER_PREFIX if id.begins_with(NEWSPAPER_PREFIX) else HANDOVER_PREFIX if id.begins_with(HANDOVER_PREFIX) else ""
 if prefix.is_empty():return false
 var number:String=id.substr(prefix.length())
 if number.is_empty() or number.length()>9 or not number.is_valid_int():return false
 var serial:=int(number)
 return serial>=1 and serial<=100000000 and str(serial)==number

func set_card_book_progress(value:Variant)->void:
 if not value is Dictionary or value.is_empty():return
 var incoming:Variant=value.get("books",{})
 if not incoming is Dictionary:return
 var old:Dictionary=reading.get("books",{})
 for id in incoming:
  if not (id in Books.CARD_IDS or id in Books.INTELLECTUAL_IDS or Books.ITEMS.has(id) or id in Books.JOB_READ_IDS or _newspaper_id(id)):continue
  var r:Variant=incoming[id]
  if not r is Dictionary:continue
  var chapter:=str(r.get("chapter","")).left(128)
  var page:=clampi(int(r.get("page",0)),0,10000)
  var marks:Array=[]
  if r.get("marks",[]) is Array:
   for mark in r.get("marks",[]):
    if mark is String and mark.length()<=160 and not mark in marks and marks.size()<1000:marks.append(mark)
  old[id]={"chapter":chapter,"page":page,"sub":clampi(int(r.get("sub",0)),0,10000),"marks":marks}
 # Bound only ephemeral daily-issue bookmarks; never prune regular books.
 for prefix:String in [NEWSPAPER_PREFIX,HANDOVER_PREFIX]:
  var periodicals:Array=[]
  for id in old:
   if _newspaper_id(id) and id.begins_with(prefix):periodicals.append(id)
  periodicals.sort_custom(func(a,b):return int(str(a).substr(prefix.length()))>int(str(b).substr(prefix.length())))
  for i in range(NEWSPAPER_PROGRESS_LIMIT,periodicals.size()):old.erase(periodicals[i])
 reading={"font_px":clampi(int(value.get("font_px",reading.get("font_px",20))),14,32),"books":old}

func snapshot()->Dictionary:
 return {"books":book_marks.duplicate(true),"reading_progress":reading.duplicate(true),"intellectual_games":intellectual_games.duplicate(true),"intellectual_selected":intellectual_selected,"card_kits":card_kits.duplicate(true),"game_serial":game_serial,"kit_schema":1}
func restore(data:Dictionary)->void:
 book_marks.clear();reading.clear()
 if data.get("books") is Dictionary:
  for id:String in Books.ITEMS:
   if data.books.get(id) is int:book_marks[id]=clampi(data.books[id],0,10000)
 set_card_book_progress(data.get("reading_progress",{}))
 intellectual_games=Store.restore(data.get("intellectual_games",{}))
 intellectual_selected=str(data.get("intellectual_selected",""))
 if not intellectual_games.instances.has(intellectual_selected):intellectual_selected=""
 card_kits.clear();game_serial=clampi(int(data.get("game_serial",0)),0,2147483640)
 if data.get("card_kits") is Dictionary:
  for id in data.card_kits:
   var kit:Variant=data.card_kits[id]
   if kit is Dictionary and kit.get("id")==id and CARD_SIZE.has(String(kit.get("game",""))) and kit.get("location") in ["inventory","guard","company"] and kit.get("sessions") is Dictionary and card_kits.size()<256:
    kit.deck_size=CARD_SIZE[kit.game];card_kits[id]=kit.duplicate(true)
 if not data.has("kit_schema"):
  for id in intellectual_games.instances.keys():
   var r:Dictionary=intellectual_games.instances[id]
   if r.location=="guard" and String(r.anchor).begins_with("cabinet:"):intellectual_games.instances.erase(id)
 for r:Dictionary in intellectual_games.instances.values():
  if r.has("exercise_key") and r.location in ["guard","inventory"]:r.location="practice";r.anchor=String(r.exercise_key).left(120)

