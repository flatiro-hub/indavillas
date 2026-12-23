/* The two server endpoints of indavillas.com, as Cloudflare Pages Functions.
 * Ported from api/audit.php and api/market.php (same requests, same answers), so the pages' scripts
 * work unchanged: functions/api/[[path]].js routes both /api/audit.php and /api/audit (and market).
 *
 *   POST /api/audit   { url }                      → the raw Airbnb / Booking listing via Apify
 *   POST /api/market  { lat, lng, beds, id? }      → how a villa compares with same-size listings nearby
 *
 * Settings (Cloudflare Pages → Settings → Variables and secrets):
 *   APIFY_TOKEN              Apify API token (secret). Without it the audit page asks for details by hand.
 *   APIFY_ACTOR_ID           optional, default tri_angle~airbnb-rooms-urls-scraper
 *   APIFY_BOOKING_ACTOR_ID   optional, default voyager~booking-scraper
 *   MARKET_KEY               key that unlocks the AirDNA dataset in functions-lib/market-data.js (secret)
 */
import MARKET from "./market-data.js";
import { normalizeWhatsApp, phoneDigits, PHONE_ERROR } from "../assets/js/phone.js";

const json = (status, body) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" } });

/* ------------------------------------------------------------------ audit */
const UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36";
// [isAirbnbListing, isBookingListing, isAppShareLink]
export function classify(u) {
  let x; try { x = new URL(u); } catch (e) { return [false, false, false]; }
  const host = x.hostname, path = x.pathname;
  const ab = /(^|\.)airbnb\./i.test(host), bk = /(^|\.)booking\.com$/i.test(host);
  return [ab && /\/(rooms|h|luxury)\//.test(path), bk && /^\/hotel\//i.test(path),
    /(^|\.)abnb\.me$/i.test(host) || (ab && /^\/l\//i.test(path)) || (bk && /^\/Share-/i.test(path))];
}
// app share links carry no listing id, only a redirect: follow it once
async function resolveShort(u, head) {
  try { const r = await fetch(u, { method: head ? "HEAD" : "GET", redirect: "follow", headers: { "User-Agent": UA }, signal: AbortSignal.timeout(25000) }); return r.url || ""; } catch (e) { return ""; }
}
const ymd = t => new Date(t).toISOString().slice(0, 10);

export async function audit(request, env) {
  if (request.method !== "POST") return json(405, { ok: false, code: "method" });
  // no token yet is the normal state before set-up: the page then offers manual entry
  if (!env.APIFY_TOKEN) return json(503, { ok: false, code: "scrape_unconfigured" });
  let input = {}; try { input = await request.json(); } catch (e) { input = {}; }
  let url = String((input && input.url) || "").trim();
  let [isAirbnb, isBooking, isShort] = classify(url);
  if (!isAirbnb && !isBooking && isShort) {
    for (const head of [true, false]) { // HEAD first; some hosts only answer GET
      const resolved = await resolveShort(url, head);
      if (!resolved || resolved === url) continue;
      const [a2, b2] = classify(resolved);
      if (a2 || b2) { url = resolved; isAirbnb = a2; isBooking = b2; break; }
    }
  }
  if (!isAirbnb && !isBooking) return json(400, { ok: false, code: "bad_url" });
  const actor = isBooking ? env.APIFY_BOOKING_ACTOR_ID || "voyager~booking-scraper" : env.APIFY_ACTOR_ID || "tri_angle~airbnb-rooms-urls-scraper";
  const endpoint = `${env.APIFY_BASE || "https://api.apify.com"}/v2/acts/${actor}/run-sync-get-dataset-items?token=${encodeURIComponent(env.APIFY_TOKEN)}&timeout=100`;
  // a sample stay ~60 days out: Airbnb only returns a price with dates, and the price drives the calculator
  const now = Date.now();
  const body = { startUrls: [{ url }], checkIn: ymd(now + 60 * 864e5), checkOut: ymd(now + 65 * 864e5), adults: 2, currency: "EUR", ...(isBooking ? { language: "en-us", maxItems: 1 } : {}) };
  let res;
  try { res = await fetch(endpoint, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body), signal: AbortSignal.timeout(115000) }); }
  catch (e) { return json(502, { ok: false, code: "scrape_failed", detail: String(e && e.message || e) }); }
  if (res.status >= 300) { console.warn("[audit] apify", res.status, (await res.text()).slice(0, 300)); return json(502, { ok: false, code: "scrape_failed", detail: "HTTP " + res.status }); }
  let items = null; try { items = await res.json(); } catch (e) { items = null; }
  const item = Array.isArray(items) ? items.find(it => it && typeof it === "object" && ("name" in it || "title" in it || "description" in it)) : null;
  if (!item) return json(502, { ok: false, code: "scrape_empty" });
  return json(200, { ok: true, item, url });
}

