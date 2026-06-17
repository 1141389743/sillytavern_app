#!/usr/bin/env python3
"""Find multer/processRequest setup in the server entry point"""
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

# Search for multer setup in the main server files
for fname in ['server-main.js', 'server.js', 'index.js']:
    out, err, rc = docker(f"grep -n 'multer\\|processRequest\\|upload\\|multipart' /home/node/app/{fname} 2>/dev/null | head -30")
    if out.strip():
        print(f"\n===== {fname} =====")
        print(out[:3000])
