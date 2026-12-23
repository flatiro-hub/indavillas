/* Repeatable lead tests with a mocked Brevo API. No live Brevo calls, no real phone numbers. */
import { lead } from "../functions-lib/api.js";
import { normalizeWhatsApp } from "../assets/js/phone.js";

const FAKE_KEY = "test-brevo-key-not-real";
const PHONE_A = "+12025550147";
const PHONE_B = "+12025550148";
const EMAIL_A = "owner-a@example.com";
const EMAIL_B = "owner-b@example.com";

let passed = 0;
let failed = 0;
const failures = [];

function assert(cond, msg) {
  if (!cond) throw new Error(msg);
}

function request(body) {
  return new Request("https://example.test/api/lead", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
}

function env(extra = {}) {
  return { BREVO_API_KEY: FAKE_KEY, BREVO_LIST_ID: "45", BREVO_WA_SENDER: "", ...extra };
}

function createMock(options = {}) {
  const contacts = (options.contacts || []).map(c => ({
    id: c.id,
    email: c.email || "",
    attributes: { ...(c.attributes || {}) },
    listIds: [...(c.listIds || [])],
  }));
  const calls = [];
  let nextId = contacts.reduce((m, c) => Math.max(m, c.id), 0) + 1;

  const digits = v => String(v || "").replace(/\D/g, "");
  const findByEmail = email => contacts.find(c => c.email && c.email.toLowerCase() === String(email).toLowerCase());
  const findByPhone = value => {
    const d = digits(value);
    return contacts.find(c => digits(c.attributes.SMS) === d || digits(c.attributes.WHATSAPP) === d);
  };
  const findById = id => contacts.find(c => String(c.id) === String(id));

  function apply(contact, body) {
    if (body.email && !contact.email) contact.email = body.email;
    const attrs = body.attributes || {};
    for (const [k, v] of Object.entries(attrs)) {
      if (k === "EMAIL") contact.email = String(v || "").toLowerCase();
      else contact.attributes[k] = v;
    }
    for (const id of body.listIds || []) {
      if (!contact.listIds.includes(id)) contact.listIds.push(id);
    }
  }

  async function fetchMock(url, init = {}) {
    const u = new URL(url);
    const method = (init.method || "GET").toUpperCase();
    const body = init.body ? JSON.parse(init.body) : null;
    calls.push({ method, path: u.pathname + u.search, body, headers: init.headers || {} });

    if (options.unavailable) throw new Error("network down");
    if (u.pathname === "/v3/smtp/email") return new Response(JSON.stringify({ messageId: "m1" }), { status: 201 });
    if (u.pathname === "/v3/whatsapp/sendMessage") return new Response("{}", { status: 201 });

    if (u.pathname === "/v3/contacts" && method === "POST") {
      if (options.rejectOptional && body && body.attributes && (body.attributes.LOCATION || body.attributes.SCORE || body.attributes.LISTING_URL || body.attributes.BEDROOMS || body.attributes.SOURCE)) {
        return new Response(JSON.stringify({ code: "invalid_parameter", message: "Invalid attributes" }), { status: 400 });
      }
      const email = body && body.email;
      const sms = body && body.attributes && body.attributes.SMS;
      const existing = (email && findByEmail(email)) || (sms && findByPhone(sms));
      if (existing) {
        if (!body.updateEnabled) return new Response(JSON.stringify({ code: "duplicate_parameter" }), { status: 400 });
        apply(existing, body);
        return new Response(null, { status: 204 });
      }
      if (!email && !sms) return new Response(JSON.stringify({ code: "missing_parameter" }), { status: 400 });
      const created = { id: nextId++, email: email || "", attributes: { ...(body.attributes || {}) }, listIds: [...(body.listIds || [])] };
      contacts.push(created);
      return new Response(JSON.stringify({ id: created.id }), { status: 201 });
    }

    const contactMatch = u.pathname.match(/^\/v3\/contacts\/(.+)$/);
    if (contactMatch) {
      const identifier = decodeURIComponent(contactMatch[1]);
      const type = u.searchParams.get("identifierType");
      let found = null;
      if (type === "contact_id" || (!type && /^\d+$/.test(identifier) && findById(identifier))) found = findById(identifier);
      else if (type === "email_id" || identifier.includes("@")) found = findByEmail(identifier);
      else if (type === "phone_id" || type === "whatsapp_id") found = findByPhone(identifier);
      else found = findByEmail(identifier) || findByPhone(identifier) || findById(identifier);

      if (method === "GET") {
        if (!found) return new Response(JSON.stringify({ code: "document_not_found" }), { status: 404 });
        return new Response(JSON.stringify(found), { status: 200 });
      }
      if (method === "PUT") {
        if (!found) return new Response(JSON.stringify({ code: "document_not_found" }), { status: 404 });
        if (options.rejectOptional && body && body.attributes && (body.attributes.LOCATION || body.attributes.SCORE || body.attributes.LISTING_URL || body.attributes.BEDROOMS || body.attributes.SOURCE)) {
          return new Response(JSON.stringify({ code: "invalid_parameter", message: "Invalid attributes" }), { status: 400 });
        }
        apply(found, body || {});
        return new Response(null, { status: 204 });
      }
    }

    return new Response(JSON.stringify({ code: "not_found", path: u.pathname }), { status: 404 });
  }

  return { contacts, calls, fetchMock };
}

async function withMock(mock, fn) {
  const original = globalThis.fetch;
  globalThis.fetch = mock.fetchMock;
  try { return await fn(); }
  finally { globalThis.fetch = original; }
}

async function run(name, fn) {
  try {
    await fn();
    passed++;
    console.log("ok  " + name);
  } catch (e) {
    failed++;
    failures.push(name + ": " + e.message);
    console.log("not ok  " + name + "  " + e.message);
  }
}

function contactWrites(mock) {
  return mock.calls.filter(c => c.path.startsWith("/v3/contacts") && (c.method === "POST" || c.method === "PUT"));
}

await run("phone helper requires a country code and does not guess Indonesia", async () => {
  assert(normalizeWhatsApp("+1 202 555 0147").e164 === PHONE_A, "plus format");
  assert(normalizeWhatsApp("001 202 555 0147").e164 === PHONE_A, "00 prefix");
  assert(!normalizeWhatsApp("081234567890").ok, "local number must not be guessed");
  assert(!normalizeWhatsApp("123").ok, "too short");
  assert(normalizeWhatsApp("").empty, "empty is allowed");
});

await run("WhatsApp only becomes a contact on list 45", async () => {
  const mock = createMock();
  const res = await withMock(mock, () => lead(request({ whatsapp: "+1 202 555 0147", source: "Listing audit (URL)" }), env()));
  const body = await res.json();
  assert(res.status === 200 && body.contact === true, "contact saved");
  assert(mock.contacts.length === 1, "one contact");
  const c = mock.contacts[0];
  assert(!c.email, "no email required");
  assert(c.attributes.SMS === PHONE_A && c.attributes.WHATSAPP === PHONE_A, "SMS and WHATSAPP set");
  assert(c.listIds.includes(45), "added to list 45");
  assert(JSON.stringify(c.attributes.SOURCE) === JSON.stringify(["Website Form"]), "SOURCE is Website Form");
  assert(!mock.calls.some(c => c.path === "/v3/whatsapp/sendMessage"), "site does not send WhatsApp when sender is empty");
});

await run("email only still works", async () => {
  const mock = createMock();
  const res = await withMock(mock, () => lead(request({ email: EMAIL_A, property: "Marbella", bedrooms: "5" }), env()));
  const body = await res.json();
  assert(body.contact === true && body.email === true, "contact and confirmation email");
  assert(mock.contacts[0].email === EMAIL_A, "email stored");
  assert(mock.contacts[0].attributes.BEDROOMS === 5, "bedrooms sent as a number");
  assert(mock.contacts[0].listIds.includes(45), "list 45");
});

await run("email and WhatsApp together", async () => {
  const mock = createMock();
  await withMock(mock, () => lead(request({ email: EMAIL_A, whatsapp: "001 202 555 0147", listing_url: "https://www.airbnb.com/rooms/1" }), env()));
  const c = mock.contacts[0];
  assert(c.email === EMAIL_A && c.attributes.SMS === PHONE_A, "both identifiers");
  assert(c.listIds.includes(45), "list 45");
});

await run("existing contact matched by email is updated, SOURCE kept, blanks do not wipe", async () => {
  const mock = createMock({
    contacts: [{ id: 11, email: EMAIL_A, attributes: { SOURCE: ["Agents"], LOCATION: "Keep me", SMS: PHONE_B, WHATSAPP: PHONE_B }, listIds: [2] }],
  });
  await withMock(mock, () => lead(request({ email: EMAIL_A, whatsapp: PHONE_A, location: "" }), env()));
  const c = mock.contacts[0];
  assert(c.id === 11, "same contact");
  assert(JSON.stringify(c.attributes.SOURCE) === JSON.stringify(["Agents"]), "SOURCE not overwritten");
  assert(c.attributes.LOCATION === "Keep me", "blank location did not wipe");
  assert(c.attributes.SMS === PHONE_A, "phone updated");
  assert(c.listIds.includes(45) && c.listIds.includes(2), "added to list 45");
});

await run("existing contact matched by phone is updated and added to the list", async () => {
  const mock = createMock({
    contacts: [{ id: 22, email: "", attributes: { SMS: PHONE_A, WHATSAPP: PHONE_A, SOURCE: ["Referral Connection"] }, listIds: [] }],
  });
  await withMock(mock, () => lead(request({ whatsapp: "+1 202 555 0147", score: "77/100" }), env()));
  const c = mock.contacts[0];
  assert(mock.contacts.length === 1 && c.id === 22, "matched by phone");
  assert(c.attributes.SCORE === "77/100", "score updated");
  assert(JSON.stringify(c.attributes.SOURCE) === JSON.stringify(["Referral Connection"]), "SOURCE kept");
  assert(c.listIds.includes(45), "list 45");
});

await run("email and phone belonging to two contacts does not merge or steal the phone", async () => {
  const mock = createMock({
    contacts: [
      { id: 31, email: EMAIL_A, attributes: { LOCATION: "Email owner" }, listIds: [] },
      { id: 32, email: EMAIL_B, attributes: { SMS: PHONE_A, WHATSAPP: PHONE_A }, listIds: [] },
    ],
  });
  const res = await withMock(mock, () => lead(request({ email: EMAIL_A, whatsapp: PHONE_A, score: "80/100" }), env()));
  const body = await res.json();
  assert(body.contact === true, "lead still saved");
  const emailC = mock.contacts.find(c => c.id === 31);
  const phoneC = mock.contacts.find(c => c.id === 32);
  assert(emailC.listIds.includes(45) && phoneC.listIds.includes(45), "both added to the list");
  assert(emailC.attributes.SMS !== PHONE_A, "phone not moved onto the email contact");
  assert(phoneC.email === EMAIL_B, "phone contact email not overwritten");
  assert(mock.contacts.length === 2, "contacts were not merged");
});

await run("invalid phone is rejected with a friendly error", async () => {
  const mock = createMock();
  const res = await withMock(mock, () => lead(request({ whatsapp: "555-0147", email: EMAIL_A }), env()));
  const body = await res.json();
  assert(res.status === 400 && body.code === "invalid_phone", "rejected");
  assert(/country code/i.test(body.error), "friendly error");
  assert(mock.calls.length === 0, "Brevo not called");
});

await run("rejected optional attribute still saves number and list membership", async () => {
  const mock = createMock({ rejectOptional: true });
  const res = await withMock(mock, () => lead(request({
    whatsapp: PHONE_A, property: "Nowhere", score: "bad-score", listing_url: "https://example.com/x", bedrooms: "4",
  }), env()));
  const body = await res.json();
  assert(body.contact === true, "saved after retry");
  const c = mock.contacts[0];
  assert(c.attributes.SMS === PHONE_A && c.attributes.WHATSAPP === PHONE_A, "number kept");
  assert(c.listIds.includes(45), "list kept");
});

await run("Brevo unavailable is logged without personal data and does not throw", async () => {
  const mock = createMock({ unavailable: true });
  const logs = [];
  const warn = console.warn;
  console.warn = (...args) => logs.push(args.join(" "));
  try {
    const res = await withMock(mock, () => lead(request({ email: EMAIL_A, whatsapp: PHONE_A }), env()));
    const body = await res.json();
    assert(res.status === 200 && body.contact === false, "returns failure without crashing");
    const joined = logs.join("\n");
    assert(/brevo_unavailable/.test(joined), "failure logged");
    assert(!joined.includes(EMAIL_A) && !joined.includes(PHONE_A) && !joined.includes(FAKE_KEY), "no secrets or full personal data");
  } finally {
    console.warn = warn;
  }
});

await run("missing BREVO_API_KEY is reported and does not call Brevo", async () => {
  const mock = createMock();
  const logs = [];
  const warn = console.warn;
  console.warn = (...args) => logs.push(args.join(" "));
  try {
    const res = await withMock(mock, () => lead(request({ whatsapp: PHONE_A }), { BREVO_LIST_ID: "45" }));
    const body = await res.json();
    assert(body.code === "brevo_unconfigured" && body.ok === false, "unconfigured");
    assert(mock.calls.length === 0, "no Brevo call");
    assert(logs.join("\n").includes("brevo_unconfigured"), "logged");
    assert(!logs.join("\n").includes(PHONE_A), "phone not logged");
  } finally {
    console.warn = warn;
  }
});

await run("honeypot is still ignored", async () => {
  const mock = createMock();
  const res = await withMock(mock, () => lead(request({ whatsapp: PHONE_A, _honey: "bot" }), env()));
  const body = await res.json();
  assert(body.skipped === true && mock.contacts.length === 0, "honeypot skipped");
});

await run("non-numeric bedrooms are omitted", async () => {
  const mock = createMock();
  await withMock(mock, () => lead(request({ email: EMAIL_A, bedrooms: "five" }), env()));
  assert(mock.contacts[0].attributes.BEDROOMS == null, "bedrooms omitted");
});

console.log(`\n${passed} passed, ${failed} failed`);
if (failed) {
  console.error(failures.join("\n"));
  process.exit(1);
}
