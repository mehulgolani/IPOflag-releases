/* The allotment popup: asks the registrar for every saved PAN, one after the other, and sorts people by the answer.
   Needs Android app 1.3 (phone.ask). Elsewhere the popup lists the people with a link to the registrar's page. */
const sheet = document.createElement('dialog');
sheet.className = 'sheet'; sheet.setAttribute('aria-labelledby', 'sheet-name');
document.body.append(sheet);
const known = {}; // clear answers, kept only until the app is closed
let pop = null, job = 0;
const hostOf = (r) => r.check.split('/')[2];
const canAsk = (r) => !!phone?.ask && AUTO.includes(hostOf(r));

function openCheck(id) {
  const r = data.ipos.find((x) => x.id === Number(id));
  if (!r?.check) return;
  pop = { r, got: {}, now: '', missing: false };
  for (const p of people()) if (known[r.id + p.pan]) pop.got[p.pan] = known[r.id + p.pan];
  history.pushState({ pop: 1 }, '');
  show(); sheet.showModal();
  if (canAsk(r)) next();
}
function next() {
  const p = pop && !pop.missing && people().find((x) => !pop.got[x.pan]);
  pop && (pop.now = p ? p.pan : '');
  if (p) phone.ask(++job, pop.r.check, `${fillForm};fillForm(${JSON.stringify(p.pan)},${JSON.stringify(pop.r.name)})`, `${readAnswer};readAnswer()`);
  if (pop) show();
}
/* The app calls this with the answer of one request */
window.heard = (n, said) => {
  if (!pop || n !== job || !pop.now) return;
  if (said === 'missing') pop.missing = true;
  else {
    pop.got[pop.now] = said;
    if (/^(yes|no$)/.test(said)) known[pop.r.id + pop.now] = said;
  }
  next();
};
function shut() { if (!pop) return; pop = null; job++; phone?.hush?.(); if (sheet.open) sheet.close(); }

function show() {
  const { r, got, now, missing } = pop, all = people(), auto = canAsk(r), host = esc(hostOf(r));
  const line = (p, end) => `<li><span>${esc(p.name)}<small>${hide(p.pan)}</small></span>${end}</li>`;
  const group = (name, tone, list, end) => list.length ? `<section class="${tone}"><h3><i></i>${name} <b>${list.length}</b></h3><ul class="pans">${list.map((p) => line(p, end(p))).join('')}</ul></section>` : '';
  const is = (re) => all.filter((p) => re.test(got[p.pan] || ''));
  const page = (p, word) => `<a href="${esc(r.check)}" target="_blank" rel="noopener noreferrer" data-act="page" data-pan="${p.pan}">${word}</a>`;
  const left = all.filter((p) => !got[p.pan]), done = all.length - left.length;
  let body;
  if (!all.length) body = `<p class="say">Save a PAN first. Then one tap here shows who got shares.</p><a class="mark good" href="#/pans" data-act="pans">Save a PAN</a><a class="link" href="${esc(r.check)}" target="_blank" rel="noopener noreferrer">Open the registrar’s page</a>`;
  else if (!auto) body = `<ul class="pans">${all.map((p) => line(p, page(p, phone?.check ? 'Open page' : 'Copy PAN and check'))).join('')}</ul><p class="k note">${phone && AUTO.includes(hostOf(r)) ? 'Update the app in Settings to see everyone’s result here.' : `Copies the PAN and opens ${host}. Choose the IPO there and paste the PAN.`}</p>`;
  else if (missing) body = `<p class="say"><b>Result not out yet</b>${esc(r.name)} isn’t on the registrar’s page. Try again later.</p><button class="mark" data-act="again">Check again</button>`;
  else {
    const yes = is(/^yes/), no = is(/^no$/), shares = yes.reduce((n, p) => n + Number(got[p.pan].slice(4)), 0);
    const sum = (n, word, tone = '') => `<div><b class="${tone}">${n}</b><span>${word}</span></div>`;
    body = `<div class="sum"><div class="three">${sum(all.length, all.length === 1 ? 'Account' : 'Accounts')}${sum(yes.length + no.length, 'Applied')}${sum(yes.length, 'Allotted', yes.length ? 'won' : '')}</div>${now ? `<p class="busy" role="status"><i></i>Checking ${done + 1} of ${all.length}</p>` : `<p class="total">Total shares allotted<b class="${shares ? 'won' : ''}">${shares.toLocaleString('en-IN')}</b></p>`}</div>
${group('Allotted', 'yes', yes, (p) => { const n = Number(got[p.pan].slice(4)); return `<em>${n.toLocaleString('en-IN')} share${n === 1 ? '' : 's'}</em>`; })}
${group('Not allotted', 'no', no, () => '<em>Not allotted</em>')}
${group('No application found', '', is(/^none$/), () => '')}
${group('Couldn’t check', '', is(/^(odd|busy|fail)$/), (p) => page(p, 'Open page'))}
${now ? group('Waiting', '', left, () => '') : `<div class="two"><button class="mark" data-act="again">Check again</button>${yes.length + no.length ? '<button class="mark" data-act="share">Share</button>' : ''}</div>`}
<p class="k note">From ${host}, the official registrar.</p>`;
  }
  const top = sheet.scrollTop;
  sheet.innerHTML = `<header>${logo(r)}<div><h2 id="sheet-name">${esc(r.name)}</h2><span class="k">Allotment result</span></div><button data-act="close">Close</button></header>${body}`;
  sheet.scrollTop = top;
}

sheet.addEventListener('click', (e) => {
  if (e.target === sheet) { history.back(); return; } // a tap outside the popup
  const b = e.target.closest('[data-act]');
  if (!b || !pop) return;
  const act = b.dataset.act;
  if (act === 'close') history.back();
  if (act === 'again') { pop.missing = false; for (const p of people()) delete known[pop.r.id + p.pan]; pop.got = {}; next(); }
  if (act === 'share') { // counts only: no names and no PANs
    const v = Object.values(pop.got), yes = v.filter((x) => /^yes/.test(x)), n = yes.reduce((a, x) => a + Number(x.slice(4)), 0);
    phone.share(`${pop.r.name} IPO: ${yes.length} of ${yes.length + v.filter((x) => x === 'no').length} applications allotted, ${n} shares`, location.href.split('#')[0]);
  }
  if (act === 'pans') { e.preventDefault(); shut(); location.replace('#/pans'); }
  if (act === 'page') {
    const p = people().find((x) => x.pan === b.dataset.pan);
    if (phone?.check) { e.preventDefault(); phone.check(pop.r.check, p.name, pop.r.name, p.pan, `${fillForm};fillForm(${JSON.stringify(p.pan)},${JSON.stringify(pop.r.name)})`); }
    else b.textContent = copy(p.pan) ? 'PAN copied' : 'Couldn’t copy, type it there';
  }
});
sheet.addEventListener('cancel', (e) => { e.preventDefault(); history.back(); });
sheet.addEventListener('load', (e) => { if (e.target.tagName === 'IMG') symbol(e.target); }, true);
sheet.addEventListener('error', (e) => { if (e.target.tagName === 'IMG') e.target.remove(); }, true);
addEventListener('popstate', shut);
