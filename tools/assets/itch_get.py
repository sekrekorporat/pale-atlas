#!/usr/bin/env python3
"""List / download the FREE files of an itch.io page that allows 'no thanks, just take me to the downloads'.
Usage: itch_get.py <page-url> list | itch_get.py <page-url> get <upload_id> <out_file>
No account, no payment: same requests the browser makes for a free download."""
import re, sys, json, requests
page = sys.argv[1].rstrip('/')
s = requests.Session(); s.headers['User-Agent'] = 'Mozilla/5.0 (X11; Linux aarch64) AppleWebKit/537.36 Chrome/120 Safari/537.36'
r = s.get(page, timeout=30); r.raise_for_status()
csrf = re.search(r'name="csrf_token" value="([^"]+)"', r.text)
csrf = csrf.group(1) if csrf else s.cookies.get('itchio_token')
d = s.post(page + '/download_url', data={'csrf_token': csrf}, timeout=30).json()
if 'url' not in d: print('no free download:', d); sys.exit(2)
dl = s.get(d['url'], timeout=30).text
from urllib.parse import unquote; key = unquote(d['url'].rsplit('/', 1)[-1])
ups = re.findall(r'data-upload_id="(\d+)".*?class="upload_name".*?<strong[^>]*>(.*?)</strong>.*?class="file_size"><span>(.*?)</span>', dl, re.S)
if not ups:
    ups = [(u, '?', '?') for u in sorted(set(re.findall(r'data-upload_id="(\d+)"', dl)))]
    names = re.findall(r'<strong class="name" title="([^"]*)"', dl); 
    ups = [(u[0], names[i] if i < len(names) else '?', '?') for i, u in enumerate(ups)]
if sys.argv[2] == 'list':
    for u in ups: print(*u)
else:
    uid, out = sys.argv[3], sys.argv[4]
    j = s.post(f'{page}/file/{uid}', data={'csrf_token': csrf}, timeout=30).json()
    with s.get(j['url'], stream=True, timeout=60) as g, open(out, 'wb') as f:
        for c in g.iter_content(1 << 20): f.write(c)
    print('saved', out)
