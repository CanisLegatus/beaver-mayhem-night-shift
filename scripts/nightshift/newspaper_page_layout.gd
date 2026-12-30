extends RefCounted
## Physical newsprint body painter used by the shared Book3D page canvas
## and the folded paper's front-face texture. All text is live vector font
## drawing on paper. Long articles repaginate; no clipped raster words.
const BODY:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
const BOLD:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK:=Color("#292d2a")
const MUTED:=Color("#665c4d")
const RULE:=Color("#877d68")
const ACC:=Color("#6f4835")
const GAP:=28
# CanvasItem draw commands outlive the draw callback. Keep imported engravings
# alive until the shared layout script is released, rather than freeing their RID.
static var _images:Dictionary={}

static func _engraving(path:String)->Texture2D:
 if not _images.has(path):_images[path]=load(path) as Texture2D
 return _images.get(path) as Texture2D

static func _wrap(value:String,font:Font,px:int,width:int)->Array[String]:
 var lines:Array[String]=[]
 for paragraph in value.split("\n",true):
  var line=""
  for word:String in paragraph.split(" ",false):
   var candidate=word if line.is_empty() else line+" "+word
   if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:
    line=candidate
   else:
    if not line.is_empty():lines.append(line)
    line=word
    while not line.is_empty() and font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
     var cut=1
     while cut<line.length() and font.get_string_size(line.left(cut+1),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:cut+=1
     lines.append(line.left(cut));line=line.substr(cut)
  lines.append(line)
 return lines

static func paginate(record:Dictionary,px:int,width:int,_height:int,margin:int,end_y:int)->Array:
 var article:Dictionary=record.get("content",{})
 var available:=maxi(260,width-margin*2)
 var body_px:=clampi(roundi(px*.89),27,45)
 var head_px:=clampi(roundi(px*1.12),35,50)
 var column_count:=2 if available>=660 else 1
 var column_width:=floori((available-float(GAP*(column_count-1)))/column_count)
 var lines:=_wrap(str(article.get("text","")),BODY,body_px,column_width)
 var out:Array=[]
 var next_line:=0
 var sub:=0
 while next_line<lines.size() or out.is_empty():
  var first:bool=bool(article.get("first",false)) and sub==0
  var heading:=str(article.get("headline",record.get("title","Вестник")))
  var main_px:=head_px if sub==0 else maxi(30,head_px-5)
  if sub>0:heading+=" (продолжение)"
  var headlines:=_wrap(heading,BOLD,main_px,available)
  var mast_px:=44 if first else 27
  var section_px:=maxi(19,roundi(body_px*.65))
  var byline_px:=maxi(20,roundi(body_px*.70))
  var step:=body_px+6
  # The first/continuation metadata remains outside body columns.
  var y:=88+mast_px+9+section_px+11+headlines.size()*(main_px+4)+byline_px+15
  var illustration:=""
  var caption_lines:Array[String]=[]
  var image_h:=0
  if sub==0:
   var p:=str(article.get("illustration",""))
   if not p.is_empty() and ResourceLoader.exists(p):
    illustration=p
    image_h=156 if width>=800 else 112
    caption_lines=_wrap(str(article.get("caption","")),BODY,section_px,available)
    y+=image_h+8+caption_lines.size()*(section_px+4)+7
  var body_start:=y
  var per_column:=maxi(2,floori((end_y-body_start-8)/float(step)))
  var take:=mini(lines.size()-next_line,per_column*column_count)
  var page_columns:Array=[]
  var taken:=0
  # Balance short final articles across both columns. The continuation
  # boundary is a real wrapped line; no words are skipped or replaced.
  for column in range(column_count):
   var remaining:=take-taken
   var remaining_columns:=column_count-column
   var n:=mini(per_column,ceili(remaining/float(remaining_columns))) if remaining>0 else 0
   var contents:Array[String]=[]
   for off in range(n):contents.append(lines[next_line+taken+off])
   page_columns.append(contents);taken+=n
  out.append({
   "title":str(record.get("title",heading)),"chapter":str(record.get("chapter","legacy")),"local":int(record.get("page",0)),
   "sub":sub,"rows":[],"newspaper":true,"masthead":str(article.get("masthead","ТРУДОВАЯ ПОЛОСА")),
   "issue":str(article.get("issue","")),"section":str(article.get("section","ХРОНИКА")),
   "folio":int(article.get("folio",1)),"author":str(article.get("author","Редакция")),
   "headline_lines":headlines,"headline_px":main_px,"mast_px":mast_px,"section_px":section_px,
   "byline_px":byline_px,"columns":page_columns,"column_width":column_width,"body_px":body_px,
   "step":step,"body_start":body_start,"image":illustration,"image_height":image_h,"caption_lines":caption_lines
  })
  next_line+=taken
  sub+=1
  if taken<=0:break
 return out

static func draw_page(canvas:Control,data:Dictionary,_px:int,width:int,_height:int,margin:int,end_y:int)->void:
 var available:=width-margin*2
 var y:=88
 var mast_px:=int(data.get("mast_px",27))
 var section_px:=int(data.get("section_px",22))
 var byline_px:=int(data.get("byline_px",24))
 var headline_px:=int(data.get("headline_px",40))
 var mast:=str(data.get("masthead","ТРУДОВАЯ ПОЛОСА"))
 canvas.draw_string(BOLD,Vector2(margin,y+mast_px),mast,HORIZONTAL_ALIGNMENT_LEFT,-1,mast_px,INK)
 var issue:=str(data.get("issue",""))
 var issue_w:=BODY.get_string_size(issue,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px).x
 # Front masthead occupies a separate typographic line, continuations
 # can carry the issue number alongside it.
 if mast_px<=30 and issue_w<available*.57:
  canvas.draw_string(BODY,Vector2(width-margin-issue_w,y+mast_px),issue,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px,MUTED)
 y+=mast_px+9
 canvas.draw_line(Vector2(margin,y),Vector2(width-margin,y),INK,2.)
 var rubric:=str(data.get("section",""))+"   /   ПОЛОСА "+str(data.get("folio",1))
 if int(data.get("sub",0))>0:rubric+="."+str(int(data.get("sub",0))+1)
 if mast_px>30:
  # Date/issue stamp on right of the smaller editorial rubric.
  var rub_w:=BOLD.get_string_size(rubric,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px).x
  if rub_w+issue_w+20<available:
   canvas.draw_string(BODY,Vector2(width-margin-issue_w,y+section_px+3),issue,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px,MUTED)
  else:rubric=issue
 canvas.draw_string(BOLD,Vector2(margin,y+section_px+3),rubric,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px,ACC)
 y+=section_px+11
 for line:String in data.get("headline_lines",[]):
  canvas.draw_string(BOLD,Vector2(margin,y+headline_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,headline_px,INK)
  y+=headline_px+4
 var author:=str(data.get("author",""))
 canvas.draw_string(BODY,Vector2(margin,y+byline_px),author,HORIZONTAL_ALIGNMENT_LEFT,-1,byline_px,MUTED)
 y+=byline_px+15
 canvas.draw_line(Vector2(margin,y-5),Vector2(width-margin,y-5),RULE,1.)
 var image_h:=int(data.get("image_height",0))
 if image_h>0:
  var tex:=_engraving(str(data.get("image","")))
  if tex!=null:
   var ratio:=float(tex.get_width())/maxf(1.,tex.get_height())
   var img_w:=minf(float(available),float(image_h)*ratio)
   var img_h:=img_w/ratio
   var rect:=Rect2(Vector2((width-img_w)*.5,y+(image_h-img_h)*.5),Vector2(img_w,img_h))
   canvas.draw_texture_rect(tex,rect,false)
   canvas.draw_rect(rect,RULE,false,1.)
  y+=image_h+8
  for line:String in data.get("caption_lines",[]):
   var caption_w:=BODY.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px).x
   canvas.draw_string(BODY,Vector2((width-caption_w)*.5,y+section_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,section_px,MUTED)
   y+=section_px+4
  y+=7
 var body_start:=int(data.get("body_start",y))
 var body_px:=int(data.get("body_px",30))
 var step:=int(data.get("step",body_px+6))
 var column_width:=int(data.get("column_width",available))
 var columns:Array=data.get("columns",[])
 for i in columns.size():
  var x:=margin+i*(column_width+GAP)
  var line_y:=body_start
  for line:String in columns[i]:
   canvas.draw_string(BODY,Vector2(x,line_y+body_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,body_px,INK)
   line_y+=step
  if i+1<columns.size():
   var rule_x:=x+column_width+GAP*.5
   canvas.draw_line(Vector2(rule_x,body_start),Vector2(rule_x,minf(end_y-5,body_start+float(step)*maxi(columns[i].size(),columns[i+1].size()))),RULE,1.)
