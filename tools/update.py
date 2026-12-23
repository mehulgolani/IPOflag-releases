#!/usr/bin/env python3
"""Collects live IPO figures and writes site/data.json. Standard library only."""
import html, json, os, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'site')
IG = 'https://www.investorgain.com'
CG = 'https://www.chittorgarh.com'
AL = 'https://www.alphave.in/ipo'
UA = 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36'
IST = timezone(timedelta(hours=5, minutes=30))


def get(url, binary=False, tries=3, post=None):
    for turn in range(tries):
        try:
            head = {'User-Agent': UA}
            if post is not None:
                head['Content-Type'] = 'application/json; charset=utf-8'
            req = urllib.request.Request(url, headers=head, data=post)
            with urllib.request.urlopen(req, timeout=40) as r:
                body = r.read()
            return body if binary else body.decode('utf-8', 'ignore')
        except Exception as e:
            if turn == tries - 1:
                raise RuntimeError(f'{url}: {e}')
            time.sleep(3 * (turn + 1))


def payload(page):
    """The page ships its data as JSON strings; join them back together."""
    bits = re.findall(r'self\.__next_f\.push\(\[1,("(?:[^"\\]|\\.)*")\]\)', page)
    return ''.join(json.loads(b) for b in bits)


def pick(text, key):
    m = re.search(r'"' + key + r'":\s*(?=\[)', text)
    return json.JSONDecoder().raw_decode(text[m.end():])[0] if m else []


def num(v):
    try:
        return float(re.sub(r'[^\d.\-]', '', str(v)))
    except ValueError:
        return None


def whole(v):
    n = num(v)
    return int(n) if n else 0


def plain(v):
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', str(v or '')))).strip()


def iso(text):
    """'23rd Dec 2026 16:11' -> '2026-12-23T16:11'"""
    t = re.sub(r'(\d)(st|nd|rd|th)\b', r'\1', plain(text))
    for f in ('%d %b %Y %H:%M', '%d %b %Y', '%d-%b-%Y %H:%M'):
        try:
            return datetime.strptime(t, f).isoformat(timespec='minutes')
        except ValueError:
            pass
    return None


def reviews():
    """Broker views for every recent IPO, keyed by Chittorgarh's IPO number."""
    out = {}
    page = get(CG + '/report/ipo-review-and-rating-india/73/all/')
    for row in re.findall(r'(?s)<tr\b.*?</tr>', page):
        ipo = re.search(r'/ipo-recommendation/[^/"]+/(\d+)/', row)
        if not ipo:
            continue
        seen = []
        for item in re.findall(r'(?s)<li\b.*?</li>', row):
            view = re.search(r'(?s)<b>(.*?)</b>', item)
            link = re.search(r'''href=['"](https://[^'"]+)''', item)
            name = re.sub(r'\s*-\s*$', '', plain(re.sub(r'(?s)<b>.*?</b>', '', item)))
            if name and view:
                seen.append({'name': name, 'view': plain(view[1]), 'link': link[1] if link else None})
        out[ipo[1]] = seen
    return out


def second():
    """GMP from Alphave: a list of (open, close, top price, name, gmp, time)."""
    text, out = payload(get(AL)), []
    for m in re.finditer(r'\{"slug":', text):
        try:
            x = json.JSONDecoder().raw_decode(text, m.start())[0]
        except ValueError:
            continue
        if x.get('openDate') and x.get('gmp') is not None:
            seen = x.get('gmpAsOf')
            seen = datetime.fromisoformat(seen).astimezone(IST).strftime('%Y-%m-%dT%H:%M') if seen else None
            out.append((x['openDate'], x.get('closeDate'), num(x.get('priceHigh')), plain(x.get('name')), num(x['gmp']), seen))
    if not out:
        raise RuntimeError('no GMP found on Alphave')
    return out


def letters(name):
    return re.sub(r'[^a-z0-9]', '', name.lower())


def match(x, others):
    """Same bidding dates and top price, and a name that starts the same way."""
    for o, c, price, name, gmp, seen in others:
        if (o, c, price) == (x['open'], x['close'], x['price']) and letters(name)[:4] == letters(x['name'])[:4]:
            return gmp, seen
    return None, None


def logo(ipo_id, name):
    if not name or not re.fullmatch(r'[\w.\- ]+\.(png|jpe?g|webp|gif)', name, re.I):
        return None
    ext = name.rsplit('.', 1)[1].lower()
    path = f'logos/{ipo_id}.{ext}'
    full = os.path.join(ROOT, path)
    if not os.path.exists(full):
        try:
            body = get('https://www.chittorgarh.net/images/ipo/' + quote(name), binary=True, tries=1)
        except RuntimeError:
            return None
        if not body.startswith((b'\x89PNG', b'\xff\xd8', b'RIFF', b'GIF8')):
            return None
        with open(full, 'wb') as f:
            f.write(body)
    return path


