import sys
p = r'C:\Users\LiangZehong\.qclaw\workspace\sillytavern_app\lib\services\sillytavern_service.dart'
with open(p, 'rb') as f:
    lines = f.readlines()
for i, line in enumerate(lines, 1):
    if b'getBackends' in line or b'setBackend' in line:
        print(f'Line {i}: {line.decode("utf-8", errors="replace").rstrip()}')
