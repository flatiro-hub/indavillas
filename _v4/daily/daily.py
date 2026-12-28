"""Helpers for run.sh.   daily.py mtimes | cover | pick | prompt NAME | shots | check | guard | selftest"""
import datetime as dt
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "_v4"))
import blog  # noqa: E402

HERE = pathlib.Path(__file__).parent
SHOTS = ROOT / ".git" / "daily-shots"       # inside .git so it never counts as a change
TODAY = os.environ.get("BLOG_DATE") or dt.date.today().isoformat()
# The full posting plan stays on the server, outside this public repo. topics.json is only the fallback.
PLAN = pathlib.Path.home() / "indavillas-topics.json"


def topics():
    return json.loads((PLAN if PLAN.exists() else HERE / "topics.json").read_text())


def live_pages(urls):
    """The plan links articles by their planned order; keep only the ones that are published by now."""
    return [u for u in urls if (ROOT / u.strip("/") / "index.html").exists()]


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, check=True, capture_output=True, text=True).stdout


def mtimes():
    """A fresh clone stamps every file with today; the sitemap and ?v= stamps need the real change dates."""
    seen, when = set(), 0
    for line in git("-c", "core.quotePath=false", "log", "--format=@%ct", "--name-only").splitlines():
        if line.startswith("@"):
            when = int(line[1:])
        elif line and line not in seen:
            seen.add(line)
            if (ROOT / line).is_file():
                os.utime(ROOT / line, (when, when))


def pick():
    """The first topic in the plan that is not published yet and whose cover and two photos have arrived."""
    posts = [p for p in blog.load() if p["slug"] not in new_slugs()]
    if any(p["date"] == TODAY for p in posts):
        return None
    done = {p["slug"] for p in posts}
    for t in topics():
        if t["slug"] in done or not has_photos(t["slug"]):
            continue
        n = max(int(p["n"]) for p in posts) + 1
        t = {**t, "live": live_pages(t["live"])}
        if t.get("link_from"):
            older = live_pages(t.pop("link_from"))[:3]
            if older:
                t["scope"] += " Where it reads naturally, put the links into this article in these older ones: " + ", ".join(older) + "."
        alts = json.loads(sent("alts.json"))
        t |= {f"photo{i}": "{{img:%s-%d|%s}}" % (t["slug"], i, alts[f"{t['slug']}-{i}"]) for i in (2, 3)}
        text = {k: ", ".join(v) if isinstance(v, list) else v for k, v in t.items()}
        return {**text, "today": TODAY, "file": f"_v4/blog/{n:02d}-{t['slug']}.html", "shots": str(SHOTS)}
    return None


def photo_files(slug):
    """Name on the blog-covers branch: name on the site. The cover, and two photos for inside the article."""
    return {f"{slug}{n}-{w}.jpg": f"{'in-' if n else ''}{slug}{n}-{w}.jpg" for n in ("", "-2", "-3") for w in (800, 1200)}


def has_photos(slug):
    return all((blog.IMG / f).exists() for f in photo_files(slug).values())


def sent(path):
    return subprocess.run(["git", "show", f"origin/blog-covers:covers/{path}"], cwd=ROOT, check=True, capture_output=True).stdout


def cover():
    """Copies the photos the Mac sent (branch blog-covers) for the next topic that has all three, checking each checksum."""
    sums = dict(reversed(line.split()) for line in sent("SHA256SUMS").decode().splitlines())
    done = {p["slug"] for p in blog.load()}
    for t in topics():
        names = photo_files(t["slug"])
        if t["slug"] in done or not all(n in sums for n in names):
            continue
        files = {n: sent(n) for n in names}
        if any(hashlib.sha256(data).hexdigest() != sums[n] for n, data in files.items()):
            raise SystemExit(f"photo damaged: {t['slug']}")
        for n, data in files.items():
            (blog.IMG / names[n]).write_bytes(data)
        return      # one topic per run: only today's article may bring photos


def changed():
    return [line[3:] for line in git("status", "--porcelain", "-uall").splitlines()]


def new_slugs():
    return {pathlib.Path(line[3:]).stem.split("-", 1)[1] for line in git("status", "--porcelain", "-uall").splitlines()
            if line.startswith("??") and line[3:].startswith("_v4/blog/")}


def plain(markup):
    return re.sub(r"\s+", " ", blog.text_of(markup)).strip()


