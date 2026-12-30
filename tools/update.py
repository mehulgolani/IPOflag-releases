#!/usr/bin/env python3
"""Collects live IPO figures. Standard library only.

site/data.json has the IPOs that are open, coming, closed or listed today, and the current price of older ones.
site/about.json has what the companies say about themselves, see about.py.
site/listed.json has the older ones, listed in the last six months. It changes only when one is added or leaves, so phones
fetch it about once a day. "past" in data.json names its version.

update.py --past also reads all of the last six months again. That is only needed once, or after a long break."""
import hashlib, html, json, os, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from urllib.parse import quote

import about

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'site')
IG = 'https://www.investorgain.com'
CG = 'https://www.chittorgarh.com'
AL = 'https://www.alphave.in/ipo'
PRICES = 'https://www.alphave.in/backend/api/snapshot'
AI = 'https://ipo-flag-ask.ipoflag.workers.dev'  # the server that answers typed questions, for the owner and those with a code. Without one, nobody has them
OWNER = '967e13a13ba1570a609b06fb65d1d354a036f09bb6c5f68f3e2d92695887950a'  # the print of the owner's Google address, see Cloud.java
KEPT = 183  # days that an IPO stays after its listing
UA = 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36'
IST = timezone(timedelta(hours=5, minutes=30))


def get(url, binary=False, tries=3, post=None):
    for turn in range(tries):
        try:
            head = {'User-Agent': UA}
            if post is not None:
                head['Content-Type'] = 'application/json; charset=utf-8' if post.startswith(b'{') else 'application/x-www-form-urlencoded'
            req = urllib.request.Request(url, headers=head, data=post)
            with urllib.request.urlopen(req, timeout=40) as r:
                body = r.read()
            return body if binary else body.decode('utf-8', 'ignore')
        except Exception as e:
            if turn == tries - 1 or getattr(e, 'code', 0) in (401, 403, 404, 410):  # asking again won't change these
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
    """GMP from Alphave: a list of (open, close, top price, name, gmp, time, symbol)."""
    text, out = payload(get(AL)), []
    for m in re.finditer(r'\{"slug":', text):
        try:
            x = json.JSONDecoder().raw_decode(text, m.start())[0]
        except ValueError:
            continue
        if x.get('openDate') and (x.get('gmp') is not None or x.get('symbol')):
            seen = x.get('gmpAsOf')
            seen = datetime.fromisoformat(seen).astimezone(IST).strftime('%Y-%m-%dT%H:%M') if seen else None
            out.append((x['openDate'], x.get('closeDate'), num(x.get('priceHigh')), plain(x.get('name')), num(x.get('gmp')), seen, x.get('symbol')))
    if not any(x[4] is not None for x in out):
        raise RuntimeError('no GMP found on Alphave')
    return out


def letters(name):
    return re.sub(r'[^a-z0-9]', '', name.lower())


def match(x, others):
    """Same bidding dates and top price, and a name that starts the same way."""
    for o, c, price, name, gmp, seen, symbol in others:
        if (o, c, price) == (x['open'], x['close'], x['price']) and letters(name)[:4] == letters(x['name'])[:4]:
            return gmp, seen, symbol
    return None, None, None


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
    """The companies in the list of a registrar's form. Bigshare hides old ones in a comment: nobody can choose those."""
    page = re.sub(r'(?s)<!--.*?-->', '', page)
    return [plain(x) for x in re.findall(r'(?is)<option[^>]*value="[^"]+"[^>]*>(.*?)(?=</?option|</select)', page)]


def mufg():
    said = json.loads(get('https://in.mpms.mufg.com/Initial_Offer/IPO.aspx/GetDetails', post=b'{}'))['d']
    return re.findall(r'<companyname>(.*?)</companyname>', said)


