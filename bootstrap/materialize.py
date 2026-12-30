#!/usr/bin/env python3
"""Create or materialize an exact Night Shift repository snapshot, without copying git history.

The one-shot importer never executes upstream code. Only explicitly listed regular files
are copied from the commit-pinned tarball and every copied byte is SHA256 verified.
"""
from pathlib import Path, PurePosixPath
import argparse, hashlib, json, os, re, shutil, stat, struct, tarfile

SOURCE_REPO = "CanisLegatus/beaver-mayhem-topdown"
SOURCE_COMMIT = "f04068215361fd4e663553bc6e6b53b9702c6d19"
SOURCE_PREFIX = "beaver-mayhem-topdown-" + SOURCE_COMMIT
TARGET_REPO = "CanisLegatus/beaver-mayhem-night-shift"

# This is a second line of defense, not the source selector. The manifest is the
# exact per-file allowlist; explicit absent directories cannot accidentally ship.
DENIED_PREFIXES = (
    "scripts/world/", "scripts/strategy/", "scripts/transit/",
    "scripts/social_dialogue/", "scripts/investigation/", "scripts/combat/",
    "scripts/basement/", "assets/world30/", "assets/city30/",
    "assets/district_beaver/", "assets/district_frontier/",
    "assets/district_hamlet/", "assets/district_outcast/",
    "assets/district_streets/", "assets/district_world/",
    "assets/metro/", "assets/metro_consists/", "assets/port/",
    "assets/dialogue/", "assets/transit/", "assets/basement/",
    "scripts/jobs/fashion/", "scripts/jobs/maritime/",
    "scripts/jobs/mining/", "scripts/jobs/port_hub/",
    "assets/jobs/fashion/", "assets/jobs/port_hub/",
)
DENIED_FILES = {
    "scripts/game.gd", "scripts/game.gd.uid",
    "scripts/jobs/board.gd", "scripts/jobs/board.gd.uid",
    "scripts/jobs/screen.gd", "scripts/jobs/screen.gd.uid",
    "scenes/port_city_entry_preview.tscn", "scenes/port_hub_preview.tscn",
}
# Top-level only (do not exclude a legitimate resource by a loose substring).
IGNORED_TOP = {".git", ".godot", ".venv", "build", "dist", "out", ".cache", ".pytest_cache"}
IGNORED_COMPONENTS = {".git", ".godot", "__pycache__", ".pytest_cache", ".DS_Store"}
MAX_GIT_BLOB = 100 * 1024 * 1024
HEX64 = re.compile(r"[0-9a-f]{64}")
HEX40 = re.compile(r"[0-9a-f]{40}")


def safe_path(value):
    if not isinstance(value, str) or not value or value.startswith("/") or "\\" in value or any(ord(c)<32 or ord(c)==127 for c in value):
        raise ValueError(f"unsafe path: {value!r}")
    p = PurePosixPath(value)
    if p.as_posix() != value or not p.parts or any(x in (".", "..") for x in p.parts):
        raise ValueError(f"unsafe path: {value!r}")
    if any(x in IGNORED_COMPONENTS for x in p.parts):
        raise ValueError(f"reserved path: {value!r}")
    return p


def check_game_path(value):
    p = safe_path(value)
    if p.parts[0] in ("bootstrap",):
        raise ValueError(f"bootstrap metadata not game file: {value}")
    if any(value.startswith(x) for x in DENIED_PREFIXES) or value in DENIED_FILES:
        raise ValueError(f"excluded global subsystem: {value}")
    # Guard-only job runtime; no unrelated profession code or assets. The
    # check-in terminal model is an exact shared asset from mining, not runtime.
    if value.startswith("scripts/jobs/"):
        rel=value.removeprefix("scripts/jobs/")
        if not (rel.startswith(("guard_","zhuchka_","freecell","guides/")) or rel in ("shift_check_in.gd","shift_check_in.gd.uid")):
            raise ValueError(f"unrelated profession script: {value}")
    if value.startswith("assets/jobs/") and not value.startswith("assets/jobs/guard/") and value not in (
        "assets/jobs/mining/check-in-terminal.glb","assets/jobs/mining/check-in-terminal.glb.import"):
        raise ValueError(f"unrelated profession asset: {value}")
    if value.startswith("assets/audio/jobs/") and not value.startswith("assets/audio/jobs/guard/"):
        raise ValueError(f"unrelated profession sound: {value}")
    return p


