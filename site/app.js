'use strict';
const MUST = 50, CAN = 20, LOW = 2; // GMP %, the rating limits
const app = document.getElementById('app');
const esc = (v) => String(v).replace(/[&<>"']/g, (c) => '&#' + c.charCodeAt(0) + ';');
const inr = (v) => v.toLocaleString('en-IN', { minimumFractionDigits: v % 1 ? 2 : 0, maximumFractionDigits: 2 });
const rs = (v) => (v < 0 ? '−₹' : '₹') + inr(Math.abs(v));
const load = (k) => { try { return JSON.parse(localStorage.getItem(k)) || {}; } catch { return {}; } };
let data = null, failed = false, tab = 'Open', cut = 'Shares', open = {}, all = {}, home = 0;
let applied = load('applied'), kinds = { Mainboard: true, SME: true, ...load('kinds') };
/* Present only inside the Android app: it sends the 10 am reminders, so it needs to know these */
const phone = window.IPOFlagApp;
let bells = load('bells'), order = load('order').by || 'Rating';
/* The newest Android app. Raise both when a new APK is put on the site (versionCode and versionName) */
const NEWEST = 9, NEWNAME = '2.2';
const mineIs = phone ? (phone.version ? phone.version() : 1) : 0, old = mineIs > 0 && mineIs < NEWEST;
/* Version 1.0 can't update itself, so there the file opens in the browser. Later versions offer that too once Update was tapped, in case the phone blocks it */
const FILE = 'href="https://github.com/mehulgolani/IPOflag-releases/raw/main/site/IPO-Flag.apk"';
const fetchApp = () => phone.update ? 'href="#" data-do="update" data-id="update"' : FILE;
let updating = false;
/* With reminders off, the phone is told there is nothing to remind about */
let remindOn = load('remind').off !== true;
const tell = () => phone?.sync(JSON.stringify(remindOn ? { applied, kinds, bells } : { applied: {}, kinds: { Mainboard: false, SME: false }, bells: {} }));
const save = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch { /* private window */ } tell(); if (k !== 'cloud') window.changed?.(); };

/* India time, whatever the phone is set to */
const india = () => new Date(Date.now() + 330 * 6e4);
const today = () => india().toISOString().slice(0, 10);
const at = (d) => new Date(d + 'T00:00:00Z');
const days = (a, b) => Math.round((at(b) - at(a)) / 864e5);
const fmt = (d, o) => at(d).toLocaleDateString('en-GB', { timeZone: 'UTC', ...o });
const day = (d) => fmt(d, { day: 'numeric' }) + ' ' + fmt(d, { month: 'short' }).slice(0, 3);
const full = (d) => fmt(d, { weekday: 'short' }) + ' ' + day(d);
const span = (a, b) => a.slice(0, 7) === b.slice(0, 7) ? fmt(a, { day: 'numeric' }) + '–' + day(b) : day(a) + '–' + day(b);
const near = (d) => { const n = days(today(), d); return n === 0 ? 'today' : n === 1 ? 'tomorrow' : full(d); };
const clock = (t) => { const [h, m] = t.slice(11, 16).split(':').map(Number); return (h % 12 || 12) + ':' + String(m).padStart(2, '0') + (h < 12 ? ' am' : ' pm'); };
const stamp = (t) => (t.slice(0, 10) === today() ? '' : day(t.slice(0, 10)) + ', ') + clock(t);

const I = {
  bell: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.400" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="M9 1.800a5 5 0 0 0-5 5v3.400L2.600 13h12.800L14 10.200V6.800a5 5 0 0 0-5-5zM7.200 15.600a2 2 0 0 0 3.600 0"/></svg>',
  next: '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 3.500L10.500 8 6 12.500"/></svg>',
  tick: '<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><rect x="1" y="1" width="18" height="18" rx="5" style="fill:var(--a)"/><path d="M5.500 10.300l3 3 6-6.500" fill="none" style="stroke:var(--on)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  box: '<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><rect x="1.750" y="1.750" width="16.500" height="16.500" rx="4.300" style="fill:var(--card);stroke:var(--edge)" stroke-width="1.500"/></svg>',
  back: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.800" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12.500 4L6.500 10l6 6"/></svg>',
  yes: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="var(--a)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m4.500 10.500 3.700 3.700 7.300-8"/></svg>',
  done: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="9" r="7"/><path d="m5.900 9.200 2.200 2.200 4-4.500"/></svg>',
  look: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.500" aria-hidden="true"><circle cx="10" cy="10" r="7.500"/><path d="M10 2.500a7.500 7.500 0 0 1 0 15z" fill="currentColor"/></svg>',
  again: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M15.300 7.200A6.600 6.600 0 1 0 15.600 9.700M15.600 3.300v4h-4"/></svg>',
  filter: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" aria-hidden="true"><path d="M3.500 6h15M6.500 11h9M9.500 16h3"/></svg>',
  home: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3.500 17.500V13M8.500 17.500V9.500M13.500 17.500V12M18.500 17.500V5.500"/></svg>',
  cloud: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6.5 17h9a4 4 0 0 0 .8-7.900A5.500 5.500 0 0 0 5.700 9.600 3.750 3.750 0 0 0 6.500 17zM11 14.500v-4M9.200 12l1.800-1.800 1.800 1.800"/></svg>',
  gear: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6.500h9M17 6.500h2M3 15.500h2M10 15.500h9"/><circle cx="14.500" cy="6.500" r="2.500"/><circle cx="7.500" cy="15.500" r="2.500"/></svg>',
  id: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2.500" y="4.500" width="17" height="13" rx="2.500"/><circle cx="7.500" cy="9.700" r="1.800"/><path d="M4.900 14.300c.6-1.500 4.600-1.500 5.200 0M13 9.200h3.500M13 12.800h3.500"/></svg>',
  info: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="11" cy="11" r="8.500"/><path d="M11 10v5M11 7v.1"/></svg>',
  down: '<svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M11 3.500v10.500M7 10.300l4 4 4-4M4 18.500h14"/></svg>',
  next: '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 3.500 4.500 4.500L6 12.500"/></svg>',
  cal: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="3.200" width="14" height="12.800" rx="2.500"/><path d="M2 7.400h14M5.700 1.500v3M12.300 1.500v3"/></svg>',
  share: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 12.500V2.500M6.500 5.500L10 2.500l3.500 3M4 9.500v7h12v-7"/></svg>',
  file: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" style="stroke:var(--mid)" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 2.500v8.500M5.500 7.800L9 11.200l3.500-3.400M3 15h12"/></svg>',
};
const WORD = { must: 'Must apply', can: 'Can apply', risky: 'Risky', ignore: 'Ignore' };

/* Times subscribed -> estimated chance of getting a lot */
function odds(x) {
  if (x <= 1) return '100%, 1 in 1';
  const c = 100 / x;
  return (c < 1 ? c.toFixed(1) : Math.min(99, Math.round(c))) + '%, 1 in ' + (x < 10 ? Number(x.toFixed(1)) : Math.round(x));
}

function shape(r) {
  const t = today(), late = india().getUTCHours() >= 17;
  const phase = r.open > t ? 'Upcoming' : r.close > t || (r.close === t && !late) ? 'Open' : 'Closed';
  /* Two sites: the lower GMP counts. With only one site, an IPO is Risky at best */
  const sites = [r.gmp, r.gmp2].filter((v) => v != null), gmp = sites.length ? Math.min(...sites) : null;
  const raw = (gmp || 0) / r.price * 100, high = Math.max(0, ...sites) / r.price * 100, two = sites.length > 1;
  const level = two && raw >= MUST ? 'must' : two && raw >= CAN ? 'can' : high >= LOW ? 'risky' : 'ignore';
  /* Worth a warning: the sites are apart by 3% of the price or more, about ₹450 on a retail bid */
  const apart = two && high - raw >= 3 ? [gmp, Math.max(...sites)] : null, lone = !two && level === 'risky';
  const done = !!applied[r.id], retail = r.sub?.rows.retail, last = phase === 'Open' && r.close === t;
  let when = phase === 'Upcoming' ? 'Opens ' + near(r.open)
    : phase === 'Open' ? (last ? 'Closing today' : 'Closes ' + near(r.close))
    : r.list === t ? 'Lists today' : r.out && r.allot <= t ? 'Allotment out' : r.allot === t ? 'Allotment today' : r.allot > t ? 'Allotment ' + near(r.allot) : 'Lists ' + near(r.list);
  if (done) when = 'Applied. ' + when;
  if (r.type === 'SME' && !done) when += ', SME';
  return { ...r, gmp, ig: r.gmp, apart, lone, phase, level, done, last, when,
    pct: gmp == null ? '–' : (raw > 0 && raw < 1 ? '<1' : Math.floor(raw)) + '%', raw,
    pill: last && !done ? 'last' : '',
    rank: { must: 3, can: 2, risky: 1, ignore: 0 }[level], pay: r.price * r.qty, earn: Math.round((gmp || 0) * r.qty),
    chance: phase === 'Upcoming' || !r.sub ? 'Not open yet' : retail ? odds(retail[2]) : 'No retail part' };
}

const logo = (r) => r.logo ? `<span class="logo pic"><img src="${esc(r.logo)}" alt=""></span>` : `<span class="logo" aria-hidden="true">${esc(r.name.split(' ').slice(0, 2).map((w) => w[0]).join(''))}</span>`;
/* The rating as 1 to 4 coloured bars out of 4, so it can be read without telling the colours apart */
const STEPS = ['ignore', 'risky', 'can', 'must'];
const bars = (level) => `<svg class="bars ${level}" width="16" height="12" viewBox="0 0 16 12" aria-hidden="true">${STEPS.map((_, k) => `<rect x="${k * 4.5}" width="2.500" height="12" rx="1.250"${k > STEPS.indexOf(level) ? ' class="off"' : ''}/>`).join('')}</svg>`;
/* The colour of these figures is the rating: dark green must, light green can, amber risky, red ignore */
const tile = (r) => `<span class="tile ${r.level}"><span class="sr">${WORD[r.level]}. </span><span class="gmp"><small>GMP</small>${r.pct}${bars(r.level)}</span>${r.gmp == null ? '' : `<span class="ap">Earning <b>${rs(r.earn)}</b></span>`}</span>`;
const differ = (r) => r.apart ? `<span class="differ"><span>Two sites differ</span><b>GMP ${rs(r.apart[0])}–${inr(r.apart[1])}</b></span>` : r.lone ? '<span class="differ"><span>Only one site shows GMP</span></span>' : '';
const crore = (r) => rs(r.size >= 100 ? Math.round(r.size) : r.size) + ' Cr';
const band = (r) => r.low === r.price ? rs(r.price) : rs(r.low) + '–' + inr(r.price);
const kv = (k, v) => `<span><span class="k">${k}</span><span class="v">${esc(v)}</span></span>`;
function steps(list) {
  const t = today();
  return list.map(([name, from, to, text], k) => {
    const next = list[k + 1];
    return `<span><span class="dot ${to < t ? 'done' : from <= t ? 'on' : ''} ${next && next[1] <= t ? 'go' : ''}" aria-hidden="true">${next ? '<i></i>' : ''}<b></b></span><span class="k">${name}</span><span class="v">${text || day(from)}</span></span>`;
  }).join('');
}
function upright(list) {
  const t = today();
  return list.map(([name, from, to, text], k) => `<span class="${to < t ? 'done' : from <= t ? 'on' : ''}${list[k + 1] && list[k + 1][1] <= t ? ' go' : ''}"><i aria-hidden="true"></i><span class="k">${name}</span><span class="v">${text || day(from)}</span></span>`).join('');
}
function remind(r, wide) {
  const soon = r.phase === 'Upcoming', d = (soon ? r.open : r.close).replace(/-/g, '');
  const q = new URLSearchParams({ action: 'TEMPLATE', text: r.name + ' IPO ' + (soon ? 'opens today' : 'closes today'), dates: `${d}T100000/${d}T103000`, ctz: 'Asia/Kolkata', details: soon ? 'Bidding is open from 10 am.' : 'Last day to apply. Approve the UPI request by 5 pm.' });
  const label = soon ? 'Remind me when it opens' : 'Remind me on closing day';
  if (phone) return `<button class="bell${wide ? ' wide' : ''}" data-do="bell" data-id="${r.id}" aria-pressed="${!!bells[r.id]}" aria-label="${label}" title="${label}">${!wide ? I.bell : bells[r.id] ? 'Reminder on, tap to turn off' : label}</button>`;
  return `<a class="bell${wide ? ' wide' : ''}" href="https://calendar.google.com/calendar/render?${esc(q)}" target="_blank" rel="noopener" aria-label="${label}, in Google Calendar" title="${label}">${wide ? label : I.bell}</a>`;
}
const mark = (r) => `<button class="mark ${r.rank > 1 ? 'good' : ''}" data-do="mark" data-id="${r.id}" aria-pressed="${r.done}">${r.done ? 'Applied, tap to undo' : 'I’ve applied'}</button>`;

function card(r, on) {
  const s = r.sub?.rows, x = (k) => s?.[k] ? s[k][2].toFixed(s[k][2] >= 100 ? 0 : 2) + 'x' : '–';
  return `<article class="ipo ${r.level}"><button class="face" data-do="flip" data-id="${r.id}" aria-expanded="${on}">
<span class="who">${logo(r)}<span class="id"><span class="name">${esc(r.name)}</span><span class="when ${r.pill}">${r.when}</span></span>${tile(r)}</span>
<span class="facts"><span class="vt">${upright([['Apply', r.open, r.close, span(r.open, r.close)], ['Allotment', r.allot, r.allot], ['Listing', r.list, r.list]])}</span>
<span class="side">${[['You pay', rs(r.pay)], ['Price', band(r)], ['<i>Retail </i>chance', r.chance]].map(([k, v]) => `<span><span class="k">${k}</span><span class="v">${esc(v)}</span></span>`).join('')}</span>${differ(r)}</span></button>
${on ? `<div class="more"><div class="line"></div>
<div class="g3">${kv('Issue size', crore(r))}${kv('Minimum', inr(r.qty) + ' shares')}${kv('May list near', r.gmp == null ? 'Not known' : rs(r.price + r.gmp))}${kv('InvestorGain', r.ig == null ? 'No GMP' : rs(r.ig) + ' GMP')}${kv('Alphave', r.gmp2 == null ? 'No GMP' : rs(r.gmp2) + ' GMP')}${kv('Type', r.type)}</div>
<div class="line"></div>
<div><span class="k" style="margin-bottom:12px">${s ? 'Subscription at ' + stamp(r.sub.at) : 'Subscription starts when bidding opens'}</span>${s ? `<div class="g4">${kv('Total', x('total'))}${kv('QIB', x('qib'))}${kv('HNI', x('hni'))}${kv('Retail', x('retail'))}</div>` : ''}${r.phase === 'Open' && s?.total && s.total[2] < .9 ? '<span class="k note">Under 90% subscribed so far. If it closes below 90%, the IPO is usually cancelled and refunded.</span>' : ''}</div>
<a class="full" href="#/ipo/${r.id}">Full details${I.next}</a>
${r.phase === 'Open' ? `<div class="acts">${mark(r)}${remind(r)}</div>` : r.phase === 'Upcoming' ? `<div class="acts">${remind(r, true)}</div>` : ''}
${r.last ? '<span class="k mid">Approve the UPI request by 5 pm today</span>' : ''}</div>` : ''}</article>`;
}

/* Bidding hours, yet the figures are over 90 minutes old */
function stale() {
  const n = india(), h = n.getUTCHours(), w = n.getUTCDay();
  const age = (n - new Date(data.at.slice(0, 16) + ':00Z')) / 6e4;
  return age > 1500 || (w > 0 && w < 6 && h >= 11 && h < 18 && age > 90);
}

const SORT = {
  GMP: (a, b) => b.raw - a.raw,
  'Closing date': (a, b) => a.close.localeCompare(b.close) || b.raw - a.raw,
  Earning: (a, b) => b.earn - a.earn,
  'Retail chance': (a, b) => (a.sub?.rows.retail?.[2] ?? 1e9) - (b.sub?.rows.retail?.[2] ?? 1e9),
};

/* Every date from today on, with what happens to which IPO */
function calendar() {
  const t = today(), late = india().getUTCHours() >= 17, map = {}, items = data.ipos.filter((r) => kinds[r.type]).map(shape);
  const EV = [['close', 'Closes'], ['open', 'Opens'], ['allot', 'Allotment'], ['list', 'Lists']];
  for (const r of items) for (const [k] of EV) if (r[k] >= t) ((map[r[k]] ??= {})[k] ??= []).push(r);
  const dates = Object.keys(map).sort();
  return `${title('Calendar', true)}
<main class="in">${picked()}<div class="sw" role="group" aria-label="Show as">${['Timeline', 'By day'].map((k) => `<button data-do="view" data-id="${k}" aria-pressed="${k === view}">${k}</button>`).join('')}</div>${view === 'Timeline' ? timeline() : dates.map((d) => `<section class="card dayrow"><h2>${d === t ? '<em>Today</em>' : ''}<b>${fmt(d, { day: 'numeric' })}</b>${fmt(d, { month: 'short' }).slice(0, 3)}, ${fmt(d, { weekday: 'short' })}</h2><dl>${EV.filter(([k]) => map[d][k]).map(([k, name]) => `<dt${k === 'close' && d === t && !late ? ' class="hot"' : ''}>${k === 'close' && d === t && late ? 'Closed' : name}</dt><dd>${map[d][k].sort((a, b) => b.rank - a.rank || b.raw - a.raw).map((r) => `<a href="#/ipo/${r.id}"><span>${esc(r.name)}<span class="sr">, ${WORD[r.level]}</span></span><b class="${r.level}"><span class="sr">GMP </span>${r.pct}</b>${bars(r.level)}</a>`).join('')}</dd>`).join('')}</dl></section>`).join('') || `<p class="none">${kinds.Mainboard || kinds.SME ? 'No dates coming up.' : NONE}</p>`}
<p class="k">Dates can still change.</p></main>`;
}
/* One bar per IPO: bidding days, then allotment and listing */
let view = load('view').by || 'Timeline';
function timeline() {
  const t = today(), W = 34, all = data.ipos.filter((r) => kinds[r.type]).map(shape).sort((a, b) => (a.phase === 'Closed') - (b.phase === 'Closed') || a.close.localeCompare(b.close) || b.rank - a.rank || b.raw - a.raw);
  if (!all.length) return `<p class="none">${kinds.Mainboard || kinds.SME ? 'No dates coming up.' : NONE}</p>`;
  const from = all.reduce((m, r) => r.open < m ? r.open : m, t), to = all.reduce((m, r) => r.list > m ? r.list : m, t);
  const x = (d) => days(from, d) * W, dates = Array.from({ length: Math.max(days(from, to) + 1, 12) }, (_, k) => new Date(+at(from) + k * 864e5).toISOString().slice(0, 10));
  return `<div class="legend"><span><i class="span"></i>Apply</span><span><i class="al"></i>Allotment</span><span><i class="li"></i>Listing</span></div>
<section class="card time"><div class="scroll" tabindex="0" aria-label="Timeline, scroll sideways for more days"><div class="track" style="width:${dates.length * W}px"><div class="today" style="left:${x(t)}px"></div><div class="cols" aria-hidden="true">${dates.map((d, k) => `<span class="${d === t ? 'cur' : [0, 6].includes(at(d).getUTCDay()) ? 'off' : ''}"><small>${k === 0 || d.endsWith('-01') ? fmt(d, { month: 'short' }).slice(0, 3) : fmt(d, { weekday: 'narrow' })}</small><b>${fmt(d, { day: 'numeric' })}</b></span>`).join('')}</div>
${all.map((r) => `<a class="lane" href="#/ipo/${r.id}" aria-label="${esc(r.name)}, ${WORD[r.level]}. Bidding ${span(r.open, r.close)}, allotment ${day(r.allot)}, listing ${day(r.list)}"><span>${esc(r.name)}<small>GMP ${r.pct}</small></span><i class="rail" style="left:${x(r.close) + W / 2}px;width:${x(r.list) - x(r.close)}px"></i><i class="span ${r.level}" style="left:${x(r.open) + 4}px;width:${x(r.close) - x(r.open) + W - 8}px"></i><i class="al" style="left:${x(r.allot) + W / 2 - 6}px"></i><i class="li" style="left:${x(r.list) + W / 2 - 6}px"></i></a>`).join('')}</div></div></section>`;
}

/* Light or dark, and the colour of buttons and links. Rating colours never change */
const look = load('look'), COLORS = { Green: '#0a7a4e', Blue: '#1f5fc4', Purple: '#6b3fc0', Orange: '#a84a0a' };
function paint() {
  const dark = look.theme === 'Dark', root = document.documentElement;
  root.dataset.theme = dark ? 'Dark' : 'Light'; root.dataset.color = look.color in COLORS ? look.color : 'Green';
  document.querySelector('meta[name=theme-color]').content = dark ? '#1c1f22' : '#ffffff';
  phone?.look?.(dark);
}
const title = (t, pick) => `<header class="bar main"><div><h1>${t}</h1>${pick ? funnel() : ''}</div></header>`;
const row = (icon, name, to, more = '') => `<li><a class="opt" ${to}>${icon}<span>${name}${more ? `<small>${more}</small>` : ''}</span>${I.next}</a></li>`;
const settings = () => `${title('Settings')}
<main class="in"><section class="card"><h2>Theme</h2><div class="sw" role="group" aria-label="Theme">${['Light', 'Dark'].map((k) => `<button data-do="theme" data-id="${k}" aria-pressed="${k === (look.theme || 'Light')}">${k}</button>`).join('')}</div>
<div class="looks" role="radiogroup" aria-label="Colour">${Object.entries(COLORS).map(([k, c]) => `<button role="radio" data-do="color" data-id="${k}" aria-checked="${k === (look.color || 'Green')}"><i style="background:${c}"></i>${k}</button>`).join('')}</div></section>
<section class="card"><ul class="opts">${phone ? `<li><button class="opt" role="switch" data-do="remind" data-id="remind" aria-checked="${remindOn}">${I.bell}<span>Daily reminder<small>About 10 am on weekdays</small></span><i class="flip"></i></button></li>` : ''}
${old ? `<li><a class="opt" ${fetchApp()}>${I.down}<span>App update<small>${updating ? 'Downloading. Android will ask you to install it' : `Version ${NEWNAME} is ready`}</small></span><b class="get">Update</b></a></li>${updating ? row(I.down, 'Didn’t work?', FILE, 'Get it in your browser instead') : ''}` : mineIs ? `<li><div class="opt">${I.down}<span>App update<small>Version ${NEWNAME}, you have the newest</small></span></div></li>` : ''}
${row(I.id, 'Saved PANs', 'href="#/pans"', people().length ? `${people().length} saved on this phone` : 'For checking allotment')}
${phone?.cloud ? row(I.cloud, 'Google backup', 'href="#/backup"', found ? 'Needs your choice' : cloud.on ? SAY[cloudNote] ? 'Last backup didn’t work' : cloud.at ? `Saved ${when(cloud.at)}` : 'On' : 'Sign in to save your data') : ''}
${row(I.info, 'How ratings work', 'href="#/rules"')}
${phone || navigator.share ? row(I.share, 'Share IPO Flag', 'href="#/settings" data-do="tellall" data-id="tellall"') : ''}
${!phone && /Android/.test(navigator.userAgent) ? row(I.down, 'Get the Android app', 'href="IPO-Flag.apk"', 'Adds a daily reminder') : ''}</ul></section>
<div class="about"><img src="icons/192.png" alt="" width="64" height="64"><strong>IPO Flag</strong><small>Figures updated ${stamp(data.at)}</small></div></main>`;
const rules = () => `${sub('How ratings work')}<main class="in"><section class="card rules"><dl>${[['must', `${MUST}% GMP or more`], ['can', `${CAN}% to under ${MUST}%`], ['risky', `${LOW}% to under ${CAN}%, or only one site shows GMP`], ['ignore', `Under ${LOW}% on both sites`]].map(([k, v]) => `<dt>${bars(k)}${WORD[k]}</dt><dd>${v}</dd>`).join('')}<dt>You pay</dt><dd>The smallest bid you can place, at the top price</dd><dt>Earning</dt><dd>The lower GMP on that bid, if you get the shares</dd><dt>Retail chance</dt><dd>Estimated from retail subscription. Changes until bidding closes</dd></dl>
<p>When the two sites differ, the lower GMP counts. GMP is unofficial and can change or be wrong. Ratings follow GMP only, not the quality of the company, and are not financial advice. GMP from InvestorGain and Alphave, other figures from InvestorGain, reviews from Chittorgarh.</p></section></main>`;
const sub = (t) => `<header class="bar"><div><button data-do="back" aria-label="Back">${I.back}</button><span>${t}</span><i></i></div></header>`;

/* One button for Mainboard, SME and the order. Anything hidden or re-ordered is said on the page, so no IPO goes missing unnoticed */
const NONE = 'Choose Mainboard or SME in the filter to see IPOs.';
const only = () => kinds.Mainboard && kinds.SME ? '' : kinds.Mainboard ? 'Mainboard only' : kinds.SME ? 'SME only' : 'Nothing chosen';
const sorted = () => location.hash.length < 3 && order !== 'Rating' ? 'sorted by ' + (order === 'GMP' ? order : order.toLowerCase()) : '';
const funnel = () => `<button class="pickbtn${only() || sorted() ? ' set' : ''}" data-do="pick" data-id="pick" aria-haspopup="dialog" aria-label="Filter and sort" title="Filter and sort">${I.filter}</button>`;
const picked = () => { const text = [only(), sorted()].filter(Boolean).join(', '); return text ? `<p class="picked"><span>${text.replace(/^./, (c) => c.toUpperCase())}</span><button data-do="reset" data-id="reset">Reset</button></p>` : ''; };
const picker = document.createElement('dialog');
picker.className = 'sheet pick'; picker.setAttribute('aria-labelledby', 'pick-name');
document.body.append(picker);
function choices() {
  picker.innerHTML = `<header><div><h2 id="pick-name">Show</h2></div><button data-pick="done">Done</button></header>
<div class="set1" role="group" aria-labelledby="pick-name">${['Mainboard', 'SME'].map((k) => `<button role="checkbox" data-pick="kind" data-id="${k}" aria-checked="${!!kinds[k]}">${k}${kinds[k] ? I.tick : I.box}</button>`).join('')}</div>
${location.hash.length < 3 ? `<h3 id="pick-sort">Sort by</h3><div class="set1" role="radiogroup" aria-labelledby="pick-sort">${['Rating', ...Object.keys(SORT)].map((k) => `<button role="radio" data-pick="sort" data-id="${k}" aria-checked="${k === order}">${k}${k === order ? I.yes : ''}</button>`).join('')}</div>` : ''}`;
}
picker.addEventListener('click', (e) => {
  const b = e.target.closest('[data-pick]'), id = b?.dataset.id;
  if (e.target === picker || b?.dataset.pick === 'done') { history.back(); return; }
  if (!b) return;
  if (b.dataset.pick === 'kind') { kinds[id] = !kinds[id]; save('kinds', kinds); }
  if (b.dataset.pick === 'sort') { order = id; save('order', { by: order }); }
  choices(); draw();
  picker.querySelector(`[data-id="${id}"]`).focus({ preventScroll: true });
});
picker.addEventListener('cancel', (e) => { e.preventDefault(); history.back(); });
addEventListener('popstate', () => { if (picker.open) picker.close(); });

function list() {
  const items = data.ipos.filter((r) => kinds[r.type]).map(shape);
  const by = { Open: (a, b) => b.rank - a.rank || a.close.localeCompare(b.close) || b.raw - a.raw, Upcoming: (a, b) => a.open.localeCompare(b.open) || b.rank - a.rank || b.raw - a.raw, Closed: (a, b) => b.rank - a.rank || a.list.localeCompare(b.list) || b.raw - a.raw };
  const groups = ['Open', 'Upcoming', 'Closed'].map((g) => ({ g, items: items.filter((r) => r.phase === g).sort(SORT[order] || by[g]) }));
  const shown = groups.filter((x) => x.items.length && (tab === 'All' || tab === x.g));
  /* Headline: the best IPO still to apply for, or the next good one to open */
  const top = (l) => l.filter((r) => r.rank && !r.done).sort((a, b) => b.rank - a.rank || b.raw - a.raw)[0];
  const live = groups[0].items, soon = groups[1].items, best = top(live), first = soon.map((r) => r.open).sort()[0], next = !live.length && top(soon.filter((r) => r.open === first));
  const kind = kinds.Mainboard === kinds.SME ? '' : kinds.SME ? 'SME ' : 'Mainboard ';
  const lead = (label, r) => `<a href="#/ipo/${r.id}"><small>${label}</small><span>${esc(r.name)}</span><b class="${r.level}">${r.pct}</b></a>`;
  const say = best ? lead('Best <i>open </i>now', best) : live.some((r) => r.rank) ? 'All good IPOs applied' : live.length ? 'Nothing worth applying for today' : next ? lead(`Opens ${near(first)}`, next) : only() === 'Nothing chosen' ? 'No IPOs shown' : first ? `Next ${kind}IPO opens ${near(first)}` : `No ${kind}IPO open now`;
  return `<header class="top"><div class="wrap"><div class="brand"><img src="icons/192.png" alt="" width="40" height="40"><div><strong>IPO <span>Flag</span></strong><small>Updated ${stamp(data.at)}</small></div><nav>${funnel()}<button data-do="reload" aria-label="Refresh" title="Refresh">${I.again}</button></nav></div>
<h1>${say}</h1>
${failed ? '<p class="warn">Couldn’t reach the internet. These are the last figures saved on your phone.</p>' : stale() ? '<p class="warn">These figures are older than usual. Check your broker app before you apply.</p>' : ''}
<div class="tabs" role="group" aria-label="Section">${['All', 'Open', 'Upcoming', 'Closed'].map((n) => `<button data-do="tab" data-id="${n}" aria-pressed="${n === tab}">${n}${n === 'All' ? '' : `<span>${groups.find((x) => x.g === n).items.length}</span>`}</button>`).join('')}</div>
</div></header>
<main class="wrap">${picked()}${shown.map((x) => {
    const isOn = (r) => open[r.id] ?? !!all[x.g], every = x.items.every(isOn), ends = x.items.filter((r) => r.last).length;
    return `<section class="sec">${tab === 'All' ? `<div class="sechead"><h2>${x.g}${ends ? `<span>${ends} closing today</span>` : ''}</h2><button data-do="all" data-id="${x.g}" data-to="${every ? '' : 1}">${every ? 'Hide details' : 'Show details'}</button></div>` : ''}<div class="grid">${x.items.map((r) => card(r, isOn(r))).join('')}</div></section>`;
  }).join('') || `<p class="none">${kinds.Mainboard || kinds.SME ? 'No ' + (!kinds.SME ? 'Mainboard ' : !kinds.Mainboard ? 'SME ' : '') + 'IPOs here right now.' : NONE}</p>`}
<p class="k end">GMP is unofficial and can be wrong. Ratings are not financial advice. <a href="#/rules">How ratings work</a></p></main>`;
}

const table = (heads, widths, rows) => `<table><thead><tr>${heads.map((h, k) => `<th scope="col" style="width:${widths[k]}%">${h}</th>`).join('')}</tr></thead><tbody>${rows.map(([name, cells, part]) => `<tr${part ? ' class="part"' : ''}><th scope="row">${name}</th>${cells.map((c) => `<td${/x$/.test(c) ? ' class="x"' : ''}>${c}</td>`).join('')}</tr>`).join('')}</tbody></table>`;

function inside(r) {
  const s = r.sub?.rows, NAMES = [['qib', 'QIB'], ['hni', 'HNI'], ['big', 'Over ₹10L', 1], ['small', '₹2–10L', 1], ['retail', 'Retail'], ['staff', 'Employees'], ['holders', 'Shareholders'], ['total', 'Total']];
  const money = cut !== 'Shares', part = (v) => (money ? v * r.price / 1e7 : v / 1e5).toFixed(2);
  const lots = [['retail', 'Retail', r.qty], ['small', 'HNI ₹2–10L', r.hni], ['big', 'HNI over ₹10L', r.big]].filter(([k, , q]) => s?.[k] && q && (k === 'retail' || r.big > r.hni));
  const n = (v) => inr(Math.floor(v)), sh = r.share, sum = sh.total;
  const res = [['anchor', 'Anchor'], ['qib', 'QIB'], ['hni', 'HNI'], ['retail', 'Retail'], ['staff', 'Employees'], ['holders', 'Shareholders'], ['maker', 'Market maker'], ['other', 'Others']].filter(([k]) => sh[k]);
  const kind = (v) => /avoid/i.test(v) ? 2 : /not rated/i.test(v) ? 3 : /^(apply|subscribe)/i.test(v) ? 0 : 1;
  const tone = [['var(--g)', 'apply'], ['#9a9ea5', 'neutral or may apply'], ['var(--r)', 'avoid'], ['var(--track)', 'not rated']];
  const revs = r.reviews.map((v) => ({ ...v, t: kind(v.view) })).sort((a, b) => a.t - b.t), count = tone.map((_, k) => revs.filter((v) => v.t === k).length);
  return `<header class="bar"><div><button data-do="back" aria-label="Back to all IPOs">${I.back}</button><span>IPO details</span>${phone || navigator.share ? `<button data-do="share" data-id="${r.id}" aria-label="Share this IPO">${I.share}</button>` : '<i></i>'}</div></header>
<main class="in"><section class="ipo ${r.level}"><div class="who">${logo(r)}<div class="id"><h1 class="name">${esc(r.name)}</h1><span class="when">${r.type}, ${r.when.replace(/, SME$/, '').replace(/^[A-Z]/, (c) => c.toLowerCase())}</span></div>${tile(r)}</div>
<div class="g3 nums">${kv('You pay', rs(r.pay))}${kv('Minimum', inr(r.qty) + ' shares')}${kv('Retail chance', r.chance)}${kv('Price', band(r))}${kv('Issue size', crore(r))}${kv('May list near', r.gmp == null ? 'Not known' : rs(r.price + r.gmp))}</div>${differ(r)}</section>
${allotment(r)}<section class="card"><h2>Key dates</h2><div class="g4 dates" style="margin-top:18px;--hue:var(--${r.rank > 1 ? 'g' : 'mid'})">${steps([[r.open > today() ? 'Opens' : 'Opened', r.open, r.open], [r.phase === 'Closed' ? 'Closed' : 'Closes', r.open, r.close, day(r.close)], ['Allotment', r.allot, r.allot], ['Listing', r.list, r.list]])}</div><p class="k" style="margin-top:16px">Allotment and listing dates can still change.</p></section>
<section class="card"><div class="head"><h2>${r.phase === 'Closed' ? 'Final subscription' : 'Live subscription'}</h2>${s ? `<span class="k">Updated ${stamp(r.sub.at)}</span>` : ''}</div>
${s ? `<div class="big"><b>${s.total ? s.total[2].toFixed(2) + 'x' : '–'}</b>subscribed in total</div><div class="sw" role="group" aria-label="Show subscription by">${['Shares', '₹ crore'].map((c) => `<button data-do="cut" data-id="${c}" aria-pressed="${c === cut}">${c}</button>`).join('')}</div>
${table(['Investor', 'Offered', 'Applied', 'Times'], [28, 26, 26, 20], NAMES.filter(([k]) => s[k]).map(([k, name, p]) => [name, [part(s[k][0]), part(s[k][1]), s[k][2].toFixed(2) + 'x'], p]))}<p class="k note">${money ? 'Value at ' + rs(r.price) + ' a share.' : 'Shares in lakh.'}</p>` : '<p class="k note">Starts when bidding opens.</p>'}</section>
<section class="card"><h2>Applications</h2>${lots.length ? table(['Investor', 'Reserved', 'Applied, max', 'Times'], [30, 22, 28, 20], lots.map(([k, name, q]) => [name, [n(s[k][0] / q), n(s[k][1] / q), s[k][2].toFixed(2) + 'x']])) + '<p class="k note">Worked out from shares applied for. The real count is lower, because some people bid for more than the minimum.</p>' : `<p class="k note">${s ? 'Not available for this IPO.' : 'Starts when bidding opens.'}</p>`}</section>
<section class="card"><h2>IPO reservation</h2>${sum ? table(['Investor', 'Shares', 'Share of issue'], [34, 33, 33], [...res.map(([k, name]) => [name, [inr(sh[k]), (sh[k] / sum * 100).toFixed(sh[k] / sum < .1 ? 1 : 0) + '%']]), ['Total', [inr(sum), '100%']]]) : '<p class="k note">Not announced yet.</p>'}</section>
<section class="card" style="padding-bottom:10px"><h2>Reviewers</h2>${revs.length ? `<div class="big"><b>${count[0]} of ${revs.length}</b>say${count[0] === 1 && revs.length === 1 ? 's' : ''} apply</div><div class="split" aria-hidden="true">${count.map((c, k) => c ? `<span style="flex:${c};background:${tone[k][0]}"></span>` : '').join('')}</div><div class="k key">${count.map((c, k) => c ? `<span><i style="background:${tone[k][0]}"></i>${c} ${tone[k][1]}</span>` : '').join('')}</div>
<ul class="rev">${revs.map((v) => `<li><span>${esc(v.name)}</span><b style="color:${['var(--g)', 'var(--ink)', 'var(--r)', 'var(--dim)'][v.t]}">${esc(v.view)}</b>${/^https:\/\//.test(v.link || '') ? `<a href="${esc(v.link)}" target="_blank" rel="noopener noreferrer" aria-label="Open the ${esc(v.name)} report">${I.file}</a>` : '<i></i>'}</li>`).join('')}</ul>` : '<p class="k note" style="padding-bottom:12px">No reviews yet.</p>'}</section></main>
${r.phase === 'Closed' ? '' : `<div class="foot"><div>${r.phase === 'Open' ? mark(r) + remind(r) : remind(r, true)}</div></div>`}`;
}

/* Registrars whose form fill.js can fill in */
const AUTO = ['in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', 'www.purvashare.com'];
function allotment(r) {
  if (r.phase !== 'Closed') return '';
  const t = today();
  const [head, text] = r.allot > t ? [`Expected ${day(r.allot)}`, 'The button to check your result appears here that day.']
    : r.out ? ['Allotment is out', 'See if you got shares on the registrar’s official page.']
    : [r.allot === t ? 'Expected today' : `Was due ${day(r.allot)}`, 'It often comes late in the evening. Check the registrar’s official page.'];
  return `<section class="card allot"><h2>Allotment</h2><div class="big"><b>${head}</b></div><p class="k note">${text}</p>${r.allot <= t && r.check ? `<button class="mark good" data-do="look" data-id="${r.id}">Check allotment</button><a class="link" href="#/pans">${people().length ? 'Add or remove PANs' : 'Save PANs to see everyone’s result'}</a>` : ''}</section>`;
}

/* Fills itself: every IPO is listed here from the moment bidding closes until it lists */
function allots() {
  const t = today(), all = data.ipos.filter((r) => kinds[r.type]).map(shape).filter((r) => r.phase === 'Closed');
  const old = (a, b) => b.allot.localeCompare(a.allot) || a.name.localeCompare(b.name);
  const GROUPS = [['Out', all.filter((r) => r.allot <= t && r.out).sort(old)], ['Due, can be out any time', all.filter((r) => r.allot <= t && !r.out).sort(old)], ['Coming up', all.filter((r) => r.allot > t).sort((a, b) => -old(a, b))]];
  return `${title('Allotment', true)}
<main class="in">${picked()}${GROUPS.filter(([, l]) => l.length).map(([name, l]) => `<section class="card"><h2>${name}</h2><ul class="pans">${l.map((r) => `<li><a class="row" href="#/ipo/${r.id}">${logo(r)}<span>${esc(r.name)}<small>${r.type}, ${day(r.allot)}</small></span></a>${r.allot <= t && r.check ? `<button class="see" data-do="look" data-id="${r.id}" aria-label="Check ${esc(r.name)} allotment">Check</button>` : ''}</li>`).join('')}</ul></section>`).join('') || `<p class="none">${kinds.Mainboard || kinds.SME ? 'No allotments right now.' : NONE}</p>`}
<a class="link" href="#/pans">${people().length ? `Saved PANs, ${people().length}` : 'Save PANs for faster checking'}</a></main>`;
}

/* Saved PANs stay in this phone's storage. They leave it only when Check types one into the registrar's own page. */
const people = () => { const v = load('pans'); return Array.isArray(v) ? v : []; };
const hide = (pan) => '••••••' + pan.slice(-4);
let sure = '', note = '';
function pans() {
  const all = people();
  return `${sub('Saved PANs')}
<main class="in"><section class="card"><h2>Add a PAN</h2><form id="add" autocomplete="off" novalidate><label>Name<input name="name" maxlength="40" autocapitalize="words" autocomplete="off"></label><label>PAN<input name="pan" maxlength="10" autocapitalize="characters" autocomplete="off" autocorrect="off" spellcheck="false" placeholder="ABCDE1234F"></label><p class="bad" role="alert">${note}</p><button class="mark good">Save on this phone</button></form></section>
${all.length ? `<section class="card"><h2>${all.length} saved</h2><ul class="pans">${all.map((p) => `<li><span>${esc(p.name)}<small>${hide(p.pan)}</small></span><button data-do="drop" data-id="${p.pan}">${sure === p.pan ? 'Tap again to remove' : 'Remove'}</button></li>`).join('')}</ul></section>` : ''}
<p class="k">Used only to check allotment. PANs are saved only on this phone. A PAN goes to the IPO’s official registrar when you check with it, and nowhere else${phone?.cloud ? ', unless you add them to your Google backup' : ''}. Anyone who can unlock your phone can open them, and they are lost if you clear the app’s data.</p></main>`;
}
function copy(text) {
  const t = document.createElement('textarea');
  t.value = text; t.readOnly = true; t.style.cssText = 'position:fixed;top:0;opacity:0';
  document.body.append(t); t.select();
  let ok = false; try { ok = document.execCommand('copy'); } catch { /* not allowed */ }
  t.remove(); return ok;
}

function draw() {
  if (!data) { app.innerHTML = '<p class="wait">Couldn’t load the IPOs. Check your internet, then open the app again.</p>'; return; }
  const id = location.hash.match(/^#\/ipo\/(\d+)$/)?.[1], r = id && data.ipos.find((x) => x.id === Number(id));
  const side = app.querySelector('.scroll')?.scrollLeft;
  const h = location.hash, at = h === '#/calendar' ? 1 : h === '#/allotment' ? 2 : h === '#/settings' ? 3 : 0;
  const alone = r ? inside(shape(r)) : h === '#/pans' ? pans() : h === '#/backup' && phone?.cloud ? backup() : h === '#/rules' ? rules() : '';
  app.innerHTML = alone || [list, calendar, allots, settings][at]() + `<nav class="dock" aria-label="Main"><div>${[['IPOs', '#/', I.home], ['Calendar', '#/calendar', I.cal], ['Allotment', '#/allotment', I.done], ['Settings', '#/settings', I.gear]].map(([n, to, icon], k) => `<a href="${to}" data-do="go"${k === at ? ' aria-current="page"' : ''}${k === 3 && old ? ' class="dot1" aria-label="Settings, update ready"' : ''}>${icon}${n}</a>`).join('')}</div></nav>`;
  const wide = app.querySelector('.scroll'); // start one day before today, then stay where the person left it
  if (wide) wide.scrollLeft = side ?? wide.querySelector('.today').offsetLeft - 34;
}

async function pull() {
  try {
    const res = await fetch('data.json?t=' + Math.floor(Date.now() / 6e4), { cache: 'no-store' });
    if (!res.ok) throw new Error(res.status);
    data = await res.json(); failed = res.headers.get('x-saved') === '1';
  } catch { failed = true; }
  if (!['#/pans', '#/backup'].includes(location.hash) || !app.querySelector('form')) draw(); // keep what is being typed
}
/* A phone can keep an older copy of the app. The published page names the newest one (app.js?v=…, added by update.yml), so when the app
   is opened or comes back it compares the two and loads itself again, unless something is open, being typed or being sent */
const version = new URL(document.currentScript.src).search;
async function renew() {
  if (!version) return;
  try {
    const now = (await (await fetch('v1.html', { cache: 'no-cache' })).text()).match(/app\.js(\?v=\w+)/)?.[1];
    if (!now || now === version || sessionStorage.getItem('renewed') === now || busy || document.querySelector('dialog[open], #app form')) return;
    sessionStorage.setItem('renewed', now); // once per version, so it can never go round in circles
    location.reload();
  } catch { /* offline */ }
}
const wake = () => { pull(); renew(); };

app.addEventListener('click', (e) => {
  const b = e.target.closest('[data-do]');
  if (!b) return;
  const { do: act, id } = b.dataset;
  if (act === 'tab') { tab = id; open = {}; all = {}; }
  if (act === 'flip') open[id] = b.getAttribute('aria-expanded') !== 'true';
  if (act === 'all') { all[id] = !!b.dataset.to; open = {}; }
  if (act === 'cut') cut = id;
  if (act === 'mark') { applied[id] ? delete applied[id] : applied[id] = today(); save('applied', applied); }
  if (act === 'bell') { bells[id] ? delete bells[id] : bells[id] = 1; if (bells[id] && !remindOn) { remindOn = true; save('remind', { off: false }); } save('bells', bells); }
  if (act === 'go') { // the four main screens replace each other, so Back always leads to the IPO list
    e.preventDefault();
    const to = b.getAttribute('href'), here = location.hash.length < 3;
    if (b.ariaCurrent === 'page') scrollTo({ top: 0, behavior: 'smooth' });
    else if (to === '#/' && listed) history.back();
    else if (here) location.hash = to; else location.replace(to);
    return;
  }
  if (act === 'update') { e.preventDefault(); phone.update(); updating = true; }
  if (act === 'tellall') { e.preventDefault(); const link = location.href.split('#')[0]; phone ? phone.share('IPO Flag', link) : navigator.share({ title: 'IPO Flag', url: link }).catch(() => {}); return; }
  if (act === 'remind') { remindOn = !remindOn; save('remind', { off: !remindOn }); }
  if (act === 'view') { view = id; save('view', { by: id }); }
  if (act === 'theme' || act === 'color') { look[act] = id; save('look', look); paint(); }
  if (act === 'cloud') { cloudTap(id); return; } // cloud.js
  if (act === 'look') { openCheck(id); return; } // check.js
  if (act === 'drop') { if (sure === id) { save('pans', people().filter((p) => p.pan !== id)); sure = ''; } else sure = id; note = ''; }
  if (act === 'back') { deep ? history.back() : location.replace('#/'); return; }
  if (act === 'share') { const r = data.ipos.find((x) => x.id === Number(id)); phone ? phone.share(r.name + ' IPO', location.href) : navigator.share({ title: r.name + ' IPO', url: location.href }).catch(() => {}); return; }
  if (act === 'pick') { choices(); history.pushState({ pick: 1 }, ''); picker.showModal(); return; }
  if (act === 'reset') { kinds = { Mainboard: true, SME: true }; save('kinds', kinds); if (sorted()) { order = 'Rating'; save('order', { by: order }); } draw(); app.querySelector('.pickbtn').focus({ preventScroll: true }); return; }
  if (act === 'reload') { b.classList.add('turn'); wake(); return; }
  draw();
  app.querySelector(`[data-do="${act}"][data-id="${CSS.escape(id)}"]`)?.focus({ preventScroll: true });
});
/* Wide logos are unreadable in a small square, so show only the symbol at their left end */
const marks = {};
function symbol(img) {
  const w = img.naturalWidth, h = img.naturalHeight, src = img.getAttribute('src');
  if (src.startsWith('data:') || w < h * 1.5) return;
  if (!(src in marks)) {
    marks[src] = null;
    const c = document.createElement('canvas'), x = c.getContext('2d', { willReadFrequently: true });
    c.width = w; c.height = h; x.drawImage(img, 0, 0);
    const px = x.getImageData(0, 0, w, h).data;
    const ink = (i, j) => { const k = (j * w + i) * 4; return px[k + 3] > 40 && Math.min(px[k], px[k + 1], px[k + 2]) < 225; };
    const col = (i) => { for (let j = 0; j < h; j++) if (ink(i, j)) return true; return false; };
    let a = 0; while (a < w && !col(a)) a++;
    let b = a, gap = 0; const wide = Math.max(2, h * .04);
    for (let i = a; i < w && gap < wide; i++) if (col(i)) { b = i; gap = 0; } else gap++;
    let t = h, u = 0;
    for (let j = 0; j < h; j++) for (let i = a; i <= b; i++) if (ink(i, j)) { t = Math.min(t, j); u = j; break; }
    const cw = b - a + 1, ch = u - t + 1;
    if (cw > ch * .6 && cw < ch * 1.8 && ch > h * .35) {
      const o = document.createElement('canvas'); o.width = cw; o.height = ch;
      o.getContext('2d').drawImage(img, a, t, cw, ch, 0, 0, cw, ch);
      marks[src] = o.toDataURL();
    }
  }
  if (marks[src]) img.src = marks[src];
}
app.addEventListener('submit', (e) => {
  e.preventDefault();
  if (e.target.dataset.cloud) { cloudForm(e.target); return; }
  const f = e.target.elements, name = f.name.value.trim(), pan = f.pan.value.replace(/\s/g, '').toUpperCase();
  const bad = !name ? 'Enter a name.' : !/^[A-Z]{5}\d{4}[A-Z]$/.test(pan) ? 'A PAN has 5 letters, 4 numbers and 1 letter.' : people().some((p) => p.pan === pan) ? 'This PAN is already saved.' : '';
  if (bad) { app.querySelector('.bad').textContent = bad; return; }
  save('pans', [...people(), { name, pan }]); sure = '';
  note = people().some((p) => p.pan === pan) ? '' : 'Couldn’t save on this phone.';
  draw(); app.querySelector('form input').focus({ preventScroll: true });
});
app.addEventListener('load', (e) => { if (e.target.tagName === 'IMG') symbol(e.target); }, true);
app.addEventListener('error', (e) => { if (e.target.tagName === 'IMG') e.target.remove(); }, true);
let listed = location.hash.length < 3; // the IPO list is behind the current screen
let deep = false; // true when an IPO was opened from the list
addEventListener('scroll', () => { if (location.hash.length < 3) home = scrollY; }, { passive: true });
addEventListener('hashchange', () => { const y = home; deep = location.hash.length > 2; if (!deep) listed = true; sure = note = ''; draw(); scrollTo(0, deep ? 0 : y); });
document.addEventListener('visibilitychange', () => { if (!document.hidden) wake(); });
setInterval(() => { if (!document.hidden) pull(); }, 5 * 6e4);
tell(); paint();
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js');
addEventListener('DOMContentLoaded', wake); // after check.js and cloud.js