# People type their PAN on these pages, so only the registrars' own sites are ever linked.
REGISTRARS = ('in.mpms.mufg.com', 'ipostatus.kfintech.com', 'ipo.bigshareonline.com', 'ipo.cameoindia.com',
              'www.skylinerta.com', 'www.purvashare.com', 'maashitla.com', 'www.integratedregistry.in')
DESK = {1: 'https://in.mpms.mufg.com/Initial_Offer/public-issues.html', 2: 'https://ipostatus.kfintech.com/',
        3: 'https://ipo.bigshareonline.com/IPO_Status.html'}


def desk(d, text):
    links = [str(d.get('ipo_allotment_url') or '')] + re.findall(r'https://[^"\\<>\s]+', text)
    links = [x for x in links if x.startswith('https://') and x.split('/')[2] in REGISTRARS]
    return links[0] if links else DESK.get(whole(d.get('registrar_id')))


def options(page):
    """The companies in the list of a registrar's form"""
    return [plain(x) for x in re.findall(r'(?is)<option[^>]*value="[^"]+"[^>]*>(.*?)(?=</?option|</select)', page)]


def mufg():
    said = json.loads(get('https://in.mpms.mufg.com/Initial_Offer/IPO.aspx/GetDetails', post=b'{}'))['d']
    return re.findall(r'<companyname>(.*?)</companyname>', said)


def kfin():
    top = 'https://ipostatus.kfintech.com/'
    code = get(top + re.search(r'src="\./(static/js/main[^"]+)"', get(top))[1])
    return re.findall(r'"clientId":"[^"]*","name":"([^"]*)"', code)


LISTS = {
    'in.mpms.mufg.com': mufg,
    'ipostatus.kfintech.com': kfin,
    'ipo.bigshareonline.com': lambda: options(get(DESK[3])),
    'www.skylinerta.com': lambda: options(get('https://www.skylinerta.com/ipo.php')),
    'www.purvashare.com': lambda: options(get('https://www.purvashare.com/investor-service/ipo-query')),
}


def announced(hosts):
    """A registrar adds an IPO to its list when the allotment is out, hours before the IPO websites say so.
    Every registrar with its list, or without one when it can't be read right now."""
    def ask(host):
        try:
            names = LISTS[host]()
            if not names:
                raise RuntimeError('an empty list')
            return [words(n) for n in names if not re.search(r'\b(ncds?|rights?|buy ?back|bonds?)\b', n, re.I)]
        except Exception as e:
            print('registrar', host, e)
    hosts = [h for h in LISTS if h in hosts]
    with ThreadPoolExecutor(5) as pool:
        return dict(zip(hosts, pool.map(ask, hosts)))


def words(name):
    """The same as in site/fill.js"""
    name = re.sub(r'\b(limited|ltd|ipo|sme|the|private|pvt)\b', ' ', name.lower().replace('&', ' and '))
    return re.sub(r'[^a-z0-9]+', ' ', name).strip()


def listed(name, names):
    want = words(name)
    return any(w == want or w.startswith(want + ' ') or (len(w) > 5 and want.startswith(w + ' ')) for w in names)


def settle(x, lists, before, now):
    """Whether the allotment of this IPO is out, and since when. The registrar's own list counts most: the result can be checked
    from then on."""
    today = now.date().isoformat()
    names = lists.get((x['check'] or '//').split('/')[2])
    if x['close'] >= today:
        x['out'] = False
    elif names is not None:
        x['out'] = listed(x['name'], names)
    elif before and before.get('out'):
        x['out'] = True
    if x['out'] and x['allot'] > today:
        x['allot'] = today  # earlier than planned
    if not x['out']:
        x['outAt'] = None
    elif before and before.get('outAt'):
        x['outAt'] = before['outAt']
    elif before and 'outAt' in before:
        x['outAt'] = now.isoformat(timespec='minutes')
    else:
        x['outAt'] = x['allot']  # out before anybody noted the time, so only the day is known