def hash_file(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def file_record(path, value):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"not a regular file: {path}")
    if info.st_size > MAX_GIT_BLOB:
        raise ValueError(f"GitHub blob limit exceeded: {path} ({info.st_size})")
    return {"path": value, "size": info.st_size, "sha256": hash_file(path),
            "mode": "100755" if info.st_mode & 0o111 else "100644"}


def candidate_paths(root):
    for folder, dirs, files in os.walk(root, followlinks=False):
        rel_folder = Path(folder).relative_to(root)
        dirs[:] = sorted(d for d in dirs if d not in IGNORED_COMPONENTS
                         and not (rel_folder == Path(".") and d in IGNORED_TOP))
        for d in dirs:
            if (Path(folder) / d).is_symlink():
                raise ValueError(f"symlink directory: {Path(folder)/d}")
        for name in sorted(files):
            if name in IGNORED_COMPONENTS or name.endswith((".pyc", ".pyo", ".apk", ".aab")):
                continue
            p = Path(folder) / name
            yield p.relative_to(root).as_posix(), p


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def glb_image_outputs(project, paths):
    """Prove Godot-extracted images by filename and exact bytes from embedded GLB."""
    outputs={}
    for value, path in paths:
        if path.suffix.lower()!=".glb": continue
        try:
            with path.open("rb") as f:
                magic,version,length=struct.unpack("<4sII",f.read(12))
                if magic!=b"glTF" or version!=2 or length!=path.stat().st_size: continue
                count,kind=struct.unpack("<I4s",f.read(8))
                if kind!=b"JSON": continue
                doc=json.loads(f.read(count))
                binary_count,binary_kind=struct.unpack("<I4s",f.read(8))
                if binary_kind!=b"BIN\x00": continue
                binary_offset=f.tell()
                for image in doc.get("images",[]):
                    name=image.get("name")
                    if not isinstance(name,str) or not name or Path(name).name!=name: continue
                    ext={"image/png":".png","image/jpeg":".jpg"}.get(image.get("mimeType"))
                    if ext is None or "bufferView" not in image: continue
                    view=doc["bufferViews"][image["bufferView"]]
                    if view["buffer"]!=0: continue
                    offset=view.get("byteOffset",0); size=view["byteLength"]
                    if offset+size>binary_count: continue
                    f.seek(binary_offset+offset); data=f.read(size)
                    rel=(Path(value).parent/(path.stem+"_"+name+ext)).as_posix()
                    outputs[rel]=hashlib.sha256(data).hexdigest()
        except (OSError,ValueError,TypeError,KeyError,IndexError,struct.error): continue
    return outputs


def clean_paths(source,project,paths,preserve):
    """Keep authored inputs; omit only independently identified regenerated files."""
    refs=set();uids=set();changed=[]
    lookup=dict(paths)
    for value,path in paths:
        if path.suffix.lower() not in (".gd",".tscn",".tres",".godot",".cfg",".gdshader"): continue
        try: text=path.read_text(encoding="utf-8")
        except UnicodeDecodeError: continue
        refs.update(re.findall(r'res://([^"\'\s]+)',text));uids.update(re.findall(r'uid://[a-z0-9]+',text))
    retained=set()
    extraction=project/"EXTRACTION.json"
    if extraction.exists():
        data=json.loads(extraction.read_text(encoding="utf-8"))
        retained=set(data.get("retained_files",[]))
    embedded=glb_image_outputs(project,paths)
    drop=set()
    for value,path in paths:
        if value in preserve or value in retained or value in refs or (source/value).is_file(): continue
        # A generated texture can be dropped only when its byte content is exactly
        # an embedded image in a retained GLB with the expected extraction filename.
        if embedded.get(value)==hash_file(path):
            drop.add(value);changed.append({"path":value,"reason":"identical embedded GLB image; regenerated"})
    selected=[]
    for value,path in paths:
        if value in drop: continue
        if value in preserve:
            selected.append((value,path));continue
        upstream=source/value
        if value.endswith(".import"):
            base=value[:-7]
            if base in drop:
                changed.append({"path":value,"reason":"sidecar for generated GLB image"});continue
            base_path=lookup.get(base)
            upstream_base=source/base
            if upstream.is_file() and base_path and upstream_base.is_file() and hash_file(base_path)==hash_file(upstream_base):
                # Exact source settings are valid for tested upstream export; retain
                # them rather than an incidental Godot 4.8 reimport rewrite.
                if hash_file(path)!=hash_file(upstream):
                    candidate_uids=set(re.findall(r'uid://[a-z0-9]+',path.read_text(encoding="utf-8")))
                    upstream_uids=set(re.findall(r'uid://[a-z0-9]+',upstream.read_text(encoding="utf-8")))
                    if not (candidate_uids-upstream_uids)&uids:
                        selected.append((value,upstream));changed.append({"path":value,"reason":"restored exact upstream import settings"});continue
            if not upstream.exists() and base_path and upstream_base.is_file():
                candidate_uids=set(re.findall(r'uid://[a-z0-9]+',path.read_text(encoding="utf-8")))
                if not candidate_uids&uids:
                    changed.append({"path":value,"reason":"new sidecar for original asset; regenerated"});continue
        if value.endswith(".uid") and not upstream.exists() and value not in retained:
            base=value[:-4]
            candidate_uids=set(re.findall(r'uid://[a-z0-9]+',path.read_text(encoding="utf-8")))
            if (source/base).is_file() and not candidate_uids&uids:
                changed.append({"path":value,"reason":"unreferenced UID for original script; regenerated"});continue
        selected.append((value,path))
    return selected,changed


