#!/usr/bin/env bash
# Assembles the four static pages from the shared parts + page bodies.
# Run:  bash _build/build.sh      (from the site root)
set -euo pipefail
cd "$(dirname "$0")/.."
# Stamp appended to the CSS/JS URLs. .htaccess caches those for a year, so
# without it a returning visitor would keep the old files after a re-upload.
# Regenerated on every build; bumping it is automatic.
ASSET_V=$(date +%Y%m%d%H%M)

. _build/parts.sh
. _build/pages/home.sh
. _build/pages/services.sh
. _build/pages/system.sh
. _build/pages/pricing.sh
. _build/pages/foundation.sh

SCHEMA='<script type="application/ld+json">
{
  "@context":"https://schema.org",
  "@type":"ProfessionalService",
  "name":"IndaVillas",
  "description":"Rental revenue management for 5+ bedroom luxury villas. 15 to 50% more revenue in 90 days.",
  "url":"https://indavillas.com/",
  "image":"https://indavillas.com/assets/img/hero-villa.jpg",
  "email":"hi.flatiro@gmail.com",
  "priceRange":"From USD 3,999 a year",
  "areaServed":"Worldwide",
  "serviceType":"Luxury villa short-term rental management"
}
</script>'

build(){ # build <outfile> <active> <title> <desc> <canonical> <bodyfn> <subject> <suffix> <extra-head>
  local out=$1 active=$2 title=$3 desc=$4 canon=$5 bodyfn=$6 subj=$7 sfx=$8 extra=${9:-}
  { head_open "$title" "$desc" "$canon" "$extra"
    site_header "$active" overlay
    $bodyfn
    final_cta "$subj" "$sfx"
    site_footer
  } > "$out"
  printf "  %-28s %s\n" "$out" "$(wc -c < "$out" | awk '{printf "%.0f KB", $1/1024}')"
}

echo "Building IndaVillas…"

# Home, Services, The system and Pricing are built by _v3/build.py (design v3, from
# 11 November 2026). This script must not write index.html, services/, system/ or
# pricing/; pages/home.sh, services.sh, system.sh and pricing.sh are the retired versions.

# /revenue-calculator/ and /listing-audit/ moved to design v4 on 11 November 2026 and are
# now written by _v4/build.py (pages/revenue.sh and pages/audit.sh are the retired
# versions; their old script stays at assets/js/audit.js for reference). Never build
# them here again, or the v4 pages are overwritten.


# Foundation, the $290 audit - an ads landing page, so no site header or footer.
# It runs on assets/css/foundation.css, a frozen copy of the October stylesheet,
# so the November design system on the main pages leaves the live ad untouched:
# nothing on it leads away from the offer. It carries its own snapshot form, a
# phone dock and a link-free footer. Its script is an ES module because it
# imports Flatiro's scoring engine from assets/js/engine/.
mkdir -p foundation
{ head_open "Audit Your Listing in 1 Minute - Complimentary Property Revenue Diagnostic | IndaVillas" \
    "Paste your Airbnb or Booking.com link and get a free revenue snapshot in about a minute. Then unlock Foundation: a full comp audit and a 60-minute live consult for \$290." \
    "/foundation/" "<script type=\"module\" src=\"/assets/js/foundation.js?v=$ASSET_V\"></script>" foundation
  page_foundation
  foundation_footer
} > foundation/index.html
printf "  %-28s %s\n" "foundation/index.html" "$(wc -c < foundation/index.html | awk '{printf "%.0f KB", $1/1024}')"

