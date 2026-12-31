from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np
from pathlib import Path
import sys
src=Path(sys.argv[1])/'assets/nightshift/art/materials'
out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
reg='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
def face(n,s):return ImageFont.truetype(n,s)
p=Image.new('RGB',(512,512),'#e0ca9e');d=ImageDraw.Draw(p);d.ellipse((6,6,506,506),fill='#e8d5ab',outline='#786a4b',width=7)
d.ellipse((140,140,372,372),fill='#bbb18e',outline='#867253',width=3)
import math
for i in range(10):
 a=math.radians(35+i*31)
 x=256+186*math.sin(a);y=256-186*math.cos(a)
 d.text((x,y),str((i+1)%10),font=face(font,43),fill='#202c31',anchor='mm')
d.text((256,235),'АТС',font=face(font,43),fill='#293b3a',anchor='mm');d.text((256,285),'№ 04–17',font=face(reg,26),fill='#334542',anchor='mm')
p.save(out/'dial.png')
p=Image.new('RGB',(1024,256),'#262e30');d=ImageDraw.Draw(p);d.rounded_rectangle((5,5,1018,250),16,fill='#273739',outline='#bca779',width=5)
d.text((512,54),'THRASHERS RADIO',font=face(font,52),fill='#ead7b3',anchor='mm')
d.text((512,108),'СВЯЗЬ •  ПОЛИГОН № 4',font=face(reg,25),fill='#d1ad78',anchor='mm')
for i in range(13):
 x=86+i*71;d.line((x,160,x,192 if i%2==0 else 178),fill='#c5d5ba',width=3)
 if i%2==0:d.text((x,211),str(88+i),font=face(reg,21),fill='#e1ddc2',anchor='mm')
d.line((82,160,944,160),fill='#a3b6a0',width=3)
d.line((520,150,520,195),fill='#d45331',width=5);p.save(out/'radio_scale.png')
p=Image.new('RGB',(256,64),'#baa775');d=ImageDraw.Draw(p);d.rounded_rectangle((1,1,254,62),5,outline='#685938',width=3);d.text((128,32),'ТА–68',font=face(font,35),fill='#2b3937',anchor='mm');p.save(out/'telephone_badge.png')
# Stylized family pigments modulated with existing authored Night Shift surface texture, not photographic noise.
for name,kind,color in [('bakelite','plastic',(37,32,28)),('enamel','painted_metal',(71,99,87)),('lamp','painted_metal',(158,122,60)),('rubber','rubber',(40,36,32)),('cloth','fabric',(95,92,76)),('nickel','steel',(157,153,132))]:
 a=np.asarray(Image.open(src/(kind+'_color.png')).convert('RGB').resize((128,128)),float)
 val=a.mean(2)-a.mean();c=np.clip(np.array(color)+val[:,:,None]*.44,0,255).astype('uint8');Image.fromarray(c).save(out/(name+'_color.png'))
 for suff in ['normal','orm']:
  im=Image.open(src/(kind+'_'+suff+'.png')).convert('RGB').resize((128,128),Image.Resampling.LANCZOS)
  if suff=='orm':
   a=np.array(im); target={'bakelite':.37,'enamel':.49,'lamp':.43,'rubber':.72,'cloth':.86,'nickel':.35}[name];a[:,:,1]=np.clip(target*255+(a[:,:,1].astype(float)-a[:,:,1].mean())*.45,0,255);a[:,:,2]=255;im=Image.fromarray(a)
  im.save(out/(name+'_'+suff+'.png'))