def generate(args):
    source, project, dest = map(Path,(args.source,args.project,args.dest))
    if not HEX40.fullmatch(args.expected_main):
        raise ValueError("--expected-main must be exact 40-character git SHA")
    if dest.exists() and any(dest.iterdir()):
        raise ValueError("staging directory must be new or empty")
    overlay = dest / "overlay"
    overlay.mkdir(parents=True)
    files=[]; deferred=[]; total=0; reused=0
    paths=list(candidate_paths(project))
    clean_report=[]
    if args.clean_godot_imports:
        paths,clean_report=clean_paths(source,project,paths,set(args.preserve))
    for value, path in paths:
        check_game_path(value)
        record=file_record(path,value)
        if value.startswith(".github/workflows/") and not args.include_workflows:
            deferred.append(record)
            staged = dest/"deferred"/value
            staged.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(path,staged)
            os.chmod(staged, 0o755 if record["mode"]=="100755" else 0o644)
            continue
        upstream=source/value
        if upstream.is_file() and not upstream.is_symlink() and upstream.stat().st_size==record["size"] and hash_file(upstream)==record["sha256"]:
            record["origin"]="source"; reused+=record["size"]
        else:
            record["origin"]="overlay"
            staged=overlay/value
            staged.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(path,staged)
            os.chmod(staged,0o755 if record["mode"]=="100755" else 0o644)
        total+=record["size"];files.append(record)
    files.sort(key=lambda x:x["path"]);deferred.sort(key=lambda x:x["path"])
    manifest={"version":1,"source_repo":SOURCE_REPO,"source_commit":SOURCE_COMMIT,
              "target_repo":TARGET_REPO,"expected_main":args.expected_main,
              "files":files,"deferred_workflows":deferred}
    write_json(dest/"manifest.json",manifest)
    if clean_report: write_json(dest/"clean_report.json",clean_report)
    print(f"Manifest: {len(files)} files, {total} bytes, reused source: {reused} bytes, overlay: {total-reused} bytes, deferred workflows: {len(deferred)}")
    if not files: raise ValueError("empty manifest")


def read_manifest(path):
    m=json.loads(Path(path).read_text(encoding="utf-8"))
    if m.get("version")!=1 or m.get("source_repo")!=SOURCE_REPO or m.get("source_commit")!=SOURCE_COMMIT or m.get("target_repo")!=TARGET_REPO or not isinstance(m.get("expected_main"),str) or not HEX40.fullmatch(m["expected_main"]):
        raise ValueError("manifest identity/lease mismatch")
    files=m.get("files")
    if not isinstance(files,list) or not files: raise ValueError("invalid or empty files")
    seen=set()
    for r in files:
        p=check_game_path(r["path"])
        if r["path"] in seen or any(str(parent) in seen for parent in p.parents):
            raise ValueError(f"duplicate or conflict: {r['path']}")
        seen.add(r["path"])
        if r["origin"] not in ("source","overlay") or r["mode"] not in ("100644","100755") or not isinstance(r["sha256"],str) or not HEX64.fullmatch(r["sha256"]) or type(r["size"]) is not int or not 0<=r["size"]<=MAX_GIT_BLOB:
            raise ValueError(f"malformed record: {r}")
    # Reject parent file collisions regardless of input sort.
    for value in seen:
        if any(str(p) in seen for p in PurePosixPath(value).parents):
            raise ValueError(f"path collision: {value}")
    deferred=m.get("deferred_workflows",[])
    if not isinstance(deferred,list): raise ValueError("malformed deferred_workflows")
    for d in deferred:
        p=safe_path(d["path"])
        if not str(p).startswith(".github/workflows/") or d["path"] in seen: raise ValueError("invalid deferred workflow")
    return m


