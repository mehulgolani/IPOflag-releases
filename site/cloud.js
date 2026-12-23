/* Backup in the person's own Google Drive. Needs Android app 1.4 (phone.cloud), which signs in and talks to Google.
   PANs are left out unless the person turns them on, and then they are locked with a password before they leave the phone. */
const KEEP = ['applied', 'kinds', 'bells', 'order', 'view', 'look', 'remind'];
let cloud = load('cloud'), busy = '', cloudNote = '', found = null, asking = '', cloudJob = 0, heardCloud = null, due = 0;
const keepCloud = () => save('cloud', cloud);
const SAY = { login: 'Please sign in with Google again.', cancel: 'Sign-in was cancelled.', setup: 'Google sign-in isn’t set up for this app yet.', offline: 'Couldn’t reach Google. Check your internet and try again.', fail: 'Something went wrong. Try again later.' };

window.clouded = (n, word, text) => { if (n === cloudJob && heardCloud) { const h = heardCloud; heardCloud = null; h({ word, text }); } };
const cloudAsk = (act, text = '', ask = false) => new Promise((ok) => { heardCloud?.({ word: 'cancel', text: '' }); heardCloud = ok; phone.cloud(++cloudJob, act, text, ask); });

/* Password lock: PBKDF2, then AES-GCM */
const b64 = (a) => btoa(String.fromCharCode(...new Uint8Array(a))), un64 = (t) => Uint8Array.from(atob(t), (c) => c.charCodeAt(0));
async function keyFrom(word, salt) {
  const raw = await crypto.subtle.importKey('raw', new TextEncoder().encode(word.normalize('NFC')), 'PBKDF2', false, ['deriveBits']);
  return b64(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: un64(salt), iterations: 600000 }, raw, 256));
}
const aes = (key, use) => crypto.subtle.importKey('raw', un64(key), 'AES-GCM', false, [use]);
async function lockPans() {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  return { salt: cloud.salt, iv: b64(iv), data: b64(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await aes(cloud.key, 'encrypt'), new TextEncoder().encode(JSON.stringify(people())))) };
}
const openPans = async (box, key) => JSON.parse(new TextDecoder().decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: un64(box.iv) }, await aes(key, 'decrypt'), un64(box.data))));

async function pack() {
  const all = {};
  for (const k of KEEP) all[k] = load(k);
  return { v: 1, at: new Date().toISOString(), all, pans: cloud.key ? await lockPans() : cloud.box || null };
}
function unpack(text) {
  try { const d = JSON.parse(text); return d.v === 1 && d.at && d.all ? d : null; } catch { return null; }
}
/* What the backup would hold, without the time, so nothing is sent when nothing changed */
const print = () => JSON.stringify([KEEP.map(load), cloud.key ? people() : !!cloud.box]);

async function backUp(force = false) {
  if (busy || !cloud.on) return;
  busy = 'save'; cloudNote = ''; drawCloud();
  const now = print();
  const there = force ? { word: 'empty' } : await cloudAsk('load', '', false);
  if (there.word === 'ok') {
    const d = unpack(there.text);
    if (d && d.at !== cloud.at) { busy = ''; found = d; drawCloud(); return; } // another phone saved in between: let the person choose
  } else if (there.word !== 'empty') { busy = ''; cloudNote = there.word; drawCloud(); return; }
  const d = await pack(), r = await cloudAsk('save', JSON.stringify(d), force);
  busy = '';
  if (r.word === 'ok') { Object.assign(cloud, { at: d.at, print: now }); found = null; keepCloud(); } else cloudNote = r.word;
  drawCloud();
}
/* Called after every change on this phone; waits until the person has stopped tapping */
function changed() {
  if (!phone?.cloud || !cloud.on || found) return;
  clearTimeout(due); due = setTimeout(() => { if (print() !== cloud.print) backUp(); }, 4000);
}
async function signIn() {
  if (busy) return;
  busy = 'in'; cloudNote = ''; drawCloud();
  const r = await cloudAsk('load', '', true);
  busy = '';
  const d = r.word === 'ok' && unpack(r.text);
  if (d) { cloud.on = true; keepCloud(); found = d; } else if (r.word === 'empty' || r.word === 'ok') { cloud.on = true; keepCloud(); backUp(true); return; } else cloudNote = r.word;
  drawCloud();
}
async function restore(d, word) {
  const next = { on: true, at: d.at };
  let list = null;
  if (d.pans) {
    if (word) {
      busy = 'open'; drawCloud();
      try { const key = await keyFrom(word, d.pans.salt); list = await openPans(d.pans, key); next.key = key; next.salt = d.pans.salt; } catch { busy = ''; cloudNote = 'wrong'; drawCloud(); return; }
      busy = '';
    } else next.box = d.pans; // keep the locked PANs in the backup, unopened
  }
  for (const k of KEEP) save(k, d.all[k] || {});
  if (list) save('pans', [...people().filter((p) => !list.some((x) => x.pan === p.pan)), ...list]);
  cloud = next; keepCloud();
  location.reload();
}
async function dropBackup() {
  busy = 'drop'; drawCloud();
  const r = await cloudAsk('drop', '', true);
  busy = '';
  if (r.word === 'ok') { cloud = {}; found = null; keepCloud(); asking = ''; cloudNote = 'dropped'; } else cloudNote = r.word;
  drawCloud();
}

