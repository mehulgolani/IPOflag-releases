// node --test server/worker.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker, { Codes, MODELS, tongue, points, facts, stage, tidy } from './worker.js';

const { data, about } = JSON.parse(readFileSync(new URL('../test/ask.json', import.meta.url)));
const KEY = 'a-made-up-code-for-tests', OSWAL = 1942, noon = Date.parse('2026-12-30T06:30:00Z');
globalThis.fetch = async (u) => Response.json(String(u).endsWith('about.json') ? about : data);

/** Stands in for Cloudflare's place to keep things. */
function codes() {
  const kept = new Map(), one = new Codes({ storage: { get: async (k) => structuredClone(kept.get(k)), put: async (k, v) => void kept.set(k, structuredClone(v)) } });
  return { kept, idFromName: (n) => n, get: () => ({ fetch: (u, o) => one.fetch(new Request(u, o)) }) };
}
const free = { limit: async () => ({ success: true }) };
function env(reply = { choices: [{ message: { content: 'Yes.' } }] }, ok = true) {
  const sent = [];
  return { sent, KEY, CODES: codes(), MANY: free, LIMIT: { limit: async () => ({ success: ok }) }, AI: { run: async (m, q) => { sent.push(q); if (reply instanceof Error) throw reply; return reply; } } };
}
const ask = async (body, e = env(), headers = {}) => {
  const r = await worker.fetch(new Request('https://x.example/', { method: 'POST', headers, body: typeof body === 'string' ? body : JSON.stringify({ key: KEY, ...body }) }), e);
  return { status: r.status, cors: r.headers.get('Access-Control-Allow-Origin'), ...(await r.json()) };
};

test('an answer comes from the facts of that IPO', async () => {
  const e = env(), r = await ask({ id: OSWAL, question: ' Is it   growing? ', before: [{ q: 'a1', a: 'b1' }, { q: 'a2', a: 'b2' }, { q: 'a3', a: 'b3' }] }, e);
  assert.equal(r.answer, 'Yes.');
  assert.equal(r.cors, 'https://mehulgolani.github.io');
  const m = e.sent[0].messages;
  assert.deepEqual(m.map((x) => x.role), ['system', 'user', 'assistant', 'user', 'assistant', 'user']);
  assert.equal(m.at(-1).content, 'Is it growing?\n(Write the whole answer in English.)');
  assert.equal(m[1].content, 'a2');
  assert.match(m[0].content, /Oswal Cables/);
  assert.doesNotMatch(m[0].content, /Conceptia/);
});

