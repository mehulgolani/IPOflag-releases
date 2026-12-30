"""What the company says about itself, for the questions in the app: business, profit, P/E, strengths, use of the money and risks.

Everything but the risks comes from Chittorgarh's page of the IPO, once a day. The risks are the headings of the risk chapter in
the offer document, the red herring prospectus, which has to name the most important ones first. That document is read once.
site/about.json has it all by IPO. Reading the document needs pdftotext (poppler-utils)."""
import html, http.client, io, json, re, shutil, subprocess, tempfile, time, urllib.request, zipfile
from datetime import datetime
from urllib.parse import quote, urljoin

CG = 'https://www.chittorgarh.com'
A_RUN = 1  # documents read in one run: they are large, SEBI is slow, and the figures shouldn't wait for long
LONGEST = 150  # seconds for a download


def plain(v):
    return re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', str(v or '')))).strip()


def num(v):
    m = re.search(r'-?[\d,]*\.?\d+', str(v if v is not None else ''))
    return float(m[0].replace(',', '')) if m else None


def words(name):
    return re.sub(r'\b(limited|ltd|india|the|private|pvt)\b|[^a-z0-9]', '', name.lower().replace('&', 'and'))


def longer(page):
    """Long texts stand apart from the rest: 49:T1f3,<p>… with their length in bytes. The rest names them as $49."""
    raw = page.encode()
    return {m[1].decode(): raw[m.end():m.end() + int(m[2], 16)].decode('utf-8', 'ignore') for m in re.finditer(rb'([0-9a-f]{1,3}):T([0-9a-f]+),', raw)}


def record(page, number):
    best = {}
    for m in re.finditer(r'\{"id":' + str(number) + ',', page):
        try:
            d = json.JSONDecoder().raw_decode(page[m.start():])[0]
        except ValueError:
            continue
        if len(d) > len(best):
            best = d
    parts = longer(page)
    return {k: parts.get(v[1:], '') if isinstance(v, str) and re.fullmatch(r'\$[0-9a-f]{1,3}', v) else v for k, v in best.items()}


def rows(table):
    return [[plain(c) for c in re.findall(r'<t[dh][^>]*>(.*?)</t[dh]>', r, re.S)] for r in re.findall(r'<tr[^>]*>(.*?)</tr>', table or '', re.S)]


def money(table):
    """Income and profit after tax in crore rupees, the oldest year first, and the months after the last full year."""
    if not re.search(r'in\s+(₹|Rs\.?)\s*Crore', plain(table), re.I):
        return [], None
    by = {r[0].lower(): r[1:] for r in rows(table) if len(r) > 1}
    ends, income, profit = by.get('period ended', []), by.get('total income', []), by.get('profit after tax', [])
    years, part = [], None
    for end, i, p in zip(ends, income, profit):
        try:
            d = datetime.strptime(end, '%d %b %Y')
        except ValueError:
            continue
        i, p = num(i), num(p)
        if p is None:
            continue
        if d.month == 3:
            years.append([d.year, i, p])
        elif part is None:
            part = [d.date().isoformat(), i, p]
    years.sort()
    return years[-3:], part if part and (not years or int(part[0][:4]) >= years[-1][0]) else None


def sentences(text, most):
    """As many whole sentences as fit."""
    out = ''
    for s in re.split(r'(?<=[a-z0-9)”%][.!?])\s+(?=[A-Z“])', text):
        if out and len(out) + len(s) > most:
            break
        out += (' ' if out else '') + s
    return out if len(out) <= most * 1.5 else out[:most].rsplit(' ', 1)[0] + '…'


def story(desc):
    """What the company does, and the strengths it claims."""
    cut = re.search(r'<p>\s*<strong>\s*(Competitive\s+)?Strengths?', desc or '', re.I) or re.search(r'(Competitive\s+Strengths?|<strong>\s*Strengths?)', desc or '', re.I)
    head, tail = (desc[:cut.start()], desc[cut.start():]) if cut else (desc or '', '')
    text = ' '.join(plain(p) for p in re.findall(r'<p[^>]*>(.*?)</p>', head, re.S)) or plain(head)
    return sentences(text, 520), [plain(i).rstrip('.') for i in re.findall(r'<li[^>]*>(.*?)</li>', tail, re.S)][:6]


