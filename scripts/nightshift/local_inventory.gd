extends RefCounted
const Books=preload("res://scripts/books/catalog.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const NEWSPAPER_PREFIX="ns.newspaper."
const NEWSPAPER_PROGRESS_LIMIT:=8
var book_marks:Dictionary={}
var intellectual_games:Dictionary=Store.fresh()
var intellectual_selected:=""
var reading:Dictionary={}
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
 if not id.begins_with(NEWSPAPER_PREFIX):return false
 var number:String=id.substr(NEWSPAPER_PREFIX.length())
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
 var newspapers:Array=[]
 for id in old:
  if _newspaper_id(id):newspapers.append(id)
 newspapers.sort_custom(func(a,b):return int(str(a).substr(NEWSPAPER_PREFIX.length()))>int(str(b).substr(NEWSPAPER_PREFIX.length())))
 for i in range(NEWSPAPER_PROGRESS_LIMIT,newspapers.size()):old.erase(newspapers[i])
 reading={"font_px":clampi(int(value.get("font_px",reading.get("font_px",20))),14,32),"books":old}

func snapshot()->Dictionary:
 return {"books":book_marks.duplicate(true),"reading_progress":reading.duplicate(true),"intellectual_games":intellectual_games.duplicate(true),"intellectual_selected":intellectual_selected}
func restore(data:Dictionary)->void:
 book_marks.clear();reading.clear()
 if data.get("books") is Dictionary:
  for id:String in Books.ITEMS:
   if data.books.get(id) is int:book_marks[id]=clampi(data.books[id],0,10000)
 set_card_book_progress(data.get("reading_progress",{}))
 intellectual_games=Store.restore(data.get("intellectual_games",{}))
 intellectual_selected=str(data.get("intellectual_selected",""))
 if not intellectual_games.instances.has(intellectual_selected):intellectual_selected=""
