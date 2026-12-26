"""Helpers for run.sh.   daily.py mtimes | pick | prompt NAME | check | guard | selftest"""
import datetime as dt
import json
import os
import pathlib
import re
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "_v4"))
import blog  # noqa: E402

HERE = pathlib.Path(__file__).parent
TODAY = os.environ.get("BLOG_DATE") or dt.date.today().isoformat()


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
    posts = [p for p in blog.load() if p["slug"] not in new_slugs()]
    if any(p["date"] == TODAY for p in posts):
        return None
    done = {p["slug"] for p in posts}
    left = [t for t in json.loads((HERE / "topics.json").read_text()) if t[0] not in done]
    if not left:
        return None
    # Rotating by day means a topic that fails its checks does not block the ones after it.
    slug, title, keyword = left[dt.date.fromisoformat(TODAY).toordinal() % len(left)]
    n = max(int(p["n"]) for p in posts) + 1
    if n > 99:
        raise SystemExit("article numbers have two digits in blog.py: extend them first")
    return {"slug": slug, "title": title, "keyword": keyword, "today": TODAY, "file": f"_v4/blog/{n:02d}-{slug}.html"}


def changed():
    return [line[3:] for line in git("status", "--porcelain", "-uall").splitlines()]


def new_slugs():
    return {pathlib.Path(f).stem[3:] for f in changed() if f.startswith("_v4/blog/")}


def problems(p, posts, raw):
    out = []
    body = p["body"]
    text = blog.text_of(" ".join([p["title"], p["seo"], p["desc"], p["lede"], *p["key"], body,
                                  *(q + " " + a for q, a in p.get("faq", []))]))
    if len(blog.text_of(body).split()) < 1100:
        out.append("too short")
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
    img = p["hero"].get("img")
    if not img or not (blog.IMG / f"{img}-1200.jpg").exists():
        out.append("hero photo missing")
    for name in re.findall(r"\{\{img:([a-z0-9-]+)\|", body):
        if not (blog.IMG / f"in-{name}-1200.jpg").exists():
            out.append(f"photo missing: {name}")
    links = re.findall(r'href="([^"]+)"', raw)
    inside = [u for u in links if u.startswith("/")]
    if len(set(inside)) < 3:
        out.append("fewer than 3 internal links")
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


def dead(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    try:
        urllib.request.urlopen(req, timeout=20).close()
    except urllib.error.HTTPError as e:
        return e.code in (404, 410)      # many sites answer scripts with 403 or 429: not proof of a dead link
    except (OSError, ValueError):
        return True
    return False


def check(t):
    if changed() != [t["file"]]:
        raise SystemExit(f"expected only {t['file']}, found {changed()}")
    posts = blog.load()
    p = next(q for q in posts if q["file"] == pathlib.Path(t["file"]).name)
    raw = (ROOT / t["file"]).read_text()
    out = problems(p, posts, raw)
    if p["slug"] != t["slug"] or p["date"] != TODAY or p["updated"] != TODAY:
        out.append("slug or date differs from the brief")
    urls = {u for u in re.findall(r'href="(https://[^"]+)"', raw)} | {s[1] for s in p.get("sources", [])}
    out += [f"dead link: {u}" for u in sorted(urls) if dead(u)]
    if out:
        raise SystemExit("not published: " + "; ".join(out))


def guard(t):
    """After the build, only blog output may have changed."""
    ok = re.compile(rf"{re.escape(t['file'])}|blog/([a-z0-9-]+/)?(index\.html|feed\.xml)|sitemap\.xml|llms\.txt|"
                    rf"v4/img/blog/og-{re.escape(t['slug'])}\.jpg")
    bad = [f for f in changed() if not ok.fullmatch(f)]
    if bad or not (blog.IMG / f"og-{t['slug']}.jpg").exists():
        raise SystemExit(f"not published: unexpected files {bad} or share image missing")


def selftest():
    posts = blog.load()
    p = next(q for q in posts if q["slug"] == "airbnb-superhost")
    raw = (blog.SRC / p["file"]).read_text()
    assert problems(p, posts, raw) == [], problems(p, posts, raw)
    bad = dict(p, faq=[], sources=[], body=p["body"][:500])
    found = problems(bad, posts, raw + '<a href="/nope/">x</a><script>\u2014')
    for want in ("too short", "em or en dash", "markup", "FAQ", "sources", "broken internal link"):
        assert any(want in f for f in found), (want, found)
    slugs = [t[0] for t in json.loads((HERE / "topics.json").read_text())]
    assert len(set(slugs)) == len(slugs) and all(re.fullmatch("[a-z0-9-]+", s) for s in slugs)
    print("selftest ok")


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "mtimes":
        mtimes()
    elif cmd == "selftest":
        selftest()
    else:
        topic = pick()
        if cmd == "pick":
            print(topic["slug"] if topic else "")
        elif cmd == "prompt":
            doc = (HERE / f"{sys.argv[2]}.md").read_text()
            print(re.sub(r"(?<!\{)\{(\w+)\}(?!\})", lambda m: topic[m.group(1)], doc))
        else:
            {"check": check, "guard": guard}[cmd](topic)
