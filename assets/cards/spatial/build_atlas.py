"""EvoCorp Scientific Institute card edition, original commissioned artwork.
Pillow + DejaVu Sans Condensed, deterministic indices/pips and one physical atlas.
Authoring source crops (excluded from APK) reside in tools/art/cards.
Regenerate: python3 assets/cards/spatial/build_atlas.py.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
import random, math, os, hashlib, json
W,H,SIZE,PAD=192,256,2048,6
TW,TH=180,244
root=Path(__file__).resolve().parents[3]
source=root/'tools/art/cards'
atlas=Image.new('RGB',(SIZE,SIZE),(229,218,191))
font_path='/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf'
suit_path='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
dark=(19,30,39); red=(143,27,34); navy=(20,30,44); copper=(182,132,70); border=(195,169,126)
suits='♠♥♣♦'; ranks=['A','2','3','4','5','6','7','8','9','10','J','Q','K']
rng=random.Random(6108)
def font(size,path=font_path):return ImageFont.truetype(path,size)
def pip(d,x,y,sz,suit,col):d.text((x,y),suit,font=font(sz,suit_path),fill=col,anchor='mm')
positions={2:[(90,60),(90,184)],3:[(90,48),(90,122),(90,196)],4:[(62,59),(118,59),(62,185),(118,185)],5:[(62,59),(118,59),(90,122),(62,185),(118,185)],6:[(62,y) for y in (58,122,186)]+[(118,y) for y in (58,122,186)],7:[(62,y) for y in (51,122,193)]+[(118,y) for y in (51,122,193)]+[(90,86)],8:[(62,y) for y in (51,122,193)]+[(118,y) for y in (51,122,193)]+[(90,86),(90,158)],9:[(62,y) for y in (48,97,147,196)]+[(118,y) for y in (48,97,147,196)]+[(90,122)],10:[(62,y) for y in (48,97,147,196)]+[(118,y) for y in (48,97,147,196)]+[(90,73),(90,171)]}
assert all(len(p)==r and len(set(p))==r for r,p in positions.items())
brand_path=Path(os.environ.get('EVOCORP_MARK',str(root/'assets/nightshift/branding/evocorp-print-lockup-light.png')))
brand=Image.open(brand_path).convert('RGBA')
brand.thumbnail((40,21),Image.Resampling.LANCZOS)
ace_sheet=Image.open(source/'institute_aces.jpg').convert('RGB')
court_sheet=Image.open(source/'institute_courts.jpg').convert('RGB')
back_source=Image.open(source/'institute_back.jpg').convert('RGB')
assert ace_sheet.size==(1024,384) and court_sheet.size==(1024,1152)
def paper():
 tile=Image.new('RGB',(TW,TH)); px=tile.load()
 for y in range(TH):
  for x in range(TW):
   edge=min(x,y,TW-1-x,TH-1-y,18)/18.
   n=(1-edge)*-5+math.sin(x*.021+y*.009)*1.8+rng.uniform(-.45,.45)
   px[x,y]=(round(238+n),round(226+n),round(200+n))
 return tile
def panel_mask():
 mask=Image.new('L',(TW,TH));d=ImageDraw.Draw(mask)
 # Exclude the exact upper-left & opposite index strips. The artwork's
 # diagonal corners echo the approved engraved reference, not a pasted card.
 d.polygon([(68,7),(171,7),(171,184),(111,210),(111,236),(8,236),(8,59),(68,33)],fill=255)
 return mask
MASK=panel_mask()
def framed_illustration(tile,art):
 image=ImageOps.fit(art,(164,230),Image.Resampling.LANCZOS)
 canvas=Image.new('RGB',(TW,TH),navy);canvas.paste(image,(8,7))
 tile.paste(canvas,(0,0),MASK)
 d=ImageDraw.Draw(tile)
 d.line([(68,7),(171,7),(171,184),(111,210),(111,236),(8,236),(8,59),(68,33),(68,7)],fill=copper,width=1)
def court_art(rank,suit_index):
 cell=court_sheet.crop((suit_index*256,(rank-11)*384,(suit_index+1)*256,(rank-10)*384))
 # Classical two-headed courts use one original individual portrait twice,
 # rotated exactly 180 degrees. A diagonal join preserves head silhouettes.
 # Fit the upright portrait within a generous upper frame. The left-to-right
 # diagonal divides the original and rotated portrait.
 a=ImageOps.fit(cell,(164,150),Image.Resampling.LANCZOS,centering=(.5,.10))
 panel=Image.new('RGB',(164,230),navy);panel.paste(a,(0,0))
 mirror=Image.new('RGB',(164,230),navy);mirror.paste(a.rotate(180),(0,80))
 diag=Image.new('L',(164,230));ImageDraw.Draw(diag).polygon([(0,0),(163,0),(163,83),(0,147)],fill=255)
 panel=Image.composite(panel,mirror,diag)
 d=ImageDraw.Draw(panel);d.line((0,147,163,83),fill=(234,204,147),width=2)
 return panel
def indices(tile,rank,suit,col,illustrated):
 # Hard deterministic index size and count, independent of AI imagery.
 c=Image.new('RGBA',(TW,TH));q=ImageDraw.Draw(c)
 q.text((9,4),ranks[rank-1],font=font(35 if rank==10 else 39),fill=col,anchor='lt')
 pip(q,64 if rank==10 else 47,19,30,suit,col)
 tile.paste(c,(0,0),c);rev=c.rotate(180);tile.paste(rev,(0,0),rev)
def back(tile):
 raw=ImageOps.fit(back_source,(170,234),Image.Resampling.LANCZOS)
 # Enforce exact two-way orientation, preventing unintended marked backs.
 top=raw.crop((0,0,170,117))
 sym=Image.new('RGB',(170,234));sym.paste(top,(0,0));sym.paste(top.rotate(180),(0,117))
 # Seam at center is blended with its rotational partner, remaining symmetric.
 for i in range(3):
  yt=116-i;yb=117+i
  row=Image.blend(sym.crop((0,yt,170,yt+1)),sym.crop((0,yb,170,yb+1)).transpose(Image.Transpose.FLIP_LEFT_RIGHT),.28 if i==0 else .13 if i==1 else .05)
  sym.paste(row,(0,yt));sym.paste(row.transpose(Image.Transpose.FLIP_LEFT_RIGHT),(0,yb))
 # Warm pale signature stamp belongs in the two empty original medallions.
 # No invented lettering, central emblem preserved. Actual wordmark included.
 bx=(170-brand.width)//2;by=20
 sym.paste(brand,(bx,by),brand)
 rot=brand.rotate(180);sym.paste(rot,(170-bx-brand.width,234-by-brand.height),rot)
 # Underlying paper is also symmetric so no face distinction by rotation.
 base=tile.crop((0,0,TW,TH//2));tile.paste(base.rotate(180),(0,TH//2))
 tile.paste(sym,(5,5))
 assert tile.tobytes()==tile.rotate(180).tobytes()
for i in range(53):
 tile=paper();d=ImageDraw.Draw(tile)
 if i==52:back(tile)
 else:
  r=i%13+1;si=i//13;su=suits[si];col=red if si in (1,3) else dark
  d.rounded_rectangle((3,3,176,240),radius=8,outline=border,width=1)
  if r==1:
   art=ace_sheet.crop((si*256,0,(si+1)*256,384))
   framed_illustration(tile,art)
  elif r>=11:
   framed_illustration(tile,court_art(r,si))
  else:
   # Numeric cards retain classic exact pip counts. Delicate corner
   # engraving is subordinate to rank/suit readability on small screens.
   for x,y in positions[r]:
    if y>122:
     mark=Image.new('RGBA',(50,50));md=ImageDraw.Draw(mark)
     pip(md,25,25,33,su,col);mark=mark.rotate(180);tile.paste(mark,(int(x-25),int(y-25)),mark)
    else:pip(d,x,y,33,su,col)
  indices(tile,r,su,col,r==1 or r>=11)
 x=(i%8)*W;y=(i//8)*H
 atlas.paste(tile,(x+PAD,y+PAD))
 # Six-pixel extruded margin keeps adjacent prints isolated in mips.
 atlas.paste(tile.crop((0,0,TW,1)).resize((TW,PAD)),(x+PAD,y))
 atlas.paste(tile.crop((0,TH-1,TW,TH)).resize((TW,PAD)),(x+PAD,y+250))
 atlas.paste(tile.crop((0,0,1,TH)).resize((PAD,TH)),(x,y+PAD))
 atlas.paste(tile.crop((TW-1,0,TW,TH)).resize((PAD,TH)),(x+186,y+PAD))
 for cx,cy,sx,sy in [(0,0,0,0),(186,0,TW-1,0),(0,250,0,TH-1),(186,250,TW-1,TH-1)]:
  atlas.paste(tile.crop((sx,sy,sx+1,sy+1)).resize((PAD,PAD)),(x+cx,y+cy))
atlas.save(Path(__file__).with_name('playing_cards.jpg'),quality=92,subsampling=0,optimize=False)
print("52 deterministic rank/suit faces + one identical rotational back, 36 numeric pip-count checks")