def problems(p, posts, raw, t):
    out = []
    body = p["body"]
    faq = " ".join(q + " " + a for q, a in p.get("faq", []))
    text = blog.text_of(" ".join([p["title"], p["seo"], p["desc"], p["lede"], *p["key"], body, faq]))
    count = len(blog.text_of(" ".join([p["lede"], *p["key"], blog.expand(body), faq])).split())
    if count < 2500:
        out.append(f"{count} words, needs 2,500")
    named = len(re.findall("IndaVillas", blog.text_of(" ".join([p["lede"], *p["key"], body, faq]))))
    if not 1 <= named <= 5:
        out.append(f"IndaVillas is named {named} times, needs 1 to 5")
    defs = [plain(d) for d in re.findall(r"</h2>\s*<p>(.*?)</p>", body, re.S)]
    if not any(40 <= len(d.split()) <= 60 and re.match(r"(An? |The )?[\w' ]{3,60}? is ", d) for d in defs):
        out.append("no definition of 40 to 60 words ('[Term] is ...') straight under an h2")
    if not re.search(r"\{\{(tip|warn|note):", body):
        out.append("no callout")
    if "<table" not in body or "<th" not in body:
        out.append("no comparison table")
    if not re.search(r"\{\{(analysis|audit|calc|pricing)\}\}", body):
        out.append("no call to action")
    if re.search(r"<h[23](?![^>]*\sid=)", body):
        out.append("a heading has no id, so it is missing from the contents list")
    words = set(re.findall(r"[a-z0-9]+", t["keyword"].lower()))
    need = len(words) if len(words) <= 6 else round(len(words) * 0.7)     # a long question cannot fit word for word
    for name, where in (("title or lede", [p["title"] + " " + p["lede"]]), ("search title or description", [p["seo"] + " " + p["desc"]]),
                        ("an h2", re.findall(r"<h2[^>]*>(.*?)</h2>", body))):
        if not any(len(words & set(re.findall(r"[a-z0-9]+", blog.text_of(w).lower()))) >= need for w in where):
            out.append(f"the words of '{t['keyword']}' are not in {name}")
    figs = re.findall(r"\{\{fig:([a-z0-9-]+)\|([^|}]+)\|", body)
    mine = [n for n, alt in figs if n.startswith(t["slug"] + "-") and len(alt) > 30]
    if len(set(mine)) < 3:
        out.append("fewer than 3 own figures with alt text")
    if sorted({f"{n}.svg" for n, _ in figs if n.startswith(t["slug"] + "-")}) != sorted(f.name for f in blog.IMG.glob(f"{t['slug']}-*.svg")):
        out.append("figure files and figures in the text do not match")
    for f in blog.IMG.glob(f"{t['slug']}-*.svg"):
        out += [f"{f.name}: {e}" for e in svg_problems(f.read_text())]
    if p["hero"] != {"img": t["slug"], "alt": t["alt"], "wide": True}:
        out.append("hero differs from the brief")
    if not set(re.findall(r"/[a-z0-9/-]+/", t["pages"] + " " + t["live"])) <= set(re.findall(r'href="([^"#?]+)', raw)):
        out.append(f"must link to {t['pages']} and {t['live']}")
    if re.search("[\u2013\u2014]", raw):
        out.append("em or en dash")
    if re.search(r"<\s*(script|style|iframe|object|embed|form|link|meta|base|svg)\b|\son\w+\s*=|javascript:", raw, re.I):
        out.append("markup that is not allowed")
    if len(p.get("faq", [])) < 3:
        out.append("fewer than 3 FAQ entries")
    if len(p.get("sources", [])) < 3:
        out.append("fewer than 3 sources")
    if len(p["seo"]) > 65 or len(p["desc"]) > 170:
        out.append("search title or description too long")
    if p.get("featured"):
        out.append("must not be featured")
    if sorted(re.findall(r"\{\{img:[^}]*\}\}", body)) != [t["photo2"], t["photo3"]]:
        out.append(f"must hold exactly these two photos, once each: {t['photo2']} and {t['photo3']}")
    for name in re.findall(r"\{\{img:([a-z0-9-]+)\|", body):
        if not (blog.IMG / f"in-{name}-1200.jpg").exists():
            out.append(f"photo missing: {name}")
    links = re.findall(r'href="([^"]+)"', raw)
    inside = [u for u in links if u.startswith("/")]
    if len(set(inside)) < 4:
        out.append("fewer than 4 internal links")
    slugs = {q["slug"] for q in posts}
    for u in inside:
        path = u.split("#")[0].split("?")[0]
        m = re.fullmatch(r"/blog/([^/]+)/", path)
        if not (m and m.group(1) in slugs or not m and (ROOT / path.strip("/") / "index.html").exists()):
            out.append(f"broken internal link: {u}")
    for u in links + [s[1] for s in p.get("sources", [])]:
        if not u.startswith(("/", "#", "https://")):
            out.append(f"link is not https: {u}")
    if "lorem ipsum" in text.lower() or "TODO" in text:
        out.append("placeholder text")
    return out


