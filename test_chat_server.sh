#!/bin/sh
# Test SillyTavern chat-completions endpoint

COOKIE_FILE=$(mktemp)

# Step 1: Login
echo "=== Login ==="
LOGIN=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/users/login \
  -H 'Content-Type: application/json' \
  -d '{"username":"default-user","password":""}')
echo "$LOGIN"

echo ""
echo "=== CSRF Token ==="
CSRF=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  http://localhost:8000/csrf-token)
echo "$CSRF"
TOKEN=$(echo "$CSRF" | grep -o '"csrf_token":"[^"]*"' | cut -d'"' -f4)
echo "Token: $TOKEN"

echo ""
echo "=== Test Generate ==="
BODY='{"messages":[{"role":"user","content":"Say hello in one word"}],"stream":false}'
RESP=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/backends/chat-completions/generate \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d "$BODY" 2>&1 | head -c 800)
echo "$RESP"

echo ""
echo "=== Status Check ==="
HTTP_STATUS=$(curl -s -o /dev/null -w '%{http_code}' \
    -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
    -X POST http://localhost:8000/api/backends/chat-completions/generate \
    -H 'Content-Type: application/json' \
    -H "X-CSRF-Token: $TOKEN" \
    -d "$BODY")
echo "HTTP Status: $HTTP_STATUS"

rm -f "$COOKIE_FILE"