def kfin():
    top = 'https://ipostatus.kfintech.com/'
    code = get(top + re.search(r'src="\./(static/js/main[^"]+)"', get(top))[1])
    names = re.findall(r'"clientId":"[^"]*","name":"([^"]*)"', code)
    if not names:
        raise RuntimeError(f'no names in {len(code)} letters, {code.count("clientId")} times clientId, starts with {code[:80]!r}')
    return names


def bigshare():
    """Its other two servers have the same list."""
    for n in ('', '1', '2'):
        try:
            names = options(get(DESK[3].replace('//ipo.', f'//ipo{n}.')))
            if names:
                return names
        except Exception as e:
            print('bigshare', n or 'first', e)


def integrated():
    page = get('https://www.integratedregistry.in/IRMS_V2/RegistrarsToListingAjax.aspx', post=b'Req=1&Comp=IPO')
    return [plain(x) for x in re.findall(r"<option value='?[^'0>][^>]*>([^<]*)", page)]


LISTS = {
    'in.mpms.mufg.com': mufg,
    'ipostatus.kfintech.com': kfin,
    'ipo.bigshareonline.com': bigshare,
    'www.skylinerta.com': lambda: options(get('https://www.skylinerta.com/ipo.php')),
    'www.purvashare.com': lambda: options(get('https://www.purvashare.com/investor-service/ipo-query')),
    'maashitla.com': lambda: [x['company_name'] for x in json.loads(get('https://api.maashitla.com/api/company-directory'))['companies']],
    'www.integratedregistry.in': integrated,
}


# The page of Bigshare also has a list of languages
TONGUES = {'english', 'hindi', 'marathi', 'gujrati', 'gujarati', 'telugu', 'bengali', 'tamil', 'kannada', 'malayalam', 'punjabi'}


def announced(hosts):
    """A registrar adds an IPO to its list when the allotment is out, hours before the IPO websites say so.
    Every registrar with its list, or without one when it can't be read right now."""
    def ask(host):
        try:
            names = LISTS[host]()
            if not names:
                raise RuntimeError('an empty list')
            return [words(n) for n in names if words(n) not in TONGUES and not re.search(r'\b(ncds?|rights?|buy ?back|bonds?)\b', n, re.I)]
        except Exception as e:
            print('registrar', host, e)
    hosts = [h for h in LISTS if h in hosts]
    with ThreadPoolExecutor(7) as pool:
        return dict(zip(hosts, pool.map(ask, hosts)))


def words(name):
    """The same as in site/fill.js"""
    name = re.sub(r'\b(limited|ltd|ipo|sme|the|private|pvt)\b', ' ', name.lower().replace('&', ' and '))
    return re.sub(r'[^a-z0-9]+', ' ', name).strip()


def listed(name, names):
    """Without a look at the spaces: ECO FUEL is Ecofuel"""
    want = words(name)
    return any(w.replace(' ', '') == want.replace(' ', '') or w.startswith(want + ' ') or (len(w) > 5 and want.startswith(w + ' ')) for w in names)


def taken(ipos, lists):
    """Registrars take a result off their page some time after the listing. What was known stays while a list can't be read."""
    for x in ipos:
        names = lists.get((x['check'] or '//').split('/')[2])
        x['gone'] = x.get('gone', not x['check']) if names is None else not listed(x['name'], names)


def settle(x, lists, before, now):
    """Whether the allotment of this IPO is out, and since when. The registrar's own list counts most: the result can be checked
    from then on."""
    today = now.date().isoformat()
    names = lists.get((x['check'] or '//').split('/')[2])
    if x['close'] >= today:
        x['out'] = False
    elif names is not None:
        x['out'] = listed(x['name'], names) or bool(x['list'] and x['list'] <= today)  # some are taken off again after the listing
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
    if x['out']:
        x['allot'] = min(x['allot'], x['outAt'][:10])  # the day stays, also tomorrow


