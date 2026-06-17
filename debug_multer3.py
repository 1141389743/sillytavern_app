#!/usr/bin/env python3
"""Search for all multer mentions and middleware patterns"""
import subprocess

HOST = "47.107.183.149"

def docker(cmd):
    full_cmd = f'docker exec sillytavern sh -c {sh_quote(cmd)}'
    r = subprocess.run(['ssh', '-o', 'StrictHostKeyChecking=no', '-o', 'ConnectTimeout=10',
                        f'root@{HOST}', full_cmd],
                       capture_output=True, text=True, timeout=15)
    return r.stdout, r.stderr, r.returncode

def sh_quote(s):
    return "'" + s.replace("'", "'\\''") + "'"

# Broader search in server-main.js
for pattern in ['multer', 'upload', 'formidable', 'busboy', 'multipart', 'single(', 'body-parser', 'bodyParser']:
    out, err, rc = docker(f"grep -n '{pattern}' /home/node/app/server-main.js 2>/dev/null | head -20")
    if out.strip():
        print(f"=== '{pattern}' in server-main.js ===")
        print(out[:2000])

# Also check the express app setup
out, err, rc = docker("grep -n 'app\\.' /home/node/app/server-main.js | head -30")
print(f"\n=== app.* patterns ===\n{out[:2000]}")
