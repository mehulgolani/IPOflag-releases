/* Fills in a registrar's allotment form the way a person would. The Android app runs this inside the registrar's own page,
   again and again until it answers something other than "wait":
   done = submitted, missing = the IPO isn't in the registrar's list, hand = the person has to fill in the page. */
function fillForm(pan, ipo) {
  const words = (s) => s.toLowerCase().replace(/&/g, ' and ').replace(/\b(limited|ltd|ipo|sme|the|private|pvt)\b/g, ' ').replace(/[^a-z0-9]+/g, ' ').trim();
  const want = words(ipo), same = (s) => { const w = words(s); return w === want || w.startsWith(want + ' ') || (w.length > 5 && want.startsWith(w + ' ')); };
  const $ = (q) => document.querySelector(q), seen = (e) => e && e.getClientRects().length > 0;
  const type = (e, v) => { Object.getOwnPropertyDescriptor(e.tagName === 'SELECT' ? HTMLSelectElement.prototype : HTMLInputElement.prototype, 'value').set.call(e, v); for (const n of ['input', 'change']) e.dispatchEvent(new Event(n, { bubbles: true })); };
  const at = window.ipoFlag || (window.ipoFlag = { step: 0, since: Date.now(), picked: 0 });
  /* true = picked, false = not in the list, null = the list hasn't loaded yet */
  const pick = (e) => {
    const all = e ? [...e.options].filter((o) => o.value && o.value !== '0' && !/select|choose/i.test(o.text)) : [];
    if (!all.length) return null;
    const o = all.find((x) => same(x.text));
    if (!o) return false;
    if (e.value !== o.value) type(e, o.value);
    return true;
  };
  const past = Date.now() - at.since, slow = past > 15000, host = location.hostname;
  if (document.readyState !== 'complete' && past < 7000) return 'wait'; // the page's own buttons may not work yet
  const plain = (list, before, box, button) => {
    const ok = pick($(list));
    if (ok === null) return slow ? 'hand' : 'wait';
    if (!ok) return 'missing';
    before?.();
    if (!seen($(box))) return slow ? 'hand' : 'wait';
    if (!at.step++) return 'wait'; // give the page a moment after choosing
    type($(box), pan); $(button).click();
    return 'done';
  };
  if (host === 'in.mpms.mufg.com') return plain('#ddlCompany', () => { if (!at.step) $('input[name=gender][value=PAN]').click(); }, '#txtStat', '#btnsearc');
  if (/^ipo[12]?\.bigshareonline\.com$/.test(host)) return plain('#ddlCompany', () => { if ($('#SelectionType').value !== 'PN') type($('#SelectionType'), 'PN'); }, '#txtpan', '#btn_Search');
  if (host === 'www.purvashare.com') return plain('#company_id', null, 'input[name=panNumber]', '#ipo-query button[type=submit]');
  if (host === 'ipostatus.kfintech.com') {
    const menu = [...document.querySelectorAll('[role=option]')], box = $('[role=combobox]');
    if (!box) return slow ? 'hand' : 'wait';
    if (!at.picked) {
      if (!menu.length) { box.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 })); return slow ? 'hand' : 'wait'; }
      const o = menu.find((x) => same(x.textContent));
      if (!o) return 'missing';
      o.click(); at.picked = 1; return 'wait';
    }
    if (menu.length) return slow ? 'hand' : 'wait';
    if (at.step++ === 0) { $('input[type=radio][value=PAN], input[type=radio][value=pan]')?.click(); return 'wait'; }
    const input = [...document.querySelectorAll('input[type=text]')].filter(seen).pop();
    if (at.step === 2) { type(input, pan); return 'wait'; }
    [...document.querySelectorAll('button')].find((b) => /submit/i.test(b.textContent)).click();
    return 'done';
  }
  return 'hand';
}

/* Makes the open page ready for the next person, so that it need not be loaded again. The answer of the person before has to be
   gone completely, or it could be read as that of the next one: "ready" only then, "wait" before, and "again" for a fresh page. */
function nextPerson() {
  const gone = (q) => document.querySelectorAll(q).forEach((e) => { e.replaceChildren(); e.style.display = 'none'; });
  const host = location.hostname, seen = (q) => [...document.querySelectorAll(q)].some((e) => e.getClientRects().length);
  if (host === 'in.mpms.mufg.com') {
    gone('#tbl_DetSec');
    const box = window.jQuery('#dialog');
    if (box.hasClass('ui-dialog-content')) box.dialog('option', 'hide', null).dialog('close');
  } else if (/^ipo[12]?\.bigshareonline\.com$/.test(host)) {
    gone('#dMore');
    document.querySelectorAll('#lbl1, #lbl2, #lbl3, #lbl4, #lbl5').forEach((e) => { e.textContent = ''; });
    document.querySelector('#dPrint').style.display = 'none';
    document.querySelectorAll('.sweet-alert h2, .sweet-alert p').forEach((e) => { e.textContent = ''; });
    if (seen('.sweet-alert')) window.swal.close();
  } else return 'again';
  delete window.ipoFlag;
  return readAnswer() === 'wait' ? 'ready' : 'wait';
}

/* Reads the registrar's answer after the form was sent, or "wait". Only what the page says clearly counts:
   yes = shares allotted (with how many), no = applied but none, none = no application with this PAN, busy = try later, slow = asked too often,
   odd = can't tell. */
function readAnswer() {
  const all = (q) => [...document.querySelectorAll(q)].filter((e) => e.getClientRects().length), said = (q) => all(q).map((e) => e.innerText.trim()).filter(Boolean).join(' ');
  const host = location.hostname, found = [];
  const byHead = (table) => { // a table with the headings on top
    const rows = [...table.rows], k = rows.length ? [...rows[0].cells].findIndex((c) => /allot/i.test(c.innerText)) : -1;
    if (k >= 0) for (const r of rows.slice(1)) if (r.cells[k]) found.push(r.cells[k].innerText);
  };
  let note = '';
  if (host === 'in.mpms.mufg.com') {
    for (const c of all('#tbl_DetSec td')) if (/^securities allotted$/i.test(c.innerText.trim())) found.push(c.nextElementSibling?.innerText ?? '');
    note = said('.ui-dialog');
  } else if (/^ipo[12]?\.bigshareonline\.com$/.test(host)) {
    all('#dMore table').forEach(byHead);
    if (!found.length && said('#lbl1, #lbl3')) found.push(said('#lbl5'));
    note = said('.sweet-alert, .swal-modal');
  } else if (host === 'www.purvashare.com') {
    all('.results-table').forEach(byHead);
    note = said('.notification-banner');
  } else if (host === 'ipostatus.kfintech.com') {
    for (const c of all('.results-container td')) if (/^allotted:/i.test(c.innerText.trim())) found.push(c.querySelector('b')?.innerText ?? '');
    note = said('[role=dialog]');
  }
  if (found.length) {
    let n = 0, odd = false;
    for (const f of found.map((x) => x.replace(/,/g, '').trim())) if (/^\d+(\.0+)?$/.test(f)) n += parseInt(f, 10); else if (!/^(non|not|nil)\b/i.test(f)) odd = true;
    return n ? 'yes ' + n : odd ? 'odd' : 'no';
  }
  if (/no (record|data)|not found/i.test(note)) return 'none';
  return /please wait/i.test(note) && !/service is busy/i.test(note) ? 'slow' : note ? 'busy' : 'wait';
}
