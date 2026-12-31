#!/usr/bin/env python3
"""Bake the transparent corporate stamp into existing UV print art, not geometry."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
BRAND = ROOT / 'assets/nightshift/branding'
GUARD = ROOT / 'assets/jobs/guard'
def seal(image, xy, width, light=False, word=True):
    suffix='light' if light else 'dark'
    icon=Image.open(BRAND/f'evocorp-print-symbol-{suffix}.png').convert('RGBA')
    icon=icon.resize((width,round(width*icon.height/icon.width)),Image.Resampling.LANCZOS)
    image.alpha_composite(icon,xy)
    if word:
        text=Image.open(BRAND/f'evocorp-print-word-{suffix}.png').convert('RGBA')
        word_width=round(width*1.35)
        text=text.resize((word_width,round(word_width*text.height/text.width)),Image.Resampling.LANCZOS)
        image.alpha_composite(text,(xy[0]+(width-word_width)//2,xy[1]+icon.height+2))

# Terminal fascia: preserve existing engraved typography, edge and background.
original=Image.open(GUARD/'fixtures/terminal_print.png').convert('RGBA')
plate=original.copy()
# Keep original pixels of lettering with a proportional margin, not a second plate.
label=original.crop((13,7,246,33)).resize((194,26),Image.Resampling.LANCZOS)
plate.paste(original.crop((7,6,12,34)).resize((242,28)),(7,6))
plate.paste(label,(9,7))
seal(plate,(214,7),34,False,False)
plate.convert('RGB').save(BRAND/'terminal_print_evocorp.png',optimize=True)
# Existing journal cover and old newspaper (decorative paper sheets) share a UV atlas.
# Other rectangles are unchanged, including notes, the map and supply labels.
ledger=Image.open(GUARD/'keeper-dressing-r12_keeper-paper-atlas.png').convert('RGBA')
seal(ledger,(1460,404),81,True)
seal(ledger,(1948,443),66,False)
ledger.convert('RGB').save(BRAND/'keeper_paper_evocorp.png',optimize=True)
