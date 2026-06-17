#!/usr/bin/env python3
"""Test SillyTavern character creation and import APIs"""
import urllib.request, json, http.cookiejar, uuid, struct, zlib, io

BASE = 'http://47.107.183.149:8000'

def test_create_character():
    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))

    # Get CSRF
    r = opener.open(f'{BASE}/csrf-token')
    token = json.loads(r.read())['token']
    print(f'CSRF token: {token}')

    # Login
    data = json.dumps({'handle': 'default-user', 'password': ''}).encode()
    req = urllib.request.Request(f'{BASE}/api/users/login', data=data, headers={
        'Content-Type': 'application/json',
        'X-CSRF-Token': token
    })
    r = opener.open(req)
    print(f'Login: {r.status}')
    for c in cj:
        print(f'  Cookie: {c.name}={c.value[:40]}...')

    cookie_str = '; '.join([f'{c.name}={c.value}' for c in cj])

    # Build multipart body for create
    boundary = uuid.uuid4().hex

    def add_field(name, value):
        part = []
        part.append(f'--{boundary}'.encode())
        part.append(f'Content-Disposition: form-data; name="{name}"'.encode())
        part.append(b'')
        part.append(value.encode() if isinstance(value, str) else value)
        return part

    parts = []
    parts += add_field('ch_name', 'TestCreate')
    parts += add_field('description', 'Created via API test')
    parts += add_field('first_mes', 'Hello! I am a test character.')

    # Minimal 1x1 red PNG
    def make_png():
        sig = b'\x89PNG\r\n\x1a\n'
        def chunk(ctype, data):
            c = ctype + data
            crc = struct.pack('>I', zlib.crc32(c) & 0xffffffff)
            return struct.pack('>I', len(data)) + c + crc
        ihdr = struct.pack('>IIBBBBB', 1, 1, 8, 2, 0, 0, 0)
        raw = b'\x00\xff\x00\x00'
        idat = zlib.compress(raw)
        return sig + chunk(b'IHDR', ihdr) + chunk(b'IDAT', idat) + chunk(b'IEND', b'')

    png_data = make_png()
    parts += add_field('avatar', png_data)

    # Finalize
    body_parts = []
    for part in parts:
        body_parts.append(part)
    body_parts.append(f'--{boundary}--'.encode())
    body_data = b'\r\n'.join(body_parts)

    # Make create request
    req = urllib.request.Request(f'{BASE}/api/characters/create', data=body_data, headers={
        'Content-Type': f'multipart/form-data; boundary={boundary}',
        'X-CSRF-Token': token,
        'Cookie': cookie_str
    })
    try:
        r = opener.open(req)
        print(f'Create: {r.status} body={r.read().decode()}')
        return True
    except urllib.error.HTTPError as e:
        print(f'Create FAILED: {e.code} body={e.read().decode()}')
        return False

def test_import_character():
    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))

    r = opener.open(f'{BASE}/csrf-token')
    token = json.loads(r.read())['token']
    print(f'\nCSRF token: {token}')

    data = json.dumps({'handle': 'default-user', 'password': ''}).encode()
    req = urllib.request.Request(f'{BASE}/api/users/login', data=data, headers={
        'Content-Type': 'application/json',
        'X-CSRF-Token': token
    })
    r = opener.open(req)
    print(f'Login: {r.status}')

    cookie_str = '; '.join([f'{c.name}={c.value}' for c in cj])

    boundary = uuid.uuid4().hex

    def add_field(name, value, filename=None):
        part = []
        disp = f'Content-Disposition: form-data; name="{name}"'
        if filename:
            disp += f'; filename="{filename}"'
        part.append(disp.encode())
        if filename:
            part.append(b'Content-Type: application/octet-stream')
        part.append(b'')
        part.append(value.encode() if isinstance(value, str) else value)
        return part

    # Create a valid character JSON for import
    char_json = json.dumps({
        'name': 'ImportTestAPI',
        'description': 'Imported via API test',
        'first_mes': 'Hello from import test!',
    }, indent=2)

    parts = []
    parts += add_field('avatar', char_json, filename='character.json')
    parts += add_field('file_type', 'json')

    body_parts = []
    for part in parts:
        body_parts.append(part)
    body_parts.append(f'--{boundary}--'.encode())
    body_data = b'\r\n'.join(body_parts)

    req = urllib.request.Request(f'{BASE}/api/characters/import', data=body_data, headers={
        'Content-Type': f'multipart/form-data; boundary={boundary}',
        'X-CSRF-Token': token,
        'Cookie': cookie_str
    })
    try:
        r = opener.open(req)
        print(f'Import: {r.status} body={r.read().decode()}')
        return True
    except urllib.error.HTTPError as e:
        print(f'Import FAILED: {e.code} body={e.read().decode()}')
        # Read error details
        err_body = e.read().decode()
        print(f'Error details: {err_body}')
        return False

if __name__ == '__main__':
    test_create_character()
    test_import_character()