def grey(row, g, price):
    """InvestorGain's GMP in rupees. Since 28 December 2026 its pages leave it out, but its list still has it in percent of the
    price, from which the rupees follow to the nearest 5 paise."""
    if g and num(g.get('gmp')) is not None:
        return num(g['gmp'])
    p = num(row.get('~gmp_percent_calc'))
    return None if p is None or not price else round(round(p * price / 100 / .05) * .05, 2)


def first(row):
    """The listing price, which the IPO list shows behind the name: L@509.00 (19.76%)"""
    m = re.search(r'L@\s*₹?\s*([\d,]+(?:\.\d+)?)', plain(row.get('Name')))
    return num(m[1]) if m else None


def trading(now):
    """The exchanges are open from 9:15 to 3:30, and the last prices need a moment to settle."""
    return now.weekday() < 5 and '09:00' <= now.strftime('%H:%M') < '16:30'


def quotes():
    """Alphave's prices of all shares, or none when it can't be reached."""
    try:
        return json.loads(get(PRICES, tries=2))['instruments']
    except Exception as e:
        print('prices:', e)
        return {}


def quote(every, x, others):
    """The price of one share. Trusts (InvITs) have the kind of share behind their name there: NDRINVIT-IV."""
    s = x['symbol'] or ''
    p = every.get(s) or every.get(s + '-IV') or every.get(match(x, others)[2] or '') or {}
    return (p, datetime.fromtimestamp(p['timestamp'], IST).strftime('%Y-%m-%dT%H:%M')) if num(p.get('ltp')) and p.get('timestamp') else ({}, '')


def opened(ipos, old, others, now):
    """The listing price of those that trade since today, when InvestorGain doesn't tell: the first price of the day."""
    today, want = now.date().isoformat(), []
    for x in ipos:
        if not x['listed'] and x['list'] == today:
            x['listed'] = old.get(x['id'], {}).get('listed')
            if not x['listed'] and now.strftime('%H:%M') >= '10:00':
                want.append(x)
    every = quotes() if want else {}
    for x in want:
        p, at = quote(every, x, others)
        if at[:10] == today and num(p.get('volume')) and num(p.get('open')):
            x['listed'], x['now'], x['nowAt'] = num(p['open']), num(p['ltp']), at


def current(ipos, others, now):
    """What the listed shares cost now. Alphave has them from the trading day after the listing. The time is that of the last trade.
    Outside trading hours nothing changes, so only prices that are all missing are a reason to ask."""
    if not ipos or not trading(now) and any(x.get('now') for x in ipos):
        return
    every = quotes()
    for x in ipos:
        p, at = quote(every, x, others)
        if at[:10] >= x['list']:
            x['now'], x['nowAt'] = num(p['ltp']), at


def closing(ipos, now):
    """Until Alphave has a new share: what it cost at the end of its first day, from InvestorGain."""
    want = {x['id']: x for x in ipos if x['listed'] and not x.get('now')
            and (now - timedelta(days=7)).date().isoformat() <= x['list'] and x['list'] + 'T15:30' <= now.strftime('%Y-%m-%dT%H:%M')}
    if not want:
        return
    try:
        rows = pick(payload(get(IG + '/report/ipo-gmp-performance-tracker/377/', tries=2)), 'reportTableData')
    except Exception as e:
        return print('closing prices:', e)
    for r in rows:
        x, price = want.get(int(r['~id'])), num(re.sub(r'\(.*', '', plain(r.get('Listing Day Close'))))
        if x and price:
            x['now'], x['nowAt'] = price, x['list'] + 'T15:30'


def tracked(since):
    """Every IPO listed since that day, from InvestorGain's list of listing gains, in the form of the GMP list."""
    for r in pick(payload(get(IG + '/report/ipo-gmp-performance-tracker/377/')), 'reportTableData'):
        day = datetime.strptime(r['Listing Dt'], '%d-%b-%y').date().isoformat()
        if day >= since:
            yield {'~id': r['~id'], '~Str_Listing': day, '~IPO_Category': r['~IPO_Category'], '~urlrewrite_folder_name': r['~URLRewrite_Folder_Name'],
                   '~ipo_name': re.sub(r'<.*', '', r['IPO']), 'IPO Size': r['Size'], 'Lot': 0, 'Price (₹)': plain(r['Price']),
                   'Name': 'L@' + plain(re.sub(r'\(.*', '', r['Listing Price']))}


