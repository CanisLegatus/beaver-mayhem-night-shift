#!/usr/bin/env python3
"""Archive license-bearing upstream inputs and the exact local FoolFish source."""
from pathlib import Path
import hashlib,sys,zipfile
project,cache,katago,out = map(Path,sys.argv[1:])
inputs = {}
for filename, sha in (
    ('katago-1.18.0.tgz','e6deda07ba926d9813bfcb56eac78f207fc206caff93fbaddc139a1f599d1827'),
    ('eigen-3.4.0.tgz','8586084f71f9bde545ee7fa6d00288b264a2b7ac3607b974e54d13e7162c1c72'),
):
    f=cache/filename
    with f.open('rb') as stream:
        assert hashlib.file_digest(stream,'sha256').hexdigest()==sha, filename
    inputs['KataGo-Eigen/'+filename] = f
for filename in ('LICENSE-KataGo.txt','LICENSE-Eigen-MPL2.txt','BUILD-SOURCE.txt'):
    inputs['KataGo-Eigen/'+filename] = katago/filename
inputs['KataGo-Eigen/build-katago-android.sh'] = project/'tools/go/build-katago-android.sh'
for f in (project/'native/foolfish').rglob('*'):
    if not f.is_file(): continue
    rel=f.relative_to(project/'native/foolfish')
    if any(segment in {'target','bin','.git','__pycache__'} for segment in rel.parts): continue
    inputs['FoolFish/'+rel.as_posix()] = f
assert all('FoolFish/'+name in inputs for name in ('Cargo.toml','Cargo.lock','NOTICE.txt','LICENSE-Foolfish'))
inputs['FoolFish/build-foolfish.sh'] = project/'tools/release/build-foolfish.sh'
with zipfile.ZipFile(out,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=3) as bundle:
    rows=[]
    for name,file in sorted(inputs.items()):
        with file.open('rb') as stream: sha=hashlib.file_digest(stream,'sha256').hexdigest()
        bundle.write(file,name)
        rows.append(f'{sha}  {name}')
    bundle.writestr('SOURCE-SHA256SUMS','\n'.join(rows)+'\n')
with zipfile.ZipFile(out) as bundle:
    assert not bundle.testzip()
print(f'Verified other native source archive: {len(inputs)} files')
