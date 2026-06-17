#!/usr/bin/env python3
"""Search for multer/multipart/upload setup patterns"""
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

# Look at server-main.js line ranges near multer setup
out, err, rc = docker("grep -rn 'multer' /home/node/app/ --include='*.js' | grep -v node_modules | head -20")
print(out[:3000])