BIDS = (('qib', 'qib_offered', 'qib_shares_bid_for', 'qib'),
        ('hni', 'nii_offered', 'nii_shares_bid_for', 'nii'),
        ('big', 'nii_offered_big', 'nii_shares_bid_for_big', 'nii_big'),
        ('small', 'nii_offered_small', 'nii_shares_bid_for_small', 'nii_small'),
        ('retail', 'rii_offered', 'rii_shares_bid_for', 'rii'),
        ('staff', 'emp_offered', 'emp_shares_bid_for', 'emp'),
        ('holders', 'shareholder_offered', 'shareholder_shares_bid', 'shareholder'),
        ('total', 'total_offered', 'total_shares_bid_for', 'total'))


def bids(b):
    return {key: [whole(b.get(off)), whole(b.get(bid)), round(num(b.get(x)) or 0, 2)] for key, off, bid, x in BIDS if whole(b.get(off))}


def parts(x, other):
    """InvestorGain takes the figures of each category down about ten days after bidding. Chittorgarh, where this IPO has the number
    [other], shows them for about a month. Its total counts the anchor investors too, so ours stays."""
    if not x['sub'] or 'retail' in x['sub']['rows'] or not x['share'].get('retail') or not other:
        return
    try:
        found = pick(payload(get(f'https://www.chittorgarh.com/ipo_subscription/x/{other}/', tries=2)), 'ipoBiddingDetails')
    except Exception as e:
        return print('bids:', x['name'], e)
    b = found[0] if found else {}
    if str(b.get('ipo_id')) == str(other) and whole(b.get('total_shares_bid_for')) == x['sub']['rows'].get('total', [0, 0])[1]:
        x['sub']['rows'] = {**bids(b), 'total': x['sub']['rows']['total']}


def one(row, seen):
    text = payload(get(IG + row['~urlrewrite_folder_name'].replace('/gmp/', '/ipo/', 1)))
    d = pick(text, 'ipoData')[0]
    if int(d['id']) != int(row['~id']):
        raise RuntimeError('wrong IPO returned')
    g = next(iter(pick(text, 'gmpData')), None)
    days = pick(text, 'ipoBiddingData')
    lot = whole(row['Lot'])
    day = lambda k, own: row.get(k) or str(d[own])[:10]
    price = num(d.get('issue_price_upper')) or num(row['Price (₹)'])
    qty = whole(re.split(r'shares', str(d.get('min_order_qty') or ''))[0]) or whole(d.get('minimum_order_quantity')) or lot
    # Since July 2025 an SME bid is at least two lots, and over 2 lakh rupees. The list of older ones doesn't know the lot.
    if row['~IPO_Category'] == 'SME' and (qty <= lot if lot else qty * price <= 200000):
        qty = (lot or qty) * 2
    hni = whole(re.split(r'shares', str(d.get('min_hni_qty') or ''))[0])
    big = whole(re.split(r'shares', str(d.get('min_bhni_qty') or ''))[0])
    sub = None
    if days:
        # A few days after bidding the last day shows only its total, and has no bid_date
        when = lambda x: iso(x.get('bid_date')) or str(x.get('cor_date_added') or '')[:16]
        b = max(days, key=when)
        sub = {'at': when(b), 'rows': bids(b)}
    share = {k: whole(d.get('shares_offered_' + f)) for k, f in (
        ('anchor', 'anchor_investor'), ('qib', 'qib_ex_anchor'), ('hni', 'nii'), ('big', 'big_nii'),
        ('small', 'small_nii'), ('retail', 'rii'), ('staff', 'emp'), ('holders', 'shareholders'),
        ('maker', 'market_maker'), ('other', 'others'), ('total', 'total'))}
    x = {
        'id': int(row['~id']), 'name': plain(row['~ipo_name']),
        'type': 'SME' if row['~IPO_Category'] == 'SME' else 'Mainboard',
        'open': day('~Srt_Open', 'issue_open_date'), 'close': day('~Srt_Close', 'issue_close_date'),
        'allot': day('~Srt_BoA_Dt', 'timetable_boa_dt'), 'list': row['~Str_Listing'],
        'low': num(d.get('issue_price_lower')) or price, 'price': price, 'qty': qty,
        'hni': hni, 'big': big, 'size': round((num(d.get('issue_size_in_amt')) or 0) / 1e7, 2) or num(plain(row['IPO Size'])),
        'gmp': grey(row, g, price),
        'gmpAt': iso(g.get('last_updated')) if g else None,
        'check': desk(d, text), 'out': str(d.get('boa_finalized')) == '1' or bool(d.get('ipo_allotment_url')),
        'sub': sub, 'share': share, 'reviews': seen.get(str(d.get('cor_id')), []),
        'logo': logo(int(row['~id']), d.get('logo_url')),
        'cor': d.get('cor_id'), 'symbol': plain(d.get('nse_script_symbol') or d.get('nse_symbol')) or None, 'listed': first(row), 'now': None, 'nowAt': None,
    }
    if x['close'] < datetime.now(IST).date().isoformat():
        parts(x, d.get('cor_id'))
    return x