SVG_TAGS = {"svg", "title", "rect", "circle", "ellipse", "line", "path", "polyline", "polygon", "g", "text", "tspan", "defs", "marker"}


def svg_problems(raw):
    """Browsers open the figures directly, so nothing in them may run or load anything."""
    if "<!" in raw or "<?" in raw:
        return ["only plain SVG elements are allowed"]
    try:
        root = ET.fromstring(raw)
    except ET.ParseError as e:
        return [f"not valid SVG: {e}"]
    out = []
    for el in root.iter():
        tag = el.tag.replace("{http://www.w3.org/2000/svg}", "")
        if tag not in SVG_TAGS:
            out.append(f"<{tag}> is not allowed")
        if any(k.lower().startswith("on") or k.lower().endswith("href") or k == "style" or "url(" in v.replace("url(#", "") for k, v in el.attrib.items()):
            out.append(f"<{tag}> has an attribute that is not allowed")
    box = re.fullmatch(r"0 0 1200 (\d+)", root.get("viewBox", ""))
    if not box:
        return out + ['viewBox must be "0 0 1200 H"']
    for el in root.iter("{http://www.w3.org/2000/svg}text"):
        try:
            size, x = float(el.get("font-size", "0")), float(el.get("x", "0"))
        except ValueError:
            out.append("text needs a plain number for x and font-size")
            continue
        line = max([el.text or "", *(c.text or "" for c in el)], key=len)
        wide = len(line) * size * 0.44
        left = {"middle": x - wide / 2, "end": x - wide}.get(el.get("text-anchor"), x)
        if size < 16:
            out.append(f"text under 16: {line[:40]}")
        if (left < 0 or left + wide > 1200) and not el.get("transform"):
            out.append(f"text runs off the edge: {line[:40]}")
    return out


def shots(t):
    """Pictures of the figures, so the reviewer can look at them."""
    SHOTS.mkdir(exist_ok=True)
    for old in SHOTS.iterdir():
        old.unlink()
    for f in blog.IMG.glob(f"{t['slug']}-*.svg"):
        box = re.search(r'viewBox="0 0 1200 (\d+)"', f.read_text())
        if box:
            subprocess.run([blog.CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--window-size=1200,{box[1]}",
                            f"--screenshot={SHOTS / (f.stem + '.png')}", f.as_uri()], check=True, capture_output=True, timeout=60)


def only_links_added(file, slug):
    """An older article may only gain links to the new one: without them it must be the same as before."""
    now, n = re.subn(rf'<a href="/blog/{slug}/">((?:(?!</?a\b).)*?)</a>', r"\1", (ROOT / file).read_text())
    meta, _, _ = (ROOT / file).read_text().partition("-->")
    return n > 0 and f"/blog/{slug}/" not in meta and now == git("show", f"HEAD:{file}")


