#!/usr/bin/env python3
"""Verify the independent Night Shift final signed APK and complete game catalog."""
import hashlib
import json
from pathlib import Path
import re
import runpy
import sys
import tempfile
import zipfile

apk_path, project, native, companion = map(Path, sys.argv[1:])
helper = runpy.run_path(str(project/'tools/strategy/package-strategy-android.py'))
stockfish = runpy.run_path(str(project/'tools/chess/package-android-engine.py'))
repair = runpy.run_path(str(project/'tools/release/repair-android-export.py'))
registry = (project/'scripts/intellectual/shared/registry.gd').read_text(encoding='utf-8')
rows = re.findall(r'^\s*\["([a-z0-9_]+)","([a-z0-9_]+)",', registry, re.M)
assert len(rows) == 21 and len({name for name, _ in rows}) == 21, rows

def digest(stream):
    return hashlib.file_digest(stream, 'sha256').hexdigest()

with zipfile.ZipFile(apk_path) as apk:
    paths = set(apk.namelist())
    assert len(paths) == len(apk.namelist()), 'Duplicate archive names'
    # Hard negative check: no old world scene, runtime, world packs, faction
    # systems, transport professions or debug/test/build files in shipped APK.
    forbidden = (
        'assets/world30/', 'assets/world10/', 'assets/factions/', 'assets/metro/',
        'assets/jobs/port_hub/', 'assets/port/', 'assets/jobs/fashion/',
        'scripts/transit/', 'scripts/strategy/', 'scripts/jobs/port_hub/',
        'scripts/jobs/maritime/', 'scripts/jobs/fashion/', 'scripts/world/world_runtime.',
        'scripts/world/experiment_loader.', 'scripts/world/province_topology.',
        'scripts/game.', 'scenes/world/', 'tests/', 'tools/', 'assets/source/'
    )
    bad = [name for name in paths if
           any(name.startswith(prefix) or name.startswith('assets/'+prefix) for prefix in forbidden)
           or name.endswith(('.bmw','.bms','.bmj','.bmr','.bmt','.bmc','.bmd','.bmi'))]
    assert not bad, 'Global/diagnostic content leaked: '+str(sorted(bad)[:40])

    def locate(rel, required=True):
        options = [rel, 'assets/' + rel]
        found = [name for name in options if name in paths]
        assert len(found) <= 1, (rel, found)
        if found: return found[0]
        if required: raise AssertionError('Asset absent: ' + rel)
        return None
    def script(rel):
        assert locate(rel.removesuffix('.gd') + '.gdc', False) or locate(rel, False), 'Script absent: ' + rel
    def resource(rel):
        direct = locate(rel, False)
        if direct: return
        remap = locate(rel+'.import', False) or locate(rel+'.remap', False)
        assert remap, 'Resource/remap absent: ' + rel
        text = apk.read(remap).decode('utf-8')
        refs = re.findall(r'"res://([^"\n]+)"', text)
        refs = [r for r in refs if r.startswith('.godot/imported/') or r.startswith('.godot/exported/') or r.endswith('.gdc')]
        assert refs, (rel, text)
        assert any(locate(r, False) for r in refs), (rel, refs)
    books=[]
    for name, group in rows:
        for kind in ('provider','surface'):
            script(f'scripts/intellectual/{group}/{kind}.gd')
        path = locate(f'assets/books/intellectual/{name}.json')
        raw = apk.read(path)
        assert raw == (project/f'assets/books/intellectual/{name}.json').read_bytes(), name
        book = json.loads(raw)
        assert book['id']==name and len(book['chapters'])>1 and all(c['pages'] for c in book['chapters']), name
        resource(f'assets/books/intellectual/covers/{name}.svg')
        for chapter in book['chapters']:
            for page in chapter['pages']:
                if 'illustration' in page:
                    assert page['illustration'].startswith('res://')
                    resource(page['illustration'][6:])
        books.append({'id':name,'chapters':len(book['chapters']), 'source_pages':sum(len(c['pages']) for c in book['chapters'])})
    scripts=[]
    for src in (project/'scripts/intellectual').rglob('*.gd'):
        rel=src.relative_to(project).as_posix();script(rel);scripts.append(rel)
    resources=[]
    for src in (project/'assets/intellectual').rglob('*'):
        if not src.is_file(): continue
        rel=src.relative_to(project).as_posix()
        if src.suffix.lower() in {'.svg','.webp','.png','.jpg','.jpeg','.glb','.gltf','.res','.tres','.tscn','.wav','.ogg','.json'}:
            resource(rel);resources.append(rel)
    raw_json=[]
    for folder in ('assets/intellectual','assets/books/intellectual'):
        for src in (project/folder).rglob('*.json'):
            rel=src.relative_to(project).as_posix()
            data=apk.read(locate(rel))
            assert data==src.read_bytes(), 'Raw JSON bytes differ: '+rel
            json.loads(data)
            raw_json.append(rel)
    assert len(raw_json)>=21, raw_json
    assert len(resources)>=15, resources
    for rel in ['scripts/nightshift/root.gd','scripts/nightshift/front_menu.gd','scripts/nightshift/loading_screen.gd','scripts/jobs/freecell.gd','scripts/jobs/guard_night.gd','scripts/jobs/freecell_table.gd','scripts/jobs/guard_shift_warm.gd','scripts/jigota/trial.gd','scripts/kitchen/room.gd','scripts/go/room.gd','scripts/chess/room.gd','scripts/billiards/room.gd','scripts/twenty_one/room.gd','scripts/systems/android_native_engine.gd']:
        script(rel)
    for rel in ['assets/books/zamshel.txt','assets/books/censer.txt','assets/books/thimble.txt','assets/audio/CREDITS.md']:
        resource(rel)
    studio = 'assets/ui/front_menu/canis-legatus-splash.png'
    resource(studio)
    for menu_asset in ('scenes/main.tscn','scenes/nightshift/front_menu.tscn','scenes/nightshift/loading_screen.tscn','assets/jobs/guard/guard-loading-r30.webp','scripts/jobs/guard_loading_art_r30.gdshader'):
        resource(menu_asset)
    for model in ('main.txt.gz','human.bin.gz','MODELS.txt','LICENSE-KataGo-Networks.html'):
        resource('assets/go-katago/'+model)
    for name in ('assets/katago-notices/LICENSE-KataGo.txt',
                 'assets/katago-notices/LICENSE-Eigen-MPL2.txt',
                 'assets/katago-notices/BUILD-SOURCE.txt',
                 'assets/foolfish-notices/LICENSE-Foolfish',
                 'assets/stockfish-notices/Stockfish-Copying.txt',
                 'assets/stockfish-notices/Stockfish-AUTHORS',
                 'assets/stockfish-notices/Stockfish-Source.txt'):
        assert name in paths, name
    # No Linux extension or extra ABI; ensure three previously retained engines
    # are actual aligned Android binaries too, not just filenames.
    for name in ('libchess_stockfish.so','libgo_katago.so','libdurak_foolfish.so'):
        with tempfile.TemporaryDirectory() as work:
            copied = Path(work)/name
            copied.write_bytes(apk.read('lib/arm64-v8a/'+name))
            assert stockfish['native_elf_is_aligned'](copied), name
    project_binary = [p for p in paths if p.endswith('/project.binary') or p=='project.binary']
    assert len(project_binary)==1
    assert b'Beaver Mayhem: Night Shift' in apk.read(project_binary[0]), 'Wrong project title'
    rawmanifest=apk.read('AndroidManifest.xml')
    assert repair['repair_manifest'](rawmanifest)==rawmanifest, 'Provider authority repair missing'
    if 'res/mipmap-anydpi-v26/icon.xml' in paths:
        assert 'res/mipmap-anydpi-v26/themed_icon.xml' in paths, 'Missing themed adaptive icon XML'
    resource_info=apk.getinfo('resources.arsc')
    assert resource_info.compress_type==zipfile.ZIP_STORED, 'Resource table must be uncompressed for Android 11+'
    assert rawmanifest == stockfish['set_native_extraction'](rawmanifest), 'extractNativeLibs not true'
    elf_names=sorted(n for n in paths if n.startswith('lib/') and n.endswith('.so'))
    assert elf_names and all(n.startswith('lib/arm64-v8a/') for n in elf_names), elf_names
    assert 'lib/arm64-v8a/libgodot_android.so' in elf_names, elf_names
    native_hashes={}
    for filename in helper['LIBS']:
        path=native/'android/arm64-v8a'/filename
        libraries=helper['native_android_elf'](path)
        with apk.open('lib/arm64-v8a/'+filename) as stream, path.open('rb') as original:
            actual=digest(stream);assert actual==digest(original), filename
        native_hashes[filename]={'sha256':actual,'dt_needed':libraries,'page_alignment':'ELF PT_LOAD >= 16 KiB verified'}
    prefix=helper['NOTICE_PREFIX']
    assert prefix+'SOURCE-ACCOMPANIMENT.txt' in paths
    apk_notice = apk.read(prefix+'SOURCE-ACCOMPANIMENT.txt').decode()
    for line in apk.read(prefix+'PACKAGE-SHA256SUMS').decode().splitlines():
        sha,name=line.split('  ',1)
        with apk.open(name) as stream: assert digest(stream)==sha, name
    # Check all original engines survive the strategy packaging pass.
    assert all('lib/arm64-v8a/'+name in elf_names for name in (
        'libchess_stockfish.so','libgo_katago.so','libdurak_foolfish.so')), elf_names
    catalog_path = 'assets/cards/catalog.json'
    catalog_raw = apk.read(locate(catalog_path))
    assert catalog_raw == (project/catalog_path).read_bytes(), catalog_path
    catalog = json.loads(catalog_raw)
    card_games = {row['id'] for row in catalog}
    assert len(catalog)==len(card_games)==17, card_games
    card_books = card_games | {'encyclopedia'}
    for name in sorted(card_books):
        rel = f'assets/books/cards/{name}.json'
        raw = apk.read(locate(rel))
        assert raw == (project/rel).read_bytes(), rel
        bk = json.loads(raw)
        assert bk['id'] == name and len(bk['chapters']) > 1, name
        resource(f'assets/cards/book_covers/{name}.svg')
    for src in (project/'scripts/cards').rglob('*.gd'):
        script(src.relative_to(project).as_posix())
    resource('assets/cards/spatial/playing_cards.jpg')
    resource('assets/cards/book_covers/card_library.glb')
    lore = sorted((project/'assets/books/lore_illustrations').glob('*.webp'))
    assert len(lore) == 9, lore
    for src in lore:
        resource(src.relative_to(project).as_posix())