def files():
    """The IPOs of data.json, and those of listed.json with their price and whether the registrar has taken the result down."""
    def read(name):
        path = os.path.join(ROOT, name)
        if os.path.exists(path):
            with open(path, encoding='utf-8') as f:
                return json.load(f)
    data, past = read('data.json') or {'ipos': []}, read('listed.json') or []
    part = data.get('past', {'now': {}, 'gone': []})
    for x in past:
        x['now'], x['nowAt'] = part['now'].get(str(x['id'])) or (None, None)
        x['gone'] = x['id'] in part.get('gone', [])
    return {x['id']: x for x in data['ipos']}, {x['id']: x for x in past}


def told(ipos, now):
    """What the companies say about themselves goes into a file of its own, which phones fetch only when it has changed."""
    path = os.path.join(ROOT, 'about.json')
    try:
        with open(path, encoding='utf-8') as f:
            old = json.load(f)
    except (OSError, ValueError):
        old = {}
    try:
        new = about.collect(ipos, old, get, payload, UA, now)
    except Exception as e:
        print('about:', e)
        new = old
    text = '{' + ',\n'.join(json.dumps(k) + ':' + json.dumps(v, ensure_ascii=False, separators=(',', ':')) for k, v in sorted(new.items())) + '}\n'
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    print(len(new), 'companies,', sum(bool(a.get('risks')) for a in new.values()), 'with risks')
    # The day of reading and the tries are no news for a phone
    return hashlib.sha256(json.dumps({k: {n: w for n, w in v.items() if n not in ('at', 'tried')} for k, v in new.items()}, sort_keys=True).encode()).hexdigest()[:8]


def save(out, past, now, version):
    gone = [x['id'] for x in past if x.pop('gone', False)]
    prices = {str(x['id']): [x.pop('now'), x.pop('nowAt')] for x in past}
    text = '[' + ',\n'.join(json.dumps(x, ensure_ascii=False, separators=(',', ':')) for x in past) + ']\n'
    with open(os.path.join(ROOT, 'listed.json'), 'w', encoding='utf-8') as f:
        f.write(text)
    text = json.dumps({'at': now.isoformat(timespec='minutes'), 'about': version, **({'own': {'ai': AI, 'who': OWNER}} if AI else {}), 'ipos': out}, ensure_ascii=False, indent=1)
    part = {'v': hashlib.sha256(json.dumps(past).encode()).hexdigest()[:8], 'now': {k: v for k, v in prices.items() if v[0]}, 'gone': gone}
    with open(os.path.join(ROOT, 'data.json'), 'w', encoding='utf-8') as f:
        f.write(text[:-2] + ',\n "past": ' + json.dumps(part, separators=(',', ':')) + '\n}')


