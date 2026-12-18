page_foundation(){
# Foundation - the $290 Airbnb revenue audit.
# The hero works like flatiro.com/audit: paste a listing, get an instant score -
# except here a WhatsApp number is required to run it. Sections marked
# data-after stay hidden until a report has rendered; data-before ones hide then.
# assets/js/foundation.js drives all of it. Every \$ below is escaped on purpose:
# an unescaped "\$290" would be read by the shell as "\$2" followed by "90".
# The ads page keeps its October icons while it runs on the frozen foundation.css;
# the main pages moved to Phosphor (parts.sh), so the tick is pinned here.
local TICK='<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 13l4 4L19 7"/></svg>'
local XMARK='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>'
local LOCK='<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="4" y="10.5" width="16" height="10" rx="2"/><path d="M8 10.5V7a4 4 0 0 1 8 0v3.5"/></svg>'
local NO='<span class="fd-no" role="img" aria-label="Not included"></span>'
local YES="<span class=\"fd-yes\" role=\"img\" aria-label=\"Included\">$TICK</span>"
local HONEY='<input type="text" name="_honey" tabindex="-1" autocomplete="off" aria-hidden="true" style="position:absolute;left:-9999px;width:1px;height:1px">'
# An ads landing page: no site header or footer, so nothing leads away from the offer. Before a
# report only the snapshot form and "What you get free" show; everything else is data-after.
cat <<HTML
<main id="main">

<!-- ============ HERO: the free snapshot form ============ -->
<section class="hero hero--snap hero--lp" id="top">
  <div class="hero__media">
    <img src="/assets/img/villa-drone.jpg" alt="" width="1600" height="1066" fetchpriority="high" decoding="async">
  </div>
  <div class="hero__scrim" aria-hidden="true"></div>
  <div class="wrap hero__inner">
    <div class="lp-brand" aria-label="IndaVillas"><span class="brand__mark">$BRAND_MARK</span><span><b>Inda</b>Villas</span></div>
    <div class="glass hero__panel">
      <span class="eyebrow">Complimentary Property Revenue Diagnostic</span>
      <h1>What do top 10% properties <span class="em">do differently?</span></h1>
      <p class="hero__sub">Paste your property link below to see where you’re losing money.</p>
    </div>

    <div class="lead snap" id="snapshot">
      <form class="lead__form snap__form" data-snap="hero" novalidate aria-label="Get your free revenue snapshot">
        $HONEY
        <div class="lead__field snap__url">
          <label for="snap-url-hero">Airbnb or Booking.com listing URL</label>
          <input type="text" id="snap-url-hero" name="url" placeholder="airbnb.com/rooms/…" inputmode="url" autocomplete="url" autocapitalize="off" spellcheck="false" required>
        </div>
        <div class="lead__field">
          <label for="snap-wa-hero">WhatsApp number</label>
          <input type="tel" id="snap-wa-hero" name="whatsapp" placeholder="+62 …" autocomplete="tel" required>
        </div>
        <div class="lead__submit"><button class="btn btn--primary" type="submit">Audit my listing <span class="arr" aria-hidden="true">&rarr;</span></button></div>
      </form>
      <p class="snap__err" role="alert" hidden></p>
      <div class="lead__note snap__note">
        <button class="link-arrow snap__manual" type="button" data-open-manual>No link handy? Enter the details by hand <span class="arr" aria-hidden="true">&rarr;</span></button>
      </div>

      <div class="fomo" id="fomo" role="button" tabindex="0" data-unlock-url aria-label="Example audit preview. Paste your property link above to unlock your real score.">
        <span class="fomo__eyebrow">Example audit</span>
        <span class="fomo__cards">
          <span class="fomo__card">
            <span class="fomo__kicker">Listing health score</span>
            <span class="fomo__val"><strong>61</strong><em>/100</em></span>
            <span class="fomo__desc">Needs attention &mdash; missing <b class="fomo__gold">~\$2,400/mo</b></span>
            <span class="fomo__meter" aria-hidden="true"><i class="fomo__meter-fill" style="width:61%"></i><i class="fomo__meter-gap" style="width:39%"></i></span>
          </span>
          <span class="fomo__card">
            <span class="fomo__kicker">Your earnings vs. top 10%</span>
            <span class="fomo__val fomo__val--money"><span>\$4,800/mo</span><em>vs</em><span class="fomo__gold">\$7,200/mo</span></span>
            <span class="fomo__compare" aria-hidden="true">
              <span class="fomo__row"><span>You</span><i class="fomo__track"><b class="fomo__bar-you"></b></i></span>
              <span class="fomo__row fomo__row--top"><span>Top 10%</span><i class="fomo__track"><b class="fomo__bar-top"></b></i></span>
            </span>
          </span>
          <span class="fomo__card fomo__card--locked">
            <span class="fomo__kicker fomo__kicker--accent">Top 2 actions to improve revenue</span>
            <span class="fomo__fixes">
              <span><b>1. Pricing</b> <span class="fomo__blur" aria-hidden="true">Weekend rates sit below comps</span></span>
              <span><b>2. Photos</b> <span class="fomo__blur" aria-hidden="true">Cover crops pool and view</span></span>
            </span>
            <span class="fomo__meter fomo__meter--locked" aria-hidden="true"><i class="fomo__meter-lock"></i></span>
          </span>
        </span>
        <span class="fomo__gapbar">
          <span class="fomo__gap">Revenue gap: <b>\$2,400/mo</b></span>
          <span class="fomo__cta">See your gap <span aria-hidden="true">&rarr;</span></span>
        </span>
      </div>
    </div>
  </div>
</section>

<!-- ============ THE SNAPSHOT (status, manual mode, report) ============ -->
<section class="section section--paper fd-result" id="report" aria-label="Your revenue snapshot" hidden>
  <div class="wrap">
    <div class="astatus" id="fd-status" role="status" aria-live="polite" hidden></div>

    <div id="fd-manual" hidden>
      <div class="amanual__head">
        <h3>Enter the details by hand</h3>
        <p>Fill in what you know. Anything you leave blank is dropped from the score and its weight moves to the other checks - a blank is never counted against you.</p>
      </div>
      <form class="ascorer" id="fd-manual-form" novalidate>
        <div class="ascorer__grid">
          <div class="afield">
            <label for="mf-wa">WhatsApp number <b>*</b></label>
            <input type="tel" id="mf-wa" name="whatsapp" placeholder="+62 …" autocomplete="tel" required>
          </div>
          <div class="afield">
            <label for="mf-url">Listing URL</label>
            <input type="text" id="mf-url" name="url" placeholder="If you have one" inputmode="url" autocapitalize="off" spellcheck="false">
          </div>

          <div class="afield afield--wide">
            <label for="mf-title">Listing title <b>*</b></label>
            <input type="text" id="mf-title" name="title" placeholder="e.g. Clifftop 5BR Property, Infinity Pool, Uluwatu" maxlength="120" required>
            <span class="afield__hint">Paste it exactly as it appears - length, wording and the area name are all scored.</span>
          </div>
          <div class="afield afield--wide">
            <label for="mf-desc">Description <b>*</b></label>
            <textarea id="mf-desc" name="description" rows="7" placeholder="Paste your full listing description here, line breaks and all." required></textarea>
            <span class="afield__hint">Line breaks matter - paste it as it is rather than tidying it up.</span>
          </div>

          <div class="afield">
            <label for="mf-area">Area / location</label>
            <input type="text" id="mf-area" name="location" placeholder="e.g. Uluwatu">
          </div>
          <div class="afield">
            <label for="mf-bedrooms">Bedrooms</label>
            <input type="number" id="mf-bedrooms" name="bedrooms" min="1" max="50" placeholder="e.g. 5" inputmode="numeric">
          </div>
          <div class="afield">
            <label for="mf-photos">Number of photos</label>
            <input type="number" id="mf-photos" name="photoCount" min="0" max="500" placeholder="e.g. 24" inputmode="numeric">
          </div>
          <div class="afield">
            <label for="mf-captions">Do your photos have captions?</label>
            <select id="mf-captions" name="captions">
              <option value="">Not sure</option>
              <option value="yes">Yes, all or most</option>
              <option value="no">No</option>
            </select>
          </div>
          <div class="afield">
            <label for="mf-amenities">Amenities listed (total)</label>
            <input type="number" id="mf-amenities" name="amenitiesCount" min="0" max="200" placeholder="e.g. 32" inputmode="numeric">
          </div>
          <div class="afield">
            <label for="mf-rating">Star rating</label>
            <input type="number" id="mf-rating" name="rating" min="0" max="5" step="0.01" placeholder="e.g. 4.87" inputmode="decimal">
          </div>
          <div class="afield">
            <label for="mf-reviews">Number of reviews</label>
            <input type="number" id="mf-reviews" name="reviewCount" min="0" max="10000" placeholder="e.g. 46" inputmode="numeric">
          </div>
          <div class="afield">
            <label for="mf-superhost">Superhost</label>
            <select id="mf-superhost" name="superhost">
              <option value="">Not sure</option>
              <option value="yes">Yes</option>
              <option value="no">No</option>
            </select>
          </div>
          <div class="afield">
            <label for="mf-instant">Instant Book</label>
            <select id="mf-instant" name="instantBook">
              <option value="">Not sure</option>
              <option value="yes">On</option>
              <option value="no">Off</option>
            </select>
          </div>
          <div class="afield">
            <label for="mf-minnights">Minimum stay (nights)</label>
            <input type="number" id="mf-minnights" name="minNights" min="1" max="365" placeholder="e.g. 2" inputmode="numeric">
          </div>
          <div class="afield">
            <label for="mf-cancel">Cancellation policy</label>
            <select id="mf-cancel" name="cancellation">
              <option value="">Not sure</option>
              <option value="flexible">Flexible</option>
              <option value="moderate">Moderate</option>
              <option value="firm">Firm</option>
              <option value="strict">Strict</option>
            </select>
          </div>
        </div>
        <p class="snap__err" role="alert" hidden></p>
        <div class="ascorer__actions">
          <button class="btn btn--primary" type="submit">Get my snapshot <span class="arr" aria-hidden="true">&rarr;</span></button>
        </div>
      </form>
    </div>

    <div class="aresult" id="fd-report" tabindex="-1" hidden></div>

  </div>
</section>

<!-- ============ THE FOUNDATION PACKAGE (after the report) ============ -->
<section class="section section--sand" id="foundation" data-after hidden>
  <div class="wrap">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">Where your property is losing money</span>
      <h2>The \$290 audit: <span class="teal">your rates, your comps, and a gameplan.</span></h2>
      <hr class="rule-line">
    </div>

    <div class="fd-pkg">
      <article class="plan plan--reco fd-plan">
        <div class="plan__label">Foundation</div>
        <p class="plan__desc">Airbnb Revenue Audit</p>
        <div class="plan__price"><em>Only</em>\$290<span>to find a five-figure gap. One payment, no subscription.</span></div>
        <p class="plan__intro">What you get</p>
        <ul class="plan__list">
          <li>$TICK <span><b>Full listing audit with your inputs</b> - your property vs comparable properties: ADR, occupancy, revenue signals, review score, min-stay, amenities listed and missing.</span></li>
          <li>$TICK <span><b>1-on-1 60-min expert consultation</b> - a screen-share walkthrough of the findings, with the recording to keep.</span></li>
          <li>$TICK <span><b>30-day gameplan for your property</b> - what to fix first, with KPI targets to watch.</span></li>
          <li>$TICK <span><b>Done-for-you title, opening hook and caption rewrite</b> - written for your property, ready to paste.</span></li>
          <li>$TICK <span><b>Min-stay rulebook.</b></span></li>
          <li>$TICK <span><b>Q&amp;A during the 30 days</b>, plus AI prompts for your guest messaging.</span></li>
          <li>$TICK <span><b>Airbnb owner community.</b></span></li>
        </ul>
        <div class="plan__cta"><a class="btn btn--primary btn--block" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a></div>
      </article>

      <aside class="fd-side">
        <img class="fd-photo" src="/assets/img/villa-living.jpg" alt="Property bedroom with a revenue analytics overlay" width="1024" height="585" loading="lazy" decoding="async">
        <div class="fd-mini fd-mini--seal">
          $(fd_seal pkg)
          <div>
            <span class="eyebrow eyebrow--gold">Guarantee</span>
            <p><b>90 days or your money back.</b> Follow your personalised gameplan. If your numbers don't improve in 90 days, we refund you in full.</p>
          </div>
        </div>
      </aside>
    </div>
  </div>
</section>

<!-- ============ CASE STUDIES ============ -->
<section class="section section--paper" id="cases">
  <div class="wrap">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">Client results</span>
      <h2>Real villas. <span class="teal">Measured revenue lift.</span></h2>
      <hr class="rule-line">
    </div>

    <div class="grid grid--2 fd-cases">
      <article class="fd-case">
        <div class="fd-case__media">
          <img src="/assets/img/case-villa-dew.webp" alt="Villa Dew pool and tropical garden in Canggu, Bali" width="1024" height="576" loading="lazy" decoding="async">
          <span class="fd-case__tag">Case study &middot; Villa Dew, Canggu</span>
        </div>
        <div class="fd-case__body">
          <div class="fd-case__head">
            <h3>Villa Dew &middot; Canggu, Bali</h3>
            <p class="fd-case__meta">4 bedrooms &middot; Canggu, Bali</p>
          </div>
          <div class="fd-case__stat">
            <strong>+26%</strong>
            <span>Monthly Airbnb revenue</span>
          </div>
          <div class="fd-case__occ">
            <div class="fd-case__occ-head">
              <b>49% &rarr; 72% occupancy</b>
            </div>
            <div class="fd-case__bars" aria-label="Occupancy increased from 49 percent in 2025 to 72 percent in 2026">
              <div class="fd-case__bar-row">
                <span class="fd-case__yr">2025</span>
                <span class="fd-case__track"><i class="fd-case__fill fd-case__fill--muted" style="width:49%"></i></span>
                <b class="fd-case__pct fd-case__pct--muted">49%</b>
              </div>
              <div class="fd-case__bar-row">
                <span class="fd-case__yr fd-case__yr--now">2026</span>
                <span class="fd-case__track"><i class="fd-case__fill fd-case__fill--brand" style="width:72%"></i></span>
                <b class="fd-case__pct fd-case__pct--brand">72%</b>
              </div>
            </div>
          </div>
          <p class="fd-case__note">Full-year 2025 vs. July&ndash;December 2026, which includes peak season and stays booked through December 31.</p>
          <a class="link-arrow fd-case__cta" href="#snapshot" data-focus-snap>Get my free revenue analysis <span class="arr" aria-hidden="true">&rarr;</span></a>
        </div>
      </article>

      <article class="fd-case">
        <div class="fd-case__media">
          <picture>
            <source srcset="/assets/img/case-addressbali.avif" type="image/avif">
            <img src="/assets/img/case-addressbali.jpg" alt="AddressBali Uluwatu 9-bedroom luxury villa in Bingin, Uluwatu" width="1440" height="960" loading="lazy" decoding="async">
          </picture>
          <span class="fd-case__tag">Case study &middot; AddressBali Uluwatu</span>
        </div>
        <div class="fd-case__body">
          <div class="fd-case__head">
            <h3>AddressBali Uluwatu</h3>
            <p class="fd-case__meta">9 bedrooms &middot; Bingin, Uluwatu</p>
          </div>
          <div class="fd-case__stat">
            <strong>+70%</strong>
            <span>Rental revenue year over year</span>
          </div>
          <div class="fd-case__occ">
            <div class="fd-case__occ-head">
              <b>67% &rarr; 81% July occupancy</b>
              <span>July 2025 vs. July 2026</span>
            </div>
            <div class="fd-case__bars" aria-label="July occupancy increased from 67 percent in July 2025 to 81 percent in July 2026">
              <div class="fd-case__bar-row">
                <span class="fd-case__yr">Jul 2025</span>
                <span class="fd-case__track"><i class="fd-case__fill fd-case__fill--muted" style="width:67%"></i></span>
                <b class="fd-case__pct fd-case__pct--muted">67%</b>
              </div>
              <div class="fd-case__bar-row">
                <span class="fd-case__yr fd-case__yr--now">Jul 2026</span>
                <span class="fd-case__track"><i class="fd-case__fill fd-case__fill--brand" style="width:81%"></i></span>
                <b class="fd-case__pct fd-case__pct--brand">81%</b>
              </div>
            </div>
          </div>
          <p class="fd-case__note">Revenue compares the latest 12 months with the prior 12 months. Source: Guesty and Airbnb, October 2026.</p>
          <a class="link-arrow fd-case__cta" href="#snapshot" data-focus-snap>Get my free revenue analysis <span class="arr" aria-hidden="true">&rarr;</span></a>
        </div>
      </article>
    </div>
  </div>
</section>

<!-- ============ WHAT YOU GET FREE (before the report) ============ -->
<section class="section section--paper" data-before>
  <div class="wrap">
    <div class="split">
      <div class="split__media">
        <img src="/assets/img/dashboard.png" alt="Example of a scored listing snapshot" loading="lazy" decoding="async" width="699" height="533">
      </div>
      <div>
        <span class="eyebrow">What you get free</span>
        <h2 class="split__title" style="margin-top:.5em">Complimentary Property <b>Revenue Diagnostic.</b></h2>
        <p class="lead-p">Send your listing link. We read it, compare it with properties of the same size around you, and show you the gaps:</p>
        <ul class="ticks" style="margin-top:1.2rem">
          <li>$TICK <span><b>Your market band</b>: what same-size properties near you earn, and where the top 10% start.</span></li>
          <li>$TICK <span><b>The rating of your current listing</b>, scored out of 100.</span></li>
          <li>$TICK <span><b>You vs the top 10%</b>: rating, reviews, Superhost and amenities.</span></li>
          <li>$TICK <span><b>Your top fixes</b>, and which upgrades would pay for themselves.</span></li>
        </ul>
        <p class="fd-plain">No prioritised action plan. No login. No fluff.</p>
        <div class="btn-row">
          <a class="btn btn--primary" href="#snapshot" data-focus-snap>Get my free snapshot <span class="arr" aria-hidden="true">&rarr;</span></a>
        </div>
      </div>
    </div>
  </div>
</section>

<!-- ============ FREE VS FOUNDATION (after the report) ============ -->
<section class="section section--sand" id="compare" data-after hidden>
  <div class="wrap">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">Free vs Foundation</span>
      <h2>\$1,880 of work. <span class="teal">Yours for \$290.</span></h2>
      <hr class="rule-line">
    </div>

    <div class="fd-table-wrap fd-table-wrap--value">
      <table class="fd-table fd-table--value">
        <caption class="sr-only">What the free snapshot and the \$290 Foundation package include, and what each part normally costs</caption>
        <thead>
          <tr>
            <th scope="col">What you get</th>
            <th scope="col">Free snapshot</th>
            <th scope="col">Normally costs</th>
            <th scope="col" class="is-pro">Foundation<small>\$290</small></th>
          </tr>
        </thead>
        <tbody>
          <tr><th scope="row">Listing basic audit</th><td>$YES</td><td class="fd-was"><s>\$100</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">Listing full audit with your inputs</th><td>$NO</td><td class="fd-was"><s>\$350</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">1-on-1 60-min expert consultation</th><td>$NO</td><td class="fd-was"><s>\$450</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">Done-for-you title, opening hook and caption rewrite</th><td>$NO</td><td class="fd-was"><s>\$180</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">30-day gameplan for your property</th><td>$NO</td><td class="fd-was"><s>\$400</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">Q&amp;A session during the 30 days</th><td>$NO</td><td class="fd-was"><s>\$150</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">AI prompts for messaging</th><td>$NO</td><td class="fd-was"><s>\$50</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">Min-stay rulebook</th><td>$NO</td><td class="fd-was"><s>\$90</s></td><td class="is-pro">$YES</td></tr>
          <tr><th scope="row">Airbnb owner community</th><td>$NO</td><td class="fd-was"><s>\$110</s></td><td class="is-pro">$YES</td></tr>
        </tbody>
        <tfoot>
          <tr class="fd-total"><th scope="row">Total</th><td>$NO</td><td class="fd-was">\$1,880</td><td class="is-pro"><b>\$290</b></td></tr>
        </tfoot>
      </table>
    </div>
    <div class="fd-cta-row"><a class="btn btn--primary" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a><span>90-day money-back guarantee</span></div>
  </div>
</section>

<!-- ============ HOW IT WORKS ============ -->
<section class="section section--paper" id="how" data-after hidden>
  <div class="wrap">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">How it works</span>
      <h2>Four steps. <span class="teal">One clear plan.</span></h2>
      <hr class="rule-line">
    </div>

    <div class="steps steps--4" style="margin-top:clamp(38px,5vw,58px)">
      <div class="step">
        <img class="step__img" src="/assets/img/why-sops.jpg" alt="Intake documents on a table" width="1048" height="766" loading="lazy" decoding="async">
        <span class="step__n" aria-hidden="true">1</span>
        <h3>Buy Foundation - \$290</h3>
        <p>Complete a short intake: OTA links, current revenue, occupancy and so on.</p>
      </div>
      <div class="step">
        <img class="step__img" src="/assets/img/diff-insights.jpg" alt="Market data for comparable properties" width="1024" height="585" loading="lazy" decoding="async">
        <span class="step__n" aria-hidden="true">2</span>
        <h3>Personalised analytics in 24h</h3>
        <p>We prepare public data + comps. No account access. Nothing connected.</p>
      </div>
      <div class="step">
        <img class="step__img" src="/assets/img/why-standards.jpg" alt="Your IndaVillas consultant" width="1100" height="770" loading="lazy" decoding="async">
        <span class="step__n" aria-hidden="true">3</span>
        <h3>Live consult (60 min)</h3>
        <p>We walk through the findings together and build your personalised 30-day gameplan.</p>
      </div>
      <div class="step">
        <img class="step__img" src="/assets/img/villa-pool.jpg" alt="Property owner relaxing on a terrace above the ocean" width="1307" height="729" loading="lazy" decoding="async">
        <span class="step__n" aria-hidden="true">4</span>
        <h3>You leave with clarity</h3>
        <p>Recording, outline and next steps.</p>
      </div>
    </div>

    <div class="fd-not fd-zero">
      <h3>Zero risk, zero setup.</h3>
      <ul>
        <li>$TICK <span><b>No Airbnb login needed.</b> Public listing data and the numbers you choose to share.</span></li>
        <li>$TICK <span><b>Works with any PMS.</b> Nothing to connect, install or sync.</span></li>
        <li>$TICK <span><b>Ready for your staff in under 3 hours.</b> Plain steps your own team can run.</span></li>
      </ul>
    </div>

    <div class="fd-guarantee">
      $(fd_seal how)
      <div>
        <span class="eyebrow eyebrow--light">Our guarantee</span>
        <h3>90 days, or your money back.</h3>
        <p>If you follow your personalised gameplan and your numbers don't improve in 90 days, we refund you in full.</p>
      </div>
    </div>
    <div class="fd-cta-row"><a class="btn btn--primary" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a><span>90-day money-back guarantee</span></div>
  </div>
</section>

<!-- ============ WHY INDAVILLAS (after the report) ============ -->
<section class="section section--sand" id="why" data-after hidden>
  <div class="wrap">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">The difference</span>
      <h2>Why work <span class="teal">with us?</span></h2>
      <p>We are not property managers. We run a 3-phase system built for luxury 5+ bedroom properties, aimed at one thing: your property in the top 10% of its market.</p>
      <hr class="rule-line">
    </div>
    <div class="grid grid--3 fd-phases" style="margin-top:clamp(34px,4.5vw,52px)">
      <article class="card">
        <span class="fd-phase">Phase 1</span>
        <h3>Revenue strategy</h3>
        <ul class="ticks">
          <li>$TICK <span><b>Know your numbers.</b> Full revenue analytics and a tailored growth strategy.</span></li>
          <li>$TICK <span><b>Beat your competition.</b> Benchmark against the properties competing for your guests.</span></li>
          <li>$TICK <span><b>Invest smarter.</b> The upgrades and amenities with the highest return.</span></li>
        </ul>
      </article>
      <article class="card">
        <span class="fd-phase">Phase 2</span>
        <h3>Brand and demand</h3>
        <ul class="ticks">
          <li>$TICK <span><b>A brand guests remember</b>, consistent across your website and social media.</span></li>
          <li>$TICK <span><b>More booking channels:</b> direct bookings, SEO, AI search and partnerships.</span></li>
          <li>$TICK <span><b>Demand:</b> social campaigns, travel agents, weddings, events and retreats.</span></li>
        </ul>
      </article>
      <article class="card">
        <span class="fd-phase">Phase 3</span>
        <h3>Conversion and growth</h3>
        <ul class="ticks">
          <li>$TICK <span><b>More enquiries into bookings</b>, with a smoother guest journey.</span></li>
          <li>$TICK <span><b>Repeat revenue:</b> retention campaigns, referrals and reputation.</span></li>
          <li>$TICK <span><b>More per stay:</b> upsells and curated guest experiences.</span></li>
        </ul>
      </article>
    </div>
    <div class="fd-goal fd-goal--accent">
      <div class="fd-goal__body">
        <span class="fd-goal__n">10%</span>
        <div>
          <span class="eyebrow eyebrow--light">The goal</span>
          <h3>Your property in the top 10% of its market.</h3>
          <p>The top 10% is where guests pay a premium for a property that is built and marketed to be distinct: fewer nights discounted, more booked a year ahead. Results start to show after 4 months, and your own team keeps running the house.</p>
        </div>
      </div>
      <div class="fd-goal__media">
        <img src="/assets/img/goal-top10.jpg" alt="Distinctive 5-bedroom luxury Bali villa at twilight overlooking a calm infinity pool" width="1200" height="800" loading="lazy" decoding="async">
      </div>
    </div>
    <div class="fd-cta-row"><a class="btn btn--primary" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a><span>90-day money-back guarantee</span></div>
  </div>
</section>

<!-- ============ FAQ ============ -->
<section class="section section--paper" id="faq" data-after hidden>
  <div class="wrap wrap--narrow">
    <div class="sec-head sec-head--center">
      <span class="eyebrow">FAQ</span>
      <h2>Questions, <span class="teal">answered.</span></h2>
      <hr class="rule-line">
    </div>

    <div class="fd-faq">
      <details>
        <summary>Do I need to give you my Airbnb login?</summary>
        <p>No. Public listing data only.</p>
      </details>
      <details>
        <summary>Is there a free sales call?</summary>
        <p>No. The free piece is the snapshot. The paid consult is the product - and where we discuss upgrade options if relevant.</p>
      </details>
      <details>
        <summary>Is this a cohort, or is there a start date?</summary>
        <p>No. Buy anytime. We schedule your consult after payment.</p>
      </details>
      <details>
        <summary>How fast do I get the free snapshot?</summary>
        <p>Your score and top fixes appear on this page in about a minute. The snapshot follows on WhatsApp or email, usually within 24 hours after you submit the form.</p>
      </details>
      <details>
        <summary>Refunds?</summary>
        <p>If you follow your personalised gameplan and your numbers don't improve in 90 days, we refund you in full.</p>
      </details>
    </div>
    <div class="fd-cta-row"><a class="btn btn--primary" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a><span>90-day money-back guarantee</span></div>
  </div>
</section>

<!-- ============ FINAL CTA (after the report) ============ -->
<section class="final" id="final" data-after hidden>
  <div class="final__video" data-video="Igwinx0keg8" aria-hidden="true"></div>
  <div class="wrap final__inner">
    <span class="eyebrow eyebrow--light">Foundation - \$290</span>
    <h2>Stop guessing why your property isn't making more.</h2>
    <ul class="fd-final__points">
      <li>$TICK <span>Unlock Foundation for \$290 to see where your gaps are.</span></li>
      <li>$TICK <span>Get a personalised gameplan for maximum revenue.</span></li>
    </ul>
    <div class="fd-final__buy">
      <a class="btn btn--gold" href="#foundation" data-buy>Unlock Foundation - \$290 <span class="arr" aria-hidden="true">&rarr;</span></a>
      <p>One-time payment. 90-day money-back guarantee.</p>
    </div>
  </div>
</section>

<!-- ============ ORDER REQUEST (used until a checkout link is set) ============ -->
<dialog class="fd-dialog" id="fd-buy" aria-labelledby="fd-buy-h">
  <form class="fd-dialog__form" method="dialog" novalidate>
    $HONEY
    <button class="fd-dialog__x" type="button" data-close aria-label="Close">$XMARK</button>
    <span class="eyebrow">Foundation - \$290</span>
    <h3 id="fd-buy-h">Reserve your Foundation audit</h3>
    <p class="fd-dialog__p">Leave your details and we'll send your secure payment link and the short intake form within one business day.</p>
    <div class="afield">
      <label for="buy-wa">WhatsApp number <b>*</b></label>
      <input type="tel" id="buy-wa" name="whatsapp" placeholder="+62 …" autocomplete="tel" required>
    </div>
    <div class="afield">
      <label for="buy-url">Listing URL</label>
      <input type="text" id="buy-url" name="listing_url" placeholder="airbnb.com/rooms/…" inputmode="url" autocapitalize="off" spellcheck="false">
    </div>
    <p class="snap__err" role="alert" hidden></p>
    <button class="btn btn--primary btn--block" type="submit">Reserve Foundation - \$290</button>
    <p class="fd-dialog__fine">Nothing is charged here. 90-day money-back guarantee.</p>
  </form>
  <div class="fd-dialog__done" role="status" aria-live="polite" hidden>
    <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="m8.5 12 2.5 2.5 4.5-4.5"/></svg>
    <h3>You're on the list.</h3>
    <p>We'll send your secure payment link and the intake form within one business day.</p>
    <button class="btn btn--outline btn--sm" type="button" data-close>Close</button>
  </div>
</dialog>

</main>

<div class="dock" aria-hidden="false">
  <div class="dock__row">
    <a class="btn btn--primary btn--sm btn--block" href="#snapshot" data-focus-snap>Get my free snapshot</a>
  </div>
</div>
HTML
}

