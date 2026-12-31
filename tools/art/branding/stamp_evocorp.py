#!/usr/bin/env python3
"""Bake the transparent corporate stamp into existing UV print art, not geometry."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
BRAND = ROOT / 'assets/nightshift/branding'
GUARD = ROOT / 'assets/jobs/guard'
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

def mark(size, light=False):
    # Rasterize the same polygon geometry and orbital Beziers as canonical SVG.
    a=Image.new('RGBA',(192*2,128*2)); d=ImageDraw.Draw(a); c='#efe4c8' if light else '#303342'
    for points in [[(91,11),(133,35),(133,50),(91,26),(53,48),(53,80),(91,102),(133,78),(133,94),(91,118),(39,88),(39,40)],[(91,42),(122,60),(91,78),(68,65),(68,51),(91,64),(105,56),(91,48)],[(153,6),(157,19),(170,23),(157,27),(153,40),(149,27),(136,23),(149,19)]]:
        d.polygon([(2*x,2*y) for x,y in points],fill=c)
    def curve(p0,p1,p2,p3):
        pts=[]
        for i in range(41):
            t=i/40; u=1-t
            pts.append(tuple(round(2*(u**3*p0[k]+3*u*u*t*p1[k]+3*u*t*t*p2[k]+t**3*p3[k])) for k in (0,1)))
        d.line(pts,fill=c,width=10,joint='curve')
    for p0,p1,p2,p3 in [((42,96),(13,99),(4,91),(19,76)),((19,76),(41,54),(100,31),(146,29)),((166,32),(190,30),(189,42),(174,54)),((174,54),(158,69),(132,83),(105,94))]:curve(p0,p1,p2,p3)
    return a.resize(size,Image.Resampling.LANCZOS)

def seal(image, xy, width, light=False, word=True):
    icon = mark((width, round(width*2/3)), light)
    image.alpha_composite(icon,xy)
    if word:
        f=ImageFont.truetype(FONT,max(7,round(width*.22)))
        d=ImageDraw.Draw(image)
        d.text((xy[0]+width/2,xy[1]+icon.height+1),'EvoCorp',font=f,anchor='mt',fill=('#cfbb8c' if light else '#43453b'))

# Terminal fascia: preserve existing engraved typography, edge and background.
original=Image.open(GUARD/'fixtures/terminal_print.png').convert('RGBA')
plate=original.copy()
# Keep original pixels of lettering with a proportional margin, not a second plate.
label=original.crop((13,7,246,33)).resize((204,26),Image.Resampling.LANCZOS)
plate.paste(original.crop((7,6,12,34)).resize((242,28)),(7,6))
plate.paste(label,(9,7))
seal(plate,(220,9),27,False,False)
plate.convert('RGB').save(BRAND/'terminal_print_evocorp.png',optimize=True)
# Existing journal cover and old newspaper (decorative paper sheets) share a UV atlas.
# Other rectangles are unchanged, including notes, the map and supply labels.
ledger=Image.open(GUARD/'keeper-dressing-r12_keeper-paper-atlas.png').convert('RGBA')
seal(ledger,(1496,424),54,True)
seal(ledger,(1972,466),44,False)
ledger.convert('RGB').save(BRAND/'keeper_paper_evocorp.png',optimize=True)