/* ------------------------------------------------------------------ market */
const MIN_COMPS = 30, RADII = [3, 5, 8, 12, 20, 40];
const [ID, LAT, LNG, BEDS, REV, ADR, OCC, DAYS, RATING, REVIEWS, SH, MIN, FLAGS] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const keys = new Map(), cache = new Map();
async function open(env, b64) {
  if (!keys.has(env.MARKET_KEY)) keys.set(env.MARKET_KEY, crypto.subtle.importKey("raw", Uint8Array.from(atob(env.MARKET_KEY), c => c.charCodeAt(0)), "AES-GCM", false, ["decrypt"]));
  if (cache.has(b64)) return cache.get(b64);
  const bytes = Uint8Array.from(atob(b64), c => c.charCodeAt(0));
  const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: bytes.slice(0, 12) }, await keys.get(env.MARKET_KEY), bytes.slice(12));
  const v = JSON.parse(new TextDecoder().decode(plain));
  if (cache.size > 40) cache.clear();
  cache.set(b64, v);
  return v;
}
function km(a, b, c, d) {
  const r = Math.PI / 180, h = Math.sin((c - a) * r / 2) ** 2 + Math.cos(a * r) * Math.cos(c * r) * Math.sin((d - b) * r / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}
function quantile(vals, q) {
  if (!vals.length) return null;
  const s = [...vals].sort((x, y) => x - y), i = q * (s.length - 1), lo = Math.floor(i), hi = Math.ceil(i);
  return s[lo] + (s[hi] - s[lo]) * (i - lo);
}
const med = v => quantile(v, 0.5);
const col = (rows, i, positiveOnly) => rows.map(r => r[i]).filter(v => !positiveOnly || v > 0);
// PHP round(): half away from zero
const rnd = (v, d = 0) => { if (v === null) return null; const f = 10 ** d, x = Math.abs(v) * f; return Math.sign(v) * Math.round(x + 1e-9) / f; };
const r0 = v => (v === null ? null : rnd(v, 0)), r1 = v => (v === null ? null : rnd(v, 1)), r2 = v => (v === null ? null : rnd(v, 2));
const num = v => (v !== null && v !== "" && typeof v !== "boolean" && !Array.isArray(v) && isFinite(Number(v)) ? Number(v) : null);

export async function market(request, env) {
  if (request.method !== "POST") return json(405, { ok: false, code: "method" });
  let input; try { input = await request.json(); } catch (e) { input = null; }
  if (!input || typeof input !== "object") return json(400, { ok: false, code: "bad_input" });
  const beds = input.beds != null ? Math.trunc(Number(input.beds)) || 0 : 0;
  let lat = num(input.lat), lng = num(input.lng);
  const id = input.id != null ? String(input.id).replace(/[^0-9v]/g, "") : "";
  if (beds < 1 || beds > 30) return json(400, { ok: false, code: "no_bedrooms" });
  if (!env.MARKET_KEY) return json(503, { ok: false, code: "no_data" });
  let meta, rows;
  try { meta = await open(env, MARKET.meta); rows = MARKET.beds[beds] ? await open(env, MARKET.beds[beds]) : []; }
  catch (e) { console.warn("[market] can't open the dataset:", e && e.message); return json(503, { ok: false, code: "no_data" }); }

  let self = null;
  if (id) {
    self = rows.find(r => String(r[ID]) === id) || null;
    if (!self) { const idx = await open(env, MARKET.idx), b = idx[id]; if (b != null && MARKET.beds[b]) self = (await open(env, MARKET.beds[b])).find(r => String(r[ID]) === id) || null; }
  }
  // outside Bali, or no location: compare with every same-size listing on the island
  if ((lat === null || lng === null) && self) { lat = self[LAT]; lng = self[LNG]; }
  const inBali = lat !== null && lng !== null && lat > -9.0 && lat < -8.0 && lng > 114.4 && lng < 115.8;
  const same = rows.filter(r => r[BEDS] === beds && !(self && r[ID] === self[ID])).map(r => ({ r, d: inBali ? km(lat, lng, r[LAT], r[LNG]) : 0 }));
  let comps = same.map(x => x.r), radius = null;
  if (inBali) for (const k of RADII) { const within = same.filter(x => x.d <= k); if (within.length >= MIN_COMPS) { comps = within.map(x => x.r); radius = k; break; } }
  if (comps.length < 5) return json(200, { ok: false, code: "too_few", n: comps.length });

  const revs = col(comps, REV, true), p90 = quantile(revs, 0.9);
  const top = comps.filter(r => r[REV] >= (p90 ?? 0));
  const amenities = {};
  for (const [name, bit] of Object.entries(meta.flags)) {
    amenities[name] = { top: r0(100 * top.filter(r => r[FLAGS] & bit).length / top.length), all: r0(100 * comps.filter(r => r[FLAGS] & bit).length / comps.length) };
  }
  const shTop = top.reduce((s, r) => s + r[SH], 0);
  const profile = rs => ({ revenue: r0(med(col(rs, REV, true))), adr: r0(med(col(rs, ADR, true))), occupancy: r1(med(col(rs, OCC, true))), days: r0(med(col(rs, DAYS, true))),
    rating: r2(med(col(rs, RATING, true))), reviews: r0(med(col(rs, REVIEWS, false))), minStay: r0(med(col(rs, MIN, true))) });
  let selfOut = null;
  if (self) {
    const below = revs.filter(v => v < self[REV]).length;
    selfOut = { revenue: self[REV], adr: self[ADR], occupancy: self[OCC], days: self[DAYS], rating: self[RATING], reviews: self[REVIEWS], superhost: !!self[SH], minStay: self[MIN],
      flags: self[FLAGS], percentile: r0(100 * below / Math.max(1, revs.length)) };
  }
  return json(200, { ok: true, source: meta.source, dataTo: String(meta.newest).slice(0, 7), beds, n: comps.length, radiusKm: radius, area: inBali ? "near" : "bali",
    market: { ...profile(comps), p75: r0(quantile(revs, 0.75)), p90: r0(p90) },
    top: { ...profile(top), n: top.length, superhostShare: r0(100 * shTop / top.length) },
    amenities, self: selfOut });
}

/* ------------------------------------------------------------------ lead (Brevo) */
// POST /api/lead  -> upserts contact in Brevo + sends confirmation email from hi@indavillas.com
// Env vars (Cloudflare Pages -> Settings -> Variables and secrets):
//   BREVO_API_KEY       required (secret) - Brevo v3 API key
//   BREVO_FROM_EMAIL    optional, default hi@indavillas.com
//   BREVO_FROM_NAME     optional, default "Kristaps Jansons | IndaVillas"
//   BREVO_LIST_ID       numeric Brevo list ID. Production uses 45 ("Website Audit Leads").
//   BREVO_WA_SENDER     leave empty in production. The Brevo automation on list 45 sends WhatsApp.
//                       Setting this would send the first message twice.
//   BREVO_WA_TEMPLATE_ID  optional numeric Brevo WhatsApp template ID (default 49 = "290_msg1")
const escHtml = s => String(s || "").replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));
const BREVO = "https://api.brevo.com/v3";
const SOURCE_VALUE = ["Website Form"];

