#!/usr/bin/env python3
"""Site benchmarks: 6+ bedroom whole homes across every market we hold data for.

Replaces the Bali-only version (kept as benchmarks-bali-2026-10.py.bak). The site
stopped being Bali-specific in December 2026, so the figures it quotes have to come
from more than one market or the source line on the page is not true.

Reads the AirDNA pulls from ~/STR, which stays OUTSIDE the web root. Only the rounded
aggregates printed here go on the site; never copy the CSVs or per-listing rows into
indavillas-v2.

Population (unchanged from the Bali script, so the figures stay comparable):
  entire home listings, 6+ bedrooms, available 271 to 365 nights a year,
  booked at least one night in the trailing 12 months (drops dormant listings).
"Top 10%" = the 90th percentile of yearly revenue.

Listings are de-duplicated on their platform id, because several markets were pulled
in more than one export and the same house can appear in both.

Run:  python3 -I _v4/benchmarks.py
"""
import csv
import os
import statistics
import sys

BASE = os.path.expanduser("~/STR")
MARKETS = {
    "Bali":      "Bali/Bali-master.csv",
    "US":        "US/US-ALL.csv",
    "Australia": "Australia/Australia-ALL.csv",
    "NZ":        "NZ/NZ-ALL.csv",
    "Canada":    "Canada/Canada-ALL.csv",
    "Ireland":   "Ireland/Ireland-ALL.csv",
}
ID_COLS = ("Airbnb Property ID", "Vrbo Property ID", "Booking Property ID")


def pct(values, p):
    """Linear interpolation percentile, same as pandas' default."""
    s = sorted(values)
    k = (len(s) - 1) * p
    lo = int(k)
    hi = min(lo + 1, len(s) - 1)
    return s[lo] + (s[hi] - s[lo]) * (k - lo)


def num(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


def key(row):
    """Stable listing identity: first platform id present, else title + place + size."""
    for c in ID_COLS:
        v = (row.get(c) or "").strip()
        if v:
            return (c, v)
    return ("fallback", (row.get("Title") or "").strip().lower(),
            (row.get("City") or "").strip().lower(), row.get("Bedrooms"))


rows, seen, per_market = [], set(), {}
for market, rel in MARKETS.items():
    path = os.path.join(BASE, rel)
    if not os.path.exists(path):
        sys.exit(f"missing dataset: {path}")
    kept = 0
    with open(path, newline="", encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            beds, days, booked, rev = (num(r.get("Bedrooms")), num(r.get("Days Available")),
                                       num(r.get("Reserved Days")), num(r.get("Revenue")))
            if (r.get("Listing Type") == "Home/Apartment" and beds is not None and beds >= 6
                    and days is not None and 271 <= days <= 365 and booked and booked > 0
                    and rev is not None):
                k = key(r)
                if k in seen:
                    continue
                seen.add(k)
                rows.append((beds, rev, market))
                kept += 1
    per_market[market] = kept

groups = {
    "6": [v for b, v, _ in rows if b == 6],
    "7": [v for b, v, _ in rows if b == 7],
    "8+": [v for b, v, _ in rows if b >= 8],
    "6+": [v for _, v, _ in rows],
}
k1000 = lambda v: round(v / 1000)
top_all = max(k1000(pct(g, .9)) for name, g in groups.items() if name != "6+")

print("listings kept per market (after de-duplication)")
for m, n in per_market.items():
    print(f"  {m:10} {n:6}")
print(f"  {'TOTAL':10} {len(rows):6}\n")

print(f"{'beds':4} {'n':>6} {'median':>7} {'top10%':>7} {'gap':>6}  bar --med/--top")
for name, g in groups.items():
    med, top = k1000(statistics.median(g)), k1000(pct(g, .9))
    print(f"{name:4} {len(g):6} {med:6}K {top:6}K {top - med:+5}K  {med / top_all:.3f}/{top / top_all:.3f}")

allrev = groups["6+"]
share = sum(v >= 90000 for v in allrev) / len(allrev)
print(f"\nshare of 6+ earning $90K+: {share:.1%}  (about 1 in {round(1 / share)})")
