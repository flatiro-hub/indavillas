"""Turns the photo originals on the Mac into website sizes: python3 send.py ORIGINALS_DIR, then commit and push this branch.
Names: NNN-article.png is the cover, NNN-article-2.png and -3.png go inside the article (or just NNN.png, NNN-2.png, NNN-3.png).
Article names and alt texts come from the Gemini prompt file next to ORIGINALS_DIR.
Skips anything that is not horizontal 3:2 and at least 1200 px wide."""
import hashlib, io, json, re, sys
from pathlib import Path
from PIL import Image

# where the photo came out different from the prompt
FIXED = {"airbnb-seo-3": "Wide terrace of a large villa with a row of matching sun loungers beside the pool"}

src = Path(sys.argv[1])
out = Path(__file__).parent / "covers"
out.mkdir(exist_ok=True)
prompts = (src.parent / "IndaVillas blog photo prompts for Gemini.md").read_text()
known = {(n, k or ""): (slug, alt) for n, slug, k, alt in
         re.findall(r"^\*\*\d{3}, photo.*?`(\d{3})-([a-z0-9-]+?)(-[23])?\.png`\*\*\nScene: .*\nAlt text: (.+)$", prompts, re.M)}
assert len(known) == 641, len(known)     # 642 less the cover of 006, which is already live
alts_file = out / "alts.json"
alts = json.loads(alts_file.read_text()) if alts_file.exists() else {}
seen = {}
for f in sorted(src.iterdir()):
    if f.name.startswith("."):
        continue
    m = re.fullmatch(r"(\d{3})(?:-(?![23]\.)([a-z0-9-]+?))?(-[23])?\.(?:png|jpe?g|webp)", f.name.lower())
    key = m and (m[1], m[3] or "")
    if key not in known or m[2] not in (None, known[key][0]):
        print("SKIP", f.name, "name is not in the prompt file")
        continue
    if key in seen:
        sys.exit(f"two images for the same photo: {seen[key]} and {f.name}")
    seen[key] = f.name
    im = Image.open(f).convert("RGB")
    w, h = im.size
    if w < 1200 or abs(w / h - 1.5) > 0.03:
        print("SKIP", f.name, f"{w}x{h}, needs horizontal 3:2 and 1200+ wide")
        continue
    name = known[key][0] + key[1]
    alts[name] = FIXED.get(name, known[key][1])
    for tw, th, limit in ((1200, 800, 250_000), (800, 533, 100_000)):
        small = im.resize((tw, th), Image.LANCZOS)
        for q in (82, 76, 70, 64, 58):
            buf = io.BytesIO()
            small.save(buf, "JPEG", quality=q, optimize=True, progressive=True)
            if buf.tell() <= limit:
                break
        (out / f"{name}-{tw}.jpg").write_bytes(buf.getvalue())
        print("OK  ", f"{name}-{tw}.jpg", f"{tw}x{th}", f"{buf.tell() // 1000} KB", f"quality {q}")
alts_file.write_text(json.dumps(alts, indent=1, sort_keys=True) + "\n")
(out / "SHA256SUMS").write_text("".join(f"{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}\n" for f in sorted(out.glob("*.jpg"))))
