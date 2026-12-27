"""Turns the cover originals on the Mac into website sizes: python3 send.py ORIGINALS_DIR, then commit and push this branch.
Skips anything that is not horizontal 3:2 and at least 1200 px wide."""
import io, re, sys
from pathlib import Path
from PIL import Image

out = Path(__file__).parent / "covers"
out.mkdir(exist_ok=True)
seen = {}
for f in sorted(Path(sys.argv[1]).iterdir()):
    m = re.fullmatch(r"(\d{3})-([a-z0-9-]+)\.(png|jpe?g|webp)", f.name.lower())
    if not m:
        if not f.name.startswith("."):
            print("SKIP", f.name, "name is not NNN-article-name")
        continue
    if m[1] in seen:
        sys.exit(f"two images numbered {m[1]}: {seen[m[1]]} and {f.name}")
    seen[m[1]] = f.name
    im = Image.open(f).convert("RGB")
    w, h = im.size
    if w < 1200 or abs(w / h - 1.5) > 0.03:
        print("SKIP", f.name, f"{w}x{h}, needs horizontal 3:2 and 1200+ wide")
        continue
    for tw, th, limit in ((1200, 800, 250_000), (800, 533, 100_000)):
        small = im.resize((tw, th), Image.LANCZOS)
        for q in (82, 76, 70, 64, 58):
            buf = io.BytesIO()
            small.save(buf, "JPEG", quality=q, optimize=True, progressive=True)
            if buf.tell() <= limit:
                break
        (out / f"{m[2]}-{tw}.jpg").write_bytes(buf.getvalue())
        print("OK  ", f"{m[2]}-{tw}.jpg", f"{tw}x{th}", f"{buf.tell() // 1000} KB", f"quality {q}")
