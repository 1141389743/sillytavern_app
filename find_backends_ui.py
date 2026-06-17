import sys
p = r'C:\Users\LiangZehong\.qclaw\workspace\sillytavern_app\lib\screens\api_settings_screen.dart'
with open(p, 'rb') as f:
    lines = f.readlines()
for i, line in enumerate(lines, 1):
    low = line.decode('utf-8', errors='replace').lower()
    if 'getbackends' in low or 'setbackend' in low or 'backend' in low:
        print(f'Line {i}: {line.decode("utf-8", errors="replace").rstrip()}')