const passForm = (id, text, button, twice) => `<form data-cloud="${id}" autocomplete="off" novalidate><p class="k note">${text}</p><label>Password<input name="word" type="password" autocomplete="off" maxlength="100"></label>${twice ? '<label>Type it again<input name="again" type="password" autocomplete="off" maxlength="100"></label>' : ''}<p class="bad" role="alert">${cloudNote === 'wrong' ? 'That password doesn’t open this backup.' : ''}</p><button class="mark good">${button}</button></form>`;
const when = (at) => new Date(at).toLocaleString('en-IN', { timeZone: 'Asia/Kolkata', day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' });
function backup() {
  const note = cloudNote === 'dropped' ? '<p class="k note" role="status">Backup deleted from your Google Drive.</p>' : SAY[cloudNote] ? `<p class="warn" role="alert">${SAY[cloudNote]}</p>` : '';
  const wait = { in: 'Signing in', save: 'Backing up', open: 'Opening', drop: 'Deleting' }[busy];
  let body;
  if (found) body = `<section class="card"><h2>Backup found</h2><p class="k note">From ${when(found.at)}. Restoring replaces the settings and marks on this phone. PANs saved here are kept.</p>${found.pans ? `${passForm('open', 'It also has saved PANs. Enter your backup password to bring them back.', 'Restore with PANs', false)}<button class="mark" data-do="cloud" data-id="restore">Restore without PANs</button>` : '<button class="mark good" data-do="cloud" data-id="restore">Restore this backup</button>'}<button class="mark" data-do="cloud" data-id="replace">${asking === 'replace' ? 'Tap again to replace it' : 'Use this phone’s data instead'}</button></section>`;
  else if (!cloud.on) body = `<section class="card"><h2>Google backup</h2><p class="k note">Keeps your applied marks, reminders and settings in your own Google Drive, so they come back on a new phone. The app can’t see your Gmail or other Drive files.</p><button class="mark good" data-do="cloud" data-id="in">Sign in with Google</button></section>`;
  else body = `<section class="card"><h2>Backup is on</h2><p class="k note">${cloud.at ? `Last backup ${when(cloud.at)}. ` : ''}Changes are saved by themselves.</p><button class="mark good" data-do="cloud" data-id="now">Back up now</button></section>
<section class="card"><ul class="opts"><li><button class="opt" role="switch" data-do="cloud" data-id="pans" aria-checked="${!!(cloud.key || cloud.box)}">${I.id}<span>Include saved PANs<small>${cloud.box ? 'Locked, from your last backup' : 'Locked with your password'}</small></span><i class="flip"></i></button></li></ul>${asking === 'pans' ? passForm('lock', 'At least 8 characters. Nobody can reset it: if you forget it, you type the PANs again.', 'Lock and back up', true) : ''}</section>
<section class="card"><ul class="opts"><li><button class="opt" data-do="cloud" data-id="off"><span>Turn off on this phone<small>The backup stays in your Drive</small></span></button></li><li><button class="opt red" data-do="cloud" data-id="drop"><span>${asking === 'drop' ? 'Tap again to delete the backup' : 'Delete backup'}<small>Removes it from your Google Drive</small></span></button></li></ul></section>`;
  return `${sub('Google backup')}<main class="in cloud${busy ? ' off' : ''}">${wait ? `<p class="k" role="status">${wait}…</p>` : ''}${note}${body}</main>`;
}
const drawCloud = () => { if (location.hash === '#/backup' || location.hash === '#/settings') draw(); };

function cloudTap(id) {
  if (busy) return;
  const was = asking; asking = '';
  if (id === 'in') return void signIn();
  if (id === 'now') return void backUp();
  if (id === 'restore') return void restore(found);
  if (id === 'replace') { if (was === 'replace') return void backUp(true); asking = 'replace'; }
  if (id === 'drop') { if (was === 'drop') return void dropBackup(); asking = 'drop'; }
  if (id === 'off') { cloud = {}; keepCloud(); cloudNote = ''; }
  if (id === 'pans') {
    if (cloud.key || cloud.box) { delete cloud.key; delete cloud.salt; delete cloud.box; keepCloud(); draw(); return void backUp(); }
    asking = was === 'pans' ? '' : 'pans';
  }
  draw();
}
async function cloudForm(form) {
  const f = form.elements, bad = (t) => { form.querySelector('.bad').textContent = t; };
  if (busy) return;
  if (form.dataset.cloud === 'open') { if (!f.word.value) return bad('Enter your password.'); return restore(found, f.word.value); }
  if (f.word.value.length < 8) return bad('Use at least 8 characters.');
  if (f.word.value !== f.again.value) return bad('The two passwords don’t match.');
  const word = f.word.value; busy = 'open'; drawCloud();
  cloud.salt = b64(crypto.getRandomValues(new Uint8Array(16))); cloud.key = await keyFrom(word, cloud.salt); keepCloud();
  busy = ''; asking = ''; backUp();
}
