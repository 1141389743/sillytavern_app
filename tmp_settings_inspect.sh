#!/bin/sh
cat /home/node/app/users/default-user/settings.json | python3 -c "
import sys, json
s = json.load(sys.stdin)
keys = [k for k in s.keys()]
print('Top-level keys:', keys[:30])
api_type = s.get('api_type', 'N/A')
main_api = s.get('main_api', 'N/A')
openai_key = s.get('api_key', '***masked***')
print(f'api_type: {api_type}')
print(f'main_api: {main_api}')
print(f'openai_api_key set: {\"api_key\" in s}')
extras = s.get('extras', {})
if isinstance(extras, dict):
    print(f'extras keys: {list(extras.keys())[:10]}')
"
