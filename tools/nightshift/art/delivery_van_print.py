"""Original courier livery; writes source UV images (not runtime UI)."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import numpy as np,sys
root=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
font=root/'assets/ui/front_menu/menu-bold.ttf'
regular=root/'assets/ui/front_menu/menu-text.ttf'
def F(size):return ImageFont.truetype(str(font),size)
def R(size):return ImageFont.truetype(str(regular),size)
src=Image.open(root/'assets/nightshift/art/materials/painted_metal_neutral.png').convert('RGB').resize((256,256))
a=np.asarray(src,dtype=float);g=a.mean(2);g=g-g.mean()
for name,color in [('ochre',(198,120,54)),('ivory',(228,207,161)),('teal',(52,99,101))]:
    v=np.clip(np.array(color)[None,None,:]+g[:,:,None]*.44,0,255).astype('uint8')
    Image.fromarray(v).save(out/(name+'.png'))
im=Image.new('RGB',(1024,384),'#e6d5aa');d=ImageDraw.Draw(im)
# broad printed border, fleet stripes and beaver mascot, no fine noise
d.rounded_rectangle((13,13,1010,370),radius=29,fill='#e9d8b3',outline='#3c6463',width=9)
d.rounded_rectangle((29,29,995,354),radius=21,outline='#c58a51',width=4)
d.rounded_rectangle((55,66,295,308),radius=48,fill='#315b61')
# cheeky buck-toothed delivery beaver badge
d.ellipse((91,94,145,151),fill='#aa683c',outline='#edc998',width=7)
d.ellipse((209,94,263,151),fill='#aa683c',outline='#edc998',width=7)
d.ellipse((103,118,251,264),fill='#c68a50')
d.ellipse((131,165,223,248),fill='#e5c290')
d.ellipse((153,177,200,209),fill='#624939')
d.ellipse((139,147,153,164),fill='#293b3a');d.ellipse((202,147,216,164),fill='#293b3a')
d.rounded_rectangle((160,206,176,232),radius=4,fill='#fff0ce')
d.rounded_rectangle((179,206,195,232),radius=4,fill='#fff0ce')
d.arc((153,186,202,220),start=12,end=166,fill='#67442f',width=4)
d.line((74,277,113,277),fill='#f0bd69',width=8);d.line((239,277,277,277),fill='#f0bd69',width=8)
d.text((326,48),'БОБР',font=F(114),fill='#2d5054')
d.text((326,152),'ЭКСПРЕСС',font=F(77),fill='#9d5a35')
d.line((327,245,960,245),fill='#c58a51',width=5)
d.text((328,259),'ЧАЙ  •  КОРМ  •  ПАТРОНЫ',font=R(42),fill='#38575b')
d.text((329,315),'БЫСТРО. ПОЧТИ.',font=F(27),fill='#806044')
im.save(out/'delivery_print.png')
plate=Image.new('RGB',(512,112),'#d9d3bb');p=ImageDraw.Draw(plate)
p.rounded_rectangle((3,3,509,109),radius=11,outline='#35454a',width=6)
p.text((28,11),'Б 012 БР',font=F(72),fill='#263a3f')
plate.save(out/'delivery_plate.png')
