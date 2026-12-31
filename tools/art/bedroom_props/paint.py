"""Original Bedroom artwork; use the game's licensed stylized material library."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np, math
from pathlib import Path
import sys
src=Path(sys.argv[1] if len(sys.argv)>1 else 'nightshift-art-integration')/'assets/nightshift/art/materials'
out=Path(sys.argv[2] if len(sys.argv)>2 else 'nightshift-bedroom-art');out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
reg='/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf'
def face(n,s):return ImageFont.truetype(n,s)
def pbr(name,kind,color,rough,res=128,amplitude=.56):
 a=np.asarray(Image.open(src/(kind+'_color.png')).convert('RGB').resize((res,res)),float)
 v=a.mean(2)-a.mean();c=np.clip(np.array(color)+v[:,:,None]*amplitude,0,255).astype('uint8');Image.fromarray(c).save(out/(name+'_color.png'))
 for suff in ['normal','orm']:
  im=Image.open(src/(kind+'_'+suff+'.png')).convert('RGB').resize((res,res),Image.Resampling.LANCZOS)
  if suff=='orm':
   a=np.array(im);a[:,:,1]=np.clip(rough*255+(a[:,:,1].astype(float)-a[:,:,1].mean())*.45,0,255);a[:,:,2]=255;im=Image.fromarray(a)
  im.save(out/(name+'_'+suff+'.png'))
pbr('bedwood','desk_chestnut',(146,98,63),.52,256,.88)
pbr('woodedge','lacquered_wood',(105,65,41),.49,128,.67)
pbr('linen','fabric',(221,208,176),.92,128,.40)
pbr('quilt','fabric',(157,77,64),.91,256,.35)
pbr('blanket','fabric',(102,128,100),.91,256,.45)
pbr('crt','plastic',(201,186,146),.63,128,.35)
pbr('keys','plastic',(206,195,163),.68,128,.22)
pbr('rubber','rubber',(47,44,37),.76,128,.40)
pbr('brass','steel',(157,121,71),.37,128,.45)
pbr('chair','fabric',(128,65,54),.93,256,.47)
# Textile: organic stitched patch grid, warm faded oxide palette.
p=Image.open(out/'quilt_color.png').resize((512,512));d=ImageDraw.Draw(p);n=6
pal=['#9d5347','#a96050','#aa6753','#925047','#b06c56']
for iy in range(8):
 for ix in range(n):
  x=round(ix*512/n);y=iy*64;w=round((ix+1)*512/n)-x;c=pal[(ix+iy*2)%len(pal)]
  d.rounded_rectangle((x+1,y+1,x+w-2,y+62),8,fill=c,outline='#744637',width=2)
  # hand drawn fading center panel and visible stitch line
  d.rounded_rectangle((x+8,y+7,x+w-9,y+55),7,outline='#b67a62',width=2)
  for k in range(x+9,x+w-8,8):d.line((k,y+9,k+4,y+9),fill='#d4a080',width=1)
  for k in range(y+13,y+54,8):d.line((x+9,k,x+9,k+4),fill='#c38d74',width=1)
p.save(out/'quilt_color.png')
p=Image.open(out/'blanket_color.png').resize((256,256));d=ImageDraw.Draw(p)
for x in [18,43,105,131,192,218]:
 d.rectangle((x,0,x+11,255),fill='#a6ad75');d.line((x+3,0,x+3,255),fill='#d0c493',width=2)
for y in range(0,256,7):d.line((0,y,255,y),fill='#758768',width=1)
p.save(out/'blanket_color.png')
# CRT phosphor screen: printed image on curved actual glass, no Label3D.
p=Image.new('RGB',(512,384),'#18342d');d=ImageDraw.Draw(p)
for y in range(6,380,5):d.line((5,y,506,y),fill='#1d3b32',width=1)
d.rounded_rectangle((8,8,503,375),34,outline='#2b5540',width=4)
d.text((36,48),'БМ-ЭВМ  /  04',font=face(reg,26),fill='#b4cda0')
d.text((36,120),'СИСТЕМА ГОТОВА',font=face(reg,32),fill='#c9e2b1')
d.text((36,191),'ПАМЯТЬ: 640 КБ',font=face(reg,25),fill='#98ba8e')
d.text((36,230),'A:\\> _',font=face(reg,29),fill='#d0e6ae')
p.save(out/'screen.png')
# 16x8 atlas of legends, each physical key has its own UV tile.
rows=[['ESC','F1','F2','F3','F4','F5','F6','F7','F8','F9','F10','ПАУЗА'],
 ['~','1','2','3','4','5','6','7','8','9','0','-','=','←'],
 ['TAB','Й/Q','Ц/W','У/E','К/R','Е/T','Н/Y','Г/U','Ш/I','Щ/O','З/P','Х/[','Ъ/]'],
 ['CAPS','Ф/A','Ы/S','В/D','А/F','П/G','Р/H','О/J','Л/K','Д/L','Ж/;','Э/\'','ВВОД'],
 ['SHIFT','Я/Z','Ч/X','С/C','М/V','И/B','Т/N','Ь/M','Б/,','Ю/.','./?','SHIFT'],
 ['CTRL','ALT','ПРОБЕЛ','ALT','CTRL','←','↑','↓','→','7','8','9','4','5','6','1','2','3','0','.']]
labels=[k for row in rows for k in row]
p=Image.new('RGB',(1024,512),'#c3bba4');d=ImageDraw.Draw(p)
for i,l in enumerate(labels):
 x=(i%16)*64;y=(i//16)*64
 d.rounded_rectangle((x+1,y+1,x+62,y+62),6,fill='#d5c9ad',outline='#b8aa8a',width=2)
 if '/' in l:
  a,b=l.split('/',1);d.text((x+8,y+7),b,font=face(font,20),fill='#42443a');d.text((x+55,y+53),a,font=face(font,23),fill='#8b5042',anchor='rs')
 else:d.text((x+32,y+33),l,font=face(font,16 if len(l)>3 else 23),fill='#3a423c',anchor='mm')
p.save(out/'keyboard_atlas.png');(out/'keyboard_labels.txt').write_text('\n'.join('|'.join(row) for row in rows))
# Wall clock dial, real printed numerals and minute ticks.
p=Image.new('RGB',(512,512),'#ded0a8');d=ImageDraw.Draw(p);d.ellipse((6,6,506,506),fill='#e8dab4',outline='#897957',width=5)
for i in range(60):
 a=2*math.pi*i/60;ro=238;ri=214 if i%5==0 else 226
 d.line((256+ri*math.sin(a),256-ri*math.cos(a),256+ro*math.sin(a),256-ro*math.cos(a)),fill='#4c473a',width=5 if i%5==0 else 2)
for i in range(12):
 a=2*math.pi*i/12;d.text((256+180*math.sin(a),256-180*math.cos(a)),str(i or 12),font=face(font,43),fill='#443b30',anchor='mm')
d.text((256,190),'МАЯК',font=face(font,27),fill='#796044',anchor='mm');d.text((256,322),'КВАРЦ',font=face(reg,23),fill='#66583f',anchor='mm');p.save(out/'clock_dial.png')