function leadLog(event, detail) {
  const safe = detail && typeof detail === "object" ? detail : {};
  console.warn("[lead]", event, JSON.stringify(safe));
}

function bedroomsValue(raw) {
  const s = String(raw || "").trim();
  if (!s) return null;
  const n = Number(s);
  return Number.isFinite(n) ? n : null;
}

function hasSource(contact) {
  const v = contact && contact.attributes && contact.attributes.SOURCE;
  if (Array.isArray(v)) return v.some(x => String(x || "").trim());
  return Boolean(String(v || "").trim());
}

function contactEmail(contact) {
  return String((contact && contact.email) || "").trim().toLowerCase();
}

async function brevoJson(headers, method, path, body) {
  const r = await fetch(BREVO + path, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(8000),
  });
  let data = null;
  const text = await r.text();
  if (text) { try { data = JSON.parse(text); } catch (e) { data = null; } }
  return { ok: r.ok || r.status === 204, status: r.status, data, code: data && data.code };
}

async function getContact(headers, identifier, identifierType) {
  const q = identifierType ? `?identifierType=${encodeURIComponent(identifierType)}` : "";
  const res = await brevoJson(headers, "GET", `/contacts/${encodeURIComponent(identifier)}${q}`);
  if (res.status === 404 || res.code === "document_not_found") return null;
  if (!res.ok) {
    const err = new Error("brevo_lookup_failed");
    err.status = res.status;
    err.code = res.code || "lookup_failed";
    throw err;
  }
  return res.data;
}