def facts(page, number, name):
    d = record(page, number)
    if not d or not (words(name)[:6] in words(plain(d.get('company_name'))) or words(plain(d.get('company_name')))[:6] in words(name)):
        raise RuntimeError(f'{number} is {d.get("company_name")}, not {name}')
    what, strong = story(d.get('company_desc'))
    years, part = money(d.get('financial'))
    use = [[r[1].rstrip('.'), num(r[2]) if len(r) > 2 else None] for r in rows(d.get('issue_objects')) if len(r) > 1 and r[0].isdigit()]
    use = [u for u in use if not re.search('will not receive|issue expenses', u[0], re.I)]
    crore = lambda k: round((num(d.get(k)) or 0) / 1e7, 2)
    leads = re.search(r'Lead Manager\(s\)"\]\}\],\["\$","ol"(.*?)\]\}\]\}\]', page, re.S) or ['', '']
    links = lambda t: list(dict.fromkeys(re.findall(r'ipo-lead-manager-review/\d+/all/\d+/","title":"[^"]*","children":"([^"]+)"', t)))
    firm = lambda n: plain(n).replace('Pvt.Ltd.', 'Pvt. Ltd.')
    out = {
        'what': what, 'strong': strong, 'years': years, 'part': part,
        'pe': [num(d.get('pe_ratio')), num(d.get('post_pe_ratio'))], 'cap': num(d.get('market_cap')),
        'use': use[:6], 'fresh': crore('issue_size_fresh_in_amt'), 'ofs': crore('issue_size_ofs_in_amt'),
        'held': [num(d.get('promoter_shareholding_pre_issue')), num(d.get('promoter_shareholding_post_issue'))],
        'by': plain(d.get('promoters')).rstrip('.')[:300], 'leads': [firm(n) for n in links(leads[1]) or links(page)][:8],
        'registrar': firm(d.get('registrar_name')), 'doc': (d.get('prospectus_rhp') or '').strip() or None,
    }
    return out


# --- The offer document ---

def fetch(url, agent):
    till, url, out, whole = time.time() + LONGEST, quote(url, safe=":/?&=%#+,;@'()"), b'', None
    while whole is None or len(out) < whole:
        # SEBI's server often stops in the middle, and goes on from there when asked
        req = urllib.request.Request(url, headers={'User-Agent': agent, **({'Range': f'bytes={len(out)}-'} if out else {})})
        with urllib.request.urlopen(req, timeout=30) as r:
            if out and r.status != 206:
                raise RuntimeError('cut off')
            if whole is None:
                whole = int(r.headers.get('Content-Length') or 0)
            had = len(out)
            try:
                while more := r.read(1 << 16):
                    out += more
                    if time.time() > till or len(out) > 150e6:
                        raise RuntimeError(f'too slow or too large, {len(out) >> 20} MB so far')
            except http.client.IncompleteRead as e:
                out += e.partial
            if len(out) == had:
                raise RuntimeError('cut off')
    return out


def document(url, agent):
    """The text of the document behind a link: a PDF, a zip with it, or SEBI's page around it."""
    data = fetch(url, agent)
    if data[:200].lstrip()[:1] == b'<':
        page = data.decode('utf-8', 'ignore')
        m = re.search(r'''file=([^"'&>]+?\.pdf)''', page, re.I) or re.search(r'''(?:src|href)=["']([^"'>]+?\.pdf)''', page, re.I)
        if not m:
            raise RuntimeError('no PDF on the page')
        data = fetch(urljoin(url, html.unescape(m[1])), agent)
    if data[:2] == b'PK':
        box = zipfile.ZipFile(io.BytesIO(data))
        pdfs = sorted((i for i in box.infolist() if i.filename.lower().endswith('.pdf')), key=lambda i: i.file_size, reverse=True)
        red = [i for i in pdfs if 'rhp' in i.filename.lower()] or pdfs
        if not red or red[0].file_size > 300e6:
            raise RuntimeError('no PDF in the zip')
        data = box.read(red[0])
    if data[:5] != b'%PDF-':
        raise RuntimeError('not a PDF')
    if not shutil.which('pdftotext'):
        subprocess.run('sudo apt-get install -y -q poppler-utils', shell=True, check=True, timeout=120, stdout=subprocess.DEVNULL)
    with tempfile.NamedTemporaryFile(suffix='.pdf') as f:
        f.write(data)
        f.flush()
        return subprocess.run(['pdftotext', '-layout', '-l', '160', f.name, '-'], capture_output=True, check=True, timeout=120).stdout.decode('utf-8', 'ignore')


