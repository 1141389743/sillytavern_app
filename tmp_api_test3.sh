#!/bin/bash
# Step 1: Login as default-user and save session cookie
CSRF_RESP=$(curl -s -c /tmp/st_cookies3.txt http://localhost:8000/csrf-token 2>/dev/null)
CSRF_TOKEN=$(echo "$CSRF_RESP" | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])" 2>/dev/null)

# Login
curl -s -D /tmp/st_login_hdr.txt -b /tmp/st_cookies3.txt -c /tmp/st_cookies4.txt \
  -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  --data-raw '{"handle":"default-user","password":""}' > /dev/null 2>&1

# Get CSRF from fresh cookie
CSRF_RESP2=$(curl -s -b /tmp/st_cookies4.txt http://localhost:8000/csrf-token 2>/dev/null)
CSRF_TOKEN2=$(echo "$CSRF_RESP2" | python3 -c "import sys,json; print(json.load(sys.stdin)['token'])" 2>/dev/null)

# Now test authenticated endpoints
echo "=== Characters ALL (POST) ==="
curl -s -b /tmp/st_cookies4.txt -X POST http://localhost:8000/api/characters/all \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN2" \
  --data-raw '{}' 2>/dev/null
echo ""
echo ""

echo "=== Settings GET (POST) ==="
curl -s -b /tmp/st_cookies4.txt -X POST http://localhost:8000/api/settings/get \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN2" \
  --data-raw '{}' 2>/dev/null | python3 -c "import sys,json; s=json.load(sys.stdin); print('Keys:', list(s.keys())[:20])" 2>/dev/null
echo ""
echo ""

echo "=== Import character ==="
echo '{"name":"ImportTest","description":"test card","first_mes":"Hello from API"}' > /tmp/import_test.json
curl -s -b /tmp/st_cookies4.txt -X POST http://localhost:8000/api/characters/import \
  -H "X-CSRF-Token: $CSRF_TOKEN2" \
  -F "avatar=@/tmp/import_test.json;type=application/json" \
  -F "file_type=json" 2>/dev/null
echo ""
echo ""

echo "=== Avatar test ==="
curl -s -o /dev/null -w "HTTP %{http_code} size %{size_download}" \
  -b /tmp/st_cookies4.txt http://localhost:8000/characters/APITest5.png 2>/dev/null
echo ""
