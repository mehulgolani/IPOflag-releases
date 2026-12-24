#!/usr/bin/env python3
"""Fills in how often each category of an older IPO was subscribed, from IPO Master. update.py knows these figures only of IPOs that
were open since December 2026, or still on Chittorgarh. Run by hand; what is found stays in listed.json.

    python3 tools/older.py            reads the pages and fills listed.json
"""
import html, json, os, re, sys, time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

import update as u

SITE = 'https://ipomaster.net'
KEYS = {'QIB': 'qib', 'NII': 'hni', '└ bNII above ₹10 lakh': 'big', '└ sNII ₹2–10 lakh': 'small', 'Retail': 'retail', 'Employees': 'staff', 'Shareholders': 'holders', 'Total': 'total'}
OTHER = {'NSE': 'national-stock-exchange-of-india-ipo', 'Zetwerk': 'zetwerk-manufacturing-business-ipo', 'IC Electricals': 'ic-electricals-co-ipo'}  # other names there
KEPT = os.path.join(os.environ.get('TMPDIR', '/tmp'), 'ipoflag-older.json')  # pages already read, so that a second run is quick


def key(name):
    return re.sub(r'[^a-z0-9]', '', re.sub(r'\b(limited|ltd|ipo|india|the|and|sme)\b', ' ', re.sub(r"[^a-z0-9.']+", ' ', name.lower().replace('-', ' '))))


def table(page):
    """The categories with [offered, bid for, times]."""
    for t in re.findall(r'(?s)<table.*?</table>', page):
        rows = [[re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', c))).strip() for c in re.findall(r'(?s)<t[hd][^>]*>(.*?)</t[hd]>', r)] for r in re.findall(r'(?s)<tr.*?</tr>', t)]
        if rows and rows[0][:3] == ['Category', 'Shares offered', 'Shares bid']:
            return {KEYS[r[0]]: [u.whole(r[1]), u.whole(r[2]), u.num(r[-1]) or 0] for r in rows[1:] if r[0] in KEYS and u.whole(r[1])}
    return {}


def final(rows, x):
    """Some pages were last read before bidding closed, or are of another IPO with a similar name. Only those that saw all of it count:
    the shares bid for are ours, with or without those of the market maker. The exchanges strike out a few bids afterwards."""
    if 'retail' not in rows or 'total' not in rows:
        return False
    ours, bid = x['sub']['rows']['total'][1], rows['total'][1]
    return any(.98 <= n / ours <= 1.05 for n in (bid, bid - (x['share'].get('maker') or 0)))


def main():
    old, past = u.files()
    at = json.load(open(os.path.join(u.ROOT, 'data.json'), encoding='utf-8'))['at']
    todo = [x for x in past.values() if x['sub'] and 'retail' not in x['sub']['rows'] and x['share'].get('retail') and x['sub']['rows'].get('total', [0, 0])[1]]
    seen = json.load(open(KEPT)) if os.path.exists(KEPT) else {}
    pages = {key(s): s for s in re.findall(re.escape(SITE) + r'/ipo/([^/<]*)/subscription', u.get(SITE + '/sitemap.xml'))}
    end = time.time() + 75

    def work(x):
        k = key(x['name'])
        s = pages.get(k) or OTHER.get(x['name']) or next((p for n, p in sorted(pages.items()) if len(k) > 6 and n.startswith(k[:9])), None)
        if s and s not in seen and time.time() < end:
            try:
                seen[s] = table(u.get(f'{SITE}/ipo/{s}/subscription', tries=2))
            except Exception as e:
                print(x['name'], e)
        return x, s, seen.get(s)

    with ThreadPoolExecutor(3) as pool:
        found = list(pool.map(work, todo))
    json.dump(seen, open(KEPT, 'w'))
    left = [x['name'] for x, s, r in found if s and r is None]
    if left:
        sys.exit(f'{len(left)} pages still to read, run it again')
    good = 0
    for x, s, rows in found:
        ours = x['sub']['rows']['total']
        if not s or not rows:
            print('no page' if not s else 'no table', '|', x['name'])
        elif not final(rows, x):
            print('not final |', x['name'], rows.get('total'), ours)
        else:
            good += 1
            x['sub']['rows'] = {**rows, 'total': ours}
    u.save(list(old.values()), sorted(past.values(), key=lambda x: (x['list'], x['id']), reverse=True), datetime.fromisoformat(at))
    print(good, 'filled,', sum('retail' in x['sub']['rows'] for x in past.values() if x['sub']), 'of', len(past))


if __name__ == '__main__':
    main()
