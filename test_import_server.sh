#!/bin/sh
# Test character import on SillyTavern server
echo '{"name":"CurlTest","description":"test import"}' > /tmp/char.json

RESULT=$(curl -s -c /tmp/cookies.txt http://localhost:8000/csrf-token)
TOKEN=$(echo "$RESULT" | sed 's/.*token":"//' | sed 's/".*//')
echo "TOKEN=$TOKEN"

curl -s -b /tmp/cookies.txt -c /tmp/cookies2.txt \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $TOKEN" \
  -d '{"handle":"default-user","password":""}' \
  http://localhost:8000/api/users/login
echo ""

TOKEN2=$(curl -s -b /tmp/cookies2.txt http://localhost:8000/csrf-token | sed 's/.*token":"//' | sed 's/".*//')
echo "TOKEN2=$TOKEN2"

echo ""
echo "=== IMPORT TEST ==="
curl -v -b /tmp/cookies2.txt \
  -H "X-CSRF-Token: $TOKEN2" \
  -F "avatar=@/tmp/char.json;type=application/json" \
  -F "file_type=json" \
  http://localhost:8000/api/characters/import 2>&1
