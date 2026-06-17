#!/usr/bin/env python3
"""Test SillyTavern character creation and import APIs - fixed multipart"""
import urllib.request, json, http.cookiejar, uuid

BASE = 'http://47.107.183.149:8000'

def test_both():
    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))

    # Get CSRF
    r = opener.open(f'{BASE}/csrf-token')
    token = json.loads(r.read())['token']
    print(f'CSRF: {token}')

    # Login
    data = json.dumps({'handle': 'default-user', 'password': ''}).encode()
    req = urllib.request.Request(f'{BASE}/api/users/login', data=data, headers={
        'Content-Type': 'application/json',
        'X-CSRF-Token': token
    })
    r = opener.open(req)
    print(f'Login: {r.status}')

    cookie_str = '; '.join([f'{c.name}={c.value}' for c in cj])

    # Test create - use urllib's multipart
    import email.mime.multipart, email.mime.base, email.mime.text, io, os

    # Simple create - no avatar
    boundary = uuid.uuid4().hex
    lines = []
    lines.append(f'--{boundary}')
    lines.append('Content-Disposition: form-data; name="ch_name"')
    lines.append('')
    lines.append('PythonCreateTest')
    lines.append(f'--{boundary}')
    lines.append('Content-Disposition: form-data; name="description"')
    lines.append('')
    lines.append('Created from Python test')
    lines.append(f'--{boundary}--')

    body = '\r\n'.join(lines).encode('utf-8')
    req = urllib.request.Request(f'{BASE}/api/characters/create', data=body, headers={
        'Content-Type': f'multipart/form-data; boundary={boundary}',
        'X-CSRF-Token': token,
        'Cookie': cookie_str
    })
    try:
        r = opener.open(req)
        print(f'CREATE: {r.status} body={r.read().decode()}')
    except urllib.error.HTTPError as e:
        print(f'CREATE FAILED: {e.code} body={e.read().decode()}')

    # Test import - use correct multipart
    boundary2 = uuid.uuid4().hex
    char_json = json.dumps({
        'name': 'PythonImportTest',
        'description': 'Imported via Python test',
        'first_mes': 'Hello!',
    })
    
    import email.utils
    lines2 = []
    lines2.append(f'--{boundary2}')
    lines2.append('Content-Disposition: form-data; name="avatar"; filename="char.json"')
    lines2.append('Content-Type: application/json')
    lines2.append('')
    lines2.append(char_json)
    lines2.append(f'--{boundary2}')
    lines2.append('Content-Disposition: form-data; name="file_type"')
    lines2.append('')
    lines2.append('json')
    lines2.append(f'--{boundary2}--')

    body2 = '\r\n'.join(lines2).encode('utf-8')
    req2 = urllib.request.Request(f'{BASE}/api/characters/import', data=body2, headers={
        'Content-Type': f'multipart/form-data; boundary={boundary2}',
        'X-CSRF-Token': token,
        'Cookie': cookie_str
    })
    try:
        r2 = opener.open(req2)
        print(f'IMPORT: {r2.status} body={r2.read().decode()}')
    except urllib.error.HTTPError as e:
        print(f'IMPORT FAILED: {e.code} body={e.read().decode()}')

if __name__ == '__main__':
    test_both()
