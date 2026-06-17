#!/bin/bash
# Test multi-user flow with cookie jar
COOKIE_JAR=/tmp/st_cookies.txt
rm -f $COOKIE_JAR

echo "=== Step 1: Get CSRF token (save cookies) ==="
CSRF_RESPONSE=$(curl -s -c $COOKIE_JAR http://localhost:8000/csrf-token)
CSRF_TOKEN=$(echo $CSRF_RESPONSE | python3 -c "import sys,json; print(json.load(sys.stdin).get('token','unknown'))" 2>/dev/null)
echo "CSRF token: $CSRF_TOKEN"
echo "Cookies saved to $COOKIE_JAR"
cat $COOKIE_JAR
echo ""

echo "=== Step 2: Get user list ==="
USER_LIST=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/users/list \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN")
echo "Response: $USER_LIST"
echo ""

echo "=== Step 3: Login ==="
LOGIN_RESPONSE=$(curl -s -c $COOKIE_JAR -b $COOKIE_JAR -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  -d '{"handle":"admin","password":"admin"}')
echo "Login response: $LOGIN_RESPONSE"
echo "Cookies after login:"
cat $COOKIE_JAR
echo ""

echo "=== Step 4: Try characters list ==="
CHAR_LIST=$(curl -s -b $COOKIE_JAR -X POST http://localhost:8000/api/characters/all \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  -d '{}')
echo "Characters response (first 200 chars): ${CHAR_LIST:0:200}"
echo ""

echo "=== Done ==="
