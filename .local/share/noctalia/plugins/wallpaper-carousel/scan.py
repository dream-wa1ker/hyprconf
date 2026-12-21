"""Build thumbnails and metadata. Never modifies source wallpaper files."""
import json
from pathlib import Path
import re
import subprocess
import sys
import zlib


def command(args, timeout=15):
    result = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    if result.returncode:
        raise RuntimeError(result.stderr[:180])
    return result.stdout


def scan(root, cache):
    root, cache = Path(root).expanduser(), Path(cache).expanduser()
    if not root.is_dir():
        raise ValueError('Wallpaper directory does not exist')
    cache.mkdir(parents=True, exist_ok=True)
    items, errors = [], []
    for src in sorted(root.rglob('*'), key=lambda p:str(p).lower()):
        if not src.is_file() or src.suffix.lower() not in {'.png','.jpg','.jpeg','.webp','.bmp','.avif'}:
            continue
        if any(part.startswith('.') for part in src.relative_to(root).parts):
            continue
        stat = src.stat()
        key = f'{zlib.crc32(str(src).encode()):08x}-{stat.st_mtime_ns}-{stat.st_size}'
        thumb, metadata = cache/(key+'.jpg'), cache/(key+'.json')
        try:
            if metadata.exists() and thumb.exists():
                item = json.loads(metadata.read_text())
            else:
                dimensions = command(['magick','identify','-ping','-format','%w %h',str(src)]).split()
                command(['magick',str(src),'-thumbnail','960x540>','-strip','-quality','87',str(thumb)])
                colors = command(['magick',str(thumb),'-resize','32x32!','-colors','5','-unique-colors','txt:-'])
                palette = list(dict.fromkeys(re.findall(r'#[0-9A-Fa-f]{6}(?![0-9A-Fa-f])',colors)))[:5]
                item={'path':str(src),'name':src.stem.replace('_',' ').replace('-',' '),'filename':src.name,'thumbnail':str(thumb),'width':int(dimensions[0]),'height':int(dimensions[1]),'bytes':stat.st_size,'palette':palette,'collection':str(src.parent.relative_to(root))}
                metadata.write_text(json.dumps(item))
            items.append(item)
        except (OSError,ValueError,RuntimeError,subprocess.TimeoutExpired) as exc:
            errors.append({'file':src.name,'error':str(exc)[:180]})
    return {'items':items,'errors':errors,'directory':str(root)}


if __name__=='__main__':
    try:
        print(json.dumps(scan(sys.argv[1],sys.argv[2])))
    except Exception as exc:
        print(json.dumps({'items':[],'errors':[{'error':str(exc)}]}))
        sys.exit(1)
