"""Original tropical print for the chess tourist's physical shirt."""
import math,random
from PIL import Image,ImageDraw
from pathlib import Path
N=384
im=Image.new("RGB",(N,N),(155,62,47));d=ImageDraw.Draw(im);rng=random.Random(9162)
for y in range(-24,N+80,92):
 for x in range(-20,N+80,94):
  cx=x+rng.randint(-12,10);cy=y+rng.randint(-12,10);a=rng.random()*6.28
  for ox in [-N,0,N]:
   for oy in [-N,0,N]:
    p=(cx+ox,cy+oy)
    for k in range(5):
     th=a+2*math.pi*k/5;qx=p[0]+math.cos(th)*16;qy=p[1]+math.sin(th)*16
     d.ellipse((qx-11,qy-10,qx+11,qy+10),fill=(234,194,118))
    d.ellipse((p[0]-5,p[1]-5,p[0]+5,p[1]+5),fill=(116,61,34))
    for k in [1,3]:
     th=a+k*2*math.pi/5
     root=(p[0]+23*math.cos(th),p[1]+23*math.sin(th));tip=(p[0]+43*math.cos(th),p[1]+43*math.sin(th));mid=((root[0]+tip[0])/2,(root[1]+tip[1])/2)
     u=(-math.sin(th)*10,math.cos(th)*10)
     d.polygon([root,(mid[0]+u[0],mid[1]+u[1]),tip,(mid[0]-u[0],mid[1]-u[1])],fill=(54,105,79))
out=Path(__file__).resolve().parents[3]/'assets/nightshift/art/minigames_ui/resort_shirt.png'
im.save(out,optimize=True)
