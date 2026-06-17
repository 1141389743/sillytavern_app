#!/bin/sh
# Test SillyTavern chat-completions endpoint - fixed with handle field

COOKIE_FILE=$(mktemp)

echo "=== Step 1: Get CSRF Token ==="
CSRF=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  http://localhost:8000/csrf-token)
echo "$CSRF"
TOKEN=$(echo "$CSRF" | sed 's/.*"token":"\([^"]*\)".*/\1/')
echo "Token: $TOKEN"

echo ""
echo "=== Step 2: Login (handle field) ==="
LOGIN=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/users/login \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d '{"handle":"default-user","password":""}')
echo "$LOGIN"

echo ""
echo "=== Step 3: Get user info ==="
ME=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X GET http://localhost:8000/api/users/me \
  -H "X-CSRF-Token: $TOKEN")
echo "$ME"

echo ""
echo "=== Step 4: Test Generate ==="
BODY='{"messages":[{"role":"user","content":"Say hello in one word"}],"stream":false}'
HTTP_STATUS=$(curl -s -o /tmp/resp.txt -w '%{http_code}' \
  -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/backends/chat-completions/generate \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d "$BODY")
echo "HTTP Status: $HTTP_STATUS"
echo "Response:"
head -c 800 /tmp/resp.txt | cat

echo ""
echo "=== Step 5: Cookies ==="
cat "$COOKIE_FILE"

rm -f "$COOKIE_FILE" /tmp/resp.txt