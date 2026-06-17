#!/usr/bin/env python3
"""Read server-main.js to find the endpoint setup"""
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

# Read the main server file to find endpoint routing setup
out, err, rc = docker("wc -l /home/node/app/server-main.js")
print(f"Lines: {out}")

# Look for import/require of endpoints or routes
out, err, rc = docker("grep -n 'require\\|import.*endpoint\\|import.*character\\|import.*router' /home/node/app/server-main.js | head -40")
print(f"\n=== imports ===\n{out[:3000]}")
