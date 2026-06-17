#!/bin/sh
COOKIE_FILE=$(mktemp)

# Login
CSRF=$(curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" http://localhost:8000/csrf-token)
TOKEN=$(echo "$CSRF" | sed 's/.*"token":"\([^"]*\)".*/\1/')
curl -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/users/login \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d '{"handle":"default-user","password":""}'

# Test generate with verbose
echo ""
echo "=== Generate with verbose ==="
BODY='{"messages":[{"role":"user","content":"Say hello in one word"}],"stream":false}'
curl -v -s -c "$COOKIE_FILE" -b "$COOKIE_FILE" \
  -X POST http://localhost:8000/api/backends/chat-completions/generate \
  -H 'Content-Type: application/json' \
  -H "X-CSRF-Token: $TOKEN" \
  -d "$BODY" 2>&1 | tail -30

# Check server logs for error
echo ""
echo "=== Server logs (last 20 lines) ==="
docker exec sillytavern sh -c 'tail -20 /home/node/app/logs/*.log 2>/dev/null || echo "No log files found"'

rm -f "$COOKIE_FILE"