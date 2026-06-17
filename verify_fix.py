import sys
p1 = r'C:\Users\LiangZehong\.qclaw\workspace\sillytavern_app\lib\services\sillytavern_service.dart'
p2 = r'C:\Users\LiangZehong\.qclaw\workspace\sillytavern_app\lib\screens\api_settings_screen.dart'

with open(p1, 'rb') as f:
    d = f.read().decode('utf-8', errors='replace')

if '/api/backends/' in d:
    print('WARN: sillytavern still has /api/backends/')
else:
    print('OK: no /api/backends/ in service')

if 'settings/save' in d:
    print('OK: setBackend uses settings/save')
else:
    print('WARN: no settings/save in service')

with open(p2, 'rb') as f:
    d2 = f.read().decode('utf-8', errors='replace')

if "b['id']" in d2:
    print('OK: UI uses b["id"] for dropdown values')
else:
    print('WARN: UI may still use b["name"]')
