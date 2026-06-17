#!/bin/sh
# Test SillyTavern chat-completions endpoint - fixed CSRF flow

COOKIE_FILE=$(mktemp)

echo "=== Step 1: Get CSRF Token ==="
CSRF=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  http://localhost:8000/csrf-token)
echo "$CSRF"
TOKEN=$(echo "$CSRF" | sed 's/.*"token":"\([^"]*\)".*/\1/')
echo "Extracted Token: $TOKEN"

echo ""
echo "=== Step 2: Login (with CSRF) ==="
LOGIN=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/users/login \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d '{"username":"default-user","password":""}')
echo "$LOGIN"

echo ""
echo "=== Step 3: Test Generate ==="
BODY='{"messages":[{"role":"user","content":"Say hello in one word"}],"stream":false}'
RESP=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/backends/chat-completions/generate \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d "$BODY" 2>&1 | head -c 800)
echo "$RESP"

echo ""
echo "=== Step 4: Status Check ==="
HTTP_STATUS=$(curl -s -o /dev/null -w '%{http_code}' \
  -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/backends/chat-completions/generate \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d "$BODY")
echo "HTTP Status: $HTTP_STATUS"

echo ""
echo "=== Step 5: Cookies ==="
cat "$COOKIE_FILE"

rm -f "$COOKIE_FILE"