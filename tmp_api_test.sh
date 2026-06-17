#!/bin/bash
set -e
# Get CSRF token
CSRF_RESP=$(curl -s -c /tmp/st_cookies.txt http://localhost:8000/csrf-token)
echo "CSRF: $CSRF_RESP"
CSRF_TOKEN=$(echo "$CSRF_RESP" | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])")
echo "Token: $CSRF_TOKEN"

# Try default-user login (no password)
echo "--- Login (default-user) ---"
curl -s -i -b /tmp/st_cookies.txt -c /tmp/st_cookies2.txt -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  --data-raw '{"handle":"default-user","password":""}'
echo ""

# Now try authenticated endpoints
echo ""
echo "--- List users ---"
curl -s -b /tmp/st_cookies2.txt -H "X-CSRF-Token: $CSRF_TOKEN" -X POST http://localhost:8000/api/users/list

echo ""
echo "--- Backends ---"
curl -s -b /tmp/st_cookies2.txt -H "X-CSRF-Token: $CSRF_TOKEN" http://localhost:8000/api/backends/

echo ""
echo "--- Characters ---"
curl -s -b /tmp/st_cookies2.txt -H "X-CSRF-Token: $CSRF_TOKEN" http://localhost:8000/api/characters/

echo ""
echo "--- Create character ---"
curl -s -b /tmp/st_cookies2.txt -X POST http://localhost:8000/api/characters/create \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  -F "ch_name=APITest" \
  -F "description=Created from API test"

echo ""
echo "--- Import character ---"
echo '{"name":"ImportTest","description":"test card","first_mes":"Hello!"}' > /tmp/import_test.json
curl -s -b /tmp/st_cookies2.txt -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  -F "avatar=@/tmp/import_test.json;type=application/json" \
  -F "file_type=json"
