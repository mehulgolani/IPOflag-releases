// node --test server/worker.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import worker, { facts, stage, tidy } from './worker.js';

const { data, about } = JSON.parse(readFileSync(new URL('../test/ask.json', import.meta.url)));
const OSWAL = 1942, noon = Date.parse('2026-12-30T06:30:00Z');
globalThis.fetch = async (u) => Response.json(String(u).endsWith('about.json') ? about : data);

function env(reply = { choices: [{ message: { content: 'Yes.' } }] }, ok = true) {
  const sent = [];
  return { sent, LIMIT: { limit: async () => ({ success: ok }) }, AI: { run: async (m, q) => { sent.push(q); if (reply instanceof Error) throw reply; return reply; } } };
}
const ask = async (body, e = env(), headers = {}) => {
  const r = await worker.fetch(new Request('https://x.example/', { method: 'POST', headers, body: typeof body === 'string' ? body : JSON.stringify(body) }), e);
  return { status: r.status, cors: r.headers.get('Access-Control-Allow-Origin'), ...(await r.json()) };
};

test('an answer comes from the facts of that IPO', async () => {
  const e = env(), r = await ask({ id: OSWAL, question: ' Is it   growing? ', before: [{ q: 'a1', a: 'b1' }, { q: 'a2', a: 'b2' }, { q: 'a3', a: 'b3' }] }, e);
  assert.equal(r.answer, 'Yes.');
  assert.equal(r.cors, 'https://mehulgolani.github.io');
  const m = e.sent[0].messages;
  assert.deepEqual(m.map((x) => x.role), ['system', 'user', 'assistant', 'user', 'assistant', 'user']);
  assert.equal(m.at(-1).content, 'Is it growing?');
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