test('the facts are complete and make sense for every IPO', () => {
  for (const x of data.ipos) {
    const f = facts(x, about[x.id], noon);
    assert.doesNotMatch(f, /undefined|null|NaN|Infinity|\[object/, x.name);
    assert.ok(facts(x, undefined, noon).length > 100);
  }
  const f = facts(data.ipos.find((x) => x.id === OSWAL), about[OSWAL], noon);
  assert.match(f, /Year to March 2026: income ₹626.47 crore \(down 2% on the year before\), profit after tax ₹28.93 crore \(down 3%/);
  assert.match(f, /from April 2026 to 30 Sept? 2026, not a full year: income ₹657.11 crore/);
  assert.match(f, /Smallest retail bid: 141 shares, ₹14,946/);
  assert.match(f, /The lower one is 0.7% of the price/);
});

test('where an IPO stands, in India time', () => {
  const x = { open: '2026-12-28', close: '2026-12-30', list: '2027-01-04' }, at = (t) => stage(x, Date.parse(t));
  assert.equal(at('2026-12-27T18:00:00Z'), 'Bidding has not started yet.');
  assert.equal(at('2026-12-27T19:00:00Z'), 'Bidding is open.');
  assert.equal(at('2026-12-30T11:29:00Z'), 'Bidding is open and closes today at 5 pm.');
  assert.match(at('2026-12-30T11:31:00Z'), /over/);
  assert.equal(at('2027-01-04T05:00:00Z'), 'It lists today.');
});

test('used up, too fast, and broken are told apart', async () => {
  const q = { id: OSWAL, question: 'Is it good?' };
  assert.equal((await ask(q, env(new Error('4006: you have used up your daily free allocation of 10,000 neurons')))).full, true);
  assert.equal((await ask(q, env(undefined, false))).slow, true);
  const r = await ask(q, env(new Error('boom')));
  assert.equal(r.status, 502);
  assert.equal(r.error, 'Not now');
  assert.equal((await ask(q, env({ choices: [{ message: { content: null } }] }))).status, 502);
});

test('a PAN, other sites and nonsense never reach the AI', async () => {
  const e = env();
  for (const [body, headers, status] of [
    [{ id: OSWAL, question: 'ABCDE1234F got shares?' }, {}, 400],
    [{ id: OSWAL, question: 'and now?', before: [{ q: 'fghij5678k', a: 'x' }] }, {}, 400],
    [{ id: OSWAL, question: 'Is it good?' }, { Origin: 'https://other.example' }, 403],
    [{ id: 1, question: 'Is it good?' }, {}, 404],
    [{ id: '1942', question: 'Is it good?' }, {}, 400],
    [{ id: OSWAL, question: 5 }, {}, 400],
    ['nothing', {}, 400],
    ['x'.repeat(9000), {}, 413],
  ]) assert.equal((await ask(body, e, headers)).status, status);
  assert.equal(e.sent.length, 0);
  assert.equal((await worker.fetch(new Request('https://x.example/'), e)).status, 405);
});

test('the answer is plain text', () => {
  assert.equal(tidy('<think>hm</think>## Yes\n\n\n\n**Bold** and `x`\n- one\n* two'), 'Yes\n\nBold and x\n• one\n• two');
});

test('the second model answers when the first one is gone', async () => {
  const models = [];
  const e = { KEY, CODES: codes(), MANY: free, LIMIT: free, AI: { run: async (m) => { models.push(m); if (models.length === 1) throw new Error('5028: Model has been deprecated'); return { response: 'From the second.' }; } } };
  assert.equal((await ask({ id: OSWAL, question: 'Is it good?' }, e)).answer, 'From the second.');
  assert.deepEqual(models, MODELS);
});

test('a loss, and who gets the money, are said in words', () => {
  const of = (name) => { const x = data.ipos.find((i) => i.name.startsWith(name)); return facts(x, about[x.id], noon); };
  assert.match(of('Sagar'), /Year to March 2024: .*profit after tax a LOSS of ₹6.26 crore/);
  assert.match(of('Transline'), /sold by present owners, so they get all the money and the company gets none: ₹429.07 crore/);
  assert.match(of('Oswal'), /New shares, money for the company: ₹300 crore. Shares sold by present owners, money for them: ₹135 crore/);
  assert.match(facts({ ...data.ipos[1], listed: 100, now: 111.3, out: true }, undefined, noon), /at ₹100, 5.7% below the IPO price. Last price known: ₹111.3, 5.0% above[\s\S]*/);
  assert.match(of('Shriram'), /Risks: not read/);
});

test('what is for and against an IPO is worked out, not left to the AI', () => {
  const of = (name) => { const x = data.ipos.find((i) => i.name.startsWith(name)); return points(x, about[x.id]); };
  const [good, bad] = of('Oswal');
  assert.deepEqual(good, ['it is subscribed 6.09 times', 'the company says this is a strength: Comprehensive Product Portfolio']);
  assert.deepEqual(bad.slice(0, 2), ['profit fell 3% to ₹28.93 crore in the year to March 2026', 'the GMP is only 0.7% of the price']);
  assert.match(bad[2], /over 57% of our operating revenue/);
  assert.match(of('Conceptia')[0][0], /profit rose 237% to ₹6.03 crore/);
  assert.match(of('Conceptia')[0][1], /GMP is 56% of the price/);
  assert.ok(of('Transline')[1].includes('all the money goes to owners who sell, none to the company'));
  assert.deepEqual(points({ price: 100 }, undefined), [[], []]);
  assert.match(points({ price: 100, gmp: -3, sub: { rows: { total: [1, 1, 0.4] } } }, { years: [[2026, 5, -2]] })[1].join(), /loss of ₹2 crore.*no GMP.*only 0.4 times/);
});

test('the language of the question', () => {
  const of = { 'Should I apply?': 'English', 'kya mujhe apply karna chahiye?': 'Hindi written in English letters', 'क्या कंपनी मुनाफे में है?': 'Hindi, in Devanagari script', 'આ કંપની શું કરે છે?': 'Gujarati, in Gujarati script', '123?': 'English' };
  for (const [q, name] of Object.entries(of)) assert.equal(tongue(q), name);
});

test('only the owner gets an answer, and nobody when no code is set', async () => {
  const q = { id: OSWAL, question: 'Is it good?' };
  for (const [key, set] of [[undefined, KEY], ['', KEY], ['wrong', KEY], [KEY + 'x', KEY], [7, KEY], [undefined, undefined], ['', ''], ['short', 'short']]) {
    const e = { ...env(), KEY: set }, r = await ask({ ...q, key }, e);
    assert.equal(r.status, 403);
    assert.equal(r.answer, undefined);
    assert.equal(e.sent.length, 0);
  }
  assert.equal((await ask(q)).answer, 'Yes.');
  const { open, owner } = await ask({ open: true });
  assert.deepEqual([open, owner], [true, true]);
  assert.equal((await ask({ open: true, key: 'wrong' })).status, 403);
  assert.equal((await ask({ open: true, key: 'wrong' }, env(undefined, false))).slow, true); // no guessing
});

test('the owner makes codes for others, and switches them off again', async () => {
  const e = env(), q = { id: OSWAL, question: 'Is it good?' }, one = await ask({ admin: 'add', name: '  Asha   Mehta ' }, e);
  assert.match(one.code, /^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$/);
  assert.equal(one.codes[0].name, 'Asha Mehta');
  assert.doesNotMatch(JSON.stringify([...e.CODES.kept]), new RegExp(one.code + '|' + one.code.replaceAll('-', ''))); // only its print is kept
  assert.equal(JSON.stringify(one.codes).includes('print'), false);
  // It works, however it is typed, but only for questions
  const typed = one.code.toUpperCase().replaceAll('-', ' ');
  assert.deepEqual([(await ask({ key: typed, open: true }, e)).open, (await ask({ key: typed, open: true }, e)).owner], [true, false]);
  assert.equal((await ask({ ...q, key: typed }, e)).answer, 'Yes.');
  assert.equal((await ask({ ...q, key: one.code }, e)).answer, 'Yes.');
  for (const a of ['list', 'add', 'switch', 'drop', 'x']) assert.equal((await ask({ key: one.code, admin: a, name: 'x', id: one.codes[0].id }, e)).status, 403, a);
  const two = await ask({ admin: 'add', name: 'Ravi' }, e), [asha, ravi] = two.codes;
  assert.deepEqual([asha.today, asha.total, ravi.today, ravi.total, ravi.last], [2, 2, 0, 0, null]);
  assert.match(asha.last, /^\d{4}-\d\d-\d\d$/);
  assert.notEqual(two.code, one.code);
  assert.equal((await ask({ admin: 'switch', id: asha.id, on: false }, e)).codes[0].on, false);
  assert.equal((await ask({ ...q, key: one.code }, e)).status, 403);
  assert.equal((await ask({ ...q, key: two.code }, e)).answer, 'Yes.');
  await ask({ admin: 'switch', id: asha.id, on: true }, e);
  assert.equal((await ask({ ...q, key: one.code }, e)).answer, 'Yes.');
  assert.deepEqual((await ask({ admin: 'drop', id: asha.id }, e)).codes.map((c) => c.name), ['Ravi']);
  assert.equal((await ask({ ...q, key: one.code }, e)).status, 403);
  assert.equal((await ask({ admin: 'add', name: ' ' }, e)).error, 'No name');
  assert.equal((await ask({ admin: 'list' }, { ...e, KEY: undefined })).status, 403);
  assert.equal((await ask({ ...q, key: two.code }, { ...e, KEY: undefined })).answer, 'Yes.'); // codes need no KEY
});

test('the owner comes in with Google, from our app only', async () => {
  const OWNER = 'b52f556884281f7f1400e3c1c68a247150c6b6563258910a8497dc38a2114bd7', // of owner@example.com
     e = { ...env(), KEY: undefined, OWNER }, was = globalThis.fetch, q = { key: undefined, id: OSWAL, question: 'Is it good?' };
  const good = { email: 'Owner@example.com', email_verified: 'true', expires_in: '3000', aud: '1234-app.apps.googleusercontent.com' };
  let asked = 0;
  const passes = { mine: good, other: { ...good, email: 'other@example.com' }, unsure: { ...good, email_verified: 'false' }, old: { ...good, expires_in: '0' }, elsewhere: { ...good, aud: '999-x.apps.googleusercontent.com' }, second: { ...good, aud: '1234-web.apps.googleusercontent.com' } };
  globalThis.fetch = async (u, o) => {
    if (!String(u).includes('tokeninfo')) return was(u, o);
    asked++;
    const p = passes[o.body.get('access_token').replaceAll('.', '')];
    return p ? Response.json(p) : Response.json({ error: 'invalid_token' }, { status: 400 });
  };
  const pass = (n) => n + '.'.repeat(30);
  try {
    for (const n of ['other', 'unsure', 'old', 'nonsense']) assert.equal((await ask({ ...q, pass: pass(n) }, e)).status, 403, n);
    assert.equal((await ask({ ...q, pass: 'short' }, e)).status, 403);
    assert.equal((await ask({ ...q, pass: pass('mine') }, e)).answer, 'Yes.');
    assert.deepEqual((await ask({ key: undefined, pass: pass('mine'), open: true }, e)).owner, true);
    const before = asked, made = await ask({ key: undefined, pass: pass('mine'), admin: 'add', name: 'Asha' }, e);
    assert.equal(asked, before); // Google is not asked again each time
    assert.equal((await ask({ ...q, key: made.code }, e)).answer, 'Yes.');
    assert.equal((await ask({ key: undefined, pass: pass('elsewhere'), admin: 'list' }, e)).status, 403);
    assert.equal((await ask({ key: undefined, pass: pass('second'), admin: 'list' }, e)).codes.length, 1);
    assert.equal((await ask({ key: undefined, pass: pass('mine'), admin: 'list' }, { ...e, OWNER: undefined })).status, 403);
    assert.equal((await ask({ key: undefined, pass: pass('mine'), admin: 'list' }, { ...e, OWNER: 'owner@example.com' })).status, 403);
    assert.equal((await ask({ key: undefined, pass: pass('mine'), admin: 'list' }, { ...e, MANY: { limit: async () => ({ success: false }) } })).slow, true);
  } finally {
    globalThis.fetch = was;
  }
});
