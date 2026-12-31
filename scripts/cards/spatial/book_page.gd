extends Control
## Canvas drawn solely into a SubViewport attached to real paper, not onscreen UI.
const Brand=preload("res://scripts/nightshift/evocorp_print.gd")
const Face=preload("res://scripts/cards/shared/card_face.gd")
const W=960
const H=1024
const M=38
const END=930
const INK=Color("#253139")
const ACC=Color("#77513c")
const NEWSPAPER="res://scripts/nightshift/newspaper_page_layout.gd"
const HAND_FONT=preload("res://assets/ui/fonts/Caveat-Bold.ttf")
const CARD_WIDTH=96
const CARD_HEIGHT=134
static func _news_layout()->Script:
	return load(NEWSPAPER) as Script if ResourceLoader.exists(NEWSPAPER) else null
static func _wrap(text:String,font:Font,px:int,width:int)->Array:
	var lines=[]
	for para in text.split("\n",true):
		var line=""
		for word in para.split(" ",false):
			var candidate=line+" "+word if not line.is_empty() else word
			if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:line=candidate
			else:
				if not line.is_empty():lines.append(line)
				line=word
				# Long source URLs must wrap even without spaces.
				while font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
					var cut=1
					while cut<line.length() and font.get_string_size(line.left(cut+1),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:cut+=1
					lines.append(line.left(cut));line=line.substr(cut)
		lines.append(line)
	return lines
static func paginate(book:Dictionary,index:Array,px:int)->Array:
	var font=ThemeDB.fallback_font
	var out=[]
	var issue:=not index.is_empty() and index.all(func(r):return bool(r.content.get("newspaper",false)) or bool(r.content.get("notebook",false)))
	if not issue:
		var toc={"title":"Оглавление","chapter":"__toc","local":0,"sub":0,"rows":[]}
		for ch in book.chapters:
			for line in _wrap(str(ch.title),font,px,W-M*2):
				if (toc.rows.size()+1)*(px+10)+96+px+11>END:
					out.append(toc);toc={"title":"Оглавление","chapter":"__toc","local":0,"sub":out.size(),"rows":[]}
				toc.rows.append({"kind":"link","text":line,"target":ch.id,"px":px,"height":px+10})
		out.append(toc)
	var step=px+10
	for record in index:
		if bool(record.content.get("newspaper",false)):
			var news:=_news_layout()
			if news!=null and news.has_method("paginate"):
				var printed:Variant=news.paginate(record,px,W,H,M,END)
				if printed is Array and not printed.is_empty():out.append_array(printed);continue
		var notebook:=bool(record.content.get("notebook",false))
		var heading:=str(record.content.get("heading",record.title)) if notebook else str(record.title)
		var rows=[]
		var write_font:Font=HAND_FONT if notebook else font
		var write_px:int=px+7 if notebook else px
		var write_step:int=write_px+4 if notebook else step
		for line in _wrap(str(record.content.text),write_font,write_px,W-M*2-(36 if notebook else 0)):rows.append({"kind":"text","text":line,"px":write_px,"height":write_step})
		for ex in record.content.get("examples",[]):
			for line in _wrap(str(ex.title),font,px,W-M*2):rows.append({"kind":"heading","text":line,"px":px,"height":step})
			for zone in ex.zones:
				for line in _wrap(str(zone.label),font,px-2,W-M*2):rows.append({"kind":"heading","text":line,"px":px-2,"height":step})
				var c:Array=zone.cards
				for at in range(0,c.size(),8):
					var cards=[];var backs=[]
					for i in range(at,mini(at+8,c.size())):
						cards.append(int(c[i]))
						backs.append(int(c[i])<0 or zone.get("face_down",[]).any(func(n):return int(n)==i))
					rows.append({"kind":"cards","cards":cards,"backs":backs,"height":CARD_HEIGHT+12})
			for line in _wrap(str(ex.caption),font,px-2,W-M*2):rows.append({"kind":"text","text":line,"px":px-2,"height":step})
		var exercise:Variant=record.content.get("exercise")
		if exercise is Dictionary and not str(exercise.get("game","")).is_empty():
			for line in _wrap("› "+str(exercise.get("title","Практическое задание")),font,px,W-M*2):
				rows.append({"kind":"exercise","text":line,"exercise":exercise,"px":px,"height":step})
		var picture=str(record.content.get("illustration",""))
		if not picture.is_empty() and ResourceLoader.exists(picture):
			rows.append({"kind":"image","path":picture,"height":436})
		var title_lines=_wrap(heading,write_font,write_px+6,W-M*2)
		var room:int=END-120-title_lines.size()*(px+11)
		if notebook:room=END-96-title_lines.size()*(write_px+12)-write_px+write_step
		var used=0;var sub=0
		var page={"title":heading,"chapter":record.chapter,"local":record.page,"sub":sub,"rows":[],"notebook":notebook}
		for row in rows:
			if used+int(row.height)>room and not page.rows.is_empty():
				out.append(page);sub+=1;used=0;page={"title":heading+" (продолжение)" if notebook else str(record.title),"chapter":record.chapter,"local":record.page,"sub":sub,"rows":[],"notebook":notebook}
			page.rows.append(row);used+=int(row.height)
		out.append(page)
	# Sources remain physical printable pages, not an external menu.
	if not book.get("sources",[]).is_empty():
		var rows=[]
		for source in book.sources:
			for line in _wrap(str(source.title)+"\n"+str(source.url),font,px-2,W-M*2):
				rows.append({"kind":"text","text":line,"px":px-2,"height":step})
		var sub=0;var page={"title":"Литература и источники","chapter":"__sources","local":0,"sub":sub,"rows":[]};var used=0
		for row in rows:
			if used+row.height>END-120-_wrap("Литература и источники",font,px+5,W-M*2).size()*(px+11) and not page.rows.is_empty():out.append(page);sub+=1;used=0;page={"title":"Литература и источники","chapter":"__sources","local":0,"sub":sub,"rows":[]}
			page.rows.append(row);used+=row.height
		out.append(page)
	return out
var data={}
var number=0
var count=0
var title=""
var font_px:int=38
var marked=false
var cover_only=false
var links=[]
func paint(p:Dictionary,n:int,total:int,book_title:String,px:int,has_mark:bool)->void:
	for child in get_children():remove_child(child);child.queue_free()
	data=p;number=n;count=total;title=book_title;font_px=px;marked=has_mark;links=[]
	if bool(data.get("newspaper",false)) or bool(data.get("notebook",false)):
		queue_redraw();return
	var y=_body_start()
	for row in data.get("rows",[]):
		if row.kind=="cards":
			for i in row.cards.size():
				var face=Face.make(row.cards[i],row.backs[i]);add_child(face);face.position=Vector2(M+i*(CARD_WIDTH+12),y+2);face.size=Vector2(CARD_WIDTH,CARD_HEIGHT);face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		elif row.kind=="image":
			# Only the pages which are actually being painted access the texture.
			var tex=load(str(row.path)) as Texture2D
			if tex!=null:
				var picture=TextureRect.new();picture.texture=tex;picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				picture.position=Vector2(M,y+10);picture.size=Vector2(W-M*2,416);picture.modulate=Color("#f0eee3");picture.mouse_filter=MOUSE_FILTER_IGNORE
				add_child(picture)
		elif row.kind=="link":links.append({"rect":Rect2(M,y,W-M*2,row.height),"target":row.target})
		elif row.kind=="exercise":links.append({"rect":Rect2(M,y,W-M*2,row.height),"exercise":row.exercise})
		y+=row.height
	queue_redraw()
func _body_start()->int:return 96+_wrap(str(data.get("title","")),ThemeDB.fallback_font,font_px+5,W-M*2).size()*(font_px+11)
func _draw_notebook(f:Font)->void:
	var hand:Font=HAND_FONT
	var ink:=Color("#263b54")
	if cover_only:
		draw_rect(Rect2(0,0,W,H),Color("#46574b"))
		draw_rect(Rect2(80,115,W-160,H-230),Color("#c5b89a"),false,5.)
		draw_rect(Rect2(128,260,W-256,280),Color("#ded1b1"))
		draw_rect(Rect2(137,269,W-274,262),Color("#978568"),false,2.)
		draw_string(hand,Vector2(185,350),"БЛОКНОТ",HORIZONTAL_ALIGNMENT_LEFT,-1,62,ink)
		draw_string(hand,Vector2(185,435),"ПЕРЕСМЕНКИ",HORIZONTAL_ALIGNMENT_LEFT,-1,53,ink)
		draw_string(hand,Vector2(185,500),"КПП • Палыч",HORIZONTAL_ALIGNMENT_LEFT,-1,34,ink)
		Brand.draw_stamp(self,Vector2(690,807),108.,true)
		return
	draw_rect(Rect2(0,0,W,H),Color("#efe8d2"))
	draw_line(Vector2(34,80),Vector2(34,948),Color("#b87972"),2.)
	var y:=96
	var body_px:int=font_px+7
	var title_px:int=body_px+6
	if not bool(data.get("blank",false)):
		for line in _wrap(str(data.get("title","")),hand,title_px,W-M*2):
			draw_string(hand,Vector2(M+8,y+title_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,title_px,ink);y+=body_px+12
	var step:int=body_px+4
	var rule:int=y+body_px+5
	while rule<940:
		draw_line(Vector2(26,rule),Vector2(W-23,rule),Color("#a8b7b3"),1.2)
		rule+=step
	for row in data.get("rows",[]):
		draw_string(hand,Vector2(M+8,y+int(row.px)),row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,row.px,ink);y+=int(row.height)
func _draw():
	if bool(data.get("notebook",false)):
		var notebook_font:Font=ThemeDB.fallback_font
		_draw_notebook(notebook_font)
		if not cover_only and not bool(data.get("blank",false)):
			draw_string(notebook_font,Vector2(M,62),"‹ К началу",HORIZONTAL_ALIGNMENT_LEFT,-1,30,ACC)
			draw_string(notebook_font,Vector2(W-270,62),"К закладке ›",HORIZONTAL_ALIGNMENT_LEFT,-1,30,ACC)
			draw_line(Vector2(M,958),Vector2(W-M,958),Color("#a8b7b3"))
			draw_string(notebook_font,Vector2(M,994),"%d / %d"%[number+1,count],HORIZONTAL_ALIGNMENT_LEFT,-1,26,INK)
			Brand.draw_stamp(self,Vector2(172,965),72.,false,1.,true)
			draw_string(notebook_font,Vector2(W-290,994),"А−",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)
			draw_string(notebook_font,Vector2(W-174,994),"А+",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)
			draw_string(notebook_font,Vector2(W-72,994),"★" if marked else "☆",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)
		return
	var newsprint:=bool(data.get("newspaper",false))
	draw_rect(Rect2(0,0,W,H),Color("#e9e1c9") if newsprint else Color("#f0eee3"))
	for i in 12:
		var alpha:=.022*(1.-float(i)/12.)
		draw_line(Vector2(0,i),Vector2(W,i),Color(.35,.25,.13,alpha))
		draw_line(Vector2(i,0),Vector2(i,H),Color(.35,.25,.13,alpha))
		draw_line(Vector2(W-i,0),Vector2(W-i,H),Color(.35,.25,.13,alpha))
	if not cover_only:
		# Gentle spine contact beats flat white UI without sacrificing contrast.
		for i in 32:
			var shade:=.13*pow(1.-float(i)/32.,2.)
			var x:=W-1-i if number%2==0 else i
			draw_line(Vector2(x,0),Vector2(x,H),Color(.29,.21,.11,shade))
	if not newsprint:draw_rect(Rect2(25,24,W-50,H-48),Color("#cdbb94"),false,1.3)
	var f=ThemeDB.fallback_font
	if not cover_only:draw_string(f,Vector2(M,62),"‹ На первую полосу" if bool(data.get("newspaper",false)) else "‹ Оглавление",HORIZONTAL_ALIGNMENT_LEFT,-1,30,ACC)
	if not cover_only:draw_string(f,Vector2(W-270,62),"К закладке ›",HORIZONTAL_ALIGNMENT_LEFT,-1,30,ACC)
	if data.is_empty():return
	if bool(data.get("newspaper",false)):
		var news:=_news_layout()
		if news!=null and news.has_method("draw_page"):news.draw_page(self,data,font_px,W,H,M,END)
	else:
		var y=96
		for line in _wrap(str(data.title),f,font_px+5,W-M*2):
			draw_string(f,Vector2(M,y+font_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px+5,INK);y+=font_px+11
		for row in data.rows:
			if row.kind not in ["cards","image"]:
				var c=ACC if row.kind in ["link","heading","exercise"] else INK
				draw_string(f,Vector2(M,y+int(row.px)),row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,row.px,c)
			y+=row.height
	if cover_only:
		if newsprint:Brand.draw_stamp(self,Vector2(W-228,965),72.,false,1.,true)
		return
	draw_line(Vector2(M,958),Vector2(W-M,958),Color("#b09e7c"))
	draw_string(f,Vector2(M,994),"%d / %d"%[number+1,count],HORIZONTAL_ALIGNMENT_LEFT,-1,26,INK)
	Brand.draw_stamp(self,Vector2(172,965),72.,false,1.,true)
	draw_string(f,Vector2(W-290,994),"А−",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)
	draw_string(f,Vector2(W-174,994),"А+",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)
	draw_string(f,Vector2(W-72,994),"★" if marked else "☆",HORIZONTAL_ALIGNMENT_LEFT,-1,35,ACC)

