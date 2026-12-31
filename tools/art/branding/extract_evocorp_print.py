#!/usr/bin/env python3
"""Extract exact ink from the owner-supplied printed EvoCorp reference.
Usage: python tools/art/branding/extract_evocorp_print.py /path/to/owner-logo.png
No paper, frame, slogan or painted reconstruction is included in output.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[3]
OUT=ROOT/'assets/nightshift/branding'
SOURCE=Image.open(sys.argv[1]).convert('RGB')
if SOURCE.size != (1536,1024):
    raise SystemExit('Expected exact original reference, 1536 x 1024')
a=np.asarray(SOURCE,dtype=np.float32)
# The warm paper has strongly positive red-minus-blue chroma whereas the
# original ink is indigo. A soft chroma AND brightness key keeps distressed
# ink and antialiasing but discards the paper, creases, and fibers.
chroma=a[:,:,0]-a[:,:,2]
alpha=np.clip((30-chroma)/42,0,1)*np.clip((170-a[:,:,0])/90,0,1)
alpha=Image.fromarray(np.uint8(np.round(alpha*255)))
def mask_polygon(points):
    m=Image.new('L', SOURCE.size);ImageDraw.Draw(m).polygon(points,fill=255)
    return Image.fromarray(np.minimum(np.asarray(alpha),np.asarray(m)))
# At the touching bounding boxes, cut only empty separation between the
# lower E tip and the top of C; these polygons never pass through ink.
icon=mask_polygon([(408,300),(550,300),(550,220),(730,120),(800,120),(940,106),(1146,106),(1146,535),(850,535),(796,560),(766,577),(726,562),(674,535),(408,535)])
word=mask_polygon([(200,540),(674,540),(726,566),(766,581),(796,565),(850,540),(1408,540),(1408,723),(200,723)])
# Preserve the actual registered mark ® and italic wordmark, alongside the
# exact symbol, in a compact print lockup; all three masks share their source.
combined=Image.fromarray(np.maximum(np.asarray(icon),np.asarray(word)))
for slug,mask,width in [('symbol',icon,256),('word',word,384),('lockup',combined,384)]:
    box=mask.getbbox();mask=mask.crop(box)
    mask=mask.resize((width,round(width*mask.height/mask.width)),Image.Resampling.LANCZOS)
    for suffix,color in [('dark',(41,40,58)),('light',(239,228,200))]:
        rgba=Image.new('RGBA',mask.size,color+(255,));rgba.putalpha(mask)
        rgba.save(OUT/f'evocorp-print-{slug}-{suffix}.png',optimize=True)
        print(slug,suffix,box,rgba.size)
