/* Owner reports and IndaVillas invoices.
 * IndaVillas makes them outside the portal and uploads them on the admin Reports & invoices page or a client's
 * Documents tab, into clients/{email}/docs/{id} (the Documents tab owners already read).
 * The portal never makes, publishes or sends a report or invoice on its own. */
const { firstName, monthName, monthAdd } = require("./util");
const { getSettings, notify } = require("./notify");

// A file the admin uploaded (report, invoice, other): tell the owner it's in Documents
async function notifyUpload({ db, email, id }) {
  const s = await db.doc(`clients/${email}/docs/${String(id || "")}`).get();
  if (!s.exists) throw Object.assign(new Error("That file isn't there any more."), { code: "not-found" });
  const x = s.data(), cl = (await db.doc("clients/" + email).get()).data() || {}, st = await getSettings(db);
  const villa = cl.villaName || cl.data?.villaName || cl.data?.data?.villaName || "your villa", hi = `Hi ${firstName(cl.ownerName || cl.name) || "there"},`;
  const period = /^\d{4}-\d{2}$/.test(x.period || "") ? monthName(x.period) : "";
  let subject, line;
  if (x.type === "Invoice") {
    const amt = x.amount != null && !isNaN(Number(x.amount)) ? ` for ${[x.currency, Number(x.amount).toLocaleString("en-US", { minimumFractionDigits: 2 })].filter(Boolean).join(" ")}` : "";
    subject = `${x.title || "New invoice"} from ${st.companyName}`; line = `${x.title || "A new invoice"}${amt} is in your IndaVillas owner portal, under Documents.`;
  } else if (x.type === "Monthly report") {
    subject = `Your ${period ? period + " " : ""}report for ${villa}`; line = `Your ${period ? period + " " : ""}report for ${villa} is ready in the IndaVillas owner portal, under Documents.`;
  } else { subject = `New document from ${st.companyName}: ${x.title || x.fileName || "file"}`; line = `"${x.title || x.fileName || "A new file"}" is in your IndaVillas owner portal, under Documents.`; }
  return { sent: await notify(db, email, subject, [hi, line], st), emailEnabled: !!st.emailEnabled };
}

const iso = v => (v?.toDate ? v.toDate().toISOString() : v || null);
const at = x => iso(x.uploadedAt) || "";
// the month a report covers: the one chosen when it was uploaded, otherwise the month before the upload
const covers = x => (/^\d{4}-\d{2}$/.test(x.period || "") ? x.period : at(x) ? monthAdd(at(x).slice(0, 7), -1) : "");

// Every client with their unpaid invoices and their latest report, from the files in Documents
async function overview({ db, now }) {
  const clients = (await db.collection("clients").get()).docs, out = [];
  for (const c of clients) {
    const d = c.data(), docs = (await db.collection(`clients/${c.id}/docs`).get()).docs.map(x => x.data());
    const unpaid = docs.filter(x => x.type === "Invoice" && x.status !== "Paid");
    const rep = docs.filter(x => x.type === "Monthly report").sort((a, z) => covers(z).localeCompare(covers(a)) || at(z).localeCompare(at(a)))[0];
    out.push({ email: c.id, villaName: d.villaName || d.data?.villaName || "", owner: d.ownerName || d.name || "", linked: d.pms === "hostex" && (d.listingIds || []).length > 0,
      overdueInvoices: unpaid.filter(x => x.data?.due && x.data.due < now).length,
      unpaid: unpaid.length, unpaidTotal: unpaid.reduce((s, x) => s + (Number(x.amount) || 0), 0), unpaidCurrency: unpaid[0]?.currency || "",
      latestReport: rep ? { period: rep.period || "", covers: covers(rep), title: rep.title || "", uploadedAt: iso(rep.uploadedAt) } : null });
  }
  return out.sort((a, z) => a.villaName.localeCompare(z.villaName));
}

module.exports = { notifyUpload, overview };