def dead(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        urllib.request.urlopen(req, timeout=20).close()
    except urllib.error.HTTPError as e:
        # many sites answer scripts with 403 or 429: not proof of a dead link
        if e.code not in (404, 410):
            return False
        # some (ftc.gov) answer this server with 404 for every page: if the home page does too, it proves nothing
        home = urllib.parse.urljoin(url, "/")
        return url == home or not dead(home)
    except (OSError, ValueError):
        return True
    return False


def allowed(t):
    slug = re.escape(t["slug"])
    return re.compile(rf"{re.escape(t['file'])}|v4/img/blog/({slug}-([a-z0-9-]+\.svg|(800|1200)\.jpg)|in-{slug}-[23]-(800|1200)\.jpg)")


def check(t):
    if not (ROOT / t["file"]).exists():
        raise SystemExit(f"{t['file']} was not written")
    out = []
    older = [f for f in changed() if not allowed(t).fullmatch(f)]
    out += [f"{f} may not be changed, except to turn existing words into a link to the new article"
            for f in older if not (re.fullmatch(r"_v4/blog/\d{2,3}-[a-z0-9-]+\.html", f) and f"?? {f}" not in git("status", "--porcelain", "-uall")
                                   and only_links_added(f, t["slug"]))]
    if not 1 <= len(older) <= 3:
        out.append(f"{len(older)} older articles link to it, needs 1 to 3")
    posts = blog.load()
    p = next(q for q in posts if q["file"] == pathlib.Path(t["file"]).name)
    raw = (ROOT / t["file"]).read_text()
    out += problems(p, posts, raw, t)
    if p["slug"] != t["slug"] or p["title"] != t["title"] or p["date"] != TODAY or p["updated"] != TODAY:
        out.append("slug, title or date differs from the brief")
    urls = {u for u in re.findall(r'href="(https://[^"]+)"', raw)} | {s[1] for s in p.get("sources", [])}
    out += [f"dead link: {u}" for u in sorted(urls) if dead(u)]
    if out:
        raise SystemExit("\n".join(f"- {o}" for o in out))


def expected(t):
    return re.compile(rf"{allowed(t).pattern}|_v4/blog/\d{{2,3}}-[a-z0-9-]+\.html|blog/([a-z0-9-]+/)?(index\.html|feed\.xml)|sitemap\.xml|"
                    rf"llms\.txt|v4/img/blog/og-{re.escape(t['slug'])}\.jpg")


def guard(t):
    """After the build, only the article, its pictures, links in older articles and blog output may have changed."""
    bad = [f for f in changed() if not expected(t).fullmatch(f)]
    if bad or not (blog.IMG / f"og-{t['slug']}.jpg").exists():
        raise SystemExit(f"not published: unexpected files {bad} or share image missing")


def selftest():
    posts = blog.load()
    p = next(q for q in posts if q["slug"] == "airbnb-superhost")
    raw = (blog.SRC / p["file"]).read_text()
    t = {"slug": "airbnb-superhost", "keyword": "airbnb superhost", "alt": p["hero"]["alt"], "pages": "", "live": "", "photo2": "{{img:a-2|x}}", "photo3": "{{img:a-3|x}}"}
    ours = ("own figures", "do not match", "hero differs", "definition", "named", "two photos")     # rules newer than that article
    left = [f for f in problems(p, posts, raw, t) if not any(o in f for o in ours)]
    assert left == [], left
    bad = dict(p, faq=[], sources=[], body=p["body"][:500] + "<h2>x</h2>")
    found = problems(bad, posts, raw + '<a href="/nope/">x</a><script>\u2014', dict(t, keyword="ski chalet"))
    for want in ("words, needs", "em or en dash", "markup", "FAQ", "sources", "broken internal link", "no callout", "comparison table",
                 "call to action", "no id", "ski chalet", "two photos"):
        assert any(want in f for f in found), (want, found)
    both = dict(p, body=p["body"] + t["photo3"] + t["photo2"])
    both["body"] = re.sub(r"\{\{img:(?!a-)[^}]*\}\}", "", both["body"])
    assert not any("two photos" in f for f in problems(both, posts, raw, t))
    svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 600">{}</svg>'
    assert svg_problems(svg.format('<text x="50" y="50" font-size="20">Fine</text>')) == []
    for evil in ("<script>1</script>", '<rect onload="x"/>', '<text x="1100" y="9" font-size="30">far too long to fit</text>',
                 '<rect fill="url(https://x.y)"/>', '<text x="9" y="9" font-size="9">tiny</text>', "<!DOCTYPE x>"):
        assert svg_problems(svg.format(evil)), evil
    for f in ("superhost-gap", "superhost-quarters"):
        assert svg_problems((blog.IMG / f"{f}.svg").read_text()) == [], f
    t["file"] = "_v4/blog/120-airbnb-superhost.html"
    for f, fine in ((t["file"], 1), ("_v4/blog/05-older.html", 1), ("v4/img/blog/in-airbnb-superhost-2-800.jpg", 1), ("index.html", 0), ("_v4/blog.py", 0)):
        assert bool(expected(t).fullmatch(f)) == bool(fine), f
    slugs = [t["slug"] for t in json.loads((HERE / "topics.json").read_text())]
    assert len(set(slugs)) == len(slugs) and all(re.fullmatch("[a-z0-9-]+", s) for s in slugs)
    print("selftest ok")


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd in ("mtimes", "cover", "selftest"):
        globals()[cmd]()
    else:
        topic = pick()
        if cmd == "pick":
            print(topic["slug"] if topic else "")
        elif cmd == "prompt":
            doc = (HERE / f"{sys.argv[2]}.md").read_text()
            print(re.sub(r"(?<!\{)\{(\w+)\}(?!\})", lambda m: topic[m.group(1)], doc))
        else:
            {"shots": shots, "check": check, "guard": guard}[cmd](topic)