async function findByPhone(headers, e164) {
  const digits = phoneDigits(e164);
  const tries = [
    [e164, "phone_id"],
    [digits, "phone_id"],
    [e164, "whatsapp_id"],
    [digits, "whatsapp_id"],
  ];
  for (const [id, type] of tries) {
    if (!id) continue;
    const found = await getContact(headers, id, type);
    if (found) return found;
  }
  return null;
}

function leadAttributes({ phone, location, bedrooms, listingUrl, score, existing, includePhone, setSource }) {
  const attrs = {};
  if (includePhone && phone) {
    attrs.SMS = phone;
    attrs.WHATSAPP = phone;
  }
  if (location) attrs.LOCATION = location;
  if (bedrooms != null) attrs.BEDROOMS = bedrooms;
  if (listingUrl) attrs.LISTING_URL = listingUrl;
  if (score) attrs.SCORE = score;
  if (setSource && !hasSource(existing)) attrs.SOURCE = SOURCE_VALUE;
  return attrs;
}

function coreAttributes(phone, includePhone) {
  const attrs = {};
  if (includePhone && phone) {
    attrs.SMS = phone;
    attrs.WHATSAPP = phone;
  }
  return attrs;
}

async function writeContact(headers, { existing, email, attrs, listId, phone, includePhone }) {
  const listIds = Number.isInteger(listId) && listId > 0 ? [listId] : undefined;
  const payload = { attributes: attrs };
  if (listIds) payload.listIds = listIds;

  const attempt = async (attributes) => {
    if (existing && existing.id) {
      return brevoJson(headers, "PUT", `/contacts/${existing.id}?identifierType=contact_id`, { ...payload, attributes });
    }
    const body = { attributes, updateEnabled: true, getId: true };
    if (email) body.email = email;
    if (listIds) body.listIds = listIds;
    return brevoJson(headers, "POST", "/contacts", body);
  };

  let res = await attempt(attrs);
  if (res.ok) return { ok: true, id: (res.data && res.data.id) || (existing && existing.id) || null };

  // One rejected optional field must not lose the lead.
  if (res.status === 400) {
    leadLog("optional_attribute_rejected", { status: res.status, code: res.code || "invalid_parameter" });
    res = await attempt(coreAttributes(phone, includePhone));
    if (res.ok) return { ok: true, id: (res.data && res.data.id) || (existing && existing.id) || null, retried: true };
  }

  if (!existing && (res.status === 400 || res.code === "duplicate_parameter")) {
    const again = email ? await getContact(headers, email) : null;
    const byPhone = !again && phone ? await findByPhone(headers, phone) : null;
    const found = again || byPhone;
    if (found) {
      const retryAttrs = leadAttributes({
        phone, location: attrs.LOCATION, bedrooms: attrs.BEDROOMS, listingUrl: attrs.LISTING_URL,
        score: attrs.SCORE, existing: found, includePhone, setSource: true,
      });
      return writeContact(headers, { existing: found, email, attrs: retryAttrs, listId, phone, includePhone });
    }
  }

  leadLog("contact_write_failed", { status: res.status, code: res.code || "write_failed" });
  return { ok: false };
}