# --- Foundation thank-you page (Stripe redirect + Meta Pixel Purchase) -----
mkdir -p foundation/thank-you
{ head_open "Thank You — Foundation Audit Confirmed | IndaVillas" \
    "Your Foundation revenue audit payment is confirmed. Here is what happens next." \
    "/foundation/thank-you/" \
    "" \
    foundation \
    "noindex, nofollow"
  cat <<HTML
<script>
(function () {
  if (typeof fbq !== 'function') return;
  var sid = new URLSearchParams(window.location.search).get('session_id') || 'foundation_290';
  var key = 'iv_px_purchase_' + sid;
  try {
    if (sessionStorage.getItem(key)) return;
    sessionStorage.setItem(key, '1');
  } catch (e) {}
  fbq('track', 'Purchase', {
    value: 290,
    currency: 'USD',
    content_name: 'Foundation Audit',
    content_type: 'product'
  });
})();
</script>
<main id="main" style="min-height:calc(100svh - 80px);display:flex;align-items:center;padding:clamp(48px,8vw,96px) 20px;background:#F4F0E7;color:#14231F;">
  <div style="width:100%;max-width:680px;margin:0 auto;background:#FCFAF5;border:1px solid rgba(20,35,31,0.12);border-radius:16px;padding:clamp(28px,5vw,52px);box-shadow:0 18px 48px rgba(20,35,31,0.06);">
    <div style="display:inline-flex;align-items:center;gap:8px;padding:6px 14px;border-radius:999px;background:rgba(62,107,93,0.12);color:#3E6B5D;font-size:12px;font-weight:600;letter-spacing:0.08em;text-transform:uppercase;margin-bottom:20px;">
      <span aria-hidden="true">&#10003;</span> Payment confirmed &middot; Foundation Audit
    </div>
    <h1 style="font-family:'Poppins',sans-serif;font-size:clamp(28px,4vw,38px);line-height:1.18;font-weight:600;margin:0 0 14px;color:#14231F;">Thank you — you’re booked in.</h1>
    <p style="font-size:16px;line-height:1.65;color:rgba(20,35,31,0.78);margin:0 0 28px;">
      We’ve received your <strong>\$290</strong> payment for the <strong>Foundation Revenue Audit</strong>. Stripe has sent a receipt to your email.
    </p>

    <div style="background:#F4F0E7;border-radius:12px;padding:22px 24px;margin-bottom:28px;">
      <h2 style="font-family:'Poppins',sans-serif;font-size:13px;font-weight:600;letter-spacing:0.08em;text-transform:uppercase;color:#3E6B5D;margin:0 0 16px;">What happens next</h2>
      <ol style="margin:0;padding-left:20px;display:grid;gap:12px;font-size:15px;line-height:1.55;color:#14231F;">
        <li><strong>Onboarding message:</strong> We’ll reach out on WhatsApp or email to confirm your listing links and schedule your call.</li>
        <li><strong>Personalised analytics in 24 hours:</strong> We prepare your public listing data and comparable set — no account access needed.</li>
        <li><strong>60-minute live consult:</strong> We walk through the findings together and build your personalised 30-day gameplan.</li>
      </ol>
    </div>

    <div style="display:flex;flex-wrap:wrap;gap:14px;align-items:center;justify-content:space-between;border-top:1px solid rgba(20,35,31,0.1);padding-top:20px;font-size:14px;color:rgba(20,35,31,0.72);">
      <span>Questions? Email <a href="mailto:info@indavillas.com" style="color:#3E6B5D;font-weight:600;text-decoration:underline;text-underline-offset:3px;">info@indavillas.com</a></span>
      <a href="/" style="color:#14231F;font-weight:600;text-decoration:underline;text-underline-offset:3px;">Back to IndaVillas &rarr;</a>
    </div>
  </div>
</main>
HTML
  foundation_footer
} > foundation/thank-you/index.html
printf "  %-28s %s\n" "foundation/thank-you/index.html" "$(wc -c < foundation/thank-you/index.html | awk '{printf "%.0f KB", $1/1024}')"

echo "Done."

# --- 404 -------------------------------------------------------------------
page_404(){
cat <<HTML
<main id="main">
  <section class="section" id="top" style="padding-top:calc(var(--header-h) + clamp(60px,10vw,120px));min-height:70svh;display:grid;place-items:center;text-align:center">
    <div class="wrap wrap--narrow">
      <span class="eyebrow">Error 404</span>
      <h1 class="h1" style="margin:.4em 0 .5em">This page has checked out.</h1>
      <p class="lead-p">The page you were looking for isn't here any more. Everything else is one click away.</p>
      <div class="btn-row" style="justify-content:center">
        <a class="btn btn--primary" href="/">Back to home</a>
        <a class="btn btn--outline" href="/services/">Our services</a>
        <a class="btn btn--outline" href="/pricing/">Pricing</a>
      </div>
    </div>
  </section>
</main>
HTML
}
{ head_open "Page not found - IndaVillas" "The page you were looking for is no longer available." "/404.html" ""
  site_header none static
  page_404
  site_footer
} > 404.html
# the 404 page has no CTA section of its own - point its CTAs at the home page's
sed -i '' 's|href="#analysis"|href="/#analysis"|g' 404.html
printf "  %-28s %s\n" "404.html" "$(wc -c < 404.html | awk '{printf "%.0f KB", $1/1024}')"
