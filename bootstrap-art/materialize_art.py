#!/usr/bin/env python3
"""Transfer exact reviewed Night Shift overlay files via small hash-checked zstd deltas."""
import argparse,hashlib,json,os,pathlib,re,shutil,subprocess,tempfile
P=pathlib.Path
ROOTS=('assets/','scripts/','tests/','tools/','docs/')
def sha(p):
 return hashlib.file_digest(open(p,'rb'),'sha256').hexdigest()
def valid(s):
 p=pathlib.PurePosixPath(s)
 return bool(s.startswith(ROOTS) and not p.is_absolute() and '..' not in p.parts and '.git' not in p.parts and '.godot' not in p.parts and not s.endswith(('.p12','.keystore','.pem','.key')) and 'signing-private' not in s and not any(x in s for x in ('\x00','\n')))
def build(base,project,out,expected):
 out.mkdir(exist_ok=False,parents=True); (out/'blobs').mkdir()
 rows=[]
 for f in sorted(project.rglob('*')):
  if not f.is_file() or f.is_symlink():continue
  rel=f.relative_to(project).as_posix()
  if not valid(rel): continue
  b=base/rel; old=sha(b) if b.is_file() else None; new=sha(f)
  if old==new: continue
  mode='100755' if f.stat().st_mode&0o111 else '100644'
  codec='zstd';name=f'{len(rows):04d}.zst'; blob=out/'blobs'/name
  if old and f.stat().st_size>32768:
   cmd=['zstd','-q','-10','--patch-from='+str(b),str(f),'-o',str(blob)]
   z=subprocess.run(cmd,capture_output=True)
   if z.returncode==0:codec='zstd-delta'
   else:subprocess.run(['zstd','-q','-10','-f',str(f),'-o',str(blob)],check=True)
  else:subprocess.run(['zstd','-q','-10',str(f),'-o',str(blob)],check=True)
  rows.append(dict(path=rel,original_sha256=old,sha256=new,size=f.stat().st_size,mode=mode,codec=codec,blob='blobs/'+name,blob_sha256=sha(blob),blob_size=blob.stat().st_size))
 if not rows:raise RuntimeError('No changes')
 m={'version':1,'repository':'CanisLegatus/beaver-mayhem-night-shift','target':'preview/stylized-overhaul','expected_sha':expected,'files':rows}
 (out/'manifest.json').write_text(json.dumps(m,indent=2)+'\n')
 print('Art delta',len(rows),'files',sum(r['size'] for r in rows),'unpacked bytes',sum(r['blob_size'] for r in rows),'payload bytes')
def apply(manifest,overlay,repo):
 m=json.loads(manifest.read_text()); assert m['repository']=='CanisLegatus/beaver-mayhem-night-shift' and m['target']=='preview/stylized-overhaul'
 seen=set()
 for r in m['files']:
  rel=r['path'];assert valid(rel) and rel not in seen;seen.add(rel);target=repo/rel;source=overlay/r['blob'];assert source.resolve().is_relative_to(overlay.resolve()) and source.is_file() and sha(source)==r['blob_sha256'] and source.stat().st_size==r['blob_size']
  if r['original_sha256']:assert target.is_file() and sha(target)==r['original_sha256'],rel
  else:assert not target.exists(),rel
  target.parent.mkdir(parents=True,exist_ok=True)
  fd,tmp=tempfile.mkstemp(prefix='.art-',dir=target.parent);os.close(fd);tmp=P(tmp)
  try:
   cmd=['zstd','-q','-d','-f'];
   if r['codec']=='zstd-delta':cmd+=['--patch-from='+str(target)]
   else:assert r['codec']=='zstd'
   cmd += [str(source),'-o',str(tmp)];subprocess.run(cmd,check=True)
   assert tmp.stat().st_size==r['size'] and sha(tmp)==r['sha256'],rel
   tmp.chmod(0o755 if r['mode']=='100755' else 0o644);os.replace(tmp,target)
  finally:
   if tmp.exists():tmp.unlink()
 print('Applied exact art files',len(seen))
p=argparse.ArgumentParser(); subs=p.add_subparsers(dest='cmd',required=True)
a=subs.add_parser('build');a.add_argument('--base',type=P,required=True);a.add_argument('--project',type=P,required=True);a.add_argument('--out',type=P,required=True);a.add_argument('--expected',required=True)
a=subs.add_parser('apply');a.add_argument('--manifest',type=P,required=True);a.add_argument('--overlay',type=P,required=True);a.add_argument('--repo',type=P,required=True)
x=p.parse_args();build(x.base,x.project,x.out,x.expected) if x.cmd=='build' else apply(x.manifest,x.overlay,x.repo)
