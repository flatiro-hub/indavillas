/* International WhatsApp / phone numbers for the website forms and /api/lead.
 * A country code is required (+ or 00). Nothing here guesses a country, so a
 * local number cannot be rewritten into someone else's international number.
 */
import { parsePhoneNumberFromString } from "./vendor/libphonenumber-max.js";

export const PHONE_ERROR = "That WhatsApp number does not look complete. Include the country code, for example +1 555 234 5678.";
export const PHONE_REQUIRED = "Add your WhatsApp number, with the country code, for example +1 555 234 5678.";

export function normalizeWhatsApp(value) {
  const raw = String(value || "").trim();
  if (!raw) return { ok: true, empty: true, e164: "", international: "" };
  const withPlus = raw.replace(/^\s*00/, "+");
  if (!withPlus.startsWith("+")) return { ok: false, empty: false, e164: "", international: "" };
  let parsed = null;
  try { parsed = parsePhoneNumberFromString(withPlus); } catch (e) { parsed = null; }
  if (!parsed || !parsed.isValid()) return { ok: false, empty: false, e164: "", international: "" };
  return { ok: true, empty: false, e164: parsed.format("E.164"), international: parsed.formatInternational() };
}

export function phoneDigits(value) {
  return String(value || "").replace(/\D/g, "");
}