def risks(text):
    """The headings of the risk chapter: 1. We depend on … Each is a paragraph of its own, and the numbers run on. Lists and
    tables inside a risk are numbered too, so a number that belongs to such a list doesn't count."""
    text = text.replace('\f', '\n')  # a new page
    best = []
    for s in re.finditer(r'^[ \t]*(?:SECTION[\s\-–—]*[IVX]+[\s\-–—:]*)?RISK\s+FACTORS[ \t]*$', text, re.M):
        lines, out, column, inner = text[s.end():s.end() + 900000].split('\n'), [], None, None
        for i, line in enumerate(lines):
            m = re.match(r'(\s{0,20}(\d{1,2})\s*[.)]\s+)([“"‘A-Z].*)', line)
            if not m or re.match(r'Some (events|risks?)\b', m[3]):
                continue
            k, at = int(m[2]), len(m[1])
            if column is not None:
                follows = inner and k == inner[0] + 1 and i - inner[1] < 60 and not (abs(at - column) <= 2 < abs(inner[2] - column))
                if k == 1 or follows and (i - inner[1] < 12 or abs(at - inner[2]) <= 1 and abs(at - column) > 2):
                    inner = (k, i, at)
                    continue
            if k != len(out) + 1 or (column is not None and at > column + 9):
                continue
            para = [m[3]]
            for more in lines[i + 1:i + 9]:
                if not more.strip() or re.match(r'\s*\d{1,2}\s*[.)]\s+[A-Z]', more):
                    break
                para.append(more)
            head = re.sub(r'\s+', ' ', ' '.join(para)).strip()
            if len(head) < 36 or '.....' in head:
                continue
            out.append(head)
            inner = None
            if column is None:
                column = at
        if len(out) > len(best):
            best = out
    return best


def short(risk):
    """Most end with the same words, so those go: …, which could adversely affect our business, financial condition and results."""
    risk = re.sub(r'\s+', ' ', risk).strip()
    first = re.split(r'(?<=[a-z0-9)%][.])\s+(?=[A-Z])', risk)[0]
    m = re.search(r'''(?:[,;]\s*(?:and\s+)?|\s+and\s+)
        (?:(?:which|that)\s+(?:in\s+turn\s+)?|(?:consequently|accordingly|as\s+a\s+result)\s*,?\s*)?
        (?:(?:any|an|the|our|this|such|these|its|failure|inability)\s[^.;]{0,200}?)?
        \b(?:may|could|might|would|can|will|exposes?\s+us|has|have)\b[^.;]*?(?:advers|affect|impact|harm|expos|disrupt|loss|concern).*$''', first, re.X | re.I)
    out = first[:m.start()] if m and m.start() > 45 and not re.match(r'(If|Any|An?|In|Failure|Should|Unless)\b', first) else first
    out = out.strip(' ,;.')
    if len(out) > 190:  # shares of several years: 60.2%, 60.5% and 58.4% of our revenue for the period ended June 30, 2026 …
        out = re.sub(r'(%[^%]{0,70}?)\s*,?\s(?:for|in|during|as of|as at|as on)\s(?:the|each|our|six|three|nine|fiscals?)\b[^%]*$', r'\1', out, flags=re.I)
    return out if len(out) <= 260 else out[:255].rsplit(' ', 1)[0] + '…'


def collect(ipos, old, get, payload, agent, now):
    """[ipos] are those shown right now, each with Chittorgarh's number in "cor". What can't be read stays as it was."""
    out, today = {}, now.date().isoformat()
    for x in ipos:
        key = str(x['id'])
        had = old.get(key)
        a = had
        if x.get('cor') and (not had or had['at'] != today):
            try:
                a = {'at': today, **facts(payload(get(f'{CG}/ipo/x/{x["cor"]}/', tries=2)), x['cor'], x['name'])}
                if had and had.get('doc') == a['doc']:
                    a.update({k: had[k] for k in ('risks', 'tried') if k in had})
            except Exception as e:
                print('about:', x['name'], e)
        if not a:
            continue
        out[key] = a
    # The ones tried least today go first, so that a document that can't be read doesn't hold up the others
    tried = lambda a: a.get('tried', []).count(today)
    name = {str(x['id']): x['name'] for x in ipos}
    waiting = [k for k, a in out.items() if a.get('doc') and not a.get('risks') and tried(a) < 3]
    for key in sorted(waiting, key=lambda k: tried(out[k]))[:A_RUN]:
        a = out[key]
        a['tried'] = [today] * (tried(a) + 1)
        try:
            all_ = risks(document(a['doc'], agent))
            if len(all_) < 5:
                raise RuntimeError(f'only {len(all_)} risks found')
            a['risks'], a['many'] = [short(r) for r in all_[:12]], len(all_)
            a.pop('tried')
        except Exception as e:
            print('document:', name[key], str(e)[:200])
    return out