async function saveLeadContact(headers, env, lead) {
  const listId = Number(env.BREVO_LIST_ID);
  const emailContact = lead.email ? await getContact(headers, lead.email) : null;
  const phoneContact = lead.phone ? await findByPhone(headers, lead.phone) : null;
  const split = Boolean(emailContact && phoneContact && emailContact.id !== phoneContact.id);

  if (split) {
    leadLog("email_phone_conflict", { emailContactId: emailContact.id, phoneContactId: phoneContact.id });
    const emailAttrs = leadAttributes({ ...lead, existing: emailContact, includePhone: false, setSource: true });
    const phoneAttrs = leadAttributes({ ...lead, existing: phoneContact, includePhone: true, setSource: true });
    const a = await writeContact(headers, { existing: emailContact, email: lead.email, attrs: emailAttrs, listId, phone: lead.phone, includePhone: false });
    const b = await writeContact(headers, { existing: phoneContact, email: "", attrs: phoneAttrs, listId, phone: lead.phone, includePhone: true });
    return { ok: a.ok || b.ok, split: true };
  }

  const existing = emailContact || phoneContact;
  const includePhone = Boolean(lead.phone);
  const attrs = leadAttributes({ ...lead, existing, includePhone, setSource: true });
  if (existing && lead.email && !contactEmail(existing)) attrs.EMAIL = lead.email;
  return writeContact(headers, {
    existing,
    email: existing ? "" : lead.email,
    attrs,
    listId,
    phone: lead.phone,
    includePhone,
  });
}

