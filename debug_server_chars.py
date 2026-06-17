#!/usr/bin/env python3
"""Test SillyTavern character API endpoints via SSH/docker exec"""
import subprocess, json, re

HOST = "47.107.183.149"

def docker(cmd):
    full_cmd = f'docker exec sillytavern sh -c {sh_quote(cmd)}'
    r = subprocess.run(['ssh', '-o', 'StrictHostKeyChecking=no', '-o', 'ConnectTimeout=10',
                        f'root@{HOST}', full_cmd],
                       capture_output=True, text=True, timeout=15)
    return r.stdout.strip(), r.stderr.strip(), r.returncode

def sh_quote(s):
    return "'" + s.replace("'", "'\\''") + "'"

# 1. Check route definitions for import and create
print("=== Router routes for characters ===")
out, err, rc = docker("grep -n 'router\\.post\\|router\\.get\\|router\\.put\\|router\\.delete' /home/node/app/src/endpoints/characters.js")
print(out[:3000])

# 2. Check server-main.js or server.js for multer config
print("\n=== multer config in server-main.js ===")
out, err, rc = docker("grep -n 'multer' /home/node/app/server-main.js | head -20")
print(out[:2000])

# 3. Check processRequest import
print("\n=== processRequest (multer wrapper) ===")
out, err, rc = docker("grep -n 'processRequest\\|multer' /home/node/app/server-main.js | head -20")
print(out[:2000])