def fuller(x, before):
    """Keeps what was read earlier where the page now shows less."""
    if before and before.get('sub') and len(before['sub']['rows']) > len((x['sub'] or {'rows': ()})['rows']):
        x['sub'] = before['sub']


def main():
    now = datetime.now(IST)
    today = now.date().isoformat()
    rows = pick(payload(get(IG + '/report/ipo-gmp-live/331/')), 'reportTableData')
    if not rows:
        sys.exit('The IPO list came back empty, keeping the earlier figures.')
    dated = [r for r in rows if r.get('~Srt_Open') and r.get('~Srt_Close') and r.get('~Str_Listing')]
    live = [r for r in dated if r['~Str_Listing'] >= today]
    since = (now - timedelta(days=KEPT)).date().isoformat()
    old, kept = files()
    kept = {k: x for k, x in kept.items() if since <= x['list'] < today}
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
                fuller(x, before)
                x['gmp2'], x['gmp2At'], _ = match(x, others or [])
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
    lists = announced({x['check'].split('/')[2] for x in out + list(kept.values()) if x['check'] and x['close'] < today})
    for x in out:
        settle(x, lists, old.get(x['id']), now)
        # Since when an upcoming IPO is known, for the notifications. Nobody can say that for those from before it was noted.
        if x['id'] in old:
            x['newAt'] = old[x['id']].get('newAt')
        else:
            x['newAt'] = now.isoformat(timespec='minutes') if old and x['open'] >= today else None
    # Listed before today. Only their price still changes, so each is read once.
    before = [r for r in dated if r['~Str_Listing'] < today and first(r)]
    if '--past' in sys.argv:
        before += [r for r in tracked(since) if r['~Str_Listing'] < today and int(r['~id']) not in {int(b['~id']) for b in before}]
    for x in old.values():
        if x.get('listed') and since <= x['list'] < today:
            kept.setdefault(x['id'], x)  # listed yesterday
    new = [r for r in before if int(r['~id']) not in kept]
    with ThreadPoolExecutor(3) as pool:
        for r, x in zip(new, pool.map(work, new)):
            if x and x['listed']:
                x['gmp2'], x['gmp2At'], _ = match(x, others or [])
                was = old.get(x['id'])
                if x['gmp2'] is None and was:
                    x['gmp2'], x['gmp2At'] = was.get('gmp2'), was.get('gmp2At')
                fuller(x, was)
                settle(x, {}, was, now)
                kept[x['id']] = x
    past = sorted(kept.values(), key=lambda x: (x['list'], x['id']), reverse=True)
    taken(past, lists)
    for x in out:
        x['now'], x['nowAt'] = (old.get(x['id'], {}).get(k) for k in ('now', 'nowAt'))
    opened(out, old, others or [], now)
    current(past + [x for x in out if x['listed']], others or [], now)
    closing(past + [x for x in out if x['listed']], now)
    keep = {os.path.basename(x['logo']) for x in out + past if x['logo']}
    for f in os.listdir(os.path.join(ROOT, 'logos')):
        if f not in keep and not f.startswith('.'):
            os.remove(os.path.join(ROOT, 'logos', f))
    print(len(out), 'IPOs,', failed, 'failed,', sum(x.get('gmp2') is not None for x in out), 'with a second GMP,',
          len(past), 'listed,', sum(x['now'] is not None for x in past), 'with a price')
    version = told(out, now)
    for x in out + past:
        x.pop('cor', None)
    save(out, past, now, version)


if __name__ == '__main__':
    main()