export async function lead(request, env) {
  if (request.method !== "POST") return json(405, { ok: false, code: "method" });

  let input = {};
  try { input = await request.json(); } catch (e) { input = {}; }
  if (input._honey) return json(200, { ok: true, skipped: true });

  const emailRaw = String(input.email || "").trim().toLowerCase();
  const validEmail = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(emailRaw);
  const email = validEmail ? emailRaw : "";
  const phoneIn = String(input.whatsapp || "").trim();
  const phoneNorm = normalizeWhatsApp(phoneIn);
  const location = String(input.property || input.area || input.location || "").trim();
  const bedrooms = bedroomsValue(input.bedrooms);
  const listingUrl = String(input.listing_url || input.url || "").trim();
  const formSource = String(input.source || input._subject || "Website form").trim();
  const score = String(input.score || input.listing_score || input.snapshot_score || "").trim();

  if (phoneIn && !phoneNorm.ok) {
    return json(400, { ok: false, code: "invalid_phone", error: PHONE_ERROR });
  }
  if (!email && !phoneNorm.e164) return json(400, { ok: false, code: "missing_contact" });

  if (!env.BREVO_API_KEY) {
    leadLog("brevo_unconfigured", { hasEmail: Boolean(email), hasPhone: Boolean(phoneNorm.e164) });
    return json(200, { ok: false, code: "brevo_unconfigured" });
  }

  const headers = {
    "api-key": env.BREVO_API_KEY,
    "Content-Type": "application/json",
    Accept: "application/json",
  };
  const fromEmail = env.BREVO_FROM_EMAIL || "hi@indavillas.com";
  const fromName = env.BREVO_FROM_NAME || "Kristaps Jansons | IndaVillas";
  const results = { contact: false, email: false, whatsapp: false };
  const phone = phoneNorm.e164;

  try {
    const saved = await saveLeadContact(headers, env, { email, phone, location, bedrooms, listingUrl, score });
    results.contact = Boolean(saved && saved.ok);
    if (!results.contact) leadLog("contact_not_saved", { hasEmail: Boolean(email), hasPhone: Boolean(phone) });
  } catch (e) {
    leadLog("brevo_unavailable", { status: e && e.status, code: (e && e.code) || "network" });
  }

  // 2. Send transactional confirmation email from hi@indavillas.com
  if (email) {
    const propDesc = bedrooms && location
      ? `${bedrooms}-bedroom property in ${location}`
      : location ? `property in ${location}` : "property";

    const isAudit = /audit|snapshot|foundation/i.test(formSource) || !!listingUrl;
    const subject = isAudit
      ? `Your IndaVillas revenue diagnostic${location ? " — " + location : ""}`
      : `Your free revenue gap analysis — ${propDesc}`;

    const htmlBody = isAudit
      ? `<div style="font-family:Helvetica,Arial,sans-serif;color:#121512;line-height:1.6;max-width:560px">
          <p>Hi there,</p>
          <p>Thanks for running your <strong>${escHtml(propDesc)}</strong> through the IndaVillas revenue diagnostic${score ? ` (initial score: <strong>${escHtml(score)}</strong>)` : ""}.</p>
          ${listingUrl ? `<p>Listing reviewed: <a href="${escHtml(listingUrl)}">${escHtml(listingUrl)}</a></p>` : ""}
          <p>If you'd like us to compare it against similar top-10% properties in your area and walk through the top changes worth the most, just reply <strong>&ldquo;Yes&rdquo;</strong> to this email.</p>
          <p>Best,<br><strong>Kristaps Jansons</strong><br>Co-founder, IndaVillas<br><a href="https://indavillas.com">indavillas.com</a></p>
        </div>`
      : `<div style="font-family:Helvetica,Arial,sans-serif;color:#121512;line-height:1.6;max-width:560px">
          <p>Hi there,</p>
          <p>Thanks for requesting your free revenue gap analysis on IndaVillas for your <strong>${escHtml(propDesc)}</strong>.</p>
          <p>To place it against similar properties nearby and send over the three changes worth the most, could you reply with:</p>
          <ol>
            <li>Your <strong>Airbnb, Booking.com, or Vrbo link</strong></li>
            <li><em>(Optional)</em> Your rough average monthly revenue or occupancy right now</li>
          </ol>
          <p>Once you send that over, I'll take a look and come back with a clear breakdown&mdash;free, with no obligation.</p>
          <p>Best,<br><strong>Kristaps Jansons</strong><br>Co-founder, IndaVillas<br><a href="https://indavillas.com">indavillas.com</a></p>
        </div>`;

    try {
      const r = await fetch("https://api.brevo.com/v3/smtp/email", {
        method: "POST",
        headers,
        body: JSON.stringify({
          sender: { name: fromName, email: fromEmail },
          replyTo: { name: fromName, email: fromEmail },
          to: [{ email }],
          subject,
          htmlContent: htmlBody,
        }),
        signal: AbortSignal.timeout(8000),
      });
      results.email = r.ok;
      if (!r.ok) leadLog("confirm_email_failed", { status: r.status });
    } catch (e) {
      leadLog("confirm_email_failed", { code: "network" });
    }
  }

  // 3. Instant WhatsApp send. Leave BREVO_WA_SENDER empty in production: the Brevo
  // automation on list 45 already sends the first message. Setting the sender would send it twice.
  const waSender = phoneDigits(env.BREVO_WA_SENDER);
  const waTo = phoneDigits(phone);
  const waTemplateId = Number(env.BREVO_WA_TEMPLATE_ID || 49);
  if (waSender && waTo.length >= 6 && Number.isInteger(waTemplateId) && waTemplateId > 0) {
    try {
      const r = await fetch("https://api.brevo.com/v3/whatsapp/sendMessage", {
        method: "POST",
        headers,
        body: JSON.stringify({
          senderNumber: waSender,
          contactNumbers: [waTo],
          templateId: waTemplateId,
        }),
        signal: AbortSignal.timeout(8000),
      });
      results.whatsapp = r.ok;
      if (!r.ok) leadLog("whatsapp_send_failed", { status: r.status });
    } catch (e) {
      leadLog("whatsapp_send_failed", { code: "network" });
    }
  }

  return json(200, { ok: results.contact || results.email || results.whatsapp, ...results });
}
