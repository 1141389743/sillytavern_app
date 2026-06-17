#!/usr/bin/env python3
"""Read specific line ranges from character.js"""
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

# Read /create handler (lines 1024-1052) and /import handler (lines 1558-1600)
for label, start, end in [("CREATE handler", 1024, 1055), ("IMPORT handler", 1558, 1610), ("multer middleware (server-main)", 1, 50)]:
    print(f"\n===== {label} =====")
    cmd = f"sed -n '{start},{end}p' /home/node/app/src/endpoints/characters.js"
    out, err, rc = docker(cmd)
    print(out[:3000])

# Also check the multer middleware setup in server-main.js
print("\n===== server-main.js multer setup =====")
out, err, rc = docker("grep -n 'multer\\|processRequest' /home/node/app/server-main.js | head -20")
print(out[:2000])