def write_checked(stream,dest,r):
    dest.parent.mkdir(parents=True,exist_ok=True)
    h=hashlib.sha256(); size=0
    with dest.open("xb") as out:
        while True:
            buf=stream.read(1024*1024)
            if not buf: break
            size+=len(buf)
            if size>r["size"]: raise ValueError(f"oversized file: {r['path']}")
            h.update(buf);out.write(buf)
    if size!=r["size"] or h.hexdigest()!=r["sha256"]:
        raise ValueError(f"file hash or length mismatch: {r['path']}")
    os.chmod(dest,0o755 if r["mode"]=="100755" else 0o644)


def apply(args):
    m=read_manifest(args.manifest)
    out=Path(args.out)
    if out.exists() and (out.is_symlink() or any(out.iterdir())): raise ValueError("output must be new or empty")
    out.mkdir(parents=True,exist_ok=True)
    files={r["path"]:r for r in m["files"]}
    needed={p:r for p,r in files.items() if r["origin"]=="source"}
    with tarfile.open(args.archive,"r|gz") as tar:
        seen=set()
        for member in tar:
            prefix=SOURCE_PREFIX+"/"
            if member.name==SOURCE_PREFIX: continue
            if not member.name.startswith(prefix):
                raise ValueError(f"unexpected archive root: {member.name}")
            value=member.name[len(prefix):]
            if value not in needed: continue
            if value in seen: raise ValueError(f"duplicate archive member: {value}")
            seen.add(value)
            if not member.isfile() or member.size!=needed[value]["size"]:
                raise ValueError(f"invalid source member: {value}")
            with tar.extractfile(member) as stream:
                write_checked(stream,out/value,needed[value])
        if set(needed)!=seen: raise ValueError(f"missing source files: {sorted(set(needed)-seen)}")
    overlay=Path(args.overlay)
    for p,r in files.items():
        if r["origin"]!="overlay": continue
        source=overlay/p
        if not source.is_file() or source.is_symlink() or any((overlay/q).is_symlink() for q in PurePosixPath(p).parents):
            raise ValueError(f"invalid overlay file: {p}")
        with source.open("rb") as stream:
            write_checked(stream,out/p,r)
    verify(m,out)
    print(f"Materialized {len(files)} exact files from commit {SOURCE_COMMIT}")


def verify(m,out):
    expected={r["path"]:r for r in m["files"]}
    actual=dict(candidate_paths(out))
    if set(expected)!=set(actual):
        raise ValueError(f"materialized path set mismatch: missing={sorted(set(expected)-set(actual))}; extra={sorted(set(actual)-set(expected))}")
    for value,path in actual.items():
        record=file_record(path,value)
        if any(record[k]!=expected[value][k] for k in ("path","size","sha256","mode")):
            raise ValueError(f"materialized mismatch: {value}")
    # Project identity and bootstrap entrypoint are verified independently of hashes.
    project=(out/"project.godot").read_text(encoding="utf-8")
    if not re.search(r'(?m)^config/name\s*=\s*"Beaver Mayhem: Night Shift"\s*$',project):
        raise ValueError("standalone Godot identity is missing")
    mscene=re.search(r'(?m)^run/main_scene\s*=\s*"res://([^"\n]+)"',project)
    if not mscene or mscene.group(1) not in expected:
        raise ValueError("standalone main scene missing")
    for path in expected:
        check_game_path(path)
    print("Verified exact output path set, SHA256 hashes, modes, and standalone identity")


def main():
    parser=argparse.ArgumentParser(description=__doc__);sub=parser.add_subparsers(dest="command",required=True)
    g=sub.add_parser("generate");g.add_argument("--source",required=True);g.add_argument("--project",required=True);g.add_argument("--dest",required=True);g.add_argument("--expected-main",required=True);g.add_argument("--include-workflows",action="store_true");g.add_argument("--clean-godot-imports",action="store_true");g.add_argument("--preserve",action="append",default=[]);g.set_defaults(fn=generate)
    a=sub.add_parser("apply");a.add_argument("--manifest",required=True);a.add_argument("--archive",required=True);a.add_argument("--overlay",required=True);a.add_argument("--out",required=True);a.set_defaults(fn=apply)
    v=sub.add_parser("verify");v.add_argument("--manifest",required=True);v.add_argument("--out",required=True);v.set_defaults(fn=lambda args:verify(read_manifest(args.manifest),Path(args.out)))
    args=parser.parse_args();args.fn(args)


if __name__=="__main__": main()