def one(row, seen):
    text = payload(get(IG + row['~urlrewrite_folder_name'].replace('/gmp/', '/ipo/', 1)))
    d = pick(text, 'ipoData')[0]
    if int(d['id']) != int(row['~id']):
        raise RuntimeError('wrong IPO returned')
    g = next(iter(pick(text, 'gmpData')), None)
    days = pick(text, 'ipoBiddingData')
    lot = whole(row['Lot'])
    price = num(d.get('issue_price_upper')) or num(row['Price (₹)'])
    qty = whole(re.split(r'shares', str(d.get('min_order_qty') or ''))[0]) or whole(d.get('minimum_order_quantity')) or lot
    # Since July 2025 an SME bid is at least two lots.
    if row['~IPO_Category'] == 'SME' and qty <= lot:
        qty = lot * 2
    hni = whole(re.split(r'shares', str(d.get('min_hni_qty') or ''))[0])
    big = whole(re.split(r'shares', str(d.get('min_bhni_qty') or ''))[0])
    sub = None
    if days:
        b = max(days, key=lambda x: iso(x['bid_date']) or '')
        sub = {'at': iso(b['bid_date']), 'rows': {}}
        for key, off, bid, x in (
                ('qib', 'qib_offered', 'qib_shares_bid_for', 'qib'),
                ('hni', 'nii_offered', 'nii_shares_bid_for', 'nii'),
                ('big', 'nii_offered_big', 'nii_shares_bid_for_big', 'nii_big'),
                ('small', 'nii_offered_small', 'nii_shares_bid_for_small', 'nii_small'),
                ('retail', 'rii_offered', 'rii_shares_bid_for', 'rii'),
                ('staff', 'emp_offered', 'emp_shares_bid_for', 'emp'),
                ('holders', 'shareholder_offered', 'shareholder_shares_bid', 'shareholder'),
                ('total', 'total_offered', 'total_shares_bid_for', 'total')):
            if whole(b.get(off)):
                sub['rows'][key] = [whole(b.get(off)), whole(b.get(bid)), num(b.get(x)) or 0]
    share = {k: whole(d.get('shares_offered_' + f)) for k, f in (
        ('anchor', 'anchor_investor'), ('qib', 'qib_ex_anchor'), ('hni', 'nii'), ('big', 'big_nii'),
        ('small', 'small_nii'), ('retail', 'rii'), ('staff', 'emp'), ('holders', 'shareholders'),
        ('maker', 'market_maker'), ('other', 'others'), ('total', 'total'))}
    return {
        'id': int(row['~id']), 'name': plain(row['~ipo_name']),
        'type': 'SME' if row['~IPO_Category'] == 'SME' else 'Mainboard',
        'open': row['~Srt_Open'], 'close': row['~Srt_Close'],
        'allot': row['~Srt_BoA_Dt'], 'list': row['~Str_Listing'],
        'low': num(d.get('issue_price_lower')) or price, 'price': price, 'qty': qty,
        'hni': hni, 'big': big, 'size': round((num(d.get('issue_size_in_amt')) or 0) / 1e7, 2) or num(plain(row['IPO Size'])),
        'gmp': num(g['gmp']) if g and g.get('gmp') not in (None, '') else None,
        'gmpAt': iso(g.get('last_updated')) if g else None,
        'check': desk(d, text), 'out': str(d.get('boa_finalized')) == '1' or bool(d.get('ipo_allotment_url')),
        'sub': sub, 'share': share, 'reviews': seen.get(str(d.get('cor_id')), []),
        'logo': logo(int(row['~id']), d.get('logo_url')),
    }


def main():
    now = datetime.now(IST)
    today = now.date().isoformat()
    rows = pick(payload(get(IG + '/report/ipo-gmp-live/331/')), 'reportTableData')
    if not rows:
        sys.exit('The IPO list came back empty, keeping the earlier figures.')
    dated = [r for r in rows if r.get('~Srt_Open') and r.get('~Srt_Close') and r.get('~Str_Listing')]
    live = [r for r in dated if r['~Str_Listing'] >= today]
    path = os.path.join(ROOT, 'data.json')
    old = {}
    if os.path.exists(path):
        with open(path, encoding='utf-8') as f:
            old = {x['id']: x for x in json.load(f)['ipos']}
    try:
        seen = reviews()
    except Exception as e:
        print('reviews:', e)
        seen = None
    try:
        others = second()
    except Exception as e:
        print('second GMP:', e)
        others = None
    out, failed = [], 0

    def work(r):
        try:
            return one(r, seen or {})
        except Exception as e:
            print('failed', r.get('~ipo_name'), e)

    with ThreadPoolExecutor(3) as pool:
        for r, x in zip(live, pool.map(work, live)):
            before = old.get(int(r['~id']))
            if x:
                if seen is None and before:
                    x['reviews'] = before['reviews']
                x['gmp2'], x['gmp2At'] = match(x, others or [])
                # Alphave can't be reached: its last figure still counts for a day
                if others is None and before and (before.get('gmp2At') or '') > (now - timedelta(days=1)).strftime('%Y-%m-%dT%H:%M'):
                    x['gmp2'], x['gmp2At'] = before['gmp2'], before['gmp2At']
                out.append(x)
            else:
                failed += 1
                if before:
                    out.append(before)
    if live and failed > len(live) / 2:
        sys.exit('Most IPOs failed, keeping the earlier figures.')
    lists = announced({x['check'].split('/')[2] for x in out if x['check'] and x['close'] < today})
    for x in out:
        settle(x, lists, old.get(x['id']), now)
    keep = {os.path.basename(x['logo']) for x in out if x['logo']}
    for f in os.listdir(os.path.join(ROOT, 'logos')):
        if f not in keep and not f.startswith('.'):
            os.remove(os.path.join(ROOT, 'logos', f))
    with open(path, 'w', encoding='utf-8') as f:
        json.dump({'at': now.isoformat(timespec='minutes'), 'ipos': out}, f, ensure_ascii=False, indent=1)
    print(len(out), 'IPOs,', failed, 'failed,', sum(x.get('gmp2') is not None for x in out), 'with a second GMP')


if __name__ == '__main__':
    main()
