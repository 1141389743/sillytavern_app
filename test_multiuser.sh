#!/bin/bash
# Test multi-user flow
echo "Step 1: Get CSRF token"
CSRF=$(curl -s http://localhost:8000/csrf-token 2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('token',''))" 2>/dev/null)
echo "CSRF token: $CSRF"

echo ""
echo "Step 2: Get user list"
curl -s -X POST http://localhost:8000/api/users/list \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  2>/dev/null
echo ""

echo ""
echo "Step 3: Try login"
curl -s -v -X POST http://localhost:8000/api/users/login \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF" \
  -d '{"handle":"admin","password":"admin"}' 2>&1 | head -40
echo ""
