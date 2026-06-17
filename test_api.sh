#!/bin/bash
echo "=== Test /api/users/list without CSRF ==="
curl -s -X POST http://localhost:8000/api/users/list -v 2>&1 | tail -5
echo ""
echo "=== Test /api/users/list with CSRF from browser? ==="
echo "Let me try with a session cookie from a real browser login"
