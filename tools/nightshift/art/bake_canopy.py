"""Seamless painted canopy atlas. Overlapping scalloped leaflet marks at two scales;
authored deterministic art, no photographic noise, no baked lamp."""
import math,random
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
N=512
rng=random.Random(9217)
im=Image.new("RGB",(N,N),(101,121,88))
d=ImageDraw.Draw(im)
def leaf(x,y,w,h,ang,col):
    # Slightly asymmetric pear-shaped silhouette with an embossed-looking value
    # edge painted in color only. Cross-boundary copies produce true tiling.
    points=[]
    for i in range(20):
        t=i*2*math.pi/20
        px=math.cos(t)*w*(.85+.11*math.sin(t));py=math.sin(t)*h
        points.append((px*math.cos(ang)-py*math.sin(ang),px*math.sin(ang)+py*math.cos(ang)))
    for ox in (-N,0,N):
      for oy in (-N,0,N):
        q=[(x+ox+a,y+oy+b) for a,b in points]
        d.polygon(q,fill=col)
        rim=tuple(max(0,min(255,c+10)) for c in col)
        d.line(q[:8],fill=rim,width=2)
        d.line([(x+ox-math.cos(ang)*w*.55,y+oy-math.sin(ang)*w*.55),
                (x+ox+math.cos(ang)*w*.52,y+oy+math.sin(ang)*w*.52)],fill=tuple(max(0,min(255,c+7)) for c in col),width=1)
for _ in range(230):
    x=rng.randrange(N);y=rng.randrange(N)
    w=rng.uniform(21,46);h=w*rng.uniform(.39,.75);v=rng.randint(-22,25)
    leaf(x,y,w,h,rng.uniform(0,6.28),(103+v,123+v,88+v))
# Slight paint softness, no high-frequency photo detail.
im=im.filter(ImageFilter.GaussianBlur(.65))
out=Path(__file__).resolve().parents[3]/'assets/nightshift/art/minigames_ui/canopy_paint.png'
im.save(out,optimize=True)