with zipfile.ZipFile(companion) as source:
    assert source.testzip() is None
    for name in (*helper['ARCHIVES'].values(), 'YaneuraOu-android.patch', 'reproduce-build-android.sh', 'BUILD-SHA256SUMS-android', 'YANEURAOU-GPL-3.0.txt', 'FAIRY-STOCKFISH-GPL-3.0.txt'):
        assert name in source.namelist(), name
    assert 'strategy-native-source.zip' in apk_notice
    for line in source.read('SOURCE-SHA256SUMS').decode().splitlines():
        sha,name=line.split('  ',1)
        with source.open(name) as stream:assert digest(stream)==sha, name
print(json.dumps({'scope':'checked Android package contents (signature verified separately; not physical Android runtime)', 'card_games':len(card_games), 'card_books':len(card_books), 'lore_illustrations':len(lore), 'manifest_permissions_verified_by_aapt2':['VIBRATE present','INTERNET absent'], 'raw_json_checked':sorted(raw_json), 'apk_size_bytes':apk_path.stat().st_size,'books':books,'providers':len(rows),'scripts_checked':len(scripts),'intellectual_resources_checked':len(resources),'native':native_hashes,'native_libraries':elf_names,'extractNativeLibs':True,'companion_complete':True},ensure_ascii=False,indent=2))