# The guarantee seal. "MONEY-BACK" runs over the top and "GUARANTEE" under the
# bottom, each on its own arc so both read upright. <id> keeps the paths unique.
fd_seal(){
cat <<SVG
<svg class="seal" viewBox="0 0 200 200" role="img" aria-label="90-day money-back guarantee">
  <defs>
    <path id="seal-top-$1" d="M32,100 A68,68 0 0 1 168,100"/>
    <path id="seal-bot-$1" d="M20,100 A80,80 0 0 0 180,100"/>
  </defs>
  <circle cx="100" cy="100" r="98" fill="#B98C3E"/>
  <circle cx="100" cy="100" r="91" fill="none" stroke="#F6EEDD" stroke-width="1.2" stroke-dasharray="1.5 4"/>
  <circle cx="100" cy="100" r="58" fill="#0C3E38"/>
  <circle cx="100" cy="100" r="53" fill="none" stroke="#D8BC7E" stroke-width="1"/>
  <text font-family="Poppins, sans-serif" font-size="17" font-weight="600" letter-spacing="2.5" fill="#FCFAF5"><textPath href="#seal-top-$1" startOffset="50%" text-anchor="middle">MONEY-BACK</textPath></text>
  <text font-family="Poppins, sans-serif" font-size="17" font-weight="600" letter-spacing="2.5" fill="#FCFAF5"><textPath href="#seal-bot-$1" startOffset="50%" text-anchor="middle">GUARANTEE</textPath></text>
  <circle cx="25" cy="100" r="3.2" fill="#FCFAF5"/>
  <circle cx="175" cy="100" r="3.2" fill="#FCFAF5"/>
  <text x="100" y="108" text-anchor="middle" font-family="Poppins, sans-serif" font-size="48" font-weight="600" fill="#FCFAF5">90</text>
  <text x="100" y="130" text-anchor="middle" font-family="Poppins, sans-serif" font-size="12" font-weight="600" letter-spacing="3" fill="#D8BC7E">DAYS</text>
</svg>
SVG
}

# Ads landing page footer: no links, just the name.
foundation_footer(){
cat <<HTML
<footer class="lp-foot"><p>&copy; <span data-year>2026</span> IndaVillas &middot; <a href="/privacy/" style="color:inherit;text-decoration:underline;text-underline-offset:3px">Privacy</a> &middot; <a href="/terms/" style="color:inherit;text-decoration:underline;text-underline-offset:3px">Terms</a></p></footer>
</body>
</html>
HTML
}
