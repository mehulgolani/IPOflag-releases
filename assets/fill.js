/* Fills in a registrar's allotment form the way a person would. The Android app runs this inside the registrar's own page,
   again and again until it answers something other than "wait":
   done = submitted, missing = the IPO isn't in the registrar's list, hand = the person has to fill in the page,
   sum = all filled in but the sum or the code from a picture, which only a person may answer, fail = the page is empty. */
function fillForm(pan, ipo) {
  const words = (s) => s.toLowerCase().replace(/&/g, ' and ').replace(/\b(limited|ltd|ipo|sme|the|private|pvt)\b/g, ' ').replace(/[^a-z0-9]+/g, ' ').trim();
  const want = words(ipo), tight = (s) => s.replace(/ /g, '');
  const same = (s) => { const w = words(s); return tight(w) === tight(want) || w.startsWith(want + ' ') || (w.length > 5 && want.startsWith(w + ' ')); };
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
  if (past > 6000 && !document.body.innerText.trim()) return 'fail';
  const plain = (list, before, box, button) => {
    const ok = pick($(list));
    if (ok === null) return slow ? 'hand' : 'wait';
    if (!ok) return 'missing';
    before?.();
    if (!seen($(box))) return slow ? 'hand' : 'wait';
    if (!at.step++) return 'wait'; // give the page a moment after choosing
    type($(box), pan);
    if (!button) return 'sum';
    $(button).click();
    return 'done';
  };
  if (host === 'in.mpms.mufg.com') return plain('#ddlCompany', () => { if (!at.step) $('input[name=gender][value=PAN]').click(); }, '#txtStat', '#btnsearc');
  if (/^ipo[12]?\.bigshareonline\.com$/.test(host)) return plain('#ddlCompany', () => { if ($('#SelectionType').value !== 'PN') type($('#SelectionType'), 'PN'); }, '#txtpan', '#btn_Search');
  const left = (code, said) => { if (said === 'sum') $(code).scrollIntoView({ block: 'center' }); return said; };
  if (host === 'www.purvashare.com') return left('#captcha', plain('#company_id', null, 'input[name=panNumber]', null));
  if (/^ipostatus[123]\.cameoindia\.com$/.test(host)) {
    if (!$('#drpCompany')) return past > 6000 ? 'fail' : 'wait';
    return left('#txt_phy_captcha', plain('#drpCompany', () => { if ($('#ddlUserTypes').value !== 'PAN NO') type($('#ddlUserTypes'), 'PAN NO'); }, '#txtfolio', null));
  }
  if (host === 'www.skylinerta.com') { // the IPO on one page, the PAN on the next one, which also has the answer
    const form = $('#display_application');
    if (form) {
      if (!same(form.querySelector('p')?.textContent ?? '')) return 'hand';
      if (!at.step++) return 'wait';
      type($('#pan'), pan); form.querySelector('button[type=submit]').click();
      return 'done';
    }
    const ok = pick($('#company')); // goes on by itself, as a rule
    if (ok === false) return 'missing';
    if (ok && ++at.step === 15) $('#IPOForm button').click();
    return slow ? 'hand' : 'wait';
  }
  if (host === 'maashitla.com') {
    const ok = pick($('select#company')), by = $('input[name=search_type][value=pan]'), box = $('#identifier');
    if (ok === null || !by || !box) return slow ? 'hand' : 'wait';
    if (!ok) return 'missing';
    if (!by.checked) { by.click(); return 'wait'; } // empties the box and takes the last answer away
    const go = box.closest('form').querySelector('button');
    if (box.value !== pan) { type(box, pan); return 'wait'; }
    if (go.disabled) return slow ? 'hand' : 'wait';
    go.click();
    return 'done';
  }
  if (host === 'www.integratedregistry.in') {
    if (!$('#CompDdl2')) { // the page before
      const next = $('a[href="IPOListing.aspx"]');
      if (next && !at.step++) next.click();
      return slow ? 'hand' : 'wait';
    }
    const ok = pick($('#CompDdl2'));
    if (!ok) return past < 5000 ? 'wait' : ok === null ? slow ? 'hand' : 'wait' : 'missing'; // the list comes a moment later
    if ($('#ChoiceDdl2').value !== '3') type($('#ChoiceDdl2'), '3');
    if (!seen($('#Pan_txt2'))) return slow ? 'hand' : 'wait';
    type($('#Pan_txt2'), pan);
    return left('#Captcha_Txt', 'sum');
  }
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

/* Whether the page a person goes on with is still about this PAN, so that the answer can be kept for the right one. */
function sameAs(pan) {
  const box = document.querySelector('input[name=panNumber]');
  return !box || !box.value || box.value.trim().toUpperCase() === pan;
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
  } else if (host === 'www.skylinerta.com' && document.querySelector('#display_application #pan')) {
    gone('.error_message, .resultsec, .searchapp, .tablediv'); // the form for the next PAN is on the page with the answer
  } else if (host === 'maashitla.com' && document.querySelector('input[name=search_type]')) {
    document.querySelector('input[name=search_type][value=application_no]').click(); // the page itself takes its answer away then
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
  let note = '', strange = false;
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
  } else if (host === 'www.skylinerta.com') {
    // Only a label that can't mean anything else, such as "Shares Allotted" but not "Allotment Date"
    const label = (t) => /^(no\.? ?of )?(equity )?(shares?|securities|qty\.?|quantity)? ?(allott?ed|allotment)( (equity )?(shares?|securities|qty\.?|quantity))? ?:?$/i.test(t.replace(/\s+/g, ' ').trim());
    const box = all('.resultsec, .searchapp, .tablediv table, table.table');
    for (const t of new Set(box.flatMap((e) => e.tagName === 'TABLE' ? [e] : [...e.querySelectorAll('table')]))) {
      const rows = [...t.rows], k = rows.length > 1 ? [...rows[0].cells].findIndex((c) => label(c.innerText)) : -1;
      if (k >= 0 && rows[0].cells.length > 2) { for (const r of rows.slice(1)) if (r.cells[k]) found.push(r.cells[k].innerText); }
      else for (const c of t.querySelectorAll('td, th')) if (label(c.innerText)) found.push(c.nextElementSibling?.innerText ?? '');
    }
    if (!found.length) for (const li of box.flatMap((e) => [...e.querySelectorAll('li')])) {
      const [head, ...rest] = li.innerText.split(/[:\n]/).map((t) => t.trim()).filter(Boolean);
      if (head && label(head)) found.push(rest.join(' '));
    }
    strange = box.length > 0 && !found.length;
    note = said('.error_message');
  } else if (host === 'maashitla.com') {
    for (const c of all('.result-block dt')) if (/^shares allotted$/i.test(c.innerText.trim())) found.push(c.nextElementSibling?.innerText ?? '');
    note = said('.result-block.alert');
  } else if (host === 'ipostatus.kfintech.com') {
    for (const c of all('.results-container td')) if (/^allotted:/i.test(c.innerText.trim())) found.push(c.querySelector('b')?.innerText ?? '');
    note = said('[role=dialog]');
  }
  if (found.length) {
    let n = 0, odd = false;
    for (const f of found.map((x) => x.replace(/,/g, '').trim())) if (/^\d+(\.0+)?$/.test(f)) n += parseInt(f, 10); else if (!/^(non|not|nil)\b/i.test(f)) odd = true;
    return n ? 'yes ' + n : odd ? 'odd' : 'no';
  }
  if (strange) return 'odd';
  if (/no (allotment )?(record|data)|not found/i.test(note)) return 'none';
  return /please wait/i.test(note) && !/service is busy/i.test(note) ? 'slow' : note ? 'busy' : 'wait';
}